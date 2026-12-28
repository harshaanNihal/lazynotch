import SwiftUI
import XCTest
@testable import lazynotch

@MainActor
final class MotionCostTests: XCTestCase {
    // MARK: Shared motion policy

    func testMotionHoldsWhenAnyReasonToStayStill() {
        XCTAssertFalse(Motion.holds(.lively, reduceMotion: false, isAnimationPaused: false))
        XCTAssertFalse(Motion.holds(.calm, reduceMotion: false, isAnimationPaused: false))
        XCTAssertTrue(Motion.holds(.lively, reduceMotion: true, isAnimationPaused: false))
        XCTAssertTrue(Motion.holds(.still, reduceMotion: false, isAnimationPaused: false))
        XCTAssertTrue(Motion.holds(.lively, reduceMotion: false, isAnimationPaused: true))
    }

    // MARK: Mascot tick

    func testBobbingMascotTicksNoFasterThanFifteenFps() {
        XCTAssertGreaterThanOrEqual(MascotView.tickInterval(fps: 4, bobAmplitude: 1.5), 1.0 / 15 - 0.0001)
        XCTAssertEqual(MascotView.tickInterval(fps: 4, bobAmplitude: 0), 1.0 / 4, accuracy: 0.0001)
    }

    func testFacesTickAtTwentyFourFpsAtMost() {
        XCTAssertGreaterThanOrEqual(MascotFaceArt.tickInterval(mood: .working), 1.0 / 24)
        XCTAssertGreaterThanOrEqual(MascotFaceArt.tickInterval(mood: .needsYou), 1.0 / 24)
        XCTAssertGreaterThanOrEqual(MascotFaceArt.tickInterval(mood: .idle), 1.0 / 12)
    }

    func testCrabChangesPoseTwoToSevenTimesASecond() {
        for mood in [PetMood.needsYou, .working, .idle] {
            for thinking in [false, true] {
                XCTAssertTrue((2...7).contains(MascotCrab.fps(mood: mood, thinking: thinking)))
            }
        }
    }

    // MARK: Agenda tick

    func testAgendaTicksEverySecondOnlyWhenSecondsOrMinutesMatter() {
        let now = Date(timeIntervalSinceReferenceDate: 1_000_000)
        XCTAssertEqual(AgendaEar<EmptyView>.tickInterval(focusActive: true, eventStarts: [], now: now), 1)
        XCTAssertEqual(AgendaEar<EmptyView>.tickInterval(focusActive: false, eventStarts: [], now: now), 60)
        XCTAssertEqual(AgendaEar<EmptyView>.tickInterval(focusActive: false, eventStarts: [now.addingTimeInterval(5 * 3600)], now: now), 60)
        XCTAssertEqual(AgendaEar<EmptyView>.tickInterval(focusActive: false, eventStarts: [now.addingTimeInterval(1800)], now: now), 1)
    }

    // MARK: Antigravity mapping

    func testAntigravityDisplayMarksExpiredWindowStale() {
        let now = Date(timeIntervalSinceReferenceDate: 1_000_000)
        let past = ISO8601DateFormatter().string(from: now.addingTimeInterval(-60))
        let future = ISO8601DateFormatter().string(from: now.addingTimeInterval(3600))
        let stale = AntigravityStatus.QuotaWindow(name: "5h", period: QuotaPeriod(utilization: 40, resetsAt: past))
        let live = AntigravityStatus.QuotaWindow(name: "5h", period: QuotaPeriod(utilization: 40, resetsAt: future))
        XCTAssertTrue(UsageMetrics.antigravityDisplay(window: stale, now: now).isStale)
        XCTAssertFalse(UsageMetrics.antigravityDisplay(window: live, now: now).isStale)
    }

    // MARK: Prompt markdown parse

    func testPromptBubbleCacheParsesEachPromptOnce() {
        let cache = PromptBubbleCache()
        var parses = 0
        let parse: () -> AttributedString = { parses += 1; return AttributedString("a") }
        _ = cache.parsedPrompt(for: "hello", compute: parse)
        _ = cache.parsedPrompt(for: "hello", compute: parse)
        XCTAssertEqual(parses, 1)
        _ = cache.parsedPrompt(for: "other", compute: parse)
        XCTAssertEqual(parses, 2)
    }

    // MARK: Cache cooldown schedule

    func testCacheCoolingTicksCoverOnlyTheLastMinute() {
        let activity = Date(timeIntervalSinceReferenceDate: 1_000_000)
        let ticks = Guardrails.cacheCoolingTicks(lastActivity: activity)
        XCTAssertEqual(ticks.count, 61)
        XCTAssertEqual(ticks.first, activity.addingTimeInterval(240))
        XCTAssertEqual(ticks.last, activity.addingTimeInterval(300))
    }
}
