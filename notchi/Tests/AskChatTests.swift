import XCTest
@testable import notchi

@MainActor
final class AskChatTests: XCTestCase {
    /// Records every request and replies "reply 1", "reply 2", …
    private final class FakeRunner: @unchecked Sendable {
        private let lock = NSLock()
        private var requests: [ClaudeAskRequest] = []

        var recorded: [ClaudeAskRequest] { lock.withLock { requests } }

        func run(_ request: ClaudeAskRequest) -> String {
            lock.withLock {
                requests.append(request)
                return "reply \(requests.count)"
            }
        }
    }

    private func waitForIdle(_ store: AskStore) async {
        for _ in 0..<200 where store.isRunning {
            try? await Task.sleep(for: .milliseconds(5))
        }
    }

    func testFollowUpSendsTheSourceAndEveryEarlierExchange() async {
        let runner = FakeRunner()
        let store = AskStore(runner: { runner.run($0) })
        store.setSource("teh draft")

        store.run(action: .fixGrammar)
        await waitForIdle(store)
        store.instruction = "make it friendlier"
        store.runCustom()
        await waitForIdle(store)

        XCTAssertEqual(store.turns, [
            AskTurn(request: AskAction.fixGrammar.title, reply: "reply 1"),
            AskTurn(request: "make it friendlier", reply: "reply 2"),
        ])
        XCTAssertEqual(store.instruction, "")
        XCTAssertEqual(store.result, "reply 2")
        let followUp = runner.recorded[1]
        XCTAssertEqual(followUp.systemPrompt, ClaudeAskRequest.followUpSystemPrompt)
        XCTAssertTrue(followUp.userMessage.contains("<text>\nteh draft\n</text>"))
        XCTAssertTrue(followUp.userMessage.contains("<reply>\nreply 1\n</reply>"))
        XCTAssertTrue(followUp.userMessage.hasSuffix("<instruction>\nmake it friendlier\n</instruction>"))
    }

    func testAChipAfterAReplyRefinesTheReplyNotTheSource() async {
        let runner = FakeRunner()
        let store = AskStore(runner: { runner.run($0) })
        store.setSource("original")

        store.run(action: .clearer)
        await waitForIdle(store)
        store.run(action: .shorter)
        await waitForIdle(store)

        XCTAssertEqual(runner.recorded[1], .action(.shorter, source: "reply 1"))
        XCTAssertEqual(store.turns.count, 2)
    }

    func testNewChatAndANewSourceStartTheChatOver() async {
        let runner = FakeRunner()
        let store = AskStore(runner: { runner.run($0) })
        store.setSource("one")
        store.run(action: .clearer)
        await waitForIdle(store)

        store.newChat()
        XCTAssertTrue(store.turns.isEmpty)
        XCTAssertEqual(store.sourceText, "one")

        store.run(action: .clearer)
        await waitForIdle(store)
        store.setSource("two")
        XCTAssertTrue(store.turns.isEmpty)
    }
}
