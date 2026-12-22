import Foundation

/// Weather from Open-Meteo (free, no account or key). Only a place's coordinates are sent.
struct Place: Codable, Hashable, Identifiable {
    var name: String
    var region: String?
    var country: String?
    var latitude: Double
    var longitude: Double
    var id: String { "\(latitude),\(longitude)" }
    var label: String { [name, region, country].compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: ", ") }
}

struct WeatherSnapshot: Codable, Equatable {
    var code: Int
    var tempNow: Double
    var tempMax: Double
    var tempMin: Double
    var rainChance: Int
    var sunrise: Date?
    var sunset: Date?
    var fetchedAt: Date
    var placeID: String
    var fahrenheit: Bool

    var condition: String { WeatherCode.text(code) }
    var symbol: String { WeatherCode.symbol(code) }
}

enum WeatherCode {
    static func text(_ c: Int) -> String {
        switch c {
        case 0: "Clear"
        case 1: "Mostly clear"
        case 2: "Partly cloudy"
        case 3: "Overcast"
        case 45, 48: "Fog"
        case 51, 53, 55, 56, 57: "Drizzle"
        case 61, 63, 65, 66, 67: "Rain"
        case 71, 73, 75, 77: "Snow"
        case 80, 81, 82: "Showers"
        case 85, 86: "Snow showers"
        case 95, 96, 99: "Thunderstorm"
        default: "—"
        }
    }

    static func symbol(_ c: Int) -> String {
        switch c {
        case 0: "sun.max.fill"
        case 1: "sun.min.fill"
        case 2: "cloud.sun.fill"
        case 3: "cloud.fill"
        case 45, 48: "cloud.fog.fill"
        case 51, 53, 55, 56, 57: "cloud.drizzle.fill"
        case 61, 63, 65, 66, 67: "cloud.rain.fill"
        case 71, 73, 75, 77, 85, 86: "cloud.snow.fill"
        case 80, 81, 82: "cloud.heavyrain.fill"
        case 95, 96, 99: "cloud.bolt.rain.fill"
        default: "questionmark.circle"
        }
    }
}

enum WeatherService {
    enum Failure: LocalizedError {
        case http, decode
        var errorDescription: String? { self == .http ? "Weather service unavailable." : "Unexpected weather data." }
    }

    static func searchPlaces(_ query: String) async throws -> [Place] {
        var c = URLComponents(string: "https://geocoding-api.open-meteo.com/v1/search")!
        c.queryItems = [.init(name: "name", value: query), .init(name: "count", value: "8"), .init(name: "language", value: "en")]
        let (data, resp) = try await URLSession.shared.data(from: c.url!)
        guard (resp as? HTTPURLResponse)?.statusCode == 200 else { throw Failure.http }
        struct R: Decodable {
            struct G: Decodable { let name: String; let latitude: Double; let longitude: Double; let country: String?; let admin1: String? }
            let results: [G]?
        }
        let r = try JSONDecoder().decode(R.self, from: data)
        return (r.results ?? []).map { Place(name: $0.name, region: $0.admin1, country: $0.country, latitude: $0.latitude, longitude: $0.longitude) }
    }

