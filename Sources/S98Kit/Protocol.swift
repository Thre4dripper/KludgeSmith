import Foundation

/// Wire format of the RK S98 settings channel.
///
/// Everything travels in HID **feature report 9** (519 data bytes + the report ID).
/// After the report ID every packet starts with a 7-byte header:
///
///     [cmd, arg1, arg2, count, index, lenLo, lenHi] + payload (zero padded)
///
/// Writes (`cmd < 0x80`) are acknowledged with input report 9: `09 0a 06 <status> …`.
/// Reads (`cmd >= 0x80`) send the header with the expected length, then fetch the
/// answer with a GetFeature on report 9; a real answer echoes the header.
public enum S98Protocol {
    public static let vendorID = 0x258A
    public static let productIDs: Set<Int> = [0x01AF]
    public static let reportID: UInt8 = 9
    public static let reportLength = 520          // including the report ID
    public static let headerLength = 7
    public static let maxPayload = 512

    public enum Command: UInt8 {
        case setKeymatrix = 0x03
        case setProfile = 0x04
        case setMacros = 0x05
        case setPerKeyColors = 0x06
        case setEffectColors = 0x0A
        case musicFrame = 0x08
        case setSystemInfo = 0x0B
        case screenData = 0x0C
        case screenControl = 0x0D
        case factoryReset = 0x11

        case getInfo = 0x82
        case getProfile = 0x84
    }

    public static func packet(_ cmd: Command, arg1: UInt8 = 0, arg2: UInt8 = 0, count: UInt8 = 1,
                              index: UInt8 = 0, payload: [UInt8] = [], length: Int? = nil) -> [UInt8] {
        let n = length ?? payload.count
        precondition(n <= maxPayload, "payload too large")
        return [cmd.rawValue, arg1, arg2, count, index, UInt8(n & 0xFF), UInt8(n >> 8)] + payload
    }

    /// Full feature report: report ID + packet, zero padded to 520 bytes.
    public static func report(_ packet: [UInt8]) -> [UInt8] {
        var buf = [reportID] + packet
        if buf.count < reportLength { buf += [UInt8](repeating: 0, count: reportLength - buf.count) }
        return buf
    }

    /// Ack from input report 9 (report ID included): `09 0a 06 <status>`.
    public static func ackStatus(_ input: [UInt8]) -> UInt8? {
        guard input.count >= 4, input[0] == reportID, input[2] == 0x06 else { return nil }
        return input[3]
    }

    /// A real read answer echoes the full header and carries data. Anything else (a status
    /// packet, a bare header) must never be treated as data: writing it back would blank settings.
    public static func answerPayload(_ answer: [UInt8], request: [UInt8], length: Int) -> [UInt8]? {
        var a = answer
        if a.first == reportID { a.removeFirst() }
        guard a.count >= headerLength + min(length, 128),
              Array(a.prefix(headerLength)) == Array(request.prefix(headerLength)) else { return nil }
        var out = Array(a[headerLength..<min(a.count, headerLength + length)])
        if out.count < length { out += [UInt8](repeating: 0, count: length - out.count) }
        return out
    }

    // MARK: Builders

    public static func getInfo() -> [UInt8] { packet(.getInfo, arg1: 1, length: 10) }
    public static func getProfile() -> [UInt8] { packet(.getProfile, length: Profile.length) }
    public static func setProfile(_ p: Profile) -> [UInt8] { packet(.setProfile, payload: p.bytes) }
    public static func setEffectColors(_ t: EffectColorTable) -> [UInt8] { packet(.setEffectColors, payload: t.bytes) }
    public static func setPerKeyColors(_ c: PerKeyColors) -> [UInt8] { packet(.setPerKeyColors, payload: c.bytes) }

    /// table: 0 Windows, 1 Mac. layer: 0 base, 1 Fn1, 2 Fn2, 3 tap.
    public static func setKeymatrix(_ actions: [UInt32], table: Int, layer: Int) -> [UInt8] {
        precondition(actions.count == KeyLayout.matrixSize)
        var payload = [UInt8]()
        payload.reserveCapacity(actions.count * 4)
        for a in actions { payload += [UInt8(a >> 24), UInt8((a >> 16) & 0xFF), UInt8((a >> 8) & 0xFF), UInt8(a & 0xFF)] }
        return packet(.setKeymatrix, arg1: UInt8((table << 2) | layer), payload: payload)
    }

    public static func factoryReset() -> [UInt8] { packet(.factoryReset, payload: [0]) }

    /// Live per-key colours (music mode). Not stored and not acknowledged: the keyboard shows the
    /// frame immediately and falls back to its normal effect a moment after frames stop.
    /// Byte order per key is G, R, B (`MusicRGBIndex=1,0,2` in the vendor's model file; verified
    /// on the keyboard), indexed by matrix position.
    public static func musicFrame(_ colours: PerKeyColors) -> [UInt8] {
        var payload = [UInt8](repeating: 0, count: KeyLayout.matrixSize * 3)
        for i in 0..<KeyLayout.matrixSize {
            let c = colours[i]
            payload[i * 3] = c.g; payload[i * 3 + 1] = c.r; payload[i * 3 + 2] = c.b
        }
        return packet(.musicFrame, payload: payload)
    }

    /// Clock and status shown on the screen. weekday: 0 = Sunday. hour 0–23 (send 1–12 for a 12-hour look).
    public static func systemInfo(year: Int, month: Int, day: Int, hour: Int, minute: Int, second: Int,
                                  weekday: Int, volume: Int = 0, cpu: Int = 0, memory: Int = 0) -> [UInt8] {
        let payload: [UInt8] = [UInt8(clamping: volume), UInt8(clamping: cpu), UInt8(clamping: memory),
                                UInt8(year & 0xFF), UInt8(year >> 8), UInt8(month), UInt8(day),
                                UInt8(hour), UInt8(minute), UInt8(second), UInt8(weekday), 0, 0, 0]
        return packet(.setSystemInfo, payload: payload)
    }

    // MARK: Screen

    public enum ScreenMode: UInt8 { case finish = 0, start = 1, abort = 2 }

    public static func screenControl(_ mode: ScreenMode, frames: Int = 0, delayMs: Int = 0) -> [UInt8] {
        packet(.screenControl, payload: [mode.rawValue << 6, UInt8(clamping: frames), 0,
                                         UInt8(delayMs & 0xFF), UInt8((delayMs >> 8) & 0xFF)])
    }

    public static func screenChunk(frame: Int, chunk: Int, data: ArraySlice<UInt8>) -> [UInt8] {
        let sum = data.reduce(0) { ($0 + Int($1)) & 0xFF }
        return [Command.screenData.rawValue, 0, UInt8(frame), UInt8(chunk & 0xFF), UInt8(sum),
                UInt8(data.count & 0xFF), UInt8(data.count >> 8)] + data
    }
}

/// Info answer (`0x82`): password/ID bytes and firmware version.
public struct DeviceInfo: Equatable, Sendable {
    public let raw: [UInt8]
    public init(raw: [UInt8]) { self.raw = raw }
    /// Firmware as shown by the vendor app, e.g. "2117".
    public var firmware: String {
        guard raw.count >= 10 else { return "?" }
        return String(format: "%02x%02x", raw[8], raw[9])
    }
    public var idBytes: [UInt8] { Array(raw.prefix(6)) }
}
