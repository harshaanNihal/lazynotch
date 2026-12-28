import AppKit
import SwiftUI
import XCTest
@testable import lazynotch

@MainActor
final class ThemeTests: XCTestCase {
    private func sRGB(_ color: Color) throws -> (r: Double, g: Double, b: Double, a: Double) {
        let converted = try XCTUnwrap(NSColor(color).usingColorSpace(.sRGB))
        return (
            Double(converted.redComponent),
            Double(converted.greenComponent),
            Double(converted.blueComponent),
            Double(converted.alphaComponent)
        )
    }

    private func rgb(_ color: Color) throws -> (r: Double, g: Double, b: Double) {
        let c = try sRGB(color)
        return (c.r, c.g, c.b)
    }

    private func assertColor(
        _ actual: Color,
        equals expected: (r: Double, g: Double, b: Double),
        accuracy: Double = 0.002,
        file: StaticString = #filePath,
        line: UInt = #line
    ) throws {
        let c = try sRGB(actual)
        XCTAssertEqual(c.r, expected.r, accuracy: accuracy, "red mismatch", file: file, line: line)
        XCTAssertEqual(c.g, expected.g, accuracy: accuracy, "green mismatch", file: file, line: line)
        XCTAssertEqual(c.b, expected.b, accuracy: accuracy, "blue mismatch", file: file, line: line)
    }

    /// WCAG 2.1 relative luminance using sRGB components.
    private func wcagLuminance(_ color: Color) throws -> Double {
        let c = try sRGB(color)
        func linearize(_ v: Double) -> Double {
            v <= 0.03928 ? v / 12.92 : pow((v + 0.055) / 1.055, 2.4)
        }
        return 0.2126 * linearize(c.r) + 0.7152 * linearize(c.g) + 0.0722 * linearize(c.b)
    }

    private func wcagContrast(_ first: Color, _ second: Color) throws -> Double {
        let l1 = try wcagLuminance(first)
        let l2 = try wcagLuminance(second)
        return (max(l1, l2) + 0.05) / (min(l1, l2) + 0.05)
    }

    private func hueDegrees(_ color: Color) throws -> (hue: Double, saturation: Double) {
        let c = try sRGB(color)
        let maxC = max(c.r, c.g, c.b)
        let minC = min(c.r, c.g, c.b)
        let delta = maxC - minC
        let saturation = maxC == 0 ? 0 : delta / maxC
        guard delta > 0.0001 else { return (0, 0) }
        let rawHue: Double
        if maxC == c.r {
            rawHue = ((c.g - c.b) / delta).truncatingRemainder(dividingBy: 6)
        } else if maxC == c.g {
            rawHue = (c.b - c.r) / delta + 2
        } else {
            rawHue = (c.r - c.g) / delta + 4
        }
        let degrees = rawHue * 60
        return (degrees < 0 ? degrees + 360 : degrees, saturation)
    }

    private func hueDistance(_ a: Double, _ b: Double) -> Double {
        let diff = abs(a - b).truncatingRemainder(dividingBy: 360)
        return min(diff, 360 - diff)
    }

    // MARK: - Night pinned

