import AppKit
import Darwin
import Foundation
import Observation

nonisolated enum TerminalTarget: Equatable, Sendable {
    case herdr(paneId: String)
    case tmux(socket: String, pane: String)
    case kitty(listenOn: String, windowId: String)
    case wezterm(socket: String?, pane: String)
    case iterm(sessionId: String)
    case appleTerminal(tty: String)
    case appOnly

    var supportsReply: Bool {
        switch self {
        case .herdr, .tmux, .wezterm:
            true
        case .kitty, .iterm, .appleTerminal, .appOnly:
            false
        }
    }
}

nonisolated enum TerminalBackends {
    private static let herdrPanePattern = /w[0-9A-Za-z]+:p[0-9A-Za-z]+/
    private static let tmuxPanePattern = /%[0-9]+/
    private static let numericIdPattern = /[0-9]+/
    private static let itermUniqueIdPattern = /[0-9A-Fa-f-]{8,64}/
    private static let ttyPattern = /\/dev\/ttys[0-9]+/

    private static let kittyExtraPaths = ["/Applications/kitty.app/Contents/MacOS/kitty"]
    static let weztermExtraPaths = ["/Applications/WezTerm.app/Contents/MacOS/wezterm"]

    static func target(
        herdrPaneId: String?,
        terminal: [String: String]?,
        isValidSocket: (String) -> Bool = isValidUserOwnedSocket,
        tabsEnabled: Bool = AppSettings.controlsTerminalTabs
    ) -> TerminalTarget {
        if let herdrPaneId, !herdrPaneId.isEmpty {
            guard herdrPaneId.wholeMatch(of: herdrPanePattern) != nil else {
                return .appOnly
            }
            return .herdr(paneId: herdrPaneId)
        }

        let rawTmux = nonEmpty(terminal?["TMUX"])
        let rawTmuxPane = nonEmpty(terminal?["TMUX_PANE"])
        if rawTmux != nil || rawTmuxPane != nil {
            guard let rawTmux,
                  let rawTmuxPane,
                  rawTmuxPane.wholeMatch(of: tmuxPanePattern) != nil else {
                return .appOnly
            }
            let socket = tmuxSocketPath(from: rawTmux)
            guard isValidSocket(socket) else {
                return .appOnly
            }
            return .tmux(socket: socket, pane: rawTmuxPane)
        }

        let rawKittyWindowId = nonEmpty(terminal?["KITTY_WINDOW_ID"])
        let rawKittyListenOn = nonEmpty(terminal?["KITTY_LISTEN_ON"])
        if rawKittyWindowId != nil || rawKittyListenOn != nil {
            guard let rawKittyWindowId,
                  let rawKittyListenOn,
                  rawKittyWindowId.wholeMatch(of: numericIdPattern) != nil,
                  rawKittyListenOn.hasPrefix("unix:") else {
                return .appOnly
            }
            let socketPath = String(rawKittyListenOn.dropFirst("unix:".count))
            guard isValidSocket(socketPath) else {
                return .appOnly
            }
            return .kitty(listenOn: rawKittyListenOn, windowId: rawKittyWindowId)
        }

        let rawWeztermPane = nonEmpty(terminal?["WEZTERM_PANE"])
        let rawWeztermSocket = nonEmpty(terminal?["WEZTERM_UNIX_SOCKET"])
        if rawWeztermPane != nil || rawWeztermSocket != nil {
            guard let rawWeztermPane,
                  rawWeztermPane.wholeMatch(of: numericIdPattern) != nil else {
                return .appOnly
            }
            if let rawWeztermSocket {
                guard isValidSocket(rawWeztermSocket) else {
                    return .appOnly
                }
                return .wezterm(socket: rawWeztermSocket, pane: rawWeztermPane)
            }
            return .wezterm(socket: nil, pane: rawWeztermPane)
        }

        // AppleScript targets last: they are the only ones that need Automation permission.
        guard tabsEnabled else { return .appOnly }
        if let rawIterm = nonEmpty(terminal?["ITERM_SESSION_ID"]) {
            // Format is "w0t0p0:<unique id>"; the id after the colon is what AppleScript matches.
            let id = rawIterm.split(separator: ":", maxSplits: 1).last.map(String.init) ?? ""
            return id.wholeMatch(of: itermUniqueIdPattern) != nil ? .iterm(sessionId: id) : .appOnly
        }
        if terminal?["TERM_PROGRAM"] == "Apple_Terminal",
           let tty = nonEmpty(terminal?["NOTCHDECK_TTY"]),
           tty.wholeMatch(of: ttyPattern) != nil {
            return .appleTerminal(tty: tty)
        }

        return .appOnly
    }

    static func tmuxSocketPath(from rawTmux: String) -> String {
        String(rawTmux.prefix { $0 != "," })
    }

    static func isValidUserOwnedSocket(_ path: String) -> Bool {
        guard path.hasPrefix("/"), !path.isEmpty, !path.utf8.contains(0) else {
            return false
        }
        var st = stat()
        let rc: Int32 = stat(path, &st)
        guard rc == 0 else {
            return false
        }
        return (st.st_mode & S_IFMT) == S_IFSOCK && st.st_uid == getuid()
    }

    static func resolveExecutable(
        named name: String,
        extraPaths: [String] = [],
        home: String = FileManager.default.homeDirectoryForCurrentUser.path,
        isExecutable: (String) -> Bool = { FileManager.default.isExecutableFile(atPath: $0) }
    ) -> String? {
        let candidates = [
            "/opt/homebrew/bin/\(name)",
            "/usr/local/bin/\(name)",
            "/usr/bin/\(name)",
            "\(home)/.local/bin/\(name)",
        ] + extraPaths
        return candidates.first(where: isExecutable)
    }

    static func sanitizeReplyText(_ text: String) -> String? {
        let crlfNormalized = text.replacingOccurrences(of: "\r\n", with: " ")
        var scalars = String.UnicodeScalarView()
        for scalar in crlfNormalized.unicodeScalars {
            if CharacterSet.newlines.contains(scalar) {
                scalars.append(" ")
            } else if CharacterSet.controlCharacters.contains(scalar) {
                continue
            } else {
                scalars.append(scalar)
            }
        }
        let trimmed = String(scalars).trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }

    // Trailing ';' in a tmux argument acts as a command separator unless followed by another character.
    static func tmuxSafeArgument(_ argument: String) -> String {
        argument.hasSuffix(";") ? argument + " " : argument
    }

    static func tmuxWindowLabel(for task: String) -> String {
        let filtered = String(task.unicodeScalars.filter { scalar in
            (scalar >= "A" && scalar <= "Z")
                || (scalar >= "a" && scalar <= "z")
                || (scalar >= "0" && scalar <= "9")
                || scalar == " "
                || scalar == "_"
                || scalar == "."
                || scalar == "-"
        })
        let trimmed = filtered.trimmingCharacters(in: .whitespacesAndNewlines)
        let truncated = String(trimmed.prefix(30)).trimmingCharacters(in: .whitespacesAndNewlines)
        let label = truncated.isEmpty ? "notchdeck" : truncated
        return tmuxSafeArgument(label)
    }

    static func tmuxDispatchTask(_ task: String) -> String {
        let prefixed = task.hasPrefix("-") ? " " + task : task
        return tmuxSafeArgument(prefixed)
    }

    // MARK: - Command argv builders

    static func tmuxFocusCommands(socket: String, pane: String) -> [[String]] {
        [
            ["-S", socket, "select-window", "-t", pane],
            ["-S", socket, "select-pane", "-t", pane],
        ]
    }

    static func tmuxListClientsArguments(socket: String) -> [String] {
        ["-S", socket, "list-clients", "-F", "#{client_pid} #{client_tty}"]
    }

    static func firstClientPid(fromListClients stdout: Data) -> pid_t? {
        guard let text = String(data: stdout, encoding: .utf8) else { return nil }
        for line in text.split(whereSeparator: \.isNewline) {
            let trimmed = line.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty,
                  let token = trimmed.split(whereSeparator: \.isWhitespace).first,
                  let pid = pid_t(token),
                  pid > 1 else {
                continue
            }
            return pid
        }
        return nil
    }

    static func kittyFocusArguments(listenOn: String, windowId: String) -> [String] {
        ["@", "--to", listenOn, "focus-window", "--match", "id:\(windowId)"]
    }

    static func weztermFocusArguments(pane: String) -> [String] {
        ["cli", "activate-pane", "--pane-id", pane]
    }

    static func tmuxReplyCommands(socket: String, pane: String, text: String) -> [[String]]? {
        guard let sanitized = sanitizeReplyText(text) else { return nil }
        return [
            ["-S", socket, "send-keys", "-t", pane, "-l", "--", tmuxSafeArgument(sanitized)],
            ["-S", socket, "send-keys", "-t", pane, "Enter"],
        ]
    }

    static func weztermReplyCommands(pane: String, text: String) -> [[String]]? {
        guard let sanitized = sanitizeReplyText(text) else { return nil }
        return [
            ["cli", "send-text", "--pane-id", pane, "--no-paste", "--", sanitized],
            ["cli", "send-text", "--pane-id", pane, "--no-paste", "--", "\r"],
        ]
    }

    static func tmuxDispatchArguments(
        directory: URL,
        configDir: String?,
        label: String,
        claudePath: String,
        options: [String] = [],
        task: String?
    ) -> [String] {
        // A path can't take the extra space `tmuxSafeArgument` adds: tmux reads `\\;` at the end as a plain semicolon.
        func path(_ path: String) -> String { path.hasSuffix(";") ? path.dropLast() + "\\;" : path }
        var args = ["new-window", "-d", "-c", path(directory.path)]
        if let configDir {
            args += ["-e", "CLAUDE_CONFIG_DIR=\(path(configDir))"]
        }
        args += ["-n", tmuxSafeArgument(label), claudePath]
        args += options.map(tmuxSafeArgument)
        if let task { args += (options.isEmpty ? [] : ["--"]) + [task] }
        return args
    }

    // MARK: - Execution

    static func focus(_ target: TerminalTarget) {
        switch target {
        case .herdr(let paneId):
            Task { @MainActor in
                HerdrService.shared.focus(paneId: paneId)
            }

        case .tmux(let socket, let pane):
            Task.detached(priority: .userInitiated) {
                guard let tmuxPath = resolveExecutable(named: "tmux") else { return }
                let env = cleanEnvironment()
                for args in tmuxFocusCommands(socket: socket, pane: pane) {
                    _ = runProcessWithStatus(executablePath: tmuxPath, arguments: args, environment: env)
                }
                if let clients = runProcessWithStatus(
                    executablePath: tmuxPath,
                    arguments: tmuxListClientsArguments(socket: socket),
                    environment: env
                ),
                   clients.status == 0,
                   let clientPid = firstClientPid(fromListClients: clients.stdout) {
                    await MainActor.run {
                        TerminalJumpService.shared.activateTerminal(hosting: clientPid)
                    }
                }
            }

        case .kitty(let listenOn, let windowId):
            Task.detached(priority: .userInitiated) {
                guard let kittyPath = resolveExecutable(named: "kitty", extraPaths: kittyExtraPaths) else { return }
                _ = runProcessWithStatus(
                    executablePath: kittyPath,
                    arguments: kittyFocusArguments(listenOn: listenOn, windowId: windowId),
                    environment: cleanEnvironment()
                )
            }

        case .wezterm(let socket, let pane):
            Task.detached(priority: .userInitiated) {
                guard let weztermPath = resolveExecutable(named: "wezterm", extraPaths: weztermExtraPaths) else { return }
                _ = runProcessWithStatus(
                    executablePath: weztermPath,
                    arguments: weztermFocusArguments(pane: pane),
                    environment: weztermEnvironment(socket: socket)
                )
            }

        case .iterm(let sessionId):
            runTabScript(itermFocusScript(sessionId: sessionId), bundleId: itermBundleId)

        case .appleTerminal(let tty):
            runTabScript(appleTerminalFocusScript(tty: tty), bundleId: appleTerminalBundleId)

        case .appOnly:
            break
        }
    }

    // MARK: - AppleScript (iTerm2, Terminal.app)

    static let itermBundleId = "com.googlecode.iterm2"
    static let appleTerminalBundleId = "com.apple.Terminal"

    static func appleScriptLiteral(_ value: String) -> String {
        "\"" + value.replacingOccurrences(of: "\\", with: "\\\\").replacingOccurrences(of: "\"", with: "\\\"") + "\""
    }

    static func itermFocusScript(sessionId: String) -> String {
        """
        tell application "iTerm2"
            repeat with w in windows
                repeat with t in tabs of w
                    repeat with s in sessions of t
                        if (unique id of s) is \(appleScriptLiteral(sessionId)) then
                            select w
                            select t
                            select s
                            activate
                            return "ok"
                        end if
                    end repeat
                end repeat
            end repeat
        end tell
        return "miss"
        """
    }

    static func appleTerminalFocusScript(tty: String) -> String {
        """
        tell application "Terminal"
            repeat with w in windows
                repeat with t in tabs of w
                    if (tty of t) is \(appleScriptLiteral(tty)) then
                        set selected tab of w to t
                        set index of w to 1
                        activate
                        return "ok"
                    end if
                end repeat
            end repeat
        end tell
        return "miss"
        """
    }

    static func itermIsFocusedScript(sessionId: String) -> String {
        """
        tell application "iTerm2"
            if not frontmost then return "false"
            return ((unique id of current session of current window) is \(appleScriptLiteral(sessionId))) as text
        end tell
        """
    }

    /// Read-only seam: is this iTerm2 session the focused tab? nil when the setting is off, iTerm2
    /// isn't running, or AppleScript fails or is denied. Blocks up to the timeout: call off the main thread.
    nonisolated static func isItermSessionFocused(
        sessionId: String,
        enabled: Bool = AppSettings.controlsTerminalTabs,
        run: (String) -> String? = { runAppleScript($0, timeout: 1.5) }
    ) -> Bool? {
        guard enabled,
              sessionId.wholeMatch(of: itermUniqueIdPattern) != nil,
              NSRunningApplication.runningApplications(withBundleIdentifier: itermBundleId).isEmpty == false,
              let out = run(itermIsFocusedScript(sessionId: sessionId)) else { return nil }
        return out == "true"
    }

    static func appleTerminalIsFocusedScript(tty: String) -> String {
        """
        tell application "Terminal"
            if not frontmost then return "false"
            return ((tty of selected tab of front window) is \(appleScriptLiteral(tty))) as text
        end tell
        """
    }

    /// Read-only seam, same contract as `isItermSessionFocused`: is this Terminal.app tab the selected tab of the front window?
    nonisolated static func isAppleTerminalTabFocused(
        tty: String,
        enabled: Bool = AppSettings.controlsTerminalTabs,
        run: (String) -> String? = { runAppleScript($0, timeout: 1.5) }
    ) -> Bool? {
        guard enabled,
              tty.wholeMatch(of: ttyPattern) != nil,
              NSRunningApplication.runningApplications(withBundleIdentifier: appleTerminalBundleId).isEmpty == false,
              let out = run(appleTerminalIsFocusedScript(tty: tty)) else { return nil }
        return out == "true"
    }

    private final class ScriptResult: @unchecked Sendable {
        var outcome = AppleScriptOutcome(value: nil, errorNumber: nil)
    }

    /// What an AppleScript run produced: the text on success, else the error number when the script itself failed.
    /// Both are nil for a timeout.
    nonisolated struct AppleScriptOutcome: Equatable, Sendable {
        var value: String?
        var errorNumber: Int?

        /// -1743: the user has not allowed (or has turned off) Automation of the target app.
        static let automationDeniedError = -1743

        var isAutomationDenied: Bool { errorNumber == Self.automationDeniedError }
    }

    /// Runs off the calling thread and gives up after `timeout`; nil on any error or denied permission.
    nonisolated static func runAppleScript(_ source: String, timeout: TimeInterval = 3) -> String? {
        runAppleScriptOutcome(source, timeout: timeout).value
    }

    /// Like `runAppleScript`, but keeps the AppleScript error number so callers can tell a denied permission from a failure.
    nonisolated static func runAppleScriptOutcome(_ source: String, timeout: TimeInterval = 3) -> AppleScriptOutcome {
        let box = ScriptResult()
        let done = DispatchSemaphore(value: 0)
        DispatchQueue.global(qos: .userInitiated).async {
            var error: NSDictionary?
            let result = NSAppleScript(source: source)?.executeAndReturnError(&error)
            box.outcome = Self.outcome(value: result?.stringValue, error: error)
            done.signal()
        }
        guard done.wait(timeout: .now() + timeout) == .success else { return AppleScriptOutcome(value: nil, errorNumber: nil) }
        return box.outcome
    }

    nonisolated static func outcome(value: String?, error: NSDictionary?) -> AppleScriptOutcome {
        guard let error else { return AppleScriptOutcome(value: value, errorNumber: nil) }
        return AppleScriptOutcome(value: nil, errorNumber: (error[NSAppleScript.errorNumber] as? NSNumber)?.intValue)
    }

    private static func runTabScript(_ source: String, bundleId: String) {
        Task.detached(priority: .userInitiated) {
            let outcome = runAppleScriptOutcome(source)
            await MainActor.run { TerminalAutomationDenials.shared.record(outcome, forApp: bundleId) }
            if outcome.value != "ok" {
                // Denied, timed out or tab not found: same as before, bring the app forward.
                await MainActor.run {
                    _ = NSRunningApplication.runningApplications(withBundleIdentifier: bundleId).first?.activate()
                }
            }
        }
    }

    /// Types `text` into the agent's pane. Returns whether the backend took it; false for a failed or unsupported send.
    static func send(to target: TerminalTarget, text: String) async -> Bool {
        switch target {
        case .herdr(let paneId):
            guard let sanitized = sanitizeReplyText(text) else { return false }
            return await HerdrService.shared.prompt(paneId: paneId, text: sanitized)

        case .tmux(let socket, let pane):
            guard let commands = tmuxReplyCommands(socket: socket, pane: pane, text: text) else { return false }
            return await Task.detached(priority: .userInitiated) {
                guard let tmuxPath = resolveExecutable(named: "tmux") else { return false }
                let env = cleanEnvironment()
                for args in commands {
                    guard let result = runProcessWithStatus(executablePath: tmuxPath, arguments: args, environment: env),
                          result.status == 0 else { return false }
                }
                return true
            }.value

        case .wezterm(let socket, let pane):
            guard let commands = weztermReplyCommands(pane: pane, text: text) else { return false }
            return await Task.detached(priority: .userInitiated) {
                guard let weztermPath = resolveExecutable(named: "wezterm", extraPaths: weztermExtraPaths) else { return false }
                let env = weztermEnvironment(socket: socket)
                for args in commands {
                    guard let result = runProcessWithStatus(executablePath: weztermPath, arguments: args, environment: env),
                          result.status == 0 else { return false }
                }
                return true
            }.value

        case .kitty, .iterm, .appleTerminal, .appOnly:
            return false
        }
    }

    /// Fire-and-forget form of `send`, for callers with no field to keep.
    static func reply(to target: TerminalTarget, text: String) {
        Task { _ = await send(to: target, text: text) }
    }

    @MainActor
    static func replyTarget(for session: SessionData?, among sessions: [SessionData]) -> TerminalTarget? {
        guard let session else { return nil }
        let resolved = target(herdrPaneId: session.herdrPaneId, terminal: session.terminal)
        guard resolved.supportsReply else { return nil }
        let sharingCount = sessions.filter {
            target(herdrPaneId: $0.herdrPaneId, terminal: $0.terminal) == resolved
        }.count
        return sharingCount == 1 ? resolved : nil
    }

    static func cleanEnvironment(extra: [String: String] = [:]) -> [String: String] {
        var env: [String: String] = [
            "HOME": FileManager.default.homeDirectoryForCurrentUser.path,
            "PATH": "/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin",
        ]
        for key in ["TMPDIR", "TMUX_TMPDIR", "USER", "XDG_RUNTIME_DIR"] {
            if let value = ProcessInfo.processInfo.environment[key] {
                env[key] = value
            }
        }
        for (key, value) in extra {
            env[key] = value
        }
        return env
    }

    private static func weztermEnvironment(socket: String?) -> [String: String] {
        if let socket {
            return cleanEnvironment(extra: ["WEZTERM_UNIX_SOCKET": socket])
        }
        return cleanEnvironment()
    }

    private static func nonEmpty(_ value: String?) -> String? {
        guard let value, !value.isEmpty else { return nil }
        return value
    }
}

