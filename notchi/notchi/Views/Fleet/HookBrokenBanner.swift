import SwiftUI

/// The quiet strip above live sessions when an installed provider's hooks aren't reporting.
/// Same type and spacing as `CollisionBanner`; Reconnect repairs in place (and re-checks python3).
struct HookBrokenBanner: View {
    let items: [HookHealthItem]
    let onReconnect: () -> Void
    @Environment(\.panelScale) private var panelScale

    /// "Codex", "Claude and Codex": each provider once, in the order they were found.
    static func providerNames(for items: [HookHealthItem]) -> String {
        var seen: [String] = []
        for name in items.map(\.provider.displayName) where !seen.contains(name) { seen.append(name) }
        return seen.formatted(.list(type: .and))
    }

    var body: some View {
        let names = Self.providerNames(for: items)
        HStack(spacing: 6 * panelScale) {
            Image(systemName: "exclamationmark.triangle")
                .panelIcon(size: 10, weight: .semibold)
                .foregroundColor(TerminalColors.red)
                .accessibilityHidden(true)
            Text("\(names) hooks aren't reporting")
                .panelFont(size: 11, weight: .medium)
                .foregroundColor(TerminalColors.primaryText)
                .lineLimit(1)
                .truncationMode(.tail)
                .help(items.compactMap(\.state.reason).first ?? "")
            Spacer(minLength: 6)
            PanelTextAction(title: "Reconnect", size: .small, action: onReconnect)
        }
        .padding(.vertical, 5 * panelScale)
    }
}
