import AppKit
import SwiftUI

struct ThemePalette: Equatable, Sendable {
    let bandBlack: Color
    var ground: Color
    var well: Color

    var inkPrimary: Color
    var inkSecondary: Color
    var inkDim: Color
    /// Small-text counterpart of `inkDim` (same hue, lifted to 4.5:1 on ground and well). `inkDim` stays for decoration.
    var inkDimText: Color
    var slateDeep: Color

    var aliveFill: Color
    var aliveInk: Color
    var needsYouFill: Color
    var needsYouInk: Color
    var fault: Color
    var onAccent: Color
    let onBubble: Color
    var avatarRing: Color?

    var panelTop: Color
    var panelMid: Color
    var panelBottom: Color
    /// Non-nil for Night's 5-stop gradient; nil for flat packs that transition sharply at the hardware band height.
    let panelTopLocation: Double?

    // Fixed band-safe roles for views rendered on #000000.
    var bandInk: Color
    var bandInkSecondary: Color
    var bandWell: Color
    var bandAlive: Color
    var bandNeedsYou: Color
    var bandSlate: Color
    var bandSlateDeep: Color
    let bandOnAccent: Color
    var bandFault: Color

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
    /// The user prompt bubble. Packs default to `iMessageBlue` and `onBubble`; Mono and Lab use a neutral well.
    var promptBubbleFill: Color
    var promptBubbleInk: Color
    var bubbleLink: Color
    let green: Color
    let claudeOrange: Color

    let chipWarm: Color
    let chipBlue: Color
    let chipScript: Color
    let chipGreen: Color
    let chipCyan: Color

    static let defaultBandHeight: CGFloat = 36
    /// How far the lighter band under the black band is pulled back toward the mid tone; 0.5 halves the lift.
    static let fadeLiftSoftening: CGFloat = 0.5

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
                    .init(color: panelTop.mix(with: panelMid, by: Self.fadeLiftSoftening), location: fadeLocation),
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

    /// Text or knob on an `aliveInk` fill: `onAccent` on dark packs, white on Daylight's darkened ink.
    var onAliveInk: Color {
        Self.contrastRatio(onAccent, aliveInk) >= Self.contrastRatio(onBubble, aliveInk) ? onAccent : onBubble
    }

    var subtleBackground: Color { well.opacity(0.5) }
    var hoverBackground: Color { well }

    /// The one red threshold for usage everywhere: rows, strip, hero, ring.
    static let usageCriticalPercent = 90

    func usageColor(forPercentUsed percentUsed: Int) -> Color {
        switch percentUsed {
        case ..<50: aliveInk
        case ..<Self.usageCriticalPercent: inkPrimary
        default: fault
        }
    }

    func bandUsageColor(forPercentUsed percentUsed: Int) -> Color {
        switch percentUsed {
        case ..<50: bandAlive
        case ..<Self.usageCriticalPercent: bandInk
        default: bandFault
        }
    }

    /// The Increase Contrast variant: dim and secondary text pulled toward primary ink, wells lifted until a
    /// selected well clears 1.4:1 on the ground (dim text re-checked against the new well), and a visible avatar ring.
    func increasedContrast() -> ThemePalette {
        var p = self
        func mixed(_ from: Color, _ t: Double) -> Color { Self.mix(from, inkPrimary, t) }

        var lift = 0.0
        while Self.contrastRatio(p.well, ground) < 1.4, lift < 1 {
            lift += 0.02
            p.well = mixed(well, lift)
        }
        func promoted(_ from: Color, start: Double, minimum: Double) -> Color {
            var t = start
            var candidate = mixed(from, t)
            while t < 1, min(Self.contrastRatio(candidate, ground), Self.contrastRatio(candidate, p.well)) < minimum {
                t += 0.05
                candidate = mixed(from, t)
            }
            return candidate
        }
        p.inkSecondary = promoted(inkSecondary, start: 0.6, minimum: 7)
        p.inkDimText = promoted(inkDimText, start: 0.5, minimum: 4.5)
        p.inkDim = mixed(inkDim, 0.5)
        p.avatarRing = avatarRing ?? inkPrimary
        if promptBubbleFill == well { p.promptBubbleFill = p.well }
        return p
    }

    static func mix(_ from: Color, _ to: Color, _ t: Double) -> Color {
        let a = sRGBComponents(of: from)
        let b = sRGBComponents(of: to)
        return Color(red: a.r + (b.r - a.r) * t, green: a.g + (b.g - a.g) * t, blue: a.b + (b.b - a.b) * t)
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
