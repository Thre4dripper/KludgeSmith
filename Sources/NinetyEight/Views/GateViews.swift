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
                Text("Plug the keyboard into this Mac with a USB cable. NinetyEight finds it automatically.")
                    .font(.callout).foregroundStyle(.secondary)
            }

            HStack(alignment: .top, spacing: 16) {
                step(1, "cable.connector", "Use a data cable", "Charge-only USB cables don't carry data.")
                step(2, "bolt.horizontal", "Wired connection", "Settings work over the cable, not Bluetooth or the 2.4 GHz dongle.")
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
