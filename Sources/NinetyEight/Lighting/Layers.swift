import Foundation
import SwiftUI
import S98Kit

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
