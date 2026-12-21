import AppKit
import SwiftUI
import XCTest
@testable import lazynotch

@MainActor
final class EdgeGlowTests: XCTestCase {
    private let statuses: [EarReadout.Status] = [.needsYou, .done, .failed]

    // MARK: - Preview

    func testPreviewBypassesFilterAndReplacesBurstInFlight() throws {
        try XCTSkipIf(NSScreen.screens.isEmpty)
        XCTAssertFalse(EdgeGlowSettings(enabled: false, onNeedsYou: false).shouldFire(.needsYou, isMuted: true, holdFinishes: false))
        let controller = EdgeGlowController.shared
        controller.preview(.needsYou)
        let first = controller.activePanelCount
        XCTAssertGreaterThan(first, 0)
        controller.preview(.failed)
        XCTAssertEqual(controller.activePanelCount, first)
    }

    // MARK: - Trigger filter

    func testOffNeverFires() {
        let settings = EdgeGlowSettings(enabled: false, onNeedsYou: true, onFinished: true, onFailed: true)
        for status in statuses {
            XCTAssertFalse(settings.shouldFire(status, isMuted: true, holdFinishes: false))
        }
    }

    func testFiresOnlyForChosenTriggers() {
        let settings = EdgeGlowSettings(enabled: true, onNeedsYou: false, onFinished: true, onFailed: false)
        XCTAssertFalse(settings.shouldFire(.needsYou, isMuted: false, holdFinishes: false))
        XCTAssertTrue(settings.shouldFire(.done, isMuted: false, holdFinishes: false))
        XCTAssertFalse(settings.shouldFire(.failed, isMuted: false, holdFinishes: false))
    }

    func testFocusHoldsFinishesButNotNeedsYou() {
        let settings = EdgeGlowSettings(enabled: true, onNeedsYou: true, onFinished: true, onFailed: true)
        XCTAssertTrue(settings.shouldFire(.needsYou, isMuted: false, holdFinishes: true))
        XCTAssertFalse(settings.shouldFire(.done, isMuted: false, holdFinishes: true))
        XCTAssertFalse(settings.shouldFire(.failed, isMuted: false, holdFinishes: true))
    }

    func testOnlyWhenMutedNeedsMute() {
        let settings = EdgeGlowSettings(enabled: true, onNeedsYou: true, onFinished: true, onFailed: true, onlyWhenMuted: true)
        for status in statuses {
            XCTAssertFalse(settings.shouldFire(status, isMuted: false, holdFinishes: false))
            XCTAssertTrue(settings.shouldFire(status, isMuted: true, holdFinishes: false))
        }
    }

    func testDefaultsAreOffWithNeedsYouReady() {
        let settings = EdgeGlowSettings.load(from: freshDefaults())
        XCTAssertEqual(settings, EdgeGlowSettings())
        XCTAssertFalse(settings.enabled)
        XCTAssertTrue(settings.onNeedsYou)
        XCTAssertFalse(settings.onFinished || settings.onFailed || settings.onlyWhenMuted)
    }

    // MARK: - Colour

    func testAmberOnlyEverMeansNeedsYou() {
        for pack in ThemePack.allPacks {
            for preset in EdgeGlowPreset.allCases {
                for status in statuses {
                    let colors = EdgeGlowSettings.colors(for: status, preset: preset, palette: pack.palette)
                    XCTAssertFalse(colors.isEmpty)
                    XCTAssertEqual(
                        colors.contains(pack.palette.needsYouFill), status == .needsYou,
                        "\(pack.id) \(preset) \(status)"
                    )
                }
                XCTAssertEqual(EdgeGlowSettings.colors(for: .needsYou, preset: preset, palette: pack.palette), [pack.palette.needsYouFill])
                XCTAssertEqual(EdgeGlowSettings.colors(for: .failed, preset: preset, palette: pack.palette), [pack.palette.fault])
            }
            XCTAssertEqual(EdgeGlowSettings.colors(for: .done, preset: .mood, palette: pack.palette), [pack.palette.aliveInk])
        }
    }

    func testNoPresetColourIsNearAmber() {
        let amber = hue(EdgeGlowPaint.rgb(Color(red: 1, green: 180.0 / 255, blue: 84.0 / 255)))
        for preset in EdgeGlowPreset.allCases {
            let colors = EdgeGlowSettings.colors(for: .done, preset: preset, palette: ThemePack.night.palette) + [preset.core].compactMap { $0 }
            for color in colors {
                let (degrees, chroma) = hue(EdgeGlowPaint.rgb(color))
                let distance = min(abs(degrees - amber.degrees), 360 - abs(degrees - amber.degrees))
                XCTAssertTrue(distance >= 25 || chroma < 0.12, "\(preset) has a colour \(Int(distance))° from amber")
            }
        }
    }

