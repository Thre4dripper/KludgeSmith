import SwiftUI
import S98Kit

@main
struct NinetyEightApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var delegate
    @State private var model = AppModel()

    var body: some Scene {
        Window("NinetyEight", id: "main") {
            RootView()
                .environment(model)
                .task { if !DevFlags.active { model.start() } }
        }
        .windowStyle(.hiddenTitleBar)
        .defaultSize(width: 1440, height: 920)

        MenuBarExtra {
            MenuBarView()
                .environment(model)
                .task { if !DevFlags.active { model.start() } }
        } label: {
            Image(nsImage: MenuBarIcon.image(connected: model.isConnected))
        }
        .menuBarExtraStyle(.window)
    }
}

/// Dev/test runs (snapshots, self-tests) must never touch a real keyboard from the app's own model.
enum DevFlags {
    static let active = CommandLine.arguments.contains { ["--snapshot", "--music-snapshots", "--music-selftest", "--music-protest", "--repro-hang"].contains($0) }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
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

    var body: some View {
        @Bindable var model = model
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 10) {
                AppIconView(size: 30)
                VStack(alignment: .leading, spacing: 0) {
                    Text("NinetyEight").font(.system(.headline, design: .rounded))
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
                    Label("macOS needs your permission before NinetyEight can talk to the keyboard.", systemImage: "lock.shield")
                        .font(.callout)
                    Button("Allow in Privacy & Security") { model.openPrivacySettings() }.buttonStyle(.pill(.primary, expand: true))
                    if model.relaunchSuggested {
                        Button("Relaunch NinetyEight") { model.relaunch() }.buttonStyle(.pill(.secondary, expand: true))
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
                Button("Open NinetyEight") {
                    openWindow(id: "main")
                    NSApp.activate(ignoringOtherApps: true)
                }
                .buttonStyle(.pillPrimary)
                Spacer()
                Button { Task { await model.syncClockAll(manual: true) } } label: { Image(systemName: "arrow.triangle.2.circlepath") }
                    .buttonStyle(.pill).disabled(!model.isConnected).help("Sync clock now")
                Button { NSApp.terminate(nil) } label: { Image(systemName: "power") }
                    .buttonStyle(.pill).help("Quit")
            }
        }
        .padding(16)
        .frame(width: 330)
        .background(Backdrop().opacity(0.85))
        .preferredColorScheme(.dark)
    }

    private var subtitle: String {
        if let kb = model.selected { return kb.info.map { "\(kb.name) · fw \($0.firmware)" } ?? "Connecting…" }
        return model.permissionNeeded ? "Access needed" : "Not connected"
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

/// Developer aid: `NinetyEight --snapshot <dir>` renders every page (and the menu-bar panel) to PNG and quits.
@MainActor
enum Snapshotter {
    static func run(to dir: URL) async {
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let model = AppModel()
        model.readOnly = true   // snapshots must never write to a keyboard
        if !CommandLine.arguments.contains("--offline") { model.start() }
        try? await Task.sleep(for: .seconds(3))
        for page in Page.allCases {
            render(RootView(initialPage: page).environment(model), size: NSSize(width: 1600, height: 1000),
                   to: dir.appendingPathComponent(page.rawValue.replacingOccurrences(of: " ", with: "_").replacingOccurrences(of: "&", with: "and") + ".png"))
            try? await Task.sleep(for: .seconds(1.2))
        }
        render(MenuBarView().environment(model), size: NSSize(width: 330, height: 520), to: dir.appendingPathComponent("MenuBar.png"))
        try? await Task.sleep(for: .seconds(1.2))
        render(ZStack(alignment: .top) { Backdrop(); DailyCardEditor().padding(30) }.environment(model),
               size: NSSize(width: 1500, height: 1400), to: dir.appendingPathComponent("DailyCard.png"))
        try? await Task.sleep(for: .seconds(1.2))
        contactSheet(.stoic, to: dir.appendingPathComponent("Stoic.png"))
        NSApp.terminate(nil)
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


    /// Per-Key page, scrolled to the bottom, then switch pages repeatedly; report the longest
    /// main-thread stall. A hang shows up as the process never printing a result.
    static func reproHang() async {
        let model = AppModel()
        model.readOnly = true
        model.start()
        try? await Task.sleep(for: .seconds(3))
        let host = NSHostingView(rootView: RootView(initialPage: .perKey).environment(model))
        let window = NSWindow(contentRect: NSRect(x: 80, y: 80, width: 1180, height: 780),
                              styleMask: [.titled, .closable, .fullSizeContentView], backing: .buffered, defer: false)
        window.title = "NinetyEight hang test"
        window.contentView = host
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
        try? await Task.sleep(for: .seconds(1.5))
        NotificationCenter.default.post(name: .init("NinetyEight.debugSelect"), object: Set([14, 9, 15, 21, 20, 26, 27, 33, 32, 38, 39, 44]))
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
            NotificationCenter.default.post(name: .init("NinetyEight.debugPage"), object: target)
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
