import SwiftUI
import S98Kit

// MARK: - Palette

enum Theme {
    static let accent = Color(red: 0.55, green: 0.42, blue: 1.0)
    static let accent2 = Color(red: 0.20, green: 0.85, blue: 1.0)
    static let pink = Color(red: 1.0, green: 0.35, blue: 0.75)
    static let gradient = LinearGradient(colors: [accent, accent2], startPoint: .topLeading, endPoint: .bottomTrailing)
    static let warm = LinearGradient(colors: [Color.orange, pink], startPoint: .topLeading, endPoint: .bottomTrailing)
    static let cardFill = LinearGradient(colors: [Color.white.opacity(0.065), Color.white.opacity(0.025)], startPoint: .top, endPoint: .bottom)
    static let stroke = Color.white.opacity(0.09)
    static let keyBase = Color(red: 0.13, green: 0.13, blue: 0.17)
    static let board = Color(red: 0.09, green: 0.09, blue: 0.12)
    static let sidebar = Color(red: 0.06, green: 0.06, blue: 0.09)
}

extension RGB {
    /// Colour pickers round-trip through other colour spaces and can come back ±1;
    /// treat that as "unchanged" so a picker can't trigger an endless update loop.
    func isClose(to o: RGB, tolerance: Int = 2) -> Bool {
        abs(Int(r) - Int(o.r)) <= tolerance && abs(Int(g) - Int(o.g)) <= tolerance && abs(Int(b) - Int(o.b)) <= tolerance
    }

    var color: Color { Color(red: Double(r) / 255, green: Double(g) / 255, blue: Double(b) / 255) }
    init(_ c: Color) {
        let ns = NSColor(c).usingColorSpace(.sRGB) ?? .white
        self.init(UInt8(clamping: Int((ns.redComponent * 255).rounded())),
                  UInt8(clamping: Int((ns.greenComponent * 255).rounded())),
                  UInt8(clamping: Int((ns.blueComponent * 255).rounded())))
    }
}

// MARK: - Backdrop

struct Backdrop: View {
    var body: some View {
        ZStack {
            LinearGradient(colors: [Color(red: 0.07, green: 0.065, blue: 0.11), Color(red: 0.035, green: 0.035, blue: 0.06)],
                           startPoint: .top, endPoint: .bottom)
            Circle().fill(Theme.accent.opacity(0.16)).frame(width: 760).blur(radius: 160).offset(x: -360, y: -320)
            Circle().fill(Theme.accent2.opacity(0.10)).frame(width: 680).blur(radius: 170).offset(x: 520, y: 360)
        }
        .ignoresSafeArea()
    }
}

// MARK: - Cards and headers

struct Card<Content: View>: View {
    var title: String?
    var symbol: String?
    var trailing: AnyView?
    @ViewBuilder var content: Content

    init(_ title: String? = nil, symbol: String? = nil, trailing: AnyView? = nil, @ViewBuilder content: () -> Content) {
        self.title = title; self.symbol = symbol; self.trailing = trailing; self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            if title != nil || trailing != nil {
                HStack(spacing: 10) {
                    if let symbol { IconBadge(symbol: symbol, size: 26) }
                    if let title { Text(title).font(.system(.headline, design: .rounded)) }
                    Spacer()
                    trailing
                }
            }
            content
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(Theme.cardFill))
        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous)
            .strokeBorder(LinearGradient(colors: [Color.white.opacity(0.14), Color.white.opacity(0.04)], startPoint: .top, endPoint: .bottom)))
        .shadow(color: .black.opacity(0.25), radius: 18, y: 8)
    }
}

struct IconBadge: View {
    let symbol: String
    var size: CGFloat = 30
    var gradient: LinearGradient = Theme.gradient
    var body: some View {
        RoundedRectangle(cornerRadius: size * 0.3, style: .continuous)
            .fill(gradient.opacity(0.22))
            .overlay(RoundedRectangle(cornerRadius: size * 0.3, style: .continuous).strokeBorder(Color.white.opacity(0.10)))
            .overlay(Image(systemName: symbol).font(.system(size: size * 0.46, weight: .semibold)).foregroundStyle(gradient))
            .frame(width: size, height: size)
    }
}

struct PageHeader<Accessory: View>: View {
    let title: String
    let subtitle: String
    @ViewBuilder var accessory: Accessory

