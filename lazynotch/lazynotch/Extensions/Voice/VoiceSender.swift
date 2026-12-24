import AppKit
import Darwin

nonisolated enum VoiceSendResult: Equatable, Sendable {
    /// Nothing was written.
    case notAttempted
    /// Nothing was written: macOS does not let lazyNotch control iTerm2.
    case denied
    case sent
    /// A write was tried and its fate is unknown. Never retried: it could arrive twice.
    case uncertain
}

/// Types a spoken message into the agent's terminal and presses Return. Before every write it proves that the agent
/// still owns that terminal: once an agent quits, the pane is a shell and the words would run as a command.
nonisolated struct VoiceSender: Sendable {
    /// The terminal of the process, when it is the one started then and is in that terminal's foreground.
    var foregroundTTY: @Sendable (Int, TimeInterval) -> String?
    /// Runs `herdr`, `tmux` or `wezterm`. Nil when it can't run or takes too long.
    var run: @Sendable (String, [String], [String: String]) -> (status: Int32, stdout: Data)?
    var script: @Sendable (String) -> TerminalBackends.AppleScriptOutcome
    /// `noErr` when iTerm2 is running and may be controlled. Never asks.
    var iTermPermission: @Sendable () -> OSStatus
    var pause: @Sendable () async -> Void

    private enum Step { case wrote, refused, failed }
    private typealias Write = @Sendable (_ tty: String) -> Step

    /// `stillThere` is the live agent, or nil once it may no longer be written to.
    @MainActor
    func send(_ text: String, to agent: VoiceAgent, stillThere: @MainActor () -> VoiceAgent?) async -> VoiceSendResult {
        // A leading "!" puts Claude Code into shell mode.
        guard let text = TerminalBackends.sanitizeReplyText(text), !text.hasPrefix("!") else { return .notAttempted }
        if case .iterm = agent.target {
            let status = await Task.detached { iTermPermission() }.value
            if status == OSStatus(errAEEventNotPermitted) || status == OSStatus(errAEEventWouldRequireUserConsent) {
                TerminalAutomationDenials.shared.record(
                    .init(value: nil, errorNumber: TerminalBackends.AppleScriptOutcome.automationDeniedError),
                    forApp: TerminalBackends.itermBundleId
                )
                return .denied
            }
            guard status == noErr else { return .notAttempted }
        }
        let writes = writes(of: text, to: agent.target)
        guard !writes.isEmpty else { return .notAttempted }
        for (index, write) in writes.enumerated() {
            if index > 0 { await pause() }
            var step = Step.refused
            if let now = stillThere(), now.target == agent.target,
               let processId = now.processId, let started = now.processStartedAt {
                step = await Task.detached(priority: .userInitiated) {
                    guard let tty = foregroundTTY(processId, started), owns(agent.target, processId: processId, tty: tty)
                    else { return Step.refused }
                    return write(tty)
                }.value
            }
            switch step {
            case .wrote: continue
            case .refused: return index == 0 ? .notAttempted : .uncertain
            case .failed: return .uncertain
            }
        }
        return .sent
    }

    /// Whether the pane the words would go to is the agent's terminal: a pane id is an environment variable, and
    /// other processes inherit it. iTerm2 is checked inside the writing script.
    private func owns(_ target: TerminalTarget, processId: Int, tty: String) -> Bool {
        switch target {
        case .herdr(let pane):
            struct Reply: Decodable {
                struct Result: Decodable { let process_info: Info }
                struct Info: Decodable { let foreground_processes: [Entry] }
                struct Entry: Decodable { let pid: Int }
                let result: Result
            }
            guard let data = output("herdr", ["pane", "process-info", "--pane", pane], [:]),
                  let reply = try? JSONDecoder().decode(Reply.self, from: data) else { return false }
            return reply.result.process_info.foreground_processes.contains { $0.pid == processId }
        case .tmux(let socket, let pane):
            // In copy mode the keys would be read as commands.
            let data = output("tmux", ["-S", socket, "display-message", "-p", "-t", pane, "#{pane_in_mode} #{pane_tty}"], [:])
            return data.map { String(decoding: $0, as: UTF8.self).trimmingCharacters(in: .newlines) } == "0 \(tty)"
        case .wezterm(let socket, let pane):
            struct Entry: Decodable {
                let pane_id: Int
                let tty_name: String?
            }
            let environment = socket.map { ["WEZTERM_UNIX_SOCKET": $0] } ?? [:]
            guard let data = output("wezterm", ["cli", "list", "--format", "json"], environment),
                  let panes = try? JSONDecoder().decode([Entry].self, from: data) else { return false }
            return panes.contains { String($0.pane_id) == pane && $0.tty_name == tty }
        case .iterm:
            return true
        case .kitty, .appleTerminal, .appOnly:
            return false
        }
    }

    private func output(_ program: String, _ arguments: [String], _ environment: [String: String]) -> Data? {
        guard let result = run(program, arguments, environment), result.status == 0 else { return nil }
        return result.stdout
    }

    private func command(_ program: String, _ arguments: [String], _ environment: [String: String] = [:]) -> Write {
        { _ in output(program, arguments, environment) == nil ? .failed : .wrote }
    }

    private func writes(of text: String, to target: TerminalTarget) -> [Write] {
        switch target {
        case .herdr(let pane):
            return [command("herdr", ["agent", "prompt", pane, text])]
        case .tmux(let socket, let pane):
            return (TerminalBackends.tmuxReplyCommands(socket: socket, pane: pane, text: text) ?? [])
                .map { command("tmux", $0) }
        case .wezterm(let socket, let pane):
            let environment = socket.map { ["WEZTERM_UNIX_SOCKET": $0] } ?? [:]
            return (TerminalBackends.weztermReplyCommands(pane: pane, text: text) ?? [])
                .map { command("wezterm", $0, environment) }
        case .iterm(let sessionId):
            // The text, then a lone Return, so Claude Code reads it as typed and submitted and not as one paste.
            return [text, nil].map { line in
                { tty in
                    let outcome = script(Self.iTermScript(sessionId: sessionId, tty: tty, text: line))
                    return switch outcome.value {
                    case "ok": .wrote
                    case "miss": .refused
                    default: outcome.isAutomationDenied ? .refused : .failed
                    }
                }
            }
        case .kitty, .appleTerminal, .appOnly:
            // Unreachable: never chosen as a target.
            return []
        }
    }

    /// Writes without selecting the session or bringing iTerm2 forward. A nil `text` is Return.
    static func iTermScript(sessionId: String, tty: String, text: String?) -> String {
        let what = text.map(TerminalBackends.appleScriptLiteral) ?? "(character id 13)"
        // Checked first: `tell` would open an iTerm2 that has just quit.
        return """
        if application "iTerm2" is not running then return "miss"
        with timeout of 4 seconds
            tell application "iTerm2"
                repeat with w in windows
                    repeat with t in tabs of w
                        repeat with s in sessions of t
                            if (unique id of s) is \(TerminalBackends.appleScriptLiteral(sessionId)) then
                                if (tty of s) is not \(TerminalBackends.appleScriptLiteral(tty)) then return "miss"
                                tell s to write text \(what) newline no
                                return "ok"
                            end if
                        end repeat
                    end repeat
                end repeat
            end tell
        end timeout
        return "miss"
        """
    }
}