nonisolated struct TmuxDispatchPlan: Equatable, Sendable {
    let executablePath: String
    let arguments: [String]
}

nonisolated enum TmuxDispatchError: LocalizedError, Equatable {
    case tmuxUnavailable
    case unsupportedVersion
    case noRunningServer
    case excludedAccount
    case emptyTask
    case claudeMissing
    case windowNotCreated

    var errorDescription: String? {
        switch self {
        case .tmuxUnavailable: String(localized: "tmux isn't installed.")
        case .unsupportedVersion: String(localized: "tmux 3.0 or newer is required.")
        case .noRunningServer: String(localized: "No running tmux session was found.")
        case .excludedAccount: String(localized: "This Claude profile is excluded.")
        case .emptyTask: String(localized: "Enter a task to start an agent.")
        case .claudeMissing: String(localized: "Claude CLI wasn't found.")
        case .windowNotCreated: String(localized: "tmux couldn't open a window there.")
        }
    }
}

@MainActor
@Observable
final class TmuxService {
    static let shared = TmuxService()
    private(set) static var isCreated = false

    private(set) var isAvailable = false
    private var pollTask: Task<Void, Never>?
    let backoff = PollBackoff(base: 30, cap: 120)

    nonisolated deinit {}

    private init() {
        Self.isCreated = true
    }

