import XCTest
@testable import lazynotch

@MainActor
final class CrdOverdriveTests: XCTestCase {
    // MARK: R1

    func testWordDiffMarksRemovedAndAddedWords() throws {
        let segments = try XCTUnwrap(WordDiff.segments(from: "teh quick fox", to: "the quick brown fox"))
        XCTAssertEqual(segments.filter { $0.kind == .removed }.map(\.text), ["teh"])
        XCTAssertEqual(segments.filter { $0.kind == .added }.map { $0.text.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }, ["the", "brown"])
        XCTAssertEqual(segments.filter { $0.kind != .removed }.map(\.text).joined(), "the quick brown fox")
        XCTAssertEqual(segments.filter { $0.kind != .added }.map(\.text).joined(), "teh quick fox")
    }

    func testWordDiffOfEqualTextIsOneSameSegment() {
        XCTAssertEqual(WordDiff.segments(from: "a b\nc", to: "a b\nc"), [.init(kind: .same, text: "a b\nc")])
    }

    func testWordDiffSplitsCJKByCharacter() throws {
        let segments = try XCTUnwrap(WordDiff.segments(from: "今天天气很好", to: "今天天气不错"))
        XCTAssertEqual(segments.filter { $0.kind == .same }.map(\.text), ["今天天气"])
        XCTAssertEqual(segments.filter { $0.kind == .removed }.map(\.text), ["很好"])
        XCTAssertEqual(segments.filter { $0.kind == .added }.map(\.text), ["不错"])
        XCTAssertEqual(WordDiff.tokens("ab 今天x"), ["ab", " ", "今", "天", "x"])
    }

    func testWordDiffGivesUpOnVeryLongText() {
        let long = Array(repeating: "w", count: WordDiff.maxTokens).joined(separator: " ")
        XCTAssertNil(WordDiff.segments(from: long, to: "x"))
    }

    // MARK: R2

    func testStreamParserCollectsDeltasAndTheFinalResult() {
        var parser = ClaudeStreamParser()
        func delta(_ text: String) -> Data {
            Data(#"{"type":"stream_event","event":{"type":"content_block_delta","index":0,"delta":{"type":"text_delta","text":"\#(text)"}}}"#.utf8)
        }
        XCTAssertFalse(parser.consume(line: Data(#"{"type":"system","subtype":"init"}"#.utf8)))
        XCTAssertTrue(parser.consume(line: delta("Hello")))
        XCTAssertTrue(parser.consume(line: delta(" there")))
        XCTAssertEqual(parser.text, "Hello there")
        XCTAssertFalse(parser.consume(line: Data("not json".utf8)))
        XCTAssertEqual(parser.reply, "Hello there")
        parser.consume(line: Data(#"{"type":"result","is_error":false,"result":"Hello there!"}"#.utf8))
        XCTAssertEqual(parser.reply, "Hello there!")
        XCTAssertFalse(parser.isError)
    }

    func testStoreShowsPartialRepliesWhileRunning() async {
        let gate = AsyncStream<Void>.makeStream()
        let store = AskStore(streamingRunner: { _, onPartial in
            onPartial("Hel")
            for await _ in gate.stream { break }
            return "Hello"
        })
        store.setSource("src")
        store.run(action: .clearer)
        for _ in 0..<200 where store.partialReply.isEmpty { try? await Task.sleep(for: .milliseconds(5)) }
        XCTAssertEqual(store.partialReply, "Hel")
        XCTAssertTrue(store.isRunning)
        gate.continuation.yield()
        for _ in 0..<200 where store.isRunning { try? await Task.sleep(for: .milliseconds(5)) }
        XCTAssertEqual(store.result, "Hello")
        XCTAssertEqual(store.partialReply, "")
    }

    // MARK: R3

    func testAppendingAChipKeepsTheOnesThere() throws {
        let existing = Data(#"[{"title":"A","instruction":"do a"}]"#.utf8)
        let data = try XCTUnwrap(RewriteChip.appending(RewriteChip(title: "B", instruction: "do b"), to: existing))
        XCTAssertEqual(RewriteChip.decodeList(data).map(\.title), ["A", "B"])
        XCTAssertEqual(RewriteChip.decodeList(RewriteChip.appending(RewriteChip(title: "B", instruction: "x"), to: nil)).map(\.title), ["B"])
    }

    func testAppendingNeverOverwritesAnUnreadableFile() {
        XCTAssertNil(RewriteChip.appending(RewriteChip(title: "B", instruction: "x"), to: Data("{oops".utf8)))
    }

    // MARK: D2

    func testLaunchProgressMarksStepsBeforeTheCurrentOneDone() {
        var progress = LaunchProgress(usesWorktree: false)
        XCTAssertEqual(progress.steps, [.tab, .claude, .task])
        progress.advance(to: .claude)
        XCTAssertEqual(progress.state(of: .tab), .done)
        XCTAssertEqual(progress.state(of: .claude), .running)
        XCTAssertEqual(progress.state(of: .task), .pending)
        progress.fail("Claude didn't start in the new tab.")
        XCTAssertEqual(progress.state(of: .claude), .failed("Claude didn't start in the new tab."))
        XCTAssertEqual(progress.state(of: .tab), .done)
    }

    func testLaunchProgressFinishesEveryStep() {
        var progress = LaunchProgress(usesWorktree: true)
        XCTAssertEqual(progress.steps.first, .worktree)
        progress.finish()
        XCTAssertTrue(progress.steps.allSatisfy { progress.state(of: $0) == .done })
    }

    // MARK: D1

    func testHatchMatchesFolderAndStartTime() {
        let since = Date()
        XCTAssertTrue(DispatchStore.isHatch(cwd: "/tmp/proj", startedAt: since.addingTimeInterval(2), directory: "/tmp/proj", since: since))
        XCTAssertFalse(DispatchStore.isHatch(cwd: "/tmp/proj", startedAt: since.addingTimeInterval(-60), directory: "/tmp/proj", since: since))
        XCTAssertFalse(DispatchStore.isHatch(cwd: "/tmp/other", startedAt: since.addingTimeInterval(2), directory: "/tmp/proj", since: since))
    }

    // MARK: D3

    func testPickingASessionPicksItsProfile() {
        func account(_ path: String, isDefault: Bool) -> ClaudeAccount {
            let url = URL(fileURLWithPath: path, isDirectory: true)
            return ClaudeAccount(key: ClaudeAccountStore.key(for: url), directory: url, isDefault: isDefault,
                                 name: url.lastPathComponent, color: .allCases[0], isLazyNotchEnabled: true)
        }
        let main = account("/tmp/crd/.claude", isDefault: true)
        let work = account("/tmp/crd/.claude-work", isDefault: false)
        XCTAssertEqual(DispatchStore.accountKey(forConfigDirectory: work.directory, in: [main, work]), work.key)
        XCTAssertEqual(DispatchStore.accountKey(forConfigDirectory: nil, in: [main, work]), main.key)
        XCTAssertNil(DispatchStore.accountKey(forConfigDirectory: URL(fileURLWithPath: "/tmp/crd/.claude-gone"), in: [main, work]))
    }
}
