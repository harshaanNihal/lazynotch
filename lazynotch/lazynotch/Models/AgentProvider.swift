import Foundation

nonisolated enum AgentProvider: String, Codable, CaseIterable, Hashable, Sendable {
    case claude
    case codex
    case devin
    case cursor
    case opencode
    case gemini
    case copilot
    /// No hooks: usage and token counts come from the statusline relay's samples.
    case antigravity

    /// The one switch from a provider to its behaviour. Adding a provider is one case, one arm and one file.
    var integration: any ProviderIntegration {
        switch self {
        case .claude: ClaudeIntegration()
        case .codex: CodexIntegration()
        case .devin: DevinIntegration()
        case .cursor: CursorIntegration()
        case .opencode, .gemini, .copilot: CLIAgentIntegration(self)
        case .antigravity: AntigravityIntegration()
        }
    }

    /// Providers whose agents report through hooks. Setup, hook health and the hook install loops use this, never `allCases`.
    static let hooked = allCases.filter { $0.capabilities.hooks }

    /// Agents nothing is written for until the user switches them on.
    static let optIn = hooked.filter { $0.capabilities.connectsOnRequest }

    /// Antigravity has no dollar cost, only plan quota, so its charts and stats count tokens.
    var isTokenBased: Bool { self == .antigravity }

    var displayName: String { integration.displayName }
    var capabilities: ProviderCapabilities { integration.capabilities }
}
