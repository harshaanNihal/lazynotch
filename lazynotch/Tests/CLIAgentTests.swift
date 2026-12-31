import XCTest
@testable import lazynotch

/// OpenCode, Gemini CLI and Copilot CLI: what lazyNotch writes for them, and what their events become.
@MainActor
final class CLIAgentTests: XCTestCase {
    private var home: URL!
    private var servers: [SocketServer] = []
    private var fileManager: FileManager { .default }

    override func setUpWithError() throws {
        // Short, because a socket path has a length limit.
        home = URL(fileURLWithPath: "/tmp/lncli-\(UUID().uuidString.prefix(8))", isDirectory: true)
        try fileManager.createDirectory(at: home, withIntermediateDirectories: true)
    }

    override func tearDown() {
        servers.forEach { $0.stop() }
        try? fileManager.removeItem(at: home)
    }

    // MARK: Installing

    private func installer(_ provider: AgentProvider, existing: [String: String] = [:]) throws -> CLIHookInstaller {
        let installer = try XCTUnwrap(CLIHookInstaller(provider, home: home))
        try fileManager.createDirectory(at: installer.directoryURL, withIntermediateDirectories: true)
        for (name, text) in existing { try write(text, to: installer.directoryURL.appendingPathComponent(name)) }
        return installer
    }

    private func write(_ text: String, to url: URL) throws { try Data(text.utf8).write(to: url) }
    private func files() -> Set<String> {
        Set((fileManager.enumerator(atPath: home.path)?.allObjects as? [String] ?? []).filter {
            var isDirectory: ObjCBool = false
            return fileManager.fileExists(atPath: home.appendingPathComponent($0).path, isDirectory: &isDirectory) && !isDirectory.boolValue
        })
    }

    func testNothingIsWrittenWithoutTheAgent() throws {
        for provider in [AgentProvider.opencode, .gemini, .copilot] {
            let installer = try XCTUnwrap(CLIHookInstaller(provider, home: home))
            XCTAssertFalse(installer.install(), "\(provider)")
        }
        XCTAssertEqual(files(), [])
    }

    func testAntigravitysFolderAloneIsNotGeminiCLI() throws {
        let gemini = try installer(.gemini)
        try fileManager.createDirectory(at: gemini.directoryURL.appendingPathComponent("antigravity-cli"), withIntermediateDirectories: true)
        XCTAssertFalse(gemini.isAgentAvailable)
        try write("{}", to: gemini.configURL)
        XCTAssertTrue(gemini.isAgentAvailable)
    }

    func testOpenCodeAndCopilotGetFilesOfTheirOwnAndLoseThemAgain() throws {
        let own = "{\"mine\":true}"
        let opencode = try installer(.opencode, existing: ["opencode.json": own])
        let copilot = try installer(.copilot, existing: ["config.json": own])
        let before = files()

        XCTAssertTrue(opencode.install())
        XCTAssertTrue(copilot.install())
        XCTAssertTrue(opencode.isInstalled)
        XCTAssertTrue(copilot.isInstalled)
        XCTAssertEqual(files().subtracting(before), [
            ".config/opencode/plugins/lazynotch.js", ".copilot/hooks/lazynotch.json", ".copilot/hooks/lazynotch-agent-hook.sh",
        ])
        let plugin = try String(contentsOf: opencode.configURL, encoding: .utf8)
        XCTAssertTrue(plugin.contains("const SOCKET_PATH=\(HookFile.javaScriptQuote(SocketServer.installedSocketPath))"))

        opencode.uninstall()
        copilot.uninstall()
        XCTAssertEqual(files(), before)
        XCTAssertFalse(opencode.hasLeftovers || copilot.hasLeftovers)
    }

