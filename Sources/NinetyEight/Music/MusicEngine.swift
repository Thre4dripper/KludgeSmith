import Foundation
import SwiftUI
import S98Kit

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

    init() {}
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let d = MusicSettings()
        func v<T: Decodable>(_ k: CodingKeys, _ def: T) -> T { (try? c.decodeIfPresent(T.self, forKey: k)) ?? def }
        source = v(.source, d.source); mode = v(.mode, d.mode); palette = v(.palette, d.palette)
        accent = v(.accent, d.accent); sensitivity = v(.sensitivity, d.sensitivity); smoothing = v(.smoothing, d.smoothing)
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

