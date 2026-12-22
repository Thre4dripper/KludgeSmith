import SwiftUI
import S98Kit

enum Page: String, CaseIterable, Identifiable {
    case overview = "Overview", lighting = "Lighting", perKey = "Per-Key RGB", keymap = "Key Mapping",
         screen = "Screen", music = "Music Sync", clock = "Clock & Status", keyboard = "Keyboard", app = "App Settings"
    var id: String { rawValue }
    var symbol: String {
        switch self {
        case .overview: "square.grid.2x2"
        case .lighting: "sparkles"
        case .perKey: "paintpalette"
        case .keymap: "command"
        case .screen: "photo.on.rectangle.angled"
        case .music: "waveform"
        case .clock: "clock"
        case .keyboard: "keyboard"
        case .app: "gearshape"
        }
    }
    /// Pages that need a connected keyboard.
    var needsKeyboard: Bool { self != .app }
    static let main: [Page] = [.overview, .lighting, .perKey, .keymap, .music, .screen, .clock, .keyboard]
}

struct RootView: View {
    @Environment(AppModel.self) private var model
    @State private var page: Page

    init(initialPage: Page = .overview) { _page = State(initialValue: initialPage) }

    var body: some View {
        HStack(spacing: 0) {
            Sidebar(page: $page)
                .frame(width: 260)
            Divider().opacity(0.3)
            ZStack(alignment: .bottom) {
                Backdrop()
                content
                if let b = model.banner {
                    BannerView(banner: b)
                        .padding(.bottom, 22)
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                        .task(id: b.id) {
                            try? await Task.sleep(for: .seconds(b.kind == .error ? 6 : 3))
                            withAnimation { if model.banner == b { model.banner = nil } }
                        }
                }
            }
            .animation(.spring(duration: 0.35), value: model.banner)
            .clipped()
        }
        .frame(minWidth: 1180, minHeight: 760)
        // The title bar is hidden and the content runs to the top edge, so give the top strip back
        // its title-bar behaviour: drag to move, double-click to zoom.
        .overlay(alignment: .top) { TitleBarArea().frame(height: 30) }
        .onReceive(NotificationCenter.default.publisher(for: .init("KludgeSmith.debugPage"))) { n in
            if let raw = n.object as? String, let p = Page(rawValue: raw) { page = p }
        }
        .preferredColorScheme(.dark)
        .tint(Theme.accent)
        .ignoresSafeArea()
    }

    @ViewBuilder private var content: some View {
        // Each page gets its own ScrollView, recreated on every switch (`.id`), and no animated
        // transition inside a scroll view: animating between pages of very different heights in a
        // shared ScrollView sent SwiftUI into an endless layout loop (100% CPU hang).
        if page.needsKeyboard && model.selected == nil {
            ScrollView { Group { model.permissionNeeded ? AnyView(PermissionView()) : AnyView(ConnectView()) }.padding(32) }
                .id("gate")
        } else {
            ScrollView {
                pageBody
                .padding(.horizontal, 34).padding(.top, 40).padding(.bottom, 80)
                .frame(maxWidth: 1560)
                .frame(maxWidth: .infinity)
            }
            .id(page)
        }
    }
}

extension RootView {
    @ViewBuilder var pageBody: some View {
        switch page {
        case .overview: OverviewView(page: $page)
        case .lighting: LightingView()
        case .perKey: PerKeyView()
        case .keymap: KeymapView()
        case .screen: ScreenView()
        case .music: MusicView()
        case .clock: ClockView()
        case .keyboard: DeviceView()
        case .app: AppSettingsView()
        }
    }
}

// MARK: - Sidebar

struct Sidebar: View {
    @Environment(AppModel.self) private var model
    @Binding var page: Page

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack(spacing: 11) {
                AppIconView(size: 40)
                VStack(alignment: .leading, spacing: 1) {
                    Text("KludgeSmith").font(.system(.headline, design: .rounded))
                    Text("for RK S98").font(.caption).foregroundStyle(.secondary)
                }
            }
            .padding(.top, 38)

