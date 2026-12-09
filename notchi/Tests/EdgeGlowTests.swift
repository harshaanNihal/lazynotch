import AppKit
import XCTest
@testable import notchi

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
            for mode in EdgeGlowColorMode.allCases {
                for status in statuses {
                    let colors = EdgeGlowSettings.colors(for: status, mode: mode, palette: pack.palette)
                    XCTAssertFalse(colors.isEmpty)
                    XCTAssertEqual(
                        colors.contains(pack.palette.needsYouFill), status == .needsYou,
                        "\(pack.id) \(mode) \(status)"
                    )
                }
                XCTAssertEqual(EdgeGlowSettings.colors(for: .needsYou, mode: mode, palette: pack.palette), [pack.palette.needsYouFill])
                XCTAssertEqual(EdgeGlowSettings.colors(for: .failed, mode: mode, palette: pack.palette), [pack.palette.fault])
            }
            XCTAssertEqual(EdgeGlowSettings.colors(for: .done, mode: .mood, palette: pack.palette), [pack.palette.aliveInk])
        }
    }

    func testSpectrumIsTheAmberFreeAccentSet() {
        XCTAssertEqual(EdgeGlowSettings.spectrum, AccentChoice.allCases.map(\.fill))
        XCTAssertEqual(
            EdgeGlowSettings.colors(for: .done, mode: .spectrum, palette: ThemePack.night.palette),
            EdgeGlowSettings.spectrum
        )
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

    func testDurationsAndStillKeepTheSameLength() {
        XCTAssertEqual(EdgeGlowTiming(.short, still: false).total, 1.8, accuracy: 0.001)
        XCTAssertEqual(EdgeGlowTiming(.long, still: false).total, 3.0, accuracy: 0.001)
        for duration in EdgeGlowDuration.allCases {
            XCTAssertEqual(EdgeGlowTiming(duration, still: true).total, EdgeGlowTiming(duration, still: false).total, accuracy: 0.001)
        }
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

    func testRoundedRectPourStartsAtBottomCentreAndReachesTopCentreHalfway() throws {
        let size = CGSize(width: 1000, height: 600)
        let outline = NSBezierPath(roundedRect: CGRect(origin: .zero, size: size), xRadius: 10, yRadius: 10)
        let points = try polyline(EdgeGlowGeometry.pourPath(outline: outline, width: size.width))

        XCTAssertEqual(points.first?.x ?? -1, 500, accuracy: 0.5)
        XCTAssertEqual(points.first?.y ?? -1, 0, accuracy: 0.5)
        XCTAssertEqual(points.last, points.first)
        let half = point(along: points, fraction: 0.5)
        XCTAssertEqual(half.x, 500, accuracy: 2)
        XCTAssertEqual(half.y, 600, accuracy: 0.5)
    }

    func testNotchedOutlinePoursFromTheNotch() throws {
        // A screen-shaped outline in the order the system's bezel path uses: up the left, across the top through the notch.
        let outline = NSBezierPath()
        outline.move(to: NSPoint(x: 0, y: 0))
        for point in [(0, 600), (400, 600), (400, 568), (600, 568), (600, 600), (1000, 600), (1000, 0)] {
            outline.line(to: NSPoint(x: point.0, y: point.1))
        }
        outline.close()
        let points = try polyline(EdgeGlowGeometry.pourPath(outline: outline, width: 1000))

        XCTAssertEqual(points.first, CGPoint(x: 500, y: 0))
        let half = point(along: points, fraction: 0.5)
        XCTAssertEqual(half.x, 500, accuracy: 0.5)
        XCTAssertEqual(half.y, 568, accuracy: 0.5)
    }

    // MARK: - Helpers

    private func freshDefaults() -> UserDefaults {
        let name = "EdgeGlowTests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: name)!
        addTeardownBlock { defaults.removePersistentDomain(forName: name) }
        return defaults
    }

    private func polyline(_ path: CGPath?) throws -> [CGPoint] {
        let path = try XCTUnwrap(path)
        var points: [CGPoint] = []
        path.applyWithBlock { element in
            if element.pointee.type == .moveToPoint || element.pointee.type == .addLineToPoint {
                points.append(element.pointee.points[0])
            }
        }
        return points
    }

    private func point(along points: [CGPoint], fraction: CGFloat) -> CGPoint {
        let segments = zip(points, points.dropFirst()).map { ($0, $1, hypot($1.x - $0.x, $1.y - $0.y)) }
        var remaining = segments.reduce(0) { $0 + $1.2 } * fraction
        for (a, b, length) in segments {
            if remaining <= length, length > 0 {
                let t = remaining / length
                return CGPoint(x: a.x + (b.x - a.x) * t, y: a.y + (b.y - a.y) * t)
            }
            remaining -= length
        }
        return points.last ?? .zero
    }
}
