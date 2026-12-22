import Foundation
import S98Kit

/// Everything the app owns locally. The keyboard can't report most of this back
/// (this firmware refuses reads of colours and key maps), so this file is the source of truth.
struct Config: Codable, Equatable {
    var effectColors = EffectColorTable()
    var perKey = PerKeyColors(fill: RGB(120, 90, 255))
    /// Layered per-key design; `perKey` is its flattened result.
    var layers: LayerStack?
    /// Gamma-correct colours before sending so LEDs match the screen.
    var colorCorrection = true
    /// What was last uploaded to the keyboard's screen (preview GIF lives next to this file).
    var screenTitle: String?
    var screenUploadedAt: Date?
    var music = MusicSettings()
    /// Edited key matrices, keyed "win-0", "mac-1"… Missing = factory default.
    var keymaps: [String: [UInt32]] = [:]

    // Screen clock
    var clockSync = true
    var twelveHour = false
    var sendVolume = true
    var sendStats = false

    // Daily card on the screen's picture page (key kept as "dateCard" for older files)
    var dateCard = DailyCardConfig()

    /// Which screen mode is active (nil in files from before modes existed; migrated on launch).
    var screenMode: ScreenMode?
    /// Library animations shown in turn.
    var rotation = RotationConfig()

    /// Registry ID is not stable across replugs; remember the USB port of the last selected keyboard.
    var lastSelectedLocation: Int?

    init() {}

    // Decode field by field so files written by older versions keep working.
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let d = Config()
        effectColors = (try? c.decodeIfPresent(EffectColorTable.self, forKey: .effectColors)) ?? d.effectColors
        perKey = (try? c.decodeIfPresent(PerKeyColors.self, forKey: .perKey)) ?? d.perKey
        layers = try? c.decodeIfPresent(LayerStack.self, forKey: .layers)
        colorCorrection = (try? c.decodeIfPresent(Bool.self, forKey: .colorCorrection)) ?? d.colorCorrection
        screenTitle = try? c.decodeIfPresent(String.self, forKey: .screenTitle)
        screenUploadedAt = try? c.decodeIfPresent(Date.self, forKey: .screenUploadedAt)
        music = (try? c.decodeIfPresent(MusicSettings.self, forKey: .music)) ?? d.music
        keymaps = (try? c.decodeIfPresent([String: [UInt32]].self, forKey: .keymaps)) ?? d.keymaps
        clockSync = (try? c.decodeIfPresent(Bool.self, forKey: .clockSync)) ?? d.clockSync
        twelveHour = (try? c.decodeIfPresent(Bool.self, forKey: .twelveHour)) ?? d.twelveHour
        sendVolume = (try? c.decodeIfPresent(Bool.self, forKey: .sendVolume)) ?? d.sendVolume
        sendStats = (try? c.decodeIfPresent(Bool.self, forKey: .sendStats)) ?? d.sendStats
        dateCard = (try? c.decodeIfPresent(DailyCardConfig.self, forKey: .dateCard)) ?? d.dateCard
        screenMode = try? c.decodeIfPresent(ScreenMode.self, forKey: .screenMode)
        rotation = (try? c.decodeIfPresent(RotationConfig.self, forKey: .rotation)) ?? d.rotation
        lastSelectedLocation = try? c.decodeIfPresent(Int.self, forKey: .lastSelectedLocation)
    }

    static func key(_ t: KeyTable, _ l: KeyLayer) -> String { "\(t == .windows ? "win" : "mac")-\(l.rawValue)" }

    func matrix(_ t: KeyTable, _ l: KeyLayer) -> [UInt32] {
        keymaps[Self.key(t, l)] ?? KeyLayout.s98.defaultMatrix(t, l)
    }
}

enum ConfigStore {
    static var url: URL {
        let fm = FileManager.default
        let support = fm.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        let dir = support.appendingPathComponent("KludgeSmith", isDirectory: true)
        // The app was called NinetyEight before; carry its settings over once.
        let old = support.appendingPathComponent("NinetyEight", isDirectory: true)
        if !fm.fileExists(atPath: dir.path), fm.fileExists(atPath: old.path) {
            try? fm.moveItem(at: old, to: dir)
        }
        try? fm.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir.appendingPathComponent("config.json")
    }

    static func load() -> Config {
        guard let data = try? Data(contentsOf: url), let c = try? JSONDecoder().decode(Config.self, from: data) else { return Config() }
        return c
    }

    static var screenPreviewURL: URL { url.deletingLastPathComponent().appendingPathComponent("screen.gif") }

    /// Off for demo snapshots: their made-up settings must never replace the user's file.
    nonisolated(unsafe) static var persists = true

    static func save(_ c: Config) {
        guard persists else { return }
        let enc = JSONEncoder()
        enc.outputFormatting = [.prettyPrinted, .sortedKeys]
        if let data = try? enc.encode(c) { try? data.write(to: url, options: .atomic) }
    }
}
