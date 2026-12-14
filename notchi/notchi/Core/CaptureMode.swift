import Foundation

/// DEBUG-ONLY screenshot capture mode (`NOTCHDECK_CAPTURE=1`, set by scripts/shots.sh): the app shows sample data
/// only and never reads or writes the owner's saved sessions, approvals log or now-playing. Always false in Release.
enum CaptureMode {
    static var isOn: Bool {
        #if DEBUG
        ProcessInfo.processInfo.environment["NOTCHDECK_CAPTURE"] == "1"
        #else
        false
        #endif
    }
}

#if DEBUG
extension CaptureMode {
    /// Capture mode with `NOTCHDECK_STATE_FILE=<path>`: records "expanded|collapsed <route> <epoch ms>" there whenever the
    /// panel opens, closes or changes page, so scripts/shots.sh can wait for the page it expects instead of sleeping.
    static func recordPresentation(expanded: Bool, route: PanelRoute) {
        guard isOn, let path = ProcessInfo.processInfo.environment["NOTCHDECK_STATE_FILE"] else { return }
        let line = "\(expanded ? "expanded" : "collapsed") \(route.captureName) \(Int(Date().timeIntervalSince1970 * 1000))\n"
        try? line.write(toFile: path, atomically: true, encoding: .utf8)
    }
}

extension PanelRoute {
    /// A word per page, settings joined with its path: `fleet`, `planner`, `usage`, `settings-appearance-themes`.
    var captureName: String {
        switch self {
        case .fleet: "fleet"
        case .session: "session"
        case .hookless: "hookless"
        case .aux(let page): "\(page)"
        case .usage: "usage"
        case .settings(let path, _): (["settings"] + path.map { String(describing: $0) }).joined(separator: "-")
        }
    }
}
#endif
