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

// MARK: - The card (320 × 172 points = the keyboard screen)

struct DailyCardView: View {
    let cfg: DailyCardConfig
    let data: DailyCardData
    var phase: Double = 0

    private var pal: CardPalette { CardPalette.of(cfg.style) }
    private var accent: Color { cfg.customAccent ? cfg.accent.color : pal.accent }
    private var design: Font.Design { cfg.layout == .terminal ? .monospaced : cfg.font.design }
    private var cal: Calendar { Calendar.current }

    var body: some View {
        ZStack {
            background
            Group {
                switch cfg.layout {
                case .hero: hero
                case .dashboard: dashboard
                case .weather: weatherLayout
                case .split: split
                case .minimal: minimal
                case .terminal: terminal
                }
            }
            .foregroundStyle(pal.text)
        }
        .frame(width: 320, height: 172)
        .clipped()
        .environment(\.colorScheme, .dark)
    }

    // MARK: Text helpers

    private func f(_ size: CGFloat, _ w: Font.Weight = .regular) -> Font { .system(size: size, weight: w, design: design) }

    private var dateText: String {
        let df = DateFormatter(); df.locale = Locale(identifier: "en_GB")
        df.dateFormat = switch cfg.format {
        case .dmy: "dd-MM-yyyy"
        case .dmyDots: "dd.MM.yyyy"
        case .dmySlash: "dd/MM/yyyy"
        case .short: "d MMM yyyy"
        case .long: "d MMMM yyyy"
        }
        return df.string(from: data.date)
    }

    private func fmt(_ pattern: String) -> String {
        let df = DateFormatter(); df.locale = Locale(identifier: "en_GB"); df.dateFormat = pattern
        return df.string(from: data.date)
    }

    private func time(_ d: Date?) -> String {
        guard let d else { return "--:--" }
        let df = DateFormatter(); df.locale = Locale(identifier: "en_GB"); df.dateFormat = data.twelveHour ? "h:mm" : "HH:mm"
        return df.string(from: d)
    }

    private var weekday: String { fmt("EEEE").uppercased() }
    private var dayOfYear: Int { cal.ordinality(of: .day, in: .year, for: data.date) ?? 1 }
    private var daysInYear: Int { cal.range(of: .day, in: .year, for: data.date)?.count ?? 365 }
    private var week: Int { cal.component(.weekOfYear, from: data.date) }
    private var yearFraction: Double { Double(dayOfYear) / Double(daysInYear) }
    private var moonPhase: Double { Moon.phase(data.date) }

    private var countdownText: String? {
        guard cfg.showCountdown else { return nil }
        let days = cal.dateComponents([.day], from: cal.startOfDay(for: data.date), to: cal.startOfDay(for: cfg.countdownDate)).day ?? 0
        if days < 0 { return nil }
        if days == 0 { return "Today: \(cfg.countdownLabel)!" }
        return "\(days) day\(days == 1 ? "" : "s") to \(cfg.countdownLabel)"
    }

    private func temp(_ v: Double) -> String { "\(Int(v.rounded()))°" }

    // MARK: Pieces

    @ViewBuilder private func weatherIcon(_ size: CGFloat) -> some View {
        if let w = data.weather {
            Image(systemName: w.symbol).symbolRenderingMode(.multicolor).font(.system(size: size))
        } else {
            Image(systemName: "cloud.sun").font(.system(size: size)).foregroundStyle(pal.secondary)
        }
    }

    private var hiLo: String { data.weather.map { "\(temp($0.tempMax)) / \(temp($0.tempMin))" } ?? "Add a city" }

    @ViewBuilder private func chip(_ symbol: String, _ text: String, multicolor: Bool = false) -> some View {
        HStack(spacing: 3) {
            Image(systemName: symbol).symbolRenderingMode(multicolor ? .multicolor : .monochrome)
                .foregroundStyle(multicolor ? AnyShapeStyle(.primary) : AnyShapeStyle(accent))
            Text(text)
        }
        .font(f(9.5, .semibold))
        .padding(.horizontal, 6).padding(.vertical, 3)
        .background(Capsule().fill(pal.text.opacity(0.10)))
    }

    @ViewBuilder private var progressBar: some View {
        HStack(spacing: 6) {
            GeometryReader { g in
                ZStack(alignment: .leading) {
                    Capsule().fill(pal.text.opacity(0.15))
                    Capsule().fill(accent).frame(width: g.size.width * yearFraction)
                }
            }
            .frame(height: 4)
            Text("\(Int((yearFraction * 100).rounded()))%").font(f(8.5, .bold)).foregroundStyle(pal.secondary)
        }
    }