    /// Stops the poller only if one was ever created, so turning Dispatch off never builds the service.
    static func stopIfCreated() {
        guard isCreated else { return }
        shared.pollTask?.cancel()
        shared.pollTask = nil
    }

    func startPolling() {
        guard pollTask == nil else { return }
        pollTask = Task { [weak self] in
            while !Task.isCancelled {
                let available = await Task.detached(priority: .utility) {
                    Self.checkAvailability()
                }.value
                self?.isAvailable = available
                // Availability rarely changes, so the check always backs off; hook events bring it back to 30 s.
                await self?.backoff.sleep(foundSomething: false)
            }
        }
    }

    nonisolated static func parseTmuxVersion(_ output: String) -> (major: Int, minor: Int)? {
        guard let match = output.firstMatch(of: /tmux\s+(?:next-)?(\d+)(?:\.(\d+))?/),
              let major = Int(match.output.1) else {
            return nil
        }
        let minor = match.output.2.flatMap { Int($0) } ?? 0
        return (major, minor)
    }

    nonisolated static func isSupportedTmuxVersion(_ output: String) -> Bool {
        guard let version = parseTmuxVersion(output) else { return false }
        return version.major >= 3
    }

    nonisolated static func checkAvailability() -> Bool {
        guard let tmuxPath = TerminalBackends.resolveExecutable(named: "tmux") else {
            return false
        }
        let env = TerminalBackends.cleanEnvironment()
        guard let versionResult = runProcessWithStatus(
            executablePath: tmuxPath,
            arguments: ["-V"],
            environment: env
        ),
              versionResult.status == 0,
              let versionOutput = String(data: versionResult.stdout, encoding: .utf8),
              isSupportedTmuxVersion(versionOutput) else {
            return false
        }
        guard let sessionsResult = runProcessWithStatus(
            executablePath: tmuxPath,
            arguments: ["list-sessions"],
            environment: env
        ),
              sessionsResult.status == 0 else {
            return false
        }
        return true
    }

