// window-id <pid>: prints "<id> <width in points>" for that process's largest on-screen window, for `screencapture -l`.
import CoreGraphics

let pid = Int32(CommandLine.arguments[1])!
let windows = CGWindowListCopyWindowInfo([.optionOnScreenOnly], kCGNullWindowID) as? [[String: Any]] ?? []
let area = { (w: [String: Any]) -> CGFloat in
    let b = w[kCGWindowBounds as String] as? [String: CGFloat] ?? [:]
    return (b["Width"] ?? 0) * (b["Height"] ?? 0)
}
if let window = windows.filter({ $0[kCGWindowOwnerPID as String] as? Int32 == pid }).max(by: { area($0) < area($1) }),
   let id = window[kCGWindowNumber as String] {
    let width = (window[kCGWindowBounds as String] as? [String: CGFloat])?["Width"] ?? 0
    print(id, Int(width))
}