    func testSpectrumIsTheAccentSet() {
        XCTAssertEqual(EdgeGlowPreset.spectrum.finish, AccentChoice.allCases.map(\.fill))
    }

    func testOldColourModesLoadAsPresets() {
        let defaults = freshDefaults()
        defaults.set("spectrum", forKey: AppSettings.edgeGlowPresetKey)
        XCTAssertEqual(EdgeGlowSettings.load(from: defaults).preset, .spectrum)
        defaults.set("mood", forKey: AppSettings.edgeGlowPresetKey)
        XCTAssertEqual(EdgeGlowSettings.load(from: defaults).preset, .mood)
        defaults.set("bogus", forKey: AppSettings.edgeGlowPresetKey)
        XCTAssertEqual(EdgeGlowSettings.load(from: defaults).preset, .mood)
    }

    func testBandsBlendAroundTheStopsAndTileTheSpectrum() {
        let stops: [SIMD3<Double>] = [SIMD3(1, 0, 0), SIMD3(0, 0, 1)]
        let bands = EdgeGlowPaint.bands(stops, count: 4)
        XCTAssertEqual(bands, [SIMD3(1, 0, 0), SIMD3(0.5, 0, 0.5), SIMD3(0, 0, 1), SIMD3(0.5, 0, 0.5)])

        let dashes = EdgeGlowBands.dashes(lambda: 1000, count: 4)
        XCTAssertEqual(dashes.map(\.phase), [0, 750, 500, 250])
        XCTAssertEqual(dashes.map(\.length), [252, 252, 252, 250])
    }

    // MARK: - Areas

    func testAreasLoadDefaultToWholeScreenAndNeverEmpty() {
        let defaults = freshDefaults()
        XCTAssertEqual(EdgeGlowSettings.load(from: defaults).areas, .screen)
        defaults.set(0, forKey: AppSettings.edgeGlowAreasKey)
        XCTAssertEqual(EdgeGlowSettings.load(from: defaults).areas, .screen)
        defaults.set(EdgeGlowArea([.notch, .topBar]).rawValue, forKey: AppSettings.edgeGlowAreasKey)
        XCTAssertEqual(EdgeGlowSettings.load(from: defaults).areas, [.notch, .topBar])
    }

    func testNotchlessScreensMoveTheNotchLightToTheTopBar() {
        XCTAssertEqual(EdgeGlowArea.notch.resolved(hasNotch: false), .topBar)
        XCTAssertEqual(EdgeGlowArea([.notch, .topBar]).resolved(hasNotch: false), .topBar)
        XCTAssertEqual(EdgeGlowArea([.notch, .screen]).resolved(hasNotch: false), [.topBar, .screen])
        XCTAssertEqual(EdgeGlowArea([.notch, .screen]).resolved(hasNotch: true), [.notch, .screen])
        XCTAssertEqual(EdgeGlowArea.screen.resolved(hasNotch: false), .screen)
    }

    // MARK: - Rate limit

    func testOneBurstPerInterval() {
        var limiter = EdgeGlowRateLimiter()
        let start = Date(timeIntervalSinceReferenceDate: 1000)
        XCTAssertTrue(limiter.admit(.done, now: start))
        XCTAssertFalse(limiter.admit(.done, now: start.addingTimeInterval(0.5)))
        XCTAssertFalse(limiter.admit(.done, now: start.addingTimeInterval(2.9)))
        XCTAssertTrue(limiter.admit(.done, now: start.addingTimeInterval(3)))
        XCTAssertFalse(limiter.admit(.done, now: start.addingTimeInterval(4)))
    }

    func testLongBurstHoldsTheLimiterUntilItHasFaded() {
        var limiter = EdgeGlowRateLimiter()
        let start = Date(timeIntervalSinceReferenceDate: 1000)
        let long = EdgeGlowTiming(.long, still: false).total
        XCTAssertTrue(limiter.admit(.done, now: start, burstLength: long))
        XCTAssertFalse(limiter.admit(.done, now: start.addingTimeInterval(3.2), burstLength: long))
        XCTAssertFalse(limiter.admit(.done, now: start.addingTimeInterval(long + 0.29), burstLength: long))
        XCTAssertTrue(limiter.admit(.done, now: start.addingTimeInterval(long + 0.3), burstLength: long))
    }

