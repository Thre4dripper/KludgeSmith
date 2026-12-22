import SwiftUI
import S98Kit

@main
struct KludgeSmithApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var delegate
    @State private var model = AppModel()
    @State private var updater = Updater()

    var body: some Scene {
        Window("KludgeSmith", id: "main") {
            RootView()
                .environment(model)
                .environment(updater)
                .task { if !DevFlags.active && !DevFlags.noKeyboard { model.start() } }
        }
        .windowStyle(.hiddenTitleBar)
        .defaultSize(width: 1440, height: 920)
        .commands {
            CommandGroup(after: .appInfo) {
                Button("Check for Updates…") { updater.checkForUpdates() }
                    .disabled(!updater.canCheck)
            }
        }

        MenuBarExtra {
            MenuBarView()
                .environment(model)
                .task { if !DevFlags.active && !DevFlags.noKeyboard { model.start() } }
        } label: {
            Image(nsImage: MenuBarIcon.image(connected: model.isConnected))
        }
        .menuBarExtraStyle(.window)
    }
}

/// Dev/test runs (snapshots, self-tests) must never touch a real keyboard from the app's own model.
enum DevFlags {
    static let active = CommandLine.arguments.contains { ["--snapshot", "--music-snapshots", "--music-gif", "--music-selftest", "--music-protest", "--repro-hang"].contains($0) }
    /// `--no-keyboard`: run the app (UI, updates) without looking for keyboards, e.g. to test updates.
    static let noKeyboard = CommandLine.arguments.contains("--no-keyboard")
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        if CommandLine.arguments.contains("--music-selftest") { Snapshotter.musicSelfTest(); exit(0) }
        if CommandLine.arguments.contains("--music-protest") { Snapshotter.musicProTest(); exit(0) }
        if let i = CommandLine.arguments.firstIndex(of: "--music-gif"), i + 1 < CommandLine.arguments.count {
            Snapshotter.musicGIF(to: URL(fileURLWithPath: CommandLine.arguments[i + 1])); exit(0)
        }
        if let i = CommandLine.arguments.firstIndex(of: "--music-snapshots"), i + 1 < CommandLine.arguments.count {
            Task { @MainActor in await Snapshotter.musicSnapshots(to: URL(fileURLWithPath: CommandLine.arguments[i + 1])) }
        }
        if CommandLine.arguments.contains("--repro-hang") {
            Task { @MainActor in await Snapshotter.reproHang() }
        }
        if let i = CommandLine.arguments.firstIndex(of: "--snapshot"), i + 1 < CommandLine.arguments.count {
            Task { @MainActor in await Snapshotter.run(to: URL(fileURLWithPath: CommandLine.arguments[i + 1])) }
        }
    }

    // Keep running in the menu bar (clock sync) after the window closes.
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { false }
}

// MARK: - Menu bar panel

