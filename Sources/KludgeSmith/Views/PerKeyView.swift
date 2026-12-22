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
        .onReceive(NotificationCenter.default.publisher(for: .init("KludgeSmith.debugSelect"))) { n in
            if let keys = n.object as? Set<Int> { selection = keys }
        }
    }

    // MARK: Selection

    private func tap(_ key: KeyCap, _ mods: NSEvent.ModifierFlags) {
        if mods.contains(.command) || mods.contains(.shift) || mods.contains(.control) {
            if selection.contains(key.index) { selection.remove(key.index) } else { selection.insert(key.index) }
        } else {
            selection = [key.index]
        }
    }

    private func marqueeChanged(_ keys: Set<Int>, _ mods: NSEvent.ModifierFlags, _ ended: Bool) {
        if marqueeBase == nil { marqueeBase = selection }
        let base = marqueeBase ?? []
        if mods.contains(.option) { selection = base.subtracting(keys) }
        else if mods.contains(.command) || mods.contains(.shift) || mods.contains(.control) { selection = base.union(keys) }
        else { selection = keys }
        if ended { marqueeBase = nil }
    }

    private var selectionBar: some View {
        HStack(spacing: 8) {
            Button("All") { selection = Set(KeyLayout.s98.keys.map(\.index)) }.buttonStyle(.pill)
            Button("None") { selection = [] }.buttonStyle(.pill).disabled(selection.isEmpty)
            Button("Invert") { selection = Set(KeyLayout.s98.keys.map(\.index)).subtracting(selection) }.buttonStyle(.pill)
            Menu {
                ForEach(KeyGroups.all, id: \.0) { g in
                    Button(g.0) { selection = g.1 }
                    Button("Add \(g.0)") { selection.formUnion(g.1) }
                }
            } label: { Label("Groups", systemImage: "square.grid.3x3.square") }
                .menuStyle(.borderlessButton).fixedSize()
                .padding(.horizontal, 14).padding(.vertical, 8)
                .background(Capsule().fill(Color.white.opacity(0.08))).overlay(Capsule().strokeBorder(Theme.stroke))
            if let a = active {
                Button("Select \u{201C}\(a.name)\u{201D}") { selection = a.keys }.buttonStyle(.pill)
            }
            Spacer()
            Text("Drag: select box · ⌘/⇧ drag: add · ⌥ drag: remove").font(.caption).foregroundStyle(.secondary)
        }
    }

    // MARK: Layers

    private func mutate(_ change: (inout LayerStack) -> Void) {
        var s = stack
        change(&s)
        guard s != stack else { return }   // no-op (e.g. a control re-committing its value)
        undo.append(stack); if undo.count > 40 { undo.removeFirst() }
        redo.removeAll()
        model.layerStack = s
    }

    private func doUndo() { guard let last = undo.popLast() else { return }; redo.append(stack); model.layerStack = last }
    private func doRedo() { guard let next = redo.popLast() else { return }; undo.append(stack); model.layerStack = next }

    private func newLayer() {
        let keys = selection.isEmpty ? Set(KeyLayout.s98.keys.map(\.index)) : selection
        let layer = LightLayer(name: "Layer \(stack.layers.count + 1)", keys: keys, fill: .solid, colorA: RGB(brush))
        mutate { $0.layers.insert(layer, at: 0) }
        activeID = layer.id
    }

    private func paintSelection() {
        guard !selection.isEmpty else { return }
        let c = RGB(brush)
        mutate { s in
            if let i = s.layers.firstIndex(where: { $0.id == activeID }), s.layers[i].fill == .painted {
                for k in selection { s.layers[i].painted[k] = c }
                s.layers[i].keys.formUnion(selection)
            } else {
                var l = LightLayer(name: "Paint \(s.layers.count + 1)", keys: selection, fill: .painted, colorA: c)
                for k in selection { l.painted[k] = c }
                s.layers.insert(l, at: 0)
                activeID = l.id
            }
        }
    }

    private var layersPanel: some View {
        Card("Layers", symbol: "square.3.layers.3d",
             trailing: AnyView(Button { newLayer() } label: { Label("New", systemImage: "plus") }.buttonStyle(.pillPrimary)
                .help(selection.isEmpty ? "New layer covering every key" : "New layer from the selected keys"))) {
            if stack.layers.isEmpty {
                Text("No layers yet. Select keys and press New.").font(.callout).foregroundStyle(.secondary)
            }
            VStack(spacing: 6) {
                ForEach(Array(stack.layers.enumerated()), id: \.element.id) { i, layer in
                    layerRow(layer, index: i)
                }
            }
            Divider().opacity(0.3)
            HStack {
                Text("Base (keys in no layer)").font(.callout)
                Spacer()
                ColorPicker("", selection: Binding(get: { stack.base.color }, set: { c in
                    let v = RGB(c); if !v.isClose(to: stack.base) { mutate { $0.base = v } } }), supportsOpacity: false)
                    .labelsHidden()
            }
        }
    }

    private func layerRow(_ layer: LightLayer, index i: Int) -> some View {
        let isActive = layer.id == activeID
        let n = stack.layers.count
        return HStack(spacing: 8) {
            Button { mutate { $0.layers[i].visible.toggle() } } label: {
                Image(systemName: layer.visible ? "eye.fill" : "eye.slash").frame(width: 18)
                    .foregroundStyle(layer.visible ? .primary : .tertiary)
            }
            .buttonStyle(.plain)
            RoundedRectangle(cornerRadius: 5)
                .fill(LinearGradient(colors: [layer.colorA.color, layer.fill == .solid ? layer.colorA.color : layer.colorB.color],
                                     startPoint: .leading, endPoint: .trailing))
                .overlay(Image(systemName: layer.fill.symbol).font(.system(size: 9, weight: .bold)).foregroundStyle(.white.opacity(0.9)))
                .frame(width: 30, height: 22)
            VStack(alignment: .leading, spacing: 0) {
                Text(layer.name).font(.callout.weight(isActive ? .semibold : .regular)).lineLimit(1)
                Text("\(layer.fill.rawValue) · \(layer.keys.count) keys").font(.caption2).foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
            Button { mutate { $0.layers.swapAt(i, i - 1) } } label: { Image(systemName: "chevron.up") }
                .buttonStyle(.plain).disabled(i == 0).help("Move up (higher priority)")
            Button { mutate { $0.layers.swapAt(i, i + 1) } } label: { Image(systemName: "chevron.down") }
                .buttonStyle(.plain).disabled(i == n - 1).help("Move down")
            Button { mutate { $0.layers.remove(at: i) }; if isActive { activeID = stack.layers.first?.id } } label: { Image(systemName: "trash") }
                .buttonStyle(.plain).foregroundStyle(.secondary).help("Delete layer")
        }
        .padding(.horizontal, 10).padding(.vertical, 7)
        .background(RoundedRectangle(cornerRadius: 10).fill(isActive ? Color.white.opacity(0.09) : Color.white.opacity(0.03)))
        .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(isActive ? Theme.accent2.opacity(0.6) : .clear))
        .contentShape(Rectangle())
        .onTapGesture { activeID = layer.id }
    }

    // MARK: Layer editor

    @ViewBuilder private var layerEditor: some View {
        if let layer = active, let i = stack.layers.firstIndex(where: { $0.id == layer.id }) {
            Card("Edit layer", symbol: "slider.horizontal.3") {
                TextField("Name", text: Binding(get: { layer.name }, set: { v in if v != layer.name { mutate { $0.layers[i].name = v } } }))
                    .textFieldStyle(.roundedBorder)
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 96), spacing: 8)], spacing: 8) {
                    ForEach(LightLayer.Fill.allCases) { f in
                        Tile(selected: layer.fill == f, action: { mutate { $0.layers[i].fill = f } }) {
                            VStack(spacing: 4) { Image(systemName: f.symbol); Text(f.rawValue).font(.caption) }
                        }
                    }
                }
                HStack(spacing: 14) {
                    if layer.fill != .rainbow {
                        colourWell(layer.fill == .glow ? "Centre" : (layer.fill == .painted ? "Default" : "Colour A"), layer.colorA) { c in mutate { $0.layers[i].colorA = c } }
                    }
                    if [.gradient, .glow, .confetti].contains(layer.fill) {
                        colourWell(layer.fill == .glow ? "Edge" : "Colour B", layer.colorB) { c in mutate { $0.layers[i].colorB = c } }
                    }
                    if layer.fill == .confetti {
                        Button { mutate { $0.layers[i].seed += 1 } } label: { Label("Shuffle", systemImage: "shuffle") }.buttonStyle(.pill)
                    }
                    Spacer()
                }
                if [.gradient, .rainbow].contains(layer.fill) {
                    HStack {
                        Image(systemName: "arrow.right")
                        Slider(value: Binding(get: { layer.angle }, set: { v in mutate { $0.layers[i].angle = v } }), in: 0...360, step: 15)
                        Text("\(Int(layer.angle))°").monospacedDigit().frame(width: 40)
                    }
                    .font(.callout)
                }
                Divider().opacity(0.3)
                Text("Keys in this layer: \(layer.keys.count)").font(.callout.weight(.medium))
                HStack(spacing: 8) {
                    Button("Use selection") { mutate { $0.layers[i].keys = selection } }.buttonStyle(.pill).disabled(selection.isEmpty)
                    Button("Add selection") { mutate { $0.layers[i].keys.formUnion(selection) } }.buttonStyle(.pill).disabled(selection.isEmpty)
                    Button("Remove selection") { mutate { $0.layers[i].keys.subtract(selection) } }.buttonStyle(.pill).disabled(selection.isEmpty)
                }
            }
        } else {
            Card("Edit layer", symbol: "slider.horizontal.3") {
                Text("Select a layer on the left, or select some keys and press New.").font(.callout).foregroundStyle(.secondary)
            }
        }
    }

    private func colourWell(_ title: String, _ c: RGB, _ set: @escaping (RGB) -> Void) -> some View {
        HStack(spacing: 6) {
            ColorPicker("", selection: Binding(get: { c.color }, set: { let v = RGB($0); if !v.isClose(to: c) { set(v) } }), supportsOpacity: false).labelsHidden()
            Text(title).font(.caption).foregroundStyle(.secondary)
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