    init(title: String, subtitle: String, @ViewBuilder accessory: () -> Accessory = { EmptyView() }) {
        self.title = title; self.subtitle = subtitle; self.accessory = accessory()
    }

    var body: some View {
        HStack(alignment: .bottom) {
            VStack(alignment: .leading, spacing: 6) {
                Text(title).font(.system(size: 32, weight: .bold, design: .rounded))
                Text(subtitle).font(.callout).foregroundStyle(.secondary)
            }
            Spacer()
            accessory
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// Small rounded label: "Firmware 2117", "US layout"…
struct Chip: View {
    let text: String
    var symbol: String?
    var tint: Color = .white
    var body: some View {
        HStack(spacing: 5) {
            if let symbol { Image(systemName: symbol).font(.caption2.weight(.bold)) }
            Text(text).font(.caption.weight(.semibold))
        }
        .foregroundStyle(tint.opacity(0.9))
        .padding(.horizontal, 9).padding(.vertical, 4)
        .background(Capsule().fill(tint.opacity(0.10)))
        .overlay(Capsule().strokeBorder(tint.opacity(0.16)))
    }
}

struct StatusDot: View {
    let on: Bool
    var body: some View {
        Circle().fill(on ? Color.green : Color.orange).frame(width: 8, height: 8)
            .shadow(color: on ? .green : .orange, radius: 4)
    }
}

/// Icon, title, optional subtitle and a trailing control.
struct SettingRow<Control: View>: View {
    let symbol: String
    let title: String
    var subtitle: String?
    @ViewBuilder var control: Control

    var body: some View {
        HStack(spacing: 12) {
            IconBadge(symbol: symbol, size: 30)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.callout.weight(.medium))
                if let subtitle { Text(subtitle).font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true) }
            }
            Spacer(minLength: 12)
            control
        }
        .padding(.vertical, 2)
    }
}

// MARK: - Buttons

struct PillButtonStyle: ButtonStyle {
    enum Kind { case primary, secondary, destructive }
    var kind: Kind = .secondary
    var expand = false
    @Environment(\.isEnabled) private var enabled
    @State private var hover = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.callout.weight(.semibold))
            .padding(.horizontal, 16).padding(.vertical, 9)
            .frame(maxWidth: expand ? .infinity : nil)
            .foregroundStyle(kind == .secondary ? Color.primary : Color.white)
            .background(
                Capsule().fill(fill)
                    .brightness(configuration.isPressed ? -0.08 : (hover ? 0.06 : 0))
            )
            .overlay(Capsule().strokeBorder(Color.white.opacity(kind == .secondary ? 0.12 : 0.22)))
            .shadow(color: kind == .primary && enabled ? Theme.accent.opacity(hover ? 0.55 : 0.35) : .clear, radius: 10, y: 3)
            .opacity(enabled ? 1 : 0.4)
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
            .onHover { hover = $0 }
            .animation(.easeOut(duration: 0.15), value: hover)
    }

    private var fill: AnyShapeStyle {
        switch kind {
        case .primary: AnyShapeStyle(Theme.gradient)
        case .secondary: AnyShapeStyle(Color.white.opacity(0.08))
        case .destructive: AnyShapeStyle(LinearGradient(colors: [Color.red.opacity(0.85), Theme.pink.opacity(0.85)], startPoint: .leading, endPoint: .trailing))
        }
    }
}

extension ButtonStyle where Self == PillButtonStyle {
    static var pill: PillButtonStyle { PillButtonStyle() }
    static var pillPrimary: PillButtonStyle { PillButtonStyle(kind: .primary) }
    static var pillDestructive: PillButtonStyle { PillButtonStyle(kind: .destructive) }
    static func pill(_ kind: PillButtonStyle.Kind, expand: Bool) -> PillButtonStyle { PillButtonStyle(kind: kind, expand: expand) }
}

/// Selectable tile with hover feedback (effects, quick actions).
struct Tile<Content: View>: View {
    let selected: Bool
    let action: () -> Void
    @ViewBuilder var content: Content
    @State private var hover = false