struct MenuBarView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.openWindow) private var openWindow
    @State private var panelSize: CGSize = .zero

    var body: some View {
        @Bindable var model = model
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 10) {
                AppIconView(size: 30)
                VStack(alignment: .leading, spacing: 0) {
                    Text("KludgeSmith").font(.system(.headline, design: .rounded))
                    Text(subtitle).font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
                StatusDot(on: model.isConnected)
            }

            if model.keyboards.count > 1 {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 6) {
                        ForEach(model.keyboards) { kb in
                            Button { model.select(kb) } label: { Chip(text: kb.name, symbol: "keyboard", tint: kb.id == model.selected?.id ? Theme.accent2 : .white) }
                                .buttonStyle(.plain)
                        }
                    }
                }
            }

            if model.permissionNeeded && model.keyboards.isEmpty {
                panel {
                    Label("macOS needs your permission before KludgeSmith can talk to the keyboard.", systemImage: "lock.shield")
                        .font(.callout)
                    Button("Allow in Privacy & Security") { model.openPrivacySettings() }.buttonStyle(.pill(.primary, expand: true))
                    if model.relaunchSuggested {
                        Button("Relaunch KludgeSmith") { model.relaunch() }.buttonStyle(.pill(.secondary, expand: true))
                    }
                }
            } else if let p = model.profile {
                panel {
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: 4), spacing: 6) {
                        ForEach([LightingEffect.off, .staticLight, .breathing, .rainbow, .ripple, .neonStream, .starsTwinkle, .custom]) { e in
                            Button { model.setEffect(e) } label: {
                                Image(systemName: e.symbol).font(.system(size: 15, weight: .semibold))
                                    .frame(maxWidth: .infinity, minHeight: 34)
                                    .background(RoundedRectangle(cornerRadius: 9, style: .continuous)
                                        .fill(p.effect == e ? AnyShapeStyle(Theme.gradient.opacity(0.6)) : AnyShapeStyle(Color.white.opacity(0.06))))
                                    .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .help(e.name)
                        }
                    }
                    Text(p.effect.name).font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                    LevelPicker(label: "Brightness", symbol: "sun.max", levels: Profile.brightnessLevels,
                                value: Binding(get: { p.brightness(for: p.effect) },
                                               set: { v in model.editLighting { $0.setBrightness(v, for: $0.effect) } }),
                                enabled: p.effect.hasBrightness)
                }
            } else if !model.isConnected, let link = model.wirelessLink {
                panel {
                    Label("\(link.name) is on \(link.via)", systemImage: link.kind == .bluetooth ? "dot.radiowaves.left.and.right" : "wave.3.right")
                        .font(.callout.weight(.semibold))
                    Text("\(link.kind == .bluetooth ? "Bluetooth" : "The dongle") only carries keystrokes. Plug in the USB cable to change lighting, update the screen or use Music Sync. The keyboard keeps its own clock and lighting meanwhile.")
                        .font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                }
            } else if !model.isConnected {
                panel {
                    Label("Plug the S98 in by USB.", systemImage: "cable.connector").font(.callout).foregroundStyle(.secondary)
                }
            }

            panel {
                toggleRow("clock", "12-hour clock", $model.config.twelveHour)
                    .onChange(of: model.config.twelveHour) { _, _ in Task { await model.syncClockAll() } }
                toggleRow("arrow.triangle.2.circlepath", "Clock sync", $model.config.clockSync)
                toggleRow("waveform", "Music sync", Binding(get: { model.music.running }, set: { on in on ? model.startMusic() : model.stopMusic() }))
                    .disabled(!model.isConnected)
                if let d = model.lastClockSync {
                    Text("Synced at \(d.formatted(date: .omitted, time: .shortened))").font(.caption).foregroundStyle(.secondary)
                }
            }

            if let p = model.screenProgress {
                ProgressView("Uploading to screen…", value: p).font(.caption)
            }

            HStack(spacing: 8) {
                Button("Open KludgeSmith") {
                    openWindow(id: "main")
                    NSApp.activate(ignoringOtherApps: true)
                }
                .buttonStyle(.pillPrimary)
                Spacer()
                Button { model.resendScreen() } label: { Image(systemName: "photo.badge.arrow.down") }
                    .buttonStyle(.pill).disabled(!model.isConnected || model.isUploading || model.screenPreview.isEmpty)
                    .help("Upload the screen image again")
                Button { Task { await model.syncClockAll(manual: true) } } label: { Image(systemName: "arrow.triangle.2.circlepath") }
                    .buttonStyle(.pill).disabled(!model.isConnected).help("Sync clock now")
                Button { NSApp.terminate(nil) } label: { Image(systemName: "power") }
                    .buttonStyle(.pill).help("Quit")
            }
        }
        .padding(16)
        .frame(width: 330)
        .fixedSize(horizontal: false, vertical: true)
        .background(GeometryReader { g in Color.clear.preference(key: PanelSizeKey.self, value: g.size) })
        .onPreferenceChange(PanelSizeKey.self) { panelSize = $0 }
        .background(MenuWindowFitter(size: panelSize))
        .background(Backdrop().opacity(0.85).clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous)))
        .frame(maxHeight: .infinity, alignment: .top)
        .preferredColorScheme(.dark)
    }

    private var subtitle: String {
        if let kb = model.selected { return kb.info.map { "\(kb.name) · fw \($0.firmware)" } ?? "Connecting…" }
        if model.permissionNeeded { return "Access needed" }
        if let link = model.wirelessLink { return link.kind == .bluetooth ? "On Bluetooth · settings need USB" : "On the 2.4 GHz dongle · settings need USB" }
        return "Not connected"
    }

    private func panel<C: View>(@ViewBuilder _ c: () -> C) -> some View {
        VStack(alignment: .leading, spacing: 10) { c() }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Color.white.opacity(0.05)))
            .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(Theme.stroke))
    }

    private func toggleRow(_ symbol: String, _ title: String, _ b: Binding<Bool>) -> some View {
        HStack {
            Label(title, systemImage: symbol).font(.callout)
            Spacer()
            Toggle("", isOn: b).toggleStyle(.switch).labelsHidden().controlSize(.small)
        }
    }
}

// MARK: - Snapshots

