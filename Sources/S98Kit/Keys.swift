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

