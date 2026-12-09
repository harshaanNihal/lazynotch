import XCTest
@testable import notchi

@MainActor
final class ScreenHandoffTests: XCTestCase {
    private let tmux = TerminalTarget.tmux(socket: "/tmp/s", pane: "%1")

    func testOnlyAgentsWithAKnownTerminalTakeAScreenshot() {
        XCTAssertEqual(ScreenHandoff.target(memberId: "claude:1", mood: .working, sessionTarget: tmux), tmux)
        XCTAssertNil(ScreenHandoff.target(memberId: "claude:1", mood: .idle, sessionTarget: nil))
        XCTAssertNil(ScreenHandoff.target(memberId: "proc:4242", mood: .idle, sessionTarget: nil))
        XCTAssertEqual(ScreenHandoff.target(memberId: "herdr:w1-p2", mood: .idle, sessionTarget: nil), .herdr(paneId: "w1-p2"))
    }

    func testAnAgentWaitingOnAQuestionRefusesTheDrop() {
        XCTAssertNil(ScreenHandoff.target(memberId: "claude:1", mood: .needsYou, sessionTarget: tmux))
        XCTAssertNil(ScreenHandoff.target(memberId: "herdr:w1-p2", mood: .needsYou, sessionTarget: nil))
    }

    func testPathKeepsItsSpacesEscapedAsOneWord() {
        let url = URL(fileURLWithPath: "/Users/me/Desktop/Screenshot 2026-12-09 at 10.01.49.png")
        XCTAssertEqual(ScreenHandoff.promptText(for: url), #"/Users/me/Desktop/Screenshot\ 2026-12-09\ at\ 10.01.49.png"#)
    }
}
