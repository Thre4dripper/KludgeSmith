import SwiftUI
import UniformTypeIdentifiers
import S98Kit

struct ScreenView: View {
    @Environment(AppModel.self) private var model
    enum Tab: String, CaseIterable { case library = "Library", custom = "Your Image", card = "Daily Card" }
    @State private var tab: Tab = .library

    var body: some View {
        VStack(alignment: .leading, spacing: 22) {
            PageHeader(title: "Screen", subtitle: "Animations, your own pictures and GIFs, or a live daily card on the 320 × 172 screen.") {
                PillPicker(options: Tab.allCases, selection: $tab) { $0.rawValue }
            }
            if let p = model.screenProgress { UploadBanner(progress: p) }
            switch tab {
            case .library: LibraryView()
            case .custom: CustomImageView()
            case .card: DailyCardEditor()
            }
            Card {
                Label("Uploads are stored in the keyboard's flash memory and take about 13 s per frame. Occasional uploads (even several a day) are fine; avoid uploading every few minutes.",
                      systemImage: "info.circle")
                    .font(.caption).foregroundStyle(.secondary)
            }
        }
    }
}

struct UploadBanner: View {
    @Environment(AppModel.self) private var model
    let progress: Double
    var body: some View {
        Card {
            HStack(spacing: 14) {
                IconBadge(symbol: "arrow.up.circle.fill", size: 34)
                VStack(alignment: .leading, spacing: 6) {
                    Text("Uploading to the keyboard… \(Int(progress * 100))%").font(.callout.weight(.semibold))
                    ProgressView(value: progress).tint(Theme.accent2)
                }
                Button("Cancel") { model.cancelUpload() }.buttonStyle(.pill)
            }
        }
    }
}

// MARK: - Library

@MainActor
final class ArtThumbCache {
    static let shared = ArtThumbCache()
    var stills: [String: CGImage] = [:]
    var loops: [String: [CGImage]] = [:]
    private var order: [String] = []

    func storeLoop(_ id: String, _ frames: [CGImage]) {
        loops[id] = frames
        order.removeAll { $0 == id }; order.append(id)
        if order.count > 16 { loops[order.removeFirst()] = nil }
    }
}

struct LibraryView: View {
    @Environment(AppModel.self) private var model
    @State private var section: ArtSection? = nil
    @State private var search = ""
    @State private var selected: ArtPreset?

    private var items: [ArtPreset] {
        ArtLibrary.all.filter { p in
            (section == nil || p.section == section) && (search.isEmpty || p.title.localizedCaseInsensitiveContains(search))
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 10) {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 6) {
                        sectionChip(nil, "All", "square.grid.2x2", ArtLibrary.all.count)
                        ForEach(ArtSection.allCases) { s in sectionChip(s, s.rawValue, s.symbol, ArtLibrary.items(in: s).count) }
                    }
                }
                TextField("Search", text: $search).textFieldStyle(.roundedBorder).frame(width: 180)
            }

            if let p = selected { ArtDetail(preset: p) { selected = nil } }

            LazyVGrid(columns: [GridItem(.adaptive(minimum: 200), spacing: 14)], spacing: 14) {
                ForEach(items) { p in
                    ArtCell(preset: p, selected: selected?.id == p.id) { selected = p }
                }
            }
        }
    }

    private func sectionChip(_ s: ArtSection?, _ title: String, _ symbol: String, _ count: Int) -> some View {
        let on = section == s
        return Button { section = s } label: {
            HStack(spacing: 6) {
                Image(systemName: symbol).font(.caption.weight(.bold))
                Text(title).font(.callout.weight(.semibold))
                Text("\(count)").font(.caption2.weight(.bold)).foregroundStyle(.secondary)
            }
            .padding(.horizontal, 12).padding(.vertical, 7)
            .background(Capsule().fill(on ? AnyShapeStyle(Theme.gradient.opacity(0.6)) : AnyShapeStyle(Color.white.opacity(0.06))))
            .overlay(Capsule().strokeBorder(on ? Color.white.opacity(0.3) : Theme.stroke))
        }
        .buttonStyle(.plain)
    }
}

