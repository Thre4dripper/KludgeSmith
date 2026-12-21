import Foundation

/// The built-in screen-art library: original, procedurally drawn animations.
enum ArtLibrary {
    static let all: [ArtPreset] = build()

    static func items(in section: ArtSection) -> [ArtPreset] { all.filter { $0.section == section } }

    private static func build() -> [ArtPreset] {
        var out = [ArtPreset]()
        func add(_ title: String, _ section: ArtSection, ms: Int = 2400, _ draw: @escaping Gen.Draw) {
            let id = section.rawValue.lowercased() + "." + title.lowercased().replacingOccurrences(of: " ", with: "-")
            out.append(ArtPreset(id: id, title: title, section: section, loopMs: ms, draw: draw))
        }

        return out
    }
}
