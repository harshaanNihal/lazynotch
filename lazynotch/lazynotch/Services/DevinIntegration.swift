import Foundation

struct DevinIntegration: ProviderIntegration {
    nonisolated let provider: AgentProvider = .devin
    nonisolated init() {}

    nonisolated var displayName: String { "Devin" }
    nonisolated var spinnerVerb: String { "Devining" }
    nonisolated var transcriptFormat: TranscriptFormat? { nil }
    @MainActor var usage: (any ProviderUsage)? { DevinUsageService.shared }
    nonisolated var capabilities: ProviderCapabilities {
        ProviderCapabilities(
            refreshesUsageOnTurnEnd: true
        )
    }

    nonisolated private static let lazyNotchToolNamesByDevinToolName = [
        "exec": "Bash",
        "read": "Read",
        "write": "Write",
        "edit": "Edit",
        "apply_patch": "Edit",
        "grep": "Grep",
        "glob": "Glob",
        "run_subagent": "Task",
        "webfetch": "WebFetch",
        "todo_write": "TodoWrite",
    ]

    @discardableResult
    nonisolated func installIfNeeded() -> Bool {
        DevinHookInstaller.installIfNeeded()
    }

    nonisolated func uninstall() {
        DevinHookInstaller.uninstall()
    }

    nonisolated func isProviderAvailable() -> Bool {
        DevinHookInstaller.devinDirectoryExists()
    }

    nonisolated var hookScriptURL: URL? { DevinHookInstaller.hookScriptURL }

    /// Only Devin's Mac app opens a cloud session; a local one is raised through its terminal.
    nonisolated func appURL(rawSessionId: String, _ lifecycle: SessionLifecycle) -> URL? {
        guard lifecycle.runtime.devinCloud != nil,
              let encoded = rawSessionId.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed.subtracting(["/"])) else {
            return nil
        }
        return URL(string: "devin://session/\(encoded)")
    }

    nonisolated func isInstalled() -> Bool {
        DevinHookInstaller.isInstalled()
    }

    nonisolated func configureForLaunch() {}

    nonisolated func normalize(_ envelope: AgentHookEnvelope) -> AgentObservation? {
        guard let event = NormalizedAgentEvent.devinEvent(named: envelope.event) else {
            return nil
        }

        let prompt = PromptRecord(UserPromptContentParser.parse(
            envelope.userPrompt,
            reportedHasAttachments: envelope.hasAttachments == true
        ))

        return .fromHook(
            envelope,
            event: event,
            context: ObservedContext(
                cwd: envelope.cwd,
                transcriptPath: nil,
                reportedTranscriptPath: nil,
                isInteractive: envelope.interactive,
                processId: envelope.devinProcessId,
                herdrPaneId: envelope.herdrPaneId,
                terminal: envelope.terminal
            ),
            tool: envelope.tool.map { Self.lazyNotchToolNamesByDevinToolName[$0] ?? $0 },
            prompt: prompt,
            lastAssistantMessage: envelope.lastAssistantMessage
        )
    }
}