struct ArtCell: View {
    let preset: ArtPreset
    let selected: Bool
    let action: () -> Void
    @State private var hover = false
    @State private var loop: [CGImage] = []
    @State private var still: CGImage?

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 8) {
                ZStack {
                    Color.black
                    if hover, !loop.isEmpty {
                        TimelineView(.periodic(from: .now, by: Double(preset.loopMs) / Double(loop.count) / 1000)) { ctx in
                            let i = Int(ctx.date.timeIntervalSinceReferenceDate * 1000 / (Double(preset.loopMs) / Double(loop.count))) % loop.count
                            Image(decorative: loop[i], scale: 1).resizable()
                        }
                    } else if let still {
                        Image(decorative: still, scale: 1).resizable()
                    } else {
                        ProgressView().controlSize(.small)
                    }
                }
                .aspectRatio(320 / 172, contentMode: .fit)
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .strokeBorder(selected ? Theme.accent2 : Color.white.opacity(hover ? 0.25 : 0.08), lineWidth: selected ? 2 : 1))
                HStack {
                    Text(preset.title).font(.callout.weight(.semibold)).lineLimit(1)
                    Spacer()
                    Image(systemName: preset.section.symbol).font(.caption).foregroundStyle(.secondary)
                }
            }
            .padding(8)
            .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Color.white.opacity(hover || selected ? 0.07 : 0.03)))
            .scaleEffect(hover ? 1.015 : 1)
            .animation(.easeOut(duration: 0.15), value: hover)
        }
        .buttonStyle(.plain)
        .onHover { h in
            hover = h
            if h, loop.isEmpty { loadLoop() }
        }
        .task(id: preset.id) { await loadStill() }
    }

    private func loadStill() async {
        if let s = ArtThumbCache.shared.stills[preset.id] { still = s; return }
        let p = preset
        let img = await Task.detached(priority: .utility) { ArtRenderer.frame(p, phase: 0.3, scale: 0.6) }.value
        if let img { ArtThumbCache.shared.stills[p.id] = img; still = img }
    }

    private func loadLoop() {
        if let l = ArtThumbCache.shared.loops[preset.id] { loop = l; return }
        let p = preset
        Task {
            let frames = await Task.detached(priority: .userInitiated) { ArtRenderer.frames(p, count: 12, scale: 0.6).images }.value
            ArtThumbCache.shared.storeLoop(p.id, frames)
            loop = frames
        }
    }
}

struct ArtDetail: View {
    @Environment(AppModel.self) private var model
    let preset: ArtPreset
    let close: () -> Void
    @State private var frameCount = 12
    @State private var frames: [CGImage] = []
    @State private var msPerFrame = 200
    @State private var rendering = false

    var body: some View {
        Card(preset.title, symbol: preset.section.symbol,
             trailing: AnyView(Button { close() } label: { Image(systemName: "xmark") }.buttonStyle(.pill))) {
            HStack(alignment: .top, spacing: 22) {
                ZStack {
                    Color.black
                    if !frames.isEmpty {
                        TimelineView(.periodic(from: .now, by: Double(msPerFrame) / 1000)) { ctx in
                            let i = Int(ctx.date.timeIntervalSinceReferenceDate * 1000 / Double(msPerFrame)) % frames.count
                            Image(decorative: frames[i], scale: 2).resizable().interpolation(.high)
                        }
                    } else { ProgressView() }
                }
                .frame(width: 560, height: 560 * 172 / 320)
                .clipShape(RoundedRectangle(cornerRadius: 12))
                .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(Theme.stroke))

                VStack(alignment: .leading, spacing: 14) {
                    Text("Preview at the keyboard's real speed. Fewer frames upload faster; more frames look smoother.")
                        .font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                    PillPicker(options: [4, 8, 12, 20], selection: $frameCount) { "\($0) frames" }
                    HStack(spacing: 16) {
                        Label("\(msPerFrame) ms / frame", systemImage: "timer")
                        Label("~\(uploadTime) upload", systemImage: "arrow.up.circle")
                    }
                    .font(.callout).foregroundStyle(.secondary)
                    Button {
                        let data = frames.compactMap(ScreenImage.rgb565)
                        model.uploadScreen(frames: data, delayMs: ScreenImage.delay(forFrameMs: msPerFrame), label: preset.title,
                                           preview: frames, previewMs: msPerFrame)
                    } label: { Label("Upload to keyboard", systemImage: "arrow.up.circle.fill") }
                        .buttonStyle(.pill(.primary, expand: true))
                        .disabled(frames.isEmpty || rendering || model.isUploading)
                    Button { exportGIF() } label: { Label("Export as GIF…", systemImage: "square.and.arrow.up") }
                        .buttonStyle(.pill(.secondary, expand: true))
                        .disabled(frames.isEmpty)
                }
                .frame(maxWidth: 380)
            }
        }
        .task(id: "\(preset.id)-\(frameCount)") { await render() }
    }

    private var uploadTime: String {
        let s = ScreenImageTiming.uploadSeconds(frames: frameCount)
        return s >= 60 ? "\(s / 60) min \(s % 60) s" : "\(s) s"
    }

    private func render() async {
        rendering = true
        let p = preset, n = frameCount
        let result = await Task.detached(priority: .userInitiated) { ArtRenderer.frames(p, count: n, scale: 2) }.value
        frames = result.images
        msPerFrame = result.msPerFrame
        rendering = false
    }

    private func exportGIF() {
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.gif]
        panel.nameFieldStringValue = preset.title + ".gif"
        guard panel.runModal() == .OK, let url = panel.url else { return }
        let p = preset, n = frameCount
        Task.detached {
            let r = ArtRenderer.frames(p, count: n, scale: 1)
            let ok = ArtRenderer.exportGIF(r.images, msPerFrame: r.msPerFrame, to: url)
            await MainActor.run { if ok { model.notify("Saved \(url.lastPathComponent)") } }
        }
    }
}
