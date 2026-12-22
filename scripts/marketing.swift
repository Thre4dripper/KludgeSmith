// Composes the README banner and the social-preview image (og:image) from the app icon and a
// demo screenshot. Usage: swift scripts/marketing.swift <icon-1024.png> <overview.png> <out-dir>
import AppKit

let args = CommandLine.arguments
guard args.count == 4, let icon = NSImage(contentsOfFile: args[1]), let shot = NSImage(contentsOfFile: args[2]) else {
    print("usage: marketing.swift <icon-1024.png> <overview.png> <out-dir>"); exit(1)
}
let outDir = URL(fileURLWithPath: args[3])
try? FileManager.default.createDirectory(at: outDir, withIntermediateDirectories: true)

let violet = NSColor(srgbRed: 0.55, green: 0.42, blue: 1.0, alpha: 1)
let pink = NSColor(srgbRed: 1.0, green: 0.35, blue: 0.75, alpha: 1)
let cyan = NSColor(srgbRed: 0.20, green: 0.85, blue: 1.0, alpha: 1)

func rounded(_ size: CGFloat, _ weight: NSFont.Weight) -> NSFont {
    let base = NSFont.systemFont(ofSize: size, weight: weight)
    return NSFont(descriptor: base.fontDescriptor.withDesign(.rounded) ?? base.fontDescriptor, size: size) ?? base
}

