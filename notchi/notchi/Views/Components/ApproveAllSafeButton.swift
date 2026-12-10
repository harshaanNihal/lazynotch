import SwiftUI

/// The pill that approves every read-only permission request at once; absent when none is waiting.
struct ApproveAllSafeButton: View {
    let sessionStore: SessionStore
    @Environment(\.panelScale) private var panelScale
    @State private var isHovered = false

    var body: some View {
        let count = SessionStore.approvableSafePermissionSessions(from: sessionStore.sortedSessions).count
        if count > 0 {
            // Daylight's ink drops under 4.5:1 on a 14% wash of itself, so light packs wash lighter and outline the key hint.
            let light = ThemeStore.shared.resolved.colorScheme == .light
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
                        .panelFont(size: 11, weight: isHovered ? .semibold : .medium) { $0.monospacedDigit() }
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
                }
                .foregroundColor(NightPalette.glowInk)
                .padding(.horizontal, 8 * panelScale)
                .frame(height: 24 * panelScale)
                .background(pillShape.fill(isHovered ? NightPalette.well : .clear))
                .contentShape(pillShape)
            }
            .buttonStyle(.plain)
            .onHover { isHovered = $0 }
            .padding(.leading, -8 * panelScale)
            .accessibilityLabel(String(localized: "Approve \(count) read-only"))
            .accessibilityHint(String(localized: "Shortcut: Shift Command Return"))
            .padding(.bottom, 6)
        }
    }
}
