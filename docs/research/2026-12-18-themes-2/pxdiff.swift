import AppKit
func px(_ p: String) -> (Data, Int, Int)? {
    guard let i = NSImage(contentsOfFile: p), let c = i.cgImage(forProposedRect: nil, context: nil, hints: nil) else { return nil }
    let w = c.width, h = c.height
    var d = Data(count: w*h*4)
    d.withUnsafeMutableBytes { b in
        let ctx = CGContext(data: b.baseAddress, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w*4, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        ctx.draw(c, in: CGRect(x: 0, y: 0, width: w, height: h))
    }
    return (d, w, h)
}
let a = CommandLine.arguments[1], b = CommandLine.arguments[2]
var bad = 0
for f in try! FileManager.default.contentsOfDirectory(atPath: a).filter({ $0.hasSuffix(".png") }).sorted() {
    guard let x = px("\(a)/\(f)"), let y = px("\(b)/\(f)") else { print("MISSING \(f)"); bad += 1; continue }
    if x.1 != y.1 || x.2 != y.2 { print("SIZE \(f)"); bad += 1; continue }
    var n = 0, mx = 0
    x.0.withUnsafeBytes { p in y.0.withUnsafeBytes { q in
        for k in 0..<x.0.count { let dd = abs(Int(p[k]) - Int(q[k])); if dd > 0 { n += 1; mx = max(mx, dd) } } } }
    if n > 0 { print("DIFF \(f): \(n) bytes, max \(mx)"); bad += 1 }
}
print("files differing: \(bad)")
exit(bad == 0 ? 0 : 1)
