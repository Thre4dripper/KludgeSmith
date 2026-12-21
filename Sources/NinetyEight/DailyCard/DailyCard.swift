import SwiftUI
import S98Kit

// MARK: - Settings

struct DailyCardConfig: Codable, Equatable {
    enum Layout: String, Codable, CaseIterable, Identifiable {
        case hero = "Hero", dashboard = "Dashboard", weather = "Weather", split = "Split", minimal = "Minimal", terminal = "Terminal"
        var id: String { rawValue }
    }
    /// Raw values keep compatibility with the first version's "style" setting.
    enum Theme: String, Codable, CaseIterable, Identifiable {
        case aurora = "Aurora", midnight = "Midnight", sunset = "Sunset", ocean = "Ocean", forest = "Forest", ember = "Ember",
             candy = "Candy", neon = "Neon", glacier = "Glacier", paper = "Paper", mono = "Mono", terminal = "Terminal"
        var id: String { rawValue }
    }
    enum Format: String, Codable, CaseIterable, Identifiable {
        case dmy = "DD-MM-YYYY", dmyDots = "DD.MM.YYYY", dmySlash = "DD/MM/YYYY", short = "21 Dec 2026", long = "21 December 2026"
        var id: String { rawValue }
    }
    enum FontStyle: String, Codable, CaseIterable, Identifiable {
        case rounded = "Rounded", plain = "Classic", serif = "Serif", mono = "Mono"
        var id: String { rawValue }
        var design: Font.Design { switch self { case .rounded: .rounded; case .plain: .default; case .serif: .serif; case .mono: .monospaced } }
    }
    enum Refresh: String, Codable, CaseIterable, Identifiable {
        case daily = "Once a day", sixHours = "Every 6 hours", threeHours = "Every 3 hours"
        var id: String { rawValue }
        var interval: TimeInterval { switch self { case .daily: 86_400; case .sixHours: 21_600; case .threeHours: 10_800 } }
    }

    var enabled = false
    var layout: Layout = .hero
    var style: Theme = .aurora
    var format: Format = .dmy
    var font: FontStyle = .rounded
    var customAccent = false
    var accent = RGB(120, 220, 255)

    var showWeekday = true
    var showWeather = true
    var showSun = true
    var showMoon = true
    var showWeek = true
    var showYearProgress = true
    var showCountdown = false
    var showLine = true

    var place: Place?
    var fahrenheit = false
    var countdownLabel = "New Year"
    var countdownDate = Calendar.current.date(from: DateComponents(year: Calendar.current.component(.year, from: Date()) + 1, month: 1, day: 1)) ?? Date()

    var animated = false
    var refresh: Refresh = .daily
    var lastUploadedAt: Date?
    /// Kept for files written by the first version.
    var lastUploadedDay: String?

    init() {}

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let d = DailyCardConfig()
        func v<T: Decodable>(_ k: CodingKeys, _ def: T) -> T { (try? c.decodeIfPresent(T.self, forKey: k)) ?? def }
        enabled = v(.enabled, d.enabled); layout = v(.layout, d.layout); style = v(.style, d.style)
        format = v(.format, d.format); font = v(.font, d.font); customAccent = v(.customAccent, d.customAccent)
        accent = v(.accent, d.accent); showWeekday = v(.showWeekday, d.showWeekday); showWeather = v(.showWeather, d.showWeather)
        showSun = v(.showSun, d.showSun); showMoon = v(.showMoon, d.showMoon); showWeek = v(.showWeek, d.showWeek)
        showYearProgress = v(.showYearProgress, d.showYearProgress); showCountdown = v(.showCountdown, d.showCountdown)
        showLine = v(.showLine, d.showLine); place = try? c.decodeIfPresent(Place.self, forKey: .place)
        fahrenheit = v(.fahrenheit, d.fahrenheit); countdownLabel = v(.countdownLabel, d.countdownLabel)
        countdownDate = v(.countdownDate, d.countdownDate); animated = v(.animated, d.animated); refresh = v(.refresh, d.refresh)
        lastUploadedAt = try? c.decodeIfPresent(Date.self, forKey: .lastUploadedAt)
        lastUploadedDay = try? c.decodeIfPresent(String.self, forKey: .lastUploadedDay)
    }
}

// MARK: - Theme palette

struct CardPalette {
    let background: [Color]
    let text: Color
    let secondary: Color
    let accent: Color
    let decoration: Decoration
    enum Decoration { case aurora, stars, glow, waves, grid, scan, none }

    static func of(_ t: DailyCardConfig.Theme) -> CardPalette {
        switch t {
        case .aurora: .init(background: [rgb(0x24104f), rgb(0x053a52)], text: .white, secondary: .white.opacity(0.7), accent: rgb(0x6ee7ff), decoration: .aurora)
        case .midnight: .init(background: [rgb(0x0b1026), rgb(0x020309)], text: .white, secondary: .white.opacity(0.65), accent: rgb(0xa5b4fc), decoration: .stars)
        case .sunset: .init(background: [rgb(0x5b1350), rgb(0xf0712c)], text: .white, secondary: .white.opacity(0.78), accent: rgb(0xffe08a), decoration: .glow)
        case .ocean: .init(background: [rgb(0x05254a), rgb(0x0a6e8a)], text: .white, secondary: .white.opacity(0.72), accent: rgb(0x7ef9ff), decoration: .waves)
        case .forest: .init(background: [rgb(0x0b2a17), rgb(0x2f5d1e)], text: .white, secondary: .white.opacity(0.7), accent: rgb(0xc7f9a0), decoration: .glow)
        case .ember: .init(background: [rgb(0x1c0806), rgb(0x6b1a0a)], text: .white, secondary: .white.opacity(0.7), accent: rgb(0xffa24c), decoration: .glow)
        case .candy: .init(background: [rgb(0xff8fc7), rgb(0x9b8cff)], text: .white, secondary: .white.opacity(0.85), accent: rgb(0xfff3a0), decoration: .glow)
        case .neon: .init(background: [rgb(0x0a0614), rgb(0x1a0830)], text: .white, secondary: .white.opacity(0.7), accent: rgb(0xff3df2), decoration: .grid)
        case .glacier: .init(background: [rgb(0xe8f6ff), rgb(0xb8dcf5)], text: rgb(0x0b2545), secondary: rgb(0x0b2545).opacity(0.65), accent: rgb(0x1d70b8), decoration: .none)
        case .paper: .init(background: [rgb(0xf7f3ea), rgb(0xebe4d4)], text: rgb(0x1f1b16), secondary: rgb(0x1f1b16).opacity(0.6), accent: rgb(0xc2410c), decoration: .none)
        case .mono: .init(background: [rgb(0x111111), rgb(0x050505)], text: .white, secondary: .white.opacity(0.55), accent: .white, decoration: .none)
        case .terminal: .init(background: [rgb(0x020a04), rgb(0x000000)], text: rgb(0x8dff9e), secondary: rgb(0x39ff6a).opacity(0.65), accent: rgb(0x39ff6a), decoration: .scan)
        }
    }

    static func rgb(_ hex: UInt32) -> Color {
        Color(red: Double((hex >> 16) & 0xFF) / 255, green: Double((hex >> 8) & 0xFF) / 255, blue: Double(hex & 0xFF) / 255)
    }
}

// MARK: - Data shown on the card

struct DailyCardData {
    var date: Date
    var weather: WeatherSnapshot?
    var placeName: String?
    var twelveHour: Bool
}

