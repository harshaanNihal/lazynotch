import XCTest
@testable import notchi

final class ProcessDiscoveryTests: XCTestCase {
    func testExecutableMatchingDirectAndNodeScript() {
        XCTAssertEqual(ProcessDiscoveryService.isAgentExecutable("/usr/local/bin/claude", args: []), "claude")
        XCTAssertEqual(ProcessDiscoveryService.isAgentExecutable("codex", args: []), "codex")
        XCTAssertEqual(ProcessDiscoveryService.isAgentExecutable("/opt/homebrew/bin/cursor-agent", args: []), "cursor-agent")

        // Case-sensitive basename
        XCTAssertNil(ProcessDiscoveryService.isAgentExecutable("/usr/local/bin/Claude", args: []))
        XCTAssertNil(ProcessDiscoveryService.isAgentExecutable("/usr/bin/vim", args: []))

        // Node-based CLI script path
        XCTAssertEqual(
            ProcessDiscoveryService.isAgentExecutable("/opt/homebrew/bin/node", args: [
                "node",
                "--no-warnings",
                "/opt/homebrew/lib/node_modules/@openai/codex/bin/codex.js",
                "--model",
                "o3",
            ]),
            "codex"
        )
        XCTAssertEqual(
            ProcessDiscoveryService.isAgentExecutable("node", args: [
                "node",
                "/usr/local/bin/gemini",
            ]),
            "gemini"
        )
        // Non-agent node script with an agent name later in positional args must not match
        XCTAssertNil(
            ProcessDiscoveryService.isAgentExecutable("node", args: [
                "node",
                "/tmp/server.js",
                "--agent",
                "claude",
            ])
        )
    }

    func testMoodThreshold() {
        XCTAssertEqual(ProcessDiscoveryService.mood(cpuDelta: 0.21, interval: 10), .working)
        XCTAssertEqual(ProcessDiscoveryService.mood(cpuDelta: 0.20, interval: 10), .idle)
        XCTAssertEqual(ProcessDiscoveryService.mood(cpuDelta: 0.05, interval: 10), .idle)
        XCTAssertEqual(ProcessDiscoveryService.mood(cpuDelta: 1.0, interval: 0), .idle)
    }

    func testShouldSkipClaudeNeverTouchTable() {
        let home = URL(fileURLWithPath: "/Users/test", isDirectory: true)
        let defaultClaude = home.appendingPathComponent(".claude", isDirectory: true)
        let workClaude = home.appendingPathComponent(".claude-work", isDirectory: true)

        let defaultKey = ClaudeAccountStore.key(for: defaultClaude)
        let workKey = ClaudeAccountStore.key(for: workClaude)

        // Excluded explicit dir
        XCTAssertTrue(ProcessDiscoveryService.shouldSkipClaude(
            configDir: .set(workClaude.path),
            processCwd: "/Users/test/repo",
            excludedKeys: [workKey],
            defaultClaudeDirectory: defaultClaude
        ))
        XCTAssertFalse(ProcessDiscoveryService.shouldSkipClaude(
            configDir: .set(workClaude.path),
            processCwd: "/Users/test/repo",
            excludedKeys: [defaultKey],
            defaultClaudeDirectory: defaultClaude
        ))

        // Relative CLAUDE_CONFIG_DIR resolved against process cwd
        XCTAssertTrue(ProcessDiscoveryService.shouldSkipClaude(
            configDir: .set(".claude-work"),
            processCwd: home.path,
            excludedKeys: [workKey],
            defaultClaudeDirectory: defaultClaude
        ))

        // Unset env with default ~/.claude excluded vs not excluded
        XCTAssertTrue(ProcessDiscoveryService.shouldSkipClaude(
            configDir: .unset,
            processCwd: "/Users/test/repo",
            excludedKeys: [defaultKey],
            defaultClaudeDirectory: defaultClaude
        ))
        XCTAssertFalse(ProcessDiscoveryService.shouldSkipClaude(
            configDir: .unset,
            processCwd: "/Users/test/repo",
            excludedKeys: [workKey],
            defaultClaudeDirectory: defaultClaude
        ))

        // Unreadable env -> fail closed (skip)
        XCTAssertTrue(ProcessDiscoveryService.shouldSkipClaude(
            configDir: .unreadable,
            processCwd: "/Users/test/repo",
            excludedKeys: [],
            defaultClaudeDirectory: defaultClaude
        ))
    }

