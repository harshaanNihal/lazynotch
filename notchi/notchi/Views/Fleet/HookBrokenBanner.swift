import SwiftUI

/// The quiet strip above live sessions when an installed provider's hooks aren't reporting.
/// Same type and spacing as `CollisionBanner`; Reconnect repairs in place (and re-checks python3).
struct HookBrokenBanner: View {
    let items: [HookHealthItem]
    let onReconnect: () -> Void
    /// Opens Settings › Providers, where the missing Command Line Tools are explained.
    let onSetUp: () -> Void
    @Environment(\.panelScale) private var panelScale

    /// "Codex", "Claude and Codex": each provider once, in the order they were found.
    static func providerNames(for items: [HookHealthItem]) -> String {
        var seen: [String] = []
        for name in items.map(\.provider.displayName) where !seen.contains(name) { seen.append(name) }
        return seen.formatted(.list(type: .and))
    }

    /// Without python3 the hooks can't run and Reconnect can't fix it, so the banner points to Providers instead.
    enum Content: Equatable {
        case hooksNotReporting
        case commandLineToolsMissing
    }

    static func content(for items: [HookHealthItem]) -> Content {
        items.contains(where: \.isPythonMissing) ? .commandLineToolsMissing : .hooksNotReporting
    }

    var body: some View {
        let names = Self.providerNames(for: items)
        let content = Self.content(for: items)
        HStack(spacing: 6 * panelScale) {
            Image(systemName: "exclamationmark.triangle")
                .panelIcon(size: 10, weight: .semibold)
                .foregroundColor(TerminalColors.red)
                .accessibilityHidden(true)
            Text(content == .commandLineToolsMissing
                 ? String(localized: "Command Line Tools missing: hooks can't run")
                 : String(localized: "\(names) hooks aren't reporting"))
                .panelFont(size: 11, weight: .medium)
                .foregroundColor(TerminalColors.primaryText)
                .lineLimit(1)
                .truncationMode(.tail)
                .help(items.compactMap(\.state.reason).first ?? "")
            Spacer(minLength: 6)
            if content == .commandLineToolsMissing {
                PanelTextAction(title: "Set up", size: .small, action: onSetUp)
            } else {
                PanelTextAction(title: "Reconnect", size: .small, action: onReconnect)
            }
        }
        .padding(.vertical, 5 * panelScale)
    }
}
