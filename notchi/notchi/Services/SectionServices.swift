import Foundation

/// The one place a section or service switch starts or stops its service. Each toggle site calls the
/// function for its own setting, so a service is only stopped when its own switch flips off.
@MainActor enum SectionServices {
    private static func isOn(_ key: String, in defaults: UserDefaults = .standard) -> Bool { defaults.bool(forKey: key) }

    /// Launch, and the end of first-run setup: start what is switched on. `ProcessDiscoveryService.start()`
    /// reads its own key and waits for setup to be completed, so it must be called again once setup is.
    static func startEnabled(defaults: UserDefaults = .standard) {
        if isOn(AppSettings.keepAwakeWhileAgentsWorkKey, in: defaults) { KeepAwake.shared.start() }
        if !CaptureMode.isOn { ProcessDiscoveryService.shared.start(defaults: defaults) }
        // Clipboard history is Rewrite's; with Rewrite off the app never reads the clipboard.
        if isOn(AppSettings.showRewriteSectionKey, in: defaults) { ClipboardHistory.shared.start() }
        // Capture mode starts Screens even with its switch off (the default), so the sample reaches the page.
        if startsClips(switchOn: isOn(AppSettings.showClipsSectionKey, in: defaults)) { ClipStore.shared.start() }
    }

    static func startsClips(switchOn: Bool, captureMode: Bool = CaptureMode.isOn) -> Bool { switchOn || captureMode }

    static func clipsChanged() {
        if isOn(AppSettings.showClipsSectionKey) { ClipStore.shared.start() } else { ClipStore.shared.stop() }
    }

    static func rewriteChanged() {
        if isOn(AppSettings.showRewriteSectionKey) { ClipboardHistory.shared.start() } else { ClipboardHistory.shared.stop() }
    }

    static func hooklessChanged() {
        guard !CaptureMode.isOn else { return }
        if isOn(AppSettings.showHooklessAgentsKey) { ProcessDiscoveryService.shared.start() } else { ProcessDiscoveryService.shared.stop() }
    }

    static func keepAwakeChanged() {
        if isOn(AppSettings.keepAwakeWhileAgentsWorkKey) { KeepAwake.shared.start() } else { KeepAwake.shared.stop() }
    }
}
