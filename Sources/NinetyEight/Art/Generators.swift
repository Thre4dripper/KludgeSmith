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

    // MARK: Abstract

    static func plasma(_ d: (Double, Double, Double)) -> Draw {
        { ctx, t in
            let p = t * tau
            Art.pixels(ctx, step: 2) { x, y in
                var v = sin(x / 17 + p) + sin(y / 9 - p)
                v += sin((x + y) / 21 + p) + sin(sqrt((x - 160) * (x - 160) + (y - 86) * (y - 86)) / 11 - p)
                let u = v / 8 + 0.5
                return (0.5 + 0.5 * cos(tau * (u + d.0)), 0.5 + 0.5 * cos(tau * (u + d.1)), 0.5 + 0.5 * cos(tau * (u + d.2)))
            }
        }
    }

    static func tunnel(_ hueBase: Double, square: Bool) -> Draw {
        { ctx, t in
            Art.fill(ctx, Art.c(0x020208))
            let n = 16
            ctx.saveGState()
            for i in (0..<n).reversed() {
                let z = (Double(i) + t) / Double(n)
                let r = CGFloat(pow(z, 2.2)) * 230 + 2
                let col = Art.hsb(hueBase + Double(i) * 0.035, 0.85, 1, CGFloat(0.25 + 0.75 * z))
                ctx.setStrokeColor(col); ctx.setLineWidth(1 + CGFloat(z) * 4)
                ctx.setShadow(offset: .zero, blur: 6, color: col)
                let rect = CGRect(x: W / 2 - r, y: H / 2 - r * 0.62, width: 2 * r, height: 2 * r * 0.62)
                if square { ctx.stroke(rect) } else { ctx.strokeEllipse(in: rect) }
            }
            ctx.restoreGState()
        }
    }

    static func spiral(_ hue: Double) -> Draw {
        { ctx, t in
            Art.fill(ctx, Art.c(0x05030a))
            let c = CGPoint(x: W / 2, y: H / 2)
            for arm in 0..<6 {
                let path = CGMutablePath()
                for s in 0...120 {
                    let r = Double(s) * 1.6
                    let a = Double(arm) / 6 * tau + r * 0.045 + t * tau
                    let p = CGPoint(x: c.x + CGFloat(cos(a) * r), y: c.y + CGFloat(sin(a) * r * 0.8))
                    if s == 0 { path.move(to: p) } else { path.addLine(to: p) }
                }
                ctx.addPath(path)
                let col = Art.hsb(hue + Double(arm) * 0.05)
                ctx.setStrokeColor(col); ctx.setLineWidth(3)
                ctx.saveGState(); ctx.setShadow(offset: .zero, blur: 6, color: col); ctx.strokePath(); ctx.restoreGState()
            }
        }
    }

    static func orbit(_ hue: Double) -> Draw {
        { ctx, t in
            Art.fill(ctx, Art.c(0x040410))
            let c = CGPoint(x: W / 2, y: H / 2)
            Art.glowDot(ctx, c, 9, Art.hsb(hue, 0.5), glow: 18)
            for ring in 1...5 {
                let rx = CGFloat(ring) * 28, ry = CGFloat(ring) * 13
                ctx.setStrokeColor(Art.c(0xffffff, 0.06)); ctx.strokeEllipse(in: CGRect(x: c.x - rx, y: c.y - ry, width: 2 * rx, height: 2 * ry))
                let speed = Double(6 - ring)
                for k in 0..<ring {
                    for trail in 0..<8 {
                        let a = (t * speed - Double(trail) * 0.012) * tau + Double(k) / Double(ring) * tau
                        let col = Art.hsb(hue + Double(ring) * 0.08, 0.8, 1, CGFloat(1 - Double(trail) / 8))
                        Art.glowDot(ctx, CGPoint(x: c.x + rx * CGFloat(cos(a)), y: c.y + ry * CGFloat(sin(a))),
                                    CGFloat(3 - Double(trail) * 0.3), col, glow: trail == 0 ? 8 : 0)
                    }
                }
            }
        }
    }

    static func cube(_ color: UInt32, double: Bool) -> Draw {
        let v: [(Double, Double, Double)] = [(-1, -1, -1), (1, -1, -1), (1, 1, -1), (-1, 1, -1), (-1, -1, 1), (1, -1, 1), (1, 1, 1), (-1, 1, 1)]
        let edges = [(0, 1), (1, 2), (2, 3), (3, 0), (4, 5), (5, 6), (6, 7), (7, 4), (0, 4), (1, 5), (2, 6), (3, 7)]
        return { ctx, t in
            Art.vGradient(ctx, [Art.c(0x07071a), Art.c(0x000000)])
            func drawCube(_ size: Double, _ a: Double, _ b: Double, _ col: CGColor) {
                let pts = v.map { p -> CGPoint in
                    var (x, y, z) = (p.0 * size, p.1 * size, p.2 * size)
                    (x, z) = (x * cos(a) - z * sin(a), x * sin(a) + z * cos(a))
                    (y, z) = (y * cos(b) - z * sin(b), y * sin(b) + z * cos(b))
                    let k = 260 / (z + 260)
                    return CGPoint(x: W / 2 + CGFloat(x * k), y: H / 2 + CGFloat(y * k))
                }
                ctx.saveGState()
                ctx.setStrokeColor(col); ctx.setLineWidth(2)
                ctx.setShadow(offset: .zero, blur: 8, color: col)
                for (i, j) in edges { ctx.move(to: pts[i]); ctx.addLine(to: pts[j]) }
                ctx.strokePath()
                for p in pts { Art.glowDot(ctx, p, 2.5, col, glow: 6) }
                ctx.restoreGState()
            }
            drawCube(48, t * tau, t * tau * 2, Art.c(color))
            if double { drawCube(24, -t * tau * 2, t * tau, Art.c(0xffffff, 0.8)) }
        }
    }

    static func lava(_ a: UInt32, _ b: UInt32, bg: UInt32) -> Draw {
        let ca = Art.c(a).components!, cb = Art.c(b).components!, cg = Art.c(bg).components!
        return { ctx, t in
            let blobs = (0..<6).map { i -> (Double, Double, Double) in
                let k = Double(i % 3 + 1)
                return (160 + 120 * sin(t * tau * k + Double(i) * 1.7),
                        86 + 60 * sin(t * tau * Double((i + 1) % 2 + 1) + Double(i) * 2.3),
                        Double(22 + (i * 7) % 18))
            }
            Art.pixels(ctx, step: 2) { x, y in
                var f = 0.0
                for (bx, by, r) in blobs { f += r * r / ((x - bx) * (x - bx) + (y - by) * (y - by) + 1) }
                if f > 1 {
                    let m = min(1, (f - 1) * 0.8), h = y / 172
                    return (Double(ca[0]) * (1 - h) + Double(cb[0]) * h + m * 0.1,
                            Double(ca[1]) * (1 - h) + Double(cb[1]) * h + m * 0.1,
                            Double(ca[2]) * (1 - h) + Double(cb[2]) * h + m * 0.1)
                }
                let g = f * 0.35
                return (Double(cg[0]) + g * Double(ca[0]), Double(cg[1]) + g * Double(ca[1]), Double(cg[2]) + g * Double(ca[2]))
            }
        }
    }

    static func equalizer(_ hueA: Double, _ hueB: Double) -> Draw {
        var rng = SeededRandom(5)
        let params = (0..<24).map { _ in (Double(Int(rng.range(1, 4))), rng.next() * tau, Double(Int(rng.range(1, 3)))) }
        return { ctx, t in
            Art.fill(ctx, Art.c(0x050508))
            let bw: CGFloat = 10, gap: CGFloat = 3.2
            let total = CGFloat(params.count) * (bw + gap) - gap
            for (i, (k1, ph, k2)) in params.enumerated() {
                let h = 0.12 + 0.88 * abs(sin(t * tau * k1 + ph) * 0.7 + sin(t * tau * k2 + ph * 2) * 0.3)
                let segs = Int(h * 14)
                let x = (W - total) / 2 + CGFloat(i) * (bw + gap)
                for s in 0..<segs {
                    let f = Double(s) / 14
                    let col = Art.hsb(hueA + (hueB - hueA) * f, 0.85, 1)
                    ctx.setFillColor(col)
                    ctx.fill(CGRect(x: x, y: H - 14 - CGFloat(s) * 10, width: bw, height: 7))
                }
                ctx.setFillColor(Art.c(0xffffff, 0.9))
                ctx.fill(CGRect(x: x, y: H - 14 - CGFloat(segs + 1) * 10 + 4, width: bw, height: 2))
            }
        }
    }

    static func oscilloscope(_ color: UInt32) -> Draw {
        { ctx, t in
            Art.fill(ctx, Art.c(0x020a06))
            ctx.setStrokeColor(Art.c(color, 0.12)); ctx.setLineWidth(1)
            for x in stride(from: 0, through: W, by: 32) { ctx.move(to: CGPoint(x: x, y: 0)); ctx.addLine(to: CGPoint(x: x, y: H)) }
            for y in stride(from: 6, through: H, by: 32) { ctx.move(to: CGPoint(x: 0, y: y)); ctx.addLine(to: CGPoint(x: W, y: y)) }
            ctx.strokePath()
            for (k, a) in [(1.0, 1.0), (2.0, 0.5)] {
                let path = CGMutablePath()
                for xi in 0...320 {
                    let x = Double(xi)
                    let y = 86 + 40 * a * sin(x / 22 * k + t * tau * k) * sin(x / 160 + t * tau) + 8 * sin(x / 5 - t * tau * 3)
                    if xi == 0 { path.move(to: CGPoint(x: x, y: y)) } else { path.addLine(to: CGPoint(x: x, y: y)) }
                }
                ctx.saveGState(); ctx.addPath(path)
                ctx.setStrokeColor(Art.c(color, CGFloat(a))); ctx.setLineWidth(2)
                ctx.setShadow(offset: .zero, blur: 8, color: Art.c(color)); ctx.strokePath(); ctx.restoreGState()
            }
            Art.scanlines(ctx, alpha: 0.12)
        }
    }

    static func gradientBreath(_ a: UInt32, _ b: UInt32, _ c: UInt32) -> Draw {
        { ctx, t in
            let ang = t * tau
            let g = CGGradient(colorsSpace: Art.space, colors: [Art.c(a), Art.c(b), Art.c(c)] as CFArray, locations: [0, 0.5, 1])!
            let r: CGFloat = 200
            ctx.drawLinearGradient(g, start: CGPoint(x: W / 2 - r * CGFloat(cos(ang)), y: H / 2 - r * CGFloat(sin(ang))),
                                   end: CGPoint(x: W / 2 + r * CGFloat(cos(ang)), y: H / 2 + r * CGFloat(sin(ang))), options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
            Art.radialGlow(ctx, CGPoint(x: W / 2 + 60 * CGFloat(sin(ang)), y: H / 2), 120, CGColor(gray: 1, alpha: 0.12))
        }
    }

    static func dots(_ dark: Bool) -> Draw {
        { ctx, t in
            Art.fill(ctx, dark ? Art.c(0x0b0b10) : Art.c(0xf4f2ee))
            for i in 0..<3 {
                let y = H / 2 - CGFloat(max(0, sin((t - Double(i) * 0.12) * tau))) * 22
                Art.glowDot(ctx, CGPoint(x: W / 2 + CGFloat(i - 1) * 30, y: y), 9,
                            dark ? Art.hsb(0.72 + Double(i) * 0.06) : Art.c(0x1d1d24), glow: dark ? 10 : 0)
            }
        }
    }

    // MARK: Nature & weather

    static func aurora(_ hues: [Double]) -> Draw {
        var rng = SeededRandom(33)
        let stars = (0..<60).map { _ in (rng.range(0, 320), rng.range(0, 110), rng.next()) }
        return { ctx, t in
            Art.vGradient(ctx, [Art.c(0x020514), Art.c(0x061a2a)])
            for (x, y, ph) in stars {
                Art.glowDot(ctx, CGPoint(x: x, y: y), 0.8, Art.c(0xffffff, CGFloat(0.3 + 0.7 * abs(sin((t + ph) * tau)))))
            }
            ctx.saveGState(); ctx.setBlendMode(.screen)
            for (i, h) in hues.enumerated() {
                let base = 60 + Double(i) * 16
                let path = CGMutablePath()
                path.move(to: CGPoint(x: 0, y: H))
                for xi in stride(from: 0, through: 320, by: 4) {
                    let x = Double(xi)
                    let y = base + 18 * sin(x / 45 + t * tau + Double(i)) + 9 * sin(x / 19 - t * tau * 2)
                    path.addLine(to: CGPoint(x: x, y: y))
                }
                path.addLine(to: CGPoint(x: W, y: H)); path.closeSubpath()
                ctx.saveGState(); ctx.addPath(path); ctx.clip()
                Art.vGradient(ctx, [Art.hsb(h, 0.8, 1, 0.55), Art.hsb(h, 0.8, 1, 0)], from: CGFloat(base - 20), to: CGFloat(base + 70))
                ctx.restoreGState()
            }
            ctx.restoreGState()
            ctx.setFillColor(Art.c(0x01040a))
            let hills = CGMutablePath(); hills.move(to: CGPoint(x: 0, y: H))
            for xi in stride(from: 0, through: 320, by: 8) { hills.addLine(to: CGPoint(x: Double(xi), y: 150 + 10 * sin(Double(xi) / 30))) }
            hills.addLine(to: CGPoint(x: W, y: H)); ctx.addPath(hills); ctx.fillPath()
        }
    }

    static func ocean(sky: [UInt32], sea: [UInt32], sun: UInt32) -> Draw {
        { ctx, t in
            Art.vGradient(ctx, sky.map { Art.c($0) }, from: 0, to: 100)
            Art.radialGlow(ctx, CGPoint(x: 230, y: 78), 70, Art.c(sun, 0.5))
            Art.glowDot(ctx, CGPoint(x: 230, y: 78), 20, Art.c(sun), glow: 20)
            for (i, col) in sea.enumerated() {
                let base = 92 + Double(i) * 18
                let path = CGMutablePath(); path.move(to: CGPoint(x: 0, y: H))
                for xi in stride(from: 0, through: 320, by: 4) {
                    let x = Double(xi)
                    path.addLine(to: CGPoint(x: x, y: base + 5 * sin(x / (28 + Double(i) * 6) + t * tau * Double(i + 1) * (i % 2 == 0 ? 1 : -1))))
                }
                path.addLine(to: CGPoint(x: W, y: H)); path.closeSubpath()
                ctx.addPath(path); ctx.setFillColor(Art.c(col)); ctx.fillPath()
            }
        }
    }

    static func fire(blue: Bool) -> Draw {
        { ctx, t in
            let p = t * tau
            Art.pixels(ctx, step: 2) { x, y in
                let h = 1 - y / 172
                var v = sin(x / 9 + sin(y / 13 + p * 2) * 2 + p) * 0.5 + sin(x / 23 - p) * 0.3 + sin((x + y) / 17 + p * 3) * 0.2
                v = (v + 1) / 2
                let i = max(0, min(1, (1 - h * 1.25) * 1.2 + (v - 0.5) * 0.9 - 0.25))
                if blue { return (i * i * 0.6, i * 0.7 + i * i * 0.2, 0.25 + i) }
                return (min(1, i * 1.6), i * i * 1.1, i * i * i * 0.8)
            }
        }
    }

    static func snow(text: String?, bg: [UInt32]) -> Draw {
        var rng = SeededRandom(41)
        let flakes = (0..<110).map { _ in (rng.range(0, 320), rng.next(), Double(Int(rng.range(1, 3))), rng.range(0.6, 2.4), rng.next()) }
        return { ctx, t in
            Art.vGradient(ctx, bg.map { Art.c($0) })
            ctx.setFillColor(Art.c(0xe8f0ff, 0.9))
            ctx.fillEllipse(in: CGRect(x: -40, y: 150, width: 220, height: 60))
            ctx.fillEllipse(in: CGRect(x: 140, y: 156, width: 240, height: 60))
            if let text {
                Art.text(ctx, text, size: 30, color: Art.c(0xffffff), at: CGPoint(x: W / 2, y: H / 2 - 6), glow: Art.c(0x9fd3ff), glowRadius: 12)
            }
            for (x, y0, speed, r, ph) in flakes {
                let y = ((y0 + t * speed).truncatingRemainder(dividingBy: 1)) * 190 - 10
                let xx = x + 8 * sin((t + ph) * tau)
                Art.glowDot(ctx, CGPoint(x: xx, y: y), CGFloat(r), Art.c(0xffffff, 0.9), glow: 3)
            }
        }
    }

    static func rain(text: String?, lightning: Bool) -> Draw {
        var rng = SeededRandom(51)
        let drops = (0..<150).map { _ in (rng.range(0, 360), rng.next(), Double(Int(rng.range(2, 4))), rng.range(8, 18)) }
        let beads = (0..<40).map { _ in (rng.range(0, 320), rng.range(0, 172), rng.range(1, 3.5)) }
        return { ctx, t in
            Art.vGradient(ctx, [Art.c(0x0c1420), Art.c(0x1b2838)])
            if lightning, t > 0.48, t < 0.56 {
                Art.fill(ctx, Art.c(0xdde6ff, 0.55))
                ctx.setStrokeColor(Art.c(0xffffff)); ctx.setLineWidth(2)
                ctx.move(to: CGPoint(x: 210, y: 0)); ctx.addLine(to: CGPoint(x: 196, y: 40)); ctx.addLine(to: CGPoint(x: 214, y: 46))
                ctx.addLine(to: CGPoint(x: 190, y: 100)); ctx.strokePath()
            }
            if let text {
                Art.text(ctx, text, size: 34, color: Art.c(0xfff1d6), at: CGPoint(x: W / 2, y: H / 2), glow: Art.c(0xffb347), glowRadius: 14)
            }
            ctx.setLineCap(.round)
            for (x, y0, speed, len) in drops {
                let y = ((y0 + t * speed).truncatingRemainder(dividingBy: 1)) * 200 - 20
                ctx.setStrokeColor(Art.c(0xaecbff, 0.45)); ctx.setLineWidth(1)
                ctx.move(to: CGPoint(x: x - y * 0.2, y: y)); ctx.addLine(to: CGPoint(x: x - y * 0.2 - len * 0.2, y: y - len)); ctx.strokePath()
            }
            for (x, y, r) in beads { Art.glowDot(ctx, CGPoint(x: x, y: y), CGFloat(r), Art.c(0xcfe0ff, 0.35)) }
        }
    }

    static func fireworks(text: String?) -> Draw {
        var rng = SeededRandom(61)
        let bursts = (0..<6).map { _ in (rng.range(50, 270), rng.range(30, 90), rng.next(), rng.next()) }
        return { ctx, t in
            Art.vGradient(ctx, [Art.c(0x02010a), Art.c(0x120a2a)])
            for (bx, by, start, hue) in bursts {
                var age = t - start; if age < 0 { age += 1 }
                guard age < 0.6 else { continue }
                let f = age / 0.6
                for k in 0..<36 {
                    let a = Double(k) / 36 * tau
                    let r = 60 * (1 - pow(1 - f, 2))
                    let p = CGPoint(x: bx + cos(a) * r, y: by + sin(a) * r + f * f * 28)
                    Art.glowDot(ctx, p, CGFloat(1.8 * (1 - f) + 0.6), Art.hsb(hue + Double(k % 3) * 0.04, 0.8, 1, CGFloat(1 - f)), glow: 6)
                }
            }
            if let text {
                Art.text(ctx, text, size: 30, color: Art.c(0xffffff), at: CGPoint(x: W / 2, y: 140), glow: Art.c(0xffd36e), glowRadius: 12)
            }
        }
    }

    static func sakura() -> Draw {
        var rng = SeededRandom(71)
        let petals = (0..<60).map { _ in (rng.range(-20, 340), rng.next(), Double(Int(rng.range(1, 3))), rng.next(), rng.range(3, 6)) }
        return { ctx, t in
            Art.vGradient(ctx, [Art.c(0xffe3ee), Art.c(0xfbd1e1), Art.c(0xc9b6ff)])
            Art.text(ctx, "春", size: 70, weight: .bold, design: .serif, color: Art.c(0xffffff, 0.55), at: CGPoint(x: W / 2, y: H / 2))
            for (x, y0, speed, ph, s) in petals {
                let y = ((y0 + t * speed).truncatingRemainder(dividingBy: 1)) * 200 - 14
                let xx = x + 14 * sin((t * 2 + ph) * tau) - y * 0.15
                ctx.saveGState()
                ctx.translateBy(x: xx, y: y); ctx.rotate(by: CGFloat((t + ph) * tau))
                ctx.setFillColor(Art.c(0xff8fb3, 0.9))
                ctx.fillEllipse(in: CGRect(x: -s, y: -s / 2, width: s * 2, height: s))
                ctx.restoreGState()
            }
        }
    }

    // MARK: Seasonal

    static func bats() -> Draw {
        var rng = SeededRandom(81)
        let bats = (0..<9).map { _ in (rng.next(), rng.range(20, 120), Double(Int(rng.range(1, 3))), rng.next()) }
        return { ctx, t in
            Art.vGradient(ctx, [Art.c(0x1a0b2e), Art.c(0x3b1559), Art.c(0xff7a18)])
            Art.radialGlow(ctx, CGPoint(x: 240, y: 52), 70, Art.c(0xffd27a, 0.5))
            Art.glowDot(ctx, CGPoint(x: 240, y: 52), 30, Art.c(0xffe2a1), glow: 20)
            Art.text(ctx, "BOO!", size: 34, color: Art.c(0xff8a1f), at: CGPoint(x: 90, y: 140), glow: Art.c(0xff5a00), glowRadius: 12)
            for (x0, y, speed, ph) in bats {
                let x = ((x0 + t * speed).truncatingRemainder(dividingBy: 1)) * 380 - 30
                let flap = CGFloat(sin((t * 8 + ph) * tau)) * 6
                ctx.setFillColor(Art.c(0x0a0410))
                let p = CGMutablePath()
                p.move(to: CGPoint(x: x, y: y))
                p.addQuadCurve(to: CGPoint(x: x - 14, y: y - flap), control: CGPoint(x: x - 7, y: y - 8))
                p.addQuadCurve(to: CGPoint(x: x, y: y + 3), control: CGPoint(x: x - 8, y: y + 2))
                p.addQuadCurve(to: CGPoint(x: x + 14, y: y - flap), control: CGPoint(x: x + 8, y: y + 2))
                p.addQuadCurve(to: CGPoint(x: x, y: y), control: CGPoint(x: x + 7, y: y - 8))
                ctx.addPath(p); ctx.fillPath()
            }
        }
    }

    static func floatingHearts(_ text: String) -> Draw {
        var rng = SeededRandom(91)
        let hearts = (0..<22).map { _ in (rng.range(0, 320), rng.next(), rng.range(5, 13), rng.next()) }
        func heart(_ ctx: CGContext, _ c: CGPoint, _ s: CGFloat, _ col: CGColor) {
            let p = CGMutablePath()
            p.move(to: CGPoint(x: c.x, y: c.y + s * 0.9))
            p.addCurve(to: CGPoint(x: c.x - s, y: c.y - s * 0.2), control1: CGPoint(x: c.x - s * 0.2, y: c.y + s * 0.5), control2: CGPoint(x: c.x - s, y: c.y + s * 0.3))
            p.addArc(center: CGPoint(x: c.x - s * 0.5, y: c.y - s * 0.25), radius: s * 0.5, startAngle: .pi, endAngle: 0, clockwise: false)
            p.addArc(center: CGPoint(x: c.x + s * 0.5, y: c.y - s * 0.25), radius: s * 0.5, startAngle: .pi, endAngle: 0, clockwise: false)
            p.addCurve(to: CGPoint(x: c.x, y: c.y + s * 0.9), control1: CGPoint(x: c.x + s, y: c.y + s * 0.3), control2: CGPoint(x: c.x + s * 0.2, y: c.y + s * 0.5))
            ctx.addPath(p); ctx.setFillColor(col); ctx.fillPath()
        }
        return { ctx, t in
            Art.vGradient(ctx, [Art.c(0x3a0a2a), Art.c(0x8a1550)])
            for (x, y0, s, ph) in hearts {
                let y = 190 - ((y0 + t).truncatingRemainder(dividingBy: 1)) * 210
                heart(ctx, CGPoint(x: x + 6 * sin((t + ph) * tau * 2), y: y), CGFloat(s), Art.c(0xff4d8d, 0.75))
            }
            let beat = 1 + 0.08 * CGFloat(max(0, sin(t * tau * 2)))
            heart(ctx, CGPoint(x: W / 2, y: 66), 30 * beat, Art.c(0xff2d6f))
            Art.text(ctx, text, size: 24, color: Art.c(0xffffff), at: CGPoint(x: W / 2, y: 138), glow: Art.c(0xff4d8d), glowRadius: 10)
        }
    }

    static func lanterns(_ text: String?, warm: UInt32) -> Draw {
        var rng = SeededRandom(101)
        let items = (0..<16).map { _ in (rng.range(10, 310), rng.next(), rng.range(0.6, 1.2), rng.next()) }
        return { ctx, t in
            Art.vGradient(ctx, [Art.c(0x0a0620), Art.c(0x241246), Art.c(0x4a1f3a)])
            for (x, y0, s, ph) in items {
                let y = 190 - ((y0 + t).truncatingRemainder(dividingBy: 1)) * 220
                let xx = x + 5 * sin((t + ph) * tau)
                let w = 12 * s, h = 16 * s
                Art.radialGlow(ctx, CGPoint(x: xx, y: y), 22 * s, Art.c(warm, 0.45))
                ctx.setFillColor(Art.c(warm))
                ctx.addPath(CGPath(roundedRect: CGRect(x: xx - w / 2, y: y - h / 2, width: w, height: h), cornerWidth: 4, cornerHeight: 4, transform: nil))
                ctx.fillPath()
                ctx.setFillColor(Art.c(0xfff2c4, 0.8)); ctx.fill(CGRect(x: xx - w / 4, y: y - h / 4, width: w / 2, height: h / 2))
            }
            if let text { Art.text(ctx, text, size: 28, color: Art.c(0xfff0c2), at: CGPoint(x: W / 2, y: 140), glow: Art.c(warm), glowRadius: 12) }
        }
    }

    static func crescent(_ text: String?) -> Draw {
        var rng = SeededRandom(111)
        let stars = (0..<80).map { _ in (rng.range(0, 320), rng.range(0, 172), rng.next(), rng.range(0.6, 1.8)) }
        return { ctx, t in
            Art.vGradient(ctx, [Art.c(0x030a1f), Art.c(0x0d2a4a)])
            for (x, y, ph, r) in stars {
                Art.glowDot(ctx, CGPoint(x: x, y: y), CGFloat(r), Art.c(0xfff4d0, CGFloat(0.3 + 0.7 * abs(sin((t + ph) * tau)))), glow: 4)
            }
            let c = CGPoint(x: W / 2, y: 64)
            Art.radialGlow(ctx, c, 80, Art.c(0xffe08a, 0.35))
            ctx.saveGState()
            let path = CGMutablePath()
            path.addEllipse(in: CGRect(x: c.x - 34, y: c.y - 34, width: 68, height: 68))
            path.addEllipse(in: CGRect(x: c.x - 18, y: c.y - 42, width: 68, height: 68))
            ctx.addPath(path); ctx.setFillColor(Art.c(0xffe08a)); ctx.fillPath(using: .evenOdd)
            ctx.restoreGState()
            if let text { Art.text(ctx, text, size: 26, design: .serif, color: Art.c(0xfff0c2), at: CGPoint(x: W / 2, y: 140), glow: Art.c(0xffc34d), glowRadius: 10) }
        }
    }

    // MARK: Cyber

    static func radar(_ color: UInt32) -> Draw {
        var rng = SeededRandom(121)
        let blips = (0..<7).map { _ in (rng.next() * tau, rng.range(20, 70)) }
        return { ctx, t in
            Art.fill(ctx, Art.c(0x010804))
            let c = CGPoint(x: W / 2, y: H / 2), R: CGFloat = 78
            ctx.setStrokeColor(Art.c(color, 0.3)); ctx.setLineWidth(1)
            for k in 1...4 { let r = R * CGFloat(k) / 4; ctx.strokeEllipse(in: CGRect(x: c.x - r, y: c.y - r, width: 2 * r, height: 2 * r)) }
            ctx.move(to: CGPoint(x: c.x - R, y: c.y)); ctx.addLine(to: CGPoint(x: c.x + R, y: c.y))
            ctx.move(to: CGPoint(x: c.x, y: c.y - R)); ctx.addLine(to: CGPoint(x: c.x, y: c.y + R)); ctx.strokePath()
            let a = t * tau
            for k in 0..<30 {
                let a0 = a - Double(k) * 0.03
                ctx.move(to: c); ctx.addArc(center: c, radius: R, startAngle: CGFloat(a0 - 0.03), endAngle: CGFloat(a0), clockwise: false)
                ctx.closePath(); ctx.setFillColor(Art.c(color, CGFloat(0.5 * (1 - Double(k) / 30)))); ctx.fillPath()
            }
            for (ba, br) in blips {
                var d = (a - ba).truncatingRemainder(dividingBy: tau); if d < 0 { d += tau }
                let alpha = max(0, 1 - d / 2.5)
                if alpha > 0 { Art.glowDot(ctx, CGPoint(x: c.x + CGFloat(cos(ba) * br), y: c.y + CGFloat(sin(ba) * br)), 3, Art.c(color, CGFloat(alpha)), glow: 8) }
            }
            Art.text(ctx, "SCANNING", size: 11, weight: .bold, design: .mono, color: Art.c(color), at: CGPoint(x: 12, y: 16), align: .left)
            Art.scanlines(ctx, alpha: 0.12)
        }
    }

    static func hexPulse(_ hue: Double) -> Draw {
        { ctx, t in
            Art.fill(ctx, Art.c(0x04040c))
            let r: CGFloat = 13, w = r * sqrt(3)
            var row = 0
            var y: CGFloat = 0
            while y < H + r {
                var x: CGFloat = row % 2 == 0 ? 0 : w / 2
                while x < W + w {
                    let d = hypot(Double(x - W / 2), Double(y - H / 2)) / 180
                    let v = pow(max(0, sin((d - t) * tau * 2)), 3)
                    let p = CGMutablePath()
                    for k in 0..<6 {
                        let a = Double(k) / 6 * tau + .pi / 6
                        let pt = CGPoint(x: x + (r - 2) * CGFloat(cos(a)), y: y + (r - 2) * CGFloat(sin(a)))
                        if k == 0 { p.move(to: pt) } else { p.addLine(to: pt) }
                    }
                    p.closeSubpath()
                    ctx.addPath(p); ctx.setFillColor(Art.hsb(hue + d * 0.2, 0.8, 1, CGFloat(0.06 + 0.7 * v))); ctx.fillPath()
                    x += w
                }
                y += r * 1.5; row += 1
            }
        }
    }

    static func circuit(_ color: UInt32) -> Draw {
        var rng = SeededRandom(131)
        let paths: [[CGPoint]] = (0..<14).map { _ in
            var p = CGPoint(x: rng.range(0, 320).rounded() - Double(Int(rng.range(0, 320)) % 16), y: (rng.range(0, 172) / 16).rounded() * 16)
            var pts = [p]
            for _ in 0..<6 {
                if rng.next() < 0.5 { p.x += CGFloat(Int(rng.range(-4, 5))) * 16 } else { p.y += CGFloat(Int(rng.range(-3, 4))) * 16 }
                pts.append(p)
            }
            return pts
        }
        let offsets = (0..<14).map { _ in rng.next() }
        return { ctx, t in
            Art.fill(ctx, Art.c(0x03080a))
            ctx.setStrokeColor(Art.c(color, 0.25)); ctx.setLineWidth(1.5)
            for pts in paths { ctx.addLines(between: pts); ctx.strokePath(); for p in [pts.first!, pts.last!] { Art.glowDot(ctx, p, 2.5, Art.c(color, 0.5)) } }
            for (i, pts) in paths.enumerated() {
                var lens = [CGFloat](); var total: CGFloat = 0
                for k in 1..<pts.count { let l = hypot(pts[k].x - pts[k - 1].x, pts[k].y - pts[k - 1].y); lens.append(l); total += l }
                guard total > 0 else { continue }
                var d = CGFloat((t + offsets[i]).truncatingRemainder(dividingBy: 1)) * total
                for k in 1..<pts.count {
                    if d <= lens[k - 1] {
                        let f = lens[k - 1] == 0 ? 0 : d / lens[k - 1]
                        let p = CGPoint(x: pts[k - 1].x + (pts[k].x - pts[k - 1].x) * f, y: pts[k - 1].y + (pts[k].y - pts[k - 1].y) * f)
                        Art.glowDot(ctx, p, 2.5, Art.c(color), glow: 10)
                        break
                    }
                    d -= lens[k - 1]
                }
            }
        }
    }

    static func digitalRain(_ color: UInt32) -> Draw {
        var rng = SeededRandom(11)
        let cols = 30
        let glyphs = Array("ｱｲｳｴｵｶｷｸｹｺｻｼｽｾｿﾀﾁﾂﾃﾄﾅﾆﾇﾈﾉ0123456789")
        let speeds = (0..<cols).map { _ in Double(Int(rng.range(1, 3))) }
        let offsets = (0..<cols).map { _ in rng.next() }
        let lengths = (0..<cols).map { _ in Int(rng.range(6, 15)) }
        let chars = (0..<cols).map { _ in (0..<20).map { _ in glyphs[Int(rng.next() * Double(glyphs.count)) % glyphs.count] } }
        return { ctx, t in
            Art.fill(ctx, Art.c(0x000300))
            let colW = W / CGFloat(cols), rowH: CGFloat = 11.5
            let rows = Int(H / rowH) + 1
            let span = Double(rows + 16)
            for c in 0..<cols {
                let head = Int(((offsets[c] + t * speeds[c]).truncatingRemainder(dividingBy: 1)) * span) - 8
                for k in 0..<lengths[c] {
                    let row = head - k
                    guard row >= 0, row < rows else { continue }
                    let a = k == 0 ? 1 : max(0.1, 1 - Double(k) / Double(lengths[c]))
                    Art.text(ctx, String(chars[c][(row + c) % 20]), size: 10, weight: .bold, design: .mono, color: k == 0 ? Art.c(0xeaffea) : Art.c(color, CGFloat(a)), at: CGPoint(x: CGFloat(c) * colW + colW / 2, y: CGFloat(row) * rowH + rowH / 2), glow: k == 0 ? Art.c(color) : nil, glowRadius: 6, maxWidth: 40)
                }
            }
        }
    }

    static func glitch(_ text: String) -> Draw {
        { ctx, t in
            Art.fill(ctx, Art.c(0x07070b))
            let frame = UInt64(t * 1000)
            var rng = SeededRandom(frame)
            let hard = rng.next() < 0.35
            let dx = CGFloat(hard ? rng.range(3, 8) : 2)
            ctx.saveGState(); ctx.setBlendMode(.screen)
            Art.text(ctx, text, size: 38, design: .mono, color: Art.c(0xff0040), at: CGPoint(x: W / 2 - dx, y: H / 2))
            Art.text(ctx, text, size: 38, design: .mono, color: Art.c(0x00e5ff), at: CGPoint(x: W / 2 + dx, y: H / 2))
            Art.text(ctx, text, size: 38, design: .mono, color: Art.c(0xeeeeee), at: CGPoint(x: W / 2, y: H / 2))
            ctx.restoreGState()
            if hard, let img = ctx.makeImage() {
                for _ in 0..<5 {
                    let y = CGFloat(rng.range(0, 160)), h = CGFloat(rng.range(3, 14)), off = CGFloat(rng.range(-24, 24))
                    ctx.saveGState()
                    ctx.clip(to: CGRect(x: 0, y: y, width: W, height: h))
                    ctx.translateBy(x: off, y: H); ctx.scaleBy(x: 1, y: -1)
                    ctx.draw(img, in: CGRect(x: 0, y: 0, width: W, height: H))
                    ctx.restoreGState()
                }
            }
            for _ in 0..<40 { ctx.setFillColor(CGColor(gray: rng.next(), alpha: 0.25)); ctx.fill(CGRect(x: rng.range(0, 320), y: rng.range(0, 172), width: rng.range(2, 30), height: 1)) }
            Art.scanlines(ctx, alpha: 0.15)
        }
    }

    // MARK: Gaming & text

    enum TextStyle { case neon, arcade, chrome, kinetic }

    static func banner(_ text: String, style: TextStyle, hue: Double, sub: String? = nil) -> Draw {
        { ctx, t in
            switch style {
            case .neon:
                Art.vGradient(ctx, [Art.c(0x0a0614), Art.c(0x160a24)])
                ctx.setStrokeColor(Art.hsb(hue, 0.7, 0.5, 0.25)); ctx.setLineWidth(1)
                for x in stride(from: 0, through: W, by: 20) { ctx.move(to: CGPoint(x: x, y: 0)); ctx.addLine(to: CGPoint(x: x, y: H)) }
                for y in stride(from: 0, through: H, by: 20) { ctx.move(to: CGPoint(x: 0, y: y)); ctx.addLine(to: CGPoint(x: W, y: y)) }
                ctx.strokePath()
                let flicker = (Int(t * 20) == 7 || Int(t * 20) == 9) ? 0.35 : 1.0
                let col = Art.hsb(hue, 0.75, 1, CGFloat(flicker))
                Art.text(ctx, text, size: 52, color: col, at: CGPoint(x: W / 2, y: H / 2 - (sub == nil ? 0 : 10)), glow: Art.hsb(hue), glowRadius: 18)
                Art.text(ctx, text, size: 52, color: Art.c(0xffffff, CGFloat(0.55 * flicker)), at: CGPoint(x: W / 2, y: H / 2 - (sub == nil ? 0 : 10)))
                if let sub { Art.text(ctx, sub, size: 14, weight: .bold, color: Art.hsb(hue + 0.5, 0.6, 1), at: CGPoint(x: W / 2, y: 136), glow: Art.hsb(hue + 0.5), glowRadius: 8, kern: 3) }
            case .arcade:
                Art.fill(ctx, Art.c(0x000000))
                var rng = SeededRandom(3)
                for _ in 0..<50 { Art.glowDot(ctx, CGPoint(x: rng.range(0, 320), y: rng.range(0, 172)), 0.8, Art.c(0xffffff, 0.5)) }
                let show = Int(t * 4) % 4 != 3 || sub != nil   // blink: hidden one beat in four
                if show {
                    Art.text(ctx, text, size: 40, weight: .black, design: .mono, color: Art.c(0x7a0010), at: CGPoint(x: W / 2 + 3, y: H / 2 + 3 - (sub == nil ? 0 : 12)))
                    Art.text(ctx, text, size: 40, weight: .black, design: .mono, color: Art.hsb(hue, 0.9, 1), at: CGPoint(x: W / 2, y: H / 2 - (sub == nil ? 0 : 12)))
                }
                if let sub, Int(t * 4) % 2 == 0 {
                    Art.text(ctx, sub, size: 14, weight: .bold, design: .mono, color: Art.c(0xffffff), at: CGPoint(x: W / 2, y: 132), kern: 2)
                }
                Art.scanlines(ctx, alpha: 0.25)
            case .chrome:
                Art.vGradient(ctx, [Art.c(0x101018), Art.c(0x2a2a3a)])
                let sweep = CGFloat(t) * (W + 200) - 100
                Art.text(ctx, text, size: 50, weight: .black, color: Art.c(0xd8dce6), at: CGPoint(x: W / 2, y: H / 2), glow: Art.hsb(hue, 0.6, 1, 0.6), glowRadius: 10)
                ctx.saveGState(); ctx.setBlendMode(.overlay)
                let g = CGGradient(colorsSpace: Art.space, colors: [CGColor(gray: 1, alpha: 0), CGColor(gray: 1, alpha: 0.9), CGColor(gray: 1, alpha: 0)] as CFArray, locations: [0, 0.5, 1])!
                ctx.drawLinearGradient(g, start: CGPoint(x: sweep - 40, y: 0), end: CGPoint(x: sweep + 40, y: 20), options: [])
                ctx.restoreGState()
                if let sub { Art.text(ctx, sub, size: 13, weight: .semibold, color: Art.c(0xffffff, 0.7), at: CGPoint(x: W / 2, y: 140), kern: 4) }
            case .kinetic:
                let bgA = Art.hsb(hue, 0.6, 0.25), bgB = Art.hsb(hue + 0.15, 0.6, 0.12)
                Art.vGradient(ctx, [bgA, bgB])
                let chars = Array(text)
                let size: CGFloat = chars.count > 8 ? 34 : 48
                let f = Art.font(size, .heavy, .rounded)
                let widths = chars.map { CTLineGetTypographicBounds(CTLineCreateWithAttributedString(NSAttributedString(string: String($0), attributes: [.font: f])), nil, nil, nil) }
                let total = widths.reduce(0, +)
                var x = (W - CGFloat(total)) / 2
                for (i, ch) in chars.enumerated() {
                    let lift = CGFloat(max(0, sin((t - Double(i) * 0.06) * tau))) * 14
                    Art.text(ctx, String(ch), size: size, color: Art.hsb(hue + Double(i) * 0.04, 0.55, 1), at: CGPoint(x: x + CGFloat(widths[i]) / 2, y: H / 2 - lift), glow: Art.hsb(hue, 0.8, 1, 0.6), glowRadius: 8, maxWidth: 200)
                    x += CGFloat(widths[i])
                }
                if let sub { Art.text(ctx, sub, size: 13, weight: .semibold, color: Art.c(0xffffff, 0.75), at: CGPoint(x: W / 2, y: 140), kern: 3) }
            }
        }
    }

    static let heartRows = [".RR.RR.", "RRRRRRR", "RRRRRRR", ".RRRRR.", "..RRR..", "...R..."]

    static func hearts() -> Draw {
        { ctx, t in
            Art.fill(ctx, Art.c(0x0a0a0a))
            let full = 5 - Int(t * 6) % 6
            Art.text(ctx, "HP", size: 18, weight: .black, design: .mono, color: Art.c(0xffffff), at: CGPoint(x: W / 2, y: 44))
            for i in 0..<5 {
                let on = i < full
                let blink = full <= 1 && Int(t * 12) % 2 == 0
                Art.sprite(ctx, heartRows, ["R": on ? (blink ? Art.c(0xffffff) : Art.c(0xff2a4a)) : Art.c(0x3a3a3a)],
                           at: CGPoint(x: 52 + CGFloat(i) * 46, y: 72), px: 5)
            }
            Art.text(ctx, full == 0 ? "RESPAWNING…" : "", size: 14, weight: .bold, design: .mono, color: Art.c(0xffd23f), at: CGPoint(x: W / 2, y: 136))
            Art.scanlines(ctx, alpha: 0.2)
        }
    }

    static func progress(_ label: String, hue: Double) -> Draw {
        { ctx, t in
            Art.vGradient(ctx, [Art.c(0x0b0b14), Art.c(0x14142a)])
            Art.text(ctx, label, size: 22, weight: .black, color: Art.c(0xffffff), at: CGPoint(x: W / 2, y: 52), kern: 2)
            let bar = CGRect(x: 30, y: 82, width: W - 60, height: 22)
            ctx.addPath(CGPath(roundedRect: bar, cornerWidth: 11, cornerHeight: 11, transform: nil))
            ctx.setFillColor(Art.c(0xffffff, 0.08)); ctx.fillPath()
            let f = min(1, t * 1.15)
            let fill = CGRect(x: bar.minX + 3, y: bar.minY + 3, width: (bar.width - 6) * CGFloat(f), height: bar.height - 6)
            ctx.saveGState()
            ctx.addPath(CGPath(roundedRect: fill, cornerWidth: 8, cornerHeight: 8, transform: nil)); ctx.clip()
            Art.hGradient(ctx, [Art.hsb(hue), Art.hsb(hue + 0.15)])
            ctx.setFillColor(CGColor(gray: 1, alpha: 0.18))
            for k in stride(from: -40, to: 360, by: 16) {
                let x = CGFloat(k) + CGFloat(t * 64).truncatingRemainder(dividingBy: 16)
                let p = CGMutablePath(); p.move(to: CGPoint(x: x, y: bar.maxY)); p.addLine(to: CGPoint(x: x + 8, y: bar.maxY))
                p.addLine(to: CGPoint(x: x + 22, y: bar.minY)); p.addLine(to: CGPoint(x: x + 14, y: bar.minY)); ctx.addPath(p); ctx.fillPath()
            }
            ctx.restoreGState()
            Art.text(ctx, "\(Int(f * 100))%", size: 16, weight: .bold, design: .mono, color: Art.hsb(hue, 0.4, 1), at: CGPoint(x: W / 2, y: 130))
        }
    }

    static func crosshair(_ color: UInt32) -> Draw {
        { ctx, t in
            Art.vGradient(ctx, [Art.c(0x0d0f12), Art.c(0x1b1f26)])
            let c = CGPoint(x: W / 2, y: H / 2)
            let gap = 8 + 6 * CGFloat(abs(sin(t * tau)))
            ctx.saveGState()
            ctx.setStrokeColor(Art.c(color)); ctx.setLineWidth(3); ctx.setShadow(offset: .zero, blur: 8, color: Art.c(color))
            for (dx, dy) in [(1, 0), (-1, 0), (0, 1), (0, -1)] {
                ctx.move(to: CGPoint(x: c.x + CGFloat(dx) * gap, y: c.y + CGFloat(dy) * gap))
                ctx.addLine(to: CGPoint(x: c.x + CGFloat(dx) * (gap + 18), y: c.y + CGFloat(dy) * (gap + 18)))
            }
            ctx.strokePath()
            ctx.setLineWidth(1.5); ctx.strokeEllipse(in: CGRect(x: c.x - 44, y: c.y - 44, width: 88, height: 88))
            ctx.restoreGState()
            Art.glowDot(ctx, c, 2.5, Art.c(color), glow: 6)
            Art.text(ctx, "LOCKED IN", size: 12, weight: .bold, design: .mono, color: Art.c(color), at: CGPoint(x: W / 2, y: 150), kern: 3)
        }
    }

    // MARK: Cinema

    static func marquee(_ text: String, bg: UInt32) -> Draw {
        { ctx, t in
            Art.vGradient(ctx, [Art.c(bg), Art.c(0x120006)])
            let rect = CGRect(x: 14, y: 14, width: W - 28, height: H - 28)
            var bulbs = [CGPoint]()
            var x = rect.minX; while x <= rect.maxX { bulbs.append(CGPoint(x: x, y: rect.minY)); x += 14 }
            var y = rect.minY + 14; while y <= rect.maxY { bulbs.append(CGPoint(x: rect.maxX, y: y)); y += 14 }
            x = rect.maxX - 14; while x >= rect.minX { bulbs.append(CGPoint(x: x, y: rect.maxY)); x -= 14 }
            y = rect.maxY - 14; while y > rect.minY { bulbs.append(CGPoint(x: rect.minX, y: y)); y -= 14 }
            let step = Int(t * 9)
            for (i, b) in bulbs.enumerated() {
                let on = (i + step) % 3 == 0
                Art.glowDot(ctx, b, 3.2, on ? Art.c(0xffe9a8) : Art.c(0x6b4b1a), glow: on ? 10 : 0)
            }
            Art.text(ctx, text, size: 36, weight: .black, design: .serif, color: Art.c(0xffd76a), at: CGPoint(x: W / 2, y: H / 2), glow: Art.c(0xffb020), glowRadius: 12, maxWidth: W - 70)
        }
    }

    static func countdown() -> Draw {
        { ctx, t in
            Art.vGradient(ctx, [Art.c(0x3a3226), Art.c(0x1c1812)])
            let n = 5 - Int(t * 5), f = (t * 5).truncatingRemainder(dividingBy: 1)
            let c = CGPoint(x: W / 2, y: H / 2), r: CGFloat = 70
            ctx.move(to: c); ctx.addArc(center: c, radius: r, startAngle: -.pi / 2, endAngle: CGFloat(-.pi / 2 + f * tau), clockwise: false)
            ctx.closePath(); ctx.setFillColor(Art.c(0x000000, 0.35)); ctx.fillPath()
            ctx.setStrokeColor(Art.c(0xf2e6c9, 0.85)); ctx.setLineWidth(2.5)
            ctx.strokeEllipse(in: CGRect(x: c.x - r, y: c.y - r, width: 2 * r, height: 2 * r))
            ctx.strokeEllipse(in: CGRect(x: c.x - r + 10, y: c.y - r + 10, width: 2 * r - 20, height: 2 * r - 20))
            ctx.move(to: CGPoint(x: 0, y: c.y)); ctx.addLine(to: CGPoint(x: W, y: c.y))
            ctx.move(to: CGPoint(x: c.x, y: 0)); ctx.addLine(to: CGPoint(x: c.x, y: H)); ctx.strokePath()
            Art.text(ctx, "\(n)", size: 84, weight: .bold, design: .serif, color: Art.c(0xf7efdc), at: CGPoint(x: c.x, y: c.y + 2))
            var rng = SeededRandom(UInt64(t * 1000) + 9)
            for _ in 0..<120 { ctx.setFillColor(CGColor(gray: rng.next(), alpha: 0.18)); ctx.fill(CGRect(x: rng.range(0, 320), y: rng.range(0, 172), width: 1.2, height: 1.2)) }
            for _ in 0..<2 { ctx.setFillColor(CGColor(gray: 0, alpha: 0.3)); ctx.fill(CGRect(x: rng.range(0, 320), y: 0, width: 1, height: H)) }
            Art.vignette(ctx, 0.75)
        }
    }

    static func filmReel(_ tint: UInt32) -> Draw {
        { ctx, t in
            Art.vGradient(ctx, [Art.c(0x111111), Art.c(0x050505)])
            for (cx, cy, r) in [(CGFloat(96), CGFloat(66), CGFloat(44)), (CGFloat(224), CGFloat(66), CGFloat(44))] {
                ctx.saveGState(); ctx.translateBy(x: cx, y: cy); ctx.rotate(by: CGFloat(t * tau))
                ctx.setFillColor(Art.c(tint)); ctx.fillEllipse(in: CGRect(x: -r, y: -r, width: 2 * r, height: 2 * r))
                ctx.setFillColor(Art.c(0x111111))
                for k in 0..<5 {
                    let a = Double(k) / 5 * tau
                    ctx.fillEllipse(in: CGRect(x: CGFloat(cos(a)) * 24 - 11, y: CGFloat(sin(a)) * 24 - 11, width: 22, height: 22))
                }
                ctx.fillEllipse(in: CGRect(x: -5, y: -5, width: 10, height: 10))
                ctx.restoreGState()
            }
            let strip = CGRect(x: 0, y: 124, width: W, height: 36)
            ctx.setFillColor(Art.c(0x1d1d1d)); ctx.fill(strip)
            let off = CGFloat(t * 24)
            for k in stride(from: -24, to: 344, by: 24) {
                ctx.setFillColor(Art.c(0x000000)); ctx.fill(CGRect(x: CGFloat(k) + off, y: 127, width: 10, height: 5))
                ctx.fill(CGRect(x: CGFloat(k) + off, y: 152, width: 10, height: 5))
                ctx.setFillColor(Art.c(tint, 0.35)); ctx.fill(CGRect(x: CGFloat(k) + off - 6, y: 134, width: 20, height: 16))
            }
        }
    }

    // MARK: Stoic

    enum StoicStyle { case marble, void, hourglass, candle, skull }

    static let skullRows = [
        "..WWWWWWW..", ".WWWWWWWWW.", "WWWWWWWWWWW", "WW...W...WW", "WW...W...WW", "WWWWW.WWWWW",
        ".WWWW.WWWW.", "..WWWWWWW..", "..W.W.W.W..", "..WWWWWWW..",
    ]

    static func stoic(_ text: String, _ sub: String, style: StoicStyle) -> Draw {
        var rng = SeededRandom(UInt64(text.count * 977 + sub.count))
        let stars = (0..<70).map { _ in (rng.range(0, 320), rng.range(0, 172), rng.next()) }
        let veins = (0..<7).map { _ in (rng.range(-40, 360), rng.range(-0.6, 0.6), rng.next()) }
        return { ctx, t in
            let fade = CGFloat(0.55 + 0.45 * sin(t * tau))   // slow breathing of the words
            var textX = W / 2
            switch style {
            case .marble:
                Art.vGradient(ctx, [Art.c(0x2b2b30), Art.c(0x141418)])
                ctx.setLineCap(.round)
                for (x, slope, w) in veins {
                    ctx.setStrokeColor(Art.c(0xffffff, 0.06 + 0.05 * CGFloat(w))); ctx.setLineWidth(0.6 + CGFloat(w) * 1.4)
                    ctx.move(to: CGPoint(x: x, y: 0))
                    ctx.addCurve(to: CGPoint(x: x + slope * 172 + 30, y: H), control1: CGPoint(x: x + 40, y: 60), control2: CGPoint(x: x - 30, y: 110))
                    ctx.strokePath()
                }
            case .void:
                Art.fill(ctx, Art.c(0x000000))
                for (x, y, ph) in stars {
                    Art.glowDot(ctx, CGPoint(x: x, y: y), 0.7, Art.c(0xffffff, CGFloat(0.15 + 0.5 * abs(sin((t + ph) * tau)))))
                }
                Art.glowDot(ctx, CGPoint(x: 278 + 6 * sin(t * tau), y: 34), 1.6, Art.c(0x8fb4ff), glow: 6)
            case .hourglass:
                Art.vGradient(ctx, [Art.c(0x1a140c), Art.c(0x0a0805)])
                let cx: CGFloat = 52, top: CGFloat = 30, bot: CGFloat = 142, w2: CGFloat = 26
                ctx.setStrokeColor(Art.c(0xc8b48a)); ctx.setLineWidth(2)
                ctx.move(to: CGPoint(x: cx - w2, y: top)); ctx.addLine(to: CGPoint(x: cx + w2, y: top))
                ctx.addLine(to: CGPoint(x: cx + 3, y: (top + bot) / 2)); ctx.addLine(to: CGPoint(x: cx + w2, y: bot))
                ctx.addLine(to: CGPoint(x: cx - w2, y: bot)); ctx.addLine(to: CGPoint(x: cx - 3, y: (top + bot) / 2)); ctx.closePath(); ctx.strokePath()
                let f = CGFloat(t)
                let mid = (top + bot) / 2
                ctx.setFillColor(Art.c(0xe8c27a))
                let upperH = (mid - top - 6) * (1 - f)
                if upperH > 1 {
                    let y0 = mid - 4 - upperH, k = (upperH / (mid - top)) * (w2 - 4)
                    ctx.move(to: CGPoint(x: cx - k - 2, y: y0)); ctx.addLine(to: CGPoint(x: cx + k + 2, y: y0))
                    ctx.addLine(to: CGPoint(x: cx + 2, y: mid - 3)); ctx.addLine(to: CGPoint(x: cx - 2, y: mid - 3)); ctx.closePath(); ctx.fillPath()
                }
                let lowerH = (bot - mid - 6) * f
                if lowerH > 1 {
                    ctx.move(to: CGPoint(x: cx - w2 + 4, y: bot - 3)); ctx.addLine(to: CGPoint(x: cx + w2 - 4, y: bot - 3))
                    ctx.addLine(to: CGPoint(x: cx, y: bot - 3 - lowerH)); ctx.closePath(); ctx.fillPath()
                }
                if f < 0.98 { ctx.fill(CGRect(x: cx - 0.8, y: mid - 3, width: 1.6, height: bot - mid - lowerH)) }
                textX = 52 + (W - 52) / 2 + 6
            case .candle:
                Art.fill(ctx, Art.c(0x070504))
                let flicker = CGFloat(sin(t * tau * 3) * 0.5 + sin(t * tau * 7) * 0.3)
                Art.radialGlow(ctx, CGPoint(x: 52, y: 70), 90 + flicker * 6, Art.c(0xff9a3c, 0.32))
                ctx.setFillColor(Art.c(0xe9e0cf)); ctx.fill(CGRect(x: 42, y: 92, width: 20, height: 56))
                ctx.setFillColor(Art.c(0x2a2016)); ctx.fill(CGRect(x: 51, y: 84, width: 2, height: 9))
                let fl = CGMutablePath()
                fl.move(to: CGPoint(x: 52, y: 86))
                fl.addQuadCurve(to: CGPoint(x: 52 + flicker * 2, y: 60 - flicker * 3), control: CGPoint(x: 40, y: 74))
                fl.addQuadCurve(to: CGPoint(x: 52, y: 86), control: CGPoint(x: 64, y: 74))
                ctx.saveGState(); ctx.setShadow(offset: .zero, blur: 14, color: Art.c(0xffb347))
                ctx.addPath(fl); ctx.setFillColor(Art.c(0xffd27a)); ctx.fillPath(); ctx.restoreGState()
                textX = 52 + (W - 52) / 2 + 6
            case .skull:
                Art.fill(ctx, Art.c(0x050505))
                Art.sprite(ctx, skullRows, ["W": Art.c(0xe8e4da, 0.85 + 0.15 * fade)], at: CGPoint(x: 20, y: 46), px: 7)
                textX = 98 + (W - 98) / 2
            }
            let maxW: CGFloat = style == .marble || style == .void ? W - 30 : W - (textX - (W - textX)) - 34
            let mainColor: CGColor = style == .void ? Art.c(0xf2f2f2) : (style == .marble ? Art.c(0xf4efe6) : Art.c(0xf3e6cc))
            Art.text(ctx, text, size: 30, weight: .bold, design: .serif, color: mainColor.copy(alpha: fade)!,
                     at: CGPoint(x: textX, y: H / 2 - 12), glow: style == .marble ? nil : Art.c(0xffffff, 0.25), glowRadius: 8, kern: 1.5, maxWidth: maxW)
            Art.text(ctx, sub, size: 11.5, weight: .regular, design: .serif, color: Art.c(0xd8d0c0, 0.8),
                     at: CGPoint(x: textX, y: H / 2 + 22), kern: 0.6, maxWidth: maxW)
            if style == .marble { Art.vignette(ctx, 0.55) }
        }
    }

    // MARK: Roast

    /// Loud, savage, self-directed roasts ("absolute loser" energy), each in one of six looks.
    enum RoastStyle { case stamp, error, meter(String, Double), trophy, bigL, tape }

    static let trophyRows = [
        "WWWWWWWWWWW", "W.WWWWWWW.W", "W.WWWWWWW.W", ".WWWWWWWWW.", "..WWWWWWW..", "...WWWWW...",
        "....WWW....", ".....W.....", ".....W.....", "...WWWWW...", "..WWWWWWW..",
    ]

    static func roast(_ text: String, _ sub: String, style: RoastStyle) -> Draw {
        var rng = SeededRandom(UInt64(text.count * 131 + sub.count * 7 + 3))
        let specks = (0..<60).map { _ in (rng.range(0, 320), rng.range(0, 172), rng.next()) }
        return { ctx, t in
            var textX = W / 2, textY = H / 2 - 10, maxW = W - 30, subDY: CGFloat = 32
            var mainColor = Art.c(0xffffff), subColor = Art.c(0xb8b8c0)
            var design: Art.Design = .rounded, subDesign: Art.Design = .rounded
            var glow: CGColor? = nil
            var drawMain = true, glitch = false
            var subText = sub
            switch style {
            case .stamp:
                // Paper, then a red rubber stamp slams down; the verdict gets typed underneath.
                Art.vGradient(ctx, [Art.c(0xece3cf), Art.c(0xd6c9ad)])
                for (x, y, a) in specks {
                    ctx.setFillColor(Art.c(0x6b5a3a, 0.08 + 0.12 * CGFloat(a))); ctx.fill(CGRect(x: x, y: y, width: 1.3, height: 1.3))
                }
                let slam = min(1, t / 0.07)
                let out = t > 0.9 ? (1 - t) / 0.1 : 1
                let scale = CGFloat(1 + (1 - slam) * 0.9)
                let red = Art.c(0xc4161c, 0.88 * CGFloat(slam * out))
                ctx.saveGState()
                ctx.translateBy(x: W / 2, y: H / 2 - 14); ctx.rotate(by: -0.11); ctx.scaleBy(x: scale, y: scale)
                let r = Art.text(ctx, text, size: 34, weight: .black, design: .plain, color: red, at: .zero, kern: 2, maxWidth: W - 74)
                ctx.setStrokeColor(red); ctx.setLineWidth(3.5)
                ctx.addPath(CGPath(roundedRect: r.insetBy(dx: -11, dy: -7), cornerWidth: 6, cornerHeight: 6, transform: nil))
                ctx.strokePath()
                ctx.restoreGState()
                drawMain = false
                let typed = max(0, min(1, (t - 0.08) / 0.15))
                subText = String(sub.prefix(Int((Double(sub.count) * typed).rounded())))
                subColor = Art.c(0x2e281f, CGFloat(out)); subDesign = .mono; textY = H / 2 - 14; subDY = 48
            case .error:
                // A system error dialog that glitches now and then.
                Art.vGradient(ctx, [Art.c(0x0b0f1a), Art.c(0x04060b)])
                let box = CGRect(x: 16, y: 16, width: W - 32, height: H - 32)
                ctx.setFillColor(Art.c(0x1b2130))
                ctx.addPath(CGPath(roundedRect: box, cornerWidth: 10, cornerHeight: 10, transform: nil)); ctx.fillPath()
                ctx.saveGState()
                ctx.addPath(CGPath(roundedRect: box, cornerWidth: 10, cornerHeight: 10, transform: nil)); ctx.clip()
                ctx.setFillColor(Art.c(0x2a3246)); ctx.fill(CGRect(x: box.minX, y: box.minY, width: box.width, height: 18))
                ctx.restoreGState()
                for (i, col) in [UInt32(0xff5f57), 0xfebc2e, 0x28c840].enumerated() {
                    ctx.setFillColor(Art.c(col)); ctx.fillEllipse(in: CGRect(x: box.minX + 9 + CGFloat(i) * 11, y: box.minY + 5, width: 8, height: 8))
                }
                // warning triangle
                let tri = CGMutablePath()
                tri.move(to: CGPoint(x: 52, y: 62)); tri.addLine(to: CGPoint(x: 76, y: 104)); tri.addLine(to: CGPoint(x: 28, y: 104)); tri.closeSubpath()
                ctx.addPath(tri); ctx.setFillColor(Art.c(0xffc53d)); ctx.fillPath()
                Art.text(ctx, "!", size: 26, weight: .black, design: .plain, color: Art.c(0x1b2130), at: CGPoint(x: 52, y: 90))
                // blinking OK button
                let ok = CGRect(x: box.maxX - 60, y: box.maxY - 26, width: 48, height: 17)
                ctx.setFillColor(Art.c(0x3b82f6, CGFloat(0.55 + 0.45 * sin(t * tau * 2))))
                ctx.addPath(CGPath(roundedRect: ok, cornerWidth: 5, cornerHeight: 5, transform: nil)); ctx.fillPath()
                Art.text(ctx, "OK", size: 10, weight: .bold, design: .plain, color: Art.c(0xffffff), at: CGPoint(x: ok.midX, y: ok.midY))
                textX = 92 + (box.maxX - 12 - 92) / 2; textY = 72; maxW = box.maxX - 12 - 92; subDY = 26
                subDesign = .mono; subColor = Art.c(0x9aa4b8)
                let g = (t * 4).truncatingRemainder(dividingBy: 1)
                glitch = g < 0.06
            case .meter(let label, let value):
                // A meter stuck near zero, wobbling hopefully and going nowhere.
                Art.vGradient(ctx, [Art.c(0x170608), Art.c(0x060203)])
                textY = 46; mainColor = Art.c(0xffe3e0); subDY = 92; glow = Art.c(0xff3b30, 0.35)
                let bar = CGRect(x: 34, y: 98, width: W - 68, height: 14)
                ctx.setStrokeColor(Art.c(0xffffff, 0.35)); ctx.setLineWidth(1.5)
                ctx.addPath(CGPath(roundedRect: bar.insetBy(dx: -3, dy: -3), cornerWidth: 5, cornerHeight: 5, transform: nil)); ctx.strokePath()
                let v = max(0.004, value + 0.012 * sin(t * tau * 2))
                ctx.saveGState()
                ctx.setShadow(offset: .zero, blur: 8, color: Art.c(0xff3b30))
                ctx.setFillColor(Art.c(0xff3b30)); ctx.fill(CGRect(x: bar.minX, y: bar.minY, width: max(2, bar.width * CGFloat(v)), height: bar.height))
                ctx.restoreGState()
                Art.text(ctx, label, size: 9, weight: .bold, design: .mono, color: Art.c(0xffffff, 0.55),
                         at: CGPoint(x: bar.minX - 2, y: bar.minY - 12), maxWidth: 200, align: .left)
                Art.text(ctx, "\(Int((v * 100).rounded()))%", size: 9, weight: .bold, design: .mono, color: Art.c(0xff6b60),
                         at: CGPoint(x: bar.maxX + 2, y: bar.minY - 12), maxWidth: 60, align: .right)
            case .trophy:
                // A dull participation trophy, sad grey confetti drifting past.
                Art.vGradient(ctx, [Art.c(0x1d1a12), Art.c(0x0b0a07)])
                for (x, y, a) in specks.prefix(28) {
                    let yy = (y + CGFloat(t) * 172).truncatingRemainder(dividingBy: 172)
                    ctx.setFillColor(Art.c(0x8a8a8a, 0.3 + 0.3 * CGFloat(a))); ctx.fill(CGRect(x: x, y: yy, width: 3, height: 3))
                }
                let bob = CGFloat(2 * sin(t * tau))
                Art.sprite(ctx, trophyRows, ["W": Art.c(0x9c8457)], at: CGPoint(x: 20, y: 46 + bob), px: 7)
                ctx.setFillColor(Art.c(0x4a3f2c)); ctx.fill(CGRect(x: 27, y: 124 + bob, width: 63, height: 10))
                textX = 100 + (W - 100) / 2; maxW = W - 100 - 18; mainColor = Art.c(0xe9dcc0); subColor = Art.c(0xa79c86)
            case .bigL:
                // A giant glowing L, pulsing.
                Art.vGradient(ctx, [Art.c(0x230a0a), Art.c(0x0a0303)])
                let pulse = CGFloat(0.5 + 0.5 * sin(t * tau))
                Art.text(ctx, "L", size: 128 + 8 * pulse, weight: .black, design: .rounded, color: Art.c(0xff4d2e),
                         at: CGPoint(x: 60, y: H / 2 + 6), glow: Art.c(0xff4d2e, 0.5 + 0.4 * pulse), glowRadius: 18)
                textX = 118 + (W - 118) / 2; maxW = W - 118 - 16; mainColor = Art.c(0xffe9e4); subColor = Art.c(0xd7a39a)
            case .tape:
                // Caution tape scrolling across the top and bottom.
                Art.fill(ctx, Art.c(0x0f0f0f))
                func tape(_ y: CGFloat, _ dir: CGFloat) {
                    let band = CGRect(x: 0, y: y, width: W, height: 20)
                    ctx.saveGState(); ctx.clip(to: band)
                    ctx.setFillColor(Art.c(0xffd400)); ctx.fill(band)
                    ctx.setFillColor(Art.c(0x141414))
                    let period: CGFloat = 26
                    var x = -period * 2 + (CGFloat(t) * period * dir).truncatingRemainder(dividingBy: period)
                    while x < W + period {
                        let p = CGMutablePath()
                        p.move(to: CGPoint(x: x, y: y + 20)); p.addLine(to: CGPoint(x: x + 13, y: y + 20))
                        p.addLine(to: CGPoint(x: x + 26, y: y)); p.addLine(to: CGPoint(x: x + 13, y: y)); p.closeSubpath()
                        ctx.addPath(p); ctx.fillPath()
                        x += period
                    }
                    ctx.restoreGState()
                }
                tape(12, 1); tape(H - 32, -1)
                mainColor = Art.c(0xffd400); glow = Art.c(0xffd400, 0.3); textY = H / 2 - 9; subDY = 27; design = .plain
            }
            if drawMain {
                if glitch {
                    Art.text(ctx, text, size: 28, weight: .heavy, design: design, color: Art.c(0xff2e63, 0.7),
                             at: CGPoint(x: textX - 2.5, y: textY), maxWidth: maxW)
                    Art.text(ctx, text, size: 28, weight: .heavy, design: design, color: Art.c(0x08d9d6, 0.7),
                             at: CGPoint(x: textX + 2.5, y: textY + 1), maxWidth: maxW)
                }
                Art.text(ctx, text, size: 28, weight: .heavy, design: design, color: mainColor,
                         at: CGPoint(x: textX, y: textY), glow: glow, glowRadius: 8, kern: 0.5, maxWidth: maxW)
            }
            Art.text(ctx, subText, size: 11, weight: .medium, design: subDesign, color: subColor,
                     at: CGPoint(x: textX, y: textY + subDY), maxWidth: maxW)
        }
    }

    // MARK: Cute

    static let catRows = [
        "..O.......O...", ".OOO.....OOO..", ".OOOOOOOOOOO..", "OOOOOOOOOOOOO.", "OOEEOOOOOEEOO.",
        "OOEEOOOOOEEOO.", "OOOOOOPPOOOOO.", "OOOOOWWWWOOOOO", ".OOOOOOOOOOOO.", "..OOOOOOOOOO..",
    ]

    static func cat(fur: UInt32, bg: UInt32) -> Draw {
        { ctx, t in
            Art.vGradient(ctx, [Art.c(bg), Art.mix(Art.c(bg), Art.c(0x000000), 0.25)])
            let blink = t > 0.42 && t < 0.5
            var rows = catRows
            if blink { rows[4] = rows[4].replacingOccurrences(of: "E", with: "O"); rows[5] = rows[5].replacingOccurrences(of: "EE", with: "KK") }
            let px: CGFloat = 8
            let origin = CGPoint(x: W / 2 - 7 * px, y: 30)
            Art.sprite(ctx, rows, ["O": Art.c(fur), "E": Art.c(0x101010), "K": Art.c(0x101010), "P": Art.c(0xff8fa3), "W": Art.c(0xffffff)],
                       at: origin, px: px)
            let body = CGRect(x: origin.x + px, y: origin.y + 10 * px, width: 11 * px, height: 4 * px)
            ctx.setFillColor(Art.c(fur)); ctx.fill(body)
            let wag = Int(t * 8) % 2 == 0 ? -1 : 1
            for k in 0..<4 {
                ctx.fill(CGRect(x: body.maxX + CGFloat(k) * px, y: body.maxY - px - CGFloat(k) * px + CGFloat(wag * k) * 2, width: px, height: px))
            }
            if Int(t * 4) % 4 == 0 {
                Art.text(ctx, "meow", size: 14, weight: .bold, color: Art.c(0xffffff), at: CGPoint(x: origin.x + 15 * px + 10, y: 34), maxWidth: 80)
            }
        }
    }
}
