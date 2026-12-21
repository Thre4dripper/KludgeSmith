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

        // Retro
        add("Synthwave Sunset", .retro, Gen.synthwave(sky: [0x12002a, 0x52006b, 0xff2d75], sun: [0xffe14d, 0xff2d75], grid: 0xff2bd6))
        add("Synthwave Cyan", .retro, Gen.synthwave(sky: [0x000b2a, 0x00376b, 0x00b3ff], sun: [0xa8fff5, 0x00b3ff], grid: 0x00f0ff))
        add("Synthwave Toxic", .retro, Gen.synthwave(sky: [0x001a0a, 0x00512a, 0x7dff3a], sun: [0xf4ff8a, 0x39ff14], grid: 0x39ff14))
        add("Vaporwave", .retro, Gen.synthwave(sky: [0x2a0a45, 0x9b5de5, 0xf7a1c4], sun: [0xfee440, 0xf15bb5], grid: 0x00f5d4))
        add("VHS Play", .retro, Gen.vhs("PLAY", tint: 0xffffff))
        add("VHS Rewind", .retro, Gen.vhs("◄◄ REW", tint: 0xfff59e))
        add("Terminal Green", .retro, ms: 4000, Gen.terminal(0x39ff6a))
        add("Terminal Amber", .retro, ms: 4000, Gen.terminal(0xffb000))
        add("Bouncing 98", .retro, ms: 6000, Gen.bounce("98"))
        add("Bouncing Hi", .retro, ms: 6000, Gen.bounce("HI!"))

        // Space
        add("Warp Speed", .space, ms: 1600, Gen.starfield(tint: 0x9fd3ff, streaks: true))
        add("Hyperdrive Gold", .space, ms: 1600, Gen.starfield(tint: 0xffd27a, streaks: true))
        add("Starfield", .space, ms: 3000, Gen.starfield(tint: 0xffffff, streaks: false))
        add("Nebula Drift", .space, ms: 3000, Gen.starfield(tint: 0xff7ad9, streaks: false, bg: 0x0d0218))
        add("Deep Blue Stars", .space, ms: 3000, Gen.starfield(tint: 0x7ab8ff, streaks: false, bg: 0x020818))
        add("Ringed Planet", .space, ms: 4000, Gen.planet(0xf0a35e, 0x7a3b1e, ring: 0xf6d7a7))
        add("Ice Giant", .space, ms: 4000, Gen.planet(0x7fe3ff, 0x1d4f8a, ring: 0xcfefff))
        add("Violet World", .space, ms: 4000, Gen.planet(0xc29bff, 0x3b1a6e, ring: 0xffc6ff))

        return out
    }
}
