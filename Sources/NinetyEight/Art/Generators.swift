import Foundation
import CoreGraphics
import AppKit

/// Procedural animation generators. Every one loops seamlessly over phase 0 ..< 1
/// (moving things use whole-number speeds so the last frame flows into the first).
enum Gen {
    typealias Draw = (CGContext, Double) -> Void
    static let tau = Double.pi * 2
    static var W: CGFloat { Art.W }
    static var H: CGFloat { Art.H }

    // MARK: Retro

    static func synthwave(sky: [UInt32], sun: [UInt32], grid: UInt32) -> Draw {
        { ctx, t in
            let horizon: CGFloat = 104
            Art.vGradient(ctx, sky.map { Art.c($0) }, from: 0, to: horizon)
            let sc = CGPoint(x: W / 2, y: horizon - 8), r: CGFloat = 46
            Art.radialGlow(ctx, sc, 110, Art.c(sun.last!, 0.35))
            ctx.saveGState()
            ctx.addEllipse(in: CGRect(x: sc.x - r, y: sc.y - r, width: 2 * r, height: 2 * r)); ctx.clip()
            Art.vGradient(ctx, sun.map { Art.c($0) }, from: sc.y - r, to: sc.y + r)
            ctx.setBlendMode(.clear)
            for i in 0..<7 {
                let y = sc.y - 2 + (CGFloat(i) + CGFloat(t)) * 7
                ctx.fill(CGRect(x: sc.x - r, y: y, width: 2 * r, height: 0.6 + CGFloat(i) * 0.55))
            }
            ctx.restoreGState()
            Art.vGradient(ctx, [Art.c(0x14002e), Art.c(0x040010)], from: horizon, to: H)
            ctx.saveGState()
            ctx.setStrokeColor(Art.c(grid)); ctx.setLineWidth(1.1)
            ctx.setShadow(offset: .zero, blur: 5, color: Art.c(grid))
            for i in 0..<12 {
                let z = (Double(i) + t) / 12
                let y = horizon + CGFloat(pow(z, 2.4)) * (H - horizon)
                ctx.move(to: CGPoint(x: 0, y: y)); ctx.addLine(to: CGPoint(x: W, y: y))
            }
            for i in -12...12 {
                ctx.move(to: CGPoint(x: W / 2 + CGFloat(i) * 14, y: horizon))
                ctx.addLine(to: CGPoint(x: W / 2 + CGFloat(i) * 95, y: H))
            }
            ctx.strokePath()
            ctx.restoreGState()
            ctx.setFillColor(Art.c(grid, 0.9)); ctx.fill(CGRect(x: 0, y: horizon, width: W, height: 1))
        }
    }

    static func vhs(_ text: String, tint: UInt32) -> Draw {
        { ctx, t in
            Art.vGradient(ctx, [Art.c(0x0b0b1a), Art.c(0x1d0b2a)])
            var rng = SeededRandom(UInt64(t * 977))
            for _ in 0..<140 {
                ctx.setFillColor(CGColor(gray: rng.next(), alpha: 0.18))
                ctx.fill(CGRect(x: rng.range(0, Double(W)), y: rng.range(0, Double(H)), width: rng.range(1, 18), height: 1))
            }
            let jitter = CGFloat(sin(t * tau * 3) * 1.5)
            Art.text(ctx, text, size: 40, design: .mono, color: Art.c(0xff3366, 0.75), at: CGPoint(x: W / 2 - 3 + jitter, y: H / 2))
            Art.text(ctx, text, size: 40, design: .mono, color: Art.c(0x33e0ff, 0.75), at: CGPoint(x: W / 2 + 3 + jitter, y: H / 2))
            Art.text(ctx, text, size: 40, design: .mono, color: Art.c(tint), at: CGPoint(x: W / 2 + jitter, y: H / 2))
            let band = CGFloat(t) * (H + 30) - 15
            ctx.setFillColor(CGColor(gray: 1, alpha: 0.10)); ctx.fill(CGRect(x: 0, y: band, width: W, height: 14))
            Art.text(ctx, "PLAY ►", size: 13, weight: .bold, design: .mono, color: Art.c(0xffffff, 0.85), at: CGPoint(x: 16, y: 18), align: .left)
            Art.text(ctx, String(format: "00:%02d", Int(t * 59)), size: 13, weight: .bold, design: .mono, color: Art.c(0xffffff, 0.85), at: CGPoint(x: W - 16, y: 18), align: .right)
            Art.scanlines(ctx, alpha: 0.22)
        }
    }

    static func terminal(_ color: UInt32) -> Draw {
        let lines = ["S98 BIOS v2117 — (c) NinetyEight", "> keys ............ 98 OK", "> rgb matrix ...... OK",
                     "> screen 320x172 .. OK", "> clock sync ...... OK", "> loading profile", "READY"]
        let total = lines.reduce(0) { $0 + $1.count }
        return { ctx, t in
            Art.fill(ctx, Art.c(0x020502))
            var remaining = Int(t * Double(total) * 1.25)
            for (i, l) in lines.enumerated() {
                guard remaining > 0 else { break }
                let shown = String(l.prefix(remaining)); remaining -= l.count
                Art.text(ctx, shown, size: 11, weight: .semibold, design: .mono, color: Art.c(color), at: CGPoint(x: 14, y: 20 + CGFloat(i) * 19), glow: Art.c(color, 0.8), glowRadius: 5, maxWidth: W - 20, align: .left)
            }
            if Int(t * 8) % 2 == 0 {
                ctx.setFillColor(Art.c(color)); ctx.fill(CGRect(x: 14, y: 150, width: 8, height: 12))
            }
            Art.scanlines(ctx); Art.vignette(ctx, 0.7)
        }
    }

