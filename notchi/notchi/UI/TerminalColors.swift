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

    // Moon-ink and teal tones kept for a future theme option.
    static let claudeToneNight = Color(red: 0.765, green: 0.788, blue: 0.902)        // #c3c9e6
    static let claudeToneDeepNight = Color(red: 0.506, green: 0.537, blue: 0.702)    // #8189b3
    static let devinToneNight = Color(red: 0.333, green: 0.761, blue: 0.82)          // #55c2d1
    static let devinToneDeepNight = Color(red: 0.184, green: 0.561, blue: 0.62)      // #2f8f9e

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
    static var iMessageBlue: Color { ThemeStore.shared.resolved.palette.iMessageBlue }
    static var bubbleLink: Color { ThemeStore.shared.resolved.palette.bubbleLink }
    static var planMode: Color { ThemeStore.shared.resolved.palette.planMode }
    static var acceptEdits: Color { ThemeStore.shared.resolved.palette.acceptEdits }
    // Amber is reserved for "needs you", so Auto mode reads in secondary ink.
    static var autoMode: Color { ThemeStore.shared.resolved.palette.autoMode }
    static var bypassPermissions: Color { ThemeStore.shared.resolved.palette.bypassPermissions }
    static var gitBranch: Color { ThemeStore.shared.resolved.palette.gitBranch }
    static var pullRequest: Color { ThemeStore.shared.resolved.palette.pullRequest }

    // Night ink: text and wells tinted toward NotchDeck's night field, never neutral grey.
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
        }
    }

    var deepAccentColor: Color {
        switch self {
        case .claude:
            ThemeStore.shared.resolved.palette.claudeToneDeep
        case .codex:
            ThemeStore.shared.resolved.palette.codexToneDeep
        case .devin:
            ThemeStore.shared.resolved.palette.devinToneDeep
        }
    }
}
