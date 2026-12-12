import Foundation

nonisolated enum AgentProvider: String, Codable, CaseIterable, Hashable, Sendable {
    case claude
    case codex
    case devin

    /// The one switch from a provider to its behaviour. Adding a provider is one case, one arm and one file.
    var integration: any ProviderIntegration {
        switch self {
        case .claude: ClaudeIntegration()
        case .codex: CodexIntegration()
        case .devin: DevinIntegration()
        }
    }

    var displayName: String { integration.displayName }
    var capabilities: ProviderCapabilities { integration.capabilities }
}
