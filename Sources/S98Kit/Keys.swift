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

// MARK: - Catalog for the remap picker

public struct KeyCatalogEntry: Identifiable, Hashable, Sendable {
    public let label: String
    public let raw: UInt32
    public let category: KeyCatalog.Category
    public var id: UInt32 { raw }
}

public enum KeyCatalog {
    public enum Category: String, CaseIterable, Identifiable, Sendable {
        case letters = "Letters", numbers = "Numbers", function = "Function", modifiers = "Modifiers",
             navigation = "Navigation", editing = "Editing", symbols = "Symbols", numpad = "Numpad",
             media = "Media", mouse = "Mouse", special = "Special"
        public var id: String { rawValue }
    }

    private static func hid(_ code: UInt16) -> UInt32 { UInt32(code) }
    private static func mod(_ bit: UInt8) -> UInt32 { UInt32(bit) << 16 }
    private static func consumer(_ code: UInt16) -> UInt32 { 0x0200_0000 | UInt32(code) }

    public static let all: [KeyCatalogEntry] = {
        var e = [KeyCatalogEntry]()
        func add(_ label: String, _ raw: UInt32, _ c: Category) { e.append(.init(label: label, raw: raw, category: c)) }
        for (i, ch) in "ABCDEFGHIJKLMNOPQRSTUVWXYZ".enumerated() { add(String(ch), hid(UInt16(0x04 + i)), .letters) }
        for (i, ch) in "1234567890".enumerated() { add(String(ch), hid(UInt16(0x1E + i)), .numbers) }
        for i in 0..<12 { add("F\(i + 1)", hid(UInt16(0x3A + i)), .function) }
        for i in 0..<12 { add("F\(i + 13)", hid(UInt16(0x68 + i)), .function) }
        add("Left Ctrl", mod(0x01), .modifiers); add("Left Shift", mod(0x02), .modifiers)
        add("Left Alt / ⌥", mod(0x04), .modifiers); add("Left Win / ⌘", mod(0x08), .modifiers)
        add("Right Ctrl", mod(0x10), .modifiers); add("Right Shift", mod(0x20), .modifiers)
        add("Right Alt / ⌥", mod(0x40), .modifiers); add("Right Win / ⌘", mod(0x80), .modifiers)
        add("Caps Lock", hid(0x39), .modifiers)
        add("↑", hid(0x52), .navigation); add("↓", hid(0x51), .navigation)
        add("←", hid(0x50), .navigation); add("→", hid(0x4F), .navigation)
        add("Home", hid(0x4A), .navigation); add("End", hid(0x4D), .navigation)
        add("Page Up", hid(0x4B), .navigation); add("Page Down", hid(0x4E), .navigation)
        add("Esc", hid(0x29), .editing); add("Enter", hid(0x28), .editing); add("Tab", hid(0x2B), .editing)
        add("Space", hid(0x2C), .editing); add("Backspace", hid(0x2A), .editing)
        add("Delete", hid(0x4C), .editing); add("Insert", hid(0x49), .editing)
        add("Print Screen", hid(0x46), .editing); add("Scroll Lock", hid(0x47), .editing)
        add("Pause", hid(0x48), .editing); add("Menu", hid(0x65), .editing)
        add("-", hid(0x2D), .symbols); add("=", hid(0x2E), .symbols); add("[", hid(0x2F), .symbols)
        add("]", hid(0x30), .symbols); add("\\", hid(0x31), .symbols); add(";", hid(0x33), .symbols)
        add("'", hid(0x34), .symbols); add("`", hid(0x35), .symbols); add(",", hid(0x36), .symbols)
        add(".", hid(0x37), .symbols); add("/", hid(0x38), .symbols)
        add("Num Lock", hid(0x53), .numpad); add("Num /", hid(0x54), .numpad); add("Num *", hid(0x55), .numpad)
        add("Num -", hid(0x56), .numpad); add("Num +", hid(0x57), .numpad); add("Num Enter", hid(0x58), .numpad)
        for (i, d) in ["1", "2", "3", "4", "5", "6", "7", "8", "9", "0"].enumerated() {
            add("Num \(d)", hid(UInt16(0x59 + i)), .numpad)
        }
        add("Num .", hid(0x63), .numpad)
        add("Play / Pause", consumer(0xCD), .media); add("Next Track", consumer(0xB5), .media)
        add("Previous Track", consumer(0xB6), .media); add("Stop", consumer(0xB7), .media)
        add("Mute", consumer(0xE2), .media); add("Volume Up", consumer(0xE9), .media)
        add("Volume Down", consumer(0xEA), .media); add("Brightness Up", consumer(0x6F), .media)
        add("Brightness Down", consumer(0x70), .media); add("Media Player", consumer(0x183), .media)
        add("Mail", consumer(0x18A), .media); add("Calculator", consumer(0x192), .media)
        add("My Computer", consumer(0x194), .media); add("Browser Home", consumer(0x223), .media)
        add("Left Click", 0x0101_0100, .mouse); add("Right Click", 0x0102_0100, .mouse)
        add("Middle Click", 0x0103_0100, .mouse); add("Mouse Back", 0x0104_0100, .mouse)
        add("Mouse Forward", 0x0105_0100, .mouse)
        add("Disabled", 0, .special)
        return e
    }()

    private static let byRaw: [UInt32: KeyCatalogEntry] = Dictionary(all.map { ($0.raw, $0) }, uniquingKeysWith: { a, _ in a })
    public static func entry(for raw: UInt32) -> KeyCatalogEntry? { byRaw[raw] }

    /// "KEY_LED_LUMINI" → "Led Lumini", "SP_Mac_Mode" → "Mac Mode".
    public static func prettify(_ name: String) -> String {
        var n = name
        for p in ["KEY_", "SP_", "H_"] where n.hasPrefix(p) { n.removeFirst(p.count) }
        return n.split(separator: "_").map { $0.prefix(1).uppercased() + $0.dropFirst().lowercased() }.joined(separator: " ")
    }
}