    func testClosedShapeRunsFollowTheBandsOwnShape() {
        let rect = CGRect(x: 400, y: 800, width: 300, height: 38)
        let halves = EdgeGlowGeometry.closedShapeHalves(rect, shape: NotchShape(topCornerRadius: 6, bottomCornerRadius: 14))
        XCTAssertEqual(halves.count, 2)
        XCTAssertEqual(halves[0].first!.x, rect.midX, accuracy: 0.01)
        XCTAssertEqual(halves[0].first!.y, rect.minY, accuracy: 0.01)
        XCTAssertEqual(halves[1].first!.y, rect.minY, accuracy: 0.01)
        XCTAssertEqual(halves[0].last!.x, rect.maxX + EdgeGlowGeometry.notchReach, accuracy: 0.01)
        XCTAssertEqual(halves[1].last!.x, rect.minX - EdgeGlowGeometry.notchReach, accuracy: 0.01)
        XCTAssertEqual(halves[0].map(\.y).min()!, rect.minY, accuracy: 0.01)
        XCTAssertTrue(halves.joined().allSatisfy { $0.y >= rect.minY - 0.01 && $0.y <= rect.maxY + 0.01 })
    }

    func testDrawnBandIsAsWideAsTheBlackBandWithPadding() {
        let rect = CGRect(x: 400, y: 800, width: 300, height: 32)
        let radii = NotchConstants.closedCornerRadii
        let normal = EdgeGlowController.drawnBand(rect, compact: false)
        XCTAssertEqual(normal.width, rect.width + 2 * radii.bottom - radii.top - NotchPanelManager.earExtraWidth, accuracy: 0.01)
        XCTAssertEqual(normal.midX, rect.midX, accuracy: 0.01)
        XCTAssertEqual(EdgeGlowController.drawnBand(rect, compact: true), rect)
    }

    func testOpenBandIsNilClosedAndMatchesThePanelsLayoutOpen() throws {
        XCTAssertNil(EdgeGlowController.openBand(.closed, notchHeight: 32, scale: 1))
        let full = try XCTUnwrap(EdgeGlowController.openBand(.full, notchHeight: 32, scale: 1))
        XCTAssertEqual(full.width, NotchConstants.expandedPanelContentWidth + 38, accuracy: 0.01)
        XCTAssertEqual(full.height, 32 + NotchConstants.expandedContentHeight(notchHeight: 32) + 12, accuracy: 0.01)
        let window = NotchConstants.panelSize(scale: 1)
        XCTAssertLessThanOrEqual(full.width, window.width)
        XCTAssertLessThanOrEqual(full.height, window.height)
        let scaled = try XCTUnwrap(EdgeGlowController.openBand(.full, notchHeight: 32, scale: 1.25))
        XCTAssertGreaterThan(scaled.width, full.width)
        XCTAssertLessThanOrEqual(scaled.height, NotchConstants.panelSize(scale: 1.25).height)
        XCTAssertEqual(EdgeGlowController.openBand(.island, notchHeight: 32, scale: 1), IslandPlayerLayout.size(notchHeight: 32, scale: 1))
    }

    func testGlowHugsTheOpenPanelsEdges() throws {
        let size = try XCTUnwrap(EdgeGlowController.openBand(.full, notchHeight: 32, scale: 1))
        let rect = CGRect(x: 700 - size.width / 2, y: 900 - size.height, width: size.width, height: size.height)
        let radii = NotchConstants.openedCornerRadii
        let halves = EdgeGlowGeometry.closedShapeHalves(rect, shape: NotchShape(topCornerRadius: radii.top, bottomCornerRadius: radii.bottom))
        // Starts mid-way along the panel's lower edge, which is its lowest point.
        XCTAssertEqual(halves[0].first!.x, rect.midX, accuracy: 0.01)
        XCTAssertEqual(halves[0].map(\.y).min()!, rect.minY, accuracy: 0.01)
        // Runs up both straight sides (inset by the top radius, as drawn) to the top edge, then out along it.
        XCTAssertEqual(halves[0].map(\.x).max()!, rect.maxX + EdgeGlowGeometry.notchReach, accuracy: 0.01)
        XCTAssertEqual(halves[1].map(\.x).min()!, rect.minX - EdgeGlowGeometry.notchReach, accuracy: 0.01)
        XCTAssertTrue(halves[0].contains { abs($0.x - (rect.maxX - radii.top)) < 0.01 && abs($0.y - (rect.maxY - radii.top)) < 0.5 })
        XCTAssertTrue(halves.joined().allSatisfy { $0.y >= rect.minY - 0.01 && $0.y <= rect.maxY + 0.01 })
    }

