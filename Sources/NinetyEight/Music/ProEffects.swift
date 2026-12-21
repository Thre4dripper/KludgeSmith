import Foundation
import SwiftUI
import S98Kit

/// Effect patterns used by professional / well-regarded audio-reactive lighting (LedFx,
/// scottlawsonbc's audio-reactive-led-strip, WLED Sound Reactive, Nanoleaf's samples),
/// re-implemented for a 6 × 21 keyboard, plus an "Auto Show" director that picks scenes by
/// song section and only changes them on 8-bar boundaries (like DJ lighting autoloops).
final class ProEffects {
    struct Key { let index: Int; let nx: Double; let ny: Double; let col: Int; let row: Int; let dc: Double }
    private struct C3 {
        var r = 0.0, g = 0.0, b = 0.0
        static func + (a: C3, b: C3) -> C3 { C3(r: a.r + b.r, g: a.g + b.g, b: a.b + b.b) }
        static func * (a: C3, k: Double) -> C3 { C3(r: a.r * k, g: a.g * k, b: a.b * k) }
        init(r: Double = 0, g: Double = 0, b: Double = 0) { self.r = r; self.g = g; self.b = b }
        init(_ c: RGB) { r = Double(c.r) / 255; g = Double(c.g) / 255; b = Double(c.b) / 255 }
        var rgb: RGB { RGB(UInt8(min(1, max(0, r)) * 255), UInt8(min(1, max(0, g)) * 255), UInt8(min(1, max(0, b)) * 255)) }
        func maxed(_ o: C3) -> C3 { C3(r: max(r, o.r), g: max(g, o.g), b: max(b, o.b)) }
    }

    let keys: [Key]
    private let half = 11

    // state
    private var energyBars: [[Double]] = [[0, 0, 0], [0, 0, 0]]
    private var energyShift = 0.0
    private var scroll: [[C3]]                     // [side][column from centre]
    private var scrollAcc = 0.0
    private var drops: [(x: Double, y: Double, born: Double, c: C3)] = []
    private var rainBase: [Double] = [0, 0, 0]
    private var stars: [(x: Double, y: Double, vx: Double, vy: Double, born: Double, c: C3, b: Double)] = []
    private var starMax = [Double](repeating: 0.1, count: Analyzer.bandCount)
    private var starMin = [Double](repeating: 0, count: Analyzer.bandCount)
    private var starLast = [Double](repeating: -1, count: Analyzer.bandCount)
    private var sparks: [Int: Double] = [:]
    private var powerBass = 0.0
    private var waterfall: [(hue: Double, rows: [Double])] = []
    private var barHue = 0.0
    private var lastBarBeat = -1
    private var strobe = 0.0
    private var lastStrobe = -10.0
    private var rng = SystemRandomNumberGenerator()

    // auto show
    private(set) var scene: MusicSettings.Mode = .energy
    private var sceneStartBeat = 0
    private var sceneStartTime = 0.0
    private var grooveIndex = 0
    private var appliedSection: AnalysisFrame.Section = .groove
    private static let grooveScenes: [MusicSettings.Mode] = [.power, .bpmBar, .stars, .spectrum, .wavelength, .waterfall]

    init(keys: [Key]) {
        self.keys = keys
        scroll = [Array(repeating: C3(), count: 11), Array(repeating: C3(), count: 11)]
    }

    // MARK: Entry

