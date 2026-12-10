import SwiftUI

/// Direction B ("Masthead") type roles. Sizes are base sizes; `PanelTypography.fontScale` scales them.
/// `design == nil` means "follow the theme pack" (its design or custom family), like `panelFont`.
enum PanelTypeRole: CaseIterable {
    case headline, kicker, machine

    var size: CGFloat {
        switch self {
        case .headline: 20
        case .kicker: 10
        case .machine: 12
        }
    }

    var weight: Font.Weight {
        switch self {
        case .headline, .kicker: .semibold
        case .machine: .regular
        }
    }

    /// Headline and machine text are fixed designs that packs do not override; the kicker follows the pack.
    var design: Font.Design? {
        switch self {
        case .headline: .serif
        case .kicker: nil
        case .machine: .monospaced
        }
    }

    /// Tracking in em; only the kicker is tracked.
    var tracking: CGFloat { self == .kicker ? 0.09 : 0 }
}

extension View {
    /// New York semibold 20: page and section headlines only.
    func panelHeadline(isNeedsYou: Bool = false) -> some View { modifier(PanelTypeModifier(role: .headline, isNeedsYou: isNeedsYou)) }

    /// Rounded semibold 10, uppercase, tracked. Mist Ink, or needs-you amber when `isNeedsYou`.
    func panelKicker(isNeedsYou: Bool = false) -> some View {
        modifier(PanelTypeModifier(role: .kicker, isNeedsYou: isNeedsYou))
    }

    /// SF Mono 12 in Mist Ink: paths, commands, branches, file names.
    func panelMachineText() -> some View { modifier(PanelTypeModifier(role: .machine, isNeedsYou: false)) }
}

struct PanelTypeModifier: ViewModifier {
    @Environment(\.panelScale) private var panelScale
    let role: PanelTypeRole
    let isNeedsYou: Bool

    func body(content: Content) -> some View {
        let size = role.size * PanelTypography.fontScale(panelScale: panelScale)
        let base = content
            .font(PanelTypography.font(size: size, weight: role.weight, design: role.design))
            .tracking(role.tracking * size)
        switch role {
        case .headline: return AnyView(base.foregroundStyle(isNeedsYou ? NightPalette.needsYou : NightPalette.ink))
        case .kicker:
            return AnyView(base.textCase(.uppercase).foregroundStyle(isNeedsYou ? NightPalette.needsYou : TerminalColors.secondaryText))
        case .machine: return AnyView(base.foregroundStyle(TerminalColors.secondaryText))
        }
    }
}

/// Headline with the VoiceOver heading trait.
struct PanelHeadline: View {
    let text: String
    init(_ text: String) { self.text = text }
    var body: some View { Text(text).panelHeadline().accessibilityAddTraits(.isHeader) }
}

/// A kicker whose word part is uppercase and whose detail ("0m", "13h", "6d ago") keeps its case,
/// so units can't read as millions or months.
struct PanelKickerLine: View {
    let head: String
    var detail: String? = nil

    var body: some View {
        HStack(spacing: 0) {
            Text(head).panelKicker()
            if let detail {
                Text(detail)
                    .panelFont(size: 10, weight: .semibold)
                    .tracking(0.9)
                    .monospacedDigit()
                    .layoutPriority(1)
            }
        }
        .foregroundColor(TerminalColors.secondaryText)
        .lineLimit(1)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(head + (detail ?? ""))
    }
}
