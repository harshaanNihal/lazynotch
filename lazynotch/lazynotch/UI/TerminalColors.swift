import SwiftUI

struct TerminalColors {
    static var green: Color { ThemeStore.shared.resolved.palette.green }
    static var red: Color { ThemeStore.shared.resolved.palette.fault }
    static var claudeOrange: Color { ThemeStore.shared.resolved.palette.claudeOrange }
    static var claudeOrangeDeep: Color { ThemeStore.shared.resolved.palette.claudeToneDeep }
    static var codexAccent: Color { ThemeStore.shared.resolved.palette.codexTone }
    static var codexAccentDeep: Color { ThemeStore.shared.resolved.palette.codexToneDeep }
    static var devinAccent: Color { ThemeStore.shared.resolved.palette.devinTone }
    static var devinAccentDeep: Color { ThemeStore.shared.resolved.palette.devinToneDeep }

    static var claudeChartShades: [Color] { ThemeStore.shared.resolved.palette.claudeChartShades }
    static var codexChartShades: [Color] { ThemeStore.shared.resolved.palette.codexChartShades }
    static var devinChartShades: [Color] { ThemeStore.shared.resolved.palette.devinChartShades }
    // Antigravity (Gemini) series: Google blue-violet, the same in every pack (a brand colour, like the chart shades).
    static let antigravityAccent = Color(red: 0.310, green: 0.765, blue: 0.843)  // #4FC3D7, Google teal (owner choice)
    static let antigravityChartShades = [
        Color(red: 0.18, green: 0.56, blue: 0.64),
        antigravityAccent,
        Color(red: 0.66, green: 0.88, blue: 0.92),
    ]
    // Cursor's dot: a neutral slate, the same in every pack, well away from the needs-you amber.
    static let cursorAccent = Color(red: 0.608, green: 0.639, blue: 0.722)  // #9BA3B8
    static let opencodeAccent = Color(red: 0.812, green: 0.808, blue: 0.788)  // #CFCEC9
    static let geminiAccent = Color(red: 0.541, green: 0.706, blue: 0.973)  // #8AB4F8
    static let copilotAccent = Color(red: 0.702, green: 0.616, blue: 0.859)  // #B39DDB
    static var iMessageBlue: Color { ThemeStore.shared.resolved.palette.iMessageBlue }
    static var planMode: Color { ThemeStore.shared.resolved.palette.planMode }
    static var acceptEdits: Color { ThemeStore.shared.resolved.palette.acceptEdits }
    // Amber is reserved for "needs you", so Auto mode reads in secondary ink.
    static var autoMode: Color { ThemeStore.shared.resolved.palette.autoMode }
    static var bypassPermissions: Color { ThemeStore.shared.resolved.palette.bypassPermissions }
    static var gitBranch: Color { ThemeStore.shared.resolved.palette.gitBranch }
    static var pullRequest: Color { ThemeStore.shared.resolved.palette.pullRequest }

    // Night ink: text and wells tinted toward lazyNotch's night field, never neutral grey.
    static var primaryText: Color { ThemeStore.shared.resolved.palette.inkPrimary }
    static var secondaryText: Color { ThemeStore.shared.resolved.palette.inkSecondary }
    static var dimmedText: Color { ThemeStore.shared.resolved.palette.inkDimText }
    static var subtleBackground: Color { ThemeStore.shared.resolved.palette.subtleBackground }
    static var hoverBackground: Color { ThemeStore.shared.resolved.palette.hoverBackground }

    static func usageColor(forPercentUsed percentUsed: Int) -> Color {
        ThemeStore.shared.resolved.palette.usageColor(forPercentUsed: percentUsed)
    }
}

extension AgentProvider {
    var accentColor: Color {
        switch self {
        case .claude:
            ThemeStore.shared.resolved.palette.claudeTone
        case .codex:
            ThemeStore.shared.resolved.palette.codexTone
        case .devin:
            ThemeStore.shared.resolved.palette.devinTone
        case .cursor:
            TerminalColors.cursorAccent
        case .opencode:
            TerminalColors.opencodeAccent
        case .gemini:
            TerminalColors.geminiAccent
        case .copilot:
            TerminalColors.copilotAccent
        case .antigravity:
            TerminalColors.antigravityAccent
        }
    }
}

extension AgentProvider {
    /// The provider's dot in usage strips and the ring, darkened on light palettes so it keeps its contrast.
    @MainActor
    var dotColor: Color {
        let palette = ThemeStore.shared.resolved.palette
        guard ChartPalette.isLight(palette) else { return accentColor }
        return ThemePalette.darkened(accentColor, against: palette.ground, targetContrast: ChartPalette.minimumMarkContrast)
    }
}
