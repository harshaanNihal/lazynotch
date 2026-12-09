import XCTest
@testable import notchi

final class PulseAlertsTests: XCTestCase {
    func testHerdrFlagMapping() {
        XCTAssertEqual(FocusedPane.herdr(focusedFlag: true), .focused)
        XCTAssertEqual(FocusedPane.herdr(focusedFlag: false), .notFocused)
        XCTAssertEqual(FocusedPane.herdr(focusedFlag: nil), .unknown)
        let json = #"{"result":{"agents":[{"pane_id":"w1:p1","agent":"claude","focused":true},{"pane_id":"w1:p2","agent":"claude"}]}}"#
        let agents = HerdrAgent.parseList(Data(json.utf8))
        XCTAssertEqual(agents.map(\.focused), [true, nil])
    }

    func testTmuxParsing() {
        XCTAssertEqual(FocusedPane.tmux(output: "1 1 1\n"), .focused)
        XCTAssertEqual(FocusedPane.tmux(output: "0 1 1"), .notFocused)
        XCTAssertEqual(FocusedPane.tmux(output: "1 0 1"), .notFocused)
        XCTAssertEqual(FocusedPane.tmux(output: "1 1 0"), .notFocused)
        XCTAssertEqual(FocusedPane.tmux(output: ""), .unknown)
        XCTAssertEqual(FocusedPane.tmux(output: "garbage"), .unknown)
    }

    func testKittyAndWezTermParsing() {
        let ls = #"[{"is_focused":true,"tabs":[{"windows":[{"id":4,"is_focused":true},{"id":5,"is_focused":false}]}]}]"#
        XCTAssertEqual(FocusedPane.kitty(lsOutput: Data(ls.utf8), windowId: "4"), .focused)
        XCTAssertEqual(FocusedPane.kitty(lsOutput: Data(ls.utf8), windowId: "5"), .notFocused)
        XCTAssertEqual(FocusedPane.kitty(lsOutput: Data(ls.utf8), windowId: "9"), .unknown)
        XCTAssertEqual(FocusedPane.kitty(lsOutput: Data("nope".utf8), windowId: "4"), .unknown)
        let clients = #"[{"focused_pane_id":7}]"#
        XCTAssertEqual(FocusedPane.wezterm(clientsOutput: Data(clients.utf8), pane: "7"), .focused)
        XCTAssertEqual(FocusedPane.wezterm(clientsOutput: Data(clients.utf8), pane: "8"), .notFocused)
        XCTAssertEqual(FocusedPane.wezterm(clientsOutput: Data("[]".utf8), pane: "7"), .unknown)
    }

    func testTerminalMustBeInFront() {
        var asked = false
        XCTAssertEqual(FocusedPane.decide(terminalInFront: false) { asked = true; return .focused }, .notFocused)
        XCTAssertFalse(asked)
        XCTAssertEqual(FocusedPane.decide(terminalInFront: true) { .unknown }, .unknown)
    }

    func testReminderFiresOncePerWaitAndCancelsOnAnswer() {
        var book = WaitReminderBook()
        XCTAssertEqual(book.reconcile(waiting: ["a"]).arm, ["a"])
        let again = book.reconcile(waiting: ["a"])
        XCTAssertTrue(again.arm.isEmpty && again.disarm.isEmpty)
        XCTAssertEqual(book.reconcile(waiting: []).disarm, ["a"])
        XCTAssertEqual(book.reconcile(waiting: ["a"]).arm, ["a"])
    }

    func testReminderDelayAndFocusHold() {
        let now = Date(timeIntervalSince1970: 1_000_000)
        XCTAssertEqual(WaitReminderBook.delay(since: now.addingTimeInterval(-60), minutes: 3, now: now), 120)
        XCTAssertEqual(WaitReminderBook.delay(since: now.addingTimeInterval(-900), minutes: 3, now: now), 0)
        XCTAssertFalse(WaitReminderBook.shouldFire(focusPhase: .running(kind: .focus, endsAt: now.addingTimeInterval(600))))
        XCTAssertTrue(WaitReminderBook.shouldFire(focusPhase: .idle))
    }

    func testSettingsDefaults() {
        let defaults = UserDefaults(suiteName: "PulseAlertsTests-\(UUID())")!
        XCTAssertTrue(AppSettings.stayQuietInPane(in: defaults))
        XCTAssertFalse(AppSettings.waitReminderEnabled(in: defaults))
        XCTAssertEqual(AppSettings.waitReminderDelay(in: defaults), .five)
        defaults.set(10, forKey: AppSettings.waitReminderMinutesKey)
        XCTAssertEqual(AppSettings.waitReminderDelay(in: defaults), .ten)
    }
}
