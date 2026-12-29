import XCTest
@testable import lazynotch

/// Earlier sessions: which files count, what they are called, where they resume, and that an open one is never opened twice.
@MainActor
final class PastSessionsTests: XCTestCase {
    private var root = URL(fileURLWithPath: "/")
    private var config: URL { root.appendingPathComponent("config", isDirectory: true) }

    override func setUpWithError() throws {
        root = FileManager.default.temporaryDirectory.resolvingSymlinksInPath().appendingPathComponent("Past-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws { try FileManager.default.removeItem(at: root) }

    @discardableResult
    private func session(_ rows: [[String: Any]], in folder: String = "my app", id: String = UUID().uuidString.lowercased(), hoursAgo: Double = 1, padding: Int = 0) throws -> String {
        let directory = root.appendingPathComponent(folder, isDirectory: true)
        try FileManager.default.createDirectory(at: directory.appendingPathComponent("Sources"), withIntermediateDirectories: true)
        let project = config.appendingPathComponent("projects/\(PastSessions.encoded(directory.path))", isDirectory: true)
        try FileManager.default.createDirectory(at: project, withIntermediateDirectories: true)
        let file = project.appendingPathComponent(id + ".jsonl")
        var text = padding > 0 ? String(repeating: "x", count: padding) + "\n" : ""
        for row in rows {
            var row = row
            if row["cwd"] as? String == "." { row["cwd"] = directory.path }
            if row["cwd"] as? String == "sub" { row["cwd"] = directory.appendingPathComponent("Sources").path }
            text += String(decoding: try JSONSerialization.data(withJSONObject: row), as: UTF8.self) + "\n"
        }
        try text.write(to: file, atomically: true, encoding: .utf8)
        try FileManager.default.setAttributes([.modificationDate: Date(timeIntervalSinceNow: -hoursAgo * 3600)], ofItemAtPath: file.path)
        return id
    }

    private let typed: [String: Any] = ["type": "user", "cwd": ".", "entrypoint": "cli"]
    private func prompt(_ text: String) -> [String: Any] { ["type": "last-prompt", "lastPrompt": text] }

    func testTitlesFoldersAndOrder() async throws {
        let named = try session([typed, prompt("later words"), ["type": "ai-title", "aiTitle": "A guess"], ["type": "custom-title", "customTitle": "My name"]], hoursAgo: 3)
        let guessed = try session([["type": "user", "cwd": "sub", "entrypoint": "cli"], prompt("words"), ["type": "ai-title", "aiTitle": "A guess"]], hoursAgo: 2)
        let long = try session([typed, prompt("First line\nsecond")], hoursAgo: 1, padding: 200_000)
        let found = await PastSessions.load(configDirectories: [config], pinned: [])
        XCTAssertEqual(found.map(\.id), [long, guessed, named])
        XCTAssertEqual(found.map(\.title), ["First line", "A guess", "My name"])
        XCTAssertEqual(Set(found.map(\.directory.lastPathComponent)), ["my app"], "resumed where it began, not in the subfolder")
    }

    func testWhatIsLeftOut() async throws {
        try session([["type": "user", "cwd": ".", "entrypoint": "sdk-cli"], prompt("a script's")])
        try session([typed])
        try session([typed, prompt("<command-name>/clear</command-name>")])
        try session([typed, prompt("not a session")], id: "notes")
        let open = try session([typed, prompt("open now")])
        try session([typed, prompt("folder gone")], in: "gone")
        try FileManager.default.removeItem(at: root.appendingPathComponent("gone"))
        let found = await PastSessions.load(configDirectories: [config], pinned: [], open: [open])
        XCTAssertEqual(found.map(\.title), [])
    }

    func testALastLineLongerThanTheTailIsStillRead() async throws {
        let id = try session([typed, prompt("words"), ["type": "user", "cwd": ".", "entrypoint": "cli", "picture": String(repeating: "x", count: 100_000)]])
        let sessions = await PastSessions.load(configDirectories: [config], pinned: [])
        XCTAssertEqual(sessions.map(\.id), [id])
    }

    func testAPinnedSessionStaysHoweverOld() async throws {
        let old = try session([typed, prompt("old")], hoursAgo: 9000)
        for index in 0..<PastSessions.limit { try session([typed, prompt("new \(index)")], hoursAgo: Double(index)) }
        let without = await PastSessions.load(configDirectories: [config], pinned: [])
        XCTAssertEqual(without.count, PastSessions.limit)
        XCTAssertFalse(without.contains { $0.id == old })
        let with = await PastSessions.load(configDirectories: [config], pinned: [old])
        XCTAssertEqual(with.count, PastSessions.limit + 1)
        XCTAssertEqual(PastSessionsView.ordered(with, pinned: [old], folder: nil).first?.id, old)
        XCTAssertEqual(PastSessionsView.ordered(with, pinned: [old], folder: URL(fileURLWithPath: "/elsewhere")), [])
    }

    func testOnlySessionsWithAProcessCountAsOpen() {
        let json = Data("""
        [{"sessionId":"a","pid":12,"kind":"interactive"},{"sessionId":"b","pid":13,"kind":"background"},{"sessionId":"c","kind":"background","state":"done"},{"pid":14}]
        """.utf8)
        let open = BackgroundAgents.openSessions(in: json)
        XCTAssertEqual(open.map(\.id), ["a", "b"])
        XCTAssertEqual(open.map(\.isBackground), [false, true])
        XCTAssertTrue(BackgroundAgents.openSessions(in: Data("Error".utf8)).isEmpty)
    }

    func testResumingSendsNoTask() throws {
        let options = AgentStartOptions(resume: "a8777ae2-20d9-4752-9bca-4b956240cd1b")
        XCTAssertEqual(Array(HerdrService.startArguments(name: "n", paneId: "p", options: options).suffix(3)), ["--", "--resume", "a8777ae2-20d9-4752-9bca-4b956240cd1b"])
        let url = URL(fileURLWithPath: "/tmp/start/.claude", isDirectory: true)
        let account = ClaudeAccount(key: ClaudeAccountStore.key(for: url), directory: url, isDefault: true, name: "a", color: .allCases[0], isLazyNotchEnabled: true)
        let plan = try TmuxService.planDispatch(
            task: "Its title", directory: URL(fileURLWithPath: "/tmp/repo"), account: account, options: options, excludedKeys: [],
            home: URL(fileURLWithPath: "/tmp/start"), tmuxPath: "/t/tmux", tmuxVersionOutput: "tmux 3.4", serverRunning: true, claudePath: "/c/claude"
        ).get()
        XCTAssertEqual(Array(plan.arguments.suffix(3)), ["/c/claude", "--resume", "a8777ae2-20d9-4752-9bca-4b956240cd1b"])
    }
}
