import Foundation

public struct RGB: Codable, Hashable, Sendable {
    public var r: UInt8, g: UInt8, b: UInt8
    public init(_ r: UInt8, _ g: UInt8, _ b: UInt8) { self.r = r; self.g = g; self.b = b }
    public static let black = RGB(0, 0, 0)
    public static let white = RGB(255, 255, 255)
    public var hex: String { String(format: "#%02X%02X%02X", r, g, b) }
}

// MARK: - Lighting effects

/// Built-in lighting effects (profile byte 10). Capabilities come from the vendor's
/// per-device `LedOpt<n>` table: `animation, speed, brightness, direction, multicolour, colour`.
public enum LightingEffect: Int, CaseIterable, Identifiable, Codable, Sendable {
    case off = 0, staticLight, breathing, rainbow, flashAway, raindrops, rainbowWheel, ripple,
         starsTwinkle, shadowDisappear, retroSnake, neonStream, reaction, sineWave, sideScan,
         windmill, waterfall, blossoming, custom

    public var id: Int { rawValue }

    public var name: String {
        switch self {
        case .off: "Off"
        case .staticLight: "Static"
        case .breathing: "Breathing"
        case .rainbow: "Rainbow Wave"
        case .flashAway: "Flash Away"
        case .raindrops: "Raindrops"
        case .rainbowWheel: "Rainbow Wheel"
        case .ripple: "Ripple"
        case .starsTwinkle: "Stars Twinkle"
        case .shadowDisappear: "Shadow Disappear"
        case .retroSnake: "Retro Snake"
        case .neonStream: "Neon Stream"
        case .reaction: "Reaction"
        case .sineWave: "Sine Wave"
        case .sideScan: "Side Scan"
        case .windmill: "Windmill"
        case .waterfall: "Waterfall"
        case .blossoming: "Blossoming"
        case .custom: "Per-Key Custom"
        }
    }

    public var symbol: String {
        switch self {
        case .off: "lightbulb.slash"
        case .staticLight: "lightbulb.fill"
        case .breathing: "wind"
        case .rainbow: "rainbow"
        case .flashAway: "bolt.fill"
        case .raindrops: "drop.fill"
        case .rainbowWheel: "circle.hexagongrid.fill"
        case .ripple: "dot.radiowaves.left.and.right"
        case .starsTwinkle: "sparkles"
        case .shadowDisappear: "moon.fill"
        case .retroSnake: "point.topleft.down.to.point.bottomright.curvepath.fill"
        case .neonStream: "water.waves"
        case .reaction: "hand.tap.fill"
        case .sineWave: "waveform.path"
        case .sideScan: "arrow.left.and.right"
        case .windmill: "fanblades.fill"
        case .waterfall: "drop.triangle.fill"
        case .blossoming: "camera.macro"
        case .custom: "paintpalette.fill"
        }
    }

    private static let options: [Int: (speed: Bool, brightness: Bool, multi: Bool, color: Bool)] = [
        1: (false, true, true, true), 2: (true, true, true, true), 3: (true, true, false, false),
        4: (true, true, true, true), 5: (true, true, true, true), 6: (true, true, true, true),
        7: (true, true, true, true), 8: (true, true, true, true), 9: (true, true, true, true),
        10: (true, true, true, true), 11: (true, true, true, true), 12: (true, true, true, true),
        13: (true, true, true, true), 14: (true, true, true, true), 15: (true, true, false, false),
        16: (true, true, false, false), 17: (true, true, false, false), 18: (false, true, false, false),
    ]
    /// Whether the effect changes over time (static ones don't need a running preview).
    public var isAnimated: Bool { ![.off, .staticLight, .custom].contains(self) }
    public var hasSpeed: Bool { Self.options[rawValue]?.speed ?? false }
    public var hasBrightness: Bool { Self.options[rawValue]?.brightness ?? false }
    public var hasMulticolour: Bool { Self.options[rawValue]?.multi ?? false }
    public var hasColour: Bool { Self.options[rawValue]?.color ?? false }
}

// MARK: - Profile (128 bytes, command 0x04 / 0x84)

/// The keyboard's settings block. Always read-modify-write: only the fields we know are touched.
public struct Profile: Equatable, Sendable {
    public static let length = 128
    public private(set) var bytes: [UInt8]