    func testNightPaletteMatchesExactBaselineValues() throws {
        let night = ThemePack.night
        let p = night.palette

        try assertColor(p.bandBlack, equals: (0, 0, 0))
        try assertColor(p.ground, equals: (0.039, 0.051, 0.102))
        try assertColor(p.well, equals: (0.086, 0.110, 0.212))
        try assertColor(p.inkPrimary, equals: (0.902, 0.910, 0.949))
        try assertColor(p.inkSecondary, equals: (0.62, 0.65, 0.78))
        try assertColor(p.inkDim, equals: (0.427, 0.455, 0.6))
        try assertColor(p.inkDimText, equals: (126.0 / 255.0, 132.0 / 255.0, 165.0 / 255.0))
        try assertColor(p.slateDeep, equals: (0.227, 0.259, 0.4))
        try assertColor(p.aliveFill, equals: (0.914, 0.969, 0.631))
        try assertColor(p.aliveInk, equals: (0.914, 0.969, 0.631))
        try assertColor(p.needsYouFill, equals: (1.0, 0.706, 0.329))
        try assertColor(p.needsYouInk, equals: (1.0, 0.706, 0.329))
        try assertColor(p.fault, equals: (1.0, 0.3, 0.3))
        try assertColor(p.onAccent, equals: (0.039, 0.051, 0.102))
        try assertColor(p.onBubble, equals: (0.902, 0.910, 0.949))
        try assertColor(p.panelTop, equals: (0.078, 0.102, 0.2))
        try assertColor(p.panelMid, equals: (0.039, 0.051, 0.102))
        try assertColor(p.panelBottom, equals: (0.02, 0.024, 0.047))
        XCTAssertEqual(p.panelTopLocation, 0.2)
        XCTAssertNil(p.avatarRing)

        // Band-safe roles on #000000 match Night's baseline values.
        try assertColor(p.bandInk, equals: (0.902, 0.910, 0.949))
        try assertColor(p.bandInkSecondary, equals: (0.62, 0.65, 0.78))
        try assertColor(p.bandWell, equals: (0.086, 0.110, 0.212))
        try assertColor(p.bandAlive, equals: (0.914, 0.969, 0.631))
        try assertColor(p.bandNeedsYou, equals: (1.0, 0.706, 0.329))
        try assertColor(p.bandSlate, equals: (0.427, 0.455, 0.6))
        try assertColor(p.bandSlateDeep, equals: (0.227, 0.259, 0.4))
        try assertColor(p.bandOnAccent, equals: (0.039, 0.051, 0.102))
        try assertColor(p.bandFault, equals: (1.0, 0.3, 0.3))

        try assertColor(p.claudeTone, equals: (0.85, 0.47, 0.34))
        try assertColor(p.claudeToneDeep, equals: (0.78, 0.36, 0.19))
        XCTAssertEqual(p.claudeChartShades.count, 3)
        try assertColor(p.claudeChartShades[0], equals: (0.78, 0.36, 0.19))
        try assertColor(p.claudeChartShades[1], equals: (0.86, 0.52, 0.37))
        try assertColor(p.claudeChartShades[2], equals: (0.95, 0.70, 0.52))

        try assertColor(p.codexTone, equals: (0.4, 0.435, 0.945))
        try assertColor(p.codexToneDeep, equals: (0.25, 0.28, 0.72))
        XCTAssertEqual(p.codexChartShades.count, 3)
        try assertColor(p.codexChartShades[0], equals: (0.25, 0.28, 0.72))
        try assertColor(p.codexChartShades[1], equals: (0.4, 0.435, 0.945))
        try assertColor(p.codexChartShades[2], equals: (0.62, 0.66, 0.98))

        try assertColor(p.devinTone, equals: (0.96, 0.8, 0.26))
        try assertColor(p.devinToneDeep, equals: (0.8, 0.62, 0.1))
        XCTAssertEqual(p.devinChartShades.count, 3)
        try assertColor(p.devinChartShades[0], equals: (0.8, 0.62, 0.1))
        try assertColor(p.devinChartShades[1], equals: (0.96, 0.8, 0.26))
        try assertColor(p.devinChartShades[2], equals: (0.99, 0.9, 0.58))

        XCTAssertEqual(night.typography.design, .rounded)
        XCTAssertNil(night.typography.customFamily)
        XCTAssertEqual(night.avatar, .glow)
        XCTAssertEqual(night.corners, .round)
        XCTAssertEqual(night.motion, .lively)
        XCTAssertEqual(night.glow, .soft)
        XCTAssertNil(night.colorScheme)
        XCTAssertEqual(CornerStyle.round.radius(8), 8)
    }

    func testFixedPointBlackBandStopsAndColorSchemePerPack() {
        XCTAssertNil(ThemePack.night.colorScheme)
        XCTAssertEqual(ThemePack.daylight.colorScheme, .light)
        XCTAssertNil(ThemePack.minimalMono.colorScheme)
        XCTAssertNil(ThemePack.neoMirai.colorScheme)

        for pack in [ThemePack.daylight, ThemePack.minimalMono, ThemePack.neoMirai, ThemePack.lab, ThemePack.fern] {
            XCTAssertNil(pack.palette.panelTopLocation, "\(pack.id) uses fixed-point band stop")
            XCTAssertEqual(pack.palette.panelBandStop(bandHeight: 36, panelHeight: 450), 36.0 / 450.0, accuracy: 0.0001)
            XCTAssertEqual(pack.palette.panelBandStop(bandHeight: 36, panelHeight: 600), 36.0 / 600.0, accuracy: 0.0001)
            XCTAssertEqual(pack.palette.panelBandStop(bandHeight: 24, panelHeight: 450), 24.0 / 450.0, accuracy: 0.0001)
        }
    }