    func testGeminiKeepsTheUsersSettingsAndHooks() throws {
        let mine = #"{"ui":{"theme":"Dracula"},"hooks":{"BeforeTool":[{"matcher":"write_file","hooks":[{"type":"command","command":"/me/check.sh"}]}]}}"#
        let gemini = try installer(.gemini, existing: ["settings.json": mine])

        XCTAssertTrue(gemini.install())
        XCTAssertTrue(gemini.install(), "installing twice changes nothing")
        XCTAssertTrue(gemini.isInstalled)
        let json = try object(gemini.configURL)
        XCTAssertEqual((json["ui"] as? [String: String])?["theme"], "Dracula")
        let entries = try XCTUnwrap((json["hooks"] as? [String: Any])?["BeforeTool"] as? [[String: Any]])
        XCTAssertEqual(entries.flatMap(HookConfigJSON.commands), ["/me/check.sh", "\(gemini.scriptURL!.path) gemini BeforeTool"])
        XCTAssertEqual(try String(contentsOf: XCTUnwrap(gemini.backupURL), encoding: .utf8), mine)

        gemini.uninstall()
        XCTAssertEqual(try object(gemini.configURL) as NSDictionary, try JSONSerialization.jsonObject(with: Data(mine.utf8)) as? NSDictionary)
        XCTAssertFalse(gemini.hasLeftovers)
    }

    func testGeminiSettingsLazyNotchMadeAreRemovedAndUnreadableOnesAreLeftAlone() throws {
        let gemini = try installer(.gemini, existing: ["projects.json": "{}"])
        XCTAssertTrue(gemini.install())
        gemini.uninstall()
        XCTAssertFalse(fileManager.fileExists(atPath: gemini.configURL.path))

        let commented = "{ // mine\n \"ui\": {} }"
        try write(commented, to: gemini.configURL)
        XCTAssertFalse(gemini.install())
        XCTAssertEqual(try String(contentsOf: gemini.configURL, encoding: .utf8), commented)
    }

    func testCopilotAndTheScriptOutwaitTheApp() throws {
        let copilot = try installer(.copilot)
        XCTAssertTrue(copilot.install())
        let hooks = try XCTUnwrap(try object(copilot.configURL)["hooks"] as? [String: [[String: Any]]])
        let hookLimit = try XCTUnwrap(hooks["PermissionRequest"]?.first?["timeoutSec"] as? Double)
        let script = try String(contentsOf: XCTUnwrap(copilot.scriptURL), encoding: .utf8)
        let readLimit = try XCTUnwrap(script.firstMatch(of: /HOLD = (\d+)/).flatMap { Double($0.1) })

        XCTAssertLessThan(HookInteractionRequest.waitTimeout(for: .copilot), readLimit)
        XCTAssertLessThan(readLimit, hookLimit)
        XCTAssertEqual(HookInteractionRequest.waitTimeout(for: .opencode), HookInteractionRequest.responseWaitTimeout)
    }

    private func object(_ url: URL) throws -> [String: Any] {
        try XCTUnwrap(JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? [String: Any])
    }

    // MARK: Events

    private func apply(_ envelopes: [AgentHookEnvelope]) throws -> (SessionLifecycle, [SessionEffect]) {
        var state = SessionLifecycle(cwd: "/tmp/p", lastActivity: Date())
        var effects: [SessionEffect] = []
        for envelope in envelopes {
            var observation = try XCTUnwrap(envelope.provider.integration.normalize(envelope), envelope.event)
            observation.context?.transcriptPath = envelope.transcriptPath  // as the store fills it in
            (state, effects) = SessionReducer.reduce(state, observation, capabilities: envelope.provider.capabilities, now: Date())
        }
        return (state, effects)
    }

    private func event(_ provider: AgentProvider, _ name: String, tool: String? = nil, input: [String: Any]? = nil) -> AgentHookEnvelope {
        AgentHookEnvelope(provider: provider, sessionId: "s", cwd: "/tmp/p", event: name, tool: tool, toolInput: input?.mapValues { AnyCodable($0) })
    }

