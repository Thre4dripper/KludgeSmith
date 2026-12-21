import SwiftUI
import S98Kit

struct PerKeyView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        if let m = model.selected?.model, !m.verified {
            VStack(alignment: .leading, spacing: 24) {
                PageHeader(title: "Per-Key RGB", subtitle: "Paint every key its own colour.")
                UnsupportedView(feature: "Per-key RGB", model: m)
            }
        } else {
            PerKeyEditor()
        }
    }
}

struct PerKeyEditor: View {
    @Environment(AppModel.self) private var model
    @State private var selection: Set<Int> = []
    @State private var marqueeBase: Set<Int>?
    @State private var activeID: UUID?
    @State private var brush = Color(red: 0.49, green: 0.38, blue: 1.0)
    @State private var undo: [LayerStack] = []
    @State private var redo: [LayerStack] = []

    private var stack: LayerStack { model.layerStack }
    private var active: LightLayer? { stack.layers.first { $0.id == activeID } }

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            PageHeader(title: "Per-Key RGB",
                       subtitle: "Select keys (click, ⌘/⇧-click, or drag a box), then build your design from layers. The top layer wins.") {
                HStack(spacing: 8) {
                    Chip(text: selection.isEmpty ? "No keys selected" : "\(selection.count) selected", symbol: "cursorarrow.rays")
                    Button { doUndo() } label: { Image(systemName: "arrow.uturn.backward") }.buttonStyle(.pill)
                        .disabled(undo.isEmpty).keyboardShortcut("z", modifiers: .command).help("Undo")
                    Button { doRedo() } label: { Image(systemName: "arrow.uturn.forward") }.buttonStyle(.pill)
                        .disabled(redo.isEmpty).keyboardShortcut("z", modifiers: [.command, .shift]).help("Redo")
                }
            }

            KeyboardView(colour: { model.config.perKey[$0.index].color },
                         selected: selection,
                         onTap: { key, mods in tap(key, mods) },
                         onMarquee: { keys, mods, ended in marqueeChanged(keys, mods, ended) })
                .frame(maxHeight: 420)

            selectionBar

            HStack(alignment: .top, spacing: 18) {
                layersPanel.frame(width: 360)
                layerEditor
                applyCard.frame(width: 300)
            }
        }
        .onAppear { if activeID == nil { activeID = stack.layers.first?.id } }
        .onReceive(NotificationCenter.default.publisher(for: .init("NinetyEight.debugSelect"))) { n in
            if let keys = n.object as? Set<Int> { selection = keys }
        }
    }

    // MARK: Brush + apply

    private let swatches: [Color] = [.red, .orange, .yellow, .green, .mint, .cyan, .blue, .indigo, .purple, .pink, .white,
                                     Color(red: 0.49, green: 0.38, blue: 1.0)]

    private var applyCard: some View {
        @Bindable var model = model
        return VStack(spacing: 18) {
            Card("Brush", symbol: "paintbrush.pointed") {
                LazyVGrid(columns: Array(repeating: GridItem(.fixed(24), spacing: 8), count: 6), spacing: 8) {
                    ForEach(Array(swatches.enumerated()), id: \.offset) { _, c in
                        Circle().fill(c).frame(width: 24, height: 24)
                            .overlay(Circle().strokeBorder(Color.white, lineWidth: RGB(c) == RGB(brush) ? 2 : 0))
                            .onTapGesture { brush = c }
                    }
                }
                HStack {
                    ColorPicker("Custom", selection: $brush, supportsOpacity: false)
                    Spacer()
                }
                Button { paintSelection() } label: { Label("Paint selection", systemImage: "paintbrush.fill") }
                    .buttonStyle(.pill(.secondary, expand: true)).disabled(selection.isEmpty)
            }
            Card("Keyboard", symbol: "keyboard") {
                SettingRow(symbol: "camera.filters", title: "Colour correction",
                           subtitle: "Matches LED colours to the screen (gamma).") {
                    Toggle("", isOn: $model.config.colorCorrection).toggleStyle(.switch).labelsHidden()
                }
                Button { Task { await model.applyPerKey() } } label: { Label("Apply to keyboard", systemImage: "bolt.fill") }
                    .buttonStyle(.pill(.primary, expand: true))
                Text("Sends the whole design in one write and switches the effect to Per-Key Custom.")
                    .font(.caption).foregroundStyle(.secondary)
            }
        }
    }
}
