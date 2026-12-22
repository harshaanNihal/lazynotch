import Observation
import SwiftUI

enum ChartPaletteChoice: String, CaseIterable, Sendable {
    case brand, moonAndTeal, custom

    var label: String {
        switch self {
        case .brand: String(localized: "Brand")
        case .moonAndTeal: String(localized: "Moon & teal")
        case .custom: String(localized: "Custom")
        }
    }
}

/// The four series a chart can draw. Chart colours only: provider dots and question accents keep the theme's tones.
enum ChartSeries: String, CaseIterable, Sendable {
    case claude, codex, devin, antigravity

    var title: String {
        switch self {
        case .claude: String(localized: "Claude")
        case .codex: String(localized: "Codex")
        case .devin: String(localized: "Devin")
        case .antigravity: String(localized: "Antigravity")
        }
    }

    func brandTone(in p: ThemePalette) -> Color {
        switch self {
        case .claude: p.claudeTone
        case .codex: p.codexTone
        case .devin: p.devinTone
        case .antigravity: TerminalColors.antigravityAccent
        }
    }

    func brandDeep(in p: ThemePalette) -> Color {
        switch self {
        case .claude: p.claudeToneDeep
        case .codex: p.codexToneDeep
        case .devin: p.devinToneDeep
        case .antigravity: TerminalColors.antigravityChartShades[0]
        }
    }

    func brandShades(in p: ThemePalette) -> [Color] {
        switch self {
        case .claude: p.claudeChartShades
        case .codex: p.codexChartShades
        case .devin: p.devinChartShades
        case .antigravity: TerminalColors.antigravityChartShades
        }
    }

    /// The owner's parked moon-ink and teal tones; Codex and Antigravity keep their brand colours.
    var moonAndTealPair: (tone: Color, deep: Color)? {
        switch self {
        case .claude: (Color(red: 0.765, green: 0.788, blue: 0.902), Color(red: 0.506, green: 0.537, blue: 0.702))  // #c3c9e6, #8189b3
        // Seafoam rather than the parked #55c2d1 / #2f8f9e teal: that sat 1.6 degrees from Antigravity's brand teal.
        case .devin: (Color(red: 0.357, green: 0.82, blue: 0.604), Color(red: 0.184, green: 0.62, blue: 0.424))     // #5bd19a, #2f9e6c
        case .codex, .antigravity: nil
        }
    }
}

/// The colours charts draw their series in. Brand is the default and reads straight from the theme pack.
@Observable
@MainActor
final class ChartPalette {
    static let current: ChartPalette = {
        if NSClassFromString("XCTestCase") != nil {
            let suiteName = "notchdeck-tests-chart-palette"
            let defaults = UserDefaults(suiteName: suiteName) ?? .standard
            defaults.removePersistentDomain(forName: suiteName)
            return ChartPalette(defaults: defaults)
        }
        return ChartPalette()
    }()

    nonisolated deinit {}

    private let defaults: UserDefaults

    var choice: ChartPaletteChoice {
        didSet { defaults.set(choice.rawValue, forKey: AppSettings.chartPaletteKey) }
    }

