import Darwin
import Foundation
import XCTest
@testable import lazynotch

final class TerminalBackendsTests: XCTestCase {
    private let alwaysValidSocket: (String) -> Bool = { $0.hasPrefix("/") }

    // MARK: - Target resolution & precedence

    func testTargetPrecedencePrefersHerdrThenTmuxThenKittyThenWeztermThenAppOnly() {
        let fullTerminal: [String: String] = [
            "TMUX": "/tmp/tmux-501/default,123,0",
            "TMUX_PANE": "%4",
            "KITTY_WINDOW_ID": "7",
            "KITTY_LISTEN_ON": "unix:/tmp/kitty-7",
            "WEZTERM_PANE": "9",
            "WEZTERM_UNIX_SOCKET": "/tmp/wezterm.sock",
            "ITERM_SESSION_ID": "w0t0p0:12345678-1234-1234-1234-1234567890AB",
        ]

        XCTAssertEqual(
            TerminalBackends.target(herdrPaneId: "w1:p2", terminal: fullTerminal, isValidSocket: alwaysValidSocket),
            .herdr(paneId: "w1:p2")
        )
        XCTAssertEqual(
            TerminalBackends.target(herdrPaneId: nil, terminal: fullTerminal, isValidSocket: alwaysValidSocket),
            .tmux(socket: "/tmp/tmux-501/default", pane: "%4")
        )

        var withoutTmux = fullTerminal
        withoutTmux.removeValue(forKey: "TMUX")
        withoutTmux.removeValue(forKey: "TMUX_PANE")
        XCTAssertEqual(
            TerminalBackends.target(herdrPaneId: nil, terminal: withoutTmux, isValidSocket: alwaysValidSocket),
            .kitty(listenOn: "unix:/tmp/kitty-7", windowId: "7")
        )

        var withoutKitty = withoutTmux
        withoutKitty.removeValue(forKey: "KITTY_WINDOW_ID")
        withoutKitty.removeValue(forKey: "KITTY_LISTEN_ON")
        XCTAssertEqual(
            TerminalBackends.target(herdrPaneId: nil, terminal: withoutKitty, isValidSocket: alwaysValidSocket),
            .wezterm(socket: "/tmp/wezterm.sock", pane: "9")
        )

        var onlyIterm = withoutKitty
        onlyIterm.removeValue(forKey: "WEZTERM_PANE")
        onlyIterm.removeValue(forKey: "WEZTERM_UNIX_SOCKET")
        XCTAssertEqual(
            TerminalBackends.target(herdrPaneId: nil, terminal: onlyIterm, isValidSocket: alwaysValidSocket),
            .iterm(sessionId: "12345678-1234-1234-1234-1234567890AB")
        )
    }

    func testTmuxSocketParsedBeforeFirstComma() {
        XCTAssertEqual(TerminalBackends.tmuxSocketPath(from: "/private/tmp/tmux-501/default,4321,0"), "/private/tmp/tmux-501/default")
        XCTAssertEqual(TerminalBackends.tmuxSocketPath(from: "/tmp/tmux-sock"), "/tmp/tmux-sock")
    }

