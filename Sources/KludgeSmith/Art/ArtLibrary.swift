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

        // Gaming — arcade/neon banners, HUD pieces
        let gamingWords: [(String, String?, Gen.TextStyle, Double)] = [
            ("GG", "WELL PLAYED", .neon, 0.55), ("VICTORY", "ROYALE", .chrome, 0.12), ("GAME OVER", "INSERT COIN", .arcade, 0.0),
            ("PRESS START", nil, .arcade, 0.15), ("LEVEL UP", "+1 SKILL POINT", .neon, 0.33), ("AFK", "BACK IN 5", .neon, 0.08),
            ("BRB", "GRABBING SNACKS", .neon, 0.9), ("HEADSHOT", nil, .arcade, 0.98), ("1UP", "EXTRA LIFE", .arcade, 0.3),
            ("COMBO x10", nil, .kinetic, 0.75), ("RESPAWNING", "3…2…1", .chrome, 0.6), ("NEW HIGH SCORE", "999 999", .arcade, 0.14),
            ("RANKED", "DO NOT DISTURB", .neon, 0.8),
        ]
        for (w, sub, style, hue) in gamingWords {
            let ms: Int = style == .arcade ? 2000 : 2400
            add(w.capitalized, .gaming, ms: ms, Gen.banner(w, style: style, hue: hue, sub: sub))
        }
        add("Health Hearts", .gaming, ms: 3600, Gen.hearts())
        add("Loading", .gaming, ms: 3000, Gen.progress("LOADING", hue: 0.55))
        add("XP Bar", .gaming, ms: 3000, Gen.progress("XP +250", hue: 0.33))
        add("Crosshair Red", .gaming, Gen.crosshair(0xff3b3b))
        add("Crosshair Green", .gaming, Gen.crosshair(0x39ff88))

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

        // Cinema
        let marquees: [(String, UInt32)] = [("NOW SHOWING", 0x4a0010), ("COMING SOON", 0x2a0a40), ("PREMIERE", 0x101830),
                                            ("MOVIE NIGHT", 0x3a1200), ("POPCORN TIME", 0x4a2a00), ("THE END", 0x1a1a1a)]
        for (w, bg) in marquees {
            add(w.capitalized, .cinema, ms: 1800, Gen.marquee(w, bg: bg))
        }
        add("Countdown Leader", .cinema, ms: 5000, Gen.countdown())
        add("Film Reel Silver", .cinema, ms: 2000, Gen.filmReel(0xbfc5cc))
        add("Film Reel Gold", .cinema, ms: 2000, Gen.filmReel(0xd4a73c))
        add("Lights Camera", .cinema, Gen.banner("ACTION!", style: .chrome, hue: 0.1, sub: "SCENE 1 · TAKE 3"))

        // Space
        add("Warp Speed", .space, ms: 1600, Gen.starfield(tint: 0x9fd3ff, streaks: true))
        add("Hyperdrive Gold", .space, ms: 1600, Gen.starfield(tint: 0xffd27a, streaks: true))
        add("Starfield", .space, ms: 3000, Gen.starfield(tint: 0xffffff, streaks: false))
        add("Nebula Drift", .space, ms: 3000, Gen.starfield(tint: 0xff7ad9, streaks: false, bg: 0x0d0218))
        add("Deep Blue Stars", .space, ms: 3000, Gen.starfield(tint: 0x7ab8ff, streaks: false, bg: 0x020818))
        add("Ringed Planet", .space, ms: 4000, Gen.planet(0xf0a35e, 0x7a3b1e, ring: 0xf6d7a7))
        add("Ice Giant", .space, ms: 4000, Gen.planet(0x7fe3ff, 0x1d4f8a, ring: 0xcfefff))
        add("Violet World", .space, ms: 4000, Gen.planet(0xc29bff, 0x3b1a6e, ring: 0xffc6ff))

        // Nature
        add("Aurora Borealis", .nature, ms: 4000, Gen.aurora([0.38, 0.45, 0.52]))
        add("Aurora Rose", .nature, ms: 4000, Gen.aurora([0.85, 0.75, 0.55]))
        add("Aurora Ember", .nature, ms: 4000, Gen.aurora([0.02, 0.08, 0.95]))
        add("Ocean Sunset", .nature, ms: 3000, Gen.ocean(sky: [0x2b1055, 0xd53369, 0xffb347], sea: [0x5b2a6e, 0x3a1f5c, 0x211340, 0x120a26], sun: 0xffd27a))
        add("Ocean Day", .nature, ms: 3000, Gen.ocean(sky: [0x56ccf2, 0xbde9ff], sea: [0x2f80ed, 0x1c64c4, 0x124a96, 0x0a2f63], sun: 0xfff6c2))
        add("Campfire", .nature, ms: 1800, Gen.fire(blue: false))
        add("Blue Flame", .nature, ms: 1800, Gen.fire(blue: true))
        add("Rainy Night", .nature, ms: 2000, Gen.rain(text: nil, lightning: false))
        add("Cozy Rain", .nature, ms: 2000, Gen.rain(text: "COZY", lightning: false))
        add("Thunderstorm", .nature, ms: 3000, Gen.rain(text: nil, lightning: true))
        add("Sakura", .nature, ms: 4000, Gen.sakura())

        // Seasonal
        add("Snowfall", .seasonal, ms: 4000, Gen.snow(text: nil, bg: [0x0b1a3a, 0x24477a]))
        add("Merry Christmas", .seasonal, ms: 4000, Gen.snow(text: "MERRY CHRISTMAS", bg: [0x0a2a1a, 0x7a0f1d]))
        add("Let It Snow", .seasonal, ms: 4000, Gen.snow(text: "LET IT SNOW", bg: [0x101a3a, 0x3b5a9a]))
        add("Fireworks", .seasonal, ms: 3000, Gen.fireworks(text: nil))
        add("Happy New Year", .seasonal, ms: 3000, Gen.fireworks(text: "HAPPY NEW YEAR"))
        add("Hello 2027", .seasonal, ms: 3000, Gen.fireworks(text: "2027"))
        add("Halloween Bats", .seasonal, ms: 3000, Gen.bats())
        add("Valentine", .seasonal, ms: 3000, Gen.floatingHearts("BE MINE"))
        add("Love", .seasonal, ms: 3000, Gen.floatingHearts("LOVE YOU"))
        add("Sky Lanterns", .seasonal, ms: 5000, Gen.lanterns(nil, warm: 0xffa53a))
        add("Festival of Lights", .seasonal, ms: 5000, Gen.lanterns("HAPPY DIWALI", warm: 0xffb347))
        add("Crescent Night", .seasonal, ms: 4000, Gen.crescent(nil))
        add("Eid Mubarak", .seasonal, ms: 4000, Gen.crescent("EID MUBARAK"))
        add("Ramadan Kareem", .seasonal, ms: 4000, Gen.crescent("RAMADAN KAREEM"))

        // Abstract
        let plasmas: [(String, (Double, Double, Double))] = [("Plasma Classic", (0, 0.33, 0.67)), ("Plasma Fire", (0, 0.1, 0.2)),
                                                            ("Plasma Ocean", (0.5, 0.6, 0.7)), ("Plasma Candy", (0.8, 0.9, 0.3)),
                                                            ("Plasma Mint", (0.3, 0.2, 0.4)), ("Plasma Sunset", (0.0, 0.15, 0.4))]
        for (n, d) in plasmas { add(n, .abstract, ms: 3000, Gen.plasma(d)) }
        add("Tunnel Neon", .abstract, ms: 1600, Gen.tunnel(0.8, square: false))
        add("Tunnel Cyan", .abstract, ms: 1600, Gen.tunnel(0.48, square: false))
        add("Box Tunnel", .abstract, ms: 1600, Gen.tunnel(0.08, square: true))
        add("Hypno Spiral", .abstract, ms: 3000, Gen.spiral(0.75))
        add("Citrus Spiral", .abstract, ms: 3000, Gen.spiral(0.1))
        add("Orbits", .abstract, ms: 6000, Gen.orbit(0.6))
        add("Solar Orbits", .abstract, ms: 6000, Gen.orbit(0.08))
        add("Lava Lamp", .abstract, ms: 6000, Gen.lava(0xff5e3a, 0xff2a68, bg: 0x1a0410))
        add("Lava Ocean", .abstract, ms: 6000, Gen.lava(0x3ad1ff, 0x5b5bff, bg: 0x020a1a))
        add("Lava Lime", .abstract, ms: 6000, Gen.lava(0xb6ff3a, 0x22d38a, bg: 0x041a0a))
        add("Wire Cube", .abstract, ms: 4000, Gen.cube(0x00e5ff, double: false))
        add("Tesseract", .abstract, ms: 4000, Gen.cube(0xff3df2, double: true))

        // Cyber
        add("Digital Rain", .cyber, ms: 3000, Gen.digitalRain(0x39ff6a))
        add("Ice Rain", .cyber, ms: 3000, Gen.digitalRain(0x5ae8ff))
        add("Pink Rain", .cyber, ms: 3000, Gen.digitalRain(0xff4dc4))
        add("Amber Rain", .cyber, ms: 3000, Gen.digitalRain(0xffb000))
        add("Radar Green", .cyber, ms: 3000, Gen.radar(0x39ff6a))
        add("Radar Cyan", .cyber, ms: 3000, Gen.radar(0x00e5ff))
        add("Hex Pulse", .cyber, ms: 2400, Gen.hexPulse(0.55))
        add("Hex Magma", .cyber, ms: 2400, Gen.hexPulse(0.02))
        add("Circuit Board", .cyber, ms: 3000, Gen.circuit(0x39ffb0))
        add("Circuit Gold", .cyber, ms: 3000, Gen.circuit(0xffc94d))
        let glitchWords: [String] = ["ERROR", "GLITCH", "SYSTEM FAILURE", "ACCESS DENIED"]
        for w in glitchWords { add(w.capitalized, .cyber, ms: 1800, Gen.glitch(w)) }
        add("Oscilloscope", .cyber, ms: 2000, Gen.oscilloscope(0x39ff6a))
        add("Oscilloscope Blue", .cyber, ms: 2000, Gen.oscilloscope(0x5ab0ff))
        add("Equalizer", .cyber, ms: 2000, Gen.equalizer(0.33, 0.0))
        add("Equalizer Ice", .cyber, ms: 2000, Gen.equalizer(0.55, 0.75))
        add("Equalizer Sunset", .cyber, ms: 2000, Gen.equalizer(0.08, 0.9))

        // Cute
        add("Ginger Cat", .cute, ms: 3000, Gen.cat(fur: 0xf2994a, bg: 0x2d1b4e))
        add("Grey Cat", .cute, ms: 3000, Gen.cat(fur: 0xb0b6c2, bg: 0x13324a))
        add("Midnight Cat", .cute, ms: 3000, Gen.cat(fur: 0x2a2a35, bg: 0xf2c6de))
        add("Heartbeat", .cute, ms: 2000, Gen.floatingHearts("♥"))

        // Typography
        let words: [(String, Double)] = [("FOCUS", 0.6), ("DEEP WORK", 0.72), ("CHILL", 0.48), ("HELLO", 0.9), ("SHIP IT", 0.08),
                                         ("CODE", 0.33), ("COFFEE", 0.07), ("ON AIR", 0.0), ("STAY HUMBLE", 0.15), ("DREAM BIG", 0.8)]
        for (w, hue) in words {
            add(w.capitalized, .typography, ms: 2400, Gen.banner(w, style: .kinetic, hue: hue))
        }
        add("Do Not Disturb", .typography, Gen.banner("DND", style: .neon, hue: 0.0, sub: "IN A MEETING"))
        add("Live", .typography, ms: 1600, Gen.banner("LIVE", style: .neon, hue: 0.98, sub: "● STREAMING"))

        // Stoic — humbling, self-deprecating, oddly motivating
        let stoicLines: [(String, String, Gen.StoicStyle)] = [
            ("MEMENTO MORI", "you will die. ship it anyway.", .skull),
            ("YOU ARE A SPECK", "on a rock, around a star, in a forgotten galaxy", .void),
            ("NOBODY IS COMING", "to save you. good. get up.", .marble),
            ("IN 100 YEARS", "no one will remember this bug. or you.", .hourglass),
            ("NOT THE MAIN CHARACTER", "the universe didn't notice. relax.", .void),
            ("PERFECTLY AVERAGE", "statistically, that's the point", .marble),
            ("SKILL ISSUE", "a permanent condition", .skull),
            ("TOUCH GRASS", "it has been nine days", .candle),
            ("THE UNIVERSE DOESN'T CARE", "do it anyway", .void),
            ("AMOR FATI", "love your gloriously mediocre fate", .marble),
            ("THIS TOO SHALL PASS", "the pain, the glory, the deadline", .hourglass),
            ("POTENTIAL: LOADING", "2% … still 2% …", .hourglass),
            ("BORN TO SHIP", "forced to debug", .candle),
            ("PROFESSIONAL OVERTHINKER", "unpaid. unrecognised. undefeated.", .marble),
            ("NOTHING MATTERS", "so the stakes are delightfully low", .void),
            ("DUST", "you came from it. you'll return. type meanwhile.", .candle),
            ("TIME IS LEAKING", "every second, while you read this", .hourglass),
            ("EGO IS THE BUG", "and you wrote it", .skull),
        ]
        for (text, sub, style) in stoicLines {
            add(text.capitalized, .stoic, ms: style == .hourglass ? 8000 : 4000, Gen.stoic(text, sub, style: style))
        }

        // Roast — absolute loser energy: savage, self-directed, for laughs
        let roastLines: [(String, String, Gen.RoastStyle)] = [
            ("REJECTED", "by people who say yes to everyone", .stamp),
            ("404: TALENT NOT FOUND", "please try again never", .error),
            ("WORTH: 2%", "rounded up, out of pity", .meter("SELF-WORTH", 0.02)),
            ("PARTICIPATION TROPHY", "the only one you'll ever get", .trophy),
            ("TAKE THE L", "you collect them anyway", .bigL),
            ("MID AT BEST", "on a good day. there are no good days.", .tape),
            ("NOT EVEN PLAN B", "plan Z is also busy", .stamp),
            ("CERTIFIED NPC", "same three lines since birth", .error),
            ("BUFFERING SINCE BIRTH", "potential: still loading", .meter("POTENTIAL", 0.03)),
            ("BENCHWARMER", "the bench filed a complaint", .trophy),
            ("LAST PICK", "after the water bottle", .bigL),
            ("UNDERWHELMING", "consistently. impressively.", .tape),
            ("NOBODY ASKED", "not then. not now. not ever.", .stamp),
            ("ALL TALK", "zero commits", .error),
            ("ZERO AURA", "-1000 and still falling", .meter("AURA", 0.0)),
            ("FAILED SUCCESSFULLY", "a rare talent, honestly", .trophy),
            ("L + RATIO", "+ skill issue + no aura", .bigL),
            ("WARNING: OVERCONFIDENT", "nothing to back it up", .tape),
            ("BACKUP OF THE BACKUP", "the spare tyre's spare tyre", .stamp),
            ("MAIN CHARACTER?", "you're the loading screen", .error),
            ("PEAKED IN THE TUTORIAL", "downhill since level 1", .meter("PROGRESS", 0.01)),
            ("EMPLOYEE OF NEVER", "nominated by nobody", .trophy),
            ("COPE", "seethe. mald. repeat.", .bigL),
            ("PROFESSIONAL DISAPPOINTMENT", "even your mistakes are mid", .tape),
        ]
        for (text, sub, style) in roastLines {
            add(text.capitalized, .roast, ms: 3000, Gen.roast(text, sub, style: style))
        }

        // Minimal
        add("Calm Indigo", .minimal, ms: 8000, Gen.gradientBreath(0x1e1b4b, 0x6d28d9, 0x0ea5e9))
        add("Peach", .minimal, ms: 8000, Gen.gradientBreath(0xffd6a5, 0xffadad, 0xbdb2ff))
        add("Forest", .minimal, ms: 8000, Gen.gradientBreath(0x052e16, 0x15803d, 0xa3e635))
        add("Mono", .minimal, ms: 8000, Gen.gradientBreath(0x0a0a0a, 0x3f3f46, 0xd4d4d8))
        add("Loader Dark", .minimal, ms: 1400, Gen.dots(true))
        add("Loader Light", .minimal, ms: 1400, Gen.dots(false))

        return out
    }
}
