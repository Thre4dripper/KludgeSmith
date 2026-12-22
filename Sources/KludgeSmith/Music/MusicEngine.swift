import Foundation
import SwiftUI
import S98Kit

/// A microphone placed on a key.
struct MicPlacement: Codable, Equatable, Identifiable {
    var uid: String
    var name: String
    var keyIndex: Int
    var enabled = true
    var id: String { uid }
}

struct MusicSettings: Codable, Equatable {
    enum Mode: String, Codable, CaseIterable, Identifiable {
        case autoShow = "Auto Show", energy = "Energy", scroll = "Scroll", power = "Power", rain = "Rain", stars = "Stars",
             bpmBar = "BPM Bar", bpmStrobe = "BPM Strobe",
             spectrum = "Spectrum", waterfall = "Waterfall", wavelength = "Wavelength", radial = "Radial EQ",
             rainbow = "Rainbow EQ", mirror = "Mirror", fire = "Fire", bassWave = "Bass Wave",
             speakers = "Speakers", speakerEQ = "Speaker EQ", pulse = "Pulse", ripple = "Ripple", sparkle = "Sparkle"

        enum Group: String, CaseIterable, Identifiable {
            case show = "Light show", bars = "Bars & waves", space = "Beats & space"
            var id: String { rawValue }
            var note: String {
                switch self {
                case .show: "Patterns from pro audio-reactive lighting, driven by drum hits and the song's tempo"
                case .bars: "Equalisers and scrolling spectrums"
                case .space: "Effects that come from the speakers and spread across the board"
                }
            }
        }
        var group: Group {
            switch self {
            case .autoShow, .energy, .scroll, .power, .rain, .stars, .bpmBar, .bpmStrobe: .show
            case .spectrum, .waterfall, .wavelength, .radial, .rainbow, .mirror, .fire, .bassWave: .bars
            case .speakers, .speakerEQ, .pulse, .ripple, .sparkle: .space
            }
        }
        /// Drawn by ProEffects.
        var isPro: Bool {
            switch self {
            case .autoShow, .energy, .scroll, .power, .rain, .stars, .bpmBar, .bpmStrobe, .waterfall, .wavelength: true
            default: false
            }
        }
        var id: String { rawValue }
        var symbol: String {
            switch self {
            case .autoShow: "wand.and.stars"
            case .energy: "bolt.fill"
            case .scroll: "arrow.left.and.right.circle.fill"
            case .power: "bolt.horizontal.fill"
            case .rain: "cloud.rain.fill"
            case .stars: "star.fill"
            case .bpmBar: "metronome.fill"
            case .bpmStrobe: "rays"
            case .speakers: "hifispeaker.2.fill"
            case .speakerEQ: "speaker.wave.3.fill"
            case .spectrum: "chart.bar.fill"
            case .waterfall: "waveform.path.ecg.rectangle.fill"
            case .wavelength: "waveform"
            case .radial: "circle.circle.fill"
            case .sparkle: "sparkles"
            case .bassWave: "water.waves"
            case .rainbow: "rainbow"
            case .mirror: "arrow.left.and.right.righttriangle.left.righttriangle.right.fill"
            case .pulse: "heart.fill"
            case .ripple: "dot.radiowaves.left.and.right"
            case .fire: "flame.fill"
            }
        }
        var subtitle: String {
            switch self {
            case .autoShow: "Scenes follow drops and build-ups"
            case .energy: "Lows, mids, highs burst outward"
            case .scroll: "Sound ripples out from the middle"
            case .power: "Bass rises, drums spark keys"
            case .rain: "Every hit drops a ripple"
            case .stars: "Notes launch shooting stars"
            case .bpmBar: "A bar wipes across each beat"
            case .bpmStrobe: "Pulses locked to the tempo"
            case .speakers: "Two speakers glow and boom"
            case .speakerEQ: "Sound waves from each speaker"
            case .spectrum: "EQ bars with falling peaks"
            case .waterfall: "Pitch-coloured history scrolls"
            case .wavelength: "Punch per band, bass centred"
            case .radial: "Bursts out from the centre"
            case .sparkle: "Sparks fly on every beat"
            case .bassWave: "Bass rolls across as a wave"
            case .rainbow: "Every key, its own band"
            case .mirror: "Bass in the middle"
            case .pulse: "Whole board on the beat"
            case .ripple: "Rings on every beat"
            case .fire: "Flames to the music"
            }
        }
        init(from decoder: Decoder) throws {
            let raw = try decoder.singleValueContainer().decode(String.self)
            if raw == "Spectrogram" { self = .waterfall; return }          // renamed
            guard let m = Mode(rawValue: raw) else {
                throw DecodingError.dataCorruptedError(in: try decoder.singleValueContainer(), debugDescription: "unknown mode \(raw)")
            }
            self = m
        }
    }
    enum Palette: String, Codable, CaseIterable, Identifiable {
        case neon = "Neon", fire = "Fire", ocean = "Ocean", rainbow = "Rainbow", aurora = "Aurora", accent = "Accent"
        var id: String { rawValue }
    }

