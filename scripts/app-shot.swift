// app-shot <pid> <out.png> [x,y,w,h in points]: captures only that process's windows (the notch and the edge glow,
// composited) on the main display, over a plain dark backdrop. Nothing else on screen is ever in the image.
import Foundation
import ImageIO
import ScreenCaptureKit
import UniformTypeIdentifiers

let args = CommandLine.arguments
// `app-shot --park`: moves the pointer to the screen's bottom-left corner, so no hover state lands in a shot.
if args.count == 2, args[1] == "--park" {
    CGWarpMouseCursorPosition(CGPoint(x: 4, y: CGDisplayBounds(CGMainDisplayID()).height - 4)); exit(0)
}
guard args.count >= 3, let pid = Int32(args[1]) else {
    FileHandle.standardError.write(Data("usage: app-shot <pid> <out.png> [x,y,w,h]\n".utf8)); exit(2)
}
let out = URL(fileURLWithPath: args[2])
let region = args.count > 3 ? args[3].split(separator: ",").compactMap { Double($0) } : []

func fail(_ message: String) -> Never { FileHandle.standardError.write(Data("app-shot: \(message)\n".utf8)); exit(1) }

/// True when every pixel is within 6/255 of the top-left one: the app drew nothing in the region, only the backdrop showed.
func isBlank(_ image: CGImage) -> Bool {
    let w = image.width, h = image.height
    var px = [UInt8](repeating: 0, count: w * h * 4)
    guard let ctx = CGContext(data: &px, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
                              space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return false }
    ctx.draw(image, in: CGRect(x: 0, y: 0, width: w, height: h))
    let ref = px[0..<3]
    for i in stride(from: 0, to: px.count, by: 4) where zip(px[i..<i + 3], ref).contains(where: { abs(Int($0) - Int($1)) > 6 }) {
        return false
    }
    return true
}

Task {
    do {
        let content = try await SCShareableContent.excludingDesktopWindows(true, onScreenWindowsOnly: true)
        guard let app = content.applications.first(where: { $0.processID == pid }) else { fail("no windows for pid \(pid)") }
        guard let display = content.displays.first(where: { $0.frame.origin == .zero }) ?? content.displays.first else { fail("no display") }
        let filter = SCContentFilter(display: display, including: [app], exceptingWindows: [])
        let rect = region.count == 4 ? CGRect(x: region[0], y: region[1], width: region[2], height: region[3]) : CGRect(origin: .zero, size: display.frame.size)
        let scale = CGFloat(filter.pointPixelScale)
        let config = SCStreamConfiguration()
        config.sourceRect = rect
        config.width = Int(rect.width * scale)
        config.height = Int(rect.height * scale)
        config.showsCursor = false
        config.captureResolution = .best
        // A dark desktop, so the black band reads as the notch and the glow has something to fall on.
        let backdrop = CGColor(srgbRed: 0.075, green: 0.082, blue: 0.105, alpha: 1)
        config.backgroundColor = backdrop
        let image = try await SCScreenshotManager.captureImage(contentFilter: filter, configuration: config)
        withExtendedLifetime(backdrop) {}
        if isBlank(image) { FileHandle.standardError.write(Data("app-shot: blank frame (nothing drawn)\n".utf8)); exit(3) }
        guard let dest = CGImageDestinationCreateWithURL(out as CFURL, UTType.png.identifier as CFString, 1, nil) else { fail("cannot write \(out.path)") }
        CGImageDestinationAddImage(dest, image, nil)
        guard CGImageDestinationFinalize(dest) else { fail("cannot write \(out.path)") }
        exit(0)
    } catch {
        fail("\(error.localizedDescription)")
    }
}
RunLoop.main.run()
