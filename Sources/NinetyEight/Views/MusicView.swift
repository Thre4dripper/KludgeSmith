import SwiftUI
import S98Kit

struct MusicView: View {
    @Environment(AppModel.self) private var model
    @State private var inputs: [InputDevice] = []
    @State private var placing: String?
    private static let geo = MusicVisualizer()

    var body: some View {
        @Bindable var model = model
        let m = model.music
        let s = model.config.music
        let micKeys = Dictionary(s.mics.filter(\.enabled).map { ($0.keyIndex, $0.name) }, uniquingKeysWith: { a, _ in a })
        let stereoOn = s.source == .system && s.stereo
        let spk = speakerKeys(s)
        let showPins = placing != nil || !m.running
        VStack(alignment: .leading, spacing: 24) {
            PageHeader(title: "Music Sync", subtitle: "Light the keys in time with whatever your Mac is playing, live.") {
                HStack(spacing: 8) {
                    if m.running {
                        Chip(text: m.bpm > 0 ? "\(Int(m.bpm.rounded())) BPM" : "Finding tempo…", symbol: "metronome.fill",
                             tint: m.bpm > 0 ? Theme.accent2 : .white)
                        if s.source != .mics {
                            Chip(text: m.section.rawValue, symbol: sectionSymbol(m.section), tint: sectionTint(m.section))
                        }
                        if let scene = m.scene { Chip(text: scene, symbol: "wand.and.stars", tint: Theme.accent) }
                        Chip(text: "\(m.fps) fps", symbol: "speedometer")
                    }
                    Chip(text: m.running ? "Live" : "Stopped", symbol: m.running ? "dot.radiowaves.left.and.right" : "pause.circle",
                         tint: m.running ? .green : .white)
                }
            }

            ZStack(alignment: .top) {
                KeyboardView(colour: { k in
                                 if placing != nil {
                                     return micKeys[k.index] != nil || (stereoOn && (k.index == spk.0 || k.index == spk.1)) ? Theme.accent2 : Color.white.opacity(0.08)
                                 }
                                 return m.running ? m.preview[k.index].color : Color.white.opacity(0.05)
                             },
                             label: { k in
                                 if s.source == .mics || placing != nil, micKeys[k.index] != nil { return "🎙" }
                                 if stereoOn && showPins {
                                     if k.index == spk.0 { return "L🔊" }
                                     if k.index == spk.1 { return "🔊R" }
                                 }
                                 return ""
                             },
                             gpu: placing == nil,
                             onTap: placing == nil ? nil : { k, _ in place(k) })
                    .frame(maxHeight: 380)
                if let p = placing, let name = placingName(p) {
                    Label("Click the key where \u{201C}\(name)\u{201D} sits", systemImage: "hand.point.up.left.fill")
                        .font(.callout.weight(.semibold))
                        .padding(.horizontal, 14).padding(.vertical, 8)
                        .background(Capsule().fill(Theme.gradient))
                        .padding(.top, 6)
                }
            }

            HStack(alignment: .top, spacing: 18) {
                Card(nil) {
                    HStack(spacing: 18) {
                        Button { model.toggleMusic() } label: {
                            ZStack {
                                Circle().fill(m.running ? AnyShapeStyle(Theme.warm) : AnyShapeStyle(Theme.gradient))
                                    .frame(width: 92, height: 92)
                                    .shadow(color: (m.running ? Color.orange : Theme.accent).opacity(0.6), radius: 18)
                                Image(systemName: m.running ? "stop.fill" : "play.fill").font(.system(size: 34, weight: .bold)).foregroundStyle(.white)
                            }
                        }
                        .buttonStyle(.plain)
                        .keyboardShortcut(.space, modifiers: [])
                        VStack(alignment: .leading, spacing: 6) {
                            HStack(spacing: 12) {
                                Text(m.running ? "Listening…" : "Start Music Sync").font(.system(.title2, design: .rounded).weight(.bold))
                                if m.running && m.bpm > 0 { BeatDots(beatInBar: m.beatInBar) }
                            }
                            Text(m.running ? "Play something. The keys follow the beat; your normal lighting comes back when you stop."
                                           : "Uses the keyboard's live music channel, so nothing is saved to its memory.")
                                .font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                            if let e = m.error { Label(e, systemImage: "exclamationmark.triangle.fill").font(.caption).foregroundStyle(.orange) }
                        }
                    }
                    SpectrumBars(levels: m.levels, palette: s).frame(height: 70)
                    if s.source == .system && s.stereo { BalanceMeter(balance: m.balance) }
                }

                Card("Source", symbol: "waveform.badge.mic") {
                    PillPicker(options: AudioCapture.Source.allCases, selection: Binding(get: { s.source }, set: { model.setMusicSource($0) })) { $0.rawValue }
                    switch s.source {
                    case .system:
                        SettingRow(symbol: "hifispeaker.2.fill", title: "Stereo",
                                   subtitle: "Left speaker lights the left half, right speaker the right half.") {
                            Toggle("", isOn: $model.config.music.stereo).toggleStyle(.switch).labelsHidden()
                        }
                        Text("Captures what's playing (Spotify, YouTube, games). macOS asks once for \u{201C}System Audio Recording\u{201D}.")
                            .font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                    case .microphone:
                        Text("Listens through the default microphone; macOS asks once for microphone access.")
                            .font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                    case .mics:
                        Text("Place each microphone on a key below. Sound it hears glows and ripples out from that spot. Pitch sets the colour.")
                            .font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                    }
                    Text("Audio is analysed on your Mac and never stored or sent anywhere.").font(.caption).foregroundStyle(.secondary)
                }
                .frame(width: 400)
            }

            if s.source == .mics { micsCard(s) }
            if stereoOn { speakersCard(s, spk) }

            HStack(alignment: .top, spacing: 18) {
                if s.source != .mics {
                    Card("Visual", symbol: "sparkles") {
                        ForEach(MusicSettings.Mode.Group.allCases) { group in
                            VStack(alignment: .leading, spacing: 8) {
                                HStack(alignment: .firstTextBaseline, spacing: 10) {
                                    Text(group.rawValue).font(.subheadline.weight(.bold))
                                    Text(group.note).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                                }
                                LazyVGrid(columns: [GridItem(.adaptive(minimum: 180), spacing: 10)], spacing: 10) {
                                    ForEach(MusicSettings.Mode.allCases.filter { $0.group == group }) { mode in
                                        Tile(selected: s.mode == mode, action: { model.config.music.mode = mode }) {
                                            VStack(spacing: 4) {
                                                Image(systemName: mode.symbol).font(.title3)
                                                Text(mode.rawValue).font(.callout.weight(.semibold))
                                                Text(mode.subtitle).font(.caption2).foregroundStyle(.secondary).lineLimit(1)
                                            }
                                        }
                                    }
                                }
                            }
                        }
                        palettePicker(s)
                        HStack(spacing: 24) {
                            slider("Sensitivity", "speaker.wave.3", value: $model.config.music.sensitivity, range: 0.4...2.5)
                            slider("Smoothing", "waveform.path", value: $model.config.music.smoothing, range: 0...0.9)
                        }
                    }
                } else {
                    Card("Look", symbol: "sparkles") {
                        palettePicker(s)
                        slider("Sensitivity", "speaker.wave.3", value: $model.config.music.sensitivity, range: 0.4...2.5)
                    }
                }

                Card("Effects", symbol: "wand.and.rays") {
                    SettingRow(symbol: "paintpalette.fill", title: "Colour shift", subtitle: "Colours slowly drift around the colour wheel.") {
                        Toggle("", isOn: $model.config.music.colorShift).toggleStyle(.switch).labelsHidden()
                    }
                    if s.colorShift { slider("Shift speed", "hare", value: $model.config.music.shiftSpeed, range: 0...1) }
                    slider("Beat flash", "bolt.fill", value: $model.config.music.beatFlash, range: 0...1)
                    SettingRow(symbol: "sun.max.fill", title: "Dynamics", subtitle: "Brightness follows how loud the music is.") {
                        Toggle("", isOn: $model.config.music.dynamics).toggleStyle(.switch).labelsHidden()
                    }
                    SettingRow(symbol: "eye.fill", title: "Reduce flashing",
                               subtitle: "At most 3 whole-board flashes a second, softer strobes, no red strobes. Recommended.") {
                        Toggle("", isOn: $model.config.music.reduceFlashing).toggleStyle(.switch).labelsHidden()
                    }
                }
                .frame(width: 400)
            }
        }
        .onAppear { inputs = InputDevice.all() }
    }