    var source: AudioCapture.Source = .system
    var mode: Mode = .autoShow
    var palette: Palette = .neon
    var accent = RGB(120, 90, 255)
    var sensitivity: Double = 1.0
    var smoothing: Double = 0.65
    /// Left speaker drives the left half of the keyboard, right speaker the right half.
    var stereo = true
    /// Microphones placed on keys ("Mics on keyboard" source).
    var mics: [MicPlacement] = []
    // Effects applied on top of every mode
    var colorShift = true
    var shiftSpeed: Double = 0.35          // 0…1
    var beatFlash: Double = 0.5            // 0…1
    var dynamics = true
    /// Photosensitivity guard (WCAG 2.3.1): whole-board flashes at most 3 per second, softer strobes, no red strobes.
    var reduceFlashing = true
    /// Virtual speaker positions on the keyboard (matrix index; -1 = default spot).
    var speakerL = -1
    var speakerR = -1

    init() {}
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let d = MusicSettings()
        func v<T: Decodable>(_ k: CodingKeys, _ def: T) -> T { (try? c.decodeIfPresent(T.self, forKey: k)) ?? def }
        source = v(.source, d.source); mode = v(.mode, d.mode); palette = v(.palette, d.palette)
        accent = v(.accent, d.accent); sensitivity = v(.sensitivity, d.sensitivity); smoothing = v(.smoothing, d.smoothing)
        stereo = v(.stereo, d.stereo); mics = v(.mics, d.mics)
        colorShift = v(.colorShift, d.colorShift); shiftSpeed = v(.shiftSpeed, d.shiftSpeed)
        beatFlash = v(.beatFlash, d.beatFlash); dynamics = v(.dynamics, d.dynamics)
        speakerL = v(.speakerL, d.speakerL); speakerR = v(.speakerR, d.speakerR)
        reduceFlashing = v(.reduceFlashing, d.reduceFlashing)
    }

    /// Colour along the palette, t in 0…1.
    func colour(_ t: Double) -> RGB {
        let t = max(0, min(1, t))
        func lerp(_ stops: [RGB]) -> RGB {
            let x = t * Double(stops.count - 1), i = min(stops.count - 2, Int(x))
            return LightLayer.mix(stops[i], stops[i + 1], x - Double(i))
        }
        switch palette {
        case .neon: return lerp([RGB(0, 220, 255), RGB(120, 60, 255), RGB(255, 40, 200)])
        case .fire: return lerp([RGB(255, 20, 0), RGB(255, 110, 0), RGB(255, 220, 40)])
        case .ocean: return lerp([RGB(0, 40, 255), RGB(0, 170, 255), RGB(80, 255, 220)])
        case .rainbow: return RGB(Color(hue: t * 0.85, saturation: 1, brightness: 1))
        case .aurora: return lerp([RGB(0, 255, 140), RGB(0, 180, 255), RGB(170, 60, 255)])
        case .accent: return LightLayer.mix(accent, RGB(255, 255, 255), t * 0.35)
        }
    }
}

/// Loudness and brightness of one microphone, updated from its audio thread.
final class VoiceMeter: @unchecked Sendable {
    private let lock = NSLock()
    private var rms: Float = 0
    private var zcr: Float = 0
    private var peak: Float = 0.01
    private var avg: Float = 0
    private(set) var level: Float = 0
    private(set) var pitch: Float = 0       // 0 = low/dark voice, 1 = bright/hissy
    private(set) var onset = false

    func push(_ s: [Float]) {
        guard !s.isEmpty else { return }
        var sum: Float = 0, crossings = 0
        for i in 0..<s.count {
            sum += s[i] * s[i]
            if i > 0, (s[i] >= 0) != (s[i - 1] >= 0) { crossings += 1 }
        }
        lock.lock()
        rms = max(rms * 0.5, sqrt(sum / Float(s.count)))
        zcr = Float(crossings) / Float(s.count)
        lock.unlock()
    }

    /// Call once per frame.
    func update(sensitivity: Float) {
        lock.lock(); let r = rms, z = zcr; rms *= 0.6; lock.unlock()
        peak = max(r, peak * 0.996, 0.003)
        let db = 20 * log10(max(r, 1e-7) / peak)
        let range: Float = 30 / max(0.4, sensitivity)
        let target = r < 0.0008 ? 0 : max(0, min(1, (db + range) / range))   // noise gate
        level = target > level ? level + (target - level) * 0.7 : level * 0.82
        pitch = pitch * 0.8 + min(1, z * 6) * 0.2
        onset = level > 0.35 && level > avg + 0.22
        avg = avg * 0.9 + level * 0.1
    }
}

