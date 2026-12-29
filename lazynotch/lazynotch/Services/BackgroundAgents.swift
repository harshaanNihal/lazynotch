import AppKit

nonisolated enum BackgroundAgentError: LocalizedError, Equatable {
    case claudeMissing, excludedAccount, alreadyOpen, terminalNotOpened, notTrusted(folder: String), failed(String)

    var errorDescription: String? {
        switch self {
        case .claudeMissing: String(localized: "Claude CLI wasn't found.")
        case .excludedAccount: String(localized: "This Claude profile is excluded.")
        case .alreadyOpen: String(localized: "That session is already open in another window.")
        case .terminalNotOpened: String(localized: "Couldn't open a terminal window.")
        case .notTrusted(let folder):
            String(localized: "Claude doesn't trust \(folder) yet. Run claude there once, accept its question, then start again.")
        case .failed(let reason):
            reason.isEmpty ? String(localized: "Claude didn't start.") : String(localized: "Claude didn't start: \(reason)")
        }
    }
}

/// Claude Code's own background sessions: they run without a terminal, and `claude attach` opens one in a terminal later.
nonisolated enum BackgroundAgents {
    static let executablePath: String? = TerminalBackends.resolveExecutable(
        named: "claude", extraPaths: ["\(FileManager.default.homeDirectoryForCurrentUser.path)/.claude/local/claude"]
    )

    static func startArguments(task: String, options: AgentStartOptions) -> [String] {
        ["--bg"] + options.claudeArguments + ["--", options.prompt(for: task)]
    }

    @discardableResult
    static func start(
        task: String, directory: URL, account: ClaudeAccount, options: AgentStartOptions, defaults: UserDefaults = .standard
    ) throws -> String? {
        guard !ClaudeAccountStore.excludedKeys(in: defaults).contains(account.key) else { throw BackgroundAgentError.excludedAccount }
        guard let claude = executablePath ?? ClaudeCLIResolver.resolveExecutablePath() else { throw BackgroundAgentError.claudeMissing }
        guard let result = runProcessWithStatus(
            executablePath: claude,
            arguments: startArguments(task: task, options: options),
            environment: environment(configDirectory: account.directory),
            currentDirectory: directory,
            includesErrors: true,
            commandTimeout: 30
        ) else { throw BackgroundAgentError.failed("") }
        let output = String(decoding: result.stdout, as: UTF8.self)
        guard result.status == 0 else { throw failure(output: output, directory: directory) }
        return startedId(in: output)
    }

    /// Claude picks a background session's id itself and prints its first eight characters.
    static func startedId(in output: String) -> String? {
        output.firstMatch(of: /backgrounded\W+([0-9a-f]{8})\b/).map { String($0.1) }
    }

    /// Claude refuses a folder nobody has accepted yet. lazyNotch says so and never accepts it for the user.
    static func failure(output: String, directory: URL) -> BackgroundAgentError {
        if output.localizedCaseInsensitiveContains("not trusted") {
            return .notTrusted(folder: (directory.path as NSString).abbreviatingWithTildeInPath)
        }
        let line = output.split(whereSeparator: \.isNewline).last.map(String.init) ?? ""
        return .failed(String(line.trimmingCharacters(in: .whitespaces).prefix(160)))
    }

    static func configDir(_ directory: URL) -> String? {
        HerdrService.configDirEnvironment(for: directory, home: FileManager.default.homeDirectoryForCurrentUser)
    }

    private static func environment(configDirectory: URL) -> [String: String] {
        let home = FileManager.default.homeDirectoryForCurrentUser
        var extra = ["PATH": "/opt/homebrew/bin:/usr/local/bin:\(home.path)/.local/bin:/usr/bin:/bin:/usr/sbin:/sbin"]
        extra["CLAUDE_CONFIG_DIR"] = HerdrService.configDirEnvironment(for: configDirectory, home: home)
        return TerminalBackends.cleanEnvironment(extra: extra)
    }

    // MARK: Open in a terminal

    /// The id `claude attach` takes: the first eight characters of the session's own id.
    static func attachId(forSession sessionId: String) -> String? {
        let id = String(sessionId.prefix(8)).lowercased()
        return id.wholeMatch(of: /[0-9a-f]{8}/) == nil ? nil : id
    }

    /// The sessions of a profile that are open now, in a terminal or without one. Empty when Claude can't say.
    static func openSessions(configDirectory: URL) -> [OpenSession] {
        guard let claude = executablePath, let result = runProcessWithStatus(
            executablePath: claude, arguments: ["agents", "--json", "--all"], environment: environment(configDirectory: configDirectory), commandTimeout: 5
        ), result.status == 0 else { return [] }
        return openSessions(in: result.stdout)
    }

    /// A finished background session stays in Claude's list without a process, and can be resumed.
    static func openSessions(in json: Data) -> [OpenSession] {
        let rows = (try? JSONSerialization.jsonObject(with: json)) as? [[String: Any]] ?? []
        return rows.compactMap { row in
            guard let id = row["sessionId"] as? String, let pid = row["pid"] as? Int32, pid > 1 else { return nil }
            return OpenSession(id: id, pid: pid, isBackground: row["kind"] as? String == "background", isIdle: row["status"] as? String == "idle")
        }
    }

    struct OpenSession: Equatable, Sendable {
        let id: String
        let pid: Int32
        let isBackground: Bool
        /// Claude's own word. It says busy while a command it left running still runs, and waiting while it asks you something.
        let isIdle: Bool
    }

    /// Ends a session as closing it would; Claude keeps the conversation.
    static func end(_ session: OpenSession, configDirectory: URL) {
        if session.isBackground, let claude = executablePath, let id = attachId(forSession: session.id) {
            _ = runProcessWithStatus(executablePath: claude, arguments: ["stop", id], environment: environment(configDirectory: configDirectory), commandTimeout: 10)
        } else if !session.isBackground {
            kill(session.pid, SIGTERM)
        }
    }

    /// A script Terminal runs once: it removes itself, then runs `claude` with `arguments`.
    static func terminalScript(claudePath: String, arguments: [String], directory: String, configDir: String?) -> String {
        var lines = ["#!/bin/zsh", #"/bin/rm -f -- "$0""#, "cd \(HookFile.shellQuote(directory))"]
        if let configDir { lines.append("export CLAUDE_CONFIG_DIR=\(HookFile.shellQuote(configDir))") }
        lines.append("exec " + ([claudePath] + arguments).map(HookFile.shellQuote).joined(separator: " "))
        return lines.joined(separator: "\n") + "\n"
    }

    /// Opens a background session in the Mac's own terminal app. A `.command` file needs no Automation permission.
    @MainActor static func openInTerminal(_ session: SessionData) -> Bool {
        guard let id = attachId(forSession: session.rawSessionId) else { return false }
        return openInTerminal(arguments: ["attach", id], directory: session.cwd, configDir: session.claudeConfigDir)
    }

    @MainActor static func openInTerminal(arguments: [String], directory: String, configDir: String?) -> Bool {
        guard let claude = executablePath else { return false }
        let script = terminalScript(claudePath: claude, arguments: arguments, directory: directory, configDir: configDir)
        let file = FileManager.default.temporaryDirectory.appendingPathComponent("lazyNotch-\(UUID().uuidString).command")
        guard FileManager.default.createFile(
            atPath: file.path, contents: Data(script.utf8), attributes: [.posixPermissions: 0o700]
        ) else { return false }
        return NSWorkspace.shared.open(file)
    }
}
