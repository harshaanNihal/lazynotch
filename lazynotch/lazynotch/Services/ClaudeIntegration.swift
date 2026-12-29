import Foundation

struct ClaudeIntegration: ProviderIntegration {
    nonisolated let provider: AgentProvider = .claude
    nonisolated init() {}

    nonisolated var displayName: String { "Claude" }
    nonisolated var spinnerVerb: String { "Clauding" }
    nonisolated var transcriptFormat: TranscriptFormat? { .claudeJSONL }
    @MainActor var usage: (any ProviderUsage)? { ClaudeUsageServices.shared }
    nonisolated var liveQuotaDisclosure: LocalizedStringResource? {
        "Live quota reads your Claude Code login from the Keychain and asks Anthropic's usage endpoint. Anthropic restricts third-party use of subscription logins; use at your own risk. Cost and token totals from local logs work without this."
    }
    nonisolated var capabilities: ProviderCapabilities {
        ProviderCapabilities(
            permissionPrompts: true,
            usageResumeTriggers: true,
            derivedTranscriptFallback: true,
            backfillsPrompt: true,
            namesSessionsByProcess: true,
            accounts: true
        )
    }

    @discardableResult
    nonisolated func installIfNeeded() -> Bool {
        HookInstaller.installIfNeeded()
    }

    nonisolated func uninstall() {
        HookInstaller.uninstall()
    }

    nonisolated func isProviderAvailable() -> Bool {
        HookInstaller.isClaudeAvailable()
    }

    nonisolated var hookScriptURL: URL? { HookInstaller.sharedHookScriptURL() }

    nonisolated func isInstalled() -> Bool {
        HookInstaller.isInstalled()
    }

    nonisolated func configureForLaunch() {
        if CaptureMode.isOn { return }  // resolving the config folder can spawn the claude CLI and read the owner's setup
        let claudeConfig = ClaudeConfigDirectoryResolver.resolve()
        ConversationParser.configureClaudeProjectsRootPath(using: claudeConfig)
    }

    nonisolated func normalize(_ envelope: AgentHookEnvelope) -> AgentObservation? {
        guard let event = NormalizedAgentEvent.claudeEvent(named: envelope.event) else {
            return nil
        }
        var prompt = PromptRecord(UserPromptContentParser.parse(
            envelope.userPrompt,
            reportedHasAttachments: envelope.hasAttachments == true
        ))
        // Claude Code wraps pasted text in <pasted_content id="…"> tags; T3 Code may lead with its stop note.
        prompt.text = prompt.text.map(SessionData.strippingT3StopNote).map(SessionData.strippingPastedContentTags)

        return .fromHook(
            envelope,
            event: event,
            context: ObservedContext(
                cwd: envelope.cwd,
                transcriptPath: envelope.transcriptPath,
                reportedTranscriptPath: envelope.transcriptPath,
                isInteractive: envelope.interactive,
                processId: envelope.claudeProcessId,
                claudeConfigDir: envelope.claudeConfigDir,
                herdrPaneId: envelope.herdrPaneId,
                terminal: envelope.terminal,
                isBackground: envelope.background == true,
                permissionMode: envelope.permissionMode,
                t3ThreadId: envelope.t3ThreadId
            ),
            tool: envelope.tool,
            prompt: prompt,
            permissionSuggestions: envelope.permissionSuggestions,
            requestId: HookInteractionRequest.id(for: envelope),
            helperAgentId: envelope.agentId,
            helperAgentType: envelope.agentType
        )
    }
}