/// Developer aid: `KludgeSmith --snapshot <dir>` renders every page (and the menu-bar panel) to PNG and quits.
@MainActor
enum Snapshotter {
    static func run(to dir: URL) async {
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        // --demo: screenshots for the README and website. Nothing personal (weather city, your own
        // screen image) and nothing is saved back to the settings file.
        let demo = CommandLine.arguments.contains("--demo")
        if demo { ConfigStore.persists = false }
        let model = AppModel()
        model.readOnly = true   // snapshots must never write to a keyboard
        if demo { applyDemo(to: model, gifs: dir.appendingPathComponent("gifs")) }
        if !CommandLine.arguments.contains("--offline") { model.start() }
        if demo { await model.refreshWeather() }
        try? await Task.sleep(for: .seconds(3))
        for page in Page.allCases {
            render(RootView(initialPage: page).environment(model).environment(Updater()), size: NSSize(width: 1600, height: 1000),
                   to: dir.appendingPathComponent(page.rawValue.replacingOccurrences(of: " ", with: "_").replacingOccurrences(of: "&", with: "and") + ".png"))
            try? await Task.sleep(for: .seconds(1.2))
        }
        render(MenuBarView().environment(model), size: NSSize(width: 330, height: 520), to: dir.appendingPathComponent("MenuBar.png"))
        try? await Task.sleep(for: .seconds(1.2))
        render(ZStack(alignment: .top) { Backdrop(); DailyCardEditor().padding(30) }.environment(model),
               size: NSSize(width: 1500, height: 1400), to: dir.appendingPathComponent("DailyCard.png"))
        try? await Task.sleep(for: .seconds(1.2))
        render(ZStack(alignment: .top) { Backdrop(); VStack(spacing: 18) { ModeStrip(tab: .rotation); RotationView() }.padding(30) }
                .frame(width: 1500, height: 1200, alignment: .top).clipped()
                .environment(model), size: NSSize(width: 1500, height: 1200), to: dir.appendingPathComponent("Rotation.png"))
        try? await Task.sleep(for: .seconds(1.2))
        contactSheet(.stoic, to: dir.appendingPathComponent("Stoic.png"))
        contactSheet(.roast, to: dir.appendingPathComponent("Roast.png"))
        NSApp.terminate(nil)
    }

    /// Neutral, good-looking settings for public screenshots, plus a few screen animations as GIFs.
    private static func applyDemo(to model: AppModel, gifs: URL) {
        var c = model.config
        c.dateCard.enabled = true
        c.dateCard.place = Place(name: "Tokyo", region: nil, country: "Japan", latitude: 35.6895, longitude: 139.6917)
        c.dateCard.showCountdown = true
        c.dateCard.countdownLabel = "New Year"
        c.screenMode = .library
        c.screenTitle = "Synthwave Sunset"
        model.config = c
        if let p = ArtLibrary.all.first(where: { $0.title == "Synthwave Sunset" }) {
            let r = ArtRenderer.frames(p, count: 12)
            model.screenPreview = r.images
            model.screenPreviewMs = r.msPerFrame
        }
        try? FileManager.default.createDirectory(at: gifs, withIntermediateDirectories: true)
        for title in ["Synthwave Sunset", "Aurora Borealis", "Digital Rain", "Warp Speed", "Ginger Cat", "Campfire",
                      "Fireworks", "Lava Lamp", "Radar Cyan", "Sakura", "Hypno Spiral", "Rejected"] {
            guard let p = ArtLibrary.all.first(where: { $0.title == title }) else { continue }
            let r = ArtRenderer.frames(p, count: 24, scale: 1)
            let name = title.lowercased().replacingOccurrences(of: " ", with: "-")
            _ = ArtRenderer.exportGIF(r.images, msPerFrame: r.msPerFrame, to: gifs.appendingPathComponent("\(name).gif"))
        }
    }

    /// All presets of a section, one frame each, in a 3-column grid.
    private static func contactSheet(_ section: ArtSection, to url: URL) {
        let items = ArtLibrary.items(in: section)
        let cols = 3, rows = (items.count + cols - 1) / cols
        let w = 320, h = 172, gap = 8
        guard let ctx = CGContext(data: nil, width: cols * (w + gap), height: rows * (h + gap), bitsPerComponent: 8, bytesPerRow: 0,
                                  space: Art.space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return }
        ctx.setFillColor(CGColor(gray: 0.1, alpha: 1)); ctx.fill(CGRect(x: 0, y: 0, width: ctx.width, height: ctx.height))
        for (i, p) in items.enumerated() {
            guard let img = ArtRenderer.frame(p, phase: 0.25) else { continue }
            let x = (i % cols) * (w + gap), y = ctx.height - (i / cols + 1) * (h + gap)
            ctx.draw(img, in: CGRect(x: x, y: y, width: w, height: h))
        }
        if let img = ctx.makeImage() { try? NSBitmapImageRep(cgImage: img).representation(using: .png, properties: [:])?.write(to: url) }
    }