    private func sectionSymbol(_ s: AnalysisFrame.Section) -> String {
        switch s {
        case .groove: "music.note"
        case .breakdown: "moon.fill"
        case .buildup: "arrow.up.right"
        case .drop: "bolt.fill"
        }
    }

    private func sectionTint(_ s: AnalysisFrame.Section) -> Color {
        switch s {
        case .groove: .white
        case .breakdown: .cyan
        case .buildup: .yellow
        case .drop: .pink
        }
    }

    // MARK: Speakers

    private func speakerKeys(_ s: MusicSettings) -> (Int, Int) {
        let l = s.speakerL >= 0 ? s.speakerL : Self.geo.nearestKey(MusicVisualizer.defaultSpeakerSpots.0.0, MusicVisualizer.defaultSpeakerSpots.0.1)
        let r = s.speakerR >= 0 ? s.speakerR : Self.geo.nearestKey(MusicVisualizer.defaultSpeakerSpots.1.0, MusicVisualizer.defaultSpeakerSpots.1.1)
        return (l, r)
    }

    private func placingName(_ id: String) -> String? {
        if id == "speaker.L" { return "the left speaker" }
        if id == "speaker.R" { return "the right speaker" }
        return inputs.first { $0.uid == id }?.name
    }

    private func speakersCard(_ s: MusicSettings, _ spk: (Int, Int)) -> some View {
        Card("Speakers on the keyboard", symbol: "hifispeaker.2.fill",
             trailing: AnyView(Button("Reset spots") { model.config.music.speakerL = -1; model.config.music.speakerR = -1 }.buttonStyle(.pill))) {
            HStack(spacing: 16) {
                speakerRow("Left speaker", "speaker.L", key: spk.0)
                speakerRow("Right speaker", "speaker.R", key: spk.1)
            }
            Text("Stereo effects come out of these two spots: each channel's beats burst from its own speaker. Try the Speakers and Speaker EQ modes.")
                .font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
        }
    }