/// Turns band levels into per-key colours. Stateful (peaks, history, sparks), called ~30×/s.
final class MusicVisualizer {
    struct Voice { let nx: Double; let ny: Double; let level: Double; let pitch: Double; let onset: Bool }
    struct Input {
        var levels: [Float]
        var left: [Float]? = nil          // per-band levels per channel when stereo
        var right: [Float]? = nil
        var bass: Float = 0
        var bassL: Float = 0
        var bassR: Float = 0
        var beat = false
        var beatL = false
        var beatR = false
        var voices: [Voice] = []
        /// Full analysis (drums, tempo, sections) for the pro patterns; per channel when stereo.
        var pro = AnalysisFrame()
        var proL: AnalysisFrame? = nil
        var proR: AnalysisFrame? = nil

        init(levels: [Float], left: [Float]? = nil, right: [Float]? = nil, bass: Float = 0, bassL: Float = 0, bassR: Float = 0,
             beat: Bool = false, beatL: Bool = false, beatR: Bool = false, voices: [Voice] = []) {
            self.levels = levels; self.left = left; self.right = right; self.bass = bass; self.bassL = bassL; self.bassR = bassR
            self.beat = beat; self.beatL = beatL; self.beatR = beatR; self.voices = voices
        }

        /// From analyser frames (mono, plus left/right when stereo).
        init(_ m: AnalysisFrame, left l: AnalysisFrame? = nil, right r: AnalysisFrame? = nil) {
            func bass(_ f: AnalysisFrame) -> Float { min(1, f.beatRange * 0.6 + f.bass * 0.4) }
            func beat(_ f: AnalysisFrame) -> Bool { f.kick || f.volumeBeat }
            self.init(levels: m.level, left: l?.level, right: r?.level, bass: bass(m), bassL: l.map(bass) ?? 0, bassR: r.map(bass) ?? 0,
                      beat: beat(m), beatL: l.map(beat) ?? false, beatR: r.map(beat) ?? false)
            pro = m; proL = l; proR = r
        }
    }

    private struct KeyPos { let index: Int; let nx: Double; let ny: Double; let col: Int; let row: Int }
    private let keys: [KeyPos]
    let positions: [Int: (Double, Double)]
    private let cols = 21, rows = 6
    private var ripples: [(start: Double, hue: Double, x: Double, y: Double)] = []
    private var pulsePhase = 0.0
    private var peaks = [Double](repeating: 0, count: 21)
    private var peakHold = [Double](repeating: 0, count: 21)
    private var peaksR = [Double](repeating: 0, count: 21)
    private var peakHoldR = [Double](repeating: 0, count: 21)
    private var bassHistory: [(Double, Double)] = []
    private var sparks: [Int: (born: Double, hue: Double)] = [:]
    private var rng = SystemRandomNumberGenerator()
    private var hueOffset = 0.0
    private var flash = 0.0
    private var lastTime = 0.0
    private var loud = 0.0
    private var exposure = 1.0
    private var recentPeak = 0.5
    private var lastFlashAt = -10.0
    private let proFX: ProEffects
    /// Scene Auto Show is playing right now (nil in other modes).
    private(set) var sceneName: String?

    init(layout: KeyLayout = .s98) {
        let b = layout.bounds
        keys = layout.keys.map { k in
            let nx = (k.x + k.w / 2 - b.minX) / b.width, ny = (k.y + k.h / 2 - b.minY) / b.height
            return KeyPos(index: k.index, nx: nx, ny: ny, col: min(20, Int(nx * 21)), row: min(5, Int(ny * 6)))
        }
        positions = Dictionary(uniqueKeysWithValues: keys.map { ($0.index, ($0.nx, $0.ny)) })
        proFX = ProEffects(keys: keys.map { .init(index: $0.index, nx: $0.nx, ny: $0.ny, col: $0.col, row: $0.row, dc: min(1, abs($0.nx - 0.5) * 2)) })
    }

    /// Key nearest to a normalised position.
    func nearestKey(_ x: Double, _ y: Double) -> Int {
        keys.min { hypot($0.nx - x, ($0.ny - y) * 0.55) < hypot($1.nx - x, ($1.ny - y) * 0.55) }?.index ?? 0
    }
    static let defaultSpeakerSpots = ((0.2, 0.55), (0.8, 0.55))

