import SwiftUI

/// Text action that approves every read-only permission request at once; absent when none is waiting.
struct ApproveAllSafeButton: View {
    let sessionStore: SessionStore
    @Environment(\.panelScale) private var panelScale

    var body: some View {
        let count = SessionStore.approvableSafePermissionSessions(from: sessionStore.sortedSessions).count
        if count > 0 {
            // Daylight's ink drops under 4.5:1 on a 14% wash of itself, so light packs wash lighter and outline the key hint.
            let light = ThemeStore.shared.resolved.colorScheme == .light
            PanelTextAction(
                title: "Approve \(count) read-only", icon: "checkmark.shield", role: .alive, size: .small, hover: .well,
                accessibilityLabel: String(localized: "Approve \(count) read-only"),
                trailing: {
                    Text(verbatim: "⇧⌘↩")
                        .panelFont(size: 10, weight: .medium)
                        .padding(.horizontal, 4)
                        .padding(.vertical, 1)
                        .background {
                            let chip = RoundedRectangle(cornerRadius: themedRadius(4), style: .continuous)
                            if light {
                                chip.stroke(NightPalette.glowInk.opacity(0.4), lineWidth: 1)
                            } else {
                                chip.fill(NightPalette.glowInk.opacity(0.18))
                            }
                        }
                        .accessibilityHidden(true)
                },
                action: {
                    let approved = sessionStore.approveAllSafePermissionRequests()
                    if approved > 0 {
                        HapticService.shared.playNavigationTap()
                    }
                }
            )
            // Cancel the well's trailing padding so the key chip aligns flush with the panel content margin.
            .padding(.trailing, -8 * panelScale)
            .accessibilityLabel(String(localized: "Approve \(count) read-only"))
            .accessibilityHint(String(localized: "Shortcut: Shift Command Return"))
        }
    }
}
