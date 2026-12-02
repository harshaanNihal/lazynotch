import Foundation

nonisolated struct ProviderCapabilities: Sendable {
    let supportsPermissionPrompts: Bool
    let supportsUsageResumeTriggers: Bool
    let supportsDerivedTranscriptFallback: Bool
}

nonisolated enum AgentProvider: String, Codable, CaseIterable, Hashable, Sendable {
    case claude
    case codex
    case devin

    var displayName: String {
        switch self {
        case .claude:
            "Claude"
        case .codex:
            "Codex"
        case .devin:
            "Devin"
        }
    }

    var capabilities: ProviderCapabilities {
        switch self {
        case .claude:
            ProviderCapabilities(
                supportsPermissionPrompts: true,
                supportsUsageResumeTriggers: true,
                supportsDerivedTranscriptFallback: true
            )
        case .codex:
            ProviderCapabilities(
                supportsPermissionPrompts: true,
                supportsUsageResumeTriggers: false,
                supportsDerivedTranscriptFallback: false
            )
        case .devin:
            ProviderCapabilities(
                supportsPermissionPrompts: false,
                supportsUsageResumeTriggers: false,
                supportsDerivedTranscriptFallback: false
            )
        }
    }
}
