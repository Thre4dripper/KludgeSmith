// Draws the app icon and writes an .iconset folder (and a 1024 px preview PNG).
// Usage: swift scripts/make-icon.swift <out.iconset> [preview.png]
import AppKit
import CoreImage
import CoreText

let args = CommandLine.arguments
let out = URL(fileURLWithPath: args.count > 1 ? args[1] : "AppIcon.iconset")
try? FileManager.default.createDirectory(at: out, withIntermediateDirectories: true)

let space = CGColorSpace(name: CGColorSpace.sRGB)!
func rgb(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat, _ a: CGFloat = 1) -> CGColor { CGColor(srgbRed: r, green: g, blue: b, alpha: a) }
let violet = rgb(0.55, 0.42, 1.0), cyan = rgb(0.20, 0.85, 1.0), pink = rgb(1.0, 0.35, 0.75)

func context(_ size: Int) -> CGContext {
    CGContext(data: nil, width: size, height: size, bitsPerComponent: 8, bytesPerRow: 0, space: space,
              bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
}

func squircle(_ r: CGRect, _ radius: CGFloat) -> CGPath {
    CGPath(roundedRect: r, cornerWidth: radius, cornerHeight: radius, transform: nil)
}

func blurred(_ image: CGImage, radius: CGFloat) -> CGImage {
    let ci = CIImage(cgImage: image).clampedToExtent().applyingGaussianBlur(sigma: radius).cropped(to: CGRect(x: 0, y: 0, width: image.width, height: image.height))
    return CIContext().createCGImage(ci, from: ci.extent)!
}

/// Master artwork at 1024 × 1024 (macOS icon grid: 824 pt body, 100 pt margin).
func master() -> CGImage {
    let S = 1024
    let ctx = context(S)
    let body = CGRect(x: 100, y: 100, width: 824, height: 824)
    let shape = squircle(body, 186)

    // Drop shadow under the body
    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: -12), blur: 28, color: rgb(0, 0, 0, 0.45))
    ctx.addPath(shape); ctx.setFillColor(rgb(0.05, 0.05, 0.09)); ctx.fillPath()
    ctx.restoreGState()

    // Background gradient + colour glows
    ctx.saveGState()
    ctx.addPath(shape); ctx.clip()
    let bg = CGGradient(colorsSpace: space, colors: [rgb(0.13, 0.09, 0.30), rgb(0.04, 0.04, 0.08)] as CFArray, locations: [0, 1])!
    ctx.drawLinearGradient(bg, start: CGPoint(x: 512, y: 924), end: CGPoint(x: 512, y: 100), options: [])
    for (c, p, r) in [(violet, CGPoint(x: 250, y: 860), 520.0), (cyan, CGPoint(x: 900, y: 180), 480.0)] {
        let g = CGGradient(colorsSpace: space, colors: [c.copy(alpha: 0.35)!, c.copy(alpha: 0)!] as CFArray, locations: [0, 1])!
        ctx.drawRadialGradient(g, startCenter: p, startRadius: 0, endCenter: p, endRadius: r, options: [])
    }
    // Fine grid texture
    ctx.setStrokeColor(rgb(1, 1, 1, 0.035)); ctx.setLineWidth(2)
    for x in stride(from: 100, through: 924, by: 48) { ctx.move(to: CGPoint(x: x, y: 100)); ctx.addLine(to: CGPoint(x: x, y: 924)) }
    for y in stride(from: 100, through: 924, by: 48) { ctx.move(to: CGPoint(x: 100, y: y)); ctx.addLine(to: CGPoint(x: 924, y: y)) }
    ctx.strokePath()
    ctx.restoreGState()

    // RGB underglow: a ring of colour behind the keycap, blurred.
    let glowCtx = context(S)
    let capBase = CGRect(x: 232, y: 250, width: 560, height: 470)
    let ring = squircle(capBase.insetBy(dx: -18, dy: -18), 110)
    glowCtx.addPath(ring); glowCtx.clip()
    // Conic sweep violet → pink → cyan → violet, drawn as thin wedges.
    let stops: [(CGFloat, [CGFloat])] = [(0, [0.55, 0.42, 1.0]), (0.35, [1.0, 0.35, 0.75]), (0.7, [0.20, 0.85, 1.0]), (1, [0.55, 0.42, 1.0])]
    func sweep(_ t: CGFloat) -> CGColor {
        let i = max(0, (stops.firstIndex { $0.0 >= t } ?? 1) - 1)
        let (t0, a) = stops[i], (t1, b) = stops[min(i + 1, stops.count - 1)]
        let f = t1 > t0 ? (t - t0) / (t1 - t0) : 0
        return rgb(a[0] + (b[0] - a[0]) * f, a[1] + (b[1] - a[1]) * f, a[2] + (b[2] - a[2]) * f)
    }
    let centre = CGPoint(x: 512, y: 485)
    for k in 0..<360 {
        let a0 = CGFloat(k) / 360 * 2 * .pi + .pi / 3, a1 = CGFloat(k + 1) / 360 * 2 * .pi + .pi / 3 + 0.01
        glowCtx.move(to: centre)
        glowCtx.addArc(center: centre, radius: 700, startAngle: a0, endAngle: a1, clockwise: false)
        glowCtx.closePath()
        glowCtx.setFillColor(sweep(CGFloat(k) / 360))
        glowCtx.fillPath()
    }
    let glow = blurred(glowCtx.makeImage()!, radius: 46)
    ctx.saveGState()
    ctx.addPath(shape); ctx.clip()
    ctx.setAlpha(0.95)
    ctx.draw(glow, in: CGRect(x: 0, y: -18, width: S, height: S))
    ctx.restoreGState()

    // Keycap skirt (the sloped sides) and top face.
    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: -16), blur: 30, color: rgb(0, 0, 0, 0.6))
    ctx.addPath(squircle(capBase, 96)); ctx.setFillColor(rgb(0.10, 0.10, 0.15)); ctx.fillPath()
    ctx.restoreGState()
    ctx.saveGState()
    ctx.addPath(squircle(capBase, 96)); ctx.clip()
    let skirt = CGGradient(colorsSpace: space, colors: [rgb(0.20, 0.19, 0.28), rgb(0.07, 0.07, 0.11)] as CFArray, locations: [0, 1])!
    ctx.drawLinearGradient(skirt, start: CGPoint(x: 512, y: capBase.maxY), end: CGPoint(x: 512, y: capBase.minY), options: [])
    ctx.restoreGState()
    // Thin coloured rim where the light leaks out
    ctx.addPath(squircle(capBase.insetBy(dx: 2, dy: 2), 94))
    ctx.setStrokeColor(rgb(0.7, 0.65, 1, 0.35)); ctx.setLineWidth(4); ctx.strokePath()

    let top = CGRect(x: capBase.minX + 58, y: capBase.minY + 92, width: capBase.width - 116, height: capBase.height - 140)
    ctx.saveGState()
    ctx.addPath(squircle(top, 70)); ctx.clip()
    let face = CGGradient(colorsSpace: space, colors: [rgb(0.25, 0.24, 0.34), rgb(0.14, 0.14, 0.21)] as CFArray, locations: [0, 1])!
    ctx.drawLinearGradient(face, start: CGPoint(x: top.minX, y: top.maxY), end: CGPoint(x: top.maxX, y: top.minY), options: [])
    // dish highlight
    let shine = CGGradient(colorsSpace: space, colors: [rgb(1, 1, 1, 0.16), rgb(1, 1, 1, 0)] as CFArray, locations: [0, 1])!
    ctx.drawRadialGradient(shine, startCenter: CGPoint(x: top.midX - 60, y: top.maxY - 30), startRadius: 0,
                           endCenter: CGPoint(x: top.midX - 60, y: top.maxY - 30), endRadius: 320, options: [])
    ctx.restoreGState()
    ctx.addPath(squircle(top, 70)); ctx.setStrokeColor(rgb(1, 1, 1, 0.10)); ctx.setLineWidth(3); ctx.strokePath()

    // Legend "98" with a violet → cyan fill and a soft glow.
    let font = CTFontCreateWithName("SFProRounded-Heavy" as CFString, 250, nil)
    let fallback = NSFont.systemFont(ofSize: 250, weight: .heavy)
    let useFont: CTFont = (CTFontCopyPostScriptName(font) as String).contains("Rounded") ? font
        : (NSFont(descriptor: fallback.fontDescriptor.withDesign(.rounded) ?? fallback.fontDescriptor, size: 250) ?? fallback) as CTFont
    let line = CTLineCreateWithAttributedString(NSAttributedString(string: "98", attributes: [.font: useFont]))
    let runs = CTLineGetGlyphRuns(line) as! [CTRun]
    let textPath = CGMutablePath()
    for run in runs {
        let n = CTRunGetGlyphCount(run)
        var glyphs = [CGGlyph](repeating: 0, count: n), pos = [CGPoint](repeating: .zero, count: n)
        CTRunGetGlyphs(run, CFRange(location: 0, length: n), &glyphs)
        CTRunGetPositions(run, CFRange(location: 0, length: n), &pos)
        for i in 0..<n {
            if let g = CTFontCreatePathForGlyph(useFont, glyphs[i], nil) {
                textPath.addPath(g, transform: CGAffineTransform(translationX: pos[i].x, y: pos[i].y))
            }
        }
    }
    let tb = textPath.boundingBoxOfPath
    var tx = CGAffineTransform(translationX: top.midX - tb.midX, y: top.midY - tb.midY + 4)
    let placed = textPath.copy(using: &tx)!
    ctx.saveGState()
    ctx.setShadow(offset: .zero, blur: 26, color: violet.copy(alpha: 0.9))
    ctx.addPath(placed); ctx.setFillColor(rgb(0.6, 0.5, 1)); ctx.fillPath()
    ctx.restoreGState()
    ctx.saveGState()
    ctx.addPath(placed); ctx.clip()
    let legend = CGGradient(colorsSpace: space, colors: [rgb(0.80, 0.70, 1.0), violet, cyan] as CFArray, locations: [0, 0.45, 1])!
    ctx.drawLinearGradient(legend, start: CGPoint(x: placed.boundingBox.minX, y: placed.boundingBox.maxY),
                           end: CGPoint(x: placed.boundingBox.maxX, y: placed.boundingBox.minY), options: [])
    ctx.restoreGState()

    // Small "screen" pill above the keycap, a nod to the S98's display.
    let pill = CGRect(x: 512 - 92, y: 770, width: 184, height: 54)
    ctx.addPath(squircle(pill, 27)); ctx.setFillColor(rgb(0, 0, 0, 0.55)); ctx.fillPath()
    ctx.addPath(squircle(pill, 27)); ctx.setStrokeColor(rgb(1, 1, 1, 0.12)); ctx.setLineWidth(3); ctx.strokePath()
    for (i, c) in [violet, pink, cyan].enumerated() {
        let d = CGRect(x: pill.minX + 40 + CGFloat(i) * 42, y: pill.midY - 10, width: 20, height: 20)
        ctx.setShadow(offset: .zero, blur: 10, color: c)
        ctx.setFillColor(c); ctx.fillEllipse(in: d)
    }
    ctx.setShadow(offset: .zero, blur: 0, color: nil)

    // Glass edge on the body
    ctx.addPath(squircle(body.insetBy(dx: 2, dy: 2), 184))
    ctx.setStrokeColor(rgb(1, 1, 1, 0.10)); ctx.setLineWidth(4); ctx.strokePath()
    return ctx.makeImage()!
}

let art = master()
func scaled(_ px: Int) -> Data {
    let ctx = context(px)
    ctx.interpolationQuality = .high
    ctx.draw(art, in: CGRect(x: 0, y: 0, width: px, height: px))
    return NSBitmapImageRep(cgImage: ctx.makeImage()!).representation(using: .png, properties: [:])!
}

for base in [16, 32, 128, 256, 512] {
    for scale in [1, 2] {
        let name = scale == 1 ? "icon_\(base)x\(base).png" : "icon_\(base)x\(base)@2x.png"
        try! scaled(base * scale).write(to: out.appendingPathComponent(name))
    }
}
if args.count > 2 { try! scaled(1024).write(to: URL(fileURLWithPath: args[2])) }
print("iconset written to \(out.path)")
