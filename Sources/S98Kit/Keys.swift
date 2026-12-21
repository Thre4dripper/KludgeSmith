import Foundation

// MARK: - Layout

public struct KeyCap: Codable, Identifiable, Hashable, Sendable {
    public let index: Int      // matrix position (6 rows × 21 columns, column-major)
    public let name: String
    public let label: String
    public let x: Double, y: Double, w: Double, h: Double
    public var id: Int { index }
}

public enum KeyTable: Int, CaseIterable, Identifiable, Codable, Sendable {
    case windows = 0, mac = 1
    public var id: Int { rawValue }
    public var name: String { self == .windows ? "Windows" : "Mac" }
    var key: String { self == .windows ? "win" : "mac" }
}

public enum KeyLayer: Int, CaseIterable, Identifiable, Codable, Sendable {
    case base = 0, fn1 = 1
    public var id: Int { rawValue }
    public var name: String { self == .base ? "Base" : "Fn" }
}

/// Key geometry and the factory key matrices, bundled as JSON.
public struct KeyLayout: Sendable {
    public static let matrixSize = 126
    /// The Fn key. It is never remapped: losing Fn would lock out every Fn shortcut.
    public static let fnIndex = 59

    public let keys: [KeyCap]
    public let bounds: CGRect
    private let defaults: [String: [[UInt32]]]
    private let names: [UInt32: String]

    private struct File: Decodable {
        let keys: [KeyCap]
        let defaults: [String: [[UInt32]]]
        let names: [String: String]
    }

    public static let s98: KeyLayout = {
        // Packaged app: Contents/Resources. `swift run` / tests: the SwiftPM resource bundle.
        let url = Bundle.main.url(forResource: "s98_layout", withExtension: "json")
            ?? Bundle.module.url(forResource: "s98_layout", withExtension: "json")
        guard let url, let data = try? Data(contentsOf: url),
              let file = try? JSONDecoder().decode(File.self, from: data) else {
            fatalError("s98_layout.json missing from bundle")
        }
        return KeyLayout(file: file)
    }()

    private init(file: File) {
        keys = file.keys
        defaults = file.defaults
        var n = [UInt32: String]()
        for (k, v) in file.names { if let u = UInt32(k) { n[u] = v } }
        names = n
        let minX = keys.map(\.x).min() ?? 0, minY = keys.map(\.y).min() ?? 0
        let maxX = keys.map { $0.x + $0.w }.max() ?? 1, maxY = keys.map { $0.y + $0.h }.max() ?? 1
        bounds = CGRect(x: minX, y: minY, width: maxX - minX, height: maxY - minY)
    }

    /// Factory key matrix for a table/layer (126 actions).
    public func defaultMatrix(_ table: KeyTable, _ layer: KeyLayer) -> [UInt32] {
        defaults[table.key]?[layer.rawValue] ?? Array(repeating: 0, count: Self.matrixSize)
    }

    public func key(at index: Int) -> KeyCap? { keys.first { $0.index == index } }

    /// Vendor name for a non-standard action (Fn-layer functions etc.).
    public func vendorName(_ action: UInt32) -> String? { names[action] }
}

// MARK: - Key actions

/// One key-matrix entry: `type << 24 | param << 16 | code`.
public struct KeyAction: Hashable, Codable, Sendable {
    public var raw: UInt32
    public init(_ raw: UInt32) { self.raw = raw }
    public init(type: UInt8, param: UInt8 = 0, code: UInt16) {
        raw = UInt32(type) << 24 | UInt32(param) << 16 | UInt32(code)
    }
    public var type: UInt8 { UInt8(raw >> 24) }
    public var param: UInt8 { UInt8((raw >> 16) & 0xFF) }
    public var code: UInt16 { UInt16(raw & 0xFFFF) }

    public static let none = KeyAction(0)

    /// Short human label.
    public var label: String {
        if raw == 0 { return "—" }
        if raw == 0x0D00_0000 { return "Fn" }
        if let entry = KeyCatalog.entry(for: raw) { return entry.label }
        if type == 0 {
            var parts = [String]()
            let m = param
            if m & 0x11 != 0 { parts.append("⌃") }
            if m & 0x22 != 0 { parts.append("⇧") }
            if m & 0x44 != 0 { parts.append("⌥") }
            if m & 0x88 != 0 { parts.append("⌘") }
            if code != 0 { parts.append(KeyCatalog.entry(for: UInt32(code))?.label ?? String(format: "0x%02X", code)) }
            return parts.joined()
        }
        if let n = KeyLayout.s98.vendorName(raw) { return KeyCatalog.prettify(n) }
        return String(format: "0x%08X", raw)
    }
}

