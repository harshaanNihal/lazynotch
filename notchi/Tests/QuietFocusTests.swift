import XCTest
@testable import notchi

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
}
