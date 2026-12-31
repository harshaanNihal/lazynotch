import XCTest
@testable import lazynotch

private final class Log: @unchecked Sendable {
    var commands: [[String]] = []
    var scripts: [String] = []
}

@MainActor
final class VoiceAgentTests: XCTestCase {
    private func session(
        _ id: String = "a", provider: AgentProvider = .claude,
        terminal: [String: String] = ["WEZTERM_PANE": "1"], herdr: String? = nil,
        change: (inout SessionLifecycle) -> Void = { _ in }
    ) -> SessionData {
        var lifecycle = SessionLifecycle(cwd: "/tmp/\(id)", lastActivity: Date())
        lifecycle.runtime.terminal = terminal
        lifecycle.runtime.herdrPaneId = herdr
        lifecycle.runtime.processId = 42
        lifecycle.runtime.processStartedAt = 7
        change(&lifecycle)
        return SessionData(
            sessionKey: ProviderSessionKey(provider: provider, rawSessionId: id), cwd: "/tmp/\(id)", lifecycle: lifecycle
        )
    }

    private func agents(
        _ sessions: [SessionData], selected: SessionData? = nil, panel: Bool = false,
        hookless: String? = nil, iTerm: Bool = false, tabs: Bool = true
    ) -> VoiceAgents {
        VoiceAgents(
            all: sessions, fleet: SessionStore.sorted(sessions), selected: selected, isPanelOpen: panel,
            openHookless: hookless, name: { $0.rawSessionId }, typesIntoITerm: iTerm, tabsEnabled: tabs
        )
    }

    private func name(_ choice: VoiceAgentChoice) -> String? {
        if case .agent(let agent) = choice { agent.name } else { nil }
    }

    // MARK: - Who

    func testAnUnsendableSelectionNeverFallsThrough() {
        let busy = session("busy") { $0.isProcessing = true; $0.task = .working }
        let free = session("free", terminal: ["WEZTERM_PANE": "2"])
        XCTAssertNil(name(agents([busy, free], selected: busy, panel: true).choose()))
        XCTAssertNil(name(agents([busy, free], panel: true, hookless: "amp").choose()))
        // The selection outlives the panel: closed, it does not count.
        XCTAssertEqual(name(agents([busy, free], selected: busy).choose()), "free")
    }

    func testUnselectedPicksTheFinishedOne() {
        let recent = session("recent")
        let finished = session("finished", terminal: ["WEZTERM_PANE": "2"]) {
            $0.unseen = .finished
            $0.lastActivity = .distantPast
        }
        guard case .agent(let agent) = agents([recent, finished]).choose() else { return XCTFail() }
        XCTAssertEqual(agent.name, "finished")
        XCTAssertTrue(agent.isFinished)
    }

    func testOnlyARestingClaudeAgentCanBeSentTo() {
        XCTAssertEqual(name(agents([session()]).choose()), "a")
        let refused: [SessionData] = [
            session(provider: .codex), session(provider: .opencode), session(provider: .copilot),
            session { $0.task = .waiting },
            session { $0.pendingQuestions = [PendingQuestion(question: "?", header: nil, options: [])] },
            session { $0.task = .working },
            session { $0.task = .compacting },
            session { $0.isProcessing = true },
            session { $0.helpers["h"] = Subagent(id: "h", now: Date()) },
            session { $0.isUnconfirmed = true },
            session { $0.runtime.terminal = ["TERM_PROGRAM": "ghostty"] },
        ]
        for session in refused {
            XCTAssertNil(name(agents([session]).choose()), "\(session.lifecycle)")
        }
        let headless = SessionData(
            sessionKey: ProviderSessionKey(provider: .claude, rawSessionId: "h"), cwd: "/tmp", isInteractive: false
        )
        XCTAssertNil(name(agents([headless]).choose()))
    }

    func testASharedPaneHasNoTarget() {
        XCTAssertNil(name(agents([session("a"), session("b")]).choose()))
        let iterm = ["ITERM_SESSION_ID": "w0t0p0:ABCDEF12-3456"]
        XCTAssertNil(name(agents([session("a", terminal: iterm), session("b", terminal: iterm)], iTerm: true).choose()))
    }