    /// Returns colours for every key, or nil if `mode` isn't one of the pro patterns.
    func render(_ mode: MusicSettings.Mode, _ s: MusicSettings, f: AnalysisFrame, fl: AnalysisFrame?, fr: AnalysisFrame?,
                time: Double, dt: Double, spectrum: () -> PerKeyColors) -> PerKeyColors? {
        let stereo = fl != nil && fr != nil
        func pal(_ t: Double) -> C3 { C3(s.colour(t)) }
        var out = [Int: C3]()

        switch mode {
        case .autoShow:
            directScene(f, time: time)
            var sub: PerKeyColors?
            switch scene {
            case .spectrum: sub = spectrum()
            default: sub = render(scene, s, f: f, fl: fl, fr: fr, time: time, dt: dt, spectrum: spectrum)
            }
            guard var res = sub else { return nil }
            // drop: kick strobes (≥ 333 ms apart when reducing flashing) + hi-hat sparkles
            if f.section == .drop {
                if f.kick, time - lastStrobe >= (s.reduceFlashing ? 0.34 : 0.2) { strobe = 1; lastStrobe = time }
                if f.hat { for _ in 0..<4 { if let k = keys.randomElement(using: &rng) { sparks[k.index] = 1 } } }
            }
            strobe *= pow(0.5, dt * 30)
            sparks = sparks.mapValues { $0 * pow(0.72, dt * 30) }.filter { $0.value > 0.05 }
            if f.section == .breakdown { for i in 0..<res.colours.count { res.colours[i] = scaled(res.colours[i], 0.7) } }
            for k in keys {
                var c = C3(res[k.index])
                if strobe > 0.02 { c = c + safeWhite(s) * (strobe * (s.reduceFlashing ? 0.45 : 0.8)) }
                if let sp = sparks[k.index] { c = c.maxed(C3(r: sp, g: sp, b: sp)) }
                res[k.index] = c.rgb
            }
            return res

        case .energy:
            // three additive bars from the centre: lows, mids, highs (LedFx/scottlawsonbc "energy")
            if f.volumeBeat { energyShift = (energyShift + 0.08).truncatingRemainder(dividingBy: 1) }
            for side in 0..<2 {
                let fr2 = stereo ? (side == 0 ? fl! : fr!) : f
                let target = [Double(fr2.lows), Double(fr2.mids), Double(fr2.highs)]
                for i in 0..<3 { efStep(&energyBars[side][i], target[i], rise: 0.6, decay: 0.35, dt: dt) }
            }
            for k in keys {
                let side = k.nx < 0.5 ? 0 : 1
                var c = C3()
                for i in 0..<3 {
                    let len = min(1, energyBars[side][i] * 1.9)
                    let edge = max(0, min(1, (len - k.dc) / 0.08 + 1))
                    if edge > 0 { c = c + pal((Double(i) * 0.5 + energyShift).truncatingRemainder(dividingBy: 1)) * edge }
                }
                out[k.index] = c * (0.85 + 0.15 * (k.ny))
            }

        case .scroll:
            // colours born at the centre ripple outwards and fade (LedFx "scroll")
            scrollAcc += dt * 14              // columns per second
            let steps = Int(scrollAcc); scrollAcc -= Double(steps)
            for side in 0..<2 {
                let fr2 = stereo ? (side == 0 ? fl! : fr!) : f
                let thirds = thirdMax(fr2.level)
                let inject = pal(0) * pow(thirds[0], 2) + pal(0.5) * pow(thirds[1], 2) + pal(1) * pow(thirds[2], 2)
                for _ in 0..<steps { scroll[side].insert(C3(), at: 0); scroll[side].removeLast() }
                for i in 0..<half { scroll[side][i] = scroll[side][i] * pow(0.94, dt * 30) }
                scroll[side][0] = scroll[side][0].maxed(inject * 1.4)
            }
            for k in keys {
                let side = k.nx < 0.5 ? 0 : 1
                let col = min(half - 1, Int(k.dc * Double(half)))
                out[k.index] = scroll[side][col] * (1 - 0.18 * abs(Double(k.row) - 2.5) / 2.5)
            }

        case .wavelength:
            // LedFx "wavelength": each column is a band (bass in the middle, treble at the edges),
            // coloured by position, brightness from its level kicked up by punch, lit outward from the middle row
            for k in keys {
                let fr2 = stereo ? (k.nx < 0.5 ? fl! : fr!) : f
                let band = min(Analyzer.bandCount - 1, Int(k.dc * Double(Analyzer.bandCount - 1) + 0.5))
                let v = min(1.2, Double(fr2.level[band]) * 0.8 + Double(fr2.punch[band]) * 0.9)
                let rowDist = abs(Double(k.row) - 2.5) / 2.5
                let fill = max(0, min(1, (v * 1.25 - rowDist * 0.9) / 0.25 + 0.3))
                out[k.index] = pal(k.dc) * (fill * min(1, 0.35 + v))
            }

        case .power:
            // gradient backdrop, bass bar rising from the bottom, onsets whiten random keys
            efStep(&powerBass, Double(f.beatRange * 0.6 + f.bass * 0.6), rise: 0.8, decay: 0.1, dt: dt)
            for (hit, count) in [(f.kick, 5), (f.snare, 4), (f.hat, 3)] where hit {
                for _ in 0..<count { if let k = keys.randomElement(using: &rng) { sparks[k.index] = 1 } }
            }
            sparks = sparks.mapValues { $0 * pow(0.72, dt * 30) }.filter { $0.value > 0.05 }
            for k in keys {
                var c = pal((k.nx + time * 0.03).truncatingRemainder(dividingBy: 1)) * 0.2
                let up = 1 - k.ny
                if up < powerBass * 1.2 { c = c + pal(0.1) * min(1, (powerBass * 1.2 - up) / 0.2 + 0.4) }
                if let sp = sparks[k.index] { c = c.maxed(C3(r: sp, g: sp, b: sp)) }
                out[k.index] = c
            }

        case .rain:
            // a sudden rise in lows / mids / highs drops a ripple on a random key
            let th = [0.1, 0.05, 0.1]
            let x = thirdMax(f.level)
            for i in 0..<3 {
                let fresh = x[i] - rainBase[i]
                efStep(&rainBase[i], x[i], rise: 0.99, decay: 0.5, dt: dt)
                if fresh > th[i], drops.count < 24, let k = keys.randomElement(using: &rng) {
                    let c = i == 2 ? pal(1) + C3(r: 0.3, g: 0.3, b: 0.3) : pal(Double(i) * 0.5)
                    drops.append((k.nx, k.ny, time, c))
                }
            }
            drops.removeAll { time - $0.born > 0.7 }
            for k in keys {
                var c = C3()
                for d in drops {
                    let age = time - d.born, r = age * 0.42
                    let dist = hypot(k.nx - d.x, (k.ny - d.y) * 0.55)
                    let ring = exp(-pow((dist - r) / 0.035, 2)) * (1 - age / 0.7)
                    let core = age < 0.12 && dist < 0.03 ? 1.0 : 0
                    c = c.maxed(d.c * max(ring, core))
                }
                out[k.index] = c
            }

        case .stars:
            // Nanoleaf-style frequency stars: a band jumping above its recent floor launches a moving light
            for b in 0..<Analyzer.bandCount {
                let p = Double(f.level[b])
                starMax[b] = max(p, starMax[b] * pow(0.5, dt / 4))
                starMin[b] = min(p, starMin[b] + dt * 0.3)
                if p > starMin[b] + 0.7 * starMax[b], p > 0.25, time - starLast[b] > 0.15, stars.count < 30 {
                    starLast[b] = time; starMin[b] = p
                    stars.append(((Double(b) + 0.5) / Double(Analyzer.bandCount), Double.random(in: 0.6...1, using: &rng),
                                  Double.random(in: -0.08...0.08, using: &rng), -Double.random(in: 0.5...0.9, using: &rng), time,
                                  pal(Double(b) / Double(Analyzer.bandCount - 1)), 0.2 + 0.8 * min(1, p / max(0.01, starMax[b]))))
                }
            }
            stars.removeAll { time - $0.born > 1.0 }
            for k in keys {
                var c = C3()
                for st in stars {
                    let age = time - st.born
                    let x = st.x + st.vx * age, y = st.y + st.vy * age
                    let d = hypot(k.nx - x, (k.ny - y) * 0.55)
                    c = c.maxed(st.c * (st.b * exp(-pow(d / 0.03, 2)) * (1 - age)))
                }
                out[k.index] = c
            }

        case .waterfall:
            // WLED waterfall: colour from the dominant pitch, rows by band, history scrolls left
            // colour from the dominant pitch on a log scale, 80 Hz → start of the palette, 2 kHz → end
            let hue = f.pitchHz > 0 ? min(1, max(0, (log10(f.pitchHz) - log10(80)) / (log10(2000) - log10(80)))) : 0.5
            let rows = (0..<6).map { r -> Double in
                let lo = r * Analyzer.bandCount / 6, hi = max(lo + 1, (r + 1) * Analyzer.bandCount / 6)
                return Double(f.level[lo..<hi].max() ?? 0)
            }
            waterfall.append((hue, rows)); if waterfall.count > 21 { waterfall.removeFirst() }
            for k in keys {
                let i = waterfall.count - 1 - (20 - k.col)
                guard i >= 0 else { out[k.index] = C3(); continue }
                let w = waterfall[i]
                let v = w.rows[5 - k.row]
                out[k.index] = pal(w.hue) * (0.04 + pow(v, 1.2) * 0.96)
            }

        case .bpmBar:
            // a bar wipes in on one beat and out on the next, hue steps every two beats (LedFx "BPM bar")
            let o = f.bpm > 0 ? f.phase : fallbackPhase(time)
            if f.beatCount != lastBarBeat {
                if f.beatCount % 2 == 0 { barHue = (barHue + 0.125).truncatingRemainder(dividingBy: 1) }
                lastBarBeat = f.beatCount
            }
            let x = 1 - pow(1 - o, 2)
            let energy = Double(f.lows + f.mids + f.highs) / 3
            for k in keys {
                let lit = f.beatCount % 2 == 0 ? k.nx <= x : k.nx > x
                let edge = lit ? 1.0 : 0.08
                out[k.index] = pal(barHue) * (edge * (0.45 + 0.55 * min(1, energy * 1.6)))
            }

        case .bpmStrobe:
            // beat-locked strobe envelope (bright on the beat, decaying across it). Reduce flashing:
            // only beats 1 and 3 ("*.*." mask), softer depth, and never a saturated red.
            let o = f.bpm > 0 ? f.phase : fallbackPhase(time)
            let env = pow(1 - o, 3)
            let onBeat = !s.reduceFlashing || f.beatInBar % 2 == 0
            let depth = s.reduceFlashing ? 0.6 : 1.0
            let b = onBeat ? (1 - depth) + depth * env : (1 - depth)
            var c = pal(Double(f.beatInBar) / 4)
            if s.reduceFlashing { c = unRed(c) }
            for k in keys { out[k.index] = c * b }

        default:
            return nil
        }

        var res = PerKeyColors(fill: .black)
        for (i, c) in out { res[i] = c.rgb }
        return res
    }

