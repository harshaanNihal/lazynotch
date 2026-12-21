import XCTest
@testable import lazynotch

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
            AskTurn(request: "make it friendlier", reply: "reply 2", isTyped: true),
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

    func testFailedRequestIsKeptAndRetried() async {
        struct Boom: Error {}
        let attempts = NSLock()
        nonisolated(unsafe) var count = 0
        let store = AskStore(runner: { _ in
            attempts.lock(); defer { attempts.unlock() }
            count += 1
            if count == 1 { throw Boom() }
            return "ok"
        })
        store.setSource("text")
        store.instruction = "do it"
        store.runCustom()
        await waitForIdle(store)
        XCTAssertEqual(store.failedRequestText, "do it")
        store.retry()
        await waitForIdle(store)
        XCTAssertEqual(store.result, "ok")
        XCTAssertNil(store.failedRequestText)
    }

    func testSetupFailuresShowTheirOwnSentenceAndNoAccountCannotRetry() async {
        for (error, canRetry) in [(ClaudeAskError.noAccount, false), (ClaudeAskError.cliNotFound, true)] {
            let store = AskStore(runner: { _ in throw error })
            store.setSource("text")
            store.instruction = "do it"
            store.runCustom()
            await waitForIdle(store)
            XCTAssertEqual(store.setupFailure, error)
            XCTAssertEqual(store.canRetry, canRetry)
        }
        struct Boom: Error {}
        let store = AskStore(runner: { _ in throw Boom() })
        store.setSource("text")
        store.instruction = "do it"
        store.runCustom()
        await waitForIdle(store)
        XCTAssertNil(store.setupFailure)
        XCTAssertTrue(store.canRetry)
    }

    func testMalformedCommandIsNotSentToClaude() async {
        let runner = FakeRunner()
        let store = AskStore(runner: { runner.run($0) })
        store.setSource("text")
        store.instruction = "> focus abc"
        store.runCustom()
        await waitForIdle(store)
        XCTAssertTrue(runner.recorded.isEmpty)
        XCTAssertNotNil(store.commandNote, "a usage hint, not a failure")
        XCTAssertEqual(store.phase, .idle)
    }

    func testOpenCommandOnlyAcceptsHTTPAndHTTPS() {
        XCTAssertEqual(RewriteCommand("> open http://example.com"), .open(URL(string: "http://example.com")!))
        XCTAssertEqual(RewriteCommand("> open https://example.com/a"), .open(URL(string: "https://example.com/a")!))
        XCTAssertEqual(RewriteCommand("> open example.com"), .open(URL(string: "https://example.com")!))
        XCTAssertNil(RewriteCommand("> open file:///Applications/Foo.app"))
        XCTAssertNil(RewriteCommand("> open ssh://host/x"))
        XCTAssertNil(RewriteCommand("> open x-apple.systempreferences://foo"))
    }
}

@MainActor
final class AskCommandFailureTests: XCTestCase {
    func testAFailedOpenIsReportedAndIsNotAClaudeFailure() {
        let store = AskStore(runner: { _ in "" })
        store.openURL = { _ in false }
        store.instruction = "> open https://example.com"
        store.runCustom()
        guard case .failed(let message) = store.phase else { return XCTFail("expected a failure, got \(store.phase)") }
        XCTAssertTrue(message.contains("example.com"))
        XCTAssertFalse(store.isClaudeFailure)
        XCTAssertNil(store.commandNote)
    }

    func testEditingTheInstructionClearsACommandFailureButNotAClaudeFailure() async {
        let store = AskStore(runner: { _ in "" })
        store.openURL = { _ in false }
        store.instruction = "> open https://example.com"
        store.runCustom()
        store.clearCommandFailure()
        XCTAssertEqual(store.phase, .idle)

        struct Boom: Error {}
        let failing = AskStore(runner: { _ in throw Boom() })
        failing.setSource("text")
        failing.instruction = "do it"
        failing.runCustom()
        for _ in 0..<100 where failing.phase == .running || failing.phase == .idle { try? await Task.sleep(for: .milliseconds(10)) }
        guard case .failed = failing.phase else { return XCTFail("expected the run to fail first") }
        failing.clearCommandFailure()
        guard case .failed = failing.phase else { return XCTFail("a Claude failure must stay") }
    }

    func testASuccessfulOpenConfirmsAndLeavesNoFailure() {
        let store = AskStore(runner: { _ in "" })
        var opened: URL?
        store.openURL = { opened = $0; return true }
        store.instruction = "> open https://example.com"
        store.runCustom()
        XCTAssertEqual(opened?.host, "example.com")
        XCTAssertEqual(store.phase, .idle)
        XCTAssertNotNil(store.commandNote)
    }
}