    private static var windows: [NSWindow] = []

    /// Render one mid-song frame of several music modes onto the keyboard drawing.
    static func musicSnapshots(to dir: URL) async {
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let sr = 48_000.0
        func song(_ t: Double) -> Double {
            let beat = t.truncatingRemainder(dividingBy: 0.5), bar = t.truncatingRemainder(dividingBy: 1.0)
            var x = sin(2 * .pi * 55 * t) * exp(-beat * 12) * 0.8 + sin(2 * .pi * 110 * t) * 0.15
            x += (sin(2 * .pi * 440 * t) + sin(2 * .pi * 554 * t) + sin(2 * .pi * 659 * t)) * 0.05
            let hat = (t * 8).truncatingRemainder(dividingBy: 1)
            x += (sin(2 * .pi * 9000 * t) + sin(2 * .pi * 11_500 * t)) * exp(-hat * 20) * 0.06
            if bar > 0.5 { x += Double.random(in: -1...1) * exp(-(bar - 0.5) * 18) * 0.2 }
            return x
        }
        // stereo: kick + bass only on the LEFT, hats + chord only on the RIGHT
        func leftSig(_ t: Double) -> Double { sin(2 * .pi * 55 * t) * exp(-t.truncatingRemainder(dividingBy: 0.5) * 12) * 0.8 + sin(2 * .pi * 110 * t) * 0.15 }
        func rightSig(_ t: Double) -> Double {
            let hat = (t * 8).truncatingRemainder(dividingBy: 1)
            return (sin(2 * .pi * 440 * t) + sin(2 * .pi * 659 * t)) * 0.06 + (sin(2 * .pi * 9000 * t) + sin(2 * .pi * 11_500 * t)) * exp(-hat * 20) * 0.08
                + sin(2 * .pi * 70 * t) * exp(-(t + 0.25).truncatingRemainder(dividingBy: 0.5) * 12) * 0.5
        }
        for mode in [MusicSettings.Mode.energy, .scroll, .power, .rain, .stars, .waterfall, .wavelength, .bpmBar, .spectrum, .speakers] {
            let a = Analyzer(), l = Analyzer(tempo: false), r = Analyzer(tempo: false), v = MusicVisualizer(); var t = 0.0
            var settings = MusicSettings(); settings.mode = mode; settings.stereo = true; settings.colorShift = false
            var last = PerKeyColors(fill: .black)
            for _ in 0..<300 {
                var L = [Float](), R = [Float]()
                for _ in 0..<1600 { L.append(Float(leftSig(t))); R.append(Float(rightSig(t))); t += 1 / sr }
                l.push(L, sampleRate: sr); r.push(R, sampleRate: sr); a.push(zip(L, R).map { ($0 + $1) / 2 }, sampleRate: sr)
                for x in [a, l, r] { x.analyze(sensitivity: 1, smoothing: 0.65) }
                last = v.frame(settings, MusicVisualizer.Input(a.frame, left: l.frame, right: r.frame), time: t)
            }
            let frame = last
            render(KeyboardView(colour: { frame[$0.index].color }, label: { _ in "" }).padding(20).background(Color.black),
                   size: NSSize(width: 1100, height: 420), to: dir.appendingPathComponent("music-\(mode.rawValue).png"))
            try? await Task.sleep(for: .seconds(1.2))
        }
        NSApp.terminate(nil)
    }

    /// `--music-gif <out.gif>`: a short loop of Music Sync for the README and website. The synthetic arrangement
    /// plays through the real analyser and visualiser; recording starts at the drop and steps through four of the
    /// modes that light the most of the board on it.
    @MainActor static func musicGIF(to url: URL) {
        let sr = 48_000.0, fps = 30
        let a = Analyzer(), v = MusicVisualizer()
        var settings = MusicSettings(); settings.stereo = false; settings.mode = .spectrum   // the app's defaults
        var t = 0.0
        func step() -> PerKeyColors {
            let block = (0..<Int(sr) / fps).map { _ -> Float in defer { t += 1 / sr }; return Float(arrangement(t)) }
            a.push(block, sampleRate: sr)
            a.analyze(sensitivity: 1, smoothing: 0.65)
            return v.frame(settings, MusicVisualizer.Input(a.frame), time: t)
        }
        while t < 40 { _ = step() }   // groove, breakdown and build-up: tempo and sections settle
        let modes: [MusicSettings.Mode] = [.autoShow, .rain, .energy, .ripple]
        var frames: [CGImage] = []
        for mode in modes {
            settings.mode = mode
            for i in 0..<(fps * 2) {   // 2 s each, every third frame kept (10 fps)
                let colours = step()
                guard i % 3 == 0 else { continue }
                let renderer = ImageRenderer(content: MusicGIFFrame(colours: colours, mode: mode.rawValue))
                renderer.scale = 0.8   // 704 × 304: small enough for a README
                if let img = renderer.cgImage { frames.append(img) }
            }
        }
        let ok = ArtRenderer.exportGIF(frames, msPerFrame: 100, to: url)
        print(ok ? "wrote \(frames.count) frames to \(url.path)" : "failed to write \(url.path)")
    }

