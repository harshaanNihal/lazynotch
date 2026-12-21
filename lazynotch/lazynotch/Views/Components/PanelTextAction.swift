import SwiftUI

/// A calm text action: semibold, no pill, underlined (or welled) on hover, with an optional icon.
/// Every text button in the panel is this one, so the hover affordance never drifts.
struct PanelTextAction<Trailing: View>: View {
    let title: LocalizedStringKey
    var icon: String? = nil
    var role: PanelTextActionRole = .normal
    var size: PanelTextActionSize = .regular
    var hover: PanelTextActionHover = .underline
    /// SF Mono at the machine role, for paths and folder names.
    var machine = false
    var accessibilityLabel: String? = nil
    @ViewBuilder var trailing: () -> Trailing
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            PanelTextActionLabel(title: title, icon: icon, role: role, size: size, hover: hover, machine: machine, trailing: trailing)
        }
        .buttonStyle(PressableButtonStyle())
        .accessibilityLabel(accessibilityLabel.map { Text($0) } ?? Text(title))
    }
}

extension PanelTextAction where Trailing == EmptyView {
    init(
        title: LocalizedStringKey, icon: String? = nil, role: PanelTextActionRole = .normal, size: PanelTextActionSize = .regular,
        hover: PanelTextActionHover = .underline, machine: Bool = false, accessibilityLabel: String? = nil, action: @escaping () -> Void
    ) {
        self.init(title: title, icon: icon, role: role, size: size, hover: hover, machine: machine, accessibilityLabel: accessibilityLabel,
                  trailing: { EmptyView() }, action: action)
    }
}

enum PanelTextActionRole {
    /// Moon Ink.
    case normal
    /// Mist Ink, Moon Ink on hover: secondary actions.
    case quiet
    /// Firefly lime: the page's main action.
    case alive
    /// Fault red.
    case destructive
    /// Needs-you amber.
    case needsYou
}

enum PanelTextActionSize {
    case regular, small, tiny, kicker

    var points: CGFloat {
        switch self {
        case .regular: 12
        case .small, .kicker: 11
        case .tiny: 10
        }
    }
}

enum PanelTextActionHover { case underline, well }

/// The look alone, for labels a `Menu` or another control owns.
struct PanelTextActionLabel<Trailing: View>: View {
    let title: LocalizedStringKey
    var icon: String? = nil
    var role: PanelTextActionRole = .normal
    var size: PanelTextActionSize = .regular
    var hover: PanelTextActionHover = .underline
    var machine = false
    /// Set for text that must not run through Markdown or the string catalogue, such as an agent's option label.
    var verbatim: String? = nil
    /// Takes the width it is given and wraps, for text of any length.
    var wraps = false
    @ViewBuilder var trailing: () -> Trailing
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.panelScale) private var panelScale
    @State private var isHovered = false

    private var color: Color {
        guard isEnabled else { return TerminalColors.dimmedText }
        switch role {
        case .normal: return TerminalColors.primaryText
        case .quiet: return isHovered ? TerminalColors.primaryText : TerminalColors.secondaryText
        case .alive: return NightPalette.glowInk
        case .destructive: return TerminalColors.red
        case .needsYou: return ThemeStore.shared.resolved.palette.needsYouInk
        }
    }

    var body: some View {
        let lit = isHovered && isEnabled
        HStack(spacing: 6) {
            if let icon { Image(systemName: icon).panelIcon(size: size.points - 1, weight: .semibold) }
            let text = verbatim.map { Text(verbatim: $0) } ?? Text(title)
            if size == .kicker {
                text.panelKicker()
            } else if machine {
                text.panelMachineText()
            } else {
                text.panelFont(size: size.points, weight: .semibold)
            }
            trailing()
        }
        .underline(lit && hover == .underline)
        .foregroundColor(color)
        .lineLimit(wraps ? nil : 1)
        .multilineTextAlignment(.leading)
        .fixedSize(horizontal: !wraps, vertical: true)
        .padding(.horizontal, hover == .well ? 8 * panelScale : 0)
        .frame(minHeight: hover == .well ? 24 * panelScale : nil)
        .background(
            RoundedRectangle(cornerRadius: themedRadius(6), style: .continuous)
                .fill(lit && hover == .well ? NightPalette.well : .clear)
        )
        .widenHitArea(h: 4, v: 5)
        .onHover { isHovered = $0 }
    }
}

extension PanelTextActionLabel where Trailing == EmptyView {
    init(
        title: LocalizedStringKey, icon: String? = nil, role: PanelTextActionRole = .normal, size: PanelTextActionSize = .regular,
        hover: PanelTextActionHover = .underline, machine: Bool = false
    ) {
        self.init(title: title, icon: icon, role: role, size: size, hover: hover, machine: machine, trailing: { EmptyView() })
    }
}
