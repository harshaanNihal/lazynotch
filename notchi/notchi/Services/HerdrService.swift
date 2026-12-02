import Foundation
import Observation

/// An agent running in a Herdr pane, as `herdr agent list` reports it.
struct HerdrAgent: Identifiable, Equatable, Sendable {
    let paneId: String
    let kind: String
    let status: String
    let cwd: String

    var id: String { paneId }
    var title: String { "\((cwd as NSString).lastPathComponent) · \(kind)" }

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
            return HerdrAgent(
                paneId: paneId,
                kind: kind,
                status: agent["agent_status"] as? String ?? "unknown",
                cwd: agent["cwd"] as? String ?? ""
            )
        }
    }
}

/// Talks to the Herdr terminal multiplexer when it's installed; every call is a no-op otherwise.
@MainActor
@Observable
final class HerdrService {
    static let shared = HerdrService()

    /// Agents with no NotchDeck hooks of their own (Antigravity, Gemini, ...), so the flock can show them too.
    private(set) var unhookedAgents: [HerdrAgent] = []

    /// Agent kinds NotchDeck already tracks through hooks.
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
                self?.unhookedAgents = agents.filter { !Self.hookedKinds.contains($0.kind) }
                try? await Task.sleep(for: .seconds(5))
            }
        }
    }

    nonisolated private static func run(_ arguments: [String]) -> Data? {
        guard let executablePath else { return nil }
        // Herdr finds its server from HOME; a GUI app's environment carries nothing else it needs.
        let environment = ["HOME": FileManager.default.homeDirectoryForCurrentUser.path, "PATH": "/usr/bin:/bin"]
        return runProcessWithTimeout(
            executablePath: executablePath,
            arguments: arguments,
            environment: environment,
            commandTimeout: 3
        )
    }
}

import SwiftUI

/// A one-line box that types a message into the agent's Herdr pane and submits it.
struct AgentReplyField: View {
    let paneId: String
    @State private var text = ""

    var body: some View {
        HStack(spacing: 6) {
            TextField(String(localized: "Reply to this agent…"), text: $text)
                .textFieldStyle(.plain)
                .panelFont(size: 12)
                .foregroundColor(TerminalColors.primaryText)
                .onSubmit(send)
            Button(action: send) {
                Image(systemName: "arrow.up")
                    .panelFont(size: 11, weight: .bold)
                    .foregroundColor(NightPalette.ground)
                    .frame(width: 20, height: 20)
                    .background(Circle().fill(text.isEmpty ? NightPalette.slate : NightPalette.glow))
            }
            .buttonStyle(.plain)
            .disabled(text.isEmpty)
            .accessibilityLabel(String(localized: "Send to agent"))
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(NightPalette.well))
    }

    private func send() {
        HerdrService.shared.prompt(paneId: paneId, text: text)
        text = ""
    }
}
