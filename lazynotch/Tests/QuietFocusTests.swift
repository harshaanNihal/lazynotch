import XCTest
@testable import lazynotch

@MainActor
final class QuietFocusTests: XCTestCase {
    private let key = ProviderSessionKey(provider: .claude, rawSessionId: "s1")
    private func running(_ kind: FocusKind) -> FocusPhase { .running(kind: kind, endsAt: Date().addingTimeInterval(60)) }

    func testHoldsOnlyDuringFocusWithSettingOn() {
        XCTAssertTrue(QuietFocus.shouldHold(phase: running(.focus), settingOn: true))
        XCTAssertFalse(QuietFocus.shouldHold(phase: running(.rest), settingOn: true))
        XCTAssertFalse(QuietFocus.shouldHold(phase: .idle, settingOn: true))
        XCTAssertFalse(QuietFocus.shouldHold(phase: running(.focus), settingOn: false))
    }

    func testPausedFocusKeepsHoldingAndOnlyLeavingFocusReleases() {
        XCTAssertFalse(QuietFocus.shouldRelease(phase: running(.focus)))
        XCTAssertFalse(QuietFocus.shouldRelease(phase: .paused(kind: .focus, remaining: 30)))
        XCTAssertTrue(QuietFocus.shouldRelease(phase: .idle))
        XCTAssertTrue(QuietFocus.shouldRelease(phase: running(.rest)))
    }

    func testReleaseClearsHeldAndReportsWhetherAnythingWasHeld() {
        let timer = FocusTimer(defaults: UserDefaults(suiteName: "QuietFocusTests")!)
        let quiet = QuietFocus(timer: timer)
        XCTAssertFalse(quiet.release())
        timer.start(.focus)
        XCTAssertTrue(quiet.holdIfFocusing(sessionKey: key, name: "a", settingOn: true))
        XCTAssertEqual(quiet.held.count, 1)
        XCTAssertTrue(quiet.release())
        XCTAssertTrue(quiet.held.isEmpty)
        XCTAssertEqual(quiet.summary.count, 1)
        timer.reset()
    }

    func testFinishKeepsItsPlaceOnTheBarAcrossPauseAndExtend() {
        let timer = FocusTimer(defaults: UserDefaults(suiteName: "QuietFocusTests")!)
        let quiet = QuietFocus(timer: timer)
        timer.start(.focus, duration: 600)
        XCTAssertTrue(quiet.holdIfFocusing(sessionKey: key, name: "a", settingOn: true))
        let finish = quiet.held[0]
        XCTAssertEqual(finish.barFraction(runDuration: timer.currentDuration), 0, accuracy: 0.01)
        timer.pause()
        timer.resume()
        XCTAssertEqual(quiet.held[0].barFraction(runDuration: timer.currentDuration), 0, accuracy: 0.01)

        let halfway = HeldFinish(sessionKey: key, name: "a", finishedAt: Date(), elapsed: 300)
        XCTAssertEqual(halfway.barFraction(runDuration: 600), 0.5)
        timer.extend(by: 600)
        XCTAssertEqual(halfway.barFraction(runDuration: timer.currentDuration), 0.25)
        XCTAssertEqual(halfway.barFraction(runDuration: 0), 0)
        timer.reset()
    }
}

@MainActor
final class FocusCreatureTests: XCTestCase {
    func testGlowDrainsWithTheRunAndStepsByMinuteWhenStill() {
        XCTAssertEqual(FocusCreature.glowLevel(elapsed: 0, duration: 1500, stepped: false), 1)
        XCTAssertEqual(FocusCreature.glowLevel(elapsed: 1500, duration: 1500, stepped: false), FocusCreature.drainedGlow, accuracy: 1e-9)
        XCTAssertEqual(
            FocusCreature.glowLevel(elapsed: 119, duration: 1500, stepped: true),
            FocusCreature.glowLevel(elapsed: 60, duration: 1500, stepped: false)
        )
        XCTAssertEqual(FocusCreature.glowLevel(elapsed: 10, duration: 0, stepped: false), 1)
    }

    func testRevealProgressInvertsTheRevealCurve() {
        for level in [FocusCreature.drainedGlow, 0.3, 0.5, 0.9, 1] {
            let progress = FocusCreature.revealProgress(forGlow: level)
            XCTAssertEqual(CreatureSignature.revealStrength(progress: progress, rank: 0), level, accuracy: 1e-6)
        }
    }

    func testEyesCloseInTheLastMinuteOfFocusOnly() {
        let focus = FocusPhase.running(kind: .focus, endsAt: Date())
        XCTAssertEqual(FocusCreature.mood(phase: focus, remaining: 61), .working)
        XCTAssertEqual(FocusCreature.mood(phase: focus, remaining: 60), .idle)
        XCTAssertEqual(FocusCreature.mood(phase: .paused(kind: .focus, remaining: 30), remaining: 30), .idle)
        XCTAssertEqual(FocusCreature.mood(phase: .running(kind: .rest, endsAt: Date()), remaining: 200), .idle)
        XCTAssertEqual(FocusCreature.mood(phase: .idle, remaining: 1500), .working)
    }
}
