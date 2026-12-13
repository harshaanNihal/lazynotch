import SwiftUI

/// Direction B ("Masthead") type roles. Sizes are base sizes; `PanelTypography.fontScale` scales them.
/// `design == nil` means "follow the theme pack" (its design or custom family), like `panelFont`.
enum PanelTypeRole: CaseIterable {
    case headline, sessionTitle, kicker, machine, figureHero, figureStat

    var size: CGFloat {
        switch self {
        case .headline: 20
        case .sessionTitle: 16
        case .kicker: 10
        case .machine: 12
        case .figureHero: 34
        case .figureStat: 19
        }
    }

    var weight: Font.Weight {
        switch self {
        case .headline, .sessionTitle, .kicker, .figureHero, .figureStat: .semibold
        case .machine: .regular
        }
    }

    /// Headline and machine text are fixed designs that packs do not override; the kicker follows the pack.
    /// The one exception is a pack whose typography says its headlines follow it (Lab, Neo Mirai).
    var design: Font.Design? {
        switch self {
        case .headline, .sessionTitle, .figureHero, .figureStat: .serif
        case .kicker: nil
        case .machine: .monospaced
        }
    }

    /// Tracking in em; only the kicker is tracked.
    var tracking: CGFloat { self == .kicker ? 0.09 : 0 }
}

extension View {
    /// New York semibold 20 (the pack's own face in Lab and Neo Mirai): page and section headlines only.
    func panelHeadline(isNeedsYou: Bool = false) -> some View { modifier(PanelTypeModifier(role: .headline, isNeedsYou: isNeedsYou)) }

    /// New York semibold 16: the open session's name, a step under the page headline. Follows the pack like the headline.
    func panelSessionTitle() -> some View { modifier(PanelTypeModifier(role: .sessionTitle, isNeedsYou: false)) }

    /// Rounded semibold 10, uppercase, tracked. Mist Ink, or needs-you amber when `isNeedsYou`.
    func panelKicker(isNeedsYou: Bool = false) -> some View {
        modifier(PanelTypeModifier(role: .kicker, isNeedsYou: isNeedsYou))
    }

    /// New York semibold with tabular digits: the 34pt hero figure (Usage percentage, Focus clock), or the stat value
    /// (`.figureStat`, 19pt base) that a caller fits down with `size`. Colour is the caller's.
    func panelFigure(_ role: PanelTypeRole = .figureHero, size: CGFloat? = nil) -> some View {
        panelFont(size: size ?? role.size, weight: role.weight, design: role.design, tabular: true)
    }

    /// Chart axis text: 10pt medium, tabular digits, Dim Ink, no case change.
    func panelAxisLabel() -> some View {
        panelFont(size: 10, weight: .medium, tabular: true)
            .foregroundColor(TerminalColors.dimmedText)
    }

    /// SF Mono 12 in Mist Ink: paths, commands, branches, file names.
    /// `ink` overrides Mist Ink, for the needs-you ask.
    func panelMachineText(ink: Color? = nil) -> some View { modifier(PanelTypeModifier(role: .machine, isNeedsYou: false, ink: ink)) }
}

struct PanelTypeModifier: ViewModifier {
    @Environment(\.panelScale) private var panelScale
    let role: PanelTypeRole
    let isNeedsYou: Bool
    var ink: Color? = nil

    func body(content: Content) -> some View {
        let size = role.size * PanelTypography.fontScale(panelScale: panelScale)
        let followsPack = (role == .headline || role == .sessionTitle) && ThemeStore.shared.resolved.typography.headlineFollowsPack
        let base = content
            .font(PanelTypography.font(size: size, weight: role.weight, design: followsPack ? nil : role.design))
            .tracking(role.tracking * size)
        switch role {
        case .headline, .sessionTitle:
            return AnyView(
                base.monospacedDigit()
                    .foregroundStyle(isNeedsYou ? ThemeStore.shared.resolved.palette.needsYouInk : NightPalette.ink)
            )
        case .figureHero, .figureStat: return AnyView(base.monospacedDigit())
        case .kicker:
            return AnyView(base.monospacedDigit().textCase(.uppercase).foregroundStyle(isNeedsYou ? ThemeStore.shared.resolved.palette.needsYouInk : TerminalColors.secondaryText))
        case .machine: return AnyView(base.foregroundStyle(ink ?? TerminalColors.secondaryText))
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
    var isNeedsYou: Bool = false

    @Environment(\.panelScale) private var panelScale

    var body: some View {
        let ink = isNeedsYou ? ThemeStore.shared.resolved.palette.needsYouInk : TerminalColors.secondaryText
        HStack(spacing: 0) {
            Text(head).panelKicker(isNeedsYou: isNeedsYou)
            if let detail {
                Text(detail)
                    .panelFont(size: 10, weight: .semibold)
                    .tracking(0.9 * PanelTypography.fontScale(panelScale: panelScale))
                    .monospacedDigit()
                    .foregroundColor(ink)
                    .layoutPriority(1)
            }
        }
        .foregroundColor(ink)
        .lineLimit(1)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(head + (detail ?? ""))
    }
}