nonisolated extension VoiceSender {
    static var live: Self {
        Self(
            foregroundTTY: Self.foregroundTTY,
            run: { program, arguments, extra in
                let path = program == "herdr"
                    ? HerdrService.executablePath
                    : TerminalBackends.resolveExecutable(
                        named: program, extraPaths: program == "wezterm" ? TerminalBackends.weztermExtraPaths : []
                    )
                guard let path else { return nil }
                return runProcessWithStatus(
                    executablePath: path, arguments: arguments,
                    environment: TerminalBackends.cleanEnvironment(extra: extra)
                )
            },
            // Longer than the script's own limit, so a timeout is reported by the script.
            script: { TerminalBackends.runAppleScriptOutcome($0, timeout: 6) },
            iTermPermission: { Self.iTermPermission(ask: false) },
            pause: { try? await Task.sleep(for: .milliseconds(150)) }
        )
    }

    /// Fails closed, unlike the reuse check behind session retirement.
    static func foregroundTTY(processId: Int, startedAt: TimeInterval) -> String? {
        guard processId > 0, processId <= Int(Int32.max) else { return nil }
        var info = proc_bsdinfo()
        let size = Int32(MemoryLayout<proc_bsdinfo>.size)
        guard proc_pidinfo(pid_t(processId), PROC_PIDTBSDINFO, 0, &info, size) == size,
              TimeInterval(info.pbi_start_tvsec) + TimeInterval(info.pbi_start_tvusec) / 1_000_000 == startedAt,
              info.pbi_pgid == info.e_tpgid,
              let name = devname(dev_t(bitPattern: info.e_tdev), S_IFCHR) else { return nil }
        let tty = String(cString: name)
        return tty.hasPrefix("ttys") ? "/dev/" + tty : nil
    }

    /// With `ask`, macOS may show its Automation question and this blocks until it is answered: never on the main thread.
    static func iTermPermission(ask: Bool) -> OSStatus {
        guard !NSRunningApplication.runningApplications(withBundleIdentifier: TerminalBackends.itermBundleId).isEmpty
        else { return OSStatus(procNotFound) }
        let target = NSAppleEventDescriptor(bundleIdentifier: TerminalBackends.itermBundleId)
        guard let descriptor = target.aeDesc else { return OSStatus(procNotFound) }
        return AEDeterminePermissionToAutomateTarget(descriptor, typeWildCard, typeWildCard, ask)
    }
}