    func testClosedShapeRunsBottomOutAtTheSystemBandsBottomEdge() {
        let curve = CGMutablePath()
        curve.move(to: CGPoint(x: 0, y: 0))
        curve.addCurve(to: CGPoint(x: 10, y: 32.27), control1: CGPoint(x: 0, y: 10), control2: CGPoint(x: 2, y: 32.27))
        curve.addLine(to: CGPoint(x: 175, y: 32.27))
        curve.addCurve(to: CGPoint(x: 185, y: 0), control1: CGPoint(x: 183, y: 32.27), control2: CGPoint(x: 185, y: 10))
        curve.closeSubpath()
        let rect = CGRect(x: 100, y: 900, width: 220, height: 32.5)
        let halves = EdgeGlowGeometry.closedShapeHalves(rect, shape: SystemNotchShape(cgPath: curve))
        XCTAssertEqual(halves[0].map(\.y).min()!, rect.minY, accuracy: 0.01)
        XCTAssertEqual(halves[1].map(\.y).min()!, rect.minY, accuracy: 0.01)
    }

    func testHigherPriorityTakesOverInsideTheInterval() {
        var limiter = EdgeGlowRateLimiter()
        let start = Date(timeIntervalSinceReferenceDate: 1000)
        XCTAssertTrue(limiter.admit(.done, now: start))
        XCTAssertTrue(limiter.admit(.failed, now: start.addingTimeInterval(0.5)))
        XCTAssertTrue(limiter.admit(.needsYou, now: start.addingTimeInterval(1)))
        XCTAssertFalse(limiter.admit(.needsYou, now: start.addingTimeInterval(2)))
        XCTAssertFalse(limiter.admit(.failed, now: start.addingTimeInterval(2.5)))
        XCTAssertFalse(limiter.admit(.done, now: start.addingTimeInterval(3.9)))
        XCTAssertTrue(limiter.admit(.done, now: start.addingTimeInterval(4)))
    }

    // MARK: - Timing

    func testDurationsMatchTheLab() {
        let phases = { (t: EdgeGlowTiming) in [t.reveal, t.hold, t.fade] }
        XCTAssertEqual(phases(EdgeGlowTiming(.short, still: false)), [0.7, 0.35, 1.2])
        XCTAssertEqual(phases(EdgeGlowTiming(.long, still: false)), [1.1, 1.0, 1.2])
        XCTAssertEqual(phases(EdgeGlowTiming(.short, still: true)), [0.4, 0.9, 0.45])
        XCTAssertEqual(phases(EdgeGlowTiming(.long, still: true)), [0.4, 1.75, 0.45])
    }

    // MARK: - Migration

    func testMigratesFlashToNeedsYouOnlyWhenMuted() {
        let defaults = freshDefaults()
        defaults.set(true, forKey: AppSettings.legacyEdgeFlashEnabledKey)
        AppSettings.migrateEdgeFlash(in: defaults)

        let settings = EdgeGlowSettings.load(from: defaults)
        XCTAssertTrue(settings.enabled)
        XCTAssertTrue(settings.onNeedsYou)
        XCTAssertFalse(settings.onFinished || settings.onFailed)
        XCTAssertTrue(settings.onlyWhenMuted)
        XCTAssertNil(defaults.object(forKey: AppSettings.legacyEdgeFlashEnabledKey))
    }

    func testFlashThatWasOffLeavesGlowOff() {
        let defaults = freshDefaults()
        defaults.set(false, forKey: AppSettings.legacyEdgeFlashEnabledKey)
        AppSettings.migrateEdgeFlash(in: defaults)

        XCTAssertEqual(EdgeGlowSettings.load(from: defaults), EdgeGlowSettings())
        XCTAssertNil(defaults.object(forKey: AppSettings.legacyEdgeFlashEnabledKey))
    }

    func testMigrationNeverOverridesAGlowChoice() {
        let defaults = freshDefaults()
        defaults.set(false, forKey: AppSettings.edgeGlowEnabledKey)
        defaults.set(true, forKey: AppSettings.legacyEdgeFlashEnabledKey)
        AppSettings.migrateEdgeFlash(in: defaults)

        XCTAssertFalse(EdgeGlowSettings.load(from: defaults).enabled)
        XCTAssertFalse(EdgeGlowSettings.load(from: defaults).onlyWhenMuted)
    }

