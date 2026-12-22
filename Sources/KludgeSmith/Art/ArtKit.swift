import Foundation
import CoreGraphics
import CoreText
import AppKit
import ImageIO
import UniformTypeIdentifiers

/// Drawing helpers for the procedural screen-art library. All art is drawn in a y-down
/// 320 × 172 coordinate space (the keyboard screen), at any output scale.
enum Art {
    static let W: CGFloat = 320, H: CGFloat = 172
    static let space = CGColorSpace(name: CGColorSpace.sRGB)!

    static func c(_ hex: UInt32, _ a: CGFloat = 1) -> CGColor {
        CGColor(srgbRed: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255,
                blue: CGFloat(hex & 0xFF) / 255, alpha: a)
    }

    static func hsb(_ h: Double, _ s: Double = 0.85, _ b: Double = 1, _ a: CGFloat = 1) -> CGColor {
        let c = NSColor(hue: CGFloat(h.truncatingRemainder(dividingBy: 1) + (h < 0 ? 1 : 0)), saturation: s, brightness: b, alpha: a)
        return c.cgColor
    }

    static func mix(_ a: CGColor, _ b: CGColor, _ t: CGFloat) -> CGColor {
        let x = a.converted(to: space, intent: .defaultIntent, options: nil)?.components ?? [0, 0, 0, 1]
        let y = b.converted(to: space, intent: .defaultIntent, options: nil)?.components ?? [0, 0, 0, 1]
        return CGColor(srgbRed: x[0] + (y[0] - x[0]) * t, green: x[1] + (y[1] - x[1]) * t, blue: x[2] + (y[2] - x[2]) * t, alpha: 1)
    }

    /// Bitmap context with y-down coordinates in 320 × 172 units.
    static func context(scale: CGFloat) -> CGContext {
        let w = Int(W * scale), h = Int(H * scale)
        let ctx = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0, space: space,
                            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        ctx.translateBy(x: 0, y: CGFloat(h))
        ctx.scaleBy(x: scale, y: -scale)
        ctx.setAllowsAntialiasing(true)
        ctx.interpolationQuality = .high
        return ctx
    }

    static func fill(_ ctx: CGContext, _ color: CGColor) {
        ctx.setFillColor(color); ctx.fill(CGRect(x: 0, y: 0, width: W, height: H))
    }

