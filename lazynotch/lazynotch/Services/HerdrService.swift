import Foundation
import Observation

/// An agent running in a Herdr pane, as `herdr agent list` reports it.
struct HerdrAgent: Identifiable, Equatable, Sendable {
    let paneId: String
    let kind: String
    let status: String
    let cwd: String
    var sessionId: String? = nil
    /// Herdr's own flag for the pane that has the keyboard; nil when the list doesn't say.
    var focused: Bool? = nil
    /// Herdr's `done` state (finished, nobody has looked): the same "new" mark a hooked session gets. Set by `HerdrService.resolveDone`.
    var unseen = false

    var id: String { paneId }
    var mood: PetMood {
        switch status {
        case "blocked": .needsYou
        case "working": .working
        default: .idle
        }
    }

    /// Marks `done` agents unseen until one has been focused in a terminal that is in front; `seenDone` remembers
    /// those panes, and forgets a pane once it leaves `done`. Returns the agents with `unseen` set.
    static func resolveDone(_ agents: [HerdrAgent], seenDone: inout Set<String>, terminalInFront: Bool) -> [HerdrAgent] {
        let done = agents.filter { $0.status == "done" }
        seenDone.formIntersection(done.map(\.paneId))
        for agent in done where terminalInFront && agent.focused == true { seenDone.insert(agent.paneId) }
        return agents.map { agent in
            var agent = agent
            agent.unseen = agent.status == "done" && !seenDone.contains(agent.paneId)
            return agent
        }
    }

    /// Parses `herdr agent list` JSON; anything unreadable yields no agents.
    static func parseList(_ data: Data) -> [HerdrAgent] {
        guard let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let result = root["result"] as? [String: Any],
              let agents = result["agents"] as? [[String: Any]] else { return [] }
        return agents.compactMap { agent in
            guard let paneId = agent["pane_id"] as? String, let kind = agent["agent"] as? String else { return nil }
            let sessionObj = agent["agent_session"] as? [String: Any]
            let rawSessionId = (sessionObj?["value"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)
            let sessionId = rawSessionId.flatMap { $0.isEmpty ? nil : $0 }
            return HerdrAgent(
                paneId: paneId,
                kind: kind,
                status: agent["agent_status"] as? String ?? "unknown",
                cwd: agent["cwd"] as? String ?? "",
                sessionId: sessionId,
                focused: agent["focused"] as? Bool
            )
        }
    }
}

/// Talks to the Herdr terminal multiplexer when it's installed; every call is a no-op otherwise.
@MainActor
@Observable
final class HerdrService {
    static let shared = HerdrService()

    /// Agents reported by Herdr; panes already tracked via lazyNotch hooks are excluded by `herdrPaneId`.
    private(set) var unhookedAgents: [HerdrAgent] = []

    /// Agent kinds lazyNotch tracks via hooks; shown from Herdr only when matched by a non-excluded scan session.
    /// Agents the user has to switch on stay listed: a pane may run one that was never switched on or started before it was.
    nonisolated static let hookedKinds = Set(AgentProvider.hooked.filter { !$0.capabilities.connectsOnRequest }.map(\.rawValue))

    nonisolated static let executablePath: String? = {
        let home = FileManager.default.homeDirectoryForCurrentUser.path
        return ["/opt/homebrew/bin/herdr", "/usr/local/bin/herdr", "\(home)/.local/bin/herdr", "\(home)/.cargo/bin/herdr"]
            .first { FileManager.default.isExecutableFile(atPath: $0) }
    }()

    static var isAvailable: Bool { executablePath != nil }

    private var pollTask: Task<Void, Never>?
    let backoff = PollBackoff(base: 5, cap: 60)

    /// Done panes the user has focused, so a later poll doesn't mark them unseen again.
    private var seenDone: Set<String> = []

    func focus(paneId: String) {
        seenDone.insert(paneId)
        SessionStore.shared.markSeen(herdrPaneIds: [paneId])
        Task.detached { _ = Self.run(["agent", "focus", paneId]) }
    }

    /// Sends `text` to the agent in `paneId` as if typed there and submitted.
    func prompt(paneId: String, text: String) async -> Bool {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return false }
        return await Task.detached { Self.run(["agent", "prompt", paneId, trimmed]) != nil }.value
    }

    func startPolling() {
        guard Self.isAvailable, pollTask == nil else { return }
        pollTask = Task { [weak self] in
            while !Task.isCancelled {
                var agents = await Task.detached { Self.run(["agent", "list"]).map(HerdrAgent.parseList) ?? [] }.value
                if let self {
                    let inFront = TerminalFocusDetector.isTerminalFocused()
                    agents = HerdrAgent.resolveDone(agents, seenDone: &self.seenDone, terminalInFront: inFront)
                    if inFront {
                        SessionStore.shared.markSeen(herdrPaneIds: Set(agents.filter { $0.focused == true }.map(\.paneId)))
                    }
                }
                // Observation notifies on every assignment, even an equal one.
                if self?.unhookedAgents != agents { self?.unhookedAgents = agents }
                await self?.backoff.sleep(foundSomething: self?.unhookedAgents.isEmpty == false)
            }
        }
    }

