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