    private func speakerRow(_ title: String, _ id: String, key: Int) -> some View {
        HStack(spacing: 12) {
            IconBadge(symbol: id == "speaker.L" ? "speaker.wave.2.fill" : "speaker.wave.2.fill", size: 30)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.callout.weight(.medium))
                Text("On key \(KeyLayout.s98.key(at: key)?.label ?? "?")").font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
            Button(placing == id ? "Cancel" : "Place…") { placing = placing == id ? nil : id }
                .buttonStyle(PillButtonStyle(kind: placing == id ? .primary : .secondary))
        }
        .padding(10)
        .background(RoundedRectangle(cornerRadius: 12).fill(Color.white.opacity(0.04)))
    }

    // MARK: Mics

    private func micsCard(_ s: MusicSettings) -> some View {
        Card("Microphones on the keyboard", symbol: "mic.fill",
             trailing: AnyView(Button { inputs = InputDevice.all() } label: { Label("Refresh", systemImage: "arrow.clockwise") }.buttonStyle(.pill))) {
            if inputs.isEmpty {
                Text("No microphones found.").font(.callout).foregroundStyle(.secondary)
            }
            ForEach(inputs) { d in
                let placement = s.mics.first { $0.uid == d.uid }
                HStack(spacing: 12) {
                    IconBadge(symbol: d.name.localizedCaseInsensitiveContains("airpods") ? "airpods" : "mic.fill", size: 30)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(d.name).font(.callout.weight(.medium))
                        Text(placement.map { "On key \(KeyLayout.s98.key(at: $0.keyIndex)?.label ?? "?")" } ?? "Not on the keyboard")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                    Spacer()
                    LevelMeter(level: model.music.micLevels[d.uid] ?? 0).frame(width: 120, height: 8)
                    Button(placing == d.uid ? "Cancel" : "Place…") { placing = placing == d.uid ? nil : d.uid }
                        .buttonStyle(PillButtonStyle(kind: placing == d.uid ? .primary : .secondary))
                    Toggle("", isOn: Binding(get: { placement?.enabled ?? false }, set: { on in setMic(d, enabled: on) }))
                        .toggleStyle(.switch).labelsHidden()
                }
                .padding(.vertical, 2)
            }
            Text("Your MacBook's built-in mic array counts as one microphone (macOS combines it). Add AirPods, USB or iPhone mics to light several spots.")
                .font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
        }
    }

    private func setMic(_ d: InputDevice, enabled: Bool) {
        var mics = model.config.music.mics
        if let i = mics.firstIndex(where: { $0.uid == d.uid }) {
            mics[i].enabled = enabled
        } else if enabled {
            // default spot: spread new mics across the board
            let spots = [33, 75, 9, 106, 52]          // G, numpad-ish right, A, right side, middle bottom
            mics.append(MicPlacement(uid: d.uid, name: d.name, keyIndex: spots[min(mics.count, spots.count - 1)]))
        }
        model.config.music.mics = mics
    }

    private func place(_ key: KeyCap) {
        if placing == "speaker.L" { model.config.music.speakerL = key.index; placing = nil; return }
        if placing == "speaker.R" { model.config.music.speakerR = key.index; placing = nil; return }
        guard let uid = placing, let d = inputs.first(where: { $0.uid == uid }) else { return }
        var mics = model.config.music.mics
        if let i = mics.firstIndex(where: { $0.uid == uid }) { mics[i].keyIndex = key.index; mics[i].enabled = true }
        else { mics.append(MicPlacement(uid: uid, name: d.name, keyIndex: key.index)) }
        model.config.music.mics = mics
        placing = nil
    }

    // MARK: Shared controls

    private func sourceSymbol(_ s: AudioCapture.Source) -> String {
        switch s { case .system: "macbook"; case .microphone: "mic.fill"; case .mics: "mic.badge.plus" }
    }

    private func palettePicker(_ s: MusicSettings) -> some View {
        HStack(spacing: 10) {
            Text("Palette").font(.callout).frame(width: 70, alignment: .leading)
            ForEach(MusicSettings.Palette.allCases) { p in
                var preview = s
                let _ = { preview.palette = p }()
                Button { model.config.music.palette = p } label: {
                    VStack(spacing: 4) {
                        RoundedRectangle(cornerRadius: 6)
                            .fill(LinearGradient(colors: (0...4).map { preview.colour(Double($0) / 4).color }, startPoint: .leading, endPoint: .trailing))
                            .frame(width: 64, height: 22)
                            .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(s.palette == p ? Color.white : .clear, lineWidth: 2))
                        Text(p.rawValue).font(.caption2).foregroundStyle(s.palette == p ? .primary : .secondary)
                    }
                }
                .buttonStyle(.plain)
            }
            if s.palette == .accent {
                ColorPicker("", selection: Binding(get: { s.accent.color }, set: { let v = RGB($0); if !v.isClose(to: s.accent) { model.config.music.accent = v } }),
                            supportsOpacity: false).labelsHidden()
            }
        }
    }

    private func slider(_ title: String, _ symbol: String, value: Binding<Double>, range: ClosedRange<Double>) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Label(title, systemImage: symbol).font(.callout)
            Slider(value: value, in: range)
        }
    }
}

