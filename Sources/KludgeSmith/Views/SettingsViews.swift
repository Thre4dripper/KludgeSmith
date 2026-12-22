import SwiftUI
import S98Kit

// MARK: - Clock & status

struct ClockView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        @Bindable var model = model
        VStack(alignment: .leading, spacing: 24) {
            PageHeader(title: "Clock & Status", subtitle: "What the keyboard's screen shows next to the time.")

            HStack(alignment: .top, spacing: 18) {
                Card("Clock", symbol: "clock") {
                    TimelineView(.periodic(from: .now, by: 1)) { ctx in
                        let c = Calendar.current.dateComponents([.hour, .minute, .second], from: ctx.date)
                        HStack(alignment: .firstTextBaseline, spacing: 10) {
                            Text(String(format: "%02d:%02d", model.displayHour(c.hour ?? 0), c.minute ?? 0))
                                .font(.system(size: 64, weight: .bold, design: .rounded)).monospacedDigit()
                                .foregroundStyle(Theme.gradient)
                            Text(String(format: ":%02d", c.second ?? 0))
                                .font(.system(size: 28, weight: .semibold, design: .rounded)).monospacedDigit()
                                .foregroundStyle(.secondary)
                        }
                        .shadow(color: Theme.accent.opacity(0.35), radius: 16)
                    }
                    Text("This is what the keyboard shows.").font(.caption).foregroundStyle(.secondary)

                    PillPicker(options: [false, true], selection: $model.config.twelveHour) { $0 ? "12-hour" : "24-hour" }
                        .onChange(of: model.config.twelveHour) { _, _ in Task { await model.syncClockAll() } }

                    SettingRow(symbol: "arrow.triangle.2.circlepath", title: "Keep the clock in sync",
                               subtitle: "Once a minute, on the minute, and right after you plug in or wake the Mac.") {
                        Toggle("", isOn: $model.config.clockSync).toggleStyle(.switch).labelsHidden()
                    }
                    HStack {
                        Text(model.lastClockSync.map { "Last sync \($0.formatted(date: .omitted, time: .standard))" } ?? "Not synced yet")
                            .font(.caption).foregroundStyle(.secondary)
                        Spacer()
                        Button("Sync now") { Task { await model.syncClockAll(manual: true) } }.buttonStyle(.pill)
                    }
                }

                VStack(spacing: 18) {
                    Card("Status values", symbol: "gauge.with.dots.needle.50percent") {
                        SettingRow(symbol: "speaker.wave.2.fill", title: "Mac volume",
                                   subtitle: "Sent when it changes. Some firmware shows only the knob's own volume.") {
                            Toggle("", isOn: $model.config.sendVolume).toggleStyle(.switch).labelsHidden()
                        }
                        SettingRow(symbol: "cpu", title: "CPU and memory", subtitle: "Updated with each minute's sync.") {
                            Toggle("", isOn: $model.config.sendStats).toggleStyle(.switch).labelsHidden()
                        }
                    }
                    Card("Good to know", symbol: "info.circle") {
                        VStack(alignment: .leading, spacing: 8) {
                            bullet("12-hour mode is simulated: the firmware has no 12-hour setting, so the hour is sent already converted (17:30 → 05:30). There is no AM/PM marker.")
                            bullet("The date stays in the firmware's YYYY-MM-DD order. For DD-MM-YYYY, use the daily date card on the Screen page.")
                            bullet("Clock updates are lightweight and never touch the keyboard's saved settings. The official Windows app sends one every second.")
                        }
                    }
                }
                .frame(width: 440)
            }
        }
    }

    private func bullet(_ s: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Circle().fill(Theme.gradient).frame(width: 5, height: 5).offset(y: -2)
            Text(s).font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
        }
    }
}

// MARK: - Keyboard

struct DeviceView: View {
    @Environment(AppModel.self) private var model
    @State private var confirmReset = false

    private let sleepOptions: [(String, Double)] = [("Never", 0), ("1 min", 1), ("3 min", 3), ("5 min", 5),
                                                     ("10 min", 10), ("15 min", 15), ("30 min", 30)]

