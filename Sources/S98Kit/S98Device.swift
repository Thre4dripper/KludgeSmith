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

    public func info() async throws -> DeviceInfo {
        try await run { DeviceInfo(raw: try self.transport.read(S98Protocol.getInfo(), length: 10)) }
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
}
