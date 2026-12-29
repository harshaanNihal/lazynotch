import SwiftUI

/// A background any theme can use. Each is the drawing one pack brought, in the shown pack's colours.
enum ThemeBackdrop: String, Codable, CaseIterable, Equatable, Sendable {
    case plain, paper, stars, grid, blocks, dots, glass, horizon, scan

    var label: String {
        switch self {
        case .plain: String(localized: "Plain", comment: "A theme background: no pattern.")
        case .paper: String(localized: "Paper", comment: "A theme background: paper grain.")
        case .stars: String(localized: "Stars", comment: "A theme background.")
        case .grid: String(localized: "Grid", comment: "A theme background: thin drafting lines.")
        case .blocks: String(localized: "Blocks", comment: "A theme background: square tiles.")
        case .dots: String(localized: "Dots", comment: "A theme background: halftone dots.")
        case .glass: String(localized: "Glass", comment: "A theme background: slanted light.")
        case .horizon: String(localized: "Horizon", comment: "A theme background: a striped sun.")
        case .scan: String(localized: "Screen lines", comment: "A theme background: an old monitor's lines.")
        }
    }

    var drawing: ThemeEffect? {
        switch self {
        case .plain: nil
        case .paper: .paperGrain
        case .stars: .constellationDrift
        case .grid: .swissGrid
        case .blocks: .voltGrid
        case .dots: .stickerHalftone
        case .glass: .prismCaustic
        case .horizon: .neoHorizon
        case .scan: .phosphorRaster
        }
    }

    /// The background `pack` ships with.
    static func own(_ pack: ThemePack) -> ThemeBackdrop {
        guard let id = pack.backdrop?.id else { return .plain }
        return allCases.first { $0.drawing.map { id == $0.id || id.hasPrefix($0.id + "@") } ?? false } ?? .plain
    }

    /// The drawing for `pack`, faded where it would cost a text ink its 4.5:1. `ThemeBackdropTests` measures every mix.
    func effect(on pack: ThemePack) -> ThemeEffect? {
        guard let drawing else { return nil }
        if Self.own(pack) == self { return pack.backdrop }
        let isMeasured = Self.strength[pack.id] != nil || ThemePack.builtIn.contains { $0.id == pack.id }
        return drawing.faded(isMeasured ? Self.strength[pack.id]?[self] ?? 1 : unmeasured(isLight: ThemeTwins.isLight(pack)))
    }

    /// For a theme nobody measured: as faint as the most delicate one of its lightness needs.
    private func unmeasured(isLight: Bool) -> Double {
        let packs = isLight ? ["daylight", "linen", "sticker", "volt-paper", "swiss-signal", "quartz", "clawdius-light"]
            : ["night", "minimal-mono", "neo-mirai", "lab", "velvet", "volt-brutal", "swiss-carbon", "prism"]
        return packs.compactMap { Self.strength[$0]?[self] }.min() ?? 1
    }

    /// Measured, in steps of 0.05; a new theme needs an entry only where the test asks for one.
    private static let strength: [String: [ThemeBackdrop: Double]] = [
        "night": [.stars: 0.35, .grid: 0.75, .blocks: 0.45, .scan: 0.5],
        "daylight": [.grid: 0.7, .scan: 0.2],
        "minimal-mono": [.stars: 0.45, .grid: 0.75, .blocks: 0.5, .scan: 0.6],
        "neo-mirai": [.stars: 0.4, .grid: 0.5, .blocks: 0.5, .scan: 0.5],
        "lab": [.stars: 0.65, .grid: 0.9, .blocks: 0.85, .scan: 0.85],
        "velvet": [.stars: 0.85],
        "linen": [.grid: 0.75, .scan: 0.2],
        "sticker": [.scan: 0.3],
        "volt-brutal": [.stars: 0.9],
        "volt-paper": [.scan: 0.5],
        "swiss-signal": [.scan: 0.3],
        "swiss-carbon": [.stars: 0.8],
        "prism": [.stars: 0.6, .grid: 0.55, .blocks: 0.75, .scan: 0.8],
        "quartz": [.scan: 0.45],
        "clawdius-light": [.scan: 0.45],
    ]
}
