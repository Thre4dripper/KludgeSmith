import SwiftUI
import S98Kit

/// Shown in place of device pages until a keyboard is ready.
struct ConnectView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        VStack(spacing: 28) {
            Spacer(minLength: 20)
            TimelineView(.periodic(from: .now, by: 1.0 / 24)) { ctx in
                let t = ctx.date.timeIntervalSinceReferenceDate
                KeyboardView(colour: { k in
                    let b = KeyLayout.s98.bounds
                    let x = (k.x - b.minX) / b.width
                    let w = 0.5 + 0.5 * sin(x * 7 - t * 2.2)
                    return Theme.accent.opacity(0.15 + 0.5 * pow(w, 4))
                }, label: { _ in "" }, glow: true, screenText: "USB", gpu: true)
                .frame(maxWidth: 820, maxHeight: 300)
                .opacity(0.9)
            }

            VStack(spacing: 10) {
                Text("Connect your S98").font(.system(size: 30, weight: .bold, design: .rounded))
                Text("Plug the keyboard into this Mac with a USB cable. KludgeSmith finds it automatically.")
                    .font(.callout).foregroundStyle(.secondary)
            }

            if let link = model.wirelessLink {
                Card {
                    HStack(alignment: .top, spacing: 12) {
                        IconBadge(symbol: link.kind == .bluetooth ? "dot.radiowaves.left.and.right" : "wave.3.right", size: 34)
                        VStack(alignment: .leading, spacing: 4) {
                            Text("\(link.name) is connected over \(link.via)").font(.callout.weight(.semibold))
                            Text("Over \(link.via) the keyboard only sends keystrokes: there's no settings channel there. Plug in the cable to change lighting, update the screen or use Music Sync. You can keep typing wirelessly afterwards: the clock, lighting and screen image stay on the keyboard.")
                                .font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
                .frame(maxWidth: 900)
            }

            HStack(alignment: .top, spacing: 16) {
                step(1, "cable.connector", "Use a data cable", "Charge-only USB cables don't carry data.")
                step(2, "bolt.horizontal", "Wired connection", "The S98 only accepts settings over the cable. Bluetooth and the 2.4 GHz dongle carry keystrokes only.")
                step(3, "rectangle.on.rectangle", "More than one?", "Plug in several S98s and switch between them in the sidebar.")
            }
            .frame(maxWidth: 900)

            HStack(spacing: 8) {
                ProgressView().controlSize(.small)
                Text("Looking for keyboards…").font(.callout).foregroundStyle(.secondary)
            }
            Spacer(minLength: 20)
        }
        .frame(maxWidth: .infinity)
    }

    private func step(_ n: Int, _ symbol: String, _ title: String, _ text: String) -> some View {
        Card {
            HStack(alignment: .top, spacing: 12) {
                IconBadge(symbol: symbol, size: 34)
                VStack(alignment: .leading, spacing: 4) {
                    Text("\(n). \(title)").font(.callout.weight(.semibold))
                    Text(text).font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }
}

/// Shown when the keyboard is plugged in but macOS privacy settings block it.
struct PermissionView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        VStack(spacing: 26) {
            Spacer(minLength: 30)
            ZStack {
                Circle().fill(Theme.gradient.opacity(0.18)).frame(width: 150, height: 150).blur(radius: 6)
                Circle().strokeBorder(Theme.gradient, lineWidth: 2).frame(width: 118, height: 118)
                Image(systemName: "lock.shield.fill").font(.system(size: 50, weight: .semibold)).foregroundStyle(Theme.gradient)
            }
            VStack(spacing: 10) {
                Text("Allow keyboard access").font(.system(size: 30, weight: .bold, design: .rounded))
                Text("Your S98 is plugged in, but macOS needs your OK before KludgeSmith can talk to it.")
                    .font(.callout).foregroundStyle(.secondary)
            }

            Card {
                VStack(alignment: .leading, spacing: 14) {
                    numbered(1, "Click **Open Privacy & Security** below.")
                    numbered(2, "Under **Input Monitoring**, turn on **KludgeSmith**.")
                    numbered(3, "Come back here. KludgeSmith notices on its own, or click **Relaunch** if macOS asks.")
                    Label("Already switched on but this screen stays? That entry belongs to an older copy of the app. Select KludgeSmith in the list, remove it with **–**, then click **Relaunch** and allow it again.",
                          systemImage: "exclamationmark.triangle")
                        .font(.caption).foregroundStyle(.orange)
                    Divider().opacity(0.4)
                    Label("Why Input Monitoring? The S98's settings channel shares a USB interface with its keys, and macOS protects that whole interface. KludgeSmith only listens for the keyboard's replies and ignores everything you type.",
                          systemImage: "info.circle")
                        .font(.caption).foregroundStyle(.secondary)
                }
            }
            .frame(maxWidth: 620)

            HStack(spacing: 12) {
                Button { model.openPrivacySettings() } label: { Label("Open Privacy & Security", systemImage: "gearshape.fill") }
                    .buttonStyle(.pillPrimary)
                Button { model.relaunch() } label: { Label("Relaunch KludgeSmith", systemImage: "arrow.clockwise") }
                    .buttonStyle(PillButtonStyle(kind: model.relaunchSuggested ? .primary : .secondary))
            }
            HStack(spacing: 8) {
                ProgressView().controlSize(.small)
                Text(model.relaunchSuggested ? "Access granted. Relaunch to finish." : "Waiting for permission…")
                    .font(.callout).foregroundStyle(.secondary)
            }
            Spacer(minLength: 30)
        }
        .frame(maxWidth: .infinity)
    }

    private func numbered(_ n: Int, _ text: LocalizedStringKey) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            Text("\(n)").font(.caption.weight(.bold)).frame(width: 22, height: 22)
                .background(Circle().fill(Theme.gradient.opacity(0.4)))
            Text(text).font(.callout)
        }
    }
}

/// For layout-specific pages on regional S98 variants.
struct UnsupportedView: View {
    let feature: String
    let model: S98Model
    var body: some View {
        Card {
            HStack(spacing: 14) {
                IconBadge(symbol: "globe", size: 40, gradient: Theme.warm)
                VStack(alignment: .leading, spacing: 4) {
                    Text("\(feature) isn't available for the \(model.name) yet").font(.headline)
                    Text("This board has a regional layout KludgeSmith hasn't been verified on. Lighting, the screen and the clock still work.")
                        .font(.callout).foregroundStyle(.secondary)
                }
            }
        }
    }
}