    static func vGradient(_ ctx: CGContext, _ colors: [CGColor], from: CGFloat = 0, to: CGFloat = H) {
        let g = CGGradient(colorsSpace: space, colors: colors as CFArray, locations: nil)!
        ctx.drawLinearGradient(g, start: CGPoint(x: 0, y: from), end: CGPoint(x: 0, y: to), options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
    }

    static func hGradient(_ ctx: CGContext, _ colors: [CGColor]) {
        let g = CGGradient(colorsSpace: space, colors: colors as CFArray, locations: nil)!
        ctx.drawLinearGradient(g, start: .zero, end: CGPoint(x: W, y: 0), options: [])
    }

    static func glowDot(_ ctx: CGContext, _ p: CGPoint, _ r: CGFloat, _ color: CGColor, glow: CGFloat = 0) {
        ctx.saveGState()
        if glow > 0 { ctx.setShadow(offset: .zero, blur: glow, color: color) }
        ctx.setFillColor(color)
        ctx.fillEllipse(in: CGRect(x: p.x - r, y: p.y - r, width: r * 2, height: r * 2))
        ctx.restoreGState()
    }

    static func radialGlow(_ ctx: CGContext, _ p: CGPoint, _ r: CGFloat, _ color: CGColor) {
        let g = CGGradient(colorsSpace: space, colors: [color, color.copy(alpha: 0)!] as CFArray, locations: [0, 1])!
        ctx.drawRadialGradient(g, startCenter: p, startRadius: 0, endCenter: p, endRadius: r, options: [])
    }

    enum Design { case rounded, mono, serif, plain }

    static func font(_ size: CGFloat, _ weight: NSFont.Weight, _ design: Design) -> NSFont {
        let base = NSFont.systemFont(ofSize: size, weight: weight)
        let d: NSFontDescriptor.SystemDesign = switch design {
        case .rounded: .rounded
        case .mono: .monospaced
        case .serif: .serif
        case .plain: .default
        }
        return NSFont(descriptor: base.fontDescriptor.withDesign(d) ?? base.fontDescriptor, size: size) ?? base
    }

    /// Centered text, auto-shrunk to `maxWidth`, with optional glow.
    @discardableResult
    static func text(_ ctx: CGContext, _ s: String, size: CGFloat, weight: NSFont.Weight = .heavy, design: Design = .rounded,
                     color: CGColor, at p: CGPoint, glow: CGColor? = nil, glowRadius: CGFloat = 10, kern: CGFloat = 0,
                     maxWidth: CGFloat = W - 24, align: CTTextAlignment = .center) -> CGRect {
        var size = size
        var line: CTLine
        var width: CGFloat
        repeat {
            let attr = NSAttributedString(string: s, attributes: [.font: font(size, weight, design),
                                                                  .foregroundColor: NSColor(cgColor: color) ?? .white,
                                                                  .kern: kern])
            line = CTLineCreateWithAttributedString(attr)
            width = CTLineGetTypographicBounds(line, nil, nil, nil)
            if width <= maxWidth || size < 7 { break }
            size *= 0.92
        } while true
        var ascent: CGFloat = 0, descent: CGFloat = 0
        _ = CTLineGetTypographicBounds(line, &ascent, &descent, nil)
        let x = align == .left ? p.x : (align == .right ? p.x - width : p.x - width / 2)
        let baseline = p.y + (ascent - descent) / 2
        ctx.saveGState()
        ctx.textMatrix = CGAffineTransform(scaleX: 1, y: -1)
        if let glow { ctx.setShadow(offset: .zero, blur: glowRadius, color: glow) }
        ctx.textPosition = CGPoint(x: x, y: baseline)
        CTLineDraw(line, ctx)
        ctx.restoreGState()
        return CGRect(x: x, y: baseline - ascent, width: width, height: ascent + descent)
    }

    /// CRT scanlines over everything drawn so far.
    static func scanlines(_ ctx: CGContext, alpha: CGFloat = 0.18) {
        ctx.setFillColor(CGColor(gray: 0, alpha: alpha))
        var y: CGFloat = 0
        while y < H { ctx.fill(CGRect(x: 0, y: y, width: W, height: 1)); y += 3 }
    }

    static func vignette(_ ctx: CGContext, _ strength: CGFloat = 0.6) {
        let g = CGGradient(colorsSpace: space, colors: [CGColor(gray: 0, alpha: 0), CGColor(gray: 0, alpha: strength)] as CFArray, locations: [0.55, 1])!
        ctx.drawRadialGradient(g, startCenter: CGPoint(x: W / 2, y: H / 2), startRadius: 0,
                               endCenter: CGPoint(x: W / 2, y: H / 2), endRadius: W * 0.62, options: [.drawsAfterEndLocation])
    }

    /// Per-pixel art (plasma, metaballs, fire). `f(x, y)` returns RGB 0…1 for screen coords.
    static func pixels(_ ctx: CGContext, step: Int = 2, _ f: (Double, Double) -> (Double, Double, Double)) {
        var y = 0
        while y < Int(H) {
            var x = 0
            while x < Int(W) {
                let (r, g, b) = f(Double(x), Double(y))
                ctx.setFillColor(CGColor(srgbRed: max(0, min(1, r)), green: max(0, min(1, g)), blue: max(0, min(1, b)), alpha: 1))
                ctx.fill(CGRect(x: x, y: y, width: step, height: step))
                x += step
            }
            y += step
        }
    }

    /// Pixel-art sprite. Each string row uses keys from `colors`; "." is transparent.
    static func sprite(_ ctx: CGContext, _ rows: [String], _ colors: [Character: CGColor], at p: CGPoint, px: CGFloat) {
        for (j, row) in rows.enumerated() {
            for (i, ch) in row.enumerated() {
                guard let col = colors[ch] else { continue }
                ctx.setFillColor(col)
                ctx.fill(CGRect(x: p.x + CGFloat(i) * px, y: p.y + CGFloat(j) * px, width: px, height: px))
            }
        }
    }
}

/// Small deterministic RNG so particles stay put from frame to frame (and loops are seamless).
struct SeededRandom {
    private var state: UInt64
    init(_ seed: UInt64) { state = seed &+ 0x9E37_79B9_7F4A_7C15 }
    mutating func next() -> Double {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return Double(z ^ (z >> 31)) / Double(UInt64.max)
    }
    mutating func range(_ a: Double, _ b: Double) -> Double { a + (b - a) * next() }
}

// MARK: - Presets and rendering

enum ArtSection: String, CaseIterable, Identifiable {
    case gaming = "Gaming", retro = "Retro", cinema = "Cinema", space = "Space", nature = "Nature",
         seasonal = "Seasonal", abstract = "Abstract", cyber = "Cyber", cute = "Cute", typography = "Typography",
         stoic = "Stoic", roast = "Roast", minimal = "Minimal"
    var id: String { rawValue }
    var symbol: String {
        switch self {
        case .gaming: "gamecontroller.fill"
        case .retro: "tv"
        case .cinema: "film"
        case .space: "moon.stars.fill"
        case .nature: "leaf.fill"
        case .seasonal: "gift.fill"
        case .abstract: "scribble.variable"
        case .cyber: "cpu"
        case .cute: "pawprint.fill"
        case .typography: "textformat"
        case .stoic: "hourglass"
        case .roast: "flame.fill"
        case .minimal: "circle.lefthalf.filled"
        }
    }
}

/// One library item. `draw(ctx, phase)` paints a frame; phase runs 0 ..< 1 over one loop.
struct ArtPreset: Identifiable {
    let id: String
    let title: String
    let section: ArtSection
    /// Length of one loop in milliseconds (frames are spread evenly over it).
    let loopMs: Int
    let draw: (CGContext, Double) -> Void
}

enum ArtRenderer {
    static func frame(_ p: ArtPreset, phase: Double, scale: CGFloat = 1) -> CGImage? {
        let ctx = Art.context(scale: scale)
        Art.fill(ctx, Art.c(0x000000))
        p.draw(ctx, phase)
        return ctx.makeImage()
    }

