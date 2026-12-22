import Foundation
import IOKit
import IOKit.hid

public enum S98Error: LocalizedError {
    case notConnected
    case permissionDenied
    case writeFailed(IOReturn)
    case readFailed(IOReturn)
    case noAck(command: UInt8)
    case rejected(command: UInt8, status: UInt8)
    case invalidAnswer(command: UInt8)
    case cancelled
    case unsafe(String)
    case unsupported(String)
    case unrecognised(id: [UInt8])

    public var errorDescription: String? {
        switch self {
        case .notConnected: "The keyboard is not connected by USB."
        case .permissionDenied: "macOS blocked access. Allow KludgeSmith under System Settings → Privacy & Security → Input Monitoring."
        case .writeFailed(let r): "Write failed (IOReturn \(String(format: "0x%08X", r)))."
        case .readFailed(let r): "Read failed (IOReturn \(String(format: "0x%08X", r)))."
        case .noAck(let c): "The keyboard did not acknowledge command \(String(format: "0x%02X", c))."
        case .rejected(let c, let s): "The keyboard rejected command \(String(format: "0x%02X", c)) (status \(s))."
        case .invalidAnswer(let c): "The keyboard returned no valid data for \(String(format: "0x%02X", c))."
        case .cancelled: "Cancelled."
        case .unsafe(let why), .unsupported(let why): why
        case .unrecognised(let id):
            "This keyboard identifies itself as \(id.map { String(format: "%02X", $0) }.joined(separator: " ")), which isn't a known "
            + "RK S98, so KludgeSmith won't change its settings."
        }
    }
}

/// Known S98 USB product IDs (wired). Only the US/ANSI board (01AF) has been verified end to end;
/// the regional boards share the protocol family but have other layouts, so layout-specific
/// features (key mapping, per-key colours) stay off for them.
public struct S98Model: Hashable, Sendable {
    public let productID: Int
    public let name: String
    /// Key layout and factory key maps match the US S98 the app is built and tested on.
    public let verified: Bool
    /// The 6 bytes the keyboard answers to the info command (0x82), as listed for this model in RK's
    /// own per-model configuration ("Psd"). nil when not listed: then only the S98 family prefix is checked.
    public let identity: [UInt8]?

    public init(productID: Int, name: String, verified: Bool, identity: [UInt8]?) {
        self.productID = productID
        self.name = name
        self.verified = verified
        self.identity = identity
    }

    private static func id(_ last: UInt8) -> [UInt8] { [0x06, 0, 0, 0, 0, last] }

    public static let all: [S98Model] = [
        .init(productID: 0x01AF, name: "RK S98", verified: true, identity: id(0x23)),
        .init(productID: 0x0174, name: "RK S98 (first edition)", verified: false, identity: id(0x03)),
        .init(productID: 0x01BF, name: "RK S98 ISO", verified: false, identity: id(0x2C)),
        .init(productID: 0x0223, name: "RK S98 TH", verified: false, identity: id(0x6D)),
        .init(productID: 0x0230, name: "RK S98 RU", verified: false, identity: id(0x74)),
        .init(productID: 0x022F, name: "RK S98 JP", verified: false, identity: id(0x73)),
        .init(productID: 0x022B, name: "RK S98 ES", verified: false, identity: id(0x72)),
        .init(productID: 0x0241, name: "RK S98 FR", verified: false, identity: id(0x79)),
        .init(productID: 0x0240, name: "RK S98 KR", verified: false, identity: id(0x78)),
        .init(productID: 0x023F, name: "RK S98 TC", verified: false, identity: id(0x77)),
        .init(productID: 0x0224, name: "RK S98 DE", verified: false, identity: id(0x6E)),
        .init(productID: 0x021E, name: "RK S98 POR", verified: false, identity: nil),
    ]

    public static func forProduct(_ pid: Int) -> S98Model {
        all.first { $0.productID == pid } ?? .init(productID: pid, name: "RK S98", verified: false, identity: nil)
    }

    /// Does an info answer prove this is the expected keyboard? USB IDs alone don't: other brands
    /// reuse RK's vendor and product IDs, and a write meant for an S98 could damage their settings.
    public func accepts(_ info: DeviceInfo) -> Bool {
        let got = info.idBytes
        guard got.count == 6 else { return false }
        if let identity { return got == identity }
        return got[0] == 0x06 && got[1...4].allSatisfy { $0 == 0 }   // S98 family, exact ID unknown
    }
}

// MARK: - One keyboard

/// One connected keyboard's settings channel. All I/O runs on its own serial queue.
public final class S98Connection: @unchecked Sendable, Identifiable {
    public let id: UInt64          // IORegistry entry ID, unique while plugged in
    public let model: S98Model
    public let locationID: Int     // USB port path
    public let ioQueue: DispatchQueue