    func testAllPacksKeepBrandChartTonesByDefault() {
        let night = ThemePack.night.palette
        for pack in ThemePack.allPacks {
            XCTAssertEqual(pack.palette.claudeTone, night.claudeTone, "\(pack.id) claudeTone")
            XCTAssertEqual(pack.palette.claudeToneDeep, night.claudeToneDeep, "\(pack.id) claudeToneDeep")
            XCTAssertEqual(pack.palette.claudeChartShades, night.claudeChartShades, "\(pack.id) claudeChartShades")
            XCTAssertEqual(pack.palette.codexTone, night.codexTone, "\(pack.id) codexTone")
            XCTAssertEqual(pack.palette.codexToneDeep, night.codexToneDeep, "\(pack.id) codexToneDeep")
            XCTAssertEqual(pack.palette.codexChartShades, night.codexChartShades, "\(pack.id) codexChartShades")
            XCTAssertEqual(pack.palette.devinTone, night.devinTone, "\(pack.id) devinTone")
            XCTAssertEqual(pack.palette.devinToneDeep, night.devinToneDeep, "\(pack.id) devinToneDeep")
            XCTAssertEqual(pack.palette.devinChartShades, night.devinChartShades, "\(pack.id) devinChartShades")
        }
    }

    // MARK: - Resolution

    func testOverridesReplaceOnlyTheirSlotsAndNeverChangeGroundOrInk() {
        let base = ThemePack.neoMirai
        let overrides = ThemeOverrides(
            avatar: .orb,
            accent: .mint,
            fontDesign: .serif,
            corners: .round,
            motion: .still,
            glow: .bright,
            layout: .standard
        )

        let resolved = ResolvedTheme.resolve(pack: base, overrides: overrides)

        XCTAssertEqual(resolved.avatar, .orb)
        XCTAssertEqual(resolved.typography.design, .serif)
        XCTAssertNil(resolved.typography.customFamily)
        XCTAssertEqual(resolved.corners, .round)
        XCTAssertEqual(resolved.motion, .still)
        XCTAssertEqual(resolved.glow, .bright)

        // Ground and inks never change under overrides.
        XCTAssertEqual(resolved.palette.ground, base.palette.ground)
        XCTAssertEqual(resolved.palette.well, base.palette.well)
        XCTAssertEqual(resolved.palette.inkPrimary, base.palette.inkPrimary)
        XCTAssertEqual(resolved.palette.inkSecondary, base.palette.inkSecondary)
        XCTAssertEqual(resolved.palette.inkDim, base.palette.inkDim)
        XCTAssertEqual(resolved.palette.needsYouFill, base.palette.needsYouFill)
        XCTAssertEqual(resolved.palette.needsYouInk, base.palette.needsYouInk)

        // Accent override replaces only the alive slots, including the closed-notch band's own twin.
        XCTAssertEqual(resolved.palette.aliveFill, AccentChoice.mint.fill)
        XCTAssertEqual(resolved.palette.aliveInk, AccentChoice.mint.fill)
        XCTAssertEqual(resolved.palette.bandAlive, AccentChoice.mint.fill)
    }

    func testPartialOverrideKeepsPackDefaultsForUnsetFields() {
        let base = ThemePack.daylight
        let resolved = ResolvedTheme.resolve(pack: base, overrides: ThemeOverrides(accent: .glacier))

        XCTAssertEqual(resolved.avatar, base.avatar)
        XCTAssertEqual(resolved.corners, base.corners)
        XCTAssertEqual(resolved.motion, base.motion)
        XCTAssertEqual(resolved.glow, base.glow)
        XCTAssertEqual(resolved.typography, base.typography)
        XCTAssertEqual(resolved.palette.aliveFill, AccentChoice.glacier.fill)
        XCTAssertNotEqual(resolved.palette.aliveInk, AccentChoice.glacier.fill)
    }

    // MARK: - Contrast

