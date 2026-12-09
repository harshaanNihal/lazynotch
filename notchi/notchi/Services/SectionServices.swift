import Foundation

/// The one place a section or service switch starts or stops its service. Each toggle site calls the
/// function for its own setting, so a service is only stopped when its own switch flips off.
@MainActor enum SectionServices {
    private static func isOn(_ key: String) -> Bool { UserDefaults.standard.bool(forKey: key) }

    /// Launch: start what is switched on. `ProcessDiscoveryService.start()` reads its own key.
    static func startEnabled() {
        if isOn(AppSettings.keepAwakeWhileAgentsWorkKey) { KeepAwake.shared.start() }
        ProcessDiscoveryService.shared.start()
        // Clipboard history is Rewrite's; with Rewrite off the app never reads the clipboard.
        if isOn(AppSettings.showRewriteSectionKey) { ClipboardHistory.shared.start() }
        if isOn(AppSettings.showClipsSectionKey) { ClipStore.shared.start() }
    }

    static func clipsChanged() {
        if isOn(AppSettings.showClipsSectionKey) { ClipStore.shared.start() } else { ClipStore.shared.stop() }
    }

    static func rewriteChanged() {
        if isOn(AppSettings.showRewriteSectionKey) { ClipboardHistory.shared.start() } else { ClipboardHistory.shared.stop() }
    }

    static func hooklessChanged() {
        if isOn(AppSettings.showHooklessAgentsKey) { ProcessDiscoveryService.shared.start() } else { ProcessDiscoveryService.shared.stop() }
    }

    static func keepAwakeChanged() {
        if isOn(AppSettings.keepAwakeWhileAgentsWorkKey) { KeepAwake.shared.start() } else { KeepAwake.shared.stop() }
    }
}