    var body: some View {
        Button(action: action) {
            content
                .frame(maxWidth: .infinity)
                .padding(.horizontal, 12).padding(.vertical, 11)
                .background(RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(selected ? AnyShapeStyle(Theme.gradient.opacity(0.45)) : AnyShapeStyle(Color.white.opacity(hover ? 0.09 : 0.045))))
                .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .strokeBorder(selected ? Color.white.opacity(0.35) : Color.white.opacity(hover ? 0.12 : 0.05)))
                .shadow(color: selected ? Theme.accent.opacity(0.35) : .clear, radius: 10)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hover = $0 }
        .animation(.easeOut(duration: 0.15), value: hover)
        .animation(.spring(duration: 0.3), value: selected)
    }
}

/// Segmented control with a sliding gradient pill.
struct PillPicker<T: Hashable>: View {
    let options: [T]
    @Binding var selection: T
    let label: (T) -> String
    @Namespace private var ns

    var body: some View {
        HStack(spacing: 2) {
            ForEach(options, id: \.self) { o in
                Text(label(o))
                    .font(.callout.weight(.semibold))
                    .foregroundStyle(selection == o ? Color.white : Color.secondary)
                    .padding(.horizontal, 14).padding(.vertical, 7)
                    .background {
                        if selection == o {
                            Capsule().fill(Theme.gradient.opacity(0.75)).matchedGeometryEffect(id: "pill", in: ns)
                        }
                    }
                    .contentShape(Capsule())
                    .onTapGesture { selection = o }
            }
        }
        .animation(.spring(duration: 0.3), value: selection)   // animate only the pill, never the content it switches
        .padding(3)
        .background(Capsule().fill(Color.white.opacity(0.06)))
        .overlay(Capsule().strokeBorder(Theme.stroke))
    }
}

/// Discrete level control drawn as segments (brightness 0–5, speed 0–4).
struct LevelPicker: View {
    let label: String
    let symbol: String
    let levels: Int
    @Binding var value: Int
    var enabled = true

    var body: some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack {
                Label(label, systemImage: symbol).font(.subheadline.weight(.medium))
                Spacer()
                Text(enabled ? "\(value) / \(levels)" : "—").font(.subheadline.monospacedDigit()).foregroundStyle(.secondary)
            }
            HStack(spacing: 5) {
                ForEach(0...levels, id: \.self) { i in
                    RoundedRectangle(cornerRadius: 5, style: .continuous)
                        .fill(i <= value && enabled ? AnyShapeStyle(Theme.gradient) : AnyShapeStyle(Color.white.opacity(0.08)))
                        .frame(height: 12)
                        .shadow(color: i <= value && enabled ? Theme.accent.opacity(0.4) : .clear, radius: 4)
                        .contentShape(Rectangle())
                        .onTapGesture { if enabled { value = i } }
                }
            }
        }
        .opacity(enabled ? 1 : 0.45)
    }
}

struct BannerView: View {
    let banner: AppModel.Banner
    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: banner.kind == .error ? "exclamationmark.triangle.fill" : "checkmark.circle.fill")
                .foregroundStyle(banner.kind == .error ? Color.orange : Color.green)
            Text(banner.text).font(.callout)
        }
        .padding(.horizontal, 18).padding(.vertical, 11)
        .background(.ultraThinMaterial, in: Capsule())
        .overlay(Capsule().strokeBorder(Theme.stroke))
        .shadow(color: .black.opacity(0.4), radius: 16, y: 6)
    }
}

// MARK: - Brand

/// The app icon, or a drawn stand-in when running unbundled (`swift run`).
struct AppIconView: View {
    var size: CGFloat = 36
    var body: some View {
        if Bundle.main.bundleURL.pathExtension == "app" {
            Image(nsImage: NSApp.applicationIconImage).resizable().frame(width: size, height: size)
        } else {
            RoundedRectangle(cornerRadius: size * 0.24, style: .continuous).fill(Theme.gradient)
                .overlay(AnvilShape().fill(.white).frame(width: size * 0.62, height: size * 0.40))
                .frame(width: size, height: size)
        }
    }
}

