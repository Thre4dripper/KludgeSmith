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