    @ViewBuilder private var infoChips: some View {
        HStack(spacing: 4) {
            if cfg.showWeather, let w = data.weather { chip(w.symbol, "\(temp(w.tempMax))/\(temp(w.tempMin))", multicolor: true) }
            if cfg.showSun, let w = data.weather { chip("sunrise.fill", time(w.sunrise)); chip("sunset.fill", time(w.sunset)) }
            if cfg.showMoon { chip(Moon.symbol(moonPhase), cfg.showWeather && cfg.showSun ? "" : Moon.name(moonPhase)) }
        }
    }

    // MARK: Layouts

    private var hero: some View {
        VStack(spacing: 5) {
            if cfg.showWeekday { Text(weekday).font(f(12, .heavy)).kerning(3).foregroundStyle(accent) }
            Text(dateText).font(f(cfg.format == .long ? 28 : 38, .bold)).minimumScaleFactor(0.5).lineLimit(1)
                .shadow(color: accent.opacity(0.5), radius: 8)
            infoChips
            if cfg.showYearProgress || cfg.showWeek {
                HStack(spacing: 6) {
                    if cfg.showWeek { Text("W\(week) · Day \(dayOfYear)").font(f(8.5, .semibold)).foregroundStyle(pal.secondary) }
                    if cfg.showYearProgress { progressBar }
                }
                .padding(.horizontal, 30)
            }
            if let c = countdownText { Text(c).font(f(9, .semibold)).foregroundStyle(accent) }
            else if cfg.showLine { Text(DailyLine.forDay(data.date)).font(f(9).italic()).foregroundStyle(pal.secondary) }
        }
        .padding(12)
    }

    private var dashboard: some View {
        VStack(spacing: 6) {
            HStack(alignment: .center, spacing: 10) {
                VStack(alignment: .leading, spacing: 0) {
                    if cfg.showWeekday { Text(weekday).font(f(10, .heavy)).kerning(2).foregroundStyle(accent) }
                    Text(fmt("dd")).font(f(54, .heavy)).lineLimit(1).padding(.vertical, -4)
                    Text(fmt("MMMM yyyy")).font(f(11, .semibold)).foregroundStyle(pal.secondary)
                    if cfg.showWeek { Text("Week \(week) · Day \(dayOfYear)").font(f(8.5)).foregroundStyle(pal.secondary) }
                }
                Spacer(minLength: 0)
                Rectangle().fill(pal.text.opacity(0.15)).frame(width: 1).padding(.vertical, 6)
                VStack(alignment: .leading, spacing: 3) {
                    if cfg.showWeather {
                        HStack(spacing: 6) {
                            weatherIcon(26)
                            VStack(alignment: .leading, spacing: 0) {
                                Text(hiLo).font(f(14, .bold))
                                Text(data.weather?.condition ?? "Weather").font(f(9)).foregroundStyle(pal.secondary)
                            }
                        }
                        if let w = data.weather, w.rainChance > 0 {
                            Label("\(w.rainChance)% rain", systemImage: "drop.fill").font(f(8.5)).foregroundStyle(pal.secondary)
                        }
                    }
                    if cfg.showSun, let w = data.weather {
                        HStack(spacing: 6) {
                            Label(time(w.sunrise), systemImage: "sunrise.fill"); Label(time(w.sunset), systemImage: "sunset.fill")
                        }
                        .font(f(8.5, .medium)).foregroundStyle(pal.secondary)
                    }
                    if cfg.showMoon { Label(Moon.name(moonPhase), systemImage: Moon.symbol(moonPhase)).font(f(8.5)).foregroundStyle(pal.secondary) }
                }
                .frame(width: 128, alignment: .leading)
            }
            if cfg.showYearProgress { progressBar }
            if let c = countdownText { Text(c).font(f(9, .semibold)).foregroundStyle(accent).frame(maxWidth: .infinity, alignment: .leading) }
            else if cfg.showLine { Text(DailyLine.forDay(data.date)).font(f(8.5).italic()).foregroundStyle(pal.secondary).frame(maxWidth: .infinity, alignment: .leading) }
        }
        .padding(.horizontal, 14).padding(.vertical, 10)
    }

