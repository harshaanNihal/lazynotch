import AppKit

nonisolated enum BackgroundAgentError: LocalizedError, Equatable {
    case claudeMissing, excludedAccount, notTrusted(folder: String), failed(String)

    var errorDescription: String? {
        switch self {
        case .claudeMissing: String(localized: "Claude CLI wasn't found.")
        case .excludedAccount: String(localized: "This Claude profile is excluded.")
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

    static func start(
        task: String, directory: URL, account: ClaudeAccount, options: AgentStartOptions, defaults: UserDefaults = .standard
    ) throws {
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
        guard result.status == 0 else {
            throw failure(output: String(decoding: result.stdout, as: UTF8.self), directory: directory)
        }
    }

    /// Claude refuses a folder nobody has accepted yet. lazyNotch says so and never accepts it for the user.
    static func failure(output: String, directory: URL) -> BackgroundAgentError {
        if output.localizedCaseInsensitiveContains("not trusted") {
            return .notTrusted(folder: (directory.path as NSString).abbreviatingWithTildeInPath)
        }
        let line = output.split(whereSeparator: \.isNewline).last.map(String.init) ?? ""
        return .failed(String(line.trimmingCharacters(in: .whitespaces).prefix(160)))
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

    /// A script Terminal runs once: it removes itself, then shows the session.
    static func attachScript(claudePath: String, id: String, directory: String, configDir: String?) -> String {
        var lines = ["#!/bin/zsh", #"/bin/rm -f -- "$0""#, "cd \(HookFile.shellQuote(directory))"]
        if let configDir { lines.append("export CLAUDE_CONFIG_DIR=\(HookFile.shellQuote(configDir))") }
        lines.append("exec \(HookFile.shellQuote(claudePath)) attach \(id)")
        return lines.joined(separator: "\n") + "\n"
    }

    /// Opens a background session in the Mac's own terminal app. A `.command` file needs no Automation permission.
    @MainActor static func openInTerminal(_ session: SessionData) -> Bool {
        guard let id = attachId(forSession: session.rawSessionId), let claude = executablePath else { return false }
        let script = attachScript(claudePath: claude, id: id, directory: session.cwd, configDir: session.claudeConfigDir)
        let file = FileManager.default.temporaryDirectory.appendingPathComponent("lazyNotch-\(id).command")
        guard FileManager.default.createFile(
            atPath: file.path, contents: Data(script.utf8), attributes: [.posixPermissions: 0o700]
        ) else { return false }
        return NSWorkspace.shared.open(file)
    }
}