            keyboardsSection

            VStack(alignment: .leading, spacing: 3) {
                sectionLabel("CONTROLS")
                ForEach(Page.main) { navRow($0) }
            }

            Spacer()

            VStack(alignment: .leading, spacing: 8) {
                if let a = model.activity {
                    HStack(spacing: 8) { ProgressView().controlSize(.small); Text(a).font(.caption) }
                        .foregroundStyle(.secondary)
                }
                navRow(.app)
            }
            .padding(.bottom, 14)
        }
        .padding(.horizontal, 14)
        .frame(maxHeight: .infinity, alignment: .top)
        .background(Theme.sidebar)
    }

    private func sectionLabel(_ s: String) -> some View {
        Text(s).font(.caption2.weight(.bold)).kerning(1.2).foregroundStyle(.tertiary).padding(.leading, 8).padding(.bottom, 4)
    }

    @ViewBuilder private var keyboardsSection: some View {
        VStack(alignment: .leading, spacing: 6) {
            sectionLabel(model.keyboards.count > 1 ? "KEYBOARDS · \(model.keyboards.count)" : "KEYBOARD")
            if model.keyboards.isEmpty {
                HStack(spacing: 10) {
                    Image(systemName: model.permissionNeeded ? "lock.fill" : "cable.connector.slash")
                        .foregroundStyle(model.permissionNeeded ? Color.orange : Color.secondary)
                        .frame(width: 30, height: 30)
                        .background(RoundedRectangle(cornerRadius: 9).fill(Color.white.opacity(0.06)))
                    VStack(alignment: .leading, spacing: 1) {
                        Text(model.permissionNeeded ? "Access needed" : "Not connected").font(.callout.weight(.medium))
                        Text(model.permissionNeeded ? "Allow Input Monitoring" : "Plug in by USB").font(.caption).foregroundStyle(.secondary)
                    }
                }
                .padding(10)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(RoundedRectangle(cornerRadius: 12).fill(Color.white.opacity(0.035)))
            } else {
                ForEach(model.keyboards) { kb in keyboardRow(kb) }
            }
        }
    }

    private func keyboardRow(_ kb: Keyboard) -> some View {
        let isSel = kb.id == model.selected?.id
        return Button { model.select(kb) } label: {
            HStack(spacing: 10) {
                ZStack(alignment: .bottomTrailing) {
                    Image(systemName: "keyboard.fill").font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(isSel ? AnyShapeStyle(.white) : AnyShapeStyle(Theme.gradient))
                        .frame(width: 30, height: 30)
                        .background(RoundedRectangle(cornerRadius: 9).fill(isSel ? AnyShapeStyle(Theme.gradient) : AnyShapeStyle(Color.white.opacity(0.06))))
                    StatusDot(on: kb.isReady).scaleEffect(0.8).offset(x: 3, y: 3)
                }
                VStack(alignment: .leading, spacing: 1) {
                    Text(kb.name).font(.callout.weight(.semibold))
                    Text(kb.info.map { "fw \($0.firmware) · \(kb.port.replacingOccurrences(of: "USB bus ", with: "bus "))" } ?? "Connecting…")
                        .font(.caption).foregroundStyle(.secondary).lineLimit(1)
                }
                Spacer(minLength: 0)
            }
            .padding(9)
            .background(RoundedRectangle(cornerRadius: 12).fill(isSel ? Color.white.opacity(0.08) : Color.clear))
            .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(isSel ? Color.white.opacity(0.12) : .clear))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func navRow(_ p: Page) -> some View {
        let locked = p.needsKeyboard && model.selected == nil
        let isSel = page == p
        return Button { page = p } label: {
            HStack(spacing: 11) {
                Image(systemName: p.symbol).font(.system(size: 14, weight: .medium))
                    .frame(width: 20)
                    .foregroundStyle(isSel ? AnyShapeStyle(Theme.gradient) : AnyShapeStyle(Color.secondary))
                Text(p.rawValue).font(.callout.weight(isSel ? .semibold : .regular))
                Spacer()
                if locked { Image(systemName: "lock.fill").font(.caption2).foregroundStyle(.tertiary) }
            }
            .padding(.horizontal, 10).padding(.vertical, 8)
            .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(isSel ? Color.white.opacity(0.08) : .clear))
            .overlay(alignment: .leading) {
                if isSel { Capsule().fill(Theme.gradient).frame(width: 3, height: 18).offset(x: -2) }
            }
            .opacity(locked ? 0.55 : 1)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Overview

struct OverviewView: View {
    @Environment(AppModel.self) private var model
    @Binding var page: Page

    var body: some View {
        let kb = model.selected
        VStack(alignment: .leading, spacing: 24) {
            PageHeader(title: kb?.name ?? "Overview", subtitle: "Controlled natively on macOS over USB.") {
                HStack(spacing: 8) {
                    if let f = kb?.info?.firmware { Chip(text: "Firmware \(f)", symbol: "cpu") }
                    Chip(text: kb?.model.verified == true ? "US layout" : "Regional layout", symbol: "globe")
                    Chip(text: "Connected", symbol: "checkmark.circle.fill", tint: .green)
                }
            }

            TimelineView(.periodic(from: .now, by: overviewTick)) { ctx in
                let t = ctx.date.timeIntervalSinceReferenceDate
                let effect = model.profile?.effect ?? .off
                KeyboardView(colour: { EffectPreview.colour(for: $0, effect: effect, profile: model.profile,
                                                            table: model.config.effectColors, perKey: model.config.perKey, t: t) },
                             screenText: clockText(ctx.date),
                             screenImage: screenFrame(t), gpu: true)
                    .frame(maxHeight: 440)
                    .padding(.vertical, 6)
            }

            HStack(spacing: 16) {
                stat("sparkles", "Lighting", model.profile?.effect.name ?? "—") { page = .lighting }
                stat("sun.max.fill", "Brightness", model.profile.map { "\($0.brightness(for: $0.effect)) / 5" } ?? "—") { page = .lighting }
                stat("clock.fill", "Screen clock", model.config.clockSync ? (model.config.twelveHour ? "12-hour" : "24-hour") : "Off") { page = .clock }
                stat("arrow.triangle.2.circlepath", "Last sync",
                     model.lastClockSync.map { $0.formatted(date: .omitted, time: .shortened) } ?? "—") { page = .clock }
            }

            HStack(alignment: .top, spacing: 16) {
            Card("Quick effects", symbol: "wand.and.stars",
                 trailing: AnyView(Button("All effects") { page = .lighting }.buttonStyle(.pill))) {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 130), spacing: 10)], spacing: 10) {
                    ForEach([LightingEffect.off, .staticLight, .breathing, .rainbow, .ripple, .neonStream, .starsTwinkle, .custom]) { e in
                        Tile(selected: model.profile?.effect == e, action: { model.setEffect(e) }) {
                            VStack(spacing: 6) {
                                Image(systemName: e.symbol).font(.title3)
                                Text(e.name).font(.caption.weight(.medium)).lineLimit(1)
                            }
                        }
                    }
                }
            }
            screenCard.frame(width: 420)
            }
        }
    }

    /// Redraw rate: smooth only when something moves (animated effect or animated screen image).
    private var overviewTick: TimeInterval {
        var t = (model.profile?.effect.isAnimated ?? false) ? 1.0 / 24 : 1.0
        if model.screenPreview.count > 1 { t = min(t, Double(model.screenPreviewMs) / 1000) }
        return t
    }

    /// Current frame of what's on the keyboard screen (animated from the saved preview).
    private func screenFrame(_ t: TimeInterval) -> CGImage? {
        let f = model.screenPreview
        guard !f.isEmpty else { return nil }
        return f[Int(t * 1000 / Double(model.screenPreviewMs)) % f.count]
    }

    private var screenCard: some View {
        Card("On the screen", symbol: "photo.on.rectangle.angled",
             trailing: AnyView(HStack(spacing: 6) {
                 Button("Re-send") { model.resendScreen() }.buttonStyle(.pill)
                     .disabled(model.isUploading || model.screenPreview.isEmpty)
                     .help("Upload this again, e.g. if the keyboard shows a glitched or half-drawn image")
                 Button("Change") { page = .screen }.buttonStyle(.pill)
             })) {
            if model.screenPreview.isEmpty {
                Text("Nothing uploaded from this app yet. Pick an animation, your own GIF, or the daily card.")
                    .font(.callout).foregroundStyle(.secondary)
            } else {
                TimelineView(.periodic(from: .now, by: Double(model.screenPreviewMs) / 1000)) { ctx in
                    if let img = screenFrame(ctx.date.timeIntervalSinceReferenceDate) {
                        Image(decorative: img, scale: 1).resizable().interpolation(.high)
                            .aspectRatio(320 / 172, contentMode: .fit)
                            .clipShape(RoundedRectangle(cornerRadius: 10))
                            .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(Theme.stroke))
                    }
                }
                HStack {
                    Text(model.config.screenTitle ?? "Screen image").font(.callout.weight(.semibold)).lineLimit(1)
                    Spacer()
                    if let d = model.config.screenUploadedAt {
                        Text(d.formatted(date: .abbreviated, time: .shortened)).font(.caption).foregroundStyle(.secondary)
                    }
                }
                Text("\(model.screenPreview.count) frame\(model.screenPreview.count == 1 ? "" : "s") · shown on the keyboard's picture page")
                    .font(.caption).foregroundStyle(.secondary)
            }
        }
    }

    func clockText(_ d: Date) -> String {
        let c = Calendar.current.dateComponents([.hour, .minute], from: d)
        return String(format: "%02d:%02d", model.displayHour(c.hour ?? 0), c.minute ?? 0)
    }

    private func stat(_ symbol: String, _ title: String, _ value: String, action: @escaping () -> Void) -> some View {
        Tile(selected: false, action: action) {
            HStack(spacing: 12) {
                IconBadge(symbol: symbol, size: 36)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(.caption).foregroundStyle(.secondary)
                    Text(value).font(.system(.title3, design: .rounded).weight(.semibold)).lineLimit(1).minimumScaleFactor(0.7)
                }
                Spacer(minLength: 0)
            }
            .padding(.vertical, 4)
        }
    }
}