    static func bounce(_ text: String) -> Draw {
        { ctx, t in
            Art.fill(ctx, Art.c(0x05050a))
            let bw: CGFloat = 92, bh: CGFloat = 48
            func tri(_ v: Double) -> Double { let f = v.truncatingRemainder(dividingBy: 1); return f < 0.5 ? f * 2 : 2 - f * 2 }
            let x = CGFloat(tri(t * 3)) * (W - bw), y = CGFloat(tri(t * 2)) * (H - bh)
            let hits = Int(t * 6) + Int(t * 4)
            let col = Art.hsb(Double(hits) * 0.17)
            ctx.saveGState()
            ctx.setShadow(offset: .zero, blur: 14, color: col)
            ctx.setFillColor(col)
            ctx.addPath(CGPath(roundedRect: CGRect(x: x, y: y, width: bw, height: bh), cornerWidth: 12, cornerHeight: 12, transform: nil))
            ctx.fillPath()
            ctx.restoreGState()
            Art.text(ctx, text, size: 30, color: Art.c(0x05050a), at: CGPoint(x: x + bw / 2, y: y + bh / 2), maxWidth: bw - 10)
        }
    }

    // MARK: Space

    static func starfield(tint: UInt32, streaks: Bool, bg: UInt32 = 0x02030a) -> Draw {
        var rng = SeededRandom(7)
        let stars = (0..<190).map { _ in (rng.range(-1, 1), rng.range(-1, 1), rng.next()) }
        return { ctx, t in
            Art.fill(ctx, Art.c(bg))
            Art.radialGlow(ctx, CGPoint(x: W / 2, y: H / 2), 120, Art.c(tint, 0.10))
            ctx.setLineCap(.round)
            for (x, y, z0) in stars {
                var z = (z0 - t).truncatingRemainder(dividingBy: 1); if z <= 0 { z += 1 }
                func proj(_ z: Double) -> CGPoint {
                    let k = 0.14 / max(z, 0.02)
                    return CGPoint(x: W / 2 + CGFloat(x * k) * W * 0.6, y: H / 2 + CGFloat(y * k) * W * 0.6)
                }
                let p = proj(z)
                guard p.x > -20, p.x < W + 20, p.y > -20, p.y < H + 20 else { continue }
                let b = CGFloat(min(1, (1 - z) * 1.3))
                let col = Art.mix(Art.c(0xffffff), Art.c(tint), 0.4).copy(alpha: b)!
                if streaks {
                    let q = proj(z + 0.07)
                    ctx.setStrokeColor(col); ctx.setLineWidth(0.5 + b * 1.8)
                    ctx.move(to: q); ctx.addLine(to: p); ctx.strokePath()
                } else {
                    Art.glowDot(ctx, p, 0.4 + b * 1.6, col, glow: b * 4)
                }
            }
        }
    }

    static func planet(_ a: UInt32, _ b: UInt32, ring: UInt32) -> Draw {
        var rng = SeededRandom(21)
        let stars = (0..<70).map { _ in (rng.range(0, 320), rng.range(0, 172), rng.next()) }
        return { ctx, t in
            Art.fill(ctx, Art.c(0x03030c))
            for (x, y, ph) in stars {
                let tw = 0.35 + 0.65 * (0.5 + 0.5 * sin((t + ph) * tau * 2))
                Art.glowDot(ctx, CGPoint(x: x, y: y), 0.9, Art.c(0xffffff, CGFloat(tw)), glow: 2)
            }
            let c = CGPoint(x: W / 2, y: H / 2 + 6), r: CGFloat = 44
            Art.radialGlow(ctx, c, 90, Art.c(a, 0.25))
            ctx.saveGState()
            ctx.addEllipse(in: CGRect(x: c.x - r, y: c.y - r, width: 2 * r, height: 2 * r)); ctx.clip()
            Art.vGradient(ctx, [Art.c(a), Art.c(b)], from: c.y - r, to: c.y + r)
            for i in 0..<6 {
                let y = c.y - r + CGFloat(i) * 15 + 6
                let off = CGFloat(sin((t + Double(i) * 0.13) * tau)) * 10
                ctx.setFillColor(Art.c(0xffffff, 0.08)); ctx.fill(CGRect(x: c.x - r + off, y: y, width: 2 * r, height: 5))
            }
            Art.radialGlow(ctx, CGPoint(x: c.x + 26, y: c.y + 20), 70, CGColor(gray: 0, alpha: 0.55))
            ctx.restoreGState()
            ctx.saveGState()
            ctx.translateBy(x: c.x, y: c.y); ctx.rotate(by: -0.25)
            ctx.setStrokeColor(Art.c(ring, 0.85)); ctx.setLineWidth(3)
            ctx.addEllipse(in: CGRect(x: -86, y: -16, width: 172, height: 32)); ctx.strokePath()
            ctx.setStrokeColor(Art.c(ring, 0.4)); ctx.setLineWidth(6)
            ctx.addEllipse(in: CGRect(x: -100, y: -21, width: 200, height: 42)); ctx.strokePath()
            ctx.restoreGState()
            let ma = t * tau
            Art.glowDot(ctx, CGPoint(x: c.x + CGFloat(cos(ma)) * 120, y: c.y + CGFloat(sin(ma)) * 32), 4, Art.c(0xdddddd), glow: 6)
        }
    }

}
