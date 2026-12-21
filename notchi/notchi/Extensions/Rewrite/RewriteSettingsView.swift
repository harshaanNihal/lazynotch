import SwiftUI

/// The Rewrite extension's settings: its global shortcut.
struct RewriteSettingsView: View {
    @State private var askShortcut = AppSettings.askShortcut
    @State private var shortcutConflict: LocalizedStringKey?

    var body: some View {
        VStack(alignment: .leading, spacing: SettingsLayout.sectionSpacing) {
            SettingsRowView(icon: "sparkles", title: "Rewrite") {
                ShortcutRecorderView(
                    title: "Rewrite",
                    shortcut: askShortcut,
                    onBeginRecording: { GlobalShortcutService.shared.suspendShortcut() },
                    onCancelRecording: { GlobalShortcutService.shared.reloadShortcut() },
                    onClear: clear,
                    onShortcutChange: update
                )
            }
            if let shortcutConflict { SettingsHint(shortcutConflict) }
        }
        .onAppear { askShortcut = AppSettings.askShortcut }
    }

    private func clear() {
        askShortcut = nil
        AppSettings.askShortcut = nil
        shortcutConflict = nil
        GlobalShortcutService.shared.reloadShortcut()
    }

    /// Refuses a shortcut another recorder already uses, since the second registration would silently never fire.
    private func update(_ shortcut: GlobalShortcut) {
        if [AppSettings.panelToggleShortcut, AppSettings.nextBlockedShortcut].contains(shortcut) {
            NSSound.beep()
            shortcutConflict = "That shortcut is already used by another action."
        } else {
            shortcutConflict = nil
            askShortcut = shortcut
            AppSettings.askShortcut = shortcut
        }
        GlobalShortcutService.shared.reloadShortcut()
    }
}
