import Foundation

/// Setup's connection test: hands an installed hook script the same stdin an agent would, so the event
/// travels script → socket → app. It sends SessionStart, which for an unknown session leaves no card in Fleet.
nonisolated enum SetupHookTest {
    static let timeoutSeconds = 5
    static let sessionIdPrefix = "notchdeck-setup-test-"

    enum Outcome: Equatable {
        case received(AgentProvider)
        case couldNotRun(AgentProvider)
        case noEvent(AgentProvider, reason: String?)
        /// Only Codex is connected, and Codex runs hooks only after its own /hooks approval.
        case codexOnly
    }

    /// Codex is never tested here: running its script directly would skip the /hooks approval it still needs.
    /// OpenCode's plugin runs inside OpenCode, so there is no script to run.
    static func provider(toTest connected: [AgentProvider]) -> AgentProvider? {
        connected.first { $0 != .codex && $0 != .opencode }
    }

    static func scriptURL(for provider: AgentProvider) -> URL? {
        switch provider {
        case .claude: HookInstaller.sharedHookScriptURL()
        case .devin: DevinHookInstaller.hookScriptURL
        case .cursor: CursorHookInstaller.scriptURL()
        case .gemini, .copilot: CLIHookInstaller(provider)?.scriptURL
        case .opencode: nil
        case .antigravity: nil
        case .codex: nil
        }
    }

    static func isTestSession(_ rawSessionId: String) -> Bool {
        rawSessionId.hasPrefix(sessionIdPrefix)
    }

    static func payload(sessionId: String, cwd: String, provider: AgentProvider) -> Data {
        let object: [String: Any] = provider == .cursor
            ? ["hook_event_name": "sessionStart", "conversation_id": sessionId, "session_id": sessionId,
               "cursor_version": "lazyNotch-test", "workspace_roots": [cwd]]
            : ["hook_event_name": "SessionStart", "session_id": sessionId, "cwd": cwd]
        return (try? JSONSerialization.data(withJSONObject: object)) ?? Data()
    }

    /// Starts the script with the payload on stdin; false when it can't start. Every other failure in the
    /// script exits 0 silently, so only the event's arrival counts as success.
    static func fire(script: URL, payload: Data, provider: AgentProvider? = nil) -> Bool {
        let process = Process()
        process.executableURL = script
        // Gemini CLI and Copilot CLI share a script, which is told whose event it carries.
        if provider == .gemini || provider == .copilot { process.arguments = [provider!.rawValue, "SessionStart"] }
        let stdin = Pipe()
        process.standardInput = stdin
        process.standardOutput = FileHandle.nullDevice
        process.standardError = FileHandle.nullDevice
        do {
            try process.run()
        } catch {
            return false
        }
        // The script may exit before reading stdin; a write to a closed pipe must not raise.
        try? stdin.fileHandleForWriting.write(contentsOf: payload)
        try? stdin.fileHandleForWriting.close()
        DispatchQueue.global(qos: .utility).async { process.waitUntilExit() }
        return true
    }

    static func message(for outcome: Outcome) -> String {
        switch outcome {
        case .received(let provider):
            String(localized: "Event received: \(provider.displayName)’s hook reached lazyNotch.")
        case .couldNotRun(let provider):
            String(localized: "Couldn’t run \(provider.displayName)’s hook script. Reconnect it in Settings › Providers.")
        case .noEvent(let provider, let reason?):
            String(localized: "No event from \(provider.displayName) within \(timeoutSeconds) seconds: \(reason)")
        case .noEvent(let provider, nil):
            String(localized: "No event from \(provider.displayName) within \(timeoutSeconds) seconds. Check Settings › Providers.")
        case .codexOnly:
            String(localized: "Codex can’t be tested from here. Approve its hooks in /hooks and its creature wakes on the first real event.")
        }
    }
}