    private var weatherLayout: some View {
        VStack(spacing: 4) {
            HStack {
                Text(cfg.showWeekday ? "\(fmt("EEE").uppercased()) · \(dateText)" : dateText).font(f(10.5, .bold))
                Spacer()
                if let p = data.placeName { Label(p, systemImage: "location.fill").font(f(9, .medium)).foregroundStyle(pal.secondary).lineLimit(1) }
            }
            HStack(spacing: 12) {
                weatherIcon(50)
                VStack(alignment: .leading, spacing: 0) {
                    Text(data.weather.map { temp($0.tempNow) } ?? "--°").font(f(42, .heavy))
                    Text(data.weather.map { "\($0.condition) · \(hiLo)" } ?? "Choose a city on the Screen page").font(f(10, .medium)).foregroundStyle(pal.secondary)
                }
                Spacer(minLength: 0)
            }
            .padding(.top, 2)
            HStack(spacing: 4) {
                if let w = data.weather { chip("drop.fill", "\(w.rainChance)%") }
                if cfg.showSun, let w = data.weather { chip("sunrise.fill", time(w.sunrise)); chip("sunset.fill", time(w.sunset)) }
                if cfg.showMoon { chip(Moon.symbol(moonPhase), "") }
                Spacer(minLength: 0)
            }
            if let c = countdownText { Text(c).font(f(9, .semibold)).foregroundStyle(accent).frame(maxWidth: .infinity, alignment: .leading) }
        }
        .padding(.horizontal, 14).padding(.vertical, 10)
    }