    func testParseProcArgs2SyntheticBuffer() {
        let buffer = makeSyntheticProcArgs2(
            execPath: "/opt/homebrew/bin/node",
            args: ["node", "/opt/homebrew/bin/claude", "--resume"],
            env: [
                "HOME=/Users/test",
                "SECRET_TOKEN=should_not_leak",
                "CLAUDE_CONFIG_DIR=/Users/test/.claude-work",
            ]
        )

        let parsed = ProcessDiscoveryService.parseProcArgs2(buffer)
        XCTAssertEqual(parsed.args, ["node", "/opt/homebrew/bin/claude", "--resume"])
        XCTAssertEqual(parsed.claudeConfigDir, .set("/Users/test/.claude-work"))

        let unsetBuffer = makeSyntheticProcArgs2(
            execPath: "/usr/local/bin/claude",
            args: ["claude"],
            env: ["HOME=/Users/test", "CLAUDE_CONFIG_DIR="]
        )
        let parsedUnset = ProcessDiscoveryService.parseProcArgs2(unsetBuffer)
        XCTAssertEqual(parsedUnset.args, ["claude"])
        XCTAssertEqual(parsedUnset.claudeConfigDir, .unset)

        // Malformed / truncated buffer -> unreadable
        let truncated = Data([0x02, 0x00, 0x00, 0x00]) + Data("claude\0arg0\0".utf8)
        let parsedTruncated = ProcessDiscoveryService.parseProcArgs2(truncated)
        XCTAssertEqual(parsedTruncated.claudeConfigDir, .unreadable)
    }

    func testParseProcessList() {
        let psOutput = """
          101     1 ??       /sbin/launchd
          202   101 ttys001  /opt/homebrew/bin/codex
          303   202 ttys002  /Applications/Visual Studio Code.app/Contents/MacOS/Electron
        """
        let entries = ProcessDiscoveryService.parseProcessList(psOutput)
        XCTAssertEqual(entries.count, 3)
        XCTAssertEqual(entries[0], ProcessListEntry(pid: 101, ppid: 1, tty: "??", comm: "/sbin/launchd"))
        XCTAssertEqual(entries[1], ProcessListEntry(pid: 202, ppid: 101, tty: "ttys001", comm: "/opt/homebrew/bin/codex"))
        XCTAssertEqual(entries[2].comm, "/Applications/Visual Studio Code.app/Contents/MacOS/Electron")
    }

    func testTtylessClaudeIsAcceptedOnlyUnderOrcaLauncher() {
        // Real shape: Orca runs its chat `claude` (37207) under orca-provider-exec (37205), with no tty.
        let psOutput = """
          37205     1 ??       /Applications/Orca.app/Contents/MacOS/orca-provider-exec
          37207 37205 ??       /Users/you/.local/bin/claude
          40001     1 ??       /usr/local/bin/node
          40002 40001 ??       /Users/you/.local/bin/claude
          40003 37205 ??       /opt/homebrew/bin/codex
          40004     1 ??       /Users/you/.local/bin/claude
          40005     1 ttys002  /Users/you/.local/bin/claude
        """
        let entries = ProcessDiscoveryService.parseProcessList(psOutput)
        let commByPid = Dictionary(uniqueKeysWithValues: entries.map { ($0.pid, $0.comm) })
        func accepted(_ pid: pid_t) -> Bool {
            let entry = entries.first { $0.pid == pid }!
            return ProcessDiscoveryService.hasAgentTty(entry, parentComm: commByPid[entry.ppid])
        }

        XCTAssertTrue(accepted(37207), "Orca-hosted tty-less claude is discovered")
        XCTAssertFalse(accepted(40002), "tty-less claude under node stays ignored")
        XCTAssertFalse(accepted(40003), "tty-less codex under Orca stays ignored")
        XCTAssertFalse(accepted(40004), "tty-less claude under launchd stays ignored")
        XCTAssertTrue(accepted(40005), "claude with a tty is unchanged")
    }

