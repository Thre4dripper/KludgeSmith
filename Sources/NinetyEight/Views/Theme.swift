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