// MARK: - Lighting

struct LightingView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        let profile = model.profile
        let effect = profile?.effect ?? .off
        VStack(alignment: .leading, spacing: 24) {
            PageHeader(title: "Lighting", subtitle: "Pick an effect and tune it. Changes go to the keyboard automatically.") {
                Chip(text: effect.name, symbol: effect.symbol)
            }

            TimelineView(.periodic(from: .now, by: effect.isAnimated ? 1.0 / 24 : 1.0)) { ctx in
                KeyboardView(colour: { EffectPreview.colour(for: $0, effect: effect, profile: profile, table: model.config.effectColors,
                                                            perKey: model.config.perKey, t: ctx.date.timeIntervalSinceReferenceDate) }, gpu: true)
                    .frame(maxHeight: 370)
            }

            HStack(alignment: .top, spacing: 18) {
                Card("Effect", symbol: "wand.and.stars") {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 170), spacing: 10)], spacing: 10) {
                        ForEach(LightingEffect.allCases) { e in
                            Tile(selected: effect == e, action: { model.setEffect(e) }) {
                                HStack(spacing: 10) {
                                    Image(systemName: e.symbol).frame(width: 20)
                                    Text(e.name).font(.callout).lineLimit(1)
                                    Spacer(minLength: 0)
                                }
                            }
                        }
                    }
                }

                VStack(spacing: 18) {
                    Card("Adjust", symbol: "slider.horizontal.3") {
                        LevelPicker(label: "Brightness", symbol: "sun.max", levels: Profile.brightnessLevels,
                                    value: Binding(get: { profile?.brightness(for: effect) ?? 0 },
                                                   set: { v in model.editLighting { $0.setBrightness(v, for: effect) } }),
                                    enabled: effect.hasBrightness)
                        LevelPicker(label: "Speed", symbol: "hare", levels: Profile.speedLevels,
                                    value: Binding(get: { profile?.speed(for: effect) ?? 0 },
                                                   set: { v in model.editLighting { $0.setSpeed(v, for: effect) } }),
                                    enabled: effect.hasSpeed)
                    }
                    if effect.hasColour {
                        ColourSlotsCard(effect: effect)
                    } else if effect != .off {
                        Card("Colour", symbol: "paintpalette") {
                            Text(effect == .custom ? "Per-key colours are set on the Per-Key RGB page."
                                                   : "This effect uses its own built-in colours.")
                                .font(.callout).foregroundStyle(.secondary)
                        }
                    }
                }
                .frame(width: 400)
            }
            .disabled(profile == nil)
        }
    }
}