/// The anvil from the app icon (scripts/make-icon.swift draws the same outline), horn on the left.
struct AnvilShape: Shape {
    func path(in rect: CGRect) -> Path {
        // Outline in a 1000 × 640 box, y up as in the icon script; flipped here for SwiftUI.
        func pt(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
            CGPoint(x: rect.minX + x * rect.width, y: rect.minY + (1 - y / 0.64) * rect.height)
        }
        var p = Path()
        p.move(to: pt(0.00, 0.585))
        p.addQuadCurve(to: pt(0.25, 0.64), control: pt(0.09, 0.64))
        p.addLine(to: pt(1.00, 0.64))
        p.addLine(to: pt(1.00, 0.50))
        p.addLine(to: pt(0.82, 0.50))
        p.addQuadCurve(to: pt(0.70, 0.35), control: pt(0.72, 0.49))
        p.addLine(to: pt(0.70, 0.22))
        p.addQuadCurve(to: pt(0.88, 0.09), control: pt(0.71, 0.11))
        p.addLine(to: pt(0.88, 0.00))
        p.addLine(to: pt(0.22, 0.00))
        p.addLine(to: pt(0.22, 0.09))
        p.addQuadCurve(to: pt(0.40, 0.22), control: pt(0.39, 0.11))
        p.addLine(to: pt(0.40, 0.35))
        p.addQuadCurve(to: pt(0.29, 0.50), control: pt(0.38, 0.49))
        p.addQuadCurve(to: pt(0.00, 0.585), control: pt(0.12, 0.50))
        p.closeSubpath()
        return p
    }
}

/// Menu-bar icon: an S98 silhouette (keys, screen, knob) drawn as a template image so it follows
/// the menu bar's light/dark appearance. Disconnected = hollow screen.
enum MenuBarIcon {
    static func image(connected: Bool) -> NSImage {
        let img = NSImage(size: NSSize(width: 22, height: 16), flipped: false) { _ in
            NSColor.black.setStroke()
            NSColor.black.setFill()
            let body = NSBezierPath(roundedRect: NSRect(x: 1, y: 1.5, width: 20, height: 13), xRadius: 3, yRadius: 3)
            body.lineWidth = 1.4
            body.stroke()
            // screen + knob, top right
            let screen = NSBezierPath(roundedRect: NSRect(x: 11.2, y: 9.6, width: 5.4, height: 2.8), xRadius: 0.8, yRadius: 0.8)
            if connected { screen.fill() } else { screen.lineWidth = 0.9; screen.stroke() }
            NSBezierPath(ovalIn: NSRect(x: 17.4, y: 9.7, width: 2.6, height: 2.6)).fill()
            // key rows
            for x in stride(from: 3.4, through: 9.4, by: 2.0) {
                NSBezierPath(roundedRect: NSRect(x: x, y: 10.0, width: 1.3, height: 1.3), xRadius: 0.35, yRadius: 0.35).fill()
            }
            for x in stride(from: 3.4, through: 17.4, by: 2.0) {
                NSBezierPath(roundedRect: NSRect(x: x, y: 7.0, width: 1.3, height: 1.3), xRadius: 0.35, yRadius: 0.35).fill()
            }
            NSBezierPath(roundedRect: NSRect(x: 6.2, y: 4.0, width: 9.6, height: 1.4), xRadius: 0.6, yRadius: 0.6).fill()
            return true
        }
        img.isTemplate = true
        return img
    }
}

/// Lays children out left to right and wraps onto new lines (chips, tags): everything stays visible.
struct FlowLayout: Layout {
    var spacing: CGFloat = 8
    var lineSpacing: CGFloat = 8

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let maxW = proposal.width ?? .infinity
        var x: CGFloat = 0, y: CGFloat = 0, lineH: CGFloat = 0, widest: CGFloat = 0
        for v in subviews {
            let s = v.sizeThatFits(.unspecified)
            if x > 0, x + s.width > maxW { x = 0; y += lineH + lineSpacing; lineH = 0 }
            x += s.width + spacing
            lineH = max(lineH, s.height)
            widest = max(widest, x - spacing)
        }
        return CGSize(width: proposal.width ?? widest, height: y + lineH)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX, y = bounds.minY, lineH: CGFloat = 0
        for v in subviews {
            let s = v.sizeThatFits(.unspecified)
            if x > bounds.minX, x + s.width > bounds.maxX { x = bounds.minX; y += lineH + lineSpacing; lineH = 0 }
            v.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(s))
            x += s.width + spacing
            lineH = max(lineH, s.height)
        }
    }
}