    /// Current Auto Show scene, for the UI.
    var sceneName: String { scene.rawValue }

    // MARK: Auto Show director

    /// Like DJ lighting autoloops: a drop switches at once; otherwise scenes only change on a
    /// downbeat, when the section changes or after 8 bars. Without a tempo, every 20 s.
    private func directScene(_ f: AnalysisFrame, time: Double) {
        if f.section == .drop && appliedSection != .drop {
            scene = [.energy, .scroll][grooveIndex % 2]
            appliedSection = .drop; sceneStartBeat = f.beatCount; sceneStartTime = time
            return
        }
        let due: Bool
        if f.bpm > 0 {
            due = f.beatInBar == 0 && f.beatCount != sceneStartBeat && (f.section != appliedSection || f.beatCount - sceneStartBeat >= 32)
        } else {
            due = f.section != appliedSection || time - sceneStartTime >= 20
        }
        guard due else { return }
        switch f.section {
        case .drop: scene = [.energy, .scroll][grooveIndex % 2]
        case .buildup: scene = .rain
        case .breakdown: scene = .wavelength
        case .groove:
            grooveIndex += 1
            scene = Self.grooveScenes[grooveIndex % Self.grooveScenes.count]
        }
        appliedSection = f.section; sceneStartBeat = f.beatCount; sceneStartTime = time
    }