    func testDaylightContrastMatchesLiteralExpectedColors() throws {
        let daylight = ThemePack.daylight.palette
        let expectedGround = Color(red: 238.0 / 255.0, green: 242.0 / 255.0, blue: 249.0 / 255.0)
        let expectedWell = Color(red: 220.0 / 255.0, green: 227.0 / 255.0, blue: 240.0 / 255.0)
        let expectedInkPrimary = Color(red: 18.0 / 255.0, green: 26.0 / 255.0, blue: 48.0 / 255.0)
        let expectedInkSecondary = Color(red: 70.0 / 255.0, green: 80.0 / 255.0, blue: 112.0 / 255.0)
        let expectedAliveInk = Color(red: 0.3741, green: 0.4125, blue: 0.0404)
        let expectedNeedsYouInk = Color(red: 0.5478, green: 0.3479, blue: 0.0078)

        try assertColor(daylight.ground, equals: (0.933, 0.949, 0.976))
        try assertColor(daylight.well, equals: (0.863, 0.890, 0.941))
        try assertColor(daylight.inkPrimary, equals: (0.071, 0.102, 0.188))
        try assertColor(daylight.inkSecondary, equals: (0.275, 0.314, 0.439))
        try assertColor(daylight.aliveFill, equals: (0.914, 0.969, 0.631))
        try assertColor(daylight.aliveInk, equals: (0.3741, 0.4125, 0.0404))
        try assertColor(daylight.needsYouFill, equals: (1.0, 0.706, 0.329))
        try assertColor(daylight.needsYouInk, equals: (0.5478, 0.3479, 0.0078))
        try assertColor(daylight.fault, equals: (0.7632, 0.1167, 0.1451))
        try assertColor(try XCTUnwrap(daylight.avatarRing), equals: (0.071, 0.102, 0.188))

        XCTAssertGreaterThanOrEqual(try wcagContrast(expectedInkPrimary, expectedGround), 4.5)
        XCTAssertGreaterThanOrEqual(try wcagContrast(expectedInkPrimary, expectedWell), 4.5)
        XCTAssertGreaterThanOrEqual(try wcagContrast(expectedInkSecondary, expectedGround), 4.5)
        XCTAssertGreaterThanOrEqual(try wcagContrast(expectedInkSecondary, expectedWell), 4.5)
        XCTAssertGreaterThanOrEqual(try wcagContrast(expectedAliveInk, expectedGround), 4.5)
        XCTAssertGreaterThanOrEqual(try wcagContrast(expectedNeedsYouInk, expectedGround), 4.5)
        XCTAssertGreaterThanOrEqual(try wcagContrast(expectedAliveInk, expectedWell), 4.5)
        XCTAssertGreaterThanOrEqual(try wcagContrast(expectedNeedsYouInk, expectedWell), 4.5)
    }

    private func wash(_ ink: Color, _ alpha: Double, over base: Color) throws -> Color {
        let i = try rgb(ink), b = try rgb(base)
        return Color(red: i.r * alpha + b.r * (1 - alpha), green: i.g * alpha + b.g * (1 - alpha), blue: i.b * alpha + b.b * (1 - alpha))
    }

    /// The request card's tinted labels: an ink on a wash of itself, which neither the ground nor the well tests cover.
    /// Light packs wash lighter (see `QuestionPromptView.riskChip` and `ApproveAllSafeButton`); dark packs keep 15% and 14%.
    func testLightPackInksHoldOnTheirOwnWash() throws {
        for pack in ThemePack.allPacks where pack.colorScheme == .light {
            let p = pack.palette
            let card = try wash(p.well, 0.5, over: p.ground)
            for (name, ink) in [("aliveInk", p.aliveInk), ("fault", p.fault)] {
                XCTAssertGreaterThanOrEqual(try wcagContrast(ink, try wash(ink, 0.06, over: card)), 4.5, "\(pack.id) \(name) chip on card")
            }
            let pill = try wash(p.aliveInk, 0.08, over: p.ground)
            XCTAssertGreaterThanOrEqual(try wcagContrast(p.aliveInk, pill), 4.5, "\(pack.id) approve pill")
            XCTAssertGreaterThanOrEqual(try wcagContrast(p.green, p.ground), 4.5, "\(pack.id) added diff line on ground")
        }
    }

