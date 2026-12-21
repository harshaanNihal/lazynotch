import Foundation

/// The core services' switches (keep awake, hookless agents). Extensions start and stop through `Extensions.set`.
@MainActor enum SectionServices {
    private static func isOn(_ key: String, in defaults: UserDefaults = .standard) -> Bool { defaults.bool(forKey: key) }

    /// Launch, and the end of first-run setup: start what is switched on. `ProcessDiscoveryService.start()`
    /// reads its own key and waits for setup to be completed, so it must be called again once setup is.
    static func startEnabled(defaults: UserDefaults = .standard) {
        if isOn(AppSettings.keepAwakeWhileAgentsWorkKey, in: defaults) { KeepAwake.shared.start() }
        if !CaptureMode.isOn { ProcessDiscoveryService.shared.start(defaults: defaults) }
    }

    static func hooklessChanged() {
        guard !CaptureMode.isOn else { return }
        if isOn(AppSettings.showHooklessAgentsKey) { ProcessDiscoveryService.shared.start() } else { ProcessDiscoveryService.shared.stop() }
    }

    static func keepAwakeChanged() {
        if isOn(AppSettings.keepAwakeWhileAgentsWorkKey) { KeepAwake.shared.start() } else { KeepAwake.shared.stop() }
    }
}