    /// Synthetic 120 BPM track: groove (0–16 s) → breakdown (16–32 s) → build-up (32–40 s) → drop (40–60 s).
    static func arrangement(_ t: Double) -> Double {
        let beatLen = 0.5
        let bt = t.truncatingRemainder(dividingBy: beatLen)
        let beat = Int(t / beatLen)
        let part = t < 16 ? 0 : t < 32 ? 1 : t < 40 ? 2 : 3
        var x = 0.0
        let chord = (sin(2 * .pi * 440 * t) + sin(2 * .pi * 554 * t) + sin(2 * .pi * 659 * t)) * (part == 1 ? 0.09 : 0.05)
        x += chord
        if part == 0 || part == 3 {
            // kick: pitch-dropping sine on every beat
            x += sin(2 * .pi * (50 + 70 * exp(-bt * 30)) * bt) * exp(-bt * 9) * (part == 3 ? 1.0 : 0.8)
            x += sin(2 * .pi * 55 * t) * (part == 3 ? 0.45 : 0.18) + (part == 3 ? sin(2 * .pi * 110 * t) * 0.15 : 0)
            if beat % 2 == 1 { x += sin(2 * .pi * 190 * bt) * exp(-bt * 25) * 0.35 + Double.random(in: -1...1) * exp(-bt * 18) * 0.25 }
        }
        if part != 2 {
            let ht = t.truncatingRemainder(dividingBy: 0.25)
            x += (sin(2 * .pi * 9000 * t) + sin(2 * .pi * 11_500 * t) + sin(2 * .pi * 13_100 * t)) * exp(-ht * 45) * (part == 1 ? 0.03 : 0.07)
        }
        if part == 2 {
            // build-up: snare roll that doubles every 2 s, rising noise sweep
            let p = t - 32
            let interval = 0.5 / pow(2, floor(p / 2))
            let st = p.truncatingRemainder(dividingBy: interval)
            x += sin(2 * .pi * 190 * st) * exp(-st * 30) * 0.3 + Double.random(in: -1...1) * exp(-st * 25) * 0.22
            let ph = 1500 * p + 562.5 * p * p          // sweep 1.5 kHz → 10.5 kHz over 8 s
            x += (sin(2 * .pi * ph) + sin(2 * .pi * ph * 1.31)) * (0.02 + p / 8 * 0.08)
        }
        return x
    }

    /// `--music-protest`: tempo, drums, sections and Auto Show scenes on the synthetic arrangement.
    static func musicProTest() {
        let sr = 48_000.0
        let a = Analyzer(), v = MusicVisualizer()
        var settings = MusicSettings(); settings.mode = .autoShow; settings.stereo = false
        var t = 0.0
        var kicks = 0, snares = 0, hats = 0, vbeats = 0
        var lastScene = ""
        var kickAt: [String] = []
        var sceneLog: [String] = []
        for i in 0..<(60 * 30) {
            let block = (0..<1600).map { _ -> Float in defer { t += 1 / sr }; return Float(arrangement(t)) }
            a.push(block, sampleRate: sr)
            let f = a.analyze(sensitivity: 1, smoothing: 0.65)
            if f.kick { kicks += 1; if t > 4 && t < 7 { kickAt.append(String(format: "%.0f", t.truncatingRemainder(dividingBy: 0.5) * 1000)) } }
            if f.snare { snares += 1 }; if f.hat { hats += 1 }; if f.volumeBeat { vbeats += 1 }
            _ = v.frame(settings, MusicVisualizer.Input(f), time: t)
            let sc = v.sceneName ?? "-"
            if sc != lastScene { sceneLog.append(String(format: "%.1fs %@", t, sc)); lastScene = sc }
            if (i + 1) % 60 == 0 {
                print(String(format: "t=%4.0fs  bpm %5.1f  beat %3d (bar pos %d)  section %-9@  kicks %2d snares %2d hats %2d volBeats %2d",
                             t, f.bpm, f.beatCount, f.beatInBar, f.section.rawValue as NSString, kicks, snares, hats, vbeats))
                kicks = 0; snares = 0; hats = 0; vbeats = 0
            }
        }
        print("Auto Show scenes:", sceneLog.joined(separator: " → "))
        print("kick times within the beat (ms), 4–7 s:", kickAt.joined(separator: " "))
    }

