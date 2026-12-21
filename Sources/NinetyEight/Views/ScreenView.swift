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
