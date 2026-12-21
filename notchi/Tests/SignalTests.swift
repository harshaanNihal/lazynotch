import XCTest
@testable import notchi

final class SignalTests: XCTestCase {
    func testDecodesSignalWithWebLink() throws {
        let data = Data(#"{"signal":{"title":" Build done ","url":"https://example.com/run/1","level":"alert"}}"#.utf8)
        let signal = try XCTUnwrap(Signal.decode(data))
        XCTAssertEqual(signal.title, "Build done")
        XCTAssertEqual(signal.url?.host, "example.com")
        XCTAssertEqual(signal.level, .alert)
    }

    func testRejectsNonWebLinksAndEmptyTitles() {
        let fileLink = Signal.decode(Data(#"{"signal":{"title":"x","url":"file:///etc/passwd"}}"#.utf8))
        XCTAssertNotNil(fileLink)
        XCTAssertNil(fileLink?.url)
        XCTAssertNil(Signal.decode(Data(#"{"signal":{"title":"   "}}"#.utf8)))
    }

    func testHookEventsAreNotSignals() {
        XCTAssertNil(Signal.decode(Data(#"{"session_id":"s","cwd":"/","event":"Stop","status":"ok"}"#.utf8)))
    }

    private func signal(_ now: Date) -> Signal { Signal(title: "t", detail: nil, url: nil, level: .info, receivedAt: now) }

    @MainActor
    func testStoreLimitsSignalsToTenAMinuteAndPlaysOnlyKeptOnes() {
        var chimes = 0
        let store = SignalStore(playSound: { chimes += 1 })
        let start = Date()
        for _ in 0..<10 { XCTAssertTrue(store.receive(signal(start), now: start)) }
        XCTAssertFalse(store.receive(signal(start), now: start))
        XCTAssertEqual(chimes, 10)
        XCTAssertTrue(store.receive(signal(start), now: start.addingTimeInterval(61)))
        XCTAssertEqual(chimes, 11)
    }

    func testSignalSoundFollowsTheAttentionPolicy() {
        XCTAssertTrue(AttentionPolicy.decide(.signal, AttentionContext()).sound)
        XCTAssertFalse(AttentionPolicy.decide(.signal, AttentionContext(terminalFocused: true)).sound)
        XCTAssertFalse(AttentionPolicy.decide(.signal, AttentionContext(focusHoldsFinishes: true)).sound)
        XCTAssertFalse(AttentionPolicy.decide(.signal, AttentionContext(isMuted: true)).sound)
    }

    func testDangerCardListsItsTwoPressKey() {
        XCTAssertEqual(QuestionPromptView.keyHintItems(isDanger: true, hasBulk: false).map(\.keys), ["⌘↩ ⌘↩"])
        XCTAssertEqual(QuestionPromptView.keyHintItems(isDanger: false, hasBulk: true).map(\.keys), ["⇧⌘↩"])
        XCTAssertTrue(QuestionPromptView.keyHintItems(isDanger: false, hasBulk: false).isEmpty)
    }

    @MainActor
    func testRingUsesDevinUsageWithoutClaudeLiveQuota() {
        let devin = DevinUsageService(readUsage: { _ in nil }, now: { Date() }, isDesktopRunning: { false })
        devin.currentUsage = QuotaPeriod(utilization: 20, resetDate: Date().addingTimeInterval(3600))
        let window = UsageWindow.tightest(defaultClaude: ClaudeUsageService(), codex: nil, devin: devin, preferring: .devin)
        XCTAssertEqual(window?.percentage, 20)
    }
}
