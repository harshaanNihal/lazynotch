import AppKit
func lin(_ c: Double) -> Double { c <= 0.03928 ? c / 12.92 : pow((c + 0.055) / 1.055, 2.4) }
let dir = "docs/research/2026-12-18-themes-2/previews/lead2-b/"
for id in ["night","daylight","minimal-mono","neo-mirai","lab","fern","velvet","linen","phosphor","constellation","sticker"] {
    guard let img = NSImage(contentsOfFile: dir + id + "-moods.png"), let cg = img.cgImage(forProposedRect: nil, context: nil, hints: nil) else { continue }
    let w = cg.width, h = cg.height
    var d = [UInt8](repeating: 0, count: w * h * 4)
    let ctx = CGContext(data: &d, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    ctx.draw(cg, in: CGRect(x: 0, y: 0, width: w, height: h))
    // band row is the top 62px (2x); the asleep creature is the 4th: scan x 380..450
    var lit = 0, strong = 0, best = 1.0, sum = 0.0
    var minX = w, maxX = 0, minY = h, maxY = 0
    for y in 2..<60 { for x in 380..<450 {
        let i = (y * w + x) * 4
        let L = 0.2126 * lin(Double(d[i]) / 255) + 0.7152 * lin(Double(d[i+1]) / 255) + 0.0722 * lin(Double(d[i+2]) / 255)
        let cr = (L + 0.05) / 0.05
        if cr > 1.15 { lit += 1; sum += cr; best = max(best, cr); if cr >= 3 { strong += 1 }; minX = min(minX, x); maxX = max(maxX, x); minY = min(minY, y); maxY = max(maxY, y) }
    } }
    print(String(format: "%@: asleep ear %dx%d px (2x), lit %d px, mean %.2f:1, peak %.2f:1, px at 3:1+ %d (%.0f%%)", id, maxX - minX + 1, maxY - minY + 1, lit, lit > 0 ? sum / Double(lit) : 0, best, strong, lit > 0 ? 100 * Double(strong) / Double(lit) : 0))
}
