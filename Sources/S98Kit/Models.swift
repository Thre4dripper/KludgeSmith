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