    func testOrcaHostedClaudeIsClaimedByHookedSessionNotDuplicated() {
        let orcaClaude = DiscoveredAgent(
            pid: 37207,
            name: "claude",
            cwd: "/Users/you/workspace/repo",
            mood: .idle,
            ancestors: [37205]
        )
        func processes(hooked: [AgentRoster.HookedClaim]) -> [pid_t] {
            AgentRoster.claim(
                hooked: hooked,
                herdr: [],
                herdrActivity: { _ in nil },
                discovered: [orcaClaude],
                hookedKinds: HerdrService.hookedKinds,
                livePids: [37205, 37207]
            ).processes.map(\.pid)
        }
        let cwd = "/Users/you/workspace/repo"

        XCTAssertEqual(processes(hooked: []), [37207], "no hooked session: the Orca chat is shown")
        XCTAssertEqual(processes(hooked: [.init(provider: .claude, cwd: cwd, pid: 37207, herdrPaneId: nil)]), [],
                       "hooked session with the same pid claims it")
        XCTAssertEqual(processes(hooked: [.init(provider: .claude, cwd: cwd, pid: nil, herdrPaneId: nil)]), [],
                       "hooked session without a pid claims it by folder")
    }

    private func makeSyntheticProcArgs2(execPath: String, args: [String], env: [String]) -> Data {
        var data = Data()
        var argc = Int32(args.count).littleEndian
        withUnsafeBytes(of: &argc) { data.append(contentsOf: $0) }
        data.append(contentsOf: execPath.utf8)
        data.append(contentsOf: [0, 0, 0]) // NUL terminator + padding
        for arg in args {
            data.append(contentsOf: arg.utf8)
            data.append(0)
        }
        for entry in env {
            data.append(contentsOf: entry.utf8)
            data.append(0)
        }
        return data
    }

    private func makeStartedService(_ name: String) -> (ProcessDiscoveryService, UserDefaults) {
        let defaults = UserDefaults(suiteName: "ProcessDiscoveryTests.\(name).\(UUID().uuidString)")!
        defaults.set(true, forKey: AppSettings.setupCompletedKey)
        let service = ProcessDiscoveryService()
        service.start(defaults: defaults)
        return (service, defaults)
    }

    func testOptInChangeDoesNotStartOverlappingScan() async throws {
        let (service, _) = makeStartedService("overlap")
        service.refreshForActivityOptInChange(enabled: true)
        service.refreshForActivityOptInChange(enabled: true)

        // Let the queued scan tasks run, then wait for the one real scan to finish.
        try await Task.sleep(for: .milliseconds(50))
        let deadline = Date().addingTimeInterval(15)
        while service.isScanning && Date() < deadline {
            try await Task.sleep(for: .milliseconds(50))
        }
        service.stop()

        XCTAssertEqual(service.scansStarted, 1)
    }

    func testDisplaySleepPausesAndWakeResumesPolling() async throws {
        let (service, _) = makeStartedService("sleep")
        let center = NSWorkspace.shared.notificationCenter

        center.post(name: NSWorkspace.screensDidSleepNotification, object: nil)
        try await Task.sleep(for: .milliseconds(100))
        XCTAssertTrue(service.isPausedForDisplaySleep)

        center.post(name: NSWorkspace.screensDidWakeNotification, object: nil)
        try await Task.sleep(for: .milliseconds(100))
        XCTAssertFalse(service.isPausedForDisplaySleep)

        center.post(name: NSWorkspace.screensDidSleepNotification, object: nil)
        try await Task.sleep(for: .milliseconds(100))
        service.stop()
        XCTAssertFalse(service.isPausedForDisplaySleep)
    }
}
