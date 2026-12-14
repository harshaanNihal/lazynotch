// window-id <pid> [largest]: prints "<id> <width in points>" for one of that process's on-screen windows,
// for `screencapture -l`. By default the topmost (the notch, above the edge glow); "largest" picks the
// screen-sized edge glow when it shows.
import CoreGraphics

let pid = Int32(CommandLine.arguments[1])!
let largest = CommandLine.arguments.dropFirst(2).first == "largest"
let windows = (CGWindowListCopyWindowInfo([.optionOnScreenOnly], kCGNullWindowID) as? [[String: Any]] ?? [])
    .filter { $0[kCGWindowOwnerPID as String] as? Int32 == pid }
let bounds = { (w: [String: Any]) -> [String: CGFloat] in w[kCGWindowBounds as String] as? [String: CGFloat] ?? [:] }
let area = { (w: [String: Any]) -> CGFloat in (bounds(w)["Width"] ?? 0) * (bounds(w)["Height"] ?? 0) }
let layer = { (w: [String: Any]) -> Int in w[kCGWindowLayer as String] as? Int ?? 0 }
let pick = largest
    ? windows.max { area($0) < area($1) }
    : windows.max { (layer($0), area($0)) < (layer($1), area($1)) }
if let window = pick, let id = window[kCGWindowNumber as String] {
    print(id, Int(bounds(window)["Width"] ?? 0))
}