    func testITerm2NeedsItsSwitchAndTerminalTabs() async {
        let session = session(terminal: ["ITERM_SESSION_ID": "w0t0p0:ABCDEF12-3456"])
        XCTAssertEqual(name(agents([session], iTerm: true).choose()), "a")
        XCTAssertNil(name(agents([session]).choose()))
        XCTAssertNil(name(agents([session], iTerm: true, tabs: false).choose()))
        // The reply field and Screens keep having no iTerm2 target.
        XCTAssertNil(TerminalBackends.replyTarget(for: session, among: [session]))
        XCTAssertFalse(TerminalTarget.iterm(sessionId: "ABCDEF12-3456").supportsReply)
        let sent = await TerminalBackends.send(to: .iterm(sessionId: "ABCDEF12-3456"), text: "go")
        XCTAssertFalse(sent)
    }

    /// Hooks are dropped while the app is down, so even a session saved at rest may be at a permission prompt by now.
    func testARestoredSessionIsRefusedUntilItsOwnHookEvent() {
        let key = ProviderSessionKey(provider: .claude, rawSessionId: "r")
        func after(_ state: SessionLifecycle, _ kind: AgentObservation.Kind, helper: HelperRef? = nil) -> SessionLifecycle {
            SessionReducer.reduce(
                state, AgentObservation(sessionKey: key, context: nil, kind: kind, helper: helper),
                capabilities: AgentProvider.claude.capabilities, now: Date(), terminalFocused: false, finishIsFinal: true
            ).0
        }
        let record = PersistedSession(provider: .claude, sessionId: "r", cwd: "/tmp", startedAt: Date())
        let restored = after(SessionLifecycle(cwd: "/tmp", lastActivity: Date()), .restored(record))
        XCTAssertTrue(restored.isUnconfirmed)
        XCTAssertTrue(after(after(restored, .helperStarted(id: "h")), .helperStopped(id: "h")).isUnconfirmed)
        XCTAssertTrue(after(restored, .sessionStarted, helper: HelperRef(id: "h", type: nil)).isUnconfirmed)
        XCTAssertFalse(after(restored, .sessionStarted).isUnconfirmed)
    }

    // MARK: - Writing

    private func agent(_ target: TerminalTarget) -> VoiceAgent {
        VoiceAgent(
            key: ProviderSessionKey(provider: .claude, rawSessionId: "a"), name: "a", isFinished: false,
            target: target, processId: 42, processStartedAt: 7
        )
    }

    /// A terminal that answers as the agent's pane. `fails` names a command that does not work.
    private func sender(
        _ log: Log, tty: String? = "/dev/ttys001", paneTTY: String = "/dev/ttys001", fails: String? = nil,
        scripted: String? = "ok", permission: OSStatus = noErr
    ) -> VoiceSender {
        VoiceSender(
            foregroundTTY: { _, _ in tty },
            run: { program, arguments, _ in
                log.commands.append([program] + arguments)
                if let fails, arguments.contains(fails) { return (1, Data()) }
                let reply: String = switch true {
                case arguments.contains("display-message"): "0 \(paneTTY)\n"
                case arguments.contains("list"): #"[{"pane_id":1,"tty_name":"\#(paneTTY)"}]"#
                case arguments.contains("process-info"):
                    #"{"result":{"process_info":{"foreground_processes":[{"pid":\#(paneTTY == "/dev/ttys001" ? 42 : 43)}]}}}"#
                default: ""
                }
                return (0, Data(reply.utf8))
            },
            script: { source in
                log.scripts.append(source)
                return .init(value: scripted, errorNumber: nil)
            },
            iTermPermission: { permission },
            pause: {}
        )
    }

    private func send(_ sender: VoiceSender, to target: TerminalTarget, _ text: String = "go") async -> VoiceSendResult {
        let agent = agent(target)
        return await sender.send(text, to: agent) { agent }
    }

    private let paneTargets: [TerminalTarget] = [
        .tmux(socket: "/tmp/s", pane: "%1"), .wezterm(socket: nil, pane: "1"), .herdr(paneId: "w1:p1"),
    ]

    private func writes(_ log: Log) -> [[String]] {
        log.commands.filter { !Set($0).isDisjoint(with: ["send-keys", "send-text", "prompt"]) }
    }

    func testEveryPaneIsProvedBeforeEveryWrite() async {
        for target in paneTargets {
            let log = Log()
            let result = await send(sender(log), to: target)
            XCTAssertEqual(result, .sent)
            let kinds = log.commands.map { !Set($0).isDisjoint(with: ["send-keys", "send-text", "prompt"]) }
            XCTAssertEqual(kinds, Array([false, true, false, true].prefix(kinds.count)))
            XCTAssertEqual(kinds.count, target == .herdr(paneId: "w1:p1") ? 2 : 4)
        }
    }

