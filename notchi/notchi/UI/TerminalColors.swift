import SwiftUI

struct TerminalColors {
    static let green = Color(red: 0.4, green: 0.75, blue: 0.45)
    static let red = Color(red: 1.0, green: 0.3, blue: 0.3)
    static let claudeOrange = Color(red: 0.85, green: 0.47, blue: 0.34)
    static let codexAccent = Color(red: 0.4, green: 0.435, blue: 0.945)
    static let codexAccentDeep = Color(red: 0.25, green: 0.28, blue: 0.72)

    // Provider colours for charts and dots, kept off the amber family (One Amber Rule: amber means "needs you").
    // Claude reads in moon ink, Codex in its blue, Devin in teal.
    static let claudeTone = Color(red: 0.765, green: 0.788, blue: 0.902)        // #c3c9e6
    static let claudeToneDeep = Color(red: 0.506, green: 0.537, blue: 0.702)    // #8189b3
    static let devinTone = Color(red: 0.333, green: 0.761, blue: 0.82)          // #55c2d1
    static let devinToneDeep = Color(red: 0.184, green: 0.561, blue: 0.62)      // #2f8f9e

    static let claudeChartShades = [
        claudeTone,
        claudeToneDeep,
        Color(red: 0.31, green: 0.341, blue: 0.502),                            // #4f5780
    ]
    static let codexChartShades = [
        codexAccentDeep,
        codexAccent,
        Color(red: 0.62, green: 0.66, blue: 0.98),
    ]
    static let devinChartShades = [
        devinToneDeep,
        devinTone,
        Color(red: 0.624, green: 0.89, blue: 0.925),                            // #9fe3ec
    ]
    static let iMessageBlue = Color(red: 0, green: 0.478, blue: 1)
    static let bubbleLink = Color(red: 155.0 / 255.0, green: 240.0 / 255.0, blue: 255.0 / 255.0)
    static let planMode = Color(red: 72.0 / 255.0, green: 150.0 / 255.0, blue: 140.0 / 255.0)
    static let acceptEdits = Color(red: 175.0 / 255.0, green: 135.0 / 255.0, blue: 255.0 / 255.0)
    // Amber is reserved for "needs you", so Auto mode reads in secondary ink.
    static let autoMode = Color(red: 0.62, green: 0.65, blue: 0.78)
    static let bypassPermissions = Color(red: 255.0 / 255.0, green: 107.0 / 255.0, blue: 128.0 / 255.0)
    static let gitBranch = Color(red: 137.0 / 255.0, green: 220.0 / 255.0, blue: 235.0 / 255.0)
    static let pullRequest = Color(red: 94.0 / 255.0, green: 233.0 / 255.0, blue: 181.0 / 255.0).opacity(0.9)

    // Night ink: text and wells tinted toward NotchDeck's night field, never neutral grey.
    static let primaryText = NightPalette.ink
    static let secondaryText = Color(red: 0.62, green: 0.65, blue: 0.78)
    static let dimmedText = NightPalette.slate
    static let subtleBackground = NightPalette.well.opacity(0.5)
    static let hoverBackground = NightPalette.well

    static func usageColor(forPercentUsed percentUsed: Int) -> Color {
        switch percentUsed {
        case ..<50: return NightPalette.glow
        case ..<80: return NightPalette.ink
        default: return red
        }
    }
}

extension AgentProvider {
    var accentColor: Color {
        switch self {
        case .claude:
            TerminalColors.claudeTone
        case .codex:
            TerminalColors.codexAccent
        case .devin:
            TerminalColors.devinTone
        }
    }

    var deepAccentColor: Color {
        switch self {
        case .claude:
            TerminalColors.claudeToneDeep
        case .codex:
            TerminalColors.codexAccentDeep
        case .devin:
            TerminalColors.devinToneDeep
        }
    }
}
