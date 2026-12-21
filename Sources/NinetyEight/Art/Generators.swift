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

}