    func testARequestCanBeAnsweredInOpenCodeAndCopilotButNotInGemini() throws {
        for provider in [AgentProvider.opencode, .copilot] {
            let (state, _) = try apply([event(provider, "PermissionRequest", tool: "Bash", input: ["command": "ls"])])
            XCTAssertEqual(state.task, .waiting)
            XCTAssertNotNil(state.pendingQuestionResponseContext, "\(provider)")
        }
        let (gemini, _) = try apply([event(.gemini, "Waiting", tool: "Bash", input: ["command": "ls"])])
        XCTAssertEqual(gemini.task, .waiting)
        XCTAssertEqual(gemini.pendingQuestions.first?.question, "ls")
        XCTAssertNil(gemini.pendingQuestionResponseContext)
    }

    func testAWaitWithoutAToolShowsTheAgentsOwnWords() throws {
        let (state, _) = try apply([event(.copilot, "Waiting", input: ["justification": "Path permission needed: /etc/hosts"])])
        XCTAssertEqual(state.pendingQuestions.first?.question, "Path permission needed: /etc/hosts")
    }

    func testAnAnswerGivenInOpenCodeClearsTheCardAndFreesTheWait() throws {
        let (state, effects) = try apply([
            event(.opencode, "PermissionRequest", tool: "Bash", input: ["command": "ls"]), event(.opencode, "Answered"),
        ])
        XCTAssertEqual(state.task, .working)
        XCTAssertTrue(state.pendingQuestions.isEmpty)
        XCTAssertTrue(effects.contains { if case .abandonInteraction = $0 { true } else { false } })
    }

