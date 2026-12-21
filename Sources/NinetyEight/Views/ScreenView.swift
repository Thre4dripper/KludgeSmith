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
