import Foundation

/// Antigravity is a provider for usage, cost and display only: it has no hooks, so nothing is installed
/// and no envelope is ever normalised. Its numbers come from the statusline relay's samples.
struct AntigravityIntegration: ProviderIntegration {
    nonisolated let provider: AgentProvider = .antigravity
    nonisolated init() {}

    nonisolated var displayName: String { "Antigravity" }
    nonisolated var spinnerVerb: String { "Thinking" }
    nonisolated var transcriptFormat: TranscriptFormat? { nil }
    @MainActor var usage: (any ProviderUsage)? { AntigravityUsageStore.shared }
    nonisolated var capabilities: ProviderCapabilities { ProviderCapabilities(hooks: false) }

    nonisolated func installIfNeeded() -> Bool { false }
    nonisolated func uninstall() {}
    nonisolated func isProviderAvailable() -> Bool { false }
    nonisolated func isInstalled() -> Bool { false }
    nonisolated var hookScriptURL: URL? { nil }
    nonisolated func configureForLaunch() {}
    nonisolated func normalize(_ envelope: AgentHookEnvelope) -> AgentObservation? { nil }
}
