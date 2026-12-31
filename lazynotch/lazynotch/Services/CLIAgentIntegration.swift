import Foundation

/// OpenCode, Gemini CLI and Copilot CLI. Their plugin and hook script send events under Claude's names, so one adapter reads all three.
struct CLIAgentIntegration: ProviderIntegration {
    nonisolated let provider: AgentProvider
    nonisolated private let installer: CLIHookInstaller?

    nonisolated init(_ provider: AgentProvider, home: URL = FileManager.default.homeDirectoryForCurrentUser) {
        self.provider = provider
        installer = CLIHookInstaller(provider, home: home)
    }

    nonisolated var displayName: String {
        switch provider {
        case .opencode: "OpenCode"
        case .gemini: "Gemini CLI"
        default: "Copilot CLI"
        }
    }

    nonisolated var spinnerVerb: String {
        switch provider {
        case .opencode: "OpenCoding"
        case .gemini: "Geminiing"
        default: "Copiloting"
        }
    }

    nonisolated var transcriptFormat: TranscriptFormat? { capabilities.reportsWaits ? .cancelMarks : nil }

    nonisolated var capabilities: ProviderCapabilities {
        switch provider {
        case .opencode: ProviderCapabilities(permissionPrompts: true, connectsOnRequest: true)
        // A hook of Gemini CLI can block a tool but never allow one, so there is nothing to answer with.
        case .gemini: ProviderCapabilities(reportsWaits: true, connectsOnRequest: true)
        default: ProviderCapabilities(permissionPrompts: true, reportsWaits: true, holdsAgentPrompt: true, connectsOnRequest: true)
        }
    }

    @discardableResult
    nonisolated func installIfNeeded() -> Bool { installer?.install() ?? false }
    nonisolated func uninstall() { installer?.uninstall() }
    nonisolated func isProviderAvailable() -> Bool { installer?.isAgentAvailable ?? false }
    nonisolated func isInstalled() -> Bool { installer?.isInstalled ?? false }
    /// OpenCode's plugin stands in for a script: it is what has to be there for events to arrive.
    nonisolated var hookScriptURL: URL? { installer?.scriptURL ?? installer?.configURL }
    nonisolated func configureForLaunch() {}

    nonisolated func normalize(_ envelope: AgentHookEnvelope) -> AgentObservation? {
        let context = ObservedContext(
            cwd: envelope.cwd,
            reportedTranscriptPath: envelope.transcriptPath,
            isInteractive: envelope.interactive,
            processId: envelope.processId,
            herdrPaneId: envelope.herdrPaneId,
            terminal: envelope.terminal
        )
        let key = ProviderSessionKey(provider: provider, rawSessionId: envelope.sessionId)
        let helper = envelope.agentId.map { HelperRef(id: $0, type: nil) }
        switch envelope.event {
        // Answered in OpenCode itself: the card goes, and the agent is back at work.
        case "Answered":
            return AgentObservation(sessionKey: key, context: context, kind: .stillWorking, helper: helper)
        // The agent's own prompt is open in its terminal, so this card is for reading.
        case "Waiting":
            let call = ToolCall(name: envelope.tool, input: envelope.toolInput)
            return AgentObservation(sessionKey: key, context: context, kind: .permissionRequested(call, suggestions: nil, requestId: nil))
        case "StopFailure":
            return AgentObservation(sessionKey: key, context: context, kind: .turnEnded(reply: nil, failed: true))
        default:
            break
        }
        guard let event = NormalizedAgentEvent(rawValue: envelope.event) else { return nil }
        return .fromHook(
            envelope,
            event: event,
            context: context,
            tool: envelope.tool,
            prompt: PromptRecord(UserPromptContentParser.parse(envelope.userPrompt, reportedHasAttachments: envelope.hasAttachments == true)),
            permissionSuggestions: envelope.permissionSuggestions,
            requestId: HookInteractionRequest.id(for: envelope),
            helperAgentId: envelope.agentId,
            lastAssistantMessage: envelope.lastAssistantMessage
        )
    }
}
