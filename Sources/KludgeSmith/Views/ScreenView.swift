import SwiftUI
import UniformTypeIdentifiers
import S98Kit

struct ScreenView: View {
    @Environment(AppModel.self) private var model
    @State private var tab: ScreenMode = .library
    @State private var opened = false

    var body: some View {
        VStack(alignment: .leading, spacing: 22) {
            PageHeader(title: "Screen", subtitle: "Animations, your own pictures and GIFs, a live daily card, or a rotation of favourites.") {
                // ● marks the mode the keyboard is using now.
                PillPicker(options: ScreenMode.allCases, selection: $tab) { $0 == model.screenMode ? "● \($0.rawValue)" : $0.rawValue }
            }
            ModeStrip(tab: tab)
            if let p = model.screenProgress { UploadBanner(progress: p) }
            switch tab {
            case .library: LibraryView()
            case .custom: CustomImageView()
            case .card: DailyCardEditor()
            case .rotation: RotationView()
            }
            Card {
                Label("Uploads are stored in the keyboard's flash memory and take about 13 s per frame. Occasional uploads (even several a day) are fine; avoid uploading every few minutes.",
                      systemImage: "info.circle")
                    .font(.caption).foregroundStyle(.secondary)
            }
        }
        .onAppear { if !opened { opened = true; tab = model.screenMode } }
    }
}

/// What the keyboard shows now, and how this tab relates to it.
struct ModeStrip: View {
    @Environment(AppModel.self) private var model
    let tab: ScreenMode

