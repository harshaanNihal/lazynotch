import AppKit
import XCTest
@testable import lazynotch

/// Questions about a folder: what Claude may do there, and that the page keeps text and folder apart.
@MainActor
final class AskFolderTests: XCTestCase {
    private let folder = URL(fileURLWithPath: "/tmp/project", isDirectory: true)

    private func value(_ flag: String, in arguments: [String]) -> String? {
        arguments.firstIndex(of: flag).map { arguments[$0 + 1] }
    }

    func testAFolderQuestionMayOnlyReadAndNobodyIsAskedForMore() {
        let arguments = ClaudeAskRunner.arguments(systemPrompt: "s", readsFolder: true)
        XCTAssertEqual(value("--tools", in: arguments), "Read,Grep,Glob")
        XCTAssertEqual(value("--permission-mode", in: arguments), "dontAsk")
        XCTAssertEqual(value("--setting-sources", in: arguments), "", "the folder's own settings can't allow more")
        XCTAssertTrue(arguments.contains("--strict-mcp-config"))
        for flag in ["--allowedTools", "--allowed-tools", "--add-dir", "--dangerously-skip-permissions", "--mcp-config"] {
            XCTAssertFalse(arguments.contains(flag), flag)
        }
        XCTAssertEqual(value("--tools", in: ClaudeAskRunner.arguments(systemPrompt: "s")), "", "text gets no tools at all")
    }

    func testTheWholeHomeFolderIsRefused() {
        let home = URL(fileURLWithPath: "/Users/someone", isDirectory: true)
        for path in ["/", "/Users", "/Users/someone", "/Users/someone/", "/Users/someone/work/.."] {
            XCTAssertFalse(AskStore.canAsk(about: URL(fileURLWithPath: path), home: home), path)
        }
        for path in ["/Users/someone/work", "/Users/someone-else", "/opt/thing"] {
            XCTAssertTrue(AskStore.canAsk(about: URL(fileURLWithPath: path), home: home), path)
        }
        let store = AskStore(runner: { _ in "" })
        store.setFolder(FileManager.default.homeDirectoryForCurrentUser)
        XCTAssertNil(store.folder)
        XCTAssertNotNil(store.commandNote)
    }

    func testQuestionsCarryTheFolderAndWhatWasSaidBefore() async throws {
        let sent = Sent()
        let store = AskStore(runner: { request in
            await sent.add(request)
            return "In main.swift"
        })
        store.setSource("some text")
        store.setFolder(folder)
        XCTAssertEqual(store.sourceText, "")
        for question in ["Where does it start?", "And the tests?"] {
            store.instruction = question
            store.runCustom()
            for _ in 0..<200 where store.isRunning { try await Task.sleep(for: .milliseconds(5)) }
        }
        let requests = await sent.requests
        XCTAssertEqual(requests.map(\.folder), [folder, folder])
        XCTAssertTrue(requests[1].userMessage.contains("Where does it start?"))
        XCTAssertTrue(requests[1].userMessage.contains("In main.swift"))
        XCTAssertFalse(requests[0].userMessage.contains("some text"))
        XCTAssertFalse(store.turns.contains(where: \.isTyped), "a question isn't offered as a chip for text")

        store.setSource("other text")
        XCTAssertNil(store.folder)
        XCTAssertTrue(store.turns.isEmpty)
        store.setFolder(folder)
        store.setFolder(nil)
        store.instruction = "Hello"
        store.runCustom()
        for _ in 0..<200 where store.isRunning { try await Task.sleep(for: .milliseconds(5)) }
        let last = await sent.requests.last
        XCTAssertNil(last?.folder)
    }

    func testALongPasteStaysAQuestionAboutTheFolder() {
        let store = AskStore(runner: { _ in "" })
        store.setFolder(folder)
        store.instruction = "Why this error?\nline 2"
        XCTAssertFalse(store.absorbPastedSource())
        XCTAssertEqual(store.folder, folder)
    }
}

private actor Sent {
    private(set) var requests: [ClaudeAskRequest] = []
    func add(_ request: ClaudeAskRequest) { requests.append(request) }
}