    public init?(bytes: [UInt8]) {
        guard bytes.count == Self.length, bytes[126] == 0x5A, bytes[127] == 0xA5 else { return nil }
        self.bytes = bytes
    }

    public static let paramBase = 56
    public static let brightnessLevels = 5          // levels 0…5 → 0, 4, 8, 12, 16, 20
    public static let speedLevels = 4               // 0…4

    public var effect: LightingEffect {
        get { LightingEffect(rawValue: Int(bytes[10])) ?? .off }
        set {
            bytes[10] = UInt8(newValue.rawValue)
            bytes[9] = newValue == .custom ? 1 : 0
            bytes[5] = 0  // per-effect parameters
        }
    }

    private func slot(_ e: LightingEffect) -> Int { Self.paramBase + 2 * e.rawValue }

    /// Brightness level 0…5 of an effect.
    public func brightness(for e: LightingEffect) -> Int { min(5, Int(bytes[slot(e)]) / 4) }
    public mutating func setBrightness(_ level: Int, for e: LightingEffect) {
        bytes[slot(e)] = UInt8(max(0, min(5, level)) * 4)
    }

    /// Speed 0…4 of an effect.
    public func speed(for e: LightingEffect) -> Int { min(4, Int(bytes[slot(e) + 1] >> 4)) }
    public mutating func setSpeed(_ s: Int, for e: LightingEffect) {
        let s = UInt8(max(0, min(4, s)))
        bytes[slot(e) + 1] = (s << 4) | (bytes[slot(e) + 1] & 0x0F)
    }

    /// Colour slot 0…6 of the effect's colour table, or 7 = multicolour.
    public func colourSlot(for e: LightingEffect) -> Int { min(7, Int(bytes[slot(e) + 1] & 0x0F)) }
    public mutating func setColourSlot(_ c: Int, for e: LightingEffect) {
        bytes[slot(e) + 1] = (bytes[slot(e) + 1] & 0xF0) | UInt8(max(0, min(7, c)))
    }

    public var winKeyLock: Bool {
        get { bytes[15] != 0 }
        set { bytes[15] = newValue ? 1 : 0 }
    }

    public var wasdArrowSwap: Bool {
        get { bytes[17] != 0 }
        set { bytes[17] = newValue ? 1 : 0 }
    }

    /// Sleep timeout in minutes (stored in 30 s steps; 0 = never).
    public var sleepMinutes: Double {
        get { Double(bytes[24]) / 2 }
        set { bytes[24] = UInt8(clamping: Int((newValue * 2).rounded())) }
    }
}

// MARK: - Effect colour table (420 bytes, command 0x0A)

/// 20 effects × 7 RGB triples. Not readable on this firmware, so the app owns it.
public struct EffectColorTable: Codable, Equatable, Sendable {
    public static let effects = 20, slots = 7
    public static let palette: [RGB] = [RGB(255, 0, 0), RGB(0, 255, 0), RGB(0, 0, 255), RGB(255, 255, 0),
                                        RGB(255, 0, 255), RGB(0, 255, 255), RGB(255, 255, 255)]
    public var colours: [[RGB]]

    public init() { colours = Array(repeating: Self.palette, count: Self.effects) }

    public subscript(effect: LightingEffect, slot: Int) -> RGB {
        get { colours[effect.rawValue][slot] }
        set { colours[effect.rawValue][slot] = newValue }
    }

    public var bytes: [UInt8] { colours.flatMap { $0.flatMap { [$0.r, $0.g, $0.b] } } }
}

// MARK: - Per-key colours (378 bytes, command 0x06)

/// Planar: 126 red, then 126 green, then 126 blue, indexed by matrix position.
public struct PerKeyColors: Codable, Equatable, Sendable {
    public var colours: [RGB]
    public init(fill: RGB = .white) { colours = Array(repeating: fill, count: KeyLayout.matrixSize) }
    public subscript(index: Int) -> RGB {
        get { colours[index] }
        set { colours[index] = newValue }
    }
    public var bytes: [UInt8] { colours.map(\.r) + colours.map(\.g) + colours.map(\.b) }
}