    static func forecast(for place: Place, fahrenheit: Bool) async throws -> WeatherSnapshot {
        var c = URLComponents(string: "https://api.open-meteo.com/v1/forecast")!
        c.queryItems = [
            .init(name: "latitude", value: String(format: "%.3f", place.latitude)),
            .init(name: "longitude", value: String(format: "%.3f", place.longitude)),
            .init(name: "current", value: "temperature_2m,weather_code"),
            .init(name: "daily", value: "weather_code,temperature_2m_max,temperature_2m_min,precipitation_probability_max,sunrise,sunset"),
            .init(name: "timezone", value: "auto"),
            .init(name: "forecast_days", value: "1"),
            .init(name: "timeformat", value: "unixtime"),
        ]
        if fahrenheit { c.queryItems?.append(.init(name: "temperature_unit", value: "fahrenheit")) }
        let (data, resp) = try await URLSession.shared.data(from: c.url!)
        guard (resp as? HTTPURLResponse)?.statusCode == 200 else { throw Failure.http }
        struct R: Decodable {
            struct Cur: Decodable { let temperature_2m: Double; let weather_code: Int }
            struct Day: Decodable {
                let weather_code: [Int]; let temperature_2m_max: [Double]; let temperature_2m_min: [Double]
                let precipitation_probability_max: [Int?]?; let sunrise: [Double]; let sunset: [Double]
            }
            let current: Cur; let daily: Day
        }
        guard let r = try? JSONDecoder().decode(R.self, from: data), let max = r.daily.temperature_2m_max.first,
              let min = r.daily.temperature_2m_min.first else { throw Failure.decode }
        return WeatherSnapshot(code: r.daily.weather_code.first ?? r.current.weather_code, tempNow: r.current.temperature_2m,
                               tempMax: max, tempMin: min,
                               rainChance: (r.daily.precipitation_probability_max?.first ?? nil) ?? 0,
                               sunrise: r.daily.sunrise.first.map { Date(timeIntervalSince1970: $0) },
                               sunset: r.daily.sunset.first.map { Date(timeIntervalSince1970: $0) },
                               fetchedAt: Date(), placeID: place.id, fahrenheit: fahrenheit)
    }
}

/// Moon phase from the date alone (synodic month from a known new moon).
enum Moon {
    static func phase(_ date: Date) -> Double {
        let ref = Date(timeIntervalSince1970: 947_182_440) // 2000-01-06 18:14 UTC new moon
        let days = date.timeIntervalSince(ref) / 86_400
        let p = (days / 29.530_588_853).truncatingRemainder(dividingBy: 1)
        return p < 0 ? p + 1 : p
    }

    static func name(_ p: Double) -> String {
        switch p {
        case ..<0.03, 0.97...: "New moon"
        case ..<0.22: "Waxing crescent"
        case ..<0.28: "First quarter"
        case ..<0.47: "Waxing gibbous"
        case ..<0.53: "Full moon"
        case ..<0.72: "Waning gibbous"
        case ..<0.78: "Last quarter"
        default: "Waning crescent"
        }
    }

    static func symbol(_ p: Double) -> String {
        switch p {
        case ..<0.03, 0.97...: "moonphase.new.moon"
        case ..<0.22: "moonphase.waxing.crescent"
        case ..<0.28: "moonphase.first.quarter"
        case ..<0.47: "moonphase.waxing.gibbous"
        case ..<0.53: "moonphase.full.moon"
        case ..<0.72: "moonphase.waning.gibbous"
        case ..<0.78: "moonphase.last.quarter"
        default: "moonphase.waning.crescent"
        }
    }
}

/// Short original lines, one per day.
enum DailyLine {
    static let lines = [
        "Small steps still count.", "Make it work, then make it nice.", "Ship something today.", "Rest is part of the work.",
        "Be kind to future you.", "One thing at a time.", "Curiosity over certainty.", "Done beats perfect.",
        "Drink some water.", "Leave it better than you found it.", "Ask the obvious question.", "Focus is a superpower.",
        "Today is a good day to learn.", "Start before you're ready.", "Measure twice, type once.", "Breathe. Then decide.",
        "Less, but better.", "Write it down.", "Progress over pressure.", "Make room for play.",
        "Stay hungry, stay kind.", "Clarity comes from doing.", "Protect your mornings.", "Keep the streak alive.",
        "Simple is hard. Do it anyway.", "Your future self is watching.", "Build the thing you want.", "Good things take reps.",
        "Take the scenic route.", "Celebrate the small wins.", "Close the loop.", "Be the calm in the room.",
    ]
    static func forDay(_ date: Date) -> String {
        let d = Calendar.current.ordinality(of: .day, in: .year, for: date) ?? 1
        return lines[(d - 1) % lines.count]
    }
}