    nonisolated static func planDispatch(
        task: String,
        directory: URL,
        account: ClaudeAccount,
        options: AgentStartOptions = AgentStartOptions(),
        excludedKeys: Set<String>,
        home: URL = FileManager.default.homeDirectoryForCurrentUser,
        tmuxPath: String?,
        tmuxVersionOutput: String?,
        serverRunning: Bool,
        claudePath: String?
    ) -> Result<TmuxDispatchPlan, TmuxDispatchError> {
        guard !excludedKeys.contains(account.key) else {
            return .failure(.excludedAccount)
        }
        let trimmedTask = task.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedTask.isEmpty else {
            return .failure(.emptyTask)
        }
        guard let tmuxPath else {
            return .failure(.tmuxUnavailable)
        }
        guard let tmuxVersionOutput, isSupportedTmuxVersion(tmuxVersionOutput) else {
            return .failure(.unsupportedVersion)
        }
        guard serverRunning else {
            return .failure(.noRunningServer)
        }
        guard let claudePath else {
            return .failure(.claudeMissing)
        }

        let configDir = HerdrService.configDirEnvironment(for: account.directory, home: home)
        let label = TerminalBackends.tmuxWindowLabel(for: trimmedTask)
        let safeTask = TerminalBackends.tmuxDispatchTask(options.prompt(for: trimmedTask))
        let args = TerminalBackends.tmuxDispatchArguments(
            directory: directory,
            configDir: configDir,
            label: label,
            claudePath: claudePath,
            options: options.claudeArguments,
            task: options.resume == nil ? safeTask : nil
        )
        return .success(TmuxDispatchPlan(executablePath: tmuxPath, arguments: args))
    }

