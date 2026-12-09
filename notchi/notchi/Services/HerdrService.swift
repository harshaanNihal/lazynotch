import Foundation
import Observation

/// An agent running in a Herdr pane, as `herdr agent list` reports it.
struct HerdrAgent: Identifiable, Equatable, Sendable {
    let paneId: String
    let kind: String
    let status: String
    let cwd: String
    var sessionId: String? = nil

    var id: String { paneId }
    var mood: PetMood {
        switch status {
        case "blocked": .needsYou
        case "working": .working
        default: .idle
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
                sessionId: sessionId
            )
        }
    }
}

/// Talks to the Herdr terminal multiplexer when it's installed; every call is a no-op otherwise.
@MainActor
@Observable
final class HerdrService {
    static let shared = HerdrService()

    /// Agents reported by Herdr; panes already tracked via NotchDeck hooks are excluded by `herdrPaneId`.
    private(set) var unhookedAgents: [HerdrAgent] = []

    /// Agent kinds NotchDeck tracks via hooks; shown from Herdr only when matched by a non-excluded scan session.
    nonisolated static let hookedKinds: Set<String> = ["claude", "codex", "devin"]

    nonisolated static let executablePath: String? = {
        let home = FileManager.default.homeDirectoryForCurrentUser.path
        return ["/opt/homebrew/bin/herdr", "/usr/local/bin/herdr", "\(home)/.local/bin/herdr", "\(home)/.cargo/bin/herdr"]
            .first { FileManager.default.isExecutableFile(atPath: $0) }
    }()

    static var isAvailable: Bool { executablePath != nil }

    private var pollTask: Task<Void, Never>?

    func focus(paneId: String) {
        Task.detached { _ = Self.run(["agent", "focus", paneId]) }
    }

    /// Sends `text` to the agent in `paneId` as if typed there and submitted.
    func prompt(paneId: String, text: String) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        Task.detached { _ = Self.run(["agent", "prompt", paneId, trimmed]) }
    }

    func startPolling() {
        guard Self.isAvailable, pollTask == nil else { return }
        pollTask = Task { [weak self] in
            while !Task.isCancelled {
                let agents = await Task.detached { Self.run(["agent", "list"]).map(HerdrAgent.parseList) ?? [] }.value
                self?.unhookedAgents = agents
                try? await Task.sleep(for: .seconds(5))
            }
        }
    }

    nonisolated private static func run(_ arguments: [String]) -> Data? {
        run(arguments, timeout: 3)
    }

    nonisolated fileprivate static func run(_ arguments: [String], timeout: TimeInterval) -> Data? {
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

import SwiftUI

/// A one-line box that types a message into the agent's terminal pane and submits it.
struct AgentReplyField: View {
    let target: TerminalTarget
    @State private var text = ""
    @FocusState private var isFocused: Bool

    var body: some View {
        HStack(spacing: 6) {
            TextField("", text: $text, prompt: Text(String(localized: "Reply to this agent…")).foregroundColor(TerminalColors.dimmedText))
                .textFieldStyle(.plain)
                .panelFont(size: 12)
                .foregroundColor(TerminalColors.primaryText)
                .focused($isFocused)
                .onSubmit(send)
            Button(action: send) {
                Image(systemName: "arrow.up")
                    .panelFont(size: 11, weight: .bold)
                    .foregroundColor(ThemeStore.shared.resolved.palette.onAccent)
                    .frame(width: 20, height: 20)
                    .background(Circle().fill(text.isEmpty ? NightPalette.slate : NightPalette.glow))
            }
            .buttonStyle(.plain)
            .disabled(text.isEmpty)
            .accessibilityLabel(String(localized: "Send to agent"))
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(RoundedRectangle(cornerRadius: themedRadius(8), style: .continuous).fill(NightPalette.well))
        .onReceive(NotificationCenter.default.publisher(for: .notchDeckFocusReplyField)) { _ in
            isFocused = true
        }
    }

    private func send() {
        TerminalBackends.reply(to: target, text: text)
        text = ""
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
    /// Profiles a dispatch may run under: only ones the user switched NotchDeck on for, never one marked "Never touch".
    nonisolated static func dispatchAccounts(_ accounts: [ClaudeAccount], excludedKeys: Set<String>) -> [ClaudeAccount] {
        accounts.filter { $0.isNotchiEnabled && !excludedKeys.contains($0.key) }
    }

    /// The CLAUDE_CONFIG_DIR a dispatched agent gets. "Default" only means the profile NotchDeck itself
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

    /// Opens a Herdr tab in `directory`, starts Claude there under `account`, and hands it `task`.
    nonisolated static func dispatch(
        task: String,
        directory: URL,
        account: ClaudeAccount,
        onStep: @Sendable (DispatchStep) -> Void = { _ in }
    ) async throws {
        guard executablePath != nil else { throw DispatchError.herdrMissing }
        guard !excludedKeys().contains(account.key) else { throw DispatchError.accountExcluded }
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
        guard run(["agent", "start", name, "--kind", "claude", "--pane", paneId, "--timeout", "60000"], timeout: 65) != nil else {
            throw DispatchError.agentDidNotStart
        }
        onStep(.task)
        guard run(["agent", "prompt", paneId, task], timeout: 10) != nil else { throw DispatchError.taskNotSent }
    }

    nonisolated private static func excludedKeys() -> Set<String> {
        ClaudeAccountStore.excludedKeys()
    }
}