    /// Normalised positions of the two virtual speakers.
    func speakerSpots(_ s: MusicSettings) -> ((Double, Double), (Double, Double)) {
        let l = positions[s.speakerL] ?? Self.defaultSpeakerSpots.0
        let r = positions[s.speakerR] ?? Self.defaultSpeakerSpots.1
        return (l, r)
    }

    /// Equaliser peak caps (WLED GEQ style): jump to a new high, hold ~0.25 s, then fall one row every ~150 ms.
    private static func fall(_ peaks: inout [Double], _ hold: inout [Double], _ levels: [Float], dt: Double) {
        for i in 0..<min(levels.count, peaks.count) {
            let lv = Double(levels[i])
            if lv >= peaks[i] { peaks[i] = lv; hold[i] = 0.25 }
            else if hold[i] > 0 { hold[i] -= dt }
            else { peaks[i] = max(lv, peaks[i] - dt / 0.15 / 6) }
        }
    }

    /// Neighbour smoothing for bar displays (a band borrows a little from its neighbours).
    private static func smoothBars(_ a: [Float]) -> [Float] {
        let n = a.count
        return (0..<n).map { i in (7 * a[i] + 3 * a[max(0, i - 1)] + 3 * a[min(n - 1, i + 1)]) / 13 }
    }

    func frame(_ s: MusicSettings, _ inp: Input, time: Double) -> PerKeyColors {
        let dt = max(0, min(0.2, time - lastTime)); lastTime = time
        var out = render(s, inp, time: time, dt: dt)
        let energy = Double(inp.levels.reduce(0, +)) / Double(max(1, inp.levels.count))

        // Colour shift: drift around the wheel, jump ahead on beats.
        if s.colorShift {
            // Smooth drift only: beats stay brightness pulses instead of colour jumps.
            hueOffset += dt * (0.015 + s.shiftSpeed * 0.2)
            hueOffset = hueOffset.truncatingRemainder(dividingBy: 1)
        }
        // Beat flash: instant boost, exponential decay (~0.25 s).
        // Strobe-type modes make their own flashes; with Reduce flashing, whole-board flashes are
        // at least 333 ms apart (≤ 3 per second, WCAG 2.3.1) and softer.
        let strobes = s.source != .mics && (s.mode == .bpmStrobe || s.mode == .autoShow)
        if inp.beat, !strobes, time - lastFlashAt >= (s.reduceFlashing ? 0.34 : 0.1) {
            flash = max(flash, s.beatFlash * (s.reduceFlashing ? 0.7 : 1)); lastFlashAt = time
        }
        flash *= exp(-dt * 9)
        // Dynamics: brightness follows loudness, slowly.
        loud += (energy - loud) * min(1, dt * 4)
        // Auto-exposure: modes that light fewer keys or softer colours get boosted so every mode
        // reads about as bright as Spectrum (target: lit keys averaging ~70% of full brightness).
        var litSum = 0.0, litCount = 0
        for c in out.colours where max(c.r, max(c.g, c.b)) > 25 { litSum += Double(max(c.r, max(c.g, c.b))) / 255; litCount += 1 }
        let mean = litCount > 0 ? litSum / Double(litCount) : 0
        // Follow the brightest moments of the last ~2 s, not every frame: the gaps between beats
        // stay dark, so pulses keep their punch while dim modes are still lifted overall.
        recentPeak = max(mean, recentPeak * exp(-dt / 2))
        let wanted = max(1, min(3.2, 0.85 / max(0.08, recentPeak)))
        exposure += (wanted - exposure) * min(1, dt * 1.5)
        let gain = exposure * (s.dynamics ? 0.65 + 0.5 * pow(min(1, loud * 1.8), 0.7) : 1) * (1 + flash * 0.6)
        let whiten = flash * 0.35
        for i in 0..<out.colours.count {
            var c = out.colours[i]
            if c.r == 0 && c.g == 0 && c.b == 0 { continue }
            if s.colorShift && hueOffset > 0.001 {
                let ns = NSColor(srgbRed: CGFloat(c.r) / 255, green: CGFloat(c.g) / 255, blue: CGFloat(c.b) / 255, alpha: 1)
                var h: CGFloat = 0, sat: CGFloat = 0, br: CGFloat = 0, a: CGFloat = 0
                ns.getHue(&h, saturation: &sat, brightness: &br, alpha: &a)
                let shifted = NSColor(hue: (h + CGFloat(hueOffset)).truncatingRemainder(dividingBy: 1), saturation: sat, brightness: br, alpha: 1)
                c = RGB(UInt8(clamping: Int(shifted.redComponent * 255)), UInt8(clamping: Int(shifted.greenComponent * 255)),
                        UInt8(clamping: Int(shifted.blueComponent * 255)))
            }
            func amp(_ v: UInt8) -> UInt8 { UInt8(clamping: Int(Double(v) * gain + (255 - Double(v)) * whiten * Double(v) / 255)) }
            out.colours[i] = RGB(amp(c.r), amp(c.g), amp(c.b))
        }
        return out
    }