    nonisolated fileprivate static func run(_ arguments: [String], timeout: TimeInterval = 3) -> Data? {
        guard let executablePath else { return nil }
        // Herdr finds its server from HOME; a GUI app's environment carries nothing else it needs.
        let environment = ["HOME": FileManager.default.homeDirectoryForCurrentUser.path, "PATH": "/usr/bin:/bin"]
        return runProcessWithTimeout(
            executablePath: executablePath,
            arguments: arguments,
            environment: environment,
            commandTimeout: timeout
        )
    }
}

// MARK: - Dispatch

enum DispatchError: LocalizedError {
    case herdrMissing, tabNotCreated, agentDidNotStart, accountExcluded, taskNotSent

    var errorDescription: String? {
        switch self {
        case .herdrMissing: String(localized: "Herdr isn't installed.")
        case .tabNotCreated: String(localized: "Herdr couldn't open a tab there.")
        case .agentDidNotStart: String(localized: "Claude didn't start in the new tab.")
        case .accountExcluded: String(localized: "This Claude profile is excluded.")
        case .taskNotSent: String(localized: "Claude started, but the task wasn't sent. It is still in the box.")
        }
    }
}

extension HerdrService {
    /// Profiles a dispatch may run under: only ones the user switched lazyNotch on for, never one marked "Never touch".
    nonisolated static func dispatchAccounts(_ accounts: [ClaudeAccount], excludedKeys: Set<String>) -> [ClaudeAccount] {
        accounts.filter { $0.isLazyNotchEnabled && !excludedKeys.contains($0.key) }
    }

    /// The CLAUDE_CONFIG_DIR a dispatched agent gets. "Default" only means the profile lazyNotch itself
    /// launched with, which may not be ~/.claude, so every other folder is passed explicitly; ~/.claude
    /// stays unset because Claude Code keys its login to the exact variable.
    nonisolated static func configDirEnvironment(for directory: URL, home: URL) -> String? {
        let plainDefault = ClaudeAccountStore.key(for: home.appendingPathComponent(".claude", isDirectory: true))
        return ClaudeAccountStore.key(for: directory) == plainDefault ? nil : directory.path
    }

    nonisolated static func rootPaneId(fromTabCreate data: Data) -> String? {
        guard let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let result = root["result"] as? [String: Any],
              let pane = result["root_pane"] as? [String: Any] else { return nil }
        return pane["pane_id"] as? String
    }

    nonisolated static func startArguments(name: String, paneId: String, options: AgentStartOptions) -> [String] {
        let flags = options.claudeArguments
        return ["agent", "start", name, "--kind", "claude", "--pane", paneId, "--timeout", "60000"] + (flags.isEmpty ? [] : ["--"] + flags)
    }

    /// Opens a Herdr tab in `directory`, starts Claude there under `account`, and hands it `task`.
    nonisolated static func dispatch(
        task: String,
        directory: URL,
        account: ClaudeAccount,
        options: AgentStartOptions = AgentStartOptions(),
        defaults: UserDefaults = .standard,
        onStep: @Sendable (DispatchStep) -> Void = { _ in }
    ) async throws {
        guard !ClaudeAccountStore.excludedKeys(in: defaults).contains(account.key) else { throw DispatchError.accountExcluded }
        guard executablePath != nil else { throw DispatchError.herdrMissing }
        onStep(.tab)
        var create = ["tab", "create", "--cwd", directory.path, "--label", String(task.prefix(24)), "--no-focus"]
        if let configDir = configDirEnvironment(for: account.directory, home: FileManager.default.homeDirectoryForCurrentUser) {
            create += ["--env", "CLAUDE_CONFIG_DIR=\(configDir)"]
        }
        guard let paneId = run(create, timeout: 5).flatMap(rootPaneId(fromTabCreate:)) else {
            throw DispatchError.tabNotCreated
        }
        onStep(.claude)
        let name = "notchdeck-\(Int(Date().timeIntervalSince1970))"
        guard run(startArguments(name: name, paneId: paneId, options: options), timeout: 65) != nil else {
            throw DispatchError.agentDidNotStart
        }
        guard options.resume == nil else { return }
        onStep(.task)
        guard run(["agent", "prompt", paneId, options.prompt(for: task)], timeout: 10) != nil else { throw DispatchError.taskNotSent }
    }
}
