import Foundation

nonisolated enum AgentHookInstallStatus: Equatable, Sendable {
    case installed
    case notInstalled
    case providerUnavailable
    case failed
    case disabled
}

/// What a provider can do and which provider-specific handling it opts into. Defaults are "no".
nonisolated struct ProviderCapabilities: Sendable, Equatable {
    /// Agents report through installed hooks. False for Antigravity, which has no hooks to install.
    var hooks = true
    /// Permission requests can be answered from the notch (Claude: the hook waits for the answer).
    var permissionPrompts = false
    var usageResumeTriggers = false          // Claude
    var derivedTranscriptFallback = false    // Claude
    var backfillsPrompt = false              // Claude: reads the last prompt from the transcript
    var namesSessionsByProcess = false       // Claude: session name read from the agent process
    var accounts = false                     // Claude: config directory, account note and exclusion
    var permissionModeFromTranscript = false // Codex
    var threadMetadata = false               // Codex: sqlite thread row (title, archived, compaction signal)
    var marksTranscriptOnSessionStart = false // Codex
    var refreshesUsageOnTurnEnd = false      // Devin
    /// Some waits are seen without a hook: Codex's escalation requests in its transcript (`ConversationParser`).
    var waitsFromTranscript = false          // Codex
    /// Its waits arrive as events, to read here and answer in the agent.
    var reportsWaits = false                 // Gemini CLI, Copilot CLI (its questions)
    /// The agent shows no prompt of its own while its hook waits, so the wait is short and Open terminal ends it.
    var holdsAgentPrompt = false             // Copilot CLI
    /// Nothing is written to the agent's config until the user switches it on. Others start on.
    var connectsOnRequest = false            // Cursor, OpenCode, Gemini CLI, Copilot CLI

    /// One honest line on what the notch can do for this provider, shown under its row.
    var capabilityLine: String {
        if permissionPrompts, reportsWaits { return String(localized: "Approve here. Questions are answered in the terminal") }
        if permissionPrompts { return String(localized: "Approve and answer here") }
        if !hooks { return String(localized: "Usage only") }
        if waitsFromTranscript { return String(localized: "Activity and some waits. Answer in Codex") }
        if reportsWaits { return String(localized: "Activity and waits. Answer in the terminal") }
        return String(localized: "Activity only. Waits are not seen")
    }
}

nonisolated protocol ProviderIntegration: Sendable {
    nonisolated var provider: AgentProvider { get }
    nonisolated var capabilities: ProviderCapabilities { get }
    nonisolated var displayName: String { get }
    nonisolated var spinnerVerb: String { get }
    /// How this provider's transcript is parsed; nil when it has none.
    nonisolated var transcriptFormat: TranscriptFormat? { get }

    @discardableResult
    nonisolated func installIfNeeded() -> Bool

    nonisolated func uninstall()

    /// Returns whether the provider runtime itself is available on this machine,
    /// regardless of whether lazyNotch has installed hooks for it yet.
    nonisolated func isProviderAvailable() -> Bool
    nonisolated func isInstalled() -> Bool
    /// The script this provider's hook config runs; its executable bit is part of hook health.
    nonisolated var hookScriptURL: URL? { get }
    nonisolated func configureForLaunch()
    nonisolated func normalize(_ envelope: AgentHookEnvelope) -> AgentObservation?
    /// The agent process whose exit ends the session, when lazynotch knows it.
    nonisolated func monitoredProcessId(_ lifecycle: SessionLifecycle, hostBundleId: String?) -> Int?
    /// The provider's own app deep link to a session, when it has one.
    nonisolated func appURL(rawSessionId: String, _ lifecycle: SessionLifecycle) -> URL?
    /// The provider's usage, shared by the ring, the bar and the usage page; nil when it has none.
    @MainActor var usage: (any ProviderUsage)? { get }
    /// What to tell the user before turning on live quota, for providers whose quota needs a login read.
    nonisolated var liveQuotaDisclosure: LocalizedStringResource? { get }
}

nonisolated extension ProviderIntegration {
    func monitoredProcessId(_ lifecycle: SessionLifecycle, hostBundleId: String?) -> Int? {
        lifecycle.runtime.processId
    }

    func appURL(rawSessionId: String, _ lifecycle: SessionLifecycle) -> URL? { nil }

    @MainActor var usage: (any ProviderUsage)? { nil }
    var liveQuotaDisclosure: LocalizedStringResource? { nil }

    func installStatus() -> AgentHookInstallStatus {
        guard isProviderAvailable() else {
            return .providerUnavailable
        }
        return isInstalled() ? .installed : .notInstalled
    }

    @discardableResult
    func installIfNeededStatus() -> AgentHookInstallStatus {
        guard isProviderAvailable() else {
            return .providerUnavailable
        }
        guard installIfNeeded(), isInstalled() else {
            return .failed
        }
        return .installed
    }
}