    /// Series raw value to "#rrggbb". Kept when the user switches away from Custom.
    var customHexes: [String: String] {
        didSet { defaults.setEncoded(customHexes.isEmpty ? nil : customHexes, forKey: AppSettings.chartPaletteCustomKey) }
    }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        choice = defaults.string(forKey: AppSettings.chartPaletteKey).flatMap(ChartPaletteChoice.init(rawValue:)) ?? .brand
        customHexes = defaults.decoded([String: String].self, forKey: AppSettings.chartPaletteCustomKey) ?? [:]
    }

    static let deepShare = 0.3
    static let lightShare = 0.4

    static func deepened(_ c: Color) -> Color { ThemePalette.mix(c, .black, deepShare) }
    static func lightened(_ c: Color) -> Color { ThemePalette.mix(c, .white, lightShare) }

    /// Chart marks need 3:1 against the ground (WCAG 1.4.11).
    static let minimumMarkContrast = 3.05

    static func isLight(_ palette: ThemePalette) -> Bool {
        ThemePalette.contrastRatio(palette.ground, .black) > ThemePalette.contrastRatio(palette.ground, .white)
    }

    /// Dark packs draw the colour as is. Light packs get a deeper shade of the same hue, since the brand tones
    /// are tuned for dark grounds and fall to 1.1 to 2.5:1 on Daylight.
    private func readable(_ colour: Color, in palette: ThemePalette) -> Color {
        guard Self.isLight(palette) else { return colour }
        return ThemePalette.darkened(colour, against: palette.ground, targetContrast: Self.minimumMarkContrast)
    }

    func tone(for series: ChartSeries, in palette: ThemePalette = ThemeStore.shared.resolved.palette) -> Color {
        let raw: Color = switch choice {
        case .brand: series.brandTone(in: palette)
        case .moonAndTeal: series.moonAndTealPair?.tone ?? series.brandTone(in: palette)
        case .custom: customHexes[series.rawValue].flatMap { Color(hex: $0) } ?? series.brandTone(in: palette)
        }
        return readable(raw, in: palette)
    }

    func deep(for series: ChartSeries, in palette: ThemePalette = ThemeStore.shared.resolved.palette) -> Color {
        if Self.isLight(palette) { return Self.deepened(tone(for: series, in: palette)) }
        return switch choice {
        case .brand: series.brandDeep(in: palette)
        case .moonAndTeal: series.moonAndTealPair?.deep ?? series.brandDeep(in: palette)
        case .custom: customHexes[series.rawValue].flatMap { Color(hex: $0) }.map(Self.deepened) ?? series.brandDeep(in: palette)
        }
    }

    /// The colour of one rank out of `count`. Past the shades there are, the ranks spread evenly from the first to the last.
    static func shade(rank: Int, of count: Int, in shades: [Color]) -> Color {
        let last = shades.count - 1
        guard count > shades.count else { return shades[min(rank, last)] }
        let position = Double(min(rank, count - 1)) / Double(count - 1) * Double(last)
        let lower = min(Int(position), last - 1)
        return ThemePalette.mix(shades[lower], shades[lower + 1], position - Double(lower))
    }

    /// Dark to light, as the stacked-bar ranks use them.
    func shades(for series: ChartSeries, in palette: ThemePalette = ThemeStore.shared.resolved.palette) -> [Color] {
        if Self.isLight(palette) {
            // The lightest rank tops each stack, so it is the one held to 3:1 and the others go darker.
            let top = tone(for: series, in: palette)
            return [Self.deepened(top), ThemePalette.mix(top, .black, Self.deepShare / 2), top]
        }
        let derived = choice == .custom ? customHexes[series.rawValue] != nil : series.moonAndTealPair != nil && choice == .moonAndTeal
        guard derived else { return series.brandShades(in: palette) }
        let tone = tone(for: series, in: palette)
        return [deep(for: series, in: palette), tone, Self.lightened(tone)]
    }

    func setCustom(_ hex: String?, for series: ChartSeries) {
        customHexes[series.rawValue] = hex?.lowercased()
    }

    /// True when Custom holds any pick, so a reset has something to undo.
    var hasCustomisation: Bool { choice == .custom && !customHexes.isEmpty }

    func reset() {
        choice = .brand
        customHexes = [:]
    }

    /// Series pairs a viewer could not tell apart, and series too dim on the panel ground. Warn, never block.
    func warnings(in palette: ThemePalette = ThemeStore.shared.resolved.palette) -> [ChartPaletteWarning] {
        var out: [ChartPaletteWarning] = []
        let all = ChartSeries.allCases
        for (i, a) in all.enumerated() {
            let ca = tone(for: a, in: palette)
            if ThemePalette.isLowContrast(ca, on: [palette.ground], minimum: ThemePalette.minimumShapeContrast) { out.append(.unreadable(a)) }
            for b in all[(i + 1)...] where ThemePalette.huesClash(ca, tone(for: b, in: palette)) {
                out.append(.tooClose(a, b))
            }
        }
        return out
    }
}

enum ChartPaletteWarning: Equatable {
    case tooClose(ChartSeries, ChartSeries)
    case unreadable(ChartSeries)

    var message: String {
        switch self {
        case .tooClose(let a, let b): String(localized: "\(a.title) and \(b.title) are close in hue and may be hard to tell apart.")
        case .unreadable(let s): String(localized: "\(s.title) is hard to see on the panel background.")
        }
    }
}