    func testValidationRejectsMalformedIdsAndSocketsToAppOnly() {
        // Herdr
        XCTAssertEqual(TerminalBackends.target(herdrPaneId: "wA:p1", terminal: nil, isValidSocket: alwaysValidSocket), .herdr(paneId: "wA:p1"))
        XCTAssertEqual(TerminalBackends.target(herdrPaneId: "w1:p2;rm", terminal: nil, isValidSocket: alwaysValidSocket), .appOnly)
        XCTAssertEqual(TerminalBackends.target(herdrPaneId: "w1:p2\n", terminal: nil, isValidSocket: alwaysValidSocket), .appOnly)

        // tmux
        XCTAssertEqual(
            TerminalBackends.target(herdrPaneId: nil, terminal: ["TMUX": "/tmp/sock,1,0", "TMUX_PANE": "1"], isValidSocket: alwaysValidSocket),
            .appOnly
        )
        XCTAssertEqual(
            TerminalBackends.target(herdrPaneId: nil, terminal: ["TMUX": "relative/sock,1,0", "TMUX_PANE": "%1"], isValidSocket: alwaysValidSocket),
            .appOnly
        )
        XCTAssertEqual(
            TerminalBackends.target(herdrPaneId: nil, terminal: ["TMUX": "/tmp/sock,1,0", "TMUX_PANE": "%1"], isValidSocket: { _ in false }),
            .appOnly
        )

        // kitty
        XCTAssertEqual(
            TerminalBackends.target(herdrPaneId: nil, terminal: ["KITTY_WINDOW_ID": "1", "KITTY_LISTEN_ON": "tcp:localhost:9000"], isValidSocket: alwaysValidSocket),
            .appOnly
        )
        XCTAssertEqual(
            TerminalBackends.target(herdrPaneId: nil, terminal: ["KITTY_WINDOW_ID": "abc", "KITTY_LISTEN_ON": "unix:/tmp/kitty"], isValidSocket: alwaysValidSocket),
            .appOnly
        )
        XCTAssertEqual(
            TerminalBackends.target(herdrPaneId: nil, terminal: ["KITTY_WINDOW_ID": "1"], isValidSocket: alwaysValidSocket),
            .appOnly
        )

        // wezterm
        XCTAssertEqual(
            TerminalBackends.target(herdrPaneId: nil, terminal: ["WEZTERM_PANE": "42"], isValidSocket: alwaysValidSocket),
            .wezterm(socket: nil, pane: "42")
        )
        XCTAssertEqual(
            TerminalBackends.target(herdrPaneId: nil, terminal: ["WEZTERM_PANE": "42", "WEZTERM_UNIX_SOCKET": "/bad/sock"], isValidSocket: { _ in false }),
            .appOnly
        )
        XCTAssertEqual(
            TerminalBackends.target(herdrPaneId: nil, terminal: ["WEZTERM_PANE": "not-a-number"], isValidSocket: alwaysValidSocket),
            .appOnly
        )
    }

    func testRealSocketValidationRequiresExistingUserOwnedUnixSocket() throws {
        let dir = URL(fileURLWithPath: "/tmp/nd-sock-test-\(UUID().uuidString.prefix(8))", isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dir) }

        let regularFile = dir.appendingPathComponent("regular")
        try Data("hi".utf8).write(to: regularFile)
        XCTAssertFalse(TerminalBackends.isValidUserOwnedSocket(regularFile.path))
        XCTAssertFalse(TerminalBackends.isValidUserOwnedSocket(dir.appendingPathComponent("missing").path))
        XCTAssertFalse(TerminalBackends.isValidUserOwnedSocket("relative.sock"))

        let sockPath = dir.appendingPathComponent("test.sock").path
        let fd = Darwin.socket(AF_UNIX, SOCK_STREAM, 0)
        XCTAssertGreaterThanOrEqual(fd, 0)
        defer { Darwin.close(fd) }