    func testCancellingInTheTerminalIsReadFromTheSessionFile() async throws {
        let marks: [(AgentProvider, String)] = [
            (.gemini, #"{"id":"1","timestamp":"t","type":"info","content":"Request cancelled."}"#),
            (.copilot, #"{"type":"abort","data":{"reason":"user_initiated"},"id":"1"}"#),
        ]
        for (provider, mark) in marks {
            let file = home.appendingPathComponent("\(provider.rawValue).jsonl")
            let quoted = #"{"type":"user","content":"why \"type\":\"info\",\"content\":\"Request cancelled.\""}"#
            try write(mark + "\n", to: file)
            let key = ProviderSessionKey(provider: provider, rawSessionId: "cancel")
            await ConversationParser.shared.markCurrentPosition(sessionKey: key, transcriptPath: file.path)
            func append(_ line: String) throws {
                let handle = try FileHandle(forWritingTo: file)
                try handle.seekToEnd()
                try handle.write(contentsOf: Data((line + "\n").utf8))
                try handle.close()
            }

            try append(quoted)
            let before = await ConversationParser.shared.parseIncremental(sessionKey: key, transcriptPath: file.path)
            XCTAssertFalse(before.interrupted, "an old cancel, or one that is quoted, is none")
            try append(mark)
            let after = await ConversationParser.shared.parseIncremental(sessionKey: key, transcriptPath: file.path)
            XCTAssertTrue(after.interrupted, "\(provider)")
            await ConversationParser.shared.resetState(for: key)
        }

        var (state, _) = try apply([event(.gemini, "Waiting", tool: "Bash", input: ["command": "ls"])])
        let sync = TranscriptSync(messages: [], interrupted: true, watcherActive: true)
        state = SessionReducer.reduce(
            state, AgentObservation(sessionKey: ProviderSessionKey(provider: .gemini, rawSessionId: "s"), context: nil, kind: .transcriptSynced(sync)),
            capabilities: AgentProvider.gemini.capabilities, now: Date()
        ).0
        XCTAssertEqual(state.task, .idle)
        XCTAssertTrue(state.pendingQuestions.isEmpty)
    }

    func testAToolCallStartsWatchingTheSessionFileButAFinishKeepsItsReply() throws {
        let tool = AgentHookEnvelope(provider: .gemini, sessionId: "s", transcriptPath: "/tmp/s.jsonl", cwd: "/tmp/p", event: "PreToolUse", tool: "Bash")
        let effects = try apply([tool]).1
        XCTAssertTrue(effects.contains { if case .watchTranscript("/tmp/s.jsonl") = $0 { true } else { false } })

        let stop = AgentHookEnvelope(provider: .gemini, sessionId: "s", cwd: "/tmp/p", event: "Stop", lastAssistantMessage: "All done.")
        XCTAssertEqual(try apply([stop]).0.recentAssistantMessages.last?.text, "All done.")
    }

    func testAFailedTurnReadsAsFailed() throws {
        guard case .turnEnded(_, _, failed: true)? = AgentProvider.opencode.integration.normalize(event(.opencode, "StopFailure"))?.kind else {
            return XCTFail("expected a failed finish")
        }
        XCTAssertNil(AgentProvider.gemini.integration.normalize(event(.gemini, "Something")))
    }

    // MARK: The hook script

    private final class Recorder: @unchecked Sendable {
        private let lock = NSLock()
        private var stored: [AgentHookEnvelope] = []
        var all: [AgentHookEnvelope] { lock.withLock { stored } }
        func add(_ envelope: AgentHookEnvelope) { lock.withLock { stored.append(envelope) } }
    }

    private final class Counter: @unchecked Sendable {
        private let lock = NSLock()
        private var now = 0
        private(set) var most = 0
        func enter() { lock.withLock { now += 1; most = max(most, now) } }
        func leave() { lock.withLock { now -= 1 } }
    }

    /// A stand-in for the app: records what arrives and gives `answer` to requests.
    private func listen(answer: @escaping @Sendable (AgentHookEnvelope) -> String?) async throws -> (path: String, recorder: Recorder) {
        let path = home.appendingPathComponent("run/lazynotch.sock").path
        let recorder = Recorder()
        let server = SocketServer(socketPath: path, clientReadTimeout: 1)
        servers.append(server)
        server.start { envelope, _ in
            recorder.add(envelope)
            return envelope.event == "PermissionRequest" ? answer(envelope).map { Data($0.utf8) } : nil
        }
        for _ in 0..<200 where !fileManager.fileExists(atPath: path) { try await Task.sleep(for: .milliseconds(10)) }
        return (path, recorder)
    }

    private func resource(_ name: String) throws -> Data {
        try Data(contentsOf: URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("lazynotch/Resources/\(name)"))
    }

    private func run(_ executable: String, _ arguments: [String], input: String = "", environment: [String: String] = [:]) async throws -> String {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: executable)
        process.arguments = arguments
        process.environment = ["PATH": "/usr/bin:/bin", "HOME": home.path].merging(environment) { $1 }
        let (stdin, stdout) = (Pipe(), Pipe())
        process.standardInput = stdin
        process.standardOutput = stdout
        try process.run()
        try? stdin.fileHandleForWriting.write(contentsOf: Data(input.utf8))
        try? stdin.fileHandleForWriting.close()
        let data = await Task.detached { stdout.fileHandleForReading.readDataToEndOfFile() }.value
        process.waitUntilExit()
        XCTAssertEqual(process.terminationStatus, 0)
        return String(decoding: data, as: UTF8.self)
    }

    /// Runs the hook the way the agent does: from a process with the agent's name.
    private func hook(_ agent: String, _ event: String, _ payload: String, socket: String, agentArguments: [String] = []) async throws -> String {
        let script = home.appendingPathComponent("hook.sh")
        try HookFile.installableScript(from: resource("lazynotch-agent-hook.sh"), socketPath: socket).write(to: script)
        let launcher = home.appendingPathComponent(agent)
        try write("/bin/bash \(script.path) \(agent) \(event); true", to: launcher)
        return try await run("/bin/bash", [launcher.path] + agentArguments, input: payload)
    }

    private static let allow = #"{"hookSpecificOutput":{"hookEventName":"PermissionRequest","decision":{"behavior":"allow","updatedInput":{}}}}"#
    private static let request = #"{"hookName":"permissionRequest","sessionId":"s","cwd":"/tmp/p","toolName":"edit","toolInput":{"file_path":"/tmp/p/a","diff":"\n--- a/a\n+++ b/a\n@@ -1 +1 @@\n-one\n+ONE\n"}}"#

    func testCopilotGetsTheAnswerFromTheNotch() async throws {
        let (socket, recorder) = try await listen { _ in Self.allow }
        let output = try await hook("copilot", "PermissionRequest", Self.request, socket: socket)

        let lines = output.split(separator: "\n")
        XCTAssertTrue(lines.first?.contains("progress") == true, "the terminal says where the question is")
        XCTAssertEqual(lines.last, #"{"behavior": "allow"}"#)
        let sent = try XCTUnwrap(recorder.all.first)
        XCTAssertEqual(sent.tool, "Edit")
        XCTAssertEqual(sent.toolInput?["old_string"]?.value as? String, "one")
        XCTAssertEqual(sent.toolInput?["new_string"]?.value as? String, "ONE")
        XCTAssertNotNil(sent.processId)
        XCTAssertEqual(sent.interactive, true)
    }

    func testCopilotAsksItselfWhenTheNotchDoesNotAnswer() async throws {
        let (socket, _) = try await listen { _ in nil }
        let output = try await hook("copilot", "PermissionRequest", Self.request, socket: socket)
        XCTAssertFalse(output.contains("behavior"), "no reply leaves the question to Copilot CLI")
    }

    func testCopilotIsNotHeldWhereItWouldNotHaveAsked() async throws {
        let (socket, recorder) = try await listen { _ in Self.allow }
        for arguments in [["-p", "hi"], ["--allow-all-tools"], ["--yolo"]] {
            let output = try await hook("copilot", "PermissionRequest", Self.request, socket: socket, agentArguments: arguments)
            XCTAssertEqual(output, "", "\(arguments)")
        }
        XCTAssertTrue(recorder.all.isEmpty)
    }

    func testCopilotsRequestsTakeTurnsAndNoToolEventComesBetween() async throws {
        try fileManager.createDirectory(at: home.appendingPathComponent(".copilot/session-state/s"), withIntermediateDirectories: true)
        try write("{}\n", to: home.appendingPathComponent(".copilot/session-state/s/events.jsonl"))
        let open = Counter()
        let (socket, recorder) = try await listen { _ in
            open.enter()
            Thread.sleep(forTimeInterval: 1)
            open.leave()
            return Self.allow
        }
        // Written once, since these run side by side.
        let tool = #"{"session_id":"s","cwd":"/tmp/p","tool_name":"bash","tool_input":{"command":"ls"}}"#
        _ = try await hook("copilot", "PreToolUse", tool, socket: socket)
        let launcher = home.appendingPathComponent("copilot").path
        try write("/bin/bash \(home.path)/hook.sh copilot $1; true", to: URL(fileURLWithPath: launcher))

        async let first = run("/bin/bash", [launcher, "PermissionRequest"], input: Self.request)
        async let second = run("/bin/bash", [launcher, "PermissionRequest"], input: Self.request)
        try await Task.sleep(for: .milliseconds(700))
        async let between = run("/bin/bash", [launcher, "PostToolUse"], input: tool)
        let outputs = try await [first, second, between]

        XCTAssertEqual(outputs.filter { $0.contains(#"{"behavior": "allow"}"#) }.count, 2)
        XCTAssertEqual(open.most, 1, "one request at a time")
        XCTAssertEqual(recorder.all.map(\.event), ["PreToolUse", "PermissionRequest", "PermissionRequest"])
        _ = try await run("/bin/bash", [launcher, "PostToolUse"], input: tool)
        XCTAssertEqual(recorder.all.last?.event, "PostToolUse", "tool events are back once nothing is open")
    }

    func testGeminiWaitsAreShownAndItsQuestionsArriveOnce() async throws {
        let (socket, recorder) = try await listen { _ in Self.allow }
        let base = #""session_id":"s","cwd":"/tmp/p""#
        let exec = #"{\#(base),"notification_type":"ToolPermission","details":{"type":"exec","command":"npm test"}}"#
        let ask = #"{\#(base),"tool_name":"ask_user","tool_input":{"questions":[{"question":"Which?","options":[{"label":"Left"}]}]}}"#
        let askNotice = #"{\#(base),"notification_type":"ToolPermission","details":{"type":"ask_user","title":"Ask User"}}"#

        let file = home.appendingPathComponent("chat.jsonl")
        try write("{}\n", to: file)
        let stop = #"{\#(base),"transcript_path":"\#(file.path)","prompt_response":"Done."}"#
        let tool = #"{\#(base),"transcript_path":"\#(file.path)","tool_name":"glob"}"#

        for (name, payload) in [("Notification", exec), ("BeforeTool", ask), ("Notification", askNotice), ("AfterTool", tool), ("AfterAgent", stop)] {
            let output = try await hook("gemini", name, payload, socket: socket)
            XCTAssertEqual(output, "{}\n", "Gemini CLI reads the reply as JSON")
        }
        XCTAssertEqual(recorder.all.map(\.event), ["Waiting", "PreToolUse", "PostToolUse", "Stop"])
        XCTAssertEqual(recorder.all.map(\.transcriptPath), [nil, nil, file.path, nil])
        XCTAssertEqual(recorder.all.first?.toolInput?["command"]?.value as? String, "npm test")
        XCTAssertEqual(recorder.all[1].tool, "AskUserQuestion")
    }

    // MARK: The OpenCode plugin

    private static let node = (["/opt/homebrew/bin/node", "/usr/local/bin/node"]
        + (FileManager.default.enumeratorOfNodeVersions())).first { FileManager.default.isExecutableFile(atPath: $0) }

    func testOpenCodesRequestsAreAskedOneAtATimeAndAnsweredThroughItsServer() async throws {
        guard let node = Self.node else { throw XCTSkip("node isn't installed") }
        let (socket, recorder) = try await listen { envelope in
            switch envelope.tool {
            case "Bash": // Yes, and don't ask again
                #"{"hookSpecificOutput":{"decision":{"behavior":"allow","updatedPermissions":[{}]}}}"#
            case "Write": #"{"hookSpecificOutput":{"decision":{"behavior":"deny","message":"User denied this action."}}}"#
            case "WebFetch": #"{"hookSpecificOutput":{"decision":{"behavior":"deny","message":"User denied this action: use the cache"}}}"#
            default: #"{"hookSpecificOutput":{"decision":{"behavior":"allow","updatedInput":{"answers":{"Which?":"Left"}}}}}"#
            }
        }
        let plugin = HookFile.installableScript(from: try resource("lazynotch-opencode-plugin.js"), socketPath: socket, quote: HookFile.javaScriptQuote)
        try plugin.write(to: home.appendingPathComponent("plugin.mjs"))
        try write("""
        import { LazyNotch } from "./plugin.mjs"
        const posts = []
        const client = { _client: { post: async (call) => posts.push([call.url, call.path.requestID, call.body ?? null]) } }
        const plugin = await LazyNotch({ client, directory: "/tmp/p" })
        const on = (type, properties) => plugin.event({ event: { type, properties } })
        await on("session.created", { info: { id: "child", parentID: "s" } })
        await plugin["tool.execute.before"]({ tool: "write", sessionID: "child", callID: "c1" }, { args: { filePath: "/tmp/p/a", content: "x" } })
        plugin["tool.execute.before"]({ tool: "read", sessionID: "s", callID: "c2" }, { args: { filePath: "/tmp/p/r" } })
        on("permission.asked", { id: "p1", sessionID: "s", permission: "bash", patterns: ["ls"], metadata: { command: "ls -la" }, always: ["ls *"] })
        on("permission.asked", { id: "p2", sessionID: "child", permission: "edit", patterns: ["a"], metadata: {}, always: ["*"], tool: { callID: "c1" } })
        on("permission.asked", { id: "p3", sessionID: "s", permission: "webfetch", patterns: ["https://x"], metadata: {}, always: [] })
        plugin["tool.execute.after"]({ tool: "read", sessionID: "s", callID: "c2" })
        on("question.asked", { id: "q1", sessionID: "s", questions: [{ question: "Which?", header: "H", options: [{ label: "Left" }] }] })
        for (let i = 0; i < 100 && posts.length < 4; i++) await new Promise((done) => setTimeout(done, 20))
        await new Promise((done) => setTimeout(done, 200))
        console.log(JSON.stringify(posts))
        process.exit(0)
        """, to: home.appendingPathComponent("drive.mjs"))

        let output = try await run(node, [home.appendingPathComponent("drive.mjs").path])

        XCTAssertEqual(output, #"[["/permission/{requestID}/reply","p1",{"reply":"always"}],"#
            + #"["/permission/{requestID}/reply","p2",{"reply":"reject"}],"#
            + #"["/permission/{requestID}/reply","p3",{"reply":"reject","message":"User denied this action: use the cache"}],"#
            + #"["/question/{requestID}/reply","q1",{"answers":[["Left"]]}]]"# + "\n")
        let requests = recorder.all.filter { $0.event == "PermissionRequest" }
        XCTAssertEqual(requests.map(\.tool), ["Bash", "Write", "WebFetch", "AskUserQuestion"])
        XCTAssertEqual(requests.first?.toolInput?["command"]?.value as? String, "ls -la", "the whole command, not its pattern")
        XCTAssertTrue(requests.allSatisfy { $0.sessionId == "s" }, "a helper's request belongs to the session the user sees")
        XCTAssertEqual(
            recorder.all.map(\.event), ["PreToolUse", "PreToolUse"] + Array(repeating: "PermissionRequest", count: 4) + ["PostToolUse"],
            "a tool that ends while a request is open is told afterwards"
        )
        XCTAssertEqual(requests[1].agentId, "child")
        XCTAssertEqual(requests[1].toolInput?["file_path"]?.value as? String, "/tmp/p/a")
    }
}

extension CLIAgentTests {
    /// Two requests, and the app away for the first one: it must not hold up the second.
    func testOpenCodesQueueRecoversWhenLazyNotchWasAway() async throws {
        guard let node = Self.node else { throw XCTSkip("node isn't installed") }
        let path = home.appendingPathComponent("run/lazynotch.sock").path
        let plugin = HookFile.installableScript(from: try resource("lazynotch-opencode-plugin.js"), socketPath: path, quote: HookFile.javaScriptQuote)
        try plugin.write(to: home.appendingPathComponent("plugin.mjs"))
        try write("""
        import { existsSync, writeFileSync } from "node:fs"
        import { LazyNotch } from "./plugin.mjs"
        const posts = []
        const client = { _client: { post: async (call) => posts.push(call.path.requestID) } }
        const plugin = await LazyNotch({ client, directory: "/tmp/p" })
        const on = (type, properties) => plugin.event({ event: { type, properties } })
        const ask = (id) => on("permission.asked", { id, sessionID: "s", permission: "bash", patterns: [id], metadata: { command: id }, always: [] })
        await ask("away1")
        await ask("away2")
        writeFileSync("\(home.path)/ready", "")
        while (!existsSync("\(path)")) await new Promise((done) => setTimeout(done, 20))
        await on("permission.replied", { sessionID: "s", requestID: "away1", reply: "once" })
        for (let i = 0; i < 100 && posts.length < 1; i++) await new Promise((done) => setTimeout(done, 20))
        console.log(posts.join())
        process.exit(0)
        """, to: home.appendingPathComponent("drive.mjs"))

        async let output = run(node, [home.appendingPathComponent("drive.mjs").path])
        for _ in 0..<300 where !fileManager.fileExists(atPath: home.appendingPathComponent("ready").path) { try await Task.sleep(for: .milliseconds(10)) }
        let recorder = try await listen { _ in Self.allow }.recorder
        let posts = try await output

        XCTAssertEqual(posts, "away2\n")
        XCTAssertEqual(recorder.all.map(\.event), ["Answered", "PermissionRequest"])
    }
}

private extension FileManager {
    func enumeratorOfNodeVersions() -> [String] {
        let versions = homeDirectoryForCurrentUser.appendingPathComponent(".nvm/versions/node").path
        return ((try? contentsOfDirectory(atPath: versions)) ?? []).map { "\(versions)/\($0)/bin/node" }
    }
}
