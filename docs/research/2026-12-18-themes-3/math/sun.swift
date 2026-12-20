import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers
func rgb(_ h: UInt32) -> CGColor { CGColor(srgbRed: CGFloat((h >> 16) & 255) / 255, green: CGFloat((h >> 8) & 255) / 255, blue: CGFloat(h & 255) / 255, alpha: 1) }
func mix(_ a: UInt32, _ b: UInt32, _ t: CGFloat) -> CGColor {
    func c(_ h: UInt32, _ s: UInt32) -> CGFloat { CGFloat((h >> s) & 255) / 255 }
    return CGColor(srgbRed: c(a,16) + (c(b,16) - c(a,16)) * t, green: c(a,8) + (c(b,8) - c(a,8)) * t, blue: c(a,0) + (c(b,0) - c(a,0)) * t, alpha: 1)
}
let ground: UInt32 = 0x1D1F21, well: UInt32 = 0x232C2B, gold: UInt32 = 0xD4AF37
// variant: "sun" (dome with cuts) or "bands"
func draw(_ name: String, w: CGFloat, h: CGFloat, band: CGFloat, variant: String, level: CGFloat, rk: CGFloat, hk: CGFloat) {
    let s: CGFloat = 2
    let ctx = CGContext(data: nil, width: Int(w * s), height: Int(h * s), bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    ctx.scaleBy(x: s, y: s); ctx.translateBy(x: 0, y: h); ctx.scaleBy(x: 1, y: -1) // top-left origin
    ctx.setFillColor(rgb(ground)); ctx.fill(CGRect(x: 0, y: 0, width: w, height: h))
    let size = CGSize(width: w, height: h - band)
    ctx.saveGState(); ctx.translateBy(x: 0, y: band); ctx.clip(to: CGRect(origin: .zero, size: size))
    if variant == "sun" {
        let r = min(size.width * rk, size.height * hk)
        let cuts: [(CGFloat, CGFloat)] = [(0.50, 0.035), (0.64, 0.055), (0.80, 0.08)]
        ctx.saveGState()
        // clip to dome minus cuts: add strips between cuts
        var y0: CGFloat = 0
        let top = size.height - r
        var strips: [CGRect] = []
        for (t, hh) in cuts { strips.append(CGRect(x: 0, y: top + y0 * r, width: size.width, height: (t - y0) * r)); y0 = t + hh }
        strips.append(CGRect(x: 0, y: top + y0 * r, width: size.width, height: (1 - y0) * r))
        ctx.clip(to: strips)
        ctx.setFillColor(mix(ground, gold, level))
        ctx.fillEllipse(in: CGRect(x: size.width / 2 - r, y: size.height - r, width: 2 * r, height: 2 * r))
        ctx.restoreGState()
    } else {
        let foot = min(84, size.height * 0.4)
        ctx.setFillColor(rgb(well))
        for (t, hh) in [(0.00, 0.02), (0.16, 0.04), (0.34, 0.07), (0.56, 0.11), (0.80, 0.20)] as [(CGFloat, CGFloat)] {
            ctx.fill(CGRect(x: 0, y: size.height - foot + foot * t, width: size.width, height: max(1, foot * hh)))
        }
    }
    ctx.restoreGState()
    ctx.setFillColor(CGColor(srgbRed: 0, green: 0, blue: 0, alpha: 1)); ctx.fill(CGRect(x: 0, y: 0, width: w, height: band))
    // mock rows: a selected well row and text bars in ink colours, spread down the panel
    let rows = Int((h - band - 16) / 26)
    for i in 0..<rows {
        let y = band + 10 + CGFloat(i) * 26
        if i == rows - 2 { ctx.setFillColor(rgb(well)); ctx.addPath(CGPath(roundedRect: CGRect(x: 8, y: y - 4, width: w - 16, height: 22), cornerWidth: 2, cornerHeight: 2, transform: nil)); ctx.fillPath() }
        ctx.setFillColor(rgb(0xFFF6E6)); ctx.fill(CGRect(x: 16, y: y, width: w * 0.32, height: 6))
        ctx.setFillColor(rgb(0xAA9E8A)); ctx.fill(CGRect(x: 16, y: y + 9, width: w * 0.22, height: 4))
        ctx.setFillColor(rgb(0x979184)); ctx.fill(CGRect(x: w - 16 - w * 0.12, y: y + 2, width: w * 0.12, height: 4))
    }
    let img = ctx.makeImage()!
    let dest = CGImageDestinationCreateWithURL(URL(fileURLWithPath: "/tmp/themes3-auditor/out/\(name).png") as CFURL, UTType.png.identifier as CFString, 1, nil)!
    CGImageDestinationAddImage(dest, img, nil); CGImageDestinationFinalize(dest)
}
draw("sun-panel", w: 480, h: 300, band: 36, variant: "sun", level: 0.05, rk: 0.30, hk: 0.34)
draw("sun-card", w: 168, h: 114, band: 26, variant: "sun", level: 0.05, rk: 0.30, hk: 0.34)
draw("sun-panel-big", w: 480, h: 300, band: 36, variant: "sun", level: 0.06, rk: 0.36, hk: 0.5)
draw("bands-panel", w: 480, h: 300, band: 36, variant: "bands", level: 0, rk: 0, hk: 0)