/// 21 live band levels.
struct SpectrumBars: View {
    let levels: [Float]
    let palette: MusicSettings
    var body: some View {
        GeometryReader { g in
            let n = max(1, levels.count)
            let w = g.size.width / CGFloat(n)
            HStack(alignment: .bottom, spacing: 3) {
                ForEach(0..<n, id: \.self) { i in
                    let lv = CGFloat(levels.indices.contains(i) ? levels[i] : 0)
                    RoundedRectangle(cornerRadius: 3)
                        .fill(LinearGradient(colors: [palette.colour(0).color, palette.colour(1).color], startPoint: .bottom, endPoint: .top))
                        .frame(width: max(2, w - 3), height: max(3, lv * g.size.height))
                }
            }
            .frame(width: g.size.width, height: g.size.height, alignment: .bottom)
        }
    }
}

/// Left/right balance of the music.
struct BalanceMeter: View {
    let balance: Double
    var body: some View {
        HStack(spacing: 8) {
            Text("L").font(.caption.weight(.bold)).foregroundStyle(.secondary)
            GeometryReader { g in
                ZStack {
                    Capsule().fill(Color.white.opacity(0.08))
                    Rectangle().fill(Color.white.opacity(0.25)).frame(width: 1)
                    Circle().fill(Theme.gradient).frame(width: 12, height: 12)
                        .offset(x: CGFloat(max(-1, min(1, balance))) * (g.size.width / 2 - 6))
                        .shadow(color: Theme.accent2, radius: 6)
                }
            }
            .frame(height: 12)
            Text("R").font(.caption.weight(.bold)).foregroundStyle(.secondary)
        }
    }
}

struct LevelMeter: View {
    let level: Float
    var body: some View {
        GeometryReader { g in
            ZStack(alignment: .leading) {
                Capsule().fill(Color.white.opacity(0.08))
                Capsule().fill(Theme.gradient).frame(width: g.size.width * CGFloat(max(0, min(1, level))))
            }
        }
    }
}

/// Four dots for the beats of the bar; the current one is lit.
private struct BeatDots: View {
    let beatInBar: Int
    var body: some View {
        HStack(spacing: 6) {
            ForEach(0..<4, id: \.self) { i in
                Circle()
                    .fill(i == beatInBar ? AnyShapeStyle(Theme.gradient) : AnyShapeStyle(Color.white.opacity(0.14)))
                    .frame(width: i == 0 ? 11 : 9, height: i == 0 ? 11 : 9)
                    .shadow(color: i == beatInBar ? Theme.accent.opacity(0.8) : .clear, radius: 5)
            }
        }
        .animation(.easeOut(duration: 0.08), value: beatInBar)
    }
}
