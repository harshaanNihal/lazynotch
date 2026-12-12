import Foundation

// A2's bridge from today's HookEvent and ParsedSessionEvent to observations. A3 makes the producers emit observations
// directly and deletes this file. Ids and timestamps are made here, at the boundary, so the reducer stays pure.
extension HookEvent {
    nonisolated func observation(now: Date = Date()) -> AgentObservation {
        let processId: Int? = switch provider {
        case .claude: claudeProcessId
        case .codex: codexProcessId
        case .devin: devinProcessId
        }
        let context = ObservedContext(
            cwd: cwd,
            transcriptPath: transcriptPath,
            reportedTranscriptPath: transcriptPath,
            isInteractive: interactive,
            processId: processId,
            codexOrigin: codexOrigin,
            claudeConfigDir: claudeConfigDir,
            herdrPaneId: herdrPaneId,
            terminal: terminal,
            permissionMode: permissionMode
        )
        let call = ToolCall(id: toolUseId, name: tool, input: toolInput)

        // Helper events carry the parent's session id; they only prove the helper is alive.
        if let helperId = agentId, !helperId.isEmpty,
           ![.subagentStarted, .subagentStop, .permissionRequest, .sessionEnded].contains(event) {
            return AgentObservation(sessionKey: sessionKey, context: context, kind: .helperActive(id: helperId))
        }

        let kind: AgentObservation.Kind = switch event {
        case .userPromptSubmitted:
            .promptSubmitted(PromptRecord(
                text: userPrompt,
                hasAttachments: userPromptHasAttachments,
                imageAttachments: userPromptImageAttachments,
                hasOtherAttachments: userPromptHasOtherAttachments
            ))
        case .sessionStarted:
            .sessionStarted
        case .preToolUse:
            .toolStarted(call, requestId: interactionRequestId)
        case .postToolUse:
            .toolFinished(call, succeeded: toolSucceeded)
        case .permissionRequest:
            .permissionRequested(call, suggestions: permissionSuggestions, requestId: interactionRequestId)
        case .preCompact:
            .compacting
        case .stop:
            .turnEnded(reply: Self.reply(lastAssistantMessage, now: now))
        case .subagentStarted:
            .helperStarted(id: helperIdentifier ?? "\(SessionLifecycle.anonymousHelperPrefix)\(UUID().uuidString)")
        case .subagentStop:
            .helperStopped(id: helperIdentifier)
        case .sessionEnded:
            .ended
        }
        return AgentObservation(sessionKey: sessionKey, context: context, kind: kind)
    }

    private nonisolated var helperIdentifier: String? {
        if let agentId, !agentId.isEmpty { return agentId }
        if let toolUseId, !toolUseId.isEmpty { return toolUseId }
        return nil
    }

    private nonisolated static func reply(_ text: String?, now: Date) -> AssistantMessage? {
        guard let text = text?.trimmingCharacters(in: .whitespacesAndNewlines), !text.isEmpty else { return nil }
        return AssistantMessage(id: UUID().uuidString, text: text, timestamp: now)
    }
}

extension ParsedSessionEvent {
    /// The transcript parser's own events. They carry no context: nothing about where the agent runs.
    nonisolated func observation(for sessionKey: ProviderSessionKey) -> AgentObservation? {
        let call = ToolCall(id: toolUseId, name: tool, input: toolInput)
        let kind: AgentObservation.Kind
        switch event {
        case .preToolUse: kind = .toolStarted(call, requestId: nil)
        case .postToolUse: kind = .toolFinished(call, succeeded: toolSucceeded)
        case .permissionRequest: kind = .permissionRequested(call, suggestions: nil, requestId: nil)
        default: return nil
        }
        return AgentObservation(sessionKey: sessionKey, context: nil, kind: kind)
    }
}