    // MARK: Helpers

    private func thirdMax(_ level: [Float]) -> [Double] {
        let n = level.count, a = Int(Double(n) * 0.2), b = Int(Double(n) * 0.5)
        return [Double(level[0..<a].max() ?? 0), Double(level[a..<b].max() ?? 0), Double(level[b..<n].max() ?? 0)]
    }

    private func efStep(_ v: inout Double, _ target: Double, rise: Double, decay: Double, dt: Double) {
        let a = target > v ? rise : decay
        v += (target - v) * (1 - pow(1 - a, dt * 60))
    }

    private func fallbackPhase(_ time: Double) -> Double { (time * 2).truncatingRemainder(dividingBy: 1) }   // 120 BPM

    /// Flash colour that is never saturated red (photosensitivity guidance).
    private func safeWhite(_ s: MusicSettings) -> C3 {
        unRed(C3(s.colour(0.5))) * 0.5 + C3(r: 0.5, g: 0.5, b: 0.5)
    }

    private func unRed(_ c: C3) -> C3 {
        let sum = c.r + c.g + c.b
        return sum > 0 && c.r / sum >= 0.8 ? c * 0.5 + C3(r: 0.5, g: 0.42, b: 0.35) : c
    }

    private func scaled(_ c: RGB, _ f: Double) -> RGB {
        RGB(UInt8(Double(c.r) * f), UInt8(Double(c.g) * f), UInt8(Double(c.b) * f))
    }
}