    // MARK: - Geometry

    func testWholeScreenRunsFromTopCentreDownBothSidesToBottomCentre() throws {
        let size = CGSize(width: 1000, height: 600)
        let outline = NSBezierPath(roundedRect: CGRect(origin: .zero, size: size), xRadius: 10, yRadius: 10)
        let halves = try XCTUnwrap(EdgeGlowGeometry.halves(.screen, outline: outline, size: size, barHeight: 24))

        XCTAssertEqual(halves.count, 2)
        for half in halves {
            XCTAssertEqual(half.first?.x ?? -1, 500, accuracy: 0.5)
            XCTAssertEqual(half.first?.y ?? -1, 600, accuracy: 0.5)
            XCTAssertEqual(half.last?.x ?? -1, 500, accuracy: 0.5)
            XCTAssertEqual(half.last?.y ?? -1, 0, accuracy: 0.5)
        }
        XCTAssertEqual(EdgeGlowGeometry.length(halves[0]), EdgeGlowGeometry.length(halves[1]), accuracy: 1)
        XCTAssertNotEqual(halves[0][1].x > 500, halves[1][1].x > 500)
    }

    func testNotchedScreenPoursFromTheNotchsLowerEdge() throws {
        let halves = try XCTUnwrap(EdgeGlowGeometry.halves(.screen, outline: notchedOutline, size: notchedSize, barHeight: 32))
        for half in halves {
            XCTAssertEqual(half.first, CGPoint(x: 500, y: 568))
            XCTAssertEqual(half.last, CGPoint(x: 500, y: 0))
        }
    }

    func testNotchOnlyHugsTheNotchThenRunsAlongTheTopEdge() throws {
        let halves = try XCTUnwrap(EdgeGlowGeometry.halves(.notch, outline: notchedOutline, size: notchedSize, barHeight: 32))
        let right = try XCTUnwrap(halves.first { $0[1].x > 500 })
        // 100 across the notch's lower edge, 32 up its side, then the reach along the top edge.
        XCTAssertEqual(right, [CGPoint(x: 500, y: 568), CGPoint(x: 600, y: 568), CGPoint(x: 600, y: 600), CGPoint(x: 600 + EdgeGlowGeometry.notchReach, y: 600)])
        let left = try XCTUnwrap(halves.first { $0[1].x < 500 })
        XCTAssertEqual(left.last, CGPoint(x: 400 - EdgeGlowGeometry.notchReach, y: 600))
    }

    func testTopBarRunsBothWaysAlongTheMenuBarsLowerEdge() throws {
        let halves = try XCTUnwrap(EdgeGlowGeometry.halves(.topBar, outline: notchedOutline, size: notchedSize, barHeight: 32))
        XCTAssertEqual(halves, [[CGPoint(x: 500, y: 568), CGPoint(x: 1000, y: 568)], [CGPoint(x: 500, y: 568), CGPoint(x: 0, y: 568)]])
    }

    // MARK: - Helpers

    private func freshDefaults() -> UserDefaults {
        let name = "EdgeGlowTests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: name)!
        addTeardownBlock { defaults.removePersistentDomain(forName: name) }
        return defaults
    }

    private let notchedSize = CGSize(width: 1000, height: 600)

    /// A screen-shaped outline in the order the system's bezel path uses: up the left, across the top through the notch.
    private var notchedOutline: NSBezierPath {
        let outline = NSBezierPath()
        outline.move(to: NSPoint(x: 0, y: 0))
        for point in [(0, 600), (400, 600), (400, 568), (600, 568), (600, 600), (1000, 600), (1000, 0)] {
            outline.line(to: NSPoint(x: point.0, y: point.1))
        }
        outline.close()
        return outline
    }

    private func hue(_ c: SIMD3<Double>) -> (degrees: Double, chroma: Double) {
        let high = c.max(), low = c.min(), chroma = high - low
        guard chroma > 0 else { return (0, 0) }
        let sector = high == c.x ? ((c.y - c.z) / chroma).truncatingRemainder(dividingBy: 6)
            : high == c.y ? (c.z - c.x) / chroma + 2 : (c.x - c.y) / chroma + 4
        return ((sector * 60 + 360).truncatingRemainder(dividingBy: 360), chroma)
    }
}
