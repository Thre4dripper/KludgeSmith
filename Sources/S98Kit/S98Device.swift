import Foundation

/// High-level operations on one keyboard. Every call is serialised on its I/O queue.
public final class S98Device: @unchecked Sendable, Identifiable {
    public let transport: S98Connection
    public var id: UInt64 { transport.id }
    public var model: S98Model { transport.model }

    public init(_ connection: S98Connection) { self.transport = connection }

    private func run<T>(_ work: @escaping () throws -> T) async throws -> T {
        try await withCheckedThrowingContinuation { cont in
            transport.ioQueue.async {
                do { cont.resume(returning: try work()) } catch { cont.resume(throwing: error) }
            }
        }
    }

    private func checkWrite(_ packet: [UInt8]) throws {
        let status = try transport.write(packet)
        // 0 = settings stored, 1 = streamed data accepted. Anything else is a refusal.
        guard status <= 1 else { throw S98Error.rejected(command: packet[0], status: status) }
    }

    // MARK: Reads

    /// Reads the device info and confirms the keyboard's identity; writes are refused until this succeeds.
    public func info() async throws -> DeviceInfo {
        try await run { try self.transport.identify() }
    }

    public func profile() async throws -> Profile {
        try await run {
            let raw = try self.transport.read(S98Protocol.getProfile(), length: Profile.length)
            guard let p = Profile(bytes: raw) else { throw S98Error.invalidAnswer(command: 0x84) }
            return p
        }
    }

    // MARK: Writes

    public func write(profile: Profile) async throws {
        try await run { try self.checkWrite(S98Protocol.setProfile(profile)) }
    }

    /// Lighting change: colour table first, then the profile (the order the vendor app uses).
    public func write(effectColors: EffectColorTable, profile: Profile) async throws {
        try await run {
            try self.checkWrite(S98Protocol.setEffectColors(effectColors))
            try self.checkWrite(S98Protocol.setProfile(profile))
        }
    }

    public func write(perKey: PerKeyColors) async throws {
        guard model.verified else { throw S98Error.unsupported("Per-key colours are only enabled for the US S98 layout.") }
        try await run { try self.checkWrite(S98Protocol.setPerKeyColors(perKey)) }
    }

    public func write(keymatrix: [UInt32], table: KeyTable, layer: KeyLayer) async throws {
        guard model.verified else { throw S98Error.unsupported("Key mapping is only enabled for the US S98 layout.") }
        // Verified on firmware 2117: Mac mode ignores table 1, so writing it only adds flash wear.
        guard table == .windows else { throw S98Error.unsupported("Mac mode can't be remapped on this firmware. Use Windows mode (Fn + A).") }
        var m = keymatrix
        // Safety: never send a layer that has lost the Fn key, or a nearly empty base layer.
        m[KeyLayout.fnIndex] = KeyLayout.s98.defaultMatrix(table, layer)[KeyLayout.fnIndex]
        if layer == .base {
            guard m.filter({ $0 != 0 }).count >= 80 else { throw S98Error.unsafe("Refusing to write a mostly empty base layer.") }
        }
        try await run { try self.checkWrite(S98Protocol.setKeymatrix(m, table: table.rawValue, layer: layer.rawValue)) }
    }

    public func sendSystemInfo(_ packet: [UInt8]) async throws {
        try await run { try self.checkWrite(packet) }
    }

    private let streamFlag = CancelFlag()

    /// Live colours for music sync. Never blocks: if the previous frame (or another command, such as a
    /// screen upload) is still busy, this frame is dropped instead of piling up.
    public func stream(_ colours: PerKeyColors) {
        guard !streamFlag.value else { return }
        streamFlag.value = true
        let packet = S98Protocol.musicFrame(colours)
        transport.ioQueue.async { [streamFlag, transport] in
            try? transport.send(packet)
            streamFlag.value = false
        }
    }

    public func factoryReset() async throws {
        try await run { try self.checkWrite(S98Protocol.factoryReset()) }
    }

    // MARK: Screen

    /// Upload frames (each 320×172 RGB565 big-endian, 110,080 bytes).
    /// `progress` gets 0…1 on the I/O queue. Cancelling the task aborts the transfer.
    public func uploadScreen(frames: [[UInt8]], delayMs: Int, progress: @escaping @Sendable (Double) -> Void) async throws {
        precondition(!frames.isEmpty && frames.count <= ScreenImage.maxFrames)
        let cancelled = CancelFlag()
        try await withTaskCancellationHandler {
            try await run {
                let t = self.transport
                try self.checkWrite(S98Protocol.screenControl(.start, frames: frames.count, delayMs: delayMs))
                Thread.sleep(forTimeInterval: 0.12)
                let chunksPerFrame = (ScreenImage.frameBytes + S98Protocol.maxPayload - 1) / S98Protocol.maxPayload
                let total = Double(frames.count * chunksPerFrame)
                var done = 0.0
                do {
                    for (f, frame) in frames.enumerated() {
                        for c in 0..<chunksPerFrame {
                            if cancelled.value { throw S98Error.cancelled }
                            let lo = c * S98Protocol.maxPayload
                            let hi = min(frame.count, lo + S98Protocol.maxPayload)
                            let pkt = S98Protocol.screenChunk(frame: f, chunk: c, data: frame[lo..<hi])
                            var tries = 0
                            while true {
                                let status = try t.write(pkt, timeout: 1.5, retries: 2)
                                if status == 1 { break }
                                tries += 1
                                if tries > 3 { throw S98Error.rejected(command: pkt[0], status: status) }
                            }
                            done += 1
                            progress(done / total)
                        }
                    }
                    Thread.sleep(forTimeInterval: 0.05)
                    try t.write(S98Protocol.screenControl(.finish, frames: frames.count, delayMs: delayMs))
                } catch {
                    _ = try? t.write(S98Protocol.screenControl(.abort, frames: frames.count, delayMs: delayMs), retries: 0)
                    throw error
                }
            }
        } onCancel: {
            cancelled.value = true
        }
    }
}

final class CancelFlag: @unchecked Sendable {
    private let lock = NSLock()
    private var v = false
    var value: Bool {
        get { lock.lock(); defer { lock.unlock() }; return v }
        set { lock.lock(); v = newValue; lock.unlock() }
    }
}