    func testAnAgentThatIsGoneOrInAnotherPaneGetsNothing() async {
        for target in paneTargets {
            for sender in [{ self.sender($0, tty: nil) }, { self.sender($0, paneTTY: "/dev/ttys009") }] {
                let log = Log()
                let result = await send(sender(log), to: target)
                XCTAssertEqual(result, .notAttempted)
                XCTAssertEqual(writes(log), [])
            }
        }
        let log = Log()
        let gone = await send(sender(log, tty: nil), to: .iterm(sessionId: "ABCDEF12-3456"))
        XCTAssertEqual(gone, .notAttempted)
        XCTAssertEqual(log.scripts, [])
        let unknown = VoiceAgent(
            key: agent(paneTargets[0]).key, name: "a", isFinished: false, target: paneTargets[0],
            processId: nil, processStartedAt: nil
        )
        let result = await sender(log).send("go", to: unknown) { unknown }
        XCTAssertEqual(result, .notAttempted)
        XCTAssertEqual(log.commands, [])
    }

    func testAFailedWriteIsUncertainAndStops() async {
        let log = Log()
        let result = await send(sender(log, fails: "-l"), to: paneTargets[0])
        XCTAssertEqual(result, .uncertain)
        XCTAssertEqual(writes(log).count, 1)
        let herdr = Log()
        let herdrResult = await send(sender(herdr, fails: "prompt"), to: .herdr(paneId: "w1:p1"))
        XCTAssertEqual(herdrResult, .uncertain)
    }

    func testReturnIsNotPressedOnceTheAgentMayNotBeWrittenTo() async {
        let log = Log()
        let agent = agent(paneTargets[0])
        var asked = 0
        let result = await sender(log).send("go", to: agent) {
            asked += 1
            return asked == 1 ? agent : nil
        }
        XCTAssertEqual(result, .uncertain)
        XCTAssertEqual(writes(log).count, 1)
    }

    func testNothingToWriteIsNeverSent() async {
        let result = await send(sender(Log()), to: .appOnly)
        XCTAssertEqual(result, .notAttempted)
    }

    func testAShellCommandIsNeverTyped() async {
        let log = Log()
        let result = await send(sender(log), to: paneTargets[0], "!rm -rf build")
        XCTAssertEqual(result, .notAttempted)
        XCTAssertEqual(log.commands, [])
    }

    func testITerm2TypesThenPressesReturnWithEscapedText() async {
        let log = Log()
        let target = TerminalTarget.iterm(sessionId: "ABCDEF12-3456")
        let result = await send(sender(log), to: target, #"say "hi" \ bye"#)
        XCTAssertEqual(result, .sent)
        XCTAssertEqual(log.scripts.count, 2)
        XCTAssertTrue(log.scripts[0].contains(#"write text "say \"hi\" \\ bye" newline no"#))
        XCTAssertTrue(log.scripts[1].contains("write text (character id 13) newline no"))
        for script in log.scripts {
            XCTAssertTrue(script.contains(#"if (tty of s) is not "/dev/ttys001" then return "miss""#))
            XCTAssertTrue(script.contains("with timeout of"))
            XCTAssertFalse(script.contains("activate") || script.contains("select "))
        }
    }

    func testITerm2Results() async {
        let target = TerminalTarget.iterm(sessionId: "ABCDEF12-3456")
        for (scripted, permission, expected, scripts) in [
            ("miss" as String?, noErr, VoiceSendResult.notAttempted, 1),
            (nil, noErr, .uncertain, 1),
            ("ok", OSStatus(procNotFound), .notAttempted, 0),
            ("ok", OSStatus(errAEEventNotPermitted), .denied, 0),
        ] {
            let log = Log()
            let result = await send(sender(log, scripted: scripted, permission: permission), to: target)
            XCTAssertEqual(result, expected)
            XCTAssertEqual(log.scripts.count, scripts)
        }
    }

    func testAProcessThatIsNotInATerminalsForegroundIsRefused() {
        // The test runner: a real process, with the wrong start time.
        XCTAssertNil(VoiceSender.foregroundTTY(processId: Int(getpid()), startedAt: 1))
        XCTAssertNil(VoiceSender.foregroundTTY(processId: -1, startedAt: 1))
    }
}
