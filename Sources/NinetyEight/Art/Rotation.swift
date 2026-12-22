import Foundation

/// What the keyboard's picture page shows. Exactly one mode is active, and only its automatic
/// updates run: the daily card never replaces a library GIF or your own image.
enum ScreenMode: String, Codable, CaseIterable, Identifiable {
    case library = "Library", custom = "Your Image", card = "Daily Card"
    var id: String { rawValue }
    var symbol: String {
        switch self {
        case .library: "square.grid.2x2"
        case .custom: "photo"
        case .card: "calendar"
        }
    }
}