    func testAllPacksMeetWCAGContrastRequirements() throws {
        for pack in ThemePack.allPacks {
            let p = pack.palette
            XCTAssertGreaterThanOrEqual(
                try wcagContrast(p.inkPrimary, p.ground),
                4.5,
                "\(pack.id) inkPrimary on ground"
            )
            XCTAssertGreaterThanOrEqual(
                try wcagContrast(p.inkPrimary, p.well),
                4.5,
                "\(pack.id) inkPrimary on well"
            )
            XCTAssertGreaterThanOrEqual(
                try wcagContrast(p.inkSecondary, p.ground),
                4.5,
                "\(pack.id) inkSecondary on ground"
            )
            XCTAssertGreaterThanOrEqual(
                try wcagContrast(p.inkSecondary, p.well),
                4.5,
                "\(pack.id) inkSecondary on well"
            )
            XCTAssertGreaterThanOrEqual(
                try wcagContrast(p.inkDimText, p.ground),
                4.5,
                "\(pack.id) inkDimText on ground"
            )
            XCTAssertGreaterThanOrEqual(
                try wcagContrast(p.inkDimText, p.well),
                4.5,
                "\(pack.id) inkDimText on well"
            )
            XCTAssertGreaterThanOrEqual(
                try wcagContrast(p.needsYouInk, p.ground),
                4.5,
                "\(pack.id) needsYouInk on ground"
            )
            XCTAssertGreaterThanOrEqual(
                try wcagContrast(p.aliveInk, p.ground),
                4.5,
                "\(pack.id) aliveInk on ground"
            )
            for (name, color) in [("aliveInk", p.aliveInk), ("needsYouInk", p.needsYouInk), ("fault", p.fault)] {
                XCTAssertGreaterThanOrEqual(try wcagContrast(color, p.ground), 4.5, "\(pack.id) \(name) on ground")
                XCTAssertGreaterThanOrEqual(try wcagContrast(color, p.well), 4.5, "\(pack.id) \(name) on well")
            }
            if pack.colorScheme != .light {
                try assertColor(p.aliveInk, equals: try rgb(p.aliveFill))
                if pack.id != ThemePack.neoMirai.id {
                    try assertColor(p.needsYouInk, equals: try rgb(p.needsYouFill))
                }
            }
        }
    }

    func testAwakeAvatarFillsClearGroundInEveryPack() throws {
        for pack in ThemePack.allPacks {
            let p = pack.palette
            // Daylight's pale fills are carried by the ink ring instead.
            let against = p.avatarRing == nil ? p.ground : p.avatarRing!
            for mood in [PetMood.working, .needsYou, .idle] {
                let fill = p.avatarRing == nil ? mood.color(in: p) : against
                XCTAssertGreaterThanOrEqual(try wcagContrast(fill, p.ground), 3.0, "\(pack.id) \(mood) avatar on ground")
            }
        }
    }

    func testNeoMiraiNeedsYouIsAmberAndFaultIsRoseClearOfIt() throws {
        let p = ThemePack.neoMirai.palette
        XCTAssertGreaterThanOrEqual(hueDistance(try hueDegrees(p.fault).hue, try hueDegrees(p.needsYouFill).hue), 25)
        try assertColor(p.fault, equals: (1.0, 92.0 / 255.0, 138.0 / 255.0))
        try assertColor(p.bandFault, equals: (1.0, 92.0 / 255.0, 138.0 / 255.0))
        try assertColor(p.needsYouFill, equals: (1.0, 0.706, 0.329))
        try assertColor(p.bandNeedsYou, equals: (1.0, 0.706, 0.329))
    }

    func testDimSlateKeepsAsleepRingPageDotsAndCapsuleAboveThreeToOne() throws {
        for pack in ThemePack.allPacks {
            let p = pack.palette
            XCTAssertGreaterThanOrEqual(try wcagContrast(p.inkDim, p.ground), 3, "\(pack.id) ground")
            XCTAssertGreaterThanOrEqual(try wcagContrast(p.bandSlate, p.bandBlack), 3, "\(pack.id) band")
        }
    }

    func testPromptBubbleDefaultsToDarkenedBlueAndMonoLabGoNeutral() throws {
        for pack in [ThemePack.night, .daylight, .neoMirai, .fern] {
            let p = pack.palette
            XCTAssertEqual(p.promptBubbleFill, ThemePack.night.palette.promptBubbleFill, "\(pack.id)")
            XCTAssertEqual(p.promptBubbleInk, p.onBubble, "\(pack.id)")
            XCTAssertGreaterThanOrEqual(try wcagContrast(p.promptBubbleInk, p.promptBubbleFill), 4.5, "\(pack.id) ink")
        }
        for pack in [ThemePack.minimalMono, .lab] {
            let p = pack.palette
            XCTAssertEqual(p.promptBubbleFill, p.well, "\(pack.id)")
            XCTAssertEqual(p.promptBubbleInk, p.inkPrimary, "\(pack.id)")
            XCTAssertEqual(p.gitBranch, p.inkSecondary, "\(pack.id)")
            XCTAssertGreaterThanOrEqual(try wcagContrast(p.promptBubbleInk, p.promptBubbleFill), 4.5)
        }
        XCTAssertEqual(ThemePack.minimalMono.palette.planMode, ThemePack.minimalMono.palette.inkSecondary)
        XCTAssertEqual(ThemePack.minimalMono.palette.pullRequest, ThemePack.minimalMono.palette.inkSecondary)
        // Re-tuned for Mono's ground, but still the same hue as Night's.
        let monoBypass = try hueDegrees(ThemePack.minimalMono.palette.bypassPermissions).hue
        XCTAssertLessThan(hueDistance(monoBypass, try hueDegrees(ThemePack.night.palette.bypassPermissions).hue), 10)
    }

