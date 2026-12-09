import SwiftUI

/// A small pill button for confirmation cards. The accessibility label is explicit because it differs from the visible title on purpose.
struct CapsuleButton: View {
    enum Kind { case primary, destructive, quiet }

    let title: LocalizedStringKey
    let kind: Kind
    let accessibilityLabel: String
    var role: ButtonRole?
    let action: () -> Void

    var body: some View {
        Button(role: role, action: action) {
            Text(title)
                .panelFont(size: 11, weight: kind == .quiet ? .medium : .semibold)
                .foregroundColor(ink)
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(Capsule().fill(fill))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(accessibilityLabel)
    }

    private var ink: Color {
        switch kind {
        case .primary: ThemeStore.shared.resolved.palette.onAccent
        case .destructive: NightPalette.ground
        case .quiet: TerminalColors.secondaryText
        }
    }

    private var fill: Color {
        switch kind {
        case .primary: NightPalette.glow
        case .destructive: TerminalColors.red
        case .quiet: TerminalColors.hoverBackground
        }
    }
}

/// The well-coloured card that holds a confirmation message and its two buttons.
struct ConfirmationCard<Content: View>: View {
    let confirm: CapsuleButton
    let cancel: CapsuleButton
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            content
            HStack(spacing: 8) {
                confirm
                cancel
            }
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: themedRadius(8), style: .continuous).fill(NightPalette.well))
    }
}