    fileprivate let device: IOHIDDevice
    fileprivate var inputBuffer = UnsafeMutablePointer<UInt8>.allocate(capacity: 64)
    private let ackLock = NSCondition()
    private var acks: [[UInt8]] = []
    private var closed = false
    /// Set once the keyboard's info answer matched its model. Nothing is written before that.
    private var identityConfirmed = false

    fileprivate init(device: IOHIDDevice, id: UInt64, productID: Int, locationID: Int) {
        self.device = device
        self.id = id
        self.model = S98Model.forProduct(productID)
        self.locationID = locationID
        self.ioQueue = DispatchQueue(label: "kludgesmith.hid.\(id)")
    }

    deinit { inputBuffer.deallocate() }

    /// "USB 1 · port 1.1" from the location ID (bus byte, then one nibble per hub port).
    public var portDescription: String {
        let bus = (locationID >> 24) & 0xFF
        var ports = [String]()
        var v = locationID & 0x00FF_FFFF
        for _ in 0..<6 {
            let p = (v >> 20) & 0xF
            if p == 0 { break }
            ports.append("\(p)")
            v = (v << 4) & 0x00FF_FFFF
        }
        return "USB bus \(bus) · port \(ports.isEmpty ? "?" : ports.joined(separator: "."))"
    }

    fileprivate func markClosed() {
        ackLock.lock(); closed = true; ackLock.broadcast(); ackLock.unlock()
    }

    fileprivate func received(_ report: [UInt8]) {
        var r = report
        if r.count > 1, r[0] == S98Protocol.reportID, r[1] == S98Protocol.reportID { r.removeFirst() }
        guard S98Protocol.ackStatus(r) != nil else { return }
        ackLock.lock()
        acks.append(r)
        if acks.count > 32 { acks.removeFirst(acks.count - 32) }
        ackLock.broadcast()
        ackLock.unlock()
    }

    private var isClosed: Bool { ackLock.lock(); defer { ackLock.unlock() }; return closed }
    private func clearAcks() { ackLock.lock(); acks.removeAll(); ackLock.unlock() }

    private func waitAck(timeout: TimeInterval) -> UInt8? {
        let deadline = Date().addingTimeInterval(timeout)
        ackLock.lock(); defer { ackLock.unlock() }
        while acks.isEmpty {
            if closed || !ackLock.wait(until: deadline) { return nil }
        }
        return S98Protocol.ackStatus(acks.removeFirst())
    }

    private func setFeature(_ packet: [UInt8]) throws {
        guard !isClosed else { throw S98Error.notConnected }
        var buf = S98Protocol.report(packet)
        let r = buf.withUnsafeMutableBufferPointer {
            IOHIDDeviceSetReport(device, kIOHIDReportTypeFeature, CFIndex(S98Protocol.reportID), $0.baseAddress!, $0.count)
        }
        guard r == kIOReturnSuccess else { throw S98Error.writeFailed(r) }
    }

    private func getFeature() throws -> [UInt8] {
        guard !isClosed else { throw S98Error.notConnected }
        var buf = [UInt8](repeating: 0, count: S98Protocol.reportLength)
        buf[0] = S98Protocol.reportID
        var len = CFIndex(buf.count)
        let r = buf.withUnsafeMutableBufferPointer {
            IOHIDDeviceGetReport(device, kIOHIDReportTypeFeature, CFIndex(S98Protocol.reportID), $0.baseAddress!, &len)
        }
        guard r == kIOReturnSuccess else { throw S98Error.readFailed(r) }
        return Array(buf.prefix(len))
    }

    /// Read the keyboard's info and check its identity before anything may be written (call on `ioQueue`).
    public func identify() throws -> DeviceInfo {
        let info = DeviceInfo(raw: try read(S98Protocol.getInfo(), length: 10))
        guard model.accepts(info) else { throw S98Error.unrecognised(id: info.idBytes) }
        identityConfirmed = true
        return info
    }

    private func requireIdentity() throws {
        guard identityConfirmed else { throw S98Error.unsafe("The keyboard hasn't been identified yet, so nothing was written.") }
    }

    /// Send a write command and wait for its ack (call on `ioQueue`). Returns the ack status.
    @discardableResult
    public func write(_ packet: [UInt8], timeout: TimeInterval = 1.0, retries: Int = 2) throws -> UInt8 {
        try requireIdentity()
        var attempt = 0
        while true {
            clearAcks()
            try setFeature(packet)
            if let status = waitAck(timeout: timeout) { return status }
            if isClosed { throw S98Error.notConnected }
            attempt += 1
            if attempt > retries { throw S98Error.noAck(command: packet[0]) }
        }
    }

    /// Send a packet that the keyboard doesn't acknowledge (live music frames). Call on `ioQueue`.
    public func send(_ packet: [UInt8]) throws {
        try requireIdentity()
        try setFeature(packet)
    }