    private func render(_ s: MusicSettings, _ inp: Input, time: Double, dt: Double) -> PerKeyColors {
        sceneName = nil
        if s.source != .mics, s.mode.isPro {
            let stereo = s.stereo && inp.proL != nil && inp.proR != nil
            let pro = proFX.render(s.mode, s, f: inp.pro, fl: stereo ? inp.proL : nil, fr: stereo ? inp.proR : nil, time: time, dt: dt,
                                   spectrum: { var s2 = s; s2.mode = .spectrum; return classic(s2, inp, time: time, dt: dt) })
            if s.mode == .autoShow { sceneName = proFX.sceneName }
            if let pro { return pro }
        }
        return classic(s, inp, time: time, dt: dt)
    }

    private func classic(_ s: MusicSettings, _ inp: Input, time: Double, dt: Double) -> PerKeyColors {
        var out = PerKeyColors(fill: .black)
        let levels = inp.levels
        let n = levels.count
        let stereo = s.stereo && inp.left != nil && inp.right != nil
        let L = inp.left ?? levels, R = inp.right ?? levels
        func lv(_ arr: [Float], _ x: Double) -> Double { Double(arr[min(n - 1, max(0, Int(x * Double(n))))]) }
        func scaled(_ c: RGB, _ f: Double) -> RGB {
            let f = max(0, min(1, f))
            return RGB(UInt8(Double(c.r) * f), UInt8(Double(c.g) * f), UInt8(Double(c.b) * f))
        }
        let energy = Double(levels.reduce(0, +)) / Double(max(1, n))
        let eL = Double(L.reduce(0, +)), eR = Double(R.reduce(0, +))
        let pan = stereo && eL + eR > 0.01 ? (eR - eL) / (eR + eL) : 0         // -1 left … +1 right
        let centreX = 0.5 + pan * 0.32

        let (spL, spR) = speakerSpots(s)
        if inp.beat { pulsePhase = (pulsePhase + 0.17).truncatingRemainder(dividingBy: 1) }
        if stereo {
            // each channel's beats burst from its own speaker
            if inp.beatL { ripples.append((time, 0.15, spL.0, spL.1)) }
            if inp.beatR { ripples.append((time, 0.85, spR.0, spR.1)) }
        } else if inp.beat {
            ripples.append((time, pulsePhase, centreX, 0.5))
        }
        for v in inp.voices where v.onset { ripples.append((time, v.pitch, v.nx, v.ny)) }
        ripples.removeAll { time - $0.start > 1.4 }
        let barsL = Self.smoothBars(stereo ? L : levels), barsR = Self.smoothBars(R)
        Self.fall(&peaks, &peakHold, barsL, dt: dt)
        if stereo { Self.fall(&peaksR, &peakHoldR, barsR, dt: dt) }
        bassHistory.append((Double(stereo ? inp.bassL : inp.bass), Double(stereo ? inp.bassR : inp.bass)))
        if bassHistory.count > cols * 2 { bassHistory.removeFirst() }
        if inp.beat {
            for _ in 0..<(8 + Int(energy * 20)) {
                // in stereo, sparks land on the louder side more often
                let side = Double.random(in: 0...1, using: &rng) < 0.5 + pan * 0.35
                let spot = side ? spR : spL
                let near = keys.filter { !stereo || hypot($0.nx - spot.0, ($0.ny - spot.1) * 0.55) < 0.3 }
                if let k = near.randomElement(using: &rng) {
                    sparks[k.index] = (time, Double.random(in: 0...1, using: &rng))
                }
            }
        }
        if Double(levels.suffix(4).reduce(0, +)) / 4 > 0.6, let k = keys.randomElement(using: &rng) {
            sparks[k.index] = (time, Double.random(in: 0...1, using: &rng))
        }
        sparks = sparks.filter { time - $0.value.born < 0.5 }

        // Voice-only rendering ("Mics on keyboard"): glow and ripples from each placed mic.
        if s.source == .mics {
            for k in keys {
                var best = RGB.black
                var bestV = 0.0
                for v in inp.voices {
                    let d = hypot(k.nx - v.nx, (k.ny - v.ny) * 0.55)
                    let glow = v.level * exp(-pow(d / (0.06 + v.level * 0.32), 2))
                    if glow > bestV { bestV = glow; best = s.colour(v.pitch) }
                }
                for r in ripples {
                    let radius = (time - r.start) * 0.9
                    let d = hypot(k.nx - r.x, (k.ny - r.y) * 0.55)
                    let w = exp(-pow((d - radius) / 0.05, 2)) * max(0, 1 - (time - r.start) / 1.4)
                    if w > bestV { bestV = w; best = LightLayer.mix(s.colour(r.hue), .white, 0.3) }
                }
                out[k.index] = scaled(best, max(0.03, bestV))
            }
            return out
        }

        for k in keys {
            let up = 1 - k.ny                     // 0 = bottom row, 1 = top row
            let isRight = k.nx >= 0.5
            let c: RGB
            switch s.mode {
            case .spectrum, .mirror:
                // Stereo: left half shows the left channel, right half the right channel.
                let arr = stereo && isRight ? barsR : barsL
                let x: Double
                if s.mode == .mirror { x = abs(k.nx - 0.5) * 2 }                    // bass in the middle
                else if stereo { x = isRight ? (k.nx - 0.5) * 2 : (0.5 - k.nx) * 2 } // bass at the centre line, treble at the edges
                else { x = k.nx }
                let band = min(n - 1, Int(x * Double(n)))
                let value = lv(arr, x)
                let peak = stereo && isRight ? peaksR[band] : peaks[band]
                let on = (value - up * 0.92) / 0.16
                if abs(peak - up) < 0.12 && peak > 0.15 && on <= 0 { c = LightLayer.mix(s.colour(up), .white, 0.55) }
                else { c = on > 0 ? scaled(s.colour(up), 0.35 + min(1, on) * 0.65) : scaled(s.colour(up), 0.05) }
            case .speakers:
                // Two speaker cones: glow grows with each channel's bass, treble shimmers at the rim.
                let bl = Double(stereo ? inp.bassL : inp.bass), br = Double(stereo ? inp.bassR : inp.bass)
                let hl = Double((stereo ? L : levels).suffix(6).reduce(0, +)) / 6, hr = Double((stereo ? R : levels).suffix(6).reduce(0, +)) / 6
                func cone(_ sp: (Double, Double), _ bass: Double, _ treble: Double, _ hue: Double) -> (Double, RGB) {
                    let d = hypot(k.nx - sp.0, (k.ny - sp.1) * 0.55)
                    let radius = 0.05 + bass * 0.26
                    let core = exp(-pow(d / max(0.02, radius), 2))
                    let rim = exp(-pow((d - radius - 0.04) / 0.035, 2)) * treble
                    let v = max(core, rim * 0.8)
                    return (v, LightLayer.mix(s.colour(hue), .white, rim > core ? 0.35 : 0))
                }
                let a = cone(spL, bl, hl, 0.2), b = cone(spR, br, hr, 0.8)
                var best = a.0 >= b.0 ? a : b
                for r in ripples {
                    let radius = (time - r.start) * 1.0
                    let d = hypot(k.nx - r.x, (k.ny - r.y) * 0.55)
                    let w = exp(-pow((d - radius) / 0.045, 2)) * max(0, 1 - (time - r.start) / 1.4)
                    if w > best.0 { best = (w, s.colour(r.hue)) }
                }
                c = scaled(best.1, max(0.06, best.0))
            case .speakerEQ:
                // Sound waves: distance from each speaker = frequency (bass at the cone, treble outward).
                func field(_ sp: (Double, Double), _ arr: [Float]) -> Double {
                    let d = hypot(k.nx - sp.0, (k.ny - sp.1) * 0.55) / 0.42
                    guard d < 1 else { return 0 }
                    return lv(arr, d) * (1 - d * 0.35)
                }
                let a = field(spL, stereo ? L : levels), b = field(spR, stereo ? R : levels)
                let d = min(hypot(k.nx - spL.0, (k.ny - spL.1) * 0.55), hypot(k.nx - spR.0, (k.ny - spR.1) * 0.55)) / 0.42
                c = scaled(s.colour(min(1, d)), 0.06 + pow(max(a, b), 1.1) * 0.94)
            case .radial:
                if stereo {
                    // two sound fields, one per speaker
                    let dl = min(1, hypot(k.nx - spL.0, (k.ny - spL.1) * 0.5) * 2.4), dr = min(1, hypot(k.nx - spR.0, (k.ny - spR.1) * 0.5) * 2.4)
                    let vl = lv(L, dl) * (1 - dl * 0.4), vr = lv(R, dr) * (1 - dr * 0.4)
                    c = scaled(s.colour(vl >= vr ? dl : dr), 0.14 + pow(max(vl, vr), 1.1) * 0.86)
                } else {
                    let d = min(1, hypot(k.nx - centreX, (k.ny - 0.5) * 0.5) * 2)
                    c = scaled(s.colour(d), 0.14 + pow(lv(levels, d), 1.1) * 0.86)
                }
            case .sparkle:
                let side = stereo ? (isRight ? (1 + pan) / 2 : (1 - pan) / 2) * 2 : 1
                let base = scaled(s.colour((k.nx + time * 0.05).truncatingRemainder(dividingBy: 1)), (0.06 + energy * 0.45) * min(1.4, side))
                if let sp = sparks[k.index] {
                    c = LightLayer.mix(base, LightLayer.mix(s.colour(sp.hue), .white, 0.4), max(0, 1 - (time - sp.born) / 0.5))
                } else { c = base }
            case .bassWave:
                // Stereo: each half rolls in from its own edge, driven by its own channel.
                let dist = stereo ? (isRight ? (1 - k.nx) * 2 : k.nx * 2) : (1 - k.nx)
                let delay = Int(min(1, dist) * Double(cols))
                let i = bassHistory.count - 1 - delay
                let h = i >= 0 ? (stereo ? (isRight ? bassHistory[i].1 : bassHistory[i].0) : bassHistory[i].0) : 0
                let f = max(0, min(1, (h * 1.15 - up) / 0.25 + 0.15))
                c = scaled(s.colour(k.nx), f)
            case .rainbow:
                let arr = stereo ? (isRight ? R : L) : levels
                let x = stereo ? (isRight ? (k.nx - 0.5) * 2 : (0.5 - k.nx) * 2) : k.nx
                c = scaled(s.palette == .accent ? s.colour(k.nx) : RGB(Color(hue: k.nx * 0.9, saturation: 1, brightness: 1)), 0.16 + pow(lv(arr, x), 0.9) * 0.84)
            case .pulse:
                if stereo {
                    // each speaker throbs with its own bass, fading with distance
                    let fl = exp(-pow(hypot(k.nx - spL.0, (k.ny - spL.1) * 0.55) / 0.38, 2))
                    let fr = exp(-pow(hypot(k.nx - spR.0, (k.ny - spR.1) * 0.55) / 0.38, 2))
                    let b = max(Double(inp.bassL) * fl, Double(inp.bassR) * fr)
                    c = scaled(s.colour(fl * Double(inp.bassL) >= fr * Double(inp.bassR) ? pulsePhase : (pulsePhase + 0.5).truncatingRemainder(dividingBy: 1)),
                               0.18 + 0.82 * pow(b, 1.0))
                } else {
                    c = scaled(s.colour(pulsePhase), 0.22 + 0.78 * pow(Double(inp.bass), 1.1))
                }
            case .ripple:
                var v = 0.0, hue = 0.0
                for r in ripples {
                    let radius = (time - r.start) * 1.1
                    let d = hypot(k.nx - r.x, (k.ny - r.y) * 0.55)
                    let w = exp(-pow((d - radius) / 0.07, 2)) * max(0, 1 - (time - r.start) / 1.4)
                    if w > v { v = w; hue = r.hue }
                }
                c = scaled(s.colour(hue), max(0.14 + 0.35 * Double(inp.bass), v))
            case .fire:
                let arr = stereo ? (isRight ? R : L) : levels
                let x = stereo ? (isRight ? (k.nx - 0.5) * 2 : (0.5 - k.nx) * 2) : k.nx
                let height = lv(arr, x) * 1.1 * (0.85 + 0.15 * sin(time * 17 + k.nx * 40))
                c = scaled(s.colour(1 - up), max(0, min(1, (height - up) / 0.35 + 0.2)))
            default:
                c = .black          // pro patterns are drawn by ProEffects
            }
            out[k.index] = c
        }
        return out
    }
}

