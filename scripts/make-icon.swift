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
let violet = rgb(0.55, 0.42, 1.0), cyan = rgb(0.20, 0.85, 1.0), pink = rgb(1.0, 0.35, 0.75), amber = rgb(1.0, 0.72, 0.22)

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

/// An anvil facing left (horn on the left), in a 1000 × 640 box with y up.
func anvilPath() -> CGPath {
    let p = CGMutablePath()
    func pt(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x * 1000, y: y * 1000) }
    p.move(to: pt(0.00, 0.585))                                              // horn tip
    p.addQuadCurve(to: pt(0.25, 0.64), control: pt(0.09, 0.64))              // over the horn
    p.addLine(to: pt(1.00, 0.64))                                            // working face
    p.addLine(to: pt(1.00, 0.50))                                            // heel
    p.addLine(to: pt(0.82, 0.50))
    p.addQuadCurve(to: pt(0.70, 0.35), control: pt(0.72, 0.49))              // under the heel
    p.addLine(to: pt(0.70, 0.22))                                            // waist
    p.addQuadCurve(to: pt(0.88, 0.09), control: pt(0.71, 0.11))
    p.addLine(to: pt(0.88, 0.00))                                            // foot
    p.addLine(to: pt(0.22, 0.00))
    p.addLine(to: pt(0.22, 0.09))
    p.addQuadCurve(to: pt(0.40, 0.22), control: pt(0.39, 0.11))
    p.addLine(to: pt(0.40, 0.35))
    p.addQuadCurve(to: pt(0.29, 0.50), control: pt(0.38, 0.49))              // under the horn
    p.addQuadCurve(to: pt(0.00, 0.585), control: pt(0.12, 0.50))
    p.closeSubpath()
    return p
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

    // Legend: an anvil (the "smith"), filled with hot-metal colours that run into the RGB palette.
    let anvil = anvilPath()
    let ab = anvil.boundingBoxOfPath
    let scale = (top.width * 0.70) / ab.width
    var tx = CGAffineTransform(translationX: top.midX - ab.midX * scale, y: top.midY - ab.midY * scale - 6).scaledBy(x: scale, y: scale)
    let placed = anvil.copy(using: &tx)!
    let pb = placed.boundingBox
    ctx.saveGState()
    ctx.setShadow(offset: .zero, blur: 30, color: pink.copy(alpha: 0.85))
    ctx.addPath(placed); ctx.setFillColor(rgb(0.95, 0.45, 0.6)); ctx.fillPath()
    ctx.restoreGState()
    ctx.saveGState()
    ctx.addPath(placed); ctx.clip()
    let metal = CGGradient(colorsSpace: space, colors: [amber, pink, violet] as CFArray, locations: [0, 0.5, 1])!
    ctx.drawLinearGradient(metal, start: CGPoint(x: pb.midX, y: pb.maxY), end: CGPoint(x: pb.midX, y: pb.minY), options: [])
    // highlight along the anvil's face
    ctx.setFillColor(rgb(1, 1, 1, 0.28))
    ctx.fill(CGRect(x: pb.minX, y: pb.maxY - pb.height * 0.07, width: pb.width, height: pb.height * 0.07))
    ctx.restoreGState()

    // Sparks flying up from where the hammer strikes: tapered streaks plus a few embers.
    let strike = CGPoint(x: pb.minX + pb.width * 0.60, y: pb.maxY + 4)
    let sparks: [(angle: CGFloat, from: CGFloat, to: CGFloat, width: CGFloat, color: CGColor)] = [
        (98, 36, 235, 18, amber), (76, 46, 205, 15, pink), (121, 52, 190, 14, cyan),
        (58, 64, 160, 11, violet), (140, 64, 150, 11, amber), (88, 150, 268, 9, cyan), (108, 150, 262, 9, pink),
    ]
    let embers: [(CGFloat, CGFloat, CGFloat, CGColor)] = [
        (66, 222, 9, amber), (130, 214, 8, pink), (100, 300, 7, amber), (48, 150, 6, cyan), (152, 170, 6, violet),
    ]
    ctx.saveGState()
    ctx.addPath(shape); ctx.clip()
    for sp in sparks {
        let a = sp.angle * .pi / 180
        let dir = CGPoint(x: cos(a), y: sin(a)), n = CGPoint(x: -sin(a), y: cos(a))
        let p0 = CGPoint(x: strike.x + dir.x * sp.from, y: strike.y + dir.y * sp.from)
        let p1 = CGPoint(x: strike.x + dir.x * sp.to, y: strike.y + dir.y * sp.to)
        let streak = CGMutablePath()
        // A fading tail from p0 to a bright round head at p1 (the spark flies outwards).
        streak.move(to: CGPoint(x: p0.x + n.x * sp.width * 0.06, y: p0.y + n.y * sp.width * 0.06))
        streak.addLine(to: CGPoint(x: p1.x + n.x * sp.width / 2, y: p1.y + n.y * sp.width / 2))
        streak.addLine(to: CGPoint(x: p1.x - n.x * sp.width / 2, y: p1.y - n.y * sp.width / 2))
        streak.addLine(to: CGPoint(x: p0.x - n.x * sp.width * 0.06, y: p0.y - n.y * sp.width * 0.06))
        streak.closeSubpath()
        streak.addEllipse(in: CGRect(x: p1.x - sp.width / 2, y: p1.y - sp.width / 2, width: sp.width, height: sp.width))
        ctx.saveGState()
        ctx.setShadow(offset: .zero, blur: 18, color: sp.color)
        ctx.addPath(streak); ctx.setFillColor(sp.color); ctx.fillPath()
        ctx.restoreGState()
        ctx.setLineCap(.round)
        ctx.setStrokeColor(rgb(1, 1, 1, 0.7)); ctx.setLineWidth(sp.width * 0.28)
        let mid = CGPoint(x: p0.x + (p1.x - p0.x) * 0.55, y: p0.y + (p1.y - p0.y) * 0.55)
        ctx.move(to: mid); ctx.addLine(to: p1); ctx.strokePath()
    }
    for (angle, dist, r, c) in embers {
        let a = angle * .pi / 180
        let e = CGPoint(x: strike.x + cos(a) * dist, y: strike.y + sin(a) * dist)
        ctx.saveGState()
        ctx.setShadow(offset: .zero, blur: 12, color: c)
        ctx.setFillColor(c); ctx.fillEllipse(in: CGRect(x: e.x - r, y: e.y - r, width: 2 * r, height: 2 * r))
        ctx.restoreGState()
    }
    ctx.restoreGState()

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