    /// `--music-selftest`: feed synthetic audio through the analyser + visualiser and print results.
    static func musicSelfTest() {
        let a = Analyzer(), v = MusicVisualizer(), sr = 48_000.0
        func feed(_ f: (Double) -> Double, seconds: Double, label: String) {
            var t = 0.0
            var beats = 0
            for _ in 0..<Int(seconds * 30) {
                let block = (0..<1600).map { _ -> Float in defer { t += 1 / sr }; return Float(f(t)) }
                a.push(block, sampleRate: sr)
                a.analyze(sensitivity: 1, smoothing: 0.6)
                if a.beat { beats += 1 }
            }
            let peakBand = a.levels.indices.max { a.levels[$0] < a.levels[$1] } ?? -1
            let frame = v.frame(MusicSettings(), MusicVisualizer.Input(a.frame), time: t)
            let lit = frame.colours.filter { (c: RGB) -> Bool in Int(c.r) + Int(c.g) + Int(c.b) > 120 }.count
            print(String(format: "%@: loudest band %d, bass %.2f, beats %d, lit keys %d, levels %@", label, peakBand, a.bass, beats, lit,
                         a.levels.map { String(format: "%.1f", $0) }.joined(separator: " ")))
        }
        feed({ sin(2 * .pi * 60 * $0) * 0.5 }, seconds: 2, label: "60 Hz tone ")
        feed({ sin(2 * .pi * 1000 * $0) * 0.5 }, seconds: 2, label: "1 kHz tone ")
        feed({ sin(2 * .pi * 8000 * $0) * 0.5 }, seconds: 2, label: "8 kHz tone ")
        feed({ t in let ph = t.truncatingRemainder(dividingBy: 0.5); return sin(2 * .pi * 55 * t) * exp(-ph * 14) * 0.9 }, seconds: 4, label: "kick 120bpm")
        feed({ _ in 0 }, seconds: 2, label: "silence    ")
        // Board coverage per mode on a synthetic "song"
        func song(_ t: Double) -> Double {
            let beat = t.truncatingRemainder(dividingBy: 0.5), bar = t.truncatingRemainder(dividingBy: 1.0)
            var x = sin(2 * .pi * 55 * t) * exp(-beat * 12) * 0.8                       // kick
            x += sin(2 * .pi * 110 * t) * 0.15                                            // bass line
            x += (sin(2 * .pi * 440 * t) + sin(2 * .pi * 554 * t) + sin(2 * .pi * 659 * t)) * 0.05   // chord
            let hat = (t * 8).truncatingRemainder(dividingBy: 1)
            x += (sin(2 * .pi * 9000 * t) + sin(2 * .pi * 11_500 * t)) * exp(-hat * 20) * 0.06  // hi-hats
            if bar > 0.5 { x += Double.random(in: -1...1) * exp(-(bar - 0.5) * 18) * 0.2 }   // snare
            return x
        }
        let keyCount = KeyLayout.s98.keys.count
        for mode in MusicSettings.Mode.allCases {
            let a = Analyzer(), v = MusicVisualizer(); var t = 0.0
            var settings = MusicSettings(); settings.mode = mode
            var litSum = 0.0, frames = 0, colsUsed = Set<Int>(), brightSum = 0.0, brightN = 0
            for i in 0..<240 {
                let block = (0..<1600).map { _ -> Float in defer { t += 1 / sr }; return Float(song(t)) }
                a.push(block, sampleRate: sr); a.analyze(sensitivity: 1, smoothing: 0.65)
                let f = v.frame(settings, MusicVisualizer.Input(a.frame), time: t)
                guard i >= 90 else { continue }
                var lit = 0
                for k in KeyLayout.s98.keys {
                    let c = f[k.index]
                    let bright: UInt8 = max(c.r, max(c.g, c.b))
                    if bright > 25 { brightSum += Double(bright) / 255; brightN += 1 }
                    if bright > 90 {
                        lit += 1
                        let b = KeyLayout.s98.bounds
                        let col: Int = min(20, Int((k.x - b.minX) / b.width * 21))
                        colsUsed.insert(col)
                    }
                }
                litSum += Double(lit) / Double(keyCount); frames += 1
            }
            print(String(format: "coverage %-12@ avg lit %3.0f%%  columns used %2d/21  brightness of lit keys %3.0f%%", mode.rawValue as NSString,
                         litSum / Double(frames) * 100, colsUsed.count, brightN > 0 ? brightSum / Double(brightN) * 100 : 0))
        }
        // Stereo: sound only in the LEFT channel
        do {
            let l = Analyzer(), r = Analyzer(), m = Analyzer(), v = MusicVisualizer(); var t = 0.0
            var settings = MusicSettings(); settings.mode = .spectrum; settings.stereo = true; settings.colorShift = false
            var f = PerKeyColors(fill: .black)
            for _ in 0..<120 {
                let left = (0..<1600).map { _ -> Float in defer { t += 1 / sr }; return Float(song(t)) }
                let right = [Float](repeating: 0, count: 1600)
                l.push(left, sampleRate: sr); r.push(right, sampleRate: sr)
                m.push(zip(left, right).map { ($0 + $1) / 2 }, sampleRate: sr)
                for a in [l, r, m] { a.analyze(sensitivity: 1, smoothing: 0.65) }
                f = v.frame(settings, MusicVisualizer.Input(m.frame, left: l.frame, right: r.frame), time: t)
            }
            var litL = 0, litR = 0
            let b = KeyLayout.s98.bounds
            for k in KeyLayout.s98.keys {
                let c = f[k.index]
                guard max(c.r, max(c.g, c.b)) > 90 else { continue }
                if (k.x + k.w / 2 - b.minX) / b.width < 0.5 { litL += 1 } else { litR += 1 }
            }
            print("stereo left-only: lit keys left half \(litL), right half \(litR)")
        }
        // Pulse contrast with colour shift off/on: spread of whole-board brightness over time
        for shift in [false, true] {
            let a = Analyzer(), v = MusicVisualizer(); var t = 0.0
            var settings = MusicSettings(); settings.mode = .pulse; settings.colorShift = shift; settings.stereo = false
            var means = [Double]()
            for i in 0..<240 {
                let block = (0..<1600).map { _ -> Float in defer { t += 1 / sr }; return Float(song(t)) }
                a.push(block, sampleRate: sr); a.analyze(sensitivity: 1, smoothing: 0.65)
                let f = v.frame(settings, MusicVisualizer.Input(a.frame), time: t)
                if i >= 120 {
                    let total = f.colours.reduce(0.0) { (acc: Double, c: RGB) -> Double in acc + Double(max(c.r, max(c.g, c.b))) }
                    means.append(total / Double(f.colours.count) / 255)
                }
            }
            let lo = means.min() ?? 0, hi = means.max() ?? 0
            print(String(format: "pulse colourShift=%@: board brightness swings %.0f%% → %.0f%% (contrast %.0f points)", shift ? "on " : "off", lo * 100, hi * 100, (hi - lo) * 100))
        }
        // bass trace for a kick on a fresh analyser
        let b = Analyzer(); var t = 0.0; var trace = [String]()
        for i in 0..<60 {
            let block = (0..<1600).map { _ -> Float in defer { t += 1 / sr }
                let ph = t.truncatingRemainder(dividingBy: 0.5); return Float(sin(2 * .pi * 55 * t) * exp(-ph * 14) * 0.9) }
            b.push(block, sampleRate: sr); b.analyze(sensitivity: 1, smoothing: 0.6)
            if i < 40 { trace.append(String(format: "%.2f%@", b.bass, b.beat ? "*" : "")) }
        }
        print("kick trace:", trace.joined(separator: " "))
    }

