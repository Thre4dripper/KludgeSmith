// Crops away uniform white or transparent margins (e.g. around the menu-bar panel screenshot).
// Usage: swift scripts/trim-image.swift <in.png> <out.png>
import AppKit

let a = CommandLine.arguments
guard a.count == 3, let img = NSImage(contentsOfFile: a[1])?.cgImage(forProposedRect: nil, context: nil, hints: nil) else {
    print("usage: trim-image.swift <in.png> <out.png>"); exit(1)
}
let w = img.width, h = img.height
let ctx = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
                    space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
ctx.draw(img, in: CGRect(x: 0, y: 0, width: w, height: h))
let px = ctx.data!.bindMemory(to: UInt8.self, capacity: w * h * 4)
func blank(_ x: Int, _ y: Int) -> Bool {
    let i = (y * w + x) * 4
    return px[i + 3] < 8 || (px[i] > 245 && px[i + 1] > 245 && px[i + 2] > 245)
}
func rowBlank(_ y: Int) -> Bool { (0..<w).allSatisfy { blank($0, y) } }
func colBlank(_ x: Int, _ y0: Int, _ y1: Int) -> Bool { (y0..<y1).allSatisfy { blank(x, $0) } }
var top = 0, bottom = h
while top < bottom, rowBlank(top) { top += 1 }
while bottom > top, rowBlank(bottom - 1) { bottom -= 1 }
var left = 0, right = w
while left < right, colBlank(left, top, bottom) { left += 1 }
while right > left, colBlank(right - 1, top, bottom) { right -= 1 }
// The context's memory starts with the image's top row, the same origin CGImage cropping uses.
let rect = CGRect(x: left, y: top, width: right - left, height: bottom - top)
let out = ctx.makeImage()!.cropping(to: rect)!
try! NSBitmapImageRep(cgImage: out).representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: a[2]))
print("trimmed \(w)×\(h) → \(Int(rect.width))×\(Int(rect.height))")
