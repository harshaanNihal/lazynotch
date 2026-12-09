import SwiftUI

/// The pill that approves every read-only permission request at once; absent when none is waiting.
struct ApproveAllSafeButton: View {
    let sessionStore: SessionStore
    @Environment(\.panelScale) private var panelScale

    var body: some View {
        let count = SessionStore.approvableSafePermissionSessions(from: sessionStore.sortedSessions).count
        if count > 0 {
            let pillShape = RoundedRectangle(cornerRadius: themedRadius(12 * panelScale), style: .continuous)
            Button {
                let approved = sessionStore.approveAllSafePermissionRequests()
                if approved > 0 {
                    HapticService.shared.playNavigationTap()
                }
            } label: {
                HStack(spacing: 5) {
                    Image(systemName: "checkmark.shield")
                        .panelIcon(size: 10, weight: .semibold)
                    Text("Approve \(count) read-only")
                        .panelFont(size: 11, weight: .medium) { $0.monospacedDigit() }
                    Text(verbatim: "⇧⌘↩")
                        .panelFont(size: 9, weight: .medium)
                        .padding(.horizontal, 4)
                        .padding(.vertical, 1)
                        .background(RoundedRectangle(cornerRadius: themedRadius(4), style: .continuous).fill(NightPalette.glowInk.opacity(0.18)))
                        .accessibilityHidden(true)
                }
                .foregroundColor(NightPalette.glowInk)
                .padding(.horizontal, 10)
                .frame(height: 24 * panelScale)
                .background(pillShape.fill(NightPalette.glowInk.opacity(0.14)))
                .contentShape(pillShape)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(String(localized: "Approve \(count) read-only"))
            .accessibilityHint(String(localized: "Shortcut: Shift Command Return"))
            .padding(.bottom, 6)
        }
    }
}
