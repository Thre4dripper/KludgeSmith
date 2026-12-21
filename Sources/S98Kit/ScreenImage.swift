import Foundation
import CoreGraphics
import ImageIO
import UniformTypeIdentifiers

/// The S98's 320×172 colour screen: decoding pictures/GIFs and converting to its RGB565 format.
public enum ScreenImage {
    public static let width = 320, height = 172
    public static let frameBytes = width * height * 2      // 110,080
    public static let maxFrames = 60
    /// The keyboard needs ~180 ms to draw one frame (DrawFrameTime in the vendor's model file).
    public static let drawMs = 180

    public struct Source {
        public let frames: [CGImage]
        public let durationsMs: [Int]
        public var isAnimated: Bool { frames.count > 1 }
    }

    /// Decode a still image or an animated GIF/PNG/WebP.
    public static func load(_ url: URL) -> Source? {
        guard let src = CGImageSourceCreateWithURL(url as CFURL, nil) else { return nil }
        return load(src)
    }

    public static func load(_ data: Data) -> Source? {
        guard let src = CGImageSourceCreateWithData(data as CFData, nil) else { return nil }
        return load(src)
    }

    private static func load(_ src: CGImageSource) -> Source? {
        let n = CGImageSourceGetCount(src)
        guard n > 0 else { return nil }
        var frames = [CGImage](), durations = [Int]()
        for i in 0..<n {
            guard let img = CGImageSourceCreateImageAtIndex(src, i, nil) else { continue }
            frames.append(img)
            durations.append(frameDuration(src, i))
        }
        return frames.isEmpty ? nil : Source(frames: frames, durationsMs: durations)
    }

    private static func frameDuration(_ src: CGImageSource, _ i: Int) -> Int {
        guard let props = CGImageSourceCopyPropertiesAtIndex(src, i, nil) as? [CFString: Any] else { return 100 }
        for key in [kCGImagePropertyGIFDictionary, kCGImagePropertyPNGDictionary, kCGImagePropertyWebPDictionary] {
            if let d = props[key] as? [CFString: Any] {
                let v = (d[kCGImagePropertyGIFUnclampedDelayTime] as? Double)
                    ?? (d[kCGImagePropertyGIFDelayTime] as? Double)
                    ?? (d[kCGImagePropertyAPNGUnclampedDelayTime] as? Double)
                    ?? (d[kCGImagePropertyAPNGDelayTime] as? Double)
                    ?? (d[kCGImagePropertyWebPUnclampedDelayTime] as? Double)
                if let v, v > 0.011 { return Int(v * 1000) }
            }
        }
        return 100
    }

    /// Which frames to send and how long each is shown, keeping the animation's real speed.
    /// Like the vendor app: animations faster than the draw time are thinned out evenly in time.
    public static func pickFrames(_ durations: [Int], maxFrames: Int = maxFrames) -> (indices: [Int], msPerFrame: Int) {
        let n = durations.count
        guard n > 0 else { return ([], drawMs) }
        let total = durations.reduce(0, +)
        var k = min(n, maxFrames)
        if n > 6 { k = max(1, min(k, Int((Double(total) / Double(drawMs)).rounded()))) }
        var starts = [Int](), t = 0
        for d in durations { starts.append(t); t += d }
        var idx = [Int](), j = 0
        for i in 0..<k {
            let at = Double(i) * Double(total) / Double(k)
            while j + 1 < n && Double(starts[j + 1]) <= at { j += 1 }
            idx.append(j)
        }
        return (idx, max(drawMs, Int((Double(total) / Double(k)).rounded())))
    }

    /// Delay to send for a frame shown `ms` long (the keyboard adds its own draw time).
    public static func delay(forFrameMs ms: Int) -> Int { max(0, ms - drawMs) }

    /// Render `image` into the 320×172 screen. `zoom` 1 = aspect-fill; `offset` is in screen pixels.
    public static func render(_ image: CGImage, zoom: Double = 1, offset: CGPoint = .zero,
                              background: CGColor = CGColor(gray: 0, alpha: 1)) -> CGImage? {
        guard let ctx = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4,
                                  space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        ctx.setFillColor(background)
        ctx.fill(CGRect(x: 0, y: 0, width: width, height: height))
        ctx.interpolationQuality = .high
        let iw = Double(image.width), ih = Double(image.height)
        let fill = max(Double(width) / iw, Double(height) / ih) * zoom
        let w = iw * fill, h = ih * fill
        // CG origin is bottom-left; offset.y is given top-down.
        let rect = CGRect(x: (Double(width) - w) / 2 + offset.x, y: (Double(height) - h) / 2 - offset.y, width: w, height: h)
        ctx.draw(image, in: rect)
        return ctx.makeImage()
    }

    /// 320×172 image → RGB565 big-endian, row-major from the top.
    public static func rgb565(_ image: CGImage) -> [UInt8]? {
        let bpr = width * 4
        var px = [UInt8](repeating: 0, count: bpr * height)
        let ok = px.withUnsafeMutableBytes { buf -> Bool in
            guard let ctx = CGContext(data: buf.baseAddress, width: width, height: height, bitsPerComponent: 8,
                                      bytesPerRow: bpr, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                      bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue) else { return false }
            ctx.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
            return true
        }
        guard ok else { return nil }
        var out = [UInt8](repeating: 0, count: frameBytes)
        var o = 0
        for i in stride(from: 0, to: px.count, by: 4) {
            let v = UInt16(px[i] >> 3) << 11 | UInt16(px[i + 1] >> 2) << 5 | UInt16(px[i + 2] >> 3)
            out[o] = UInt8(v >> 8); out[o + 1] = UInt8(v & 0xFF)
            o += 2
        }
        return out
    }
}
