import Foundation
import SwiftUI
import S98Kit

/// One layer of the per-key design. Layers stack: index 0 is on top and wins where layers overlap.
struct LightLayer: Codable, Identifiable, Equatable {
    enum Fill: String, Codable, CaseIterable, Identifiable {
        case solid = "Solid", gradient = "Gradient", rainbow = "Rainbow", glow = "Glow", confetti = "Confetti", painted = "Painted"
        var id: String { rawValue }
        var symbol: String {
            switch self {
            case .solid: "circle.fill"
            case .gradient: "circle.lefthalf.filled"
            case .rainbow: "rainbow"
            case .glow: "sun.max.fill"
            case .confetti: "sparkles"
            case .painted: "paintbrush.pointed.fill"
            }
        }
    }

    var id = UUID()
    var name: String
    var visible = true
    var keys: Set<Int>
    var fill: Fill = .solid
    var colorA = RGB(120, 90, 255)
    var colorB = RGB(0, 220, 255)
    /// Direction for gradient/rainbow, degrees (0 = left → right).
    var angle: Double = 0
    var seed = 1
    /// Per-key colours for the Painted fill (keys without an entry use colorA).
    var painted: [Int: RGB] = [:]

    /// Colour of `key` in this layer, or nil if the layer doesn't cover it / is hidden.
    func colour(for key: KeyCap, bounds: CGRect) -> RGB? {
        guard visible, keys.contains(key.index) else { return nil }
        let cx = key.x + key.w / 2, cy = key.y + key.h / 2
        let w = max(bounds.width, 1), h = max(bounds.height, 1)
        let nx = (cx - bounds.minX) / w, ny = (cy - bounds.minY) / h
        let a = angle * .pi / 180
        // projection onto the direction, normalised to 0…1 across the layer
        let t = min(1, max(0, (nx - 0.5) * cos(a) + (ny - 0.5) * sin(a) + 0.5))
        switch fill {
        case .solid: return colorA
        case .gradient: return LightLayer.mix(colorA, colorB, t)
        case .rainbow: return RGB(Color(hue: min(0.999, t), saturation: 1, brightness: 1))
        case .glow:
            let d = min(1, hypot(nx - 0.5, (ny - 0.5) * 0.6) * 2)
            return LightLayer.mix(colorA, colorB, d)
        case .confetti:
            var h = UInt64(key.index &* 2654435761) ^ UInt64(seed &* 40503)
            h = (h ^ (h >> 13)) &* 0x5bd1e995
            let f = Double(h % 1000) / 999
            return f < 0.5 ? LightLayer.mix(colorA, colorB, f * 0.6) : RGB(Color(hue: f, saturation: 0.9, brightness: 1))
        case .painted: return painted[key.index] ?? colorA
        }
    }

    static func mix(_ a: RGB, _ b: RGB, _ t: Double) -> RGB {
        func m(_ x: UInt8, _ y: UInt8) -> UInt8 { UInt8(max(0, min(255, (Double(x) + (Double(y) - Double(x)) * t).rounded()))) }
        return RGB(m(a.r, b.r), m(a.g, b.g), m(a.b, b.b))
    }

    /// Bounding box of this layer's keys (gradients span the layer, not the whole board).
    func bounds(in layout: KeyLayout) -> CGRect {
        let caps = layout.keys.filter { keys.contains($0.index) }
        guard !caps.isEmpty else { return layout.bounds }
        let minX = caps.map(\.x).min()!, minY = caps.map(\.y).min()!
        let maxX = caps.map { $0.x + $0.w }.max()!, maxY = caps.map { $0.y + $0.h }.max()!
        return CGRect(x: minX, y: minY, width: maxX - minX, height: maxY - minY)
    }
}

/// The whole per-key design: layers on top of a base colour.
struct LayerStack: Codable, Equatable {
    var layers: [LightLayer] = []
    var base = RGB(0, 0, 0)

    /// Flatten to the 126 per-key colours the keyboard stores.
    func flatten(_ layout: KeyLayout = .s98) -> PerKeyColors {
        var out = PerKeyColors(fill: base)
        let bounds = layers.map { $0.bounds(in: layout) }
        for key in layout.keys {
            for (i, layer) in layers.enumerated() {
                if let c = layer.colour(for: key, bounds: bounds[i]) { out[key.index] = c; break }
            }
        }
        return out
    }

    /// Build a single "Painted" layer from an existing flat design (migration from v1).
    static func from(_ flat: PerKeyColors) -> LayerStack {
        var painted = [Int: RGB]()
        for k in KeyLayout.s98.keys { painted[k.index] = flat[k.index] }
        let layer = LightLayer(name: "My design", keys: Set(KeyLayout.s98.keys.map(\.index)), fill: .painted, painted: painted)
        return LayerStack(layers: [layer], base: .black)
    }
}

/// Named key groups for quick selection.
enum KeyGroups {
    static let layout = KeyLayout.s98
    static func indices(_ names: Set<String>) -> Set<Int> { Set(layout.keys.filter { names.contains($0.name) }.map(\.index)) }
    static func matching(_ f: (KeyCap) -> Bool) -> Set<Int> { Set(layout.keys.filter(f).map(\.index)) }

    static let all: [(String, Set<Int>)] = {
        let letters = matching { $0.name.count == 5 && $0.name.last!.isLetter }
        let numbers = matching { $0.name.count == 5 && $0.name.last!.isNumber }
        let fRow = matching { $0.name == "KEY_ESC" || $0.name.range(of: #"^KEY_F\d+$"#, options: .regularExpression) != nil }
        let numpad = matching { $0.name.hasPrefix("KEY_NUM") }
        let arrows = matching { $0.name.hasSuffix("Arrow") }
        let mods = matching { ["KEY_L_SHIFT", "KEY_R_SHIFT", "KEY_L_CTRL", "KEY_R_CTRL", "KEY_L_ALT", "KEY_R_ALT", "KEY_L_WIN",
                               "KEY_Fn1", "KEY_CAPSLOCK", "KEY_TAB"].contains($0.name) }
        let wasd = indices(["KEY_W", "KEY_A", "KEY_S", "KEY_D"])
        let editing = indices(["KEY_DEL", "KEY_HOME", "KEY_PGUP", "KEY_PGDN", "KEY_Backspace", "KEY_ENTER", "KEY_SPACEBAR"])
        return [("Letters", letters), ("Numbers", numbers), ("F-row", fRow), ("Modifiers", mods), ("Arrows", arrows),
                ("WASD", wasd), ("Numpad", numpad), ("Editing", editing)]
    }()
}

/// LEDs respond linearly, screen colours are gamma-encoded: convert so a colour picked on
/// screen looks the same on the keys (checked with the Mac's camera: purple looked pink without it).
enum LEDColor {
    static func corrected(_ c: RGB, enabled: Bool) -> RGB {
        guard enabled else { return c }
        func g(_ v: UInt8) -> UInt8 { UInt8((pow(Double(v) / 255, 2.2) * 255).rounded()) }
        return RGB(g(c.r), g(c.g), g(c.b))
    }
    static func corrected(_ p: PerKeyColors, enabled: Bool) -> PerKeyColors {
        var out = p
        for i in 0..<out.colours.count { out.colours[i] = corrected(p.colours[i], enabled: enabled) }
        return out
    }
    static func corrected(_ t: EffectColorTable, enabled: Bool) -> EffectColorTable {
        var out = t
        out.colours = t.colours.map { $0.map { corrected($0, enabled: enabled) } }
        return out
    }
}