/// Runs capture → analysis → colours → keyboard at 30 fps on a background queue.
@MainActor
@Observable
final class MusicEngine {
    var running = false
    var error: String?
    var fps = 0
    /// Latest frame and band levels for the on-screen preview (~15 fps).
    var preview = PerKeyColors(fill: .black)
    var levels = [Float](repeating: 0, count: Analyzer.bandCount)
    var balance: Double = 0                  // -1 left … +1 right
    var micLevels: [String: Float] = [:]

    private let capture = AudioCapture()
    /// Tempo, beat and song section (mono analyser), for the page header.
    var bpm: Double = 0
    var section: AnalysisFrame.Section = .groove
    var scene: String?
    var beatInBar = 0
    var beatCount = 0

    private let mono = Analyzer(), left = Analyzer(tempo: false), right = Analyzer(tempo: false)
    private let visualizer = MusicVisualizer()
    private let queue = DispatchQueue(label: "kludgesmith.music", qos: .userInteractive)
    private var timer: DispatchSourceTimer?
    private let shared = SharedState()

    private final class SharedState: @unchecked Sendable {
        let lock = NSLock()
        var settings = MusicSettings()
        var devices: [S98Device] = []
        var correction = true
        var meters: [String: VoiceMeter] = [:]
    }

    func update(settings: MusicSettings, devices: [S98Device], correction: Bool) {
        shared.lock.lock()
        shared.settings = settings; shared.devices = devices; shared.correction = correction
        shared.lock.unlock()
    }

