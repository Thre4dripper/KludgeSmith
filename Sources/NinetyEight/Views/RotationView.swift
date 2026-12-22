import SwiftUI
import S98Kit

/// Pick library animations and show them in turn, like a rotating desktop wallpaper.
struct RotationView: View {
    @Environment(AppModel.self) private var model
    @State private var section: ArtSection? = nil

    var body: some View {
        @Bindable var model = model
        let r = model.config.rotation
        let active = model.screenMode == .rotation
        let chosen = r.items.compactMap { id in ArtLibrary.all.first { $0.id == id } }
        VStack(alignment: .leading, spacing: 18) {
            HStack(alignment: .top, spacing: 18) {
                Card("In the rotation", symbol: "rectangle.stack",
                     trailing: AnyView(Chip(text: "\(chosen.count) chosen", symbol: "checkmark.circle"))) {
                    if chosen.isEmpty {
                        Text("Nothing yet. Pick animations below (or use “Add to rotation” on any library animation). The keyboard then shows them in turn.")
                            .font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                    } else {
                        LazyVGrid(columns: [GridItem(.adaptive(minimum: 150), spacing: 10)], spacing: 10) {
                            ForEach(chosen) { p in
                                ZStack(alignment: .topTrailing) {
                                    ArtCell(preset: p, selected: r.currentID == p.id && active) {}
                                    Button { model.toggleInRotation(p.id) } label: {
                                        Image(systemName: "xmark.circle.fill").font(.title3).symbolRenderingMode(.palette)
                                            .foregroundStyle(.white, Color.black.opacity(0.6))
                                    }
                                    .buttonStyle(.plain).padding(12).help("Remove from the rotation")
                                }
                            }
                        }
                        if active, let id = r.currentID, let now = ArtLibrary.all.first(where: { $0.id == id }) {
                            Label("Showing \(now.title) now", systemImage: "play.circle.fill").font(.caption).foregroundStyle(.secondary)
                        }
                    }
                }

                Card("Schedule", symbol: "clock.arrow.circlepath") {
                    PillPicker(options: RotationConfig.Order.allCases, selection: $model.config.rotation.order) { $0.rawValue }
                    Picker("Change", selection: $model.config.rotation.interval) {
                        ForEach(RotationConfig.Interval.allCases) { Text($0.rawValue).tag($0) }
                    }
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Frames per animation").font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                        PillPicker(options: [4, 8, 12], selection: $model.config.rotation.frames) { "\($0)" }
                        Text("About \(uploadTime(r.frames)) per change. Smoother needs more frames.")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                    Divider().opacity(0.4)
                    if active {
                        HStack(spacing: 8) {
                            Button { Task { await model.showNextInRotation() } } label: { Label("Next now", systemImage: "forward.fill") }
                                .buttonStyle(.pill(.primary, expand: true))
                                .disabled(chosen.isEmpty || !model.isConnected || model.isUploading)
                            Button { model.config.screenMode = .library } label: { Label("Stop", systemImage: "stop.fill") }
                                .buttonStyle(.pill(.secondary, expand: true))
                                .help("Keep the current animation and stop rotating")
                        }
                    } else {
                        Button { Task { await model.showNextInRotation() } } label: { Label("Start rotation", systemImage: "play.fill") }
                            .buttonStyle(.pill(.primary, expand: true))
                            .disabled(chosen.isEmpty || !model.isConnected || model.isUploading)
                    }
                    Text(footnote(active: active))
                        .font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                }
                .frame(width: 400)
            }

            Card("Add animations", symbol: "plus.rectangle.on.rectangle") {
                FlowLayout(spacing: 8, lineSpacing: 8) {
                    chip(nil, "All", "square.grid.2x2")
                    ForEach(ArtSection.allCases) { s in chip(s, s.rawValue, s.symbol) }
                }
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 165), spacing: 10)], spacing: 10) {
                    ForEach(ArtLibrary.all.filter { section == nil || $0.section == section }) { p in
                        let on = r.items.contains(p.id)
                        ZStack(alignment: .topTrailing) {
                            ArtCell(preset: p, selected: on) { model.toggleInRotation(p.id) }
                            if on {
                                Image(systemName: "checkmark.circle.fill").font(.title3).foregroundStyle(.white, Theme.accent2)
                                    .padding(12).allowsHitTesting(false)
                            }
                        }
                    }
                }
            }
        }
    }

    private func footnote(active: Bool) -> String {
        if !model.isConnected { return "Plug the keyboard in by USB to start. While it's unplugged, a due change simply waits." }
        return active
            ? "If the keyboard is unplugged or asleep when a change is due, the next animation goes up as soon as it's back."
            : "Starting shows the first animation now; after that it changes on the schedule."
    }

    private func uploadTime(_ frames: Int) -> String {
        let s = ScreenImageTiming.uploadSeconds(frames: frames)
        return s >= 60 ? "\(s / 60) min \(s % 60) s" : "\(s) s"
    }

    private func chip(_ s: ArtSection?, _ title: String, _ symbol: String) -> some View {
        let on = section == s
        return Button { section = s } label: {
            Label(title, systemImage: symbol).font(.callout.weight(.semibold))
                .padding(.horizontal, 12).padding(.vertical, 6)
                .background(Capsule().fill(on ? AnyShapeStyle(Theme.gradient.opacity(0.6)) : AnyShapeStyle(Color.white.opacity(0.06))))
                .overlay(Capsule().strokeBorder(on ? Color.white.opacity(0.3) : Theme.stroke))
        }
        .buttonStyle(.plain)
    }
}