    private var split: some View {
        HStack(spacing: 0) {
            ZStack {
                accent.opacity(0.9)
                VStack(spacing: 0) {
                    if cfg.showWeekday { Text(fmt("EEE").uppercased()).font(f(13, .heavy)).kerning(2) }
                    Text(fmt("d")).font(f(64, .heavy)).padding(.vertical, -6)
                    Text(fmt("MMM yyyy").uppercased()).font(f(10, .bold)).kerning(1)
                }
                .foregroundStyle(Color.black.opacity(0.82))
            }
            .frame(width: 118)
            VStack(alignment: .leading, spacing: 5) {
                Text(dateText).font(f(15, .bold)).lineLimit(1).minimumScaleFactor(0.6)
                if cfg.showWeather { row(data.weather?.symbol ?? "cloud.sun", data.weather.map { "\($0.condition) \(hiLo)" } ?? "Add a city", multicolor: true) }
                if cfg.showSun, let w = data.weather { row("sunrise.fill", "\(time(w.sunrise))  ·  \(time(w.sunset))") }
                if cfg.showMoon { row(Moon.symbol(moonPhase), Moon.name(moonPhase)) }
                if cfg.showWeek { row("calendar", "Week \(week) · Day \(dayOfYear)/\(daysInYear)") }
                if let c = countdownText { row("hourglass", c) }
                else if cfg.showLine { Text(DailyLine.forDay(data.date)).font(f(8.5).italic()).foregroundStyle(pal.secondary).lineLimit(2) }
            }
            .padding(.horizontal, 12)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func row(_ symbol: String, _ text: String, multicolor: Bool = false) -> some View {
        HStack(spacing: 6) {
            Image(systemName: symbol).symbolRenderingMode(multicolor ? .multicolor : .monochrome)
                .foregroundStyle(multicolor ? AnyShapeStyle(.primary) : AnyShapeStyle(accent)).frame(width: 14)
            Text(text).font(f(9.5, .medium)).lineLimit(1).minimumScaleFactor(0.7)
        }
    }

    private var minimal: some View {
        VStack(spacing: 8) {
            if cfg.showWeekday { Text(fmt("EEEE")).font(f(13, .medium)).foregroundStyle(pal.secondary) }
            Text(dateText).font(f(cfg.format == .long ? 26 : 34, .light)).lineLimit(1).minimumScaleFactor(0.5)
            Capsule().fill(accent).frame(width: 40, height: 2)
            if cfg.showWeather, let w = data.weather {
                HStack(spacing: 5) { weatherIcon(13); Text("\(temp(w.tempMax)) · \(w.condition)") }.font(f(10)).foregroundStyle(pal.secondary)
            } else if cfg.showLine {
                Text(DailyLine.forDay(data.date)).font(f(10).italic()).foregroundStyle(pal.secondary)
            }
        }
        .padding(14)
    }

    private var terminal: some View {
        VStack(alignment: .leading, spacing: 3) {
            line("date", "\(dateText) \(fmt("EEE").uppercased())")
            if cfg.showWeather { line("weather", data.weather.map { "\($0.condition.lowercased()) \(hiLo)" } ?? "no city set") }
            if cfg.showSun, let w = data.weather { line("sun", "↑\(time(w.sunrise)) ↓\(time(w.sunset))") }
            if cfg.showMoon { line("moon", Moon.name(moonPhase).lowercased()) }
            if cfg.showWeek { line("week", "w\(week) day \(dayOfYear)/\(daysInYear)") }
            if let c = countdownText { line("count", c.lowercased()) }
            HStack(spacing: 0) {
                Text("> \(cfg.showLine ? DailyLine.forDay(data.date).lowercased() : "ready")")
                Text(phase.truncatingRemainder(dividingBy: 0.34) < 0.17 ? "█" : " ")
            }
            .font(f(9.5, .semibold)).foregroundStyle(accent)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 12)
    }

    private func line(_ k: String, _ v: String) -> some View {
        HStack(spacing: 0) {
            Text("$ \(k)".padding(toLength: 10, withPad: " ", startingAt: 0)).foregroundStyle(pal.secondary)
            Text(v).lineLimit(1).minimumScaleFactor(0.7)
        }
        .font(f(9.5, .medium))
    }

    // MARK: Background

    @ViewBuilder private var background: some View {
        let p = phase * 2 * .pi
        ZStack {
            LinearGradient(colors: pal.background, startPoint: .topLeading, endPoint: .bottomTrailing)
            switch pal.decoration {
            case .aurora:
                Ellipse().fill(accent.opacity(0.35)).frame(width: 260, height: 70).blur(radius: 30)
                    .offset(x: 70 * cos(p), y: -40 + 10 * sin(p))
                Ellipse().fill(Color.purple.opacity(0.35)).frame(width: 220, height: 60).blur(radius: 30)
                    .offset(x: -60 * cos(p), y: 50)
            case .stars:
                Canvas { ctx, size in
                    var rng = SeededRandom(17)
                    for _ in 0..<60 {
                        let x = rng.range(0, Double(size.width)), y = rng.range(0, Double(size.height)), ph = rng.next()
                        let a = 0.25 + 0.75 * abs(sin((phase + ph) * 2 * .pi))
                        ctx.fill(Path(ellipseIn: CGRect(x: x, y: y, width: 1.6, height: 1.6)), with: .color(.white.opacity(a)))
                    }
                }
            case .glow:
                Circle().fill(accent.opacity(0.35)).frame(width: 180).blur(radius: 40).offset(x: 110 + 20 * cos(p), y: -60)
            case .waves:
                Canvas { ctx, size in
                    for k in 0..<3 {
                        var path = Path()
                        path.move(to: CGPoint(x: 0, y: size.height))
                        for x in stride(from: 0.0, through: Double(size.width), by: 4) {
                            path.addLine(to: CGPoint(x: x, y: 140 + Double(k) * 10 + 5 * sin(x / 30 + p * Double(k + 1))))
                        }
                        path.addLine(to: CGPoint(x: size.width, y: size.height)); path.closeSubpath()
                        ctx.fill(path, with: .color(.white.opacity(0.06 + Double(k) * 0.03)))
                    }
                }
            case .grid:
                Canvas { ctx, size in
                    var path = Path()
                    let off = phase * 20
                    for x in stride(from: 0.0, through: Double(size.width), by: 20) { path.move(to: CGPoint(x: x, y: 0)); path.addLine(to: CGPoint(x: x, y: size.height)) }
                    for y in stride(from: off - 20, through: Double(size.height), by: 20) { path.move(to: CGPoint(x: 0, y: y)); path.addLine(to: CGPoint(x: size.width, y: y)) }
                    ctx.stroke(path, with: .color(accent.opacity(0.14)), lineWidth: 1)
                }
            case .scan:
                Canvas { ctx, size in
                    for y in stride(from: 0.0, through: Double(size.height), by: 3) {
                        ctx.fill(Path(CGRect(x: 0, y: y, width: size.width, height: 1)), with: .color(.black.opacity(0.35)))
                    }
                }
            case .none:
                EmptyView()
            }
        }
    }
}

@MainActor
enum DailyCardRenderer {
    /// One or more frames at 320 × 172 for upload; animated cards use 6 frames.
    static func frames(_ cfg: DailyCardConfig, data: DailyCardData) -> [CGImage] {
        let n = cfg.animated ? 6 : 1
        return (0..<n).compactMap { i in render(cfg, data: data, phase: Double(i) / Double(n), scale: 1) }
    }

    static func render(_ cfg: DailyCardConfig, data: DailyCardData, phase: Double = 0, scale: CGFloat = 1) -> CGImage? {
        let r = ImageRenderer(content: DailyCardView(cfg: cfg, data: data, phase: phase))
        r.scale = scale
        return r.cgImage
    }

    static let frameMs = 500
}
