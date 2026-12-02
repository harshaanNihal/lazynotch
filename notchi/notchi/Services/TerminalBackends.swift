import Darwin
import Foundation
import Observation

nonisolated enum TerminalTarget: Equatable, Sendable {
    case herdr(paneId: String)
    case tmux(socket: String, pane: String)
    case kitty(listenOn: String, windowId: String)
    case wezterm(socket: String?, pane: String)
    case appOnly

    var supportsReply: Bool {
        switch self {
        case .herdr, .tmux, .wezterm:
            true
        case .kitty, .appOnly:
            false
        }
    }
}

nonisolated enum TerminalBackends {
    struct ProcessResult: Sendable {
        let status: Int32
        let stdout: Data
    }

    private static let herdrPanePattern = /w[0-9]+:p[0-9]+/
    private static let tmuxPanePattern = /%[0-9]+/
    private static let numericIdPattern = /[0-9]+/

    private static let kittyExtraPaths = ["/Applications/kitty.app/Contents/MacOS/kitty"]
    private static let weztermExtraPaths = ["/Applications/WezTerm.app/Contents/MacOS/wezterm"]

    static func target(
        herdrPaneId: String?,
        terminal: [String: String]?,
        isValidSocket: (String) -> Bool = isValidUserOwnedSocket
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
        task: String
    ) -> [String] {
        var args = ["new-window", "-d", "-c", directory.path]
        if let configDir {
            args += ["-e", "CLAUDE_CONFIG_DIR=\(configDir)"]
        }
        args += ["-n", tmuxSafeArgument(label), claudePath, task]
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
                    _ = runProcess(executablePath: tmuxPath, arguments: args, environment: env)
                }
                if let clients = runProcess(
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
                _ = runProcess(
                    executablePath: kittyPath,
                    arguments: kittyFocusArguments(listenOn: listenOn, windowId: windowId),
                    environment: cleanEnvironment()
                )
            }

        case .wezterm(let socket, let pane):
            Task.detached(priority: .userInitiated) {
                guard let weztermPath = resolveExecutable(named: "wezterm", extraPaths: weztermExtraPaths) else { return }
                _ = runProcess(
                    executablePath: weztermPath,
                    arguments: weztermFocusArguments(pane: pane),
                    environment: weztermEnvironment(socket: socket)
                )
            }

        case .appOnly:
            break
        }
    }

    static func reply(to target: TerminalTarget, text: String) {
        switch target {
        case .herdr(let paneId):
            guard let sanitized = sanitizeReplyText(text) else { return }
            Task { @MainActor in
                HerdrService.shared.prompt(paneId: paneId, text: sanitized)
            }

        case .tmux(let socket, let pane):
            guard let commands = tmuxReplyCommands(socket: socket, pane: pane, text: text) else { return }
            Task.detached(priority: .userInitiated) {
                guard let tmuxPath = resolveExecutable(named: "tmux") else { return }
                let env = cleanEnvironment()
                for args in commands {
                    guard let result = runProcess(executablePath: tmuxPath, arguments: args, environment: env),
                          result.status == 0 else { return }
                }
            }

        case .wezterm(let socket, let pane):
            guard let commands = weztermReplyCommands(pane: pane, text: text) else { return }
            Task.detached(priority: .userInitiated) {
                guard let weztermPath = resolveExecutable(named: "wezterm", extraPaths: weztermExtraPaths) else { return }
                let env = weztermEnvironment(socket: socket)
                for args in commands {
                    guard let result = runProcess(executablePath: weztermPath, arguments: args, environment: env),
                          result.status == 0 else { return }
                }
            }

        case .kitty, .appOnly:
            break
        }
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

    static func runProcess(
        executablePath: String,
        arguments: [String],
        environment: [String: String]? = nil,
        commandTimeout: TimeInterval = 3
    ) -> ProcessResult? {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: executablePath)
        process.arguments = arguments
        process.environment = environment

        let stdoutPipe = Pipe()
        process.standardOutput = stdoutPipe
        process.standardError = FileHandle.nullDevice

        let exited = DispatchSemaphore(value: 0)
        process.terminationHandler = { _ in
            exited.signal()
        }

        do {
            try process.run()
        } catch {
            return nil
        }

        let output = ProcessOutputBuffer()
        let drained = DispatchSemaphore(value: 0)
        DispatchQueue.global(qos: .utility).async {
            output.data = stdoutPipe.fileHandleForReading.readDataToEndOfFile()
            drained.signal()
        }

        let deadline = DispatchTime.now() + commandTimeout
        guard exited.wait(timeout: deadline) == .success,
              drained.wait(timeout: deadline) == .success else {
            process.terminate()
            return nil
        }

        return ProcessResult(status: process.terminationStatus, stdout: output.data)
    }

    private static func nonEmpty(_ value: String?) -> String? {
        guard let value, !value.isEmpty else { return nil }
        return value
    }
}

nonisolated private final class ProcessOutputBuffer: @unchecked Sendable {
    var data = Data()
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

    private(set) var isAvailable = false
    private var pollTask: Task<Void, Never>?

    nonisolated deinit {}

    private init() {
        if ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] == nil {
            startPolling()
        }
    }

    func startPolling() {
        guard pollTask == nil else { return }
        pollTask = Task { [weak self] in
            while !Task.isCancelled {
                let available = await Task.detached(priority: .utility) {
                    Self.checkAvailability()
                }.value
                self?.isAvailable = available
                try? await Task.sleep(for: .seconds(30))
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
        guard let versionResult = TerminalBackends.runProcess(
            executablePath: tmuxPath,
            arguments: ["-V"],
            environment: env
        ),
              versionResult.status == 0,
              let versionOutput = String(data: versionResult.stdout, encoding: .utf8),
              isSupportedTmuxVersion(versionOutput) else {
            return false
        }
        guard let sessionsResult = TerminalBackends.runProcess(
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
        let safeTask = TerminalBackends.tmuxDispatchTask(trimmedTask)
        let args = TerminalBackends.tmuxDispatchArguments(
            directory: directory,
            configDir: configDir,
            label: label,
            claudePath: claudePath,
            task: safeTask
        )
        return .success(TmuxDispatchPlan(executablePath: tmuxPath, arguments: args))
    }

    nonisolated static func dispatch(task: String, directory: URL, account: ClaudeAccount) throws {
        let excludedKeys = ClaudeAccountStore.excludedKeys()
        guard !excludedKeys.contains(account.key) else {
            throw TmuxDispatchError.excludedAccount
        }

        let tmuxPath = TerminalBackends.resolveExecutable(named: "tmux")
        let env = TerminalBackends.cleanEnvironment()

        var versionOutput: String?
        var serverRunning = false
        if let tmuxPath {
            if let versionResult = TerminalBackends.runProcess(
                executablePath: tmuxPath,
                arguments: ["-V"],
                environment: env
            ), versionResult.status == 0 {
                versionOutput = String(data: versionResult.stdout, encoding: .utf8)
            }
            if let sessionsResult = TerminalBackends.runProcess(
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
            excludedKeys: excludedKeys,
            tmuxPath: tmuxPath,
            tmuxVersionOutput: versionOutput,
            serverRunning: serverRunning,
            claudePath: ClaudeCLIResolver.resolveExecutablePath()
        ).get()

        guard let result = TerminalBackends.runProcess(
            executablePath: plan.executablePath,
            arguments: plan.arguments,
            environment: env,
            commandTimeout: 5
        ), result.status == 0 else {
            throw TmuxDispatchError.windowNotCreated
        }
    }
}
