import XCTest
@testable import lazynotch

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

    func testBoundedCheckAnswersFocusedNotFocusedUnknownAndTimeout() async {
        let focused = await FocusedPane.bounded(timeout: 1) { .focused }
        let notFocused = await FocusedPane.bounded(timeout: 1) { .notFocused }
        let unknown = await FocusedPane.bounded(timeout: 1) { .unknown }
        XCTAssertEqual([focused, notFocused, unknown], [.focused, .notFocused, .unknown])
        let started = Date()
        let timedOut = await FocusedPane.bounded(timeout: 0.1) { Thread.sleep(forTimeInterval: 0.6); return .focused }
        XCTAssertEqual(timedOut, .unknown)
        XCTAssertLessThan(Date().timeIntervalSince(started), 0.5)
    }

    func testAppleScriptFocusMapping() {
        // A multiplexer's active pane says nothing while an editor or another app is in front.
        let tmux = TerminalTarget.tmux(socket: "/s", pane: "%1")
        XCTAssertFalse(FocusedPane.canTrustPane(tmux, frontBundleId: "com.microsoft.VSCode"))
        XCTAssertFalse(FocusedPane.canTrustPane(tmux, frontBundleId: nil))
        XCTAssertTrue(FocusedPane.canTrustPane(tmux, frontBundleId: "com.mitchellh.ghostty"))
        XCTAssertFalse(FocusedPane.canTrustPane(.wezterm(socket: nil, pane: "7"), frontBundleId: "com.mitchellh.ghostty"))
        XCTAssertTrue(TerminalFocusDetector.editorBundleIds.isSubset(of: TerminalFocusDetector.terminalBundleIds))
        XCTAssertEqual(FocusedPane.appleScriptState(true), .focused)
        XCTAssertEqual(FocusedPane.appleScriptState(false), .notFocused)
        XCTAssertEqual(FocusedPane.appleScriptState(nil), .unknown)
        XCTAssertEqual(FocusedPane.timeout(for: .iterm(sessionId: "ABC")), 1.5)
        XCTAssertEqual(FocusedPane.timeout(for: .tmux(socket: "/s", pane: "%1")), 0.5)
    }

    func testAppleTerminalFocusedScriptAndSeam() {
        let script = TerminalBackends.appleTerminalIsFocusedScript(tty: "/dev/ttys004")
        XCTAssertTrue(script.contains("tell application \"Terminal\""))
        XCTAssertTrue(script.contains("if not frontmost then return \"false\""))
        XCTAssertTrue(script.contains("(tty of selected tab of front window) is \"/dev/ttys004\""))
        XCTAssertNil(TerminalBackends.isAppleTerminalTabFocused(tty: "/dev/ttys004", enabled: false, run: { _ in "true" }))
        XCTAssertNil(TerminalBackends.isAppleTerminalTabFocused(tty: "bad", enabled: true, run: { _ in "true" }))
    }

    func testReminderFiresOncePerWaitAndCancelsOnAnswer() {
        var book = WaitReminderBook()
        XCTAssertEqual(book.reconcile(waiting: ["a"]).arm, ["a"])
        let again = book.reconcile(waiting: ["a"])
        XCTAssertTrue(again.arm.isEmpty && again.disarm.isEmpty)
        XCTAssertEqual(book.reconcile(waiting: []).disarm, ["a"])
        XCTAssertEqual(book.reconcile(waiting: ["a"]).arm, ["a"])
    }

    func testReminderDelay() {
        let now = Date(timeIntervalSince1970: 1_000_000)
        XCTAssertEqual(WaitReminderBook.delay(since: now.addingTimeInterval(-60), minutes: 3, now: now), 120)
        XCTAssertEqual(WaitReminderBook.delay(since: now.addingTimeInterval(-900), minutes: 3, now: now), 0)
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