    func testIncreasedContrastLiftsWellsAndTextInEveryPack() throws {
        for pack in ThemePack.allPacks {
            let base = pack.palette
            let up = base.increasedContrast()
            XCTAssertGreaterThanOrEqual(try wcagContrast(up.well, up.ground), 1.4, "\(pack.id) well on ground")
            XCTAssertGreaterThanOrEqual(try wcagContrast(up.inkDimText, up.well), 4.5, "\(pack.id) dim text on well")
            XCTAssertGreaterThanOrEqual(try wcagContrast(up.inkDimText, up.ground), 4.5, "\(pack.id) dim text on ground")
            XCTAssertGreaterThanOrEqual(
                try wcagContrast(up.inkSecondary, up.ground),
                try wcagContrast(base.inkSecondary, base.ground),
                "\(pack.id) secondary text is not weaker"
            )
            XCTAssertNotNil(up.avatarRing, "\(pack.id) avatar ring")
            XCTAssertEqual(up.ground, base.ground)
            XCTAssertEqual(up.inkPrimary, base.inkPrimary)
        }
    }

    func testIncreaseContrastIsOffByDefaultAndAppliedWhenResolved() {
        // Classic: on cards the small-text inks are also held to the card (`CardLayoutTests`).
        let classic = ThemeOverrides(layout: .standard)
        let off = ResolvedTheme.resolve(pack: .night, overrides: classic)
        XCTAssertEqual(off.palette, ThemePack.night.palette)
        let on = ResolvedTheme.resolve(pack: .night, overrides: classic, increaseContrast: true)
        XCTAssertEqual(on.palette, ThemePack.night.palette.increasedContrast())
        XCTAssertNotEqual(on.palette, off.palette)
    }

    // MARK: - Amber check

    func testNoAccentFillOrFileChipTintIsNearNeedsYouHue() throws {
        for pack in ThemePack.allPacks {
            let needsYouHue = try hueDegrees(pack.palette.needsYouFill)
            guard needsYouHue.saturation > 0.1 else { continue }
            for accent in AccentChoice.allCases {
                let accentHue = try hueDegrees(accent.fill)
                guard accentHue.saturation > 0.1 else { continue }
                let distance = hueDistance(accentHue.hue, needsYouHue.hue)
                XCTAssertGreaterThanOrEqual(
                    distance,
                    25.0,
                    "Accent \(accent.rawValue) is within 25° of \(pack.id) needsYou"
                )
            }
            let faultHue = try hueDegrees(pack.palette.fault)
            XCTAssertGreaterThanOrEqual(
                hueDistance(faultHue.hue, needsYouHue.hue),
                25.0,
                "\(pack.id) fault is within 25° of its needsYou"
            )
        }

        let nightNeedsYouHue = try hueDegrees(ThemePack.night.palette.needsYouFill).hue
        let chipTints: [(String, Color)] = [
            ("chipWarm", ThemePack.night.palette.chipWarm),
            ("chipBlue", ThemePack.night.palette.chipBlue),
            ("chipScript", ThemePack.night.palette.chipScript),
            ("chipGreen", ThemePack.night.palette.chipGreen),
            ("chipCyan", ThemePack.night.palette.chipCyan),
        ]
        for (name, tint) in chipTints {
            let hue = try hueDegrees(tint).hue
            XCTAssertGreaterThanOrEqual(
                hueDistance(hue, nightNeedsYouHue),
                25.0,
                "Night \(name) is within 25° of needsYou amber"
            )
        }
    }

    func testNoAccentIsNearAntigravityTeal() throws {
        let teal = try hueDegrees(Color(hex: "#4fc3d7")!).hue
        for accent in AccentChoice.allCases {
            XCTAssertGreaterThanOrEqual(hueDistance(try hueDegrees(accent.fill).hue, teal), 25.0, "\(accent.rawValue) reads as Antigravity teal")
        }
    }

