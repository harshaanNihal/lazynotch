import AppKit
import SwiftUI

struct ThemePalette: Equatable, Sendable {
    let bandBlack: Color
    let ground: Color
    let groundLift: Color
    let well: Color

    let inkPrimary: Color
    let inkSecondary: Color
    let inkDim: Color
    /// Small-text counterpart of `inkDim` (same hue, lifted to 4.5:1 on ground and well). `inkDim` stays for decoration.
    let inkDimText: Color
    let slateDeep: Color

    var aliveFill: Color
    var aliveInk: Color
    let needsYouFill: Color
    let needsYouInk: Color
    let fault: Color
    let onAccent: Color
    let onBubble: Color
    let avatarRing: Color?

    let panelTop: Color
    let panelMid: Color
    let panelBottom: Color
    /// Non-nil for Night's 5-stop gradient; nil for flat packs that transition sharply at the hardware band height.
    let panelTopLocation: Double?

    // Fixed band-safe roles for views rendered on #000000.
    let bandInk: Color
    let bandInkSecondary: Color
    let bandWell: Color
    let bandAlive: Color
    let bandNeedsYou: Color
    let bandSlate: Color
    let bandSlateDeep: Color
    let bandOnAccent: Color
    let bandFault: Color

    // Provider and chart tones.
    let claudeTone: Color
    let claudeToneDeep: Color
    let claudeChartShades: [Color]
    let codexTone: Color
    let codexToneDeep: Color
    let codexChartShades: [Color]
    let devinTone: Color
    let devinToneDeep: Color
    let devinChartShades: [Color]

    // Mode, badge, bubble, and file chip roles.
    let planMode: Color
    let acceptEdits: Color
    let autoMode: Color
    let bypassPermissions: Color
    let gitBranch: Color
    let pullRequest: Color
    let iMessageBlue: Color
    let bubbleLink: Color
    let green: Color
    let claudeOrange: Color

    let chipWarm: Color
    let chipBlue: Color
    let chipScript: Color
    let chipGreen: Color
    let chipCyan: Color

    static let defaultBandHeight: CGFloat = 36

    func panelBandStop(bandHeight: CGFloat = defaultBandHeight, panelHeight: CGFloat) -> Double {
        guard panelHeight > 0 else { return 0.08 }
        return min(1, max(0, Double(bandHeight / panelHeight)))
    }

    func panelBackground(bandHeight: CGFloat = defaultBandHeight, panelHeight: CGFloat) -> LinearGradient {
        if let fadeLocation = panelTopLocation {
            return LinearGradient(
                stops: [
                    .init(color: bandBlack, location: 0),
                    .init(color: bandBlack, location: 0.08),
                    .init(color: panelTop, location: fadeLocation),
                    .init(color: panelMid, location: 0.55),
                    .init(color: panelBottom, location: 1),
                ],
                startPoint: .top,
                endPoint: .bottom
            )
        }
        let stop = panelBandStop(bandHeight: bandHeight, panelHeight: panelHeight)
        return LinearGradient(
            stops: [
                .init(color: bandBlack, location: 0),
                .init(color: bandBlack, location: stop),
                .init(color: panelTop, location: stop),
                .init(color: panelBottom, location: 1),
            ],
            startPoint: .top,
            endPoint: .bottom
        )
    }

    var subtleBackground: Color { well.opacity(0.5) }
    var hoverBackground: Color { well }

    func usageColor(forPercentUsed percentUsed: Int) -> Color {
        switch percentUsed {
        case ..<50: aliveInk
        case ..<80: inkPrimary
        default: fault
        }
    }

    func bandUsageColor(forPercentUsed percentUsed: Int) -> Color {
        switch percentUsed {
        case ..<50: bandAlive
        case ..<80: bandInk
        default: bandFault
        }
    }

    // MARK: - Contrast helpers

    static func sRGBComponents(of color: Color) -> (r: Double, g: Double, b: Double) {
        let nsColor = NSColor(color).usingColorSpace(.sRGB) ?? NSColor(color)
        return (Double(nsColor.redComponent), Double(nsColor.greenComponent), Double(nsColor.blueComponent))
    }

    static func relativeLuminance(of color: Color) -> Double {
        let (r, g, b) = sRGBComponents(of: color)
        func linearize(_ channel: Double) -> Double {
            channel <= 0.03928 ? channel / 12.92 : pow((channel + 0.055) / 1.055, 2.4)
        }
        return 0.2126 * linearize(r) + 0.7152 * linearize(g) + 0.0722 * linearize(b)
    }

    static func contrastRatio(_ first: Color, _ second: Color) -> Double {
        let l1 = relativeLuminance(of: first)
        let l2 = relativeLuminance(of: second)
        let lighter = max(l1, l2)
        let darker = min(l1, l2)
        return (lighter + 0.05) / (darker + 0.05)
    }

    /// Mixes `color` toward black until its WCAG contrast against `background` meets `targetContrast`.
    static func darkened(_ color: Color, against background: Color, targetContrast: Double) -> Color {
        let (r, g, b) = sRGBComponents(of: color)
        for step in 0...100 {
            let factor = 1.0 - Double(step) / 100.0
            let candidate = Color(red: r * factor, green: g * factor, blue: b * factor)
            if contrastRatio(candidate, background) >= targetContrast {
                return candidate
            }
        }
        return Color(red: 0, green: 0, blue: 0)
    }
}