    var body: some View {
        let active = model.screenMode
        HStack(spacing: 12) {
            IconBadge(symbol: active.symbol, size: 30)
            VStack(alignment: .leading, spacing: 2) {
                (Text("On the keyboard: ").foregroundStyle(.secondary) + Text(active.rawValue).bold()
                 + Text(model.config.screenTitle.map { " · \($0)" } ?? ""))
                    .font(.callout).lineLimit(1)
                Text(detail(active)).font(.caption).foregroundStyle(.secondary).lineLimit(1)
            }
            Spacer()
            if tab == active {
                Chip(text: "Active mode", symbol: "checkmark.circle.fill", tint: .green)
            } else {
                Chip(text: hint, symbol: "info.circle")
            }
        }
        .padding(.horizontal, 14).padding(.vertical, 10)
        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Color.white.opacity(0.04)))
        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(Theme.stroke))
    }

    private var hint: String {
        switch tab {
        case .library: "Upload an animation to switch to Library"
        case .custom: "Upload your image to switch to it"
        case .card: "Upload the card to switch to Daily Card"
        case .rotation: "Start the rotation to switch to it"
        }
    }

    private func detail(_ mode: ScreenMode) -> String {
        switch mode {
        case .library, .custom: return "Stays until you choose something else."
        case .card:
            return model.config.dateCard.enabled ? "Refreshed \(model.config.dateCard.refresh.rawValue.lowercased())." : "Not refreshed automatically."
        case .rotation:
            let r = model.config.rotation
            let next = model.rotationNextChange.map { d in
                Calendar.current.isDateInToday(d) ? d.formatted(date: .omitted, time: .shortened) : d.formatted(date: .abbreviated, time: .shortened)
            } ?? "now"
            return "\(r.items.count) animation\(r.items.count == 1 ? "" : "s") · \(r.order.rawValue.lowercased()) · next change \(next)"
                + (model.isConnected ? "" : " (waits for USB)")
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
            HStack(alignment: .top, spacing: 14) {
                // Every section visible at once: the chips wrap onto a second line when needed.
                FlowLayout(spacing: 8, lineSpacing: 8) {
                    sectionChip(nil, "All", "square.grid.2x2", ArtLibrary.all.count)
                    ForEach(ArtSection.allCases) { s in sectionChip(s, s.rawValue, s.symbol, ArtLibrary.items(in: s).count) }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                TextField("Search", text: $search).textFieldStyle(.roundedBorder).frame(width: 200)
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
                        let model = model
                        model.uploadScreen(frames: data, delayMs: ScreenImage.delay(forFrameMs: msPerFrame), label: preset.title,
                                           preview: frames, previewMs: msPerFrame) { model.config.screenMode = .library }
                    } label: { Label("Upload to keyboard", systemImage: "arrow.up.circle.fill") }
                        .buttonStyle(.pill(.primary, expand: true))
                        .disabled(frames.isEmpty || rendering || model.isUploading)
                    let inRotation = model.config.rotation.items.contains(preset.id)
                    Button { model.toggleInRotation(preset.id) } label: {
                        Label(inRotation ? "Remove from rotation" : "Add to rotation", systemImage: inRotation ? "minus.circle" : "plus.circle")
                    }
                    .buttonStyle(.pill(.secondary, expand: true))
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

// MARK: - Your own image or GIF

struct CustomImageView: View {
    @Environment(AppModel.self) private var model
    @State private var source: ScreenImage.Source?
    @State private var fileName = ""
    @State private var zoom = 1.0
    @State private var offset = CGSize.zero
    @State private var dragStart = CGSize.zero
    @State private var dropTarget = false

    private var picked: (indices: [Int], msPerFrame: Int) {
        guard let s = source else { return ([], 0) }
        return ScreenImage.pickFrames(s.durationsMs)
    }

    var body: some View {
        Card("Image or GIF", symbol: "photo") {
            HStack(alignment: .top, spacing: 22) {
                editor
                VStack(alignment: .leading, spacing: 14) {
                    Button { choose() } label: { Label("Choose a file…", systemImage: "folder") }.buttonStyle(.pill)
                    if source != nil {
                        Text(fileName).font(.callout).lineLimit(1).foregroundStyle(.secondary)
                        HStack {
                            Image(systemName: "minus.magnifyingglass")
                            Slider(value: $zoom, in: 1...4)
                            Image(systemName: "plus.magnifyingglass")
                        }
                        Button("Reset framing") { zoom = 1; offset = .zero; dragStart = .zero }.buttonStyle(.pill)
                        let p = picked
                        Text(p.indices.count > 1
                             ? "\(p.indices.count) frames at \(p.msPerFrame) ms · upload ≈ \(ScreenImageTiming.uploadSeconds(frames: p.indices.count)) s"
                             : "Still image · upload ≈ 13 s")
                            .font(.caption).foregroundStyle(.secondary)
                    } else {
                        Text("PNG, JPEG, HEIC, WebP or animated GIF. Drag inside the preview to position it.")
                            .font(.callout).foregroundStyle(.secondary)
                    }
                    Button { uploadImage() } label: { Label("Upload to keyboard", systemImage: "arrow.up.circle.fill") }
                        .buttonStyle(.pill(.primary, expand: true))
                        .disabled(source == nil || model.isUploading)
                }
                .frame(maxWidth: 360)
            }
        }
    }

    private var editor: some View {
        let w = 560.0, h = w * 172 / 320
        return ZStack {
            RoundedRectangle(cornerRadius: 12).fill(Color.black)
            if let s = source {
                TimelineView(.periodic(from: .now, by: Double(max(picked.msPerFrame, 100)) / 1000)) { ctx in
                    let idx = picked.indices.isEmpty ? 0 : picked.indices[Int(ctx.date.timeIntervalSinceReferenceDate * 1000 / Double(max(picked.msPerFrame, 100))) % picked.indices.count]
                    if let img = ScreenImage.render(s.frames[idx], zoom: zoom, offset: CGPoint(x: offset.width / (w / 320), y: offset.height / (w / 320))) {
                        Image(decorative: img, scale: 1).resizable().interpolation(.high)
                    }
                }
            } else {
                VStack(spacing: 8) {
                    Image(systemName: "square.and.arrow.down").font(.largeTitle)
                    Text("Drop a picture or GIF here").font(.callout)
                }
                .foregroundStyle(.secondary)
            }
        }
        .frame(width: w, height: h)
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(dropTarget ? Theme.accent : Theme.stroke, lineWidth: dropTarget ? 2 : 1))
        .gesture(DragGesture()
            .onChanged { v in offset = CGSize(width: dragStart.width + v.translation.width, height: dragStart.height + v.translation.height) }
            .onEnded { _ in dragStart = offset })
        .onDrop(of: [.fileURL], isTargeted: $dropTarget) { providers in
            _ = providers.first?.loadObject(ofClass: URL.self) { url, _ in
                if let url { DispatchQueue.main.async { load(url) } }
            }
            return true
        }
    }

    private func choose() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.image, .gif, .png, .jpeg, .webP, .heic]
        if panel.runModal() == .OK, let url = panel.url { load(url) }
    }

    private func load(_ url: URL) {
        guard let s = ScreenImage.load(url) else { model.banner = .init(kind: .error, text: "Could not read that image."); return }
        source = s; fileName = url.lastPathComponent; zoom = 1; offset = .zero; dragStart = .zero
    }

    private func uploadImage() {
        guard let s = source else { return }
        let p = picked
        let off = CGPoint(x: offset.width / (560.0 / 320), y: offset.height / (560.0 / 320))
        let rendered = p.indices.compactMap { i in ScreenImage.render(s.frames[i], zoom: zoom, offset: off) }
        let frames = rendered.compactMap(ScreenImage.rgb565)
        guard !frames.isEmpty else { return }
        let model = model
        model.uploadScreen(frames: frames, delayMs: frames.count > 1 ? ScreenImage.delay(forFrameMs: p.msPerFrame) : 0,
                           label: fileName.isEmpty ? "Your image" : fileName, preview: rendered, previewMs: max(p.msPerFrame, 200)) {
            model.config.screenMode = .custom
        }
    }
}