    func testSecondaryTonesAreReadableAndClearOfAmberInEveryPack() throws {
        for pack in ThemePack.allPacks {
            let p = pack.palette
            let amberHue = try hueDegrees(p.needsYouFill).hue
            let tones: [(String, Color)] = [
                ("planMode", p.planMode), ("acceptEdits", p.acceptEdits), ("bypassPermissions", p.bypassPermissions),
                ("gitBranch", p.gitBranch), ("pullRequest", p.pullRequest), ("green", p.green),
                ("chipWarm", p.chipWarm), ("chipBlue", p.chipBlue), ("chipScript", p.chipScript),
                ("chipGreen", p.chipGreen), ("chipCyan", p.chipCyan), ("bubbleLink", p.bubbleLink),
            ]
            for (name, tone) in tones {
                XCTAssertGreaterThanOrEqual(try wcagContrast(tone, p.ground), 4.5, "\(pack.id) \(name) on ground")
                XCTAssertGreaterThanOrEqual(try wcagContrast(tone, p.well), 4.5, "\(pack.id) \(name) on well")
                let hue = try hueDegrees(tone)
                if name.hasPrefix("chip"), hue.saturation > 0.1 {
                    XCTAssertGreaterThanOrEqual(hueDistance(hue.hue, amberHue), 25.0, "\(pack.id) \(name) is near amber")
                }
            }
        }
    }

    func testDaylightLinkAndChipsReadOnALightGround() throws {
        let p = ThemePack.daylight.palette
        XCTAssertGreaterThanOrEqual(try wcagContrast(p.bubbleLink, p.ground), 4.5)
        XCTAssertGreaterThanOrEqual(try wcagContrast(p.bubbleLink, p.well), 4.5)
    }

    func testGlowBrightKeepsBreathingInsteadOfClipping() {
        // Soft is the plain wave; Bright lifts both ends and caps the top, so needs-you still moves.
        XCTAssertEqual(GlowStyle.soft.opacity(lo: 0.55, hi: 0.95, wave: -1), 0.55, accuracy: 1e-9)
        XCTAssertEqual(GlowStyle.soft.opacity(lo: 0.55, hi: 0.95, wave: 1), 0.95, accuracy: 1e-9)
        XCTAssertEqual(GlowStyle.bright.opacity(lo: 0.55, hi: 0.95, wave: -1), 0.77, accuracy: 1e-9)
        XCTAssertEqual(GlowStyle.bright.opacity(lo: 0.55, hi: 0.95, wave: 1), 1, accuracy: 1e-9)
        XCTAssertEqual(GlowStyle.bright.opacity(lo: 0.25, hi: 0.85, wave: -1), 0.35, accuracy: 1e-9)
        XCTAssertEqual(GlowStyle.bright.opacity(lo: 0.25, hi: 0.85, wave: 1), 1, accuracy: 1e-9)
        XCTAssertEqual(GlowStyle.off.opacity(lo: 0.55, hi: 0.95, wave: 0), 0)
        // Mid-wave is no longer pinned at 1.
        XCTAssertLessThan(GlowStyle.bright.opacity(lo: 0.55, hi: 0.95, wave: 0), 1)
    }

    func testLabAndNeoMiraiHeadlinesFollowThePackAndDataFaceIsAzeret() {
        XCTAssertTrue(ThemePack.lab.typography.headlineFollowsPack)
        XCTAssertTrue(ThemePack.neoMirai.typography.headlineFollowsPack)
        for pack in [ThemePack.night, .daylight, .minimalMono, .fern] {
            XCTAssertFalse(pack.typography.headlineFollowsPack, pack.id)
        }
        XCTAssertEqual(ThemePack.neoMirai.typography.dataFamily, "Azeret Mono")
        // A Font override drops the custom faces; headlines follow it.
        let resolved = ResolvedTheme.resolve(pack: .neoMirai, overrides: ThemeOverrides(fontDesign: .serif))
        XCTAssertNil(resolved.typography.dataFamily)
        XCTAssertTrue(resolved.typography.headlineFollowsPack)
    }

    func testEveryAvatarStyleRendersForEveryMood() {
        for style in AvatarStyle.allCases {
            for glow in GlowStyle.allCases {
                let pack = ResolvedTheme(
                    packId: "t", palette: ThemePack.night.palette,
                    typography: ThemePack.night.typography, avatar: style,
                    corners: .square, motion: .calm, glow: glow, colorScheme: nil
                )
                for mood in [PetMood.needsYou, .working, .idle, .asleep] {
                    let host = NSHostingView(rootView: GlowPet(mood: mood, size: 22, theme: pack, label: "claude"))
                    host.layout()
                    let fitting = host.fittingSize
                    XCTAssertEqual(fitting.width, 22 * 1.3, accuracy: 1, "\(style) \(mood) width")
                    XCTAssertEqual(fitting.height, 22 * 1.2, accuracy: 1, "\(style) \(mood) height")
                }
            }
        }
    }