    /// Per-Key page, scrolled to the bottom, then switch pages repeatedly; report the longest
    /// main-thread stall. A hang shows up as the process never printing a result.
    static func reproHang() async {
        let model = AppModel()
        model.readOnly = true
        model.start()
        try? await Task.sleep(for: .seconds(3))
        let host = NSHostingView(rootView: RootView(initialPage: .perKey).environment(model).environment(Updater()))
        let window = NSWindow(contentRect: NSRect(x: 80, y: 80, width: 1180, height: 780),
                              styleMask: [.titled, .closable, .fullSizeContentView], backing: .buffered, defer: false)
        window.title = "KludgeSmith hang test"
        window.contentView = host
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
        try? await Task.sleep(for: .seconds(1.5))
        NotificationCenter.default.post(name: .init("KludgeSmith.debugSelect"), object: Set([14, 9, 15, 21, 20, 26, 27, 33, 32, 38, 39, 44]))
        var worst = 0.0
        for (i, target) in ["Overview", "Per-Key RGB", "Screen", "Overview", "Per-Key RGB", "Lighting"].enumerated() {
            try? await Task.sleep(for: .seconds(1.2))
            func scrollViews(_ v: NSView) -> [NSScrollView] { (v as? NSScrollView).map { [$0] } ?? [] + v.subviews.flatMap(scrollViews) }
            for sv in scrollViews(host) {
                guard let doc = sv.documentView else { continue }
                let before = sv.documentVisibleRect.origin.y
                let target = doc.isFlipped ? max(0, doc.bounds.height - sv.contentSize.height) : 0
                sv.contentView.scroll(to: NSPoint(x: 0, y: target))
                sv.reflectScrolledClipView(sv.contentView)
                print("  scroll \(Int(doc.bounds.height))pt doc: y \(Int(before)) → \(Int(sv.documentVisibleRect.origin.y)) flipped=\(doc.isFlipped)"); fflush(stdout)
            }
            try? await Task.sleep(for: .milliseconds(300))
            NotificationCenter.default.post(name: .init("KludgeSmith.debugPage"), object: target)
            var last = Date()
            for _ in 0..<15 {
                try? await Task.sleep(for: .milliseconds(100))
                let now = Date(); worst = max(worst, now.timeIntervalSince(last)); last = now
            }
            print("switch \(i + 1) → \(target): worst gap so far \(String(format: "%.2f", worst)) s"); fflush(stdout)
        }
        print("RESULT worst main-thread gap \(String(format: "%.2f", worst)) s"); fflush(stdout)
        NSApp.terminate(nil)
    }

