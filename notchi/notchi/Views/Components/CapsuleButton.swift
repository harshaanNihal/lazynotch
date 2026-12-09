import SwiftUI

/// A pill action button for confirmation cards, setup actions, and summary panels.
struct CapsuleButton: View {
    enum Kind { case primary, destructive, quiet }

    let title: LocalizedStringKey
    let kind: Kind
    let accessibilityLabel: String
    var role: ButtonRole? = nil
    var fontSize: CGFloat = 11
    var horizontalPadding: CGFloat = 10
    var verticalPadding: CGFloat = 5
    let action: () -> Void

    @Environment(\.panelScale) private var panelScale

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: themedRadius(12 * panelScale), style: .continuous)
        Button(role: role, action: action) {
            Text(title)
                .panelFont(size: fontSize, weight: kind == .quiet ? .medium : .semibold)
                .foregroundColor(ink)
                .padding(.horizontal, horizontalPadding)
                .padding(.vertical, verticalPadding)
                .background(shape.fill(fill))
                .contentShape(shape)
        }
        .buttonStyle(PressableButtonStyle())
        .accessibilityLabel(accessibilityLabel)
    }

    private var ink: Color {
        switch kind {
        case .primary: ThemeStore.shared.resolved.palette.onAliveInk
        case .destructive: NightPalette.ground
        case .quiet: TerminalColors.secondaryText
        }
    }

    private var fill: Color {
        switch kind {
        case .primary: NightPalette.glowInk
        case .destructive: TerminalColors.red
        case .quiet: TerminalColors.hoverBackground
        }
    }
}