    /// Send a read request and return its validated payload (call on `ioQueue`).
    public func read(_ request: [UInt8], length: Int, retries: Int = 5) throws -> [UInt8] {
        for _ in 0...retries {
            clearAcks()
            try setFeature(request)
            Thread.sleep(forTimeInterval: 0.03)
            let answer = try getFeature()
            if let payload = S98Protocol.answerPayload(answer, request: request, length: length) { return payload }
            Thread.sleep(forTimeInterval: 0.1)
        }
        throw S98Error.invalidAnswer(command: request[0])
    }
}

// MARK: - All keyboards

/// Watches USB for S98 keyboards and opens each one's settings channel.
/// Lives on the main thread: callbacks and `onChange` arrive there.
public final class S98Hub: @unchecked Sendable {
    public private(set) var connections: [S98Connection] = []
    /// Keyboards that are plugged in but macOS refused to open (Input Monitoring not granted).
    public private(set) var blocked: [IOHIDDevice] = []
    public var onChange: (() -> Void)?

    private let manager: IOHIDManager

    public init() {
        manager = IOHIDManagerCreate(kCFAllocatorDefault, IOOptionBits(kIOHIDOptionsTypeNone))
    }

    public static var accessGranted: Bool {
        IOHIDCheckAccess(kIOHIDRequestTypeListenEvent) == kIOHIDAccessTypeGranted
    }

    /// Shows the system prompt the first time; afterwards the user must use System Settings.
    @discardableResult
    public static func requestAccess() -> Bool { IOHIDRequestAccess(kIOHIDRequestTypeListenEvent) }

    public func start() {
        // Match only the vendor interface (usage page 0xFF00) of every known S98 model.
        let matches = S98Model.all.map { m -> [String: Any] in
            [kIOHIDVendorIDKey: S98Protocol.vendorID, kIOHIDProductIDKey: m.productID,
             kIOHIDDeviceUsagePageKey: 0xFF00, kIOHIDDeviceUsageKey: 0x01]
        }
        IOHIDManagerSetDeviceMatchingMultiple(manager, matches as CFArray)
        let ctx = Unmanaged.passUnretained(self).toOpaque()
        IOHIDManagerRegisterDeviceMatchingCallback(manager, { ctx, _, _, dev in
            guard let ctx else { return }
            Unmanaged<S98Hub>.fromOpaque(ctx).takeUnretainedValue().attach(dev)
        }, ctx)
        IOHIDManagerRegisterDeviceRemovalCallback(manager, { ctx, _, _, dev in
            guard let ctx else { return }
            Unmanaged<S98Hub>.fromOpaque(ctx).takeUnretainedValue().detach(dev)
        }, ctx)
        IOHIDManagerScheduleWithRunLoop(manager, CFRunLoopGetMain(), CFRunLoopMode.defaultMode.rawValue)
    }

    /// Try the blocked keyboards again (after the user granted access).
    public func retryBlocked() {
        let pending = blocked
        blocked.removeAll()
        pending.forEach(attach)
        onChange?()
    }

    private func intProp(_ dev: IOHIDDevice, _ key: String) -> Int {
        (IOHIDDeviceGetProperty(dev, key as CFString) as? NSNumber)?.intValue ?? 0
    }

    private func registryID(_ dev: IOHIDDevice) -> UInt64 {
        var id: UInt64 = 0
        IORegistryEntryGetRegistryEntryID(IOHIDDeviceGetService(dev), &id)
        return id
    }

    private func attach(_ dev: IOHIDDevice) {
        guard intProp(dev, kIOHIDMaxFeatureReportSizeKey) >= S98Protocol.reportLength - 1 else { return }
        let id = registryID(dev)
        guard !connections.contains(where: { $0.id == id }) else { return }
        let r = IOHIDDeviceOpen(dev, IOOptionBits(kIOHIDOptionsTypeNone))
        guard r == kIOReturnSuccess else {
            if !blocked.contains(where: { CFEqual($0, dev) }) { blocked.append(dev) }
            onChange?()
            return
        }
        let conn = S98Connection(device: dev, id: id, productID: intProp(dev, kIOHIDProductIDKey),
                                 locationID: intProp(dev, kIOHIDLocationIDKey))
        let ctx = Unmanaged.passUnretained(conn).toOpaque()
        IOHIDDeviceRegisterInputReportCallback(dev, conn.inputBuffer, 64, { ctx, _, _, _, reportID, report, length in
            guard let ctx else { return }
            let bytes = [UInt8(truncatingIfNeeded: reportID)] + Array(UnsafeBufferPointer(start: report, count: length))
            Unmanaged<S98Connection>.fromOpaque(ctx).takeUnretainedValue().received(bytes)
        }, ctx)
        connections.append(conn)
        connections.sort { $0.locationID < $1.locationID }
        onChange?()
    }

    private func detach(_ dev: IOHIDDevice) {
        blocked.removeAll { CFEqual($0, dev) }
        if let i = connections.firstIndex(where: { CFEqual($0.device, dev) }) {
            connections[i].markClosed()
            connections.remove(at: i)
        }
        onChange?()
    }
}