    nonisolated static func dispatch(
        task: String, directory: URL, account: ClaudeAccount, options: AgentStartOptions = AgentStartOptions()
    ) throws {
        let excludedKeys = ClaudeAccountStore.excludedKeys()
        guard !excludedKeys.contains(account.key) else {
            throw TmuxDispatchError.excludedAccount
        }

        let tmuxPath = TerminalBackends.resolveExecutable(named: "tmux")
        let env = TerminalBackends.cleanEnvironment()

        var versionOutput: String?
        var serverRunning = false
        if let tmuxPath {
            if let versionResult = runProcessWithStatus(
                executablePath: tmuxPath,
                arguments: ["-V"],
                environment: env
            ), versionResult.status == 0 {
                versionOutput = String(data: versionResult.stdout, encoding: .utf8)
            }
            if let sessionsResult = runProcessWithStatus(
                executablePath: tmuxPath,
                arguments: ["list-sessions"],
                environment: env
            ) {
                serverRunning = sessionsResult.status == 0
            }
        }

        let plan = try planDispatch(
            task: task,
            directory: directory,
            account: account,
            options: options,
            excludedKeys: excludedKeys,
            tmuxPath: tmuxPath,
            tmuxVersionOutput: versionOutput,
            serverRunning: serverRunning,
            claudePath: ClaudeCLIResolver.resolveExecutablePath()
        ).get()

        guard let result = runProcessWithStatus(
            executablePath: plan.executablePath,
            arguments: plan.arguments,
            environment: env,
            commandTimeout: 5
        ), result.status == 0 else {
            throw TmuxDispatchError.windowNotCreated
        }
    }
}

/// Which terminal apps refused Automation (-1743) the last time a jump tried them, keyed by bundle id.
/// A later successful jump clears the app. Settings reads this to point at Privacy › Automation.
@MainActor @Observable
final class TerminalAutomationDenials {
    static let shared = TerminalAutomationDenials()

    private(set) var denied: Set<String> = []

    func record(_ outcome: TerminalBackends.AppleScriptOutcome, forApp bundleId: String) {
        if outcome.isAutomationDenied {
            denied.insert(bundleId)
        } else if outcome.value != nil {
            denied.remove(bundleId)
        }
        // A timeout or another error says nothing about permission, so the last known answer stands.
    }
}
