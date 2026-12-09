import Foundation

extension AppSettings {
    /// Jump to the exact iTerm2 / Terminal.app tab with AppleScript. Off means app-only jumps, no AppleScript.
    static let controlTerminalTabsKey = "controlTerminalTabs"

    static var controlsTerminalTabs: Bool {
        UserDefaults.standard.object(forKey: controlTerminalTabsKey) as? Bool ?? true
    }
}
