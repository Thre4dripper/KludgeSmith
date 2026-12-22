import Foundation

/// What the keyboard's picture page shows. Exactly one mode is active, and only its automatic
/// updates run: the daily card never replaces a library GIF, a rotation never replaces your image.
enum ScreenMode: String, Codable, CaseIterable, Identifiable {
    case library = "Library", custom = "Your Image", card = "Daily Card", rotation = "Rotation"
    var id: String { rawValue }
    var symbol: String {
        switch self {
        case .library: "square.grid.2x2"
        case .custom: "photo"
        case .card: "calendar"
        case .rotation: "shuffle"
        }
    }
}

/// A set of library animations shown in turn, like a rotating desktop wallpaper.
struct RotationConfig: Codable, Equatable {
    enum Order: String, Codable, CaseIterable, Identifiable {
        case shuffle = "Shuffle", cycle = "In order"
        var id: String { rawValue }
        var symbol: String { self == .shuffle ? "shuffle" : "arrow.right" }
    }

    enum Interval: String, Codable, CaseIterable, Identifiable {
        case hourly = "Every hour", threeHours = "Every 3 hours", sixHours = "Every 6 hours", daily = "Once a day"
        var id: String { rawValue }

        /// Is a change due, given when the last one landed?
        func isDue(since last: Date, now: Date = Date()) -> Bool {
            switch self {
            case .daily: !Calendar.current.isDate(last, inSameDayAs: now)
            case .hourly: now.timeIntervalSince(last) >= 3_600 - 30
            case .threeHours: now.timeIntervalSince(last) >= 10_800 - 30
            case .sixHours: now.timeIntervalSince(last) >= 21_600 - 30
            }
        }

        /// When the next change becomes due.
        func next(after last: Date) -> Date {
            switch self {
            case .daily: Calendar.current.startOfDay(for: last).addingTimeInterval(86_400)
            case .hourly: last.addingTimeInterval(3_600)
            case .threeHours: last.addingTimeInterval(10_800)
            case .sixHours: last.addingTimeInterval(21_600)
            }
        }
    }

    /// Library preset IDs, in the order they were added.
    var items: [String] = []
    var order: Order = .shuffle
    var interval: Interval = .daily
    /// Frames rendered per animation (each frame takes about 13 s to upload).
    var frames = 8
    var currentID: String?
    var lastChangedAt: Date?
    /// Next index for "In order".
    var position = 0
    /// Shuffle: items not yet shown this round, so nothing repeats until all have had a turn.
    var bag: [String] = []

    init() {}

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let d = RotationConfig()
        func v<T: Decodable>(_ k: CodingKeys, _ def: T) -> T { (try? c.decodeIfPresent(T.self, forKey: k)) ?? def }
        items = v(.items, d.items); order = v(.order, d.order); interval = v(.interval, d.interval)
        frames = v(.frames, d.frames); position = v(.position, d.position); bag = v(.bag, d.bag)
        currentID = try? c.decodeIfPresent(String.self, forKey: .currentID)
        lastChangedAt = try? c.decodeIfPresent(Date.self, forKey: .lastChangedAt)
    }

    /// The next preset to show, and the state to save once it has been uploaded.
    func pickNext(valid: [String]) -> (id: String, after: RotationConfig)? {
        guard !valid.isEmpty else { return nil }
        var after = self
        switch order {
        case .cycle:
            let i = position % valid.count
            after.position = (i + 1) % valid.count
            after.currentID = valid[i]
            return (valid[i], after)
        case .shuffle:
            var bag = self.bag.filter(valid.contains)
            if bag.isEmpty {
                bag = valid.shuffled()
                // Never show the same one twice in a row across rounds.
                if bag.count > 1, bag.first == currentID { bag.swapAt(0, bag.count - 1) }
            }
            let id = bag.removeFirst()
            after.bag = bag
            after.currentID = id
            return (id, after)
        }
    }
}