    private static func render<V: View>(_ view: V, size: NSSize, to url: URL) {
        let host = NSHostingView(rootView: view)
        let window = NSWindow(contentRect: NSRect(origin: NSPoint(x: -20000, y: -20000), size: size),
                              styleMask: [.titled, .fullSizeContentView], backing: .buffered, defer: false)
        window.appearance = NSAppearance(named: .darkAqua)
        window.contentView = host
        window.orderFront(nil)
        windows.append(window)
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
            if let rep = host.bitmapImageRepForCachingDisplay(in: host.bounds) {
                host.cacheDisplay(in: host.bounds, to: rep)
                try? rep.representation(using: .png, properties: [:])?.write(to: url)
            }
            window.orderOut(nil)
            window.contentView = nil   // stop its animations
        }
    }
}

private struct PanelSizeKey: PreferenceKey {
    static let defaultValue: CGSize = .zero
    static func reduce(value: inout CGSize, nextValue: () -> CGSize) { value = nextValue() }
}

/// The menu-bar window keeps the size it first had (macOS does not shrink it when the content gets
/// shorter), which left an empty translucent band around the panel. This sizes it to the content,
/// keeping its top edge under the menu bar.
private struct MenuWindowFitter: NSViewRepresentable {
    let size: CGSize
    func makeNSView(context: Context) -> NSView { NSView() }
    func updateNSView(_ view: NSView, context: Context) {
        let size = size
        DispatchQueue.main.async {
            guard let window = view.window, size.width > 0, size.height > 0 else { return }
            let frame = window.frame
            let content = window.contentRect(forFrameRect: frame)
            guard abs(content.height - size.height) > 0.5 || abs(content.width - size.width) > 0.5 else { return }
            var target = window.frameRect(forContentRect: NSRect(origin: content.origin, size: size))
            target.origin.y = frame.maxY - target.height
            window.setFrame(target, display: true, animate: false)
        }
    }
}

/// One frame of the Music Sync GIF: the keyboard drawing with the mode's name.
private struct MusicGIFFrame: View {
    let colours: PerKeyColors
    let mode: String

    var body: some View {
        ZStack(alignment: .bottomLeading) {
            Color(red: 0.03, green: 0.024, blue: 0.05)
            KeyboardView(colour: { colours[$0.index].color }, label: { _ in "" })
                .padding(.horizontal, 22).padding(.top, 20).padding(.bottom, 56)
            HStack(spacing: 7) {
                Image(systemName: "waveform")
                Text(mode)
            }
            .font(.system(size: 15, weight: .semibold, design: .rounded))
            .foregroundStyle(.white)
            .padding(.horizontal, 12).padding(.vertical, 6)
            .background(Capsule().fill(Color.white.opacity(0.1)))
            .padding(.leading, 22).padding(.bottom, 14)
        }
        .frame(width: 880, height: 380)
        .environment(\.colorScheme, .dark)
    }
}