/// Draws one composition at `w × h` points into a bitmap of `scale` × that size.
func compose(width w: CGFloat, height h: CGFloat, scale: CGFloat, tagline: String) -> NSBitmapImageRep {
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(w * scale), pixelsHigh: Int(h * scale),
                               bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                               colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    rep.size = NSSize(width: w, height: h)
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    let ctx = NSGraphicsContext.current!.cgContext

    // Background: deep violet to near-black, two colour glows and a faint grid.
    NSGradient(colors: [NSColor(srgbRed: 0.10, green: 0.06, blue: 0.24, alpha: 1), NSColor(srgbRed: 0.03, green: 0.03, blue: 0.07, alpha: 1)])!
        .draw(in: NSRect(x: 0, y: 0, width: w, height: h), angle: -60)
    for (c, p, r) in [(violet, CGPoint(x: w * 0.12, y: h * 0.95), h * 0.9), (pink, CGPoint(x: w * 0.55, y: h * 0.05), h * 0.55),
                      (cyan, CGPoint(x: w * 0.95, y: h * 0.15), h * 0.8)] {
        let g = CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB), colors: [c.withAlphaComponent(0.32).cgColor, c.withAlphaComponent(0).cgColor] as CFArray, locations: [0, 1])!
        ctx.drawRadialGradient(g, startCenter: p, startRadius: 0, endCenter: p, endRadius: r, options: [])
    }
    ctx.setStrokeColor(NSColor.white.withAlphaComponent(0.035).cgColor); ctx.setLineWidth(1)
    for x in stride(from: 0, through: w, by: 40) { ctx.move(to: CGPoint(x: x, y: 0)); ctx.addLine(to: CGPoint(x: x, y: h)) }
    for y in stride(from: 0, through: h, by: 40) { ctx.move(to: CGPoint(x: 0, y: y)); ctx.addLine(to: CGPoint(x: w, y: y)) }
    ctx.strokePath()

    // Left column: icon, name, tagline, chips.
    let left = w * 0.065
    let iconSize = h * 0.30
    icon.draw(in: NSRect(x: left - iconSize * 0.1, y: h * 0.56, width: iconSize, height: iconSize))
    let title = NSAttributedString(string: "KludgeSmith", attributes: [.font: rounded(h * 0.115, .heavy), .foregroundColor: NSColor.white])
    title.draw(at: NSPoint(x: left, y: h * 0.40))
    let para = NSMutableParagraphStyle(); para.lineSpacing = h * 0.008
    let tag = NSAttributedString(string: tagline, attributes: [.font: rounded(h * 0.045, .semibold),
                                                                .foregroundColor: NSColor.white.withAlphaComponent(0.78), .paragraphStyle: para])
    tag.draw(in: NSRect(x: left, y: h * 0.21, width: w * 0.40, height: h * 0.18))
    var x = left
    for (text, c) in [("Free & open source", violet), ("macOS 14+", cyan), ("No driver", pink)] {
        let a = NSAttributedString(string: text, attributes: [.font: rounded(h * 0.030, .semibold), .foregroundColor: NSColor.white])
        let size = a.size()
        let chip = NSRect(x: x, y: h * 0.12, width: size.width + h * 0.05, height: size.height + h * 0.022)
        let path = NSBezierPath(roundedRect: chip, xRadius: chip.height / 2, yRadius: chip.height / 2)
        c.withAlphaComponent(0.22).setFill(); path.fill()
        c.withAlphaComponent(0.65).setStroke(); path.lineWidth = 1.5; path.stroke()
        a.draw(at: NSPoint(x: chip.minX + h * 0.025, y: chip.minY + h * 0.011))
        x = chip.maxX + h * 0.02
    }

    // Right: the app in a window, running off the right edge, with an RGB underglow.
    let winW = w * 0.56, winH = winW * 0.625
    let win = NSRect(x: w * 0.50, y: (h - winH) / 2 - h * 0.02, width: winW, height: winH)
    let radius = winW * 0.018
    let glow = NSBezierPath(roundedRect: win.insetBy(dx: -6, dy: -6), xRadius: radius, yRadius: radius)
    ctx.saveGState()
    ctx.setShadow(offset: .zero, blur: h * 0.09, color: violet.withAlphaComponent(0.9).cgColor)
    violet.withAlphaComponent(0.6).setFill(); glow.fill()
    ctx.restoreGState()
    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: -h * 0.02), blur: h * 0.06, color: NSColor.black.withAlphaComponent(0.7).cgColor)
    NSColor.black.setFill(); NSBezierPath(roundedRect: win, xRadius: radius, yRadius: radius).fill()
    ctx.restoreGState()
    ctx.saveGState()
    NSBezierPath(roundedRect: win, xRadius: radius, yRadius: radius).addClip()
    shot.draw(in: win, from: .zero, operation: .sourceOver, fraction: 1)
    ctx.restoreGState()
    // Window edge and traffic lights.
    let edge = NSBezierPath(roundedRect: win.insetBy(dx: 0.5, dy: 0.5), xRadius: radius, yRadius: radius)
    NSColor.white.withAlphaComponent(0.18).setStroke(); edge.lineWidth = 1.2; edge.stroke()
    let d = winW * 0.0105
    for (i, c) in [NSColor(srgbRed: 1, green: 0.37, blue: 0.34, alpha: 1), NSColor(srgbRed: 1, green: 0.74, blue: 0.18, alpha: 1),
                   NSColor(srgbRed: 0.16, green: 0.79, blue: 0.25, alpha: 1)].enumerated() {
        c.setFill()
        NSBezierPath(ovalIn: NSRect(x: win.minX + winW * 0.012 + CGFloat(i) * d * 1.75, y: win.maxY - winW * 0.012 - d, width: d, height: d)).fill()
    }

    NSGraphicsContext.restoreGraphicsState()
    return rep
}

func writeJPEG(_ rep: NSBitmapImageRep, _ name: String, quality: Double) {
    let data = rep.representation(using: .jpeg, properties: [.compressionFactor: quality])!
    try! data.write(to: outDir.appendingPathComponent(name))
    print("→ \(name) (\(data.count / 1024) KB)")
}

writeJPEG(compose(width: 1200, height: 630, scale: 1, tagline: "Royal Kludge keyboards, finally at home on your Mac."),
          "og-image.jpg", quality: 0.86)
writeJPEG(compose(width: 1600, height: 760, scale: 2, tagline: "Lighting, per-key RGB, screen animations and Music Sync for Royal Kludge keyboards."),
          "banner.jpg", quality: 0.84)
