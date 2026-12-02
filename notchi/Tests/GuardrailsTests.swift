import Foundation
import XCTest
@testable import notchi

@MainActor
final class GuardrailsTests: XCTestCase {
    func testMinutesLeftRisingPaceWithinReset() {
        let now = Date(timeIntervalSince1970: 1_000_000)
        let samples: [(date: Date, percent: Double)] = [
            (now.addingTimeInterval(-10 * 60), 20),
            (now.addingTimeInterval(-5 * 60), 30),
            (now, 40)
        ]

        // Slope is 2% per minute; 60% remaining => 30 minutes left.
        let minutes = Guardrails.minutesLeft(
            samples: samples,
            now: now,
            resetsAt: now.addingTimeInterval(60 * 60)
        )

        XCTAssertNotNil(minutes)
        XCTAssertEqual(minutes ?? 0, 30.0, accuracy: 0.001)
    }

    func testMinutesLeftFlatAndFallingPaceReturnNil() {
        let now = Date(timeIntervalSince1970: 1_000_000)
        let flat: [(date: Date, percent: Double)] = [
            (now.addingTimeInterval(-10 * 60), 25),
            (now.addingTimeInterval(-5 * 60), 25),
            (now, 25)
        ]
        XCTAssertNil(Guardrails.minutesLeft(samples: flat, now: now, resetsAt: nil))

        let falling: [(date: Date, percent: Double)] = [
            (now.addingTimeInterval(-10 * 60), 40),
            (now.addingTimeInterval(-5 * 60), 35),
            (now, 30)
        ]
        XCTAssertNil(Guardrails.minutesLeft(samples: falling, now: now, resetsAt: nil))
    }

    func testMinutesLeftTooFewSamplesReturnsNil() {
        let now = Date(timeIntervalSince1970: 1_000_000)
        let samples: [(date: Date, percent: Double)] = [
            (now.addingTimeInterval(-5 * 60), 20),
            (now, 30)
        ]
        XCTAssertNil(Guardrails.minutesLeft(samples: samples, now: now, resetsAt: nil))
    }

    func testMinutesLeftProjectionPastResetReturnsNil() {
        let now = Date(timeIntervalSince1970: 1_000_000)
        let samples: [(date: Date, percent: Double)] = [
            (now.addingTimeInterval(-10 * 60), 20),
            (now.addingTimeInterval(-5 * 60), 30),
            (now, 40)
        ]
        // 30 minutes left, but reset is in 20 minutes.
        let resetsAt = now.addingTimeInterval(20 * 60)
        XCTAssertNil(Guardrails.minutesLeft(samples: samples, now: now, resetsAt: resetsAt))
    }

    func testMinutesLeftIgnoresSamplesOlderThan15Minutes() {
        let now = Date(timeIntervalSince1970: 1_000_000)
        let samples: [(date: Date, percent: Double)] = [
            (now.addingTimeInterval(-20 * 60), 10),
            (now.addingTimeInterval(-16 * 60), 20),
            (now.addingTimeInterval(-5 * 60), 30),
            (now, 40)
        ]
        // Only 2 samples are within the last 15 minutes, so it must return nil.
        XCTAssertNil(Guardrails.minutesLeft(samples: samples, now: now, resetsAt: nil))
    }

    func testCacheSecondsLeftInsideAndExpiredWindow() {
        let lastActivity = Date(timeIntervalSince1970: 1_000_000)

        let inside = Guardrails.cacheSecondsLeft(
            lastActivity: lastActivity,
            now: lastActivity.addingTimeInterval(120),
            window: 300
        )
        XCTAssertEqual(inside, 180)

        let atBoundary = Guardrails.cacheSecondsLeft(
            lastActivity: lastActivity,
            now: lastActivity.addingTimeInterval(300),
            window: 300
        )
        XCTAssertNil(atBoundary)

        let expired = Guardrails.cacheSecondsLeft(
            lastActivity: lastActivity,
            now: lastActivity.addingTimeInterval(301),
            window: 300
        )
        XCTAssertNil(expired)
    }

    func testUsagePaceStoreCapsAt60SamplesAndIsolatesKeys() {
        let store = UsagePaceStore()
        let base = Date(timeIntervalSince1970: 1_000_000)

        for i in 0..<75 {
            store.record(
                key: "claude:acctA",
                percent: Double(i),
                at: base.addingTimeInterval(TimeInterval(i * 10))
            )
        }
        store.record(key: "codex", percent: 50, at: base)

        XCTAssertEqual(store.sampleCount(for: "claude:acctA"), 60)
        XCTAssertEqual(store.sampleCount(for: "codex"), 1)
        XCTAssertNil(store.minutesLeft(key: "codex", now: base.addingTimeInterval(10), resetsAt: nil))
    }
}
