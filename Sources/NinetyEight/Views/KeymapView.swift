import SwiftUI
import S98Kit

struct KeymapView: View {
    @Environment(AppModel.self) private var model
    @State private var table: KeyTable = .windows
    @State private var layer: KeyLayer = .base
    @State private var selected: KeyCap?
    @State private var search = ""
    @State private var category: KeyCatalog.Category = .letters
    @State private var confirmReset = false

    private var matrix: [UInt32] { model.config.matrix(table, layer) }
    private var defaults: [UInt32] { KeyLayout.s98.defaultMatrix(table, layer) }
    private var changedCount: Int { zip(matrix, defaults).filter { $0 != $1 }.count }

    var body: some View {
        if let m = model.selected?.model, !m.verified {
            VStack(alignment: .leading, spacing: 24) {
                PageHeader(title: "Key Mapping", subtitle: "Remap keys on the base and Fn layers.")
                UnsupportedView(feature: "Key mapping", model: m)
            }
        } else {
            editor
        }
    }

    private var editor: some View {
        VStack(alignment: .leading, spacing: 24) {
            PageHeader(title: "Key Mapping",
                       subtitle: "Remap any key on the base or Fn layer. Remaps apply in the keyboard's Windows mode (Fn + A), which works fine on a Mac.")

            if table == .mac { macModeNotice }

            HStack(spacing: 14) {
                PillPicker(options: KeyTable.allCases, selection: $table) { $0 == .mac ? "Mac mode (read-only)" : "Windows mode" }
                PillPicker(options: KeyLayer.allCases, selection: $layer) { $0.name + " layer" }
                Spacer()
                if changedCount > 0 {
                    Text("\(changedCount) change\(changedCount == 1 ? "" : "s")").font(.callout).foregroundStyle(.secondary)
                }
                Button("Restore defaults") { confirmReset = true }.buttonStyle(.pill).disabled(table == .mac)
                Button {
                    Task { await model.writeKeymap(table, layer) }
                } label: { Label("Save to keyboard", systemImage: "square.and.arrow.down.fill") }
                    .buttonStyle(.pillPrimary).disabled(table == .mac)
            }

            KeyboardView(colour: { k in
                             if k.index == KeyLayout.fnIndex { return .gray }
                             return matrix[k.index] != defaults[k.index] ? Theme.accent2 : Theme.accent.opacity(0.6)
                         },
                         label: { k in KeyAction(matrix[k.index]).label },
                         selected: selected.map { [$0.index] } ?? [],
                         disabled: [KeyLayout.fnIndex],
                         glow: false,
                         onTap: { k, _ in selected = k })
                .frame(maxHeight: 420)

            if let key = selected, table == .windows {
                picker(for: key)
            } else {
                Card {
                    Label("Select a key to change what it does. Changed keys are highlighted in cyan. The Fn key is locked so you can never lose Fn shortcuts.",
                          systemImage: "hand.point.up.left")
                        .font(.callout).foregroundStyle(.secondary)
                }
            }
        }
        .confirmationDialog("Restore the \(table.name) \(layer.name) layer to factory defaults and write it to the keyboard?",
                            isPresented: $confirmReset) {
            Button("Restore and write", role: .destructive) { Task { await model.resetKeymap(table, layer) } }
        }
    }

    private var macModeNotice: some View {
        Card("Mac mode can't be remapped on this firmware", symbol: "exclamationmark.triangle",
             trailing: AnyView(Button("Show Windows mode") { table = .windows }.buttonStyle(.pillPrimary))) {
            Text("Tested on your S98 (firmware 2117): the keyboard accepts a Mac-mode table but keeps typing its built-in Mac layout, so changes there never take effect. Two ways to get the keys you want:")
                .font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            HStack(alignment: .top, spacing: 14) {
                SettingRow(symbol: "1.circle.fill", title: "Use Windows mode on your Mac (Fn + A)",
                           subtitle: "The key labelled Win is ⌘ and Alt is ⌥ there, like a Mac. Remaps in the Windows table work.") { EmptyView() }
                SettingRow(symbol: "2.circle.fill", title: "Or swap keys in macOS",
                           subtitle: "System Settings ▸ Keyboard ▸ Keyboard Shortcuts ▸ Modifier Keys, choose the S98.") {
                    Button("Open") {
                        NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.Keyboard-Settings.extension")!)
                    }.buttonStyle(.pill)
                }
            }
        }
    }

    @ViewBuilder private func picker(for key: KeyCap) -> some View {
        let current = KeyAction(matrix[key.index])
        let def = KeyAction(defaults[key.index])
        Card("Key “\(key.label)”", symbol: "keyboard",
             trailing: AnyView(HStack {
                 Text("Now: \(current.label)").font(.callout)
                 Text("Default: \(def.label)").font(.callout).foregroundStyle(.secondary)
                 Button("Reset key") { set(key, def.raw) }.disabled(current == def).buttonStyle(.pill)
             })) {
            HStack(spacing: 12) {
                ScrollView(.horizontal, showsIndicators: false) {
                    PillPicker(options: KeyCatalog.Category.allCases, selection: $category) { $0.rawValue }
                }
                TextField("Search", text: $search).textFieldStyle(.roundedBorder).frame(width: 200)
            }
            let items = KeyCatalog.all.filter {
                search.isEmpty ? $0.category == category : $0.label.localizedCaseInsensitiveContains(search)
            }
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 92), spacing: 8)], spacing: 8) {
                ForEach(items) { item in
                    Tile(selected: current.raw == item.raw, action: { set(key, item.raw) }) {
                        Text(item.label).font(.callout).lineLimit(1).minimumScaleFactor(0.7)
                    }
                }
            }
            Text("Changes are kept in the app until you press “Save to keyboard”.").font(.caption).foregroundStyle(.secondary)
        }
    }

    private func set(_ key: KeyCap, _ raw: UInt32) {
        guard key.index != KeyLayout.fnIndex else { return }
        var m = matrix
        m[key.index] = raw
        model.config.keymaps[Config.key(table, layer)] = (m == defaults) ? nil : m
    }
}