    /// `count` frames over one loop, plus the per-frame display time.
    static func frames(_ p: ArtPreset, count: Int, scale: CGFloat = 1) -> (images: [CGImage], msPerFrame: Int) {
        let n = max(1, count)
        let imgs = (0..<n).compactMap { frame(p, phase: Double($0) / Double(n), scale: scale) }
        return (imgs, max(ScreenImageTiming.minFrameMs, p.loopMs / n))
    }

    static func exportGIF(_ frames: [CGImage], msPerFrame: Int, to url: URL) -> Bool {
        guard let dest = CGImageDestinationCreateWithURL(url as CFURL, UTType.gif.identifier as CFString, frames.count, nil) else { return false }
        CGImageDestinationSetProperties(dest, [kCGImagePropertyGIFDictionary: [kCGImagePropertyGIFLoopCount: 0]] as CFDictionary)
        let props = [kCGImagePropertyGIFDictionary: [kCGImagePropertyGIFDelayTime: Double(msPerFrame) / 1000]] as CFDictionary
        for f in frames { CGImageDestinationAddImage(dest, f, props) }
        return CGImageDestinationFinalize(dest)
    }
}

enum ScreenImageTiming {
    /// The keyboard needs ~180 ms to draw a frame.
    static let minFrameMs = 180
    /// Measured upload speed: ~12.7 s per frame.
    static func uploadSeconds(frames: Int) -> Int { Int((Double(frames) * 12.7).rounded()) }
}
