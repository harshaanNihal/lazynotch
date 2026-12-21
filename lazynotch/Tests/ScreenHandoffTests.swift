import XCTest
@testable import lazynotch

@MainActor
final class ScreenHandoffTests: XCTestCase {
    private let tmux = TerminalTarget.tmux(socket: "/tmp/s", pane: "%1")

    private let session = AgentID.session(ProviderSessionKey(provider: .claude, rawSessionId: "1"))

    func testOnlyAgentsWithAKnownTerminalTakeAScreenshot() {
        XCTAssertEqual(ScreenHandoff.target(id: session, mood: .working, sessionTarget: tmux), tmux)
        XCTAssertNil(ScreenHandoff.target(id: session, mood: .idle, sessionTarget: nil))
        XCTAssertNil(ScreenHandoff.target(id: .process(4242), mood: .idle, sessionTarget: nil))
        XCTAssertEqual(ScreenHandoff.target(id: .herdrPane("w1-p2"), mood: .idle, sessionTarget: nil), .herdr(paneId: "w1-p2"))
    }

    func testAnAgentWaitingOnAQuestionRefusesTheDrop() {
        XCTAssertNil(ScreenHandoff.target(id: session, mood: .needsYou, sessionTarget: tmux))
        XCTAssertNil(ScreenHandoff.target(id: .herdrPane("w1-p2"), mood: .needsYou, sessionTarget: nil))
    }
}

final class ScreenHandoffStateTests: XCTestCase {
    private let tmux = TerminalTarget.tmux(socket: "/tmp/s", pane: "%1")
    private let file = URL(fileURLWithPath: "/tmp/shot.png")

    func testSentIsOnlyTrueWhenTheSendSucceeds() async {
        var typed: String?
        let sent = await ScreenHandoff.give(file, via: tmux) { _, text in typed = text; return true }
        XCTAssertTrue(sent)
        XCTAssertEqual(typed, "/tmp/shot.png")
        let failed = await ScreenHandoff.give(file, via: tmux) { _, _ in false }
        XCTAssertFalse(failed)
    }

    func testNoTargetOrNonFileURLNeverSends() async {
        var called = false
        let noTarget = await ScreenHandoff.give(file, via: nil) { _, _ in called = true; return true }
        let web = await ScreenHandoff.give(URL(string: "https://example.com")!, via: tmux) { _, _ in called = true; return true }
        XCTAssertFalse(noTarget)
        XCTAssertFalse(web)
        XCTAssertFalse(called)
    }

    func testFolderProblemNamesWhyTheEmptyPageIsEmpty() {
        let folder = URL(fileURLWithPath: "/tmp/Shots")
        struct Denied: Error {}
        XCTAssertNil(ClipStore.folderProblem(for: folder, exists: { _ in true }, list: { _ in }))
        XCTAssertEqual(ClipStore.folderProblem(for: folder, exists: { _ in false }, list: { _ in }), .missing)
        XCTAssertEqual(ClipStore.folderProblem(for: folder, exists: { _ in true }, list: { _ in throw Denied() }), .unreadable)
    }
}
