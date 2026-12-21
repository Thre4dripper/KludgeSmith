import SwiftUI
import S98Kit

/// Vector drawing of the S98, built from the key positions in the layout file.
struct KeyboardView: View {
    var colour: (KeyCap) -> Color
    var label: (KeyCap) -> String = { $0.label }
    var selected: Set<Int> = []
    var disabled: Set<Int> = []
    var glow = true
    var screenText: String? = nil
    /// Current frame of what's on the keyboard's screen (shown instead of `screenText`).
    var screenImage: CGImage? = nil
    /// GPU compositing for display-only keyboards (cheap glows). Off for interactive ones.
    var gpu = false
    var onTap: ((KeyCap, NSEvent.ModifierFlags) -> Void)? = nil
    /// Rubber-band selection: keys inside the dragged rectangle, the modifier keys held when
    /// the drag started, and whether the drag has ended.
    var onMarquee: ((Set<Int>, NSEvent.ModifierFlags, Bool) -> Void)? = nil

    private let layout = KeyLayout.s98
    private let pad: Double = 26
    @State private var marquee: CGRect?
    @State private var marqueeFlags: NSEvent.ModifierFlags = []

    var body: some View {
        let b = layout.bounds
        let boardW = b.width + pad * 2, boardH = b.height + pad * 2 + 14
        GeometryReader { geo in
            let s = min(geo.size.width / boardW, geo.size.height / boardH)
            ZStack(alignment: .topLeading) {
                RoundedRectangle(cornerRadius: 22 * s, style: .continuous)
                    .fill(LinearGradient(colors: [Theme.board, Color(red: 0.06, green: 0.06, blue: 0.08)], startPoint: .top, endPoint: .bottom))
                    .overlay(RoundedRectangle(cornerRadius: 22 * s, style: .continuous).strokeBorder(Color.white.opacity(0.07)))
                    .frame(width: boardW * s, height: boardH * s)
                    .shadow(color: .black.opacity(0.5), radius: 20 * s, y: 10 * s)

                screen(s: s, origin: b.origin)
                knob(s: s, origin: b.origin)

                ForEach(layout.keys) { key in
                    keyView(key, s: s, origin: b.origin)
                }
            }
            .frame(width: boardW * s, height: boardH * s)
            .modifier(GPUComposite(enabled: gpu))
            .overlay(alignment: .topLeading) {
                if let m = marquee {
                    Rectangle().fill(Theme.accent2.opacity(0.12))
                        .overlay(Rectangle().strokeBorder(Theme.accent2, style: StrokeStyle(lineWidth: 1.5, dash: [5, 3])))
                        .frame(width: m.width, height: m.height)
                        .offset(x: m.minX, y: m.minY)
                        .allowsHitTesting(false)
                }
            }
            .gesture(DragGesture(minimumDistance: 5, coordinateSpace: .local)
                .onChanged { v in
                    guard let onMarquee else { return }
                    if marquee == nil { marqueeFlags = NSEvent.modifierFlags }
                    let r = CGRect(x: min(v.startLocation.x, v.location.x), y: min(v.startLocation.y, v.location.y),
                                   width: abs(v.location.x - v.startLocation.x), height: abs(v.location.y - v.startLocation.y))
                    marquee = r
                    onMarquee(keys(in: r, s, b.origin), marqueeFlags, false)
                }
                .onEnded { v in
                    guard let onMarquee, let r = marquee else { return }
                    onMarquee(keys(in: r, s, b.origin), marqueeFlags, true)
                    marquee = nil
                }, including: onMarquee == nil ? .subviews : .all)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .aspectRatio(boardW / boardH, contentMode: .fit)
    }

    private func keys(in r: CGRect, _ s: Double, _ o: CGPoint) -> Set<Int> {
        Set(layout.keys.filter { !disabled.contains($0.index) && rect($0, s, o).intersects(r) }.map(\.index))
    }

    private func rect(_ k: KeyCap, _ s: Double, _ o: CGPoint) -> CGRect {
        // Layout rects are the key tops; widen them to the full cap.
        let inset = 7.0
        return CGRect(x: (k.x - o.x + pad - inset) * s, y: (k.y - o.y + pad + 8 - inset) * s,
                      width: (k.w + inset * 2) * s, height: (k.h + inset * 2) * s)
    }

    @ViewBuilder private func keyView(_ k: KeyCap, s: Double, origin: CGPoint) -> some View {
        let r = rect(k, s, origin)
        let c = colour(k)
        let isSel = selected.contains(k.index)
        let isOff = disabled.contains(k.index)
        ZStack {
            RoundedRectangle(cornerRadius: 6 * s, style: .continuous)
                .fill(Theme.keyBase)
            RoundedRectangle(cornerRadius: 6 * s, style: .continuous)
                .fill(c.opacity(0.22))
            RoundedRectangle(cornerRadius: 5 * s, style: .continuous)
                .fill(LinearGradient(colors: [Color.white.opacity(0.07), .clear], startPoint: .top, endPoint: .bottom))
                .padding(3 * s)
            RoundedRectangle(cornerRadius: 6 * s, style: .continuous)
                .strokeBorder(isSel ? Color.white : c.opacity(0.85), lineWidth: (isSel ? 2.4 : 1.2) * s)
            Text(label(k))
                .font(.system(size: max(7, 11 * s), weight: .semibold, design: .rounded))
                .minimumScaleFactor(0.5)
                .lineLimit(2)
                .multilineTextAlignment(.center)
                .foregroundStyle(isOff ? Color.secondary : Color.white.opacity(0.92))
                .padding(2 * s)
        }
        .shadow(color: glow ? c.opacity(0.55) : .clear, radius: 7 * s)
        .frame(width: r.width, height: r.height)
        .opacity(isOff ? 0.45 : 1)
        .contentShape(Rectangle())
        .onTapGesture {
            guard !isOff else { return }
            onTap?(k, NSEvent.modifierFlags)
        }
        .onHover { inside in
            guard onTap != nil, !isOff else { return }
            (inside ? NSCursor.pointingHand : NSCursor.arrow).set()
        }
        .position(x: r.midX, y: r.midY)
    }

    // The S98's colour screen sits above the numpad, with the knob to its right.
    @ViewBuilder private func screen(s: Double, origin: CGPoint) -> some View {
        let r = CGRect(x: (774 - origin.x + pad - 7) * s, y: (14 - origin.y + pad + 8) * s, width: 108 * s, height: 58 * s)
        RoundedRectangle(cornerRadius: 4 * s)
            .fill(Color.black)
            .overlay {
                if let img = screenImage {
                    Image(decorative: img, scale: 1).resizable().interpolation(.high).aspectRatio(contentMode: .fill)
                        .clipShape(RoundedRectangle(cornerRadius: 3 * s)).padding(2 * s)
                } else {
                    Text(screenText ?? "")
                        .font(.system(size: 15 * s, weight: .bold, design: .monospaced))
                        .foregroundStyle(Theme.gradient)
                        .minimumScaleFactor(0.4)
                        .padding(4 * s)
                }
            }
            .overlay(RoundedRectangle(cornerRadius: 4 * s).strokeBorder(Color.white.opacity(0.12), lineWidth: 1))
            .frame(width: r.width, height: r.height)
            .offset(x: r.minX, y: r.minY)
    }

    @ViewBuilder private func knob(s: Double, origin: CGPoint) -> some View {
        let d = 38 * s
        Circle()
            .fill(AngularGradient(colors: [Color(white: 0.25), Color(white: 0.12), Color(white: 0.3), Color(white: 0.12), Color(white: 0.25)], center: .center))
            .overlay(Circle().strokeBorder(Color.white.opacity(0.15)))
            .frame(width: d, height: d)
            .offset(x: (898 - origin.x + pad) * s, y: (24 - origin.y + pad + 8) * s)
    }
}

/// Applies `.drawingGroup()` only when enabled (display-only keyboards).
struct GPUComposite: ViewModifier {
    let enabled: Bool
    func body(content: Content) -> some View {
        if enabled { content.drawingGroup() } else { content }
    }
}

/// Approximate on-screen preview of the keyboard's built-in effects.
enum EffectPreview {
    static func colour(for key: KeyCap, effect: LightingEffect, profile: Profile?, table: EffectColorTable,
                       perKey: PerKeyColors, t: Double) -> Color {
        let layout = KeyLayout.s98
        let level = Double(profile?.brightness(for: effect) ?? 5) / 5
        let speed = 0.4 + Double(profile?.speed(for: effect) ?? 2) * 0.35
        let slot = profile?.colourSlot(for: effect) ?? 0
        let nx = (key.x - layout.bounds.minX) / layout.bounds.width
        let ny = (key.y - layout.bounds.minY) / layout.bounds.height
        let multi = slot >= 7 || !effect.hasColour
        // "Mixed colours" on the keyboard: every key keeps its own colour from a rainbow
        // spread across the board; the effect then animates brightness, not the hues.
        let base: Color = multi ? Color(hue: min(0.999, nx * 0.92 + ny * 0.08), saturation: 0.85, brightness: 1)
                                : table[effect, min(slot, 6)].color
        func dim(_ c: Color, _ f: Double) -> Color { c.opacity(max(0.05, min(1, f * level))) }

        switch effect {
        case .off:
            return Color.white.opacity(0.04)
        case .staticLight:
            return dim(base, 1)
        case .breathing:
            return dim(base, 0.25 + 0.75 * (0.5 + 0.5 * sin(t * speed * 2)))
        case .rainbow, .neonStream, .waterfall:
            let v = effect == .waterfall ? ny : nx
            return dim(Color(hue: (v - t * 0.15 * speed).truncatingRemainder(dividingBy: 1) + 1, saturation: 0.85, brightness: 1)
                .opacity(1), 1)
        case .rainbowWheel, .windmill, .blossoming:
            let a = atan2(ny - 0.5, nx - 0.5) / (2 * .pi) + 0.5
            return dim(Color(hue: (a + t * 0.12 * speed).truncatingRemainder(dividingBy: 1), saturation: 0.85, brightness: 1), 1)
        case .sineWave, .sideScan:
            let w = 0.5 + 0.5 * sin((nx * 6) - t * speed * 2.5)
            return dim(base, 0.15 + 0.85 * w)
        case .ripple, .reaction, .flashAway, .shadowDisappear:
            let d = hypot(nx - 0.5, (ny - 0.5) * 0.5)
            let w = 0.5 + 0.5 * sin(d * 18 - t * speed * 3)
            return dim(base, 0.1 + 0.9 * pow(w, 3))
        case .starsTwinkle, .raindrops:
            let seed = Double((key.index * 7919) % 97) / 97
            let w = 0.5 + 0.5 * sin(t * speed * 2 + seed * 40)
            return dim(base, pow(w, 6))
        case .retroSnake:
            let pos = (t * speed * 0.25).truncatingRemainder(dividingBy: 1)
            let d = abs(nx - pos)
            return dim(base, d < 0.12 ? 1 - d * 6 : 0.08)
        case .custom:
            return dim(perKey[key.index].color, 1)
        }
    }
}