    var body: some View {
        let kb = model.selected
        VStack(alignment: .leading, spacing: 24) {
            PageHeader(title: "Keyboard", subtitle: "Behaviour stored on the keyboard itself.")

            HStack(alignment: .top, spacing: 18) {
                Card("Behaviour", symbol: "slider.horizontal.3") {
                    SettingRow(symbol: "lock.square", title: "Lock the Windows key", subtitle: "Stops accidental Start-menu presses in games.") {
                        Toggle("", isOn: Binding(get: { model.profile?.winKeyLock ?? false },
                                                 set: { v in model.editLighting { $0.winKeyLock = v } }))
                            .toggleStyle(.switch).labelsHidden()
                    }
                    SettingRow(symbol: "arrow.up.arrow.down.square", title: "Swap WASD and arrows", subtitle: "WASD types arrows and arrows type WASD.") {
                        Toggle("", isOn: Binding(get: { model.profile?.wasdArrowSwap ?? false },
                                                 set: { v in model.editLighting { $0.wasdArrowSwap = v } }))
                            .toggleStyle(.switch).labelsHidden()
                    }
                    SettingRow(symbol: "moon.zzz", title: "Light sleep", subtitle: "Turn the lighting off after the keyboard is idle. Only when wireless: on the USB cable the lights stay on.") {
                        Picker("", selection: Binding(get: { model.profile?.sleepMinutes ?? 5 },
                                                      set: { v in model.editLighting { $0.sleepMinutes = v } })) {
                            ForEach(sleepOptions, id: \.1) { Text($0.0).tag($0.1) }
                        }
                        .labelsHidden().frame(width: 110)
                    }
                }
                .disabled(model.profile == nil)

                Card("This keyboard", symbol: "info.circle") {
                    row("Model", kb?.name ?? "—")
                    row("Firmware", kb?.info?.firmware ?? "—")
                    row("Connection", kb?.port ?? "—")
                    row("USB ID", kb.map { String(format: "258a:%04x", $0.model.productID) } ?? "—")
                    row("ID bytes", kb?.info.map { $0.idBytes.map { String(format: "%02x", $0) }.joined(separator: " ") } ?? "—")
                    row("Support", kb?.model.verified == true ? "Full" : "Lighting, screen, clock")
                    Button("Re-read from keyboard") { Task { await model.refresh() } }.buttonStyle(.pill)
                }
                .frame(width: 420)
            }

            Card("Factory reset", symbol: "arrow.counterclockwise",
                 trailing: AnyView(Button("Factory reset…") { confirmReset = true }.buttonStyle(.pillDestructive))) {
                Text("Restores the keyboard's own defaults: lighting, key maps and settings. Your app settings (colours, saved key maps) are kept.")
                    .font(.callout).foregroundStyle(.secondary)
            }
        }
        .confirmationDialog("Reset \(kb?.name ?? "the keyboard") to factory settings?", isPresented: $confirmReset) {
            Button("Reset keyboard", role: .destructive) { Task { await model.factoryReset() } }
        } message: {
            Text("Lighting, key mapping and keyboard settings go back to their defaults.")
        }
    }

    func row(_ k: String, _ v: String) -> some View {
        HStack { Text(k).foregroundStyle(.secondary); Spacer(); Text(v).monospaced().lineLimit(1) }.font(.callout)
    }
}

// MARK: - App settings (available without a keyboard)

struct AppSettingsView: View {
    @Environment(AppModel.self) private var model
    @Environment(Updater.self) private var updater
    @State private var access = S98Hub.accessGranted

    var body: some View {
        VStack(alignment: .leading, spacing: 24) {
            PageHeader(title: "App Settings", subtitle: "KludgeSmith itself.")

            HStack(alignment: .top, spacing: 18) {
                Card("General", symbol: "gearshape") {
                    SettingRow(symbol: "power", title: "Open at login", subtitle: "Keeps the screen clock synced from the menu bar.") {
                        Toggle("", isOn: Binding(get: { model.launchAtLogin }, set: { model.setLaunchAtLogin($0) }))
                            .toggleStyle(.switch).labelsHidden()
                    }
                    SettingRow(symbol: "hand.raised.fill", title: "Input Monitoring",
                               subtitle: access ? "Allowed" : "Needed to talk to the keyboard") {
                        Button(access ? "Review" : "Allow…") { model.openPrivacySettings() }.buttonStyle(access ? .pill : .pillPrimary)
                    }
                    SettingRow(symbol: "doc.text", title: "Settings file", subtitle: "Colours and key maps the app keeps for you.") {
                        Button("Show in Finder") { NSWorkspace.shared.activateFileViewerSelecting([ConfigStore.url]) }.buttonStyle(.pill)
                    }
                }
                Card("About", symbol: "sparkles") {
                    HStack(spacing: 14) {
                        AppIconView(size: 64)
                        VStack(alignment: .leading, spacing: 3) {
                            Text("KludgeSmith").font(.system(.title2, design: .rounded).weight(.bold))
                            Text("Version \(Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "dev")")
                                .font(.callout).foregroundStyle(.secondary)
                        }
                    }
                    Text("An unofficial macOS app for Royal Kludge keyboards, built around the RK S98. Not affiliated with RK.")
                        .font(.callout).foregroundStyle(.secondary)
                    Divider().opacity(0.4)
                    updatesSection
                }
                .frame(width: 420)
            }
        }
        .task {
            while !Task.isCancelled {
                access = S98Hub.accessGranted
                try? await Task.sleep(for: .seconds(2))
            }
        }
    }
}

extension AppSettingsView {
    @ViewBuilder var updatesSection: some View {
        if updater.available {
            @Bindable var updater = updater
            SettingRow(symbol: "arrow.down.circle", title: "Updates",
                       subtitle: updater.lastCheck.map { "Last checked \($0.formatted(.relative(presentation: .named)))" } ?? "New versions install with one click.") {
                Button("Check Now") { updater.checkForUpdates() }.buttonStyle(.pillPrimary).disabled(!updater.canCheck)
            }
            SettingRow(symbol: "clock.arrow.circlepath", title: "Check automatically", subtitle: "Once a day, from GitHub Releases.") {
                Toggle("", isOn: $updater.checksAutomatically).toggleStyle(.switch).labelsHidden()
            }
        } else {
            SettingRow(symbol: "arrow.down.circle", title: "Updates",
                       subtitle: "Available in release builds downloaded from GitHub.") { EmptyView() }
        }
    }
}