        var addr = sockaddr_un()
        addr.sun_family = sa_family_t(AF_UNIX)
        let bytes = sockPath.utf8CString
        precondition(bytes.count <= MemoryLayout.size(ofValue: addr.sun_path))
        withUnsafeMutableBytes(of: &addr.sun_path) { raw in
            bytes.withUnsafeBytes { src in
                raw.copyMemory(from: src)
            }
        }
        let bindResult = withUnsafePointer(to: &addr) { ptr in
            ptr.withMemoryRebound(to: sockaddr.self, capacity: 1) { sockPtr in
                Darwin.bind(fd, sockPtr, socklen_t(MemoryLayout<sockaddr_un>.size))
            }
        }
        XCTAssertEqual(bindResult, 0)
        XCTAssertTrue(TerminalBackends.isValidUserOwnedSocket(sockPath))
    }

    func testSupportsReplyByBackend() {
        XCTAssertTrue(TerminalTarget.herdr(paneId: "w1:p1").supportsReply)
        XCTAssertTrue(TerminalTarget.tmux(socket: "/tmp/s", pane: "%1").supportsReply)
        XCTAssertTrue(TerminalTarget.wezterm(socket: nil, pane: "1").supportsReply)
        XCTAssertFalse(TerminalTarget.kitty(listenOn: "unix:/tmp/k", windowId: "1").supportsReply)
        XCTAssertFalse(TerminalTarget.appOnly.supportsReply)
    }

    // MARK: - Sanitisation & exact argv arrays

    func testReplySanitisationReplacesNewlinesAndDropsControlCharacters() {
        XCTAssertEqual(
            TerminalBackends.sanitizeReplyText("first\nsecond\r\nthird\t\0\u{001B}[A"),
            "first second third[A"
        )
        XCTAssertNil(TerminalBackends.sanitizeReplyText("\n\r\t \u{0007}"))
    }

    func testExactArgvArraysForFocusAndReply() {
        XCTAssertEqual(
            TerminalBackends.tmuxFocusCommands(socket: "/tmp/tmux.sock", pane: "%5"),
            [
                ["-S", "/tmp/tmux.sock", "select-window", "-t", "%5"],
                ["-S", "/tmp/tmux.sock", "select-pane", "-t", "%5"],
            ]
        )
        XCTAssertEqual(
            TerminalBackends.tmuxListClientsArguments(socket: "/tmp/tmux.sock"),
            ["-S", "/tmp/tmux.sock", "list-clients", "-F", "#{client_pid} #{client_tty}"]
        )
        XCTAssertEqual(
            TerminalBackends.kittyFocusArguments(listenOn: "unix:/tmp/kitty.sock", windowId: "12"),
            ["@", "--to", "unix:/tmp/kitty.sock", "focus-window", "--match", "id:12"]
        )
        XCTAssertEqual(
            TerminalBackends.weztermFocusArguments(pane: "9"),
            ["cli", "activate-pane", "--pane-id", "9"]
        )
        XCTAssertEqual(
            TerminalBackends.tmuxReplyCommands(socket: "/tmp/tmux.sock", pane: "%5", text: "echo hi;"),
            [
                ["-S", "/tmp/tmux.sock", "send-keys", "-t", "%5", "-l", "--", "echo hi; "],
                ["-S", "/tmp/tmux.sock", "send-keys", "-t", "%5", "Enter"],
            ]
        )
        XCTAssertEqual(
            TerminalBackends.weztermReplyCommands(pane: "9", text: "hello\nworld"),
            [
                ["cli", "send-text", "--pane-id", "9", "--no-paste", "--", "hello world"],
                ["cli", "send-text", "--pane-id", "9", "--no-paste", "--", "\r"],
            ]
        )
    }

    func testFirstClientPidParsesTmuxListClientsOutput() {
        let output = Data("45210 /dev/ttys003\n51000 /dev/ttys004\n".utf8)
        XCTAssertEqual(TerminalBackends.firstClientPid(fromListClients: output), 45210)
        XCTAssertNil(TerminalBackends.firstClientPid(fromListClients: Data()))
        XCTAssertNil(TerminalBackends.firstClientPid(fromListClients: Data("not-a-pid /dev/ttys003\n".utf8)))
    }

    // MARK: - Hook decoding & session storage

    func testHookEnvelopeDecodesTerminalAndSurvivesMalformedTerminal() throws {
        let validJSON = """
        {
          "session_id": "s1",
          "cwd": "/tmp",
          "event": "SessionStart",
          "status": "waiting_for_input",
          "terminal": {"TERM_PROGRAM": "tmux", "TMUX": "/tmp/tmux-501/default,10,0", "TMUX_PANE": "%2"}
        }
        """
        let valid = try JSONDecoder().decode(AgentHookEnvelope.self, from: Data(validJSON.utf8))
        XCTAssertEqual(valid.terminal?["TMUX"], "/tmp/tmux-501/default,10,0")
        XCTAssertEqual(valid.terminal?["TMUX_PANE"], "%2")

        let malformedJSON = """
        {
          "session_id": "s2",
          "cwd": "/tmp",
          "event": "SessionStart",
          "status": "waiting_for_input",
          "terminal": {"TMUX": 12345}
        }
        """
        let malformed = try JSONDecoder().decode(AgentHookEnvelope.self, from: Data(malformedJSON.utf8))
        XCTAssertEqual(malformed.sessionId, "s2")
        XCTAssertNil(malformed.terminal)
    }

    @MainActor
    func testSessionDataKeepsLastNonEmptyTerminalAndReplyTargetRespectsSharedPanes() {
        let first = SessionData(sessionId: "a", provider: .claude, cwd: "/tmp")
        first.seed { $0.runtime.terminal = ["WEZTERM_PANE": "11"] }
        first.seed { $0.mergeRuntime(ObservedContext(cwd: "/tmp", terminal: nil), capabilities: AgentProvider.claude.capabilities) }
        XCTAssertEqual(first.terminal, ["WEZTERM_PANE": "11"])

        XCTAssertEqual(
            TerminalBackends.replyTarget(for: first, among: [first]),
            .wezterm(socket: nil, pane: "11")
        )

        let subagent = SessionData(sessionId: "b", provider: .claude, cwd: "/tmp")
        subagent.seed { $0.runtime.terminal = ["WEZTERM_PANE": "11"] }
        XCTAssertNil(TerminalBackends.replyTarget(for: first, among: [first, subagent]))
    }

    // MARK: - tmux Dispatch

    private func makeAccount(_ path: String, isDefault: Bool = false) -> ClaudeAccount {
        let url = URL(fileURLWithPath: path, isDirectory: true)
        return ClaudeAccount(
            key: ClaudeAccountStore.key(for: url),
            directory: url,
            isDefault: isDefault,
            name: url.lastPathComponent,
            color: .allCases[0],
            isLazyNotchEnabled: true
        )
    }

    func testTmuxVersionParserRequiresAtLeast30() {
        XCTAssertTrue(TmuxService.isSupportedTmuxVersion("tmux 3.0\n"))
        XCTAssertTrue(TmuxService.isSupportedTmuxVersion("tmux 3.4\n"))
        XCTAssertTrue(TmuxService.isSupportedTmuxVersion("tmux 3.3a\n"))
        XCTAssertTrue(TmuxService.isSupportedTmuxVersion("tmux next-3.5\n"))
        XCTAssertFalse(TmuxService.isSupportedTmuxVersion("tmux 2.9a\n"))
        XCTAssertFalse(TmuxService.isSupportedTmuxVersion("tmux 1.8\n"))
        XCTAssertFalse(TmuxService.isSupportedTmuxVersion("unknown"))
    }

    func testTmuxDispatchRefusesOldTmuxAndExcludedAccounts() {
        let home = URL(fileURLWithPath: "/tmp/nd-tmux-home", isDirectory: true)
        let work = makeAccount("/tmp/nd-tmux-home/.claude", isDefault: true)
        let personal = makeAccount("/tmp/nd-tmux-home/.claude-personal")
        let repo = URL(fileURLWithPath: "/tmp/repo", isDirectory: true)

        XCTAssertEqual(
            TmuxService.planDispatch(
                task: "fix tests",
                directory: repo,
                account: work,
                excludedKeys: [work.key],
                home: home,
                tmuxPath: "/opt/homebrew/bin/tmux",
                tmuxVersionOutput: "tmux 3.4",
                serverRunning: true,
                claudePath: "/opt/homebrew/bin/claude"
            ),
            .failure(.excludedAccount)
        )

        XCTAssertEqual(
            TmuxService.planDispatch(
                task: "fix tests",
                directory: repo,
                account: personal,
                excludedKeys: [],
                home: home,
                tmuxPath: "/opt/homebrew/bin/tmux",
                tmuxVersionOutput: "tmux 2.9a",
                serverRunning: true,
                claudePath: "/opt/homebrew/bin/claude"
            ),
            .failure(.unsupportedVersion)
        )

        XCTAssertEqual(
            TmuxService.planDispatch(
                task: "fix tests",
                directory: repo,
                account: personal,
                excludedKeys: [],
                home: home,
                tmuxPath: "/opt/homebrew/bin/tmux",
                tmuxVersionOutput: "tmux 3.4",
                serverRunning: false,
                claudePath: "/opt/homebrew/bin/claude"
            ),
            .failure(.noRunningServer)
        )
    }

    func testTmuxDispatchBuildsSafeArgvWithAndWithoutConfigDir() {
        let home = URL(fileURLWithPath: "/tmp/nd-tmux-home", isDirectory: true)
        let defaultAccount = makeAccount("/tmp/nd-tmux-home/.claude", isDefault: true)
        let personalAccount = makeAccount("/tmp/nd-tmux-home/.claude-personal")
        let repo = URL(fileURLWithPath: "/tmp/repo", isDirectory: true)

        let personalPlan = TmuxService.planDispatch(
            task: "-check semicolon;",
            directory: repo,
            account: personalAccount,
            excludedKeys: [],
            home: home,
            tmuxPath: "/opt/homebrew/bin/tmux",
            tmuxVersionOutput: "tmux 3.4",
            serverRunning: true,
            claudePath: "/opt/homebrew/bin/claude"
        )
        XCTAssertEqual(
            personalPlan,
            .success(
                TmuxDispatchPlan(
                    executablePath: "/opt/homebrew/bin/tmux",
                    arguments: [
                        "new-window",
                        "-d",
                        "-c", "/tmp/repo",
                        "-e", "CLAUDE_CONFIG_DIR=/tmp/nd-tmux-home/.claude-personal",
                        "-n", "-check semicolon",
                        "/opt/homebrew/bin/claude",
                        " -check semicolon; ",
                    ]
                )
            )
        )

        let defaultPlan = TmuxService.planDispatch(
            task: "!!!",
            directory: repo,
            account: defaultAccount,
            excludedKeys: [],
            home: home,
            tmuxPath: "/opt/homebrew/bin/tmux",
            tmuxVersionOutput: "tmux 3.4",
            serverRunning: true,
            claudePath: "/opt/homebrew/bin/claude"
        )
        XCTAssertEqual(
            defaultPlan,
            .success(
                TmuxDispatchPlan(
                    executablePath: "/opt/homebrew/bin/tmux",
                    arguments: [
                        "new-window",
                        "-d",
                        "-c", "/tmp/repo",
                        "-n", "notchdeck",
                        "/opt/homebrew/bin/claude",
                        "!!!",
                    ]
                )
            )
        )
    }

    // MARK: - Adapters, SessionStore, TerminalJumpService, Runner

    @MainActor
    func testProviderAdaptersAndSessionStorePreserveTerminalMetadata() throws {
        let claudeData = try JSONSerialization.data(withJSONObject: [
            "session_id": "c1",
            "cwd": "/tmp",
            "event": "SessionStart",
            "status": "waiting_for_input",
            "terminal": ["WEZTERM_PANE": "17", "TERM_PROGRAM": "WezTerm"],
        ])
        let claudeEvent = try XCTUnwrap(ClaudeIntegration().normalize(try JSONDecoder().decode(AgentHookEnvelope.self, from: claudeData)))
        XCTAssertEqual(claudeEvent.terminal, ["WEZTERM_PANE": "17", "TERM_PROGRAM": "WezTerm"])

        let codexData = try JSONSerialization.data(withJSONObject: [
            "provider": "codex",
            "session_id": "x1",
            "cwd": "/tmp",
            "event": "UserPromptSubmit",
            "status": "processing",
            "transcript_path": "/tmp/rollout.jsonl",
            "terminal": ["TERM_PROGRAM": "ghostty"],
        ])
        CodexIntegration.resetTranscriptBackedSessionTrackingForTests()
        defer { CodexIntegration.resetTranscriptBackedSessionTrackingForTests() }
        let codexEvent = try XCTUnwrap(CodexIntegration().normalize(try JSONDecoder().decode(AgentHookEnvelope.self, from: codexData)))
        XCTAssertEqual(codexEvent.terminal, ["TERM_PROGRAM": "ghostty"])

        let devinData = try JSONSerialization.data(withJSONObject: [
            "provider": "devin",
            "session_id": "d1",
            "cwd": "/tmp",
            "event": "SessionStart",
            "status": "waiting_for_input",
            "terminal": ["ITERM_SESSION_ID": "w0t0p0:123"],
        ])
        let devinEvent = try XCTUnwrap(DevinIntegration().normalize(try JSONDecoder().decode(AgentHookEnvelope.self, from: devinData)))
        XCTAssertEqual(devinEvent.terminal, ["ITERM_SESSION_ID": "w0t0p0:123"])

        let store = SessionStore.shared
        let session = store.process(claudeEvent)
        defer { store.dismissSession(claudeEvent.sessionKey) }
        XCTAssertEqual(session.terminal, ["WEZTERM_PANE": "17", "TERM_PROGRAM": "WezTerm"])
    }

    @MainActor
    func testTerminalJumpServiceDispatchesNonAppOnlyTargetsAndActivatesClientAncestry() {
        let session = SessionData(sessionId: "wez-jump", provider: .claude, cwd: "/tmp")
        session.seed { $0.runtime.terminal = ["WEZTERM_PANE": "55"] }
        var focusedTargets: [TerminalTarget] = []
        var activatedPids: [pid_t] = []

        let service = TerminalJumpService(
            openURL: { _ in false },
            processSnapshot: { pid in
                [pid_t(200): TerminalJumpService.ProcessSnapshot(parentProcessId: 100),
                 pid_t(100): TerminalJumpService.ProcessSnapshot(parentProcessId: 1)][pid]
            },
            bundleIdentifierForProcess: { pid in
                [pid_t(100): "com.github.wez.wezterm"][pid]
            },
            activateProcess: { pid in
                activatedPids.append(pid)
                return true
            },
            activateApplication: { _ in false },
            focusBackend: { focusedTargets.append($0) }
        )

        XCTAssertTrue(service.jump(to: session))
        XCTAssertEqual(focusedTargets, [.wezterm(socket: nil, pane: "55")])
        XCTAssertTrue(service.activateTerminal(hosting: 200))
        XCTAssertEqual(activatedPids, [100])

        let itermSession = SessionData(sessionId: "iterm-jump", provider: .claude, cwd: "/tmp")
        itermSession.seed { $0.runtime.terminal = ["ITERM_SESSION_ID": "w0t0p0:12345678-1234-1234-1234-1234567890AB"] }
        XCTAssertTrue(service.jump(to: itermSession))
        XCTAssertEqual(focusedTargets.last, .iterm(sessionId: "12345678-1234-1234-1234-1234567890AB"))
    }

    // MARK: - iTerm2 / Terminal.app tabs

    func testItermAndAppleTerminalTargetSelection() {
        let guid = "12345678-1234-1234-1234-1234567890AB"
        func target(_ env: [String: String]?, enabled: Bool = true) -> TerminalTarget {
            TerminalBackends.target(herdrPaneId: nil, terminal: env, isValidSocket: alwaysValidSocket, tabsEnabled: enabled)
        }
        XCTAssertEqual(target(["ITERM_SESSION_ID": "w0t1p0:\(guid)"]), .iterm(sessionId: guid))
        XCTAssertEqual(target(["ITERM_SESSION_ID": "w0t1p0:bad\"id"]), .appOnly)
        XCTAssertEqual(target(["ITERM_SESSION_ID": "w0t1p0"]), .appOnly)
        XCTAssertEqual(
            target(["TERM_PROGRAM": "Apple_Terminal", "NOTCHDECK_TTY": "/dev/ttys004"]),
            .appleTerminal(tty: "/dev/ttys004")
        )
        XCTAssertEqual(target(["TERM_PROGRAM": "Apple_Terminal", "NOTCHDECK_TTY": "/dev/ttys004; rm"]), .appOnly)
        XCTAssertEqual(target(["TERM_PROGRAM": "iTerm.app", "NOTCHDECK_TTY": "/dev/ttys004"]), .appOnly)
        XCTAssertEqual(target(nil), .appOnly)
        // Setting off: app-only, never AppleScript.
        XCTAssertEqual(target(["ITERM_SESSION_ID": "w0t1p0:\(guid)"], enabled: false), .appOnly)
        XCTAssertEqual(target(["TERM_PROGRAM": "Apple_Terminal", "NOTCHDECK_TTY": "/dev/ttys004"], enabled: false), .appOnly)
    }

    func testAppleScriptSourceAndEscaping() {
        XCTAssertEqual(TerminalBackends.appleScriptLiteral("a\"b\\c"), "\"a\\\"b\\\\c\"")
        XCTAssertTrue(TerminalBackends.itermFocusScript(sessionId: "ABC-1").contains("is \"ABC-1\" then"))
        XCTAssertTrue(TerminalBackends.appleTerminalFocusScript(tty: "/dev/ttys004").contains("(tty of t) is \"/dev/ttys004\""))
        XCTAssertTrue(TerminalBackends.itermIsFocusedScript(sessionId: "ABC-1").contains("\"ABC-1\""))
    }

    func testItermFocusedSeamIsNilWhenDisabledOrInvalid() {
        XCTAssertNil(TerminalBackends.isItermSessionFocused(sessionId: "ABC-12345", enabled: false, run: { _ in "true" }))
        XCTAssertNil(TerminalBackends.isItermSessionFocused(sessionId: "bad id", enabled: true, run: { _ in "true" }))
    }

    func testTabControlSettingDefaultsOn() throws {
        let suiteName = "TerminalBackendsTests-\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }

        XCTAssertTrue(AppSettings.controlsTerminalTabs(in: defaults))

        defaults.set(false, forKey: AppSettings.controlTerminalTabsKey)
        XCTAssertFalse(AppSettings.controlsTerminalTabs(in: defaults))
    }

    func testHookPayloadCarriesTabIds() throws {
        let data = try JSONSerialization.data(withJSONObject: [
            "provider": "devin", "session_id": "d2", "cwd": "/tmp", "event": "SessionStart",
            "status": "waiting_for_input",
            "terminal": ["TERM_PROGRAM": "Apple_Terminal", "NOTCHDECK_TTY": "/dev/ttys004"],
        ])
        let event = try XCTUnwrap(DevinIntegration().normalize(try JSONDecoder().decode(AgentHookEnvelope.self, from: data)))
        XCTAssertEqual(event.terminal?["NOTCHDECK_TTY"], "/dev/ttys004")
    }

    func testRunProcessReportsExitStatusAndStdout() {
        let ok = runProcessWithStatus(executablePath: "/usr/bin/true", arguments: [])
        XCTAssertEqual(ok?.status, 0)

        let fail = runProcessWithStatus(executablePath: "/usr/bin/false", arguments: [])
        XCTAssertNotNil(fail)
        XCTAssertNotEqual(fail?.status, 0)
    }

    func testBundledHookScriptsEmitTerminalEnvironmentMetadata() async throws {
        let envCheck = Process()
        envCheck.executableURL = URL(fileURLWithPath: "/usr/bin/python3")
        envCheck.arguments = ["-I", "-c", "import json, socket"]
        // The test host's own environment can break the python3 shim on CI.
        envCheck.environment = ["PATH": "/usr/bin:/bin", "HOME": NSHomeDirectory()]
        envCheck.standardOutput = Pipe()
        envCheck.standardError = Pipe()
        try envCheck.run()
        envCheck.waitUntilExit()
        if envCheck.terminationStatus != 0 {
            throw XCTSkip("/usr/bin/python3 unavailable")
        }

        let dir = URL(fileURLWithPath: "/tmp/nd-hook-term-\(UUID().uuidString.prefix(8))", isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dir) }

        for scriptName in ["lazynotch-hook", "lazynotch-codex-hook", "lazynotch-devin-hook"] {
            let socketPath = dir.appendingPathComponent("\(scriptName).sock").path
            let server = SocketServer(socketPath: socketPath, clientReadTimeout: 1.0)
            let recorder = HookEnvelopeBox()
            server.start { envelope, _ in
                recorder.append(envelope)
                return nil
            }
            defer { server.stop() }

            var socketReady = false
            for _ in 0..<40 {
                if FileManager.default.fileExists(atPath: socketPath) {
                    socketReady = true
                    break
                }
                try await Task.sleep(for: .milliseconds(50))
            }
            XCTAssertTrue(socketReady, "Socket server failed to bind for \(scriptName)")

            let bundledURL = URL(fileURLWithPath: #filePath)
                .deletingLastPathComponent()
                .deletingLastPathComponent()
                .appendingPathComponent("lazynotch/Resources/\(scriptName).sh")
            let stagedData = HookFile.installableScript(from: try Data(contentsOf: bundledURL), socketPath: socketPath)
            let stagedURL = dir.appendingPathComponent("\(scriptName).sh")
            try stagedData.write(to: stagedURL)
            try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: stagedURL.path)

            let process = Process()
            process.executableURL = URL(fileURLWithPath: "/bin/bash")
            process.arguments = [stagedURL.path]
            process.environment = [
                "PATH": "/usr/bin:/bin",
                "HOME": NSHomeDirectory(),
                "TERM_PROGRAM": "WezTerm",
                "TMUX": "/tmp/tmux-501/default,12,0",
                "TMUX_PANE": "%7",
                "WEZTERM_PANE": "3",
                "KITTY_WINDOW_ID": "",
            ]
            let input = Pipe()
            process.standardInput = input
            process.standardOutput = Pipe()
            process.standardError = Pipe()
            try process.run()
            try input.fileHandleForWriting.write(contentsOf: Data(#"{"hook_event_name":"Stop","session_id":"term-\#(scriptName)"}"#.utf8))
            try input.fileHandleForWriting.close()
            process.waitUntilExit()

            var delivered: AgentHookEnvelope?
            for _ in 0..<40 {
                if let match = recorder.first(sessionId: "term-\(scriptName)") {
                    delivered = match
                    break
                }
                try await Task.sleep(for: .milliseconds(50))
            }

            let envelope = try XCTUnwrap(delivered, "\(scriptName) did not deliver event")
            XCTAssertEqual(envelope.terminal?["TERM_PROGRAM"], "WezTerm", scriptName)
            XCTAssertEqual(envelope.terminal?["TMUX"], "/tmp/tmux-501/default,12,0", scriptName)
            XCTAssertEqual(envelope.terminal?["TMUX_PANE"], "%7", scriptName)
            XCTAssertEqual(envelope.terminal?["WEZTERM_PANE"], "3", scriptName)
            XCTAssertNil(envelope.terminal?["KITTY_WINDOW_ID"], scriptName)
        }
    }
}

private final class HookEnvelopeBox: @unchecked Sendable {
    private let lock = NSLock()
    private var envelopes: [AgentHookEnvelope] = []

    func append(_ envelope: AgentHookEnvelope) {
        lock.lock()
        envelopes.append(envelope)
        lock.unlock()
    }

    func first(sessionId: String) -> AgentHookEnvelope? {
        lock.lock()
        defer { lock.unlock() }
        return envelopes.first { $0.sessionId == sessionId }
    }

    func testAFolderEndingInASemicolonStaysOneTmuxArgument() {
        let arguments = TerminalBackends.tmuxDispatchArguments(
            directory: URL(fileURLWithPath: "/tmp/repo;"), configDir: "/tmp/c;", label: "l", claudePath: "/bin/claude", task: nil
        )
        XCTAssertEqual(Array(arguments[2...5]), ["-c", "/tmp/repo\\;", "-e", "CLAUDE_CONFIG_DIR=/tmp/c\\;"])
    }
}