    func testLabPackResolvesByIdAndAlias() {
        XCTAssertEqual(ThemePack.pack(id: "lab")?.id, "lab")
        XCTAssertEqual(ThemePack.pack(id: "research-lab")?.id, "lab")
        XCTAssertEqual(ThemePack.lab.avatar, .monogram)
    }

    func testFernPackResolvesByIdAndAliases() {
        XCTAssertEqual(ThemePack.pack(id: "fern")?.id, "fern")
        XCTAssertEqual(ThemePack.pack(id: "garden")?.id, "fern")
        XCTAssertEqual(ThemePack.pack(id: "paperman")?.id, "fern")
        XCTAssertEqual(ThemePack.fern.typography.design, .serif)
        XCTAssertNil(ThemePack.fern.typography.customFamily)
        XCTAssertEqual(ThemePack.fern.avatar, .orb)
        XCTAssertEqual(ThemePack.fern.corners, .soft)
        XCTAssertEqual(ThemePack.fern.motion, .calm)
        XCTAssertEqual(ThemePack.fern.glow, .off)
    }

    func testSharedThemeStoreIsIsolatedUnderXCTest() {
        XCTAssertEqual(ThemeStore.shared.packId, ThemePack.night.id)
        XCTAssertEqual(ThemeStore.shared.overrides, ThemeOverrides())
    }

    // MARK: - Copy / count-based amber logic

    func testPanelPageTabsAmberLogicUsesCountNotLocalizedText() {
        XCTAssertFalse(PanelPageTabs.summaryUsesNeedsYouColor(needsYouCount: 0))
        XCTAssertTrue(PanelPageTabs.summaryUsesNeedsYouColor(needsYouCount: 1))
        XCTAssertTrue(PanelPageTabs.summaryUsesNeedsYouColor(needsYouCount: 3))
    }

    // MARK: - Store persistence

    func testThemeStorePersistsAndReloadsPackAndOverrides() {
        let suiteName = "com.lazynotch.app.ThemeTests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let store = ThemeStore(defaults: defaults, environment: [:])
        XCTAssertEqual(store.packId, ThemePack.night.id)
        XCTAssertEqual(store.overrides, ThemeOverrides())

        store.packId = ThemePack.daylight.id
        store.overrides = ThemeOverrides(avatar: .monogram, accent: .lilac, glow: .bright)

        let reloaded = ThemeStore(defaults: defaults, environment: [:])
        XCTAssertEqual(reloaded.packId, ThemePack.daylight.id)
        XCTAssertEqual(reloaded.overrides, ThemeOverrides(avatar: .monogram, accent: .lilac, glow: .bright))
        XCTAssertEqual(reloaded.resolved.avatar, .monogram)
        XCTAssertEqual(reloaded.resolved.glow, .bright)
        XCTAssertEqual(reloaded.resolved.colorScheme, .light)
    }

    #if DEBUG
    func testDebugLaunchEnvOverridesPackWithoutPersisting() {
        let suiteName = "com.lazynotch.app.ThemeTests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let store = ThemeStore(defaults: defaults, environment: ["NOTCHDECK_THEME": "daylight"])
        XCTAssertEqual(store.packId, ThemePack.daylight.id)
        XCTAssertEqual(store.resolved.colorScheme, .light)
        XCTAssertNil(defaults.object(forKey: AppSettings.themePackIdKey))
    }

    func testDebugLaunchEnvOverridesApplyAndNeverPersist() {
        let suiteName = "com.lazynotch.app.ThemeTests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let env = ["NOTCHDECK_THEME": "fern", "NOTCHDECK_THEME_OVERRIDES": #"{"glow":"bright","fontDesign":"rounded"}"#]
        let store = ThemeStore(defaults: defaults, environment: env)
        XCTAssertEqual(store.packId, ThemePack.fern.id)
        XCTAssertEqual(store.overrides.glow, .bright)
        XCTAssertEqual(store.overrides.fontDesign, .rounded)

        store.packId = ThemePack.daylight.id
        XCTAssertNil(defaults.object(forKey: AppSettings.themePackIdKey))
    }
    #endif

    func testMotionTokensRespectStyleAndReduceMotion() {
        XCTAssertNil(Motion.pop(.still, reduceMotion: false))
        XCTAssertNil(Motion.select(.lively, reduceMotion: true))
        XCTAssertNotNil(Motion.pop(.lively, reduceMotion: false))
    }
}
