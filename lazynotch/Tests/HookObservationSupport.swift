import Foundation
@testable import lazynotch

/// Builds the observation a hook with these fields produces. Claude events go through the real adapter, so tests
/// exercise the production normalisation. Codex and Devin go through theirs when it accepts the event; the hook
/// adapters drop events their scripts never send (a Codex PreToolUse, a Codex event with no rollout), and tests that
/// need those fall back to the shared builder with the same fields.
@MainActor
func hookObservation(
    provider: AgentProvider = .claude,
    rawSessionId: String,
    transcriptPath: String?,
    cwd: String,
    event: NormalizedAgentEvent,
    toolSucceeded: Bool = true,
    tool: String? = nil,
    toolInput: [String: AnyCodable]? = nil,
    toolUseId: String? = nil,
    userPrompt: String? = nil,
    userPromptHasAttachments: Bool = false,
    userPromptImageAttachments: [UserPromptImageAttachment] = [],
    userPromptHasOtherAttachments: Bool = false,
    permissionMode: String? = nil,
    permissionSuggestions: [AnyCodable]? = nil,
    interactive: Bool? = nil,
    claudeProcessId: Int? = nil,
    claudeConfigDir: String? = nil,
    herdrPaneId: String? = nil,
    terminal: [String: String]? = nil,
    codexProcessId: Int? = nil,
    codexOrigin: CodexOrigin? = nil,
    devinProcessId: Int? = nil,
    lastAssistantMessage: String? = nil,
    agentId: String? = nil,
    agentType: String? = nil,
    spawnedAgentId: String? = nil,
    t3ThreadId: String? = nil,
    t3DelegatedThreadId: String? = nil,
    interactionRequestId: String? = nil
) -> AgentObservation {
    let envelope = AgentHookEnvelope(
        provider: provider,
        sessionId: rawSessionId,
        transcriptPath: transcriptPath,
        cwd: cwd,
        event: event.rawValue,
        tool: tool,
        toolInput: toolInput,
        toolUseId: toolUseId,
        userPrompt: userPrompt,
        permissionMode: permissionMode,
        permissionSuggestions: permissionSuggestions,
        interactive: interactive,
        claudeProcessId: claudeProcessId,
        claudeConfigDir: claudeConfigDir,
        herdrPaneId: herdrPaneId,
        terminal: terminal,
        codexProcessId: codexProcessId,
        codexOrigin: codexOrigin,
        devinProcessId: devinProcessId,
        hasAttachments: userPromptHasAttachments ? true : nil,
        lastAssistantMessage: lastAssistantMessage,
        agentId: agentId,
        agentType: agentType,
        spawnedAgentId: spawnedAgentId,
        t3ThreadId: t3ThreadId,
        t3DelegatedThreadId: t3DelegatedThreadId
    )
    let adapter = provider.integration
    let observation = adapter.normalize(envelope) ?? fallbackObservation(
        envelope,
        event: event,
        transcriptPath: transcriptPath,
        interactive: interactive
    )

    // Fields a hook cannot carry through the adapter's prompt parser or the request-id generator.
    let kind: AgentObservation.Kind
    switch observation.kind {
    case .promptSubmitted(var record):
        if !userPromptImageAttachments.isEmpty { record.imageAttachments = userPromptImageAttachments }
        if userPromptHasOtherAttachments { record.hasOtherAttachments = true }
        kind = .promptSubmitted(record)
    case .toolStarted(let call, let requestId):
        kind = .toolStarted(call, requestId: interactionRequestId ?? requestId)
    case .toolFinished(let call, _):
        kind = .toolFinished(call, succeeded: toolSucceeded)
    case .permissionRequested(let call, let suggestions, let requestId):
        kind = .permissionRequested(call, suggestions: suggestions, requestId: interactionRequestId ?? requestId)
    default:
        kind = observation.kind
    }
    return AgentObservation(sessionKey: observation.sessionKey, context: observation.context, kind: kind, helper: observation.helper)
}

private func fallbackObservation(
    _ envelope: AgentHookEnvelope,
    event: NormalizedAgentEvent,
    transcriptPath: String?,
    interactive: Bool?
) -> AgentObservation {
    let processId: Int? = switch envelope.provider {
    case .claude: envelope.claudeProcessId
    case .codex: envelope.codexProcessId
    case .devin: envelope.devinProcessId
    case .opencode, .gemini, .copilot: envelope.processId
    case .cursor, .antigravity: nil
    }
    return .fromHook(
        envelope,
        event: event,
        context: ObservedContext(
            cwd: envelope.cwd,
            transcriptPath: transcriptPath,
            reportedTranscriptPath: transcriptPath,
            isInteractive: interactive,
            processId: processId,
            codexOrigin: envelope.codexOrigin,
            claudeConfigDir: envelope.claudeConfigDir,
            herdrPaneId: envelope.herdrPaneId,
            terminal: envelope.terminal,
            permissionMode: envelope.permissionMode
        ),
        tool: envelope.tool,
        prompt: PromptRecord(UserPromptContentParser.parse(
            envelope.userPrompt,
            reportedHasAttachments: envelope.hasAttachments == true
        )),
        permissionSuggestions: envelope.permissionSuggestions,
        lastAssistantMessage: envelope.lastAssistantMessage
    )
}

/// Read-only views of an observation, for assertions that only care about one field.
extension AgentObservation {
    var provider: AgentProvider { sessionKey.provider }
    var sessionId: String { sessionKey.stableId }
    var cwd: String? { context?.cwd }
    var transcriptPath: String? { context?.transcriptPath }
    var processId: Int? { context?.processId }
    var terminal: [String: String]? { context?.terminal }
    var codexOrigin: CodexOrigin? { context?.codexOrigin }
    var prompt: PromptRecord? { if case .promptSubmitted(let record) = kind { record } else { nil } }
    var userPrompt: String? { prompt?.text }
    var userPromptHasAttachments: Bool? { prompt?.hasAttachments }
    var userPromptImageAttachments: [UserPromptImageAttachment]? { prompt?.imageAttachments }
    var toolCall: ToolCall? { kind.toolCall }
    var tool: String? { toolCall?.name }
    var lastAssistantMessage: String? { if case .turnEnded(let reply, _, _) = kind { reply?.text } else { nil } }
    var hookEvent: NormalizedAgentEvent? { kind.hookEvent }
}

extension AgentObservation.Kind {
    var toolCall: ToolCall? {
        switch self {
        case .toolStarted(let call, _), .toolFinished(let call, _), .permissionRequested(let call, _, _): call
        default: nil
        }
    }

    /// The hook that produces this kind. Nil for kinds no hook sends.
    var hookEvent: NormalizedAgentEvent? {
        switch self {
        case .promptSubmitted: .userPromptSubmitted
        case .sessionStarted: .sessionStarted
        case .toolStarted: .preToolUse
        case .toolFinished: .postToolUse
        case .permissionRequested: .permissionRequest
        case .compacting: .preCompact
        case .turnEnded: .stop
        case .helperStarted: .subagentStarted
        case .helperStopped: .subagentStop
        case .ended: .sessionEnded
        default: nil
        }
    }

    var toolSucceeded: Bool? { if case .toolFinished(_, let succeeded) = self { succeeded } else { nil } }
}