struct ColourSlotsCard: View {
    @Environment(AppModel.self) private var model
    let effect: LightingEffect

    var body: some View {
        let current = model.profile?.colourSlot(for: effect) ?? 0
        Card("Colour", symbol: "paintpalette") {
            Text("Click a swatch to use it; use the well under it to change its colour.").font(.caption).foregroundStyle(.secondary)
            HStack(spacing: 12) {
                ForEach(0..<7, id: \.self) { slot in
                    let rgb = model.config.effectColors[effect, slot]
                    VStack(spacing: 6) {
                        Circle().fill(rgb.color)
                            .frame(width: 32, height: 32)
                            .overlay(Circle().strokeBorder(Color.white, lineWidth: current == slot ? 2.5 : 0))
                            .shadow(color: rgb.color.opacity(0.8), radius: current == slot ? 9 : 0)
                            .scaleEffect(current == slot ? 1.08 : 1)
                            .animation(.spring(duration: 0.25), value: current)
                            .onTapGesture { model.editLighting { $0.setColourSlot(slot, for: effect) } }
                        ColorPicker("", selection: Binding(get: { rgb.color },
                                                           set: { let v = RGB($0); if !v.isClose(to: rgb) { model.setEffectColour(v, slot: slot, for: effect) } }),
                                    supportsOpacity: false)
                            .labelsHidden()
                            .scaleEffect(0.7)
                    }
                }
            }
            if effect.hasMulticolour {
                SettingRow(symbol: "rainbow", title: "Multicolour", subtitle: "Cycle through all colours") {
                    Toggle("", isOn: Binding(get: { current == 7 },
                                             set: { on in model.editLighting { $0.setColourSlot(on ? 7 : 0, for: effect) } }))
                        .toggleStyle(.switch).labelsHidden()
                }
            }
        }
    }
}

/// An invisible title-bar strip: drag moves the window; double-click does what the user chose in
/// System Settings ▸ Desktop & Dock ▸ "Double-click a window's title bar to" (Zoom by default).
/// The traffic-light buttons sit above it in the window's own title-bar view, so they still work.
struct TitleBarArea: NSViewRepresentable {
    func makeNSView(context: Context) -> NSView { StripView() }
    func updateNSView(_ nsView: NSView, context: Context) {}

    final class StripView: NSView {
        override var mouseDownCanMoveWindow: Bool { true }
        override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
        override func mouseDown(with event: NSEvent) {
            guard let window else { return }
            if event.clickCount == 2 {
                switch UserDefaults.standard.string(forKey: "AppleActionOnDoubleClick") ?? "Maximize" {
                case "Minimize": window.performMiniaturize(nil)
                case "None": break
                default: window.performZoom(nil)          // "Maximize" / "Fill" / "Zoom"
                }
            } else {
                window.performDrag(with: event)
            }
        }
    }
}
