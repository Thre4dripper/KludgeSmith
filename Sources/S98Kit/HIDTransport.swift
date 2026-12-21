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

    public var errorDescription: String? {
        switch self {
        case .notConnected: "The keyboard is not connected by USB."
        case .permissionDenied: "macOS blocked access. Allow NinetyEight under System Settings → Privacy & Security → Input Monitoring."
        case .writeFailed(let r): "Write failed (IOReturn \(String(format: "0x%08X", r)))."
        case .readFailed(let r): "Read failed (IOReturn \(String(format: "0x%08X", r)))."
        case .noAck(let c): "The keyboard did not acknowledge command \(String(format: "0x%02X", c))."
        case .rejected(let c, let s): "The keyboard rejected command \(String(format: "0x%02X", c)) (status \(s))."
        case .invalidAnswer(let c): "The keyboard returned no valid data for \(String(format: "0x%02X", c))."
        case .cancelled: "Cancelled."
        case .unsafe(let why), .unsupported(let why): why
        }
    }
}

/// Known S98 USB product IDs (wired). Only the US/ANSI board (01AF) has been verified end to end;
/// the regional boards share the protocol family but have other layouts, so layout-specific
/// features (key mapping, per-key colours) stay off for them.
public struct S98Model: Hashable, Sendable {
    public let productID: Int
    public let name: String
    public let verified: Bool

    public static let all: [S98Model] = [
        .init(productID: 0x01AF, name: "RK S98", verified: true),
        .init(productID: 0x0223, name: "RK S98 TH", verified: false),
        .init(productID: 0x0230, name: "RK S98 RU", verified: false),
        .init(productID: 0x022F, name: "RK S98 JP", verified: false),
        .init(productID: 0x022B, name: "RK S98 ES", verified: false),
        .init(productID: 0x0241, name: "RK S98 FR", verified: false),
        .init(productID: 0x0240, name: "RK S98 KR", verified: false),
        .init(productID: 0x023F, name: "RK S98 TC", verified: false),
        .init(productID: 0x0224, name: "RK S98 DE", verified: false),
        .init(productID: 0x021E, name: "RK S98 POR", verified: false),
    ]

    public static func forProduct(_ pid: Int) -> S98Model {
        all.first { $0.productID == pid } ?? .init(productID: pid, name: "RK S98", verified: false)
    }
}