    func start(settings: MusicSettings, devices: [S98Device], correction: Bool) {
        stop()
        update(settings: settings, devices: devices, correction: correction)
        mono.reset(); left.reset(); right.reset()
        let mono = self.mono, left = self.left, right = self.right, shared = self.shared
        capture.onStereo = { l, r, rate in
            var m = l
            for i in 0..<min(l.count, r.count) { m[i] = (l[i] + r[i]) / 2 }
            mono.push(m, sampleRate: rate); left.push(l, sampleRate: rate); right.push(r, sampleRate: rate)
        }
        // microphones placed on keys
        let placed = settings.mics.filter(\.enabled)
        let available = InputDevice.all()
        let devicesToOpen = placed.compactMap { p in available.first { $0.uid == p.uid } }
        shared.lock.lock()
        shared.meters = Dictionary(uniqueKeysWithValues: devicesToOpen.map { ($0.uid, VoiceMeter()) })
        let meters = shared.meters
        shared.lock.unlock()
        capture.onMic = { uid, samples, rate in
            meters[uid]?.push(samples)
            mono.push(samples, sampleRate: rate)
        }
        do {
            try capture.start(settings.source, mics: devicesToOpen)
        } catch {
            self.error = error.localizedDescription
            return
        }
        error = nil
        running = true
        let start = Date()
        var frames = 0, lastFpsAt = Date(), tick = 0
        let t = DispatchSource.makeTimerSource(queue: queue)
        t.schedule(deadline: .now(), repeating: .milliseconds(33), leeway: .milliseconds(4))
        let visualizer = self.visualizer
        t.setEventHandler { [weak self] in
            shared.lock.lock()
            let s = shared.settings, devices = shared.devices, correction = shared.correction, meters = shared.meters
            shared.lock.unlock()
            let sens = Float(s.sensitivity), sm = Float(s.smoothing)
            let fM = mono.analyze(sensitivity: sens, smoothing: sm)
            var input = MusicVisualizer.Input(fM)
            if s.stereo && s.source == .system {
                input = MusicVisualizer.Input(fM, left: left.analyze(sensitivity: sens, smoothing: sm),
                                              right: right.analyze(sensitivity: sens, smoothing: sm))
            }
            if s.source == .mics {
                input.voices = s.mics.filter(\.enabled).compactMap { p in
                    guard let m = meters[p.uid], let pos = visualizer.positions[p.keyIndex] else { return nil }
                    m.update(sensitivity: sens)
                    return .init(nx: pos.0, ny: pos.1, level: Double(m.level), pitch: Double(m.pitch), onset: m.onset)
                }
            }
            let colours = visualizer.frame(s, input, time: Date().timeIntervalSince(start))
            let sendable = LEDColor.corrected(colours, enabled: correction)
            for d in devices { d.stream(sendable) }
            frames += 1; tick += 1
            let now = Date()
            var newFps: Int?
            if now.timeIntervalSince(lastFpsAt) >= 1 { newFps = frames; frames = 0; lastFpsAt = now }
            if tick % 2 == 0 {
                let lv = input.levels
                let eL = input.left.map { $0.reduce(0, +) } ?? 0, eR = input.right.map { $0.reduce(0, +) } ?? 0
                let bal = eL + eR > 0.01 ? Double((eR - eL) / (eR + eL)) : 0
                let mics = Dictionary(uniqueKeysWithValues: meters.map { ($0.key, $0.value.level) })
                let scene = visualizer.sceneName
                DispatchQueue.main.async {
                    guard let self, self.running else { return }
                    self.preview = colours; self.levels = lv; self.balance = bal; self.micLevels = mics
                    self.bpm = fM.bpm; self.section = fM.section; self.scene = scene
                    self.beatInBar = fM.beatInBar; self.beatCount = fM.beatCount
                    if let newFps { self.fps = newFps }
                }
            }
        }
        t.resume()
        timer = t
    }

    func stop() {
        timer?.cancel(); timer = nil
        capture.stop()
        running = false
        fps = 0
        balance = 0
        bpm = 0; section = .groove; scene = nil
        micLevels = [:]
        preview = PerKeyColors(fill: .black)
        levels = [Float](repeating: 0, count: Analyzer.bandCount)
        // The keyboard returns to its normal effect by itself a moment after frames stop.
    }
}
