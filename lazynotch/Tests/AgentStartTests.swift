import AppKit
import XCTest
@testable import lazynotch

/// Starting an agent: its model, effort and files reach every way of starting one, and one without a terminal says so.
@MainActor
final class AgentStartTests: XCTestCase {
    private let options = AgentStartOptions(
        model: .opus, effort: .high,
        files: [URL(fileURLWithPath: "/tmp/App Support/picture-1.png"), URL(fileURLWithPath: "/tmp/odd*name.txt")]
    )
    /// The second file's name is a pattern, so Claude asks for that one.
    private let flags = ["--model", "opus", "--effort", "high", "--allowedTools", "Read(//tmp/App Support/picture-1.png)"]
    private let told = "Fix it Attached files: \"/tmp/App Support/picture-1.png\", \"/tmp/odd*name.txt\""

    private func folder() throws -> URL {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("AgentStart-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        addTeardownBlock { try? FileManager.default.removeItem(at: url) }
        return url
    }

    func testEveryLauncherGetsTheModelEffortAndFiles() throws {
        XCTAssertEqual(options.claudeArguments, flags)
        XCTAssertEqual(options.prompt(for: "Fix it"), told)
        XCTAssertEqual(BackgroundAgents.startArguments(task: "Fix it", options: options), ["--bg"] + flags + ["--", told])
        XCTAssertEqual(
            HerdrService.startArguments(name: "n", paneId: "w1:p1", options: options),
            ["agent", "start", "n", "--kind", "claude", "--pane", "w1:p1", "--timeout", "60000", "--"] + flags
        )
        let url = URL(fileURLWithPath: "/tmp/start/.claude", isDirectory: true)
        let account = ClaudeAccount(key: ClaudeAccountStore.key(for: url), directory: url, isDefault: true, name: "a", color: .allCases[0], isLazyNotchEnabled: true)
        let plan = try TmuxService.planDispatch(
            task: "Fix it", directory: URL(fileURLWithPath: "/tmp/repo"), account: account, options: options, excludedKeys: [],
            home: URL(fileURLWithPath: "/tmp/start"), tmuxPath: "/t/tmux", tmuxVersionOutput: "tmux 3.4", serverRunning: true, claudePath: "/c/claude"
        ).get()
        XCTAssertEqual(Array(plan.arguments.suffix(flags.count + 3)), ["/c/claude"] + flags + ["--", told])
    }

    func testDefaultsAddNothing() {
        XCTAssertEqual(AgentStartOptions().claudeArguments, [])
        XCTAssertEqual(AgentStartOptions().prompt(for: "Fix it"), "Fix it")
        XCTAssertFalse(HerdrService.startArguments(name: "n", paneId: "p", options: AgentStartOptions()).contains("--"))
        XCTAssertEqual(BackgroundAgents.startArguments(task: "-x", options: AgentStartOptions()), ["--bg", "--", "-x"])
    }

    func testAFileNameThatIsAPatternGetsNoRule() {
        for name in ["a*", "a?", "a(b)", "a[b]", "a{b}", "a,b", "a\"b", "a\nb", "!a"] {
            XCTAssertNil(AgentStartOptions.readRule(for: URL(fileURLWithPath: "/tmp/\(name)")), name)
        }
    }

    func testDispatchWorksWithoutHerdrOrTmux() {
        func usable(_ installed: [DispatchBackend], _ choice: String?, tmux: Bool = false) -> DispatchBackend? {
            DispatchBackend.usable(installed: installed, choice: choice) { tmux }
        }
        XCTAssertEqual(usable([.background], nil), .background)
        XCTAssertNil(usable([], "herdr"))
        XCTAssertEqual(usable([.herdr, .tmux, .background], nil), .herdr, "as before, Herdr comes first")
        XCTAssertEqual(usable([.herdr, .tmux, .background], "background"), .background)
        XCTAssertEqual(usable([.herdr, .tmux, .background], "tmux", tmux: true), .tmux)
        XCTAssertEqual(usable([.herdr, .tmux, .background], "tmux"), .herdr, "tmux with no session running")
        XCTAssertEqual(usable([.tmux, .background], nil), .background)
        XCTAssertEqual(usable([.tmux, .background], nil, tmux: true), .tmux)
        XCTAssertFalse(LaunchProgress(usesWorktree: false, opensTab: false).steps.contains(.tab))
    }

    func testARefusalNamesTheFolderAndWhatToDo() {
        let directory = URL(fileURLWithPath: "/tmp/new-repo")
        let refusal = BackgroundAgents.failure(output: "Workspace not trusted. Run `claude` in /tmp/new-repo once", directory: directory)
        XCTAssertEqual(refusal, .notTrusted(folder: "/tmp/new-repo"))
        XCTAssertEqual(BackgroundAgents.failure(output: "\nerror: unknown option '--bg'\n", directory: directory), .failed("error: unknown option '--bg'"))
    }

    func testAnExcludedProfileNeverStartsInTheBackground() throws {
        let suite = "AgentStartTests-\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let url = URL(fileURLWithPath: "/tmp/start-refuse/.claude", isDirectory: true)
        let account = ClaudeAccount(key: ClaudeAccountStore.key(for: url), directory: url, isDefault: true, name: "a", color: .allCases[0], isLazyNotchEnabled: true)
        defaults.set([account.key], forKey: ClaudeAccountStore.excludedAccountsKey)
        XCTAssertThrowsError(try BackgroundAgents.start(task: "x", directory: url, account: account, options: AgentStartOptions(), defaults: defaults)) {
            XCTAssertEqual($0 as? BackgroundAgentError, .excludedAccount)
        }
    }

    // MARK: Pictures

    func testTestsNeverTouchTheInstalledAppsPictures() {
        XCTAssertFalse(DispatchPictures().root.path.contains("Application Support"))
    }

    func testOnlyOldDraftFoldersAreRemoved() throws {
        let pictures = DispatchPictures(root: try folder())
        let draft = UUID()
        let first = try pictures.save(Data([1]), draft: draft)
        XCTAssertEqual(try pictures.save(Data([2]), draft: draft).lastPathComponent, "picture-2.png")
        let mode = try FileManager.default.attributesOfItem(atPath: first.deletingLastPathComponent().path)[.posixPermissions] as? Int
        XCTAssertEqual(mode, 0o700)
        let other = pictures.root.appendingPathComponent("Something else", isDirectory: true)
        try FileManager.default.createDirectory(at: other, withIntermediateDirectories: true)

        pictures.removeOld(now: Date().addingTimeInterval(DispatchPictures.keptFor - 60))
        XCTAssertTrue(FileManager.default.fileExists(atPath: first.path))
        pictures.removeOld(now: Date().addingTimeInterval(DispatchPictures.keptFor + 60))
        XCTAssertFalse(FileManager.default.fileExists(atPath: first.path))
        XCTAssertTrue(FileManager.default.fileExists(atPath: other.path))
    }

    func testTakingAFileOffNeverDeletesTheUsersOwn() throws {
        let root = try folder()
        let own = root.appendingPathComponent("own.txt")
        try Data([1]).write(to: own)
        let store = DispatchStore()
        store.pictures = DispatchPictures(root: root.appendingPathComponent("Attachments"))
        store.attach([own])
        store.detach(own)
        XCTAssertTrue(store.files.isEmpty)
        XCTAssertTrue(FileManager.default.fileExists(atPath: own.path))
        store.attach((1...9).map { URL(fileURLWithPath: "/tmp/\($0)") })
        XCTAssertEqual(store.files.count, DispatchStore.maxFiles)
    }

    func testPastingTakesAPictureAndLeavesText() throws {
        let pasteboard = NSPasteboard.withUniqueName()
        defer { pasteboard.releaseGlobally() }
        let store = DispatchStore()
        store.pictures = DispatchPictures(root: try folder())
        let image = NSImage(size: NSSize(width: 4, height: 4), flipped: false) { NSColor.red.setFill(); $0.fill(); return true }
        pasteboard.clearContents()
        pasteboard.writeObjects([image])
        XCTAssertFalse(store.pasteAttachments(from: pasteboard), "another page is showing")
        store.isLineVisible = true
        XCTAssertTrue(store.pasteAttachments(from: pasteboard))
        let saved = try XCTUnwrap(store.files.first)
        XCTAssertNotNil(NSImage(contentsOf: saved))
        store.detach(saved)
        XCTAssertFalse(FileManager.default.fileExists(atPath: saved.path))

        pasteboard.clearContents()
        pasteboard.setString("text", forType: .string)
        XCTAssertFalse(store.pasteAttachments(from: pasteboard))
    }

    // MARK: Background sessions

    func testABackgroundSessionHasNoTerminalUntilItMovesToOne() {
        let capabilities = AgentProvider.claude.capabilities
        let session = SessionData(sessionId: "a8777ae2-20d9-4752-9bca-4b956240cd1b", provider: .claude, cwd: "/tmp/project")
        session.seed { $0.mergeRuntime(ObservedContext(cwd: "/tmp", herdrPaneId: "w1:p1"), capabilities: capabilities) }
        XCTAssertFalse(session.isBackground)
        session.seed { $0.mergeRuntime(ObservedContext(cwd: "/tmp", isBackground: true), capabilities: capabilities) }
        XCTAssertTrue(session.isBackground)
        XCTAssertNil(session.herdrPaneId)

        var opened: [String] = []
        let service = TerminalJumpService(
            openURL: { _ in XCTFail("nothing else opens"); return false }, processSnapshot: { _ in nil }, bundleIdentifierForProcess: { _ in nil },
            activateProcess: { _ in false }, activateApplication: { _ in false }, focusBackend: { _ in XCTFail("it has no pane") },
            openBackground: { opened.append($0.rawSessionId); return true }
        )
        XCTAssertTrue(service.jump(to: session))
        XCTAssertEqual(opened, [session.rawSessionId])
        XCTAssertEqual(PersistedSession(session).background, true)
    }

    func testTheAttachScriptQuotesItsPathsAndRemovesItself() throws {
        XCTAssertEqual(BackgroundAgents.attachId(forSession: "a8777ae2-20d9-4752"), "a8777ae2")
        XCTAssertNil(BackgroundAgents.attachId(forSession: "$(id)-1234"))
        let root = try folder()
        let odd = root.appendingPathComponent("it's $(odd)", isDirectory: true)
        try FileManager.default.createDirectory(at: odd, withIntermediateDirectories: true)
        let fake = odd.appendingPathComponent("claude")
        try "#!/bin/sh\necho \"$PWD|$CLAUDE_CONFIG_DIR|$*\"\n".write(to: fake, atomically: true, encoding: .utf8)
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: fake.path)
        let script = root.appendingPathComponent("open.command")
        try BackgroundAgents.terminalScript(claudePath: fake.path, arguments: ["attach", "a8777ae2"], directory: odd.path, configDir: "/tmp/it's")
            .write(to: script, atomically: true, encoding: .utf8)
        let result = try XCTUnwrap(runProcessWithStatus(executablePath: "/bin/zsh", arguments: ["-f", script.path]))
        let words = String(decoding: result.stdout, as: UTF8.self).trimmingCharacters(in: .newlines).split(separator: "|").map(String.init)
        XCTAssertTrue(words[0].hasSuffix("it's $(odd)"), words[0])
        XCTAssertEqual(Array(words.dropFirst()), ["/tmp/it's", "attach a8777ae2"])
        XCTAssertFalse(FileManager.default.fileExists(atPath: script.path))
    }

    func testClaudesWarmProcessIsNotAnAgent() {
        XCTAssertTrue(ProcessDiscoveryService.isClaudeBackgroundHelper(args: ["claude bg-spare"]))
        XCTAssertTrue(ProcessDiscoveryService.isClaudeBackgroundHelper(args: ["/Users/me/.local/bin/claude", "bg-pty-host"]))
        XCTAssertFalse(ProcessDiscoveryService.isClaudeBackgroundHelper(args: ["claude", "--resume", "bg-work"]))
    }
}
