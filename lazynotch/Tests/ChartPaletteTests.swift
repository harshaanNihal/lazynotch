import SwiftUI
import XCTest
@testable import lazynotch

@MainActor
final class ChartPaletteTests: XCTestCase {
    private func fresh() -> (ChartPalette, UserDefaults) {
        let d = UserDefaults(suiteName: "chart-palette-\(UUID().uuidString)")!
        return (ChartPalette(defaults: d), d)
    }

    private func same(_ a: Color, _ b: Color) -> Bool { a.hexString == b.hexString }

    func testDefaultIsBrandAndMatchesEveryPack() {
        let (c, _) = fresh()
        XCTAssertEqual(c.choice, .brand)
        for pack in ThemePack.allPacks {
            let p = pack.palette
            if ChartPalette.isLight(p) { continue }
            XCTAssertTrue(same(c.tone(for: .claude, in: p), p.claudeTone))
            XCTAssertTrue(same(c.deep(for: .claude, in: p), p.claudeToneDeep))
            XCTAssertTrue(same(c.tone(for: .codex, in: p), p.codexTone))
            XCTAssertTrue(same(c.deep(for: .codex, in: p), p.codexToneDeep))
            XCTAssertTrue(same(c.tone(for: .devin, in: p), p.devinTone))
            XCTAssertTrue(same(c.deep(for: .devin, in: p), p.devinToneDeep))
            XCTAssertTrue(same(c.tone(for: .antigravity, in: p), TerminalColors.antigravityAccent))
            XCTAssertEqual(c.shades(for: .claude, in: p).map(\.hexString), p.claudeChartShades.map(\.hexString))
            XCTAssertEqual(c.shades(for: .codex, in: p).map(\.hexString), p.codexChartShades.map(\.hexString))
            XCTAssertEqual(c.shades(for: .devin, in: p).map(\.hexString), p.devinChartShades.map(\.hexString))
            XCTAssertEqual(c.shades(for: .antigravity, in: p).map(\.hexString), TerminalColors.antigravityChartShades.map(\.hexString))
        }
    }

    func testMoonAndTealValues() {
        let (c, _) = fresh()
        c.choice = .moonAndTeal
        let p = ThemePack.night.palette
        XCTAssertEqual(c.tone(for: .claude, in: p).hexString, "#c3c9e6")
        XCTAssertEqual(c.deep(for: .claude, in: p).hexString, "#8189b3")
        XCTAssertEqual(c.tone(for: .devin, in: p).hexString, "#5bd19a")
        XCTAssertEqual(c.deep(for: .devin, in: p).hexString, "#2f9e6c")
        XCTAssertTrue(same(c.tone(for: .codex, in: p), p.codexTone))
        XCTAssertEqual(c.shades(for: .codex, in: p).map(\.hexString), p.codexChartShades.map(\.hexString))
        XCTAssertTrue(same(c.tone(for: .antigravity, in: p), TerminalColors.antigravityAccent))
    }

    func testCustomRoundTripsAndSurvivesSwitching() {
        let (c, d) = fresh()
        c.choice = .custom
        c.setCustom("#112233", for: .claude)
        c.choice = .brand
        c.choice = .custom
        XCTAssertEqual(c.tone(for: .claude).hexString, "#112233")
        let reloaded = ChartPalette(defaults: d)
        XCTAssertEqual(reloaded.choice, .custom)
        XCTAssertEqual(reloaded.tone(for: .claude).hexString, "#112233")
        XCTAssertTrue(same(reloaded.tone(for: .codex), ThemeStore.shared.resolved.palette.codexTone))
    }

    func testDeepIsThirtyPercentDarker() {
        let (c, _) = fresh()
        c.choice = .custom
        c.setCustom("#ff8040", for: .devin)
        XCTAssertEqual(c.deep(for: .devin).hexString, "#b25a2d")
        XCTAssertEqual(c.shades(for: .devin).count, 3)
    }

    func testRanksPastTheShadesStayDistinct() {
        let (c, _) = fresh()
        let shades = c.shades(for: .claude)
        XCTAssertEqual((0..<3).map { ChartPalette.shade(rank: $0, of: 3, in: shades).hexString }, shades.map(\.hexString))
        let six = (0..<6).map { ChartPalette.shade(rank: $0, of: 6, in: shades).hexString }
        XCTAssertEqual(Set(six).count, 6)
        XCTAssertEqual([six.first, six.last], [shades.first?.hexString, shades.last?.hexString])
    }

    func testSettingsKeyDefaultsToBrandAndResetClears() {
        let (c, d) = fresh()
        XCTAssertNil(d.string(forKey: AppSettings.chartPaletteKey))
        c.choice = .custom
        c.setCustom("#112233", for: .codex)
        XCTAssertTrue(c.hasCustomisation)
        c.reset()
        XCTAssertEqual(c.choice, .brand)
        XCTAssertTrue(c.customHexes.isEmpty)
        XCTAssertEqual(d.string(forKey: AppSettings.chartPaletteKey), "brand")
    }

    func testWarnsWhenSeriesClose() {
        let (c, _) = fresh()
        c.choice = .custom
        c.setCustom("#ff0000", for: .claude)
        c.setCustom("#ff1010", for: .codex)
        XCTAssertTrue(c.warnings().contains(.tooClose(.claude, .codex)))
    }

    func testMoonAndTealSeriesNeverClashInHue() {
        let (c, _) = fresh()
        c.choice = .moonAndTeal
        let clash = c.warnings(in: ThemePack.night.palette).filter {
            if case .tooClose(let a, let b) = $0 { return a == .devin || b == .devin }
            return false
        }
        XCTAssertTrue(clash.isEmpty)
    }

    func testEveryCostProviderHasAChartSeries() {
        XCTAssertEqual(Set(CostSeries.providers.map(\.key)), Set(AgentProvider.allCases.filter { !AgentProvider.optIn.contains($0) }.map(\.rawValue)))  // the opt-in agents report no cost
    }

    func testLightPacksKeepEveryChartShadeAtThreeToOne() {
        let (c, _) = fresh()
        let lightPacks = ThemePack.allPacks.map(\.palette).filter(ChartPalette.isLight)
        XCTAssertFalse(lightPacks.isEmpty)
        for choice in ChartPaletteChoice.allCases {
            c.choice = choice
            c.setCustom("#f5e7a0", for: .claude)
            for p in lightPacks {
                for series in ChartSeries.allCases {
                    for shade in c.shades(for: series, in: p) + [c.tone(for: series, in: p), c.deep(for: series, in: p)] {
                        XCTAssertGreaterThanOrEqual(ThemePalette.contrastRatio(shade, p.ground), 3.0, "\(choice) \(series)")
                    }
                    let shades = c.shades(for: series, in: p).map { ThemePalette.contrastRatio($0, p.ground) }
                    XCTAssertEqual(shades, shades.sorted(by: >))
                }
            }
        }
    }
}
