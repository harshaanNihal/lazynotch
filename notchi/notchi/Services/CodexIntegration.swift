import Foundation

struct CodexIntegration: ProviderIntegration {
    nonisolated let provider: AgentProvider = .codex
    nonisolated init() {}

    nonisolated var displayName: String { "Codex" }
    nonisolated var spinnerVerb: String { "Codexing" }
    nonisolated var transcriptFormat: TranscriptFormat? { .codexRollout }
    @MainActor var usage: (any ProviderUsage)? { CodexUsageService.shared }
    nonisolated var liveQuotaDisclosure: LocalizedStringResource? {
        "Live Codex quota reads your Codex login (~/.codex/auth.json) and asks ChatGPT's usage endpoint (chatgpt.com). Use at your own risk. Cost and token totals from local logs work without this."
    }
    nonisolated var capabilities: ProviderCapabilities {
        ProviderCapabilities(
            permissionModeFromTranscript: true,
            threadMetadata: true,
            marksTranscriptOnSessionStart: true,
            waitsFromTranscript: true
        )
    }

    /// A Codex session is only watched for exit when it has a process and the app can tell it is alive:
    /// a CLI session, or a desktop one whose host app is known.
    nonisolated func monitoredProcessId(_ lifecycle: SessionLifecycle, hostBundleId: String?) -> Int? {
        guard lifecycle.runtime.processId != nil,
              lifecycle.runtime.codexOrigin == .cli || hostBundleId != nil else { return nil }
        return lifecycle.runtime.processId
    }

    nonisolated func appURL(rawSessionId: String, _ lifecycle: SessionLifecycle) -> URL? {
        guard lifecycle.runtime.codexOrigin == .desktop else { return nil }
        return TerminalJumpService.codexDesktopThreadURL(threadId: rawSessionId)
    }

    // WHY: Adapter normalization can happen from multiple queues, and the
    // struct itself has no identity we can synchronize on. Track transcript-backed
    // Codex sessions behind a static lock instead.
    private static let transcriptBackedSessionLock = NSLock()
    private nonisolated(unsafe) static var transcriptBackedSessionIDs: Set<String> = []

    @discardableResult
    nonisolated func installIfNeeded() -> Bool {
        CodexHookInstaller.installIfNeeded()
    }

    nonisolated func uninstall() {
        CodexHookInstaller.uninstall()
    }

    nonisolated func isProviderAvailable() -> Bool {
        CodexHookInstaller.codexDirectoryExists()
    }

    nonisolated var hookScriptURL: URL? { CodexHookInstaller.hookScriptURL }

    nonisolated func isInstalled() -> Bool {
        CodexHookInstaller.isInstalled()
    }

    nonisolated func configureForLaunch() {}

    nonisolated func normalize(_ envelope: AgentHookEnvelope) -> AgentObservation? {
        guard let event = NormalizedAgentEvent.codexEvent(named: envelope.event) else {
            return nil
        }

        if Self.shouldIgnoreUntrackableSessionEvent(envelope, event: event) {
            return nil
        }

        let prompt = PromptRecord(UserPromptContentParser.parse(
            envelope.userPrompt,
            reportedHasAttachments: envelope.hasAttachments == true,
            supportsFilesPreamble: true
        ))

        return .fromHook(
            envelope,
            event: event,
            context: ObservedContext(
                cwd: envelope.cwd,
                transcriptPath: envelope.transcriptPath,
                reportedTranscriptPath: envelope.transcriptPath,
                isInteractive: envelope.interactive ?? true,
                processId: envelope.codexProcessId,
                codexOrigin: envelope.codexOrigin,
                herdrPaneId: envelope.herdrPaneId,
                terminal: envelope.terminal,
                permissionMode: envelope.permissionMode
            ),
            tool: envelope.tool,
            prompt: prompt
        )
    }

    private nonisolated static func shouldIgnoreUntrackableSessionEvent(
        _ envelope: AgentHookEnvelope,
        event: NormalizedAgentEvent
    ) -> Bool {
        transcriptBackedSessionLock.lock()
        defer { transcriptBackedSessionLock.unlock() }

        if hasTranscriptPath(envelope) {
            if event == .stop || event == .sessionEnded {
                transcriptBackedSessionIDs.remove(envelope.sessionId)
            } else {
                transcriptBackedSessionIDs.insert(envelope.sessionId)
            }
            return false
        }

        if transcriptBackedSessionIDs.contains(envelope.sessionId) {
            if event == .stop || event == .sessionEnded {
                transcriptBackedSessionIDs.remove(envelope.sessionId)
            }
            return false
        }

        return true
    }

    private nonisolated static func hasTranscriptPath(_ envelope: AgentHookEnvelope) -> Bool {
        !(envelope.transcriptPath?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ?? true)
    }

    nonisolated static func resetTranscriptBackedSessionTrackingForTests() {
        transcriptBackedSessionLock.lock()
        defer { transcriptBackedSessionLock.unlock() }
        transcriptBackedSessionIDs.removeAll()
    }
}
