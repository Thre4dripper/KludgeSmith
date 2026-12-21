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

