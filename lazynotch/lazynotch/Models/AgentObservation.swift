import Foundation

/// One thing a source saw an agent do. Hooks, transcripts, the Codex thread db, timers and the user all speak this.
struct AgentObservation {
    let sessionKey: ProviderSessionKey
    /// Where the agent runs, as a hook reports it. Nil for non-hook sources (transcript parsing, timers, the user).
    var context: ObservedContext?
    let kind: Kind
    /// Read from a transcript's first, cursorless pass: old history replayed, not something that just happened.
    /// The reducer records it but raises no alert for it.
    var isCatchUp = false
    /// Set when one of the session's helpers (a subagent) raised this; nil for the session's own agent.
    var helper: HelperRef? = nil

    enum Kind {
        // Agent activity (hooks and transcript parsing)
        case sessionStarted
        case promptSubmitted(PromptRecord)
        case toolStarted(ToolCall, requestId: String?)
        case toolFinished(ToolCall, succeeded: Bool)
        case permissionRequested(ToolCall, suggestions: [AnyCodable]?, requestId: String?)
        case compacting
        /// `runningHelpers`: the helpers Claude still lists as running; nil when the provider doesn't say.
        /// `failed`: the provider said the turn ended on an error (Cursor).
        case turnEnded(reply: AssistantMessage?, runningHelpers: [RunningSubagent]? = nil, failed: Bool = false)  // reply: Devin's last_assistant_message
        case helperStarted(id: String)                  // anonymous ids are made at normalisation, not in the reducer
        case helperStopped(id: String?)
        /// These tool calls, recorded as the parent's, were really the observation's helper's (Devin reports them so).
        case helperClaimedTools(Set<String>)
        /// The agent is blocked on the user with no card to answer here (a Devin cloud session waiting for approval in the web app).
        case waitingOnUser
        /// The agent is still at work with nothing new to show: a poll found it so (Devin cloud), or its card was answered in the agent (OpenCode).
        case stillWorking
        /// The newest exchange read from a cloud session's conversation: shown as is, without changing what it is doing.
        case conversationRead(prompt: String?, replies: [AssistantMessage])
        case ended                                      // SessionEnd, pid gone, Codex thread archived or deleted
        // Lifecycle signals from non-hook sources
        case transcriptSynced(TranscriptSync)           // messages appended, interrupted, watcher active
        case compactionSignal(CodexCompactionSignal?)
        case idleTimeout                                // the sleep timer fired
        case seen                                       // the user looked: opened its feed, jumped to it, or focused its pane
        // The user
        case answered(SessionAnswer?, delivered: Bool)  // answer, approve, deny, cancel paths in SessionStore+Approvals
        case interactionExpired(requestId: String)      // the hook stopped waiting
        case dismissed                                  // user dismissal or sleep retirement; keeps the transcript position
        // Relaunch
        case restored(PersistedSession)                 // a saved session whose process is still there (C2)

        /// The id the permission broker waits on, for the kinds a hook can hold open.
        nonisolated var interactionRequestId: String? {
            switch self {
            case .permissionRequested(_, _, let requestId), .toolStarted(_, let requestId): requestId
            default: nil
            }
        }

        var isEnded: Bool {
            if case .ended = self { true } else { false }
        }

        /// The kinds that used to go through `SessionStore.process`: they record the provider as last used.
        var isActivity: Bool {
            switch self {
            case .helperClaimedTools, .stillWorking, .conversationRead, .transcriptSynced, .compactionSignal, .idleTimeout, .seen, .answered,
                 .interactionExpired, .dismissed, .restored: false
            default: true
            }
        }

        /// Whether this leaves the agent working. The one place the old hook `status` strings are encoded, per kind
        /// (`NormalizedAgentEvent.marksBusy` is the same table keyed by hook name; a test pins that they agree).
        /// `.helperStopped` reads "not busy" but the reducer never applies it, so a helper stopping cannot idle the parent.
        var marksBusy: Bool {
            switch self {
            case .promptSubmitted, .toolStarted, .toolFinished, .compacting, .helperStarted:
                true
            case .sessionStarted, .permissionRequested, .turnEnded, .helperStopped, .ended, .waitingOnUser:
                false
            case .helperClaimedTools, .stillWorking, .conversationRead, .transcriptSynced, .compactionSignal, .idleTimeout, .seen, .answered,
                 .interactionExpired, .dismissed, .restored:
                false
            }
        }
    }
}

/// What a hook says about where the agent runs. Replaces HookEvent's runtime fields.
struct ObservedContext {
    var cwd: String
    /// The path the store resolved once, Claude's derived fallback included. Effects read this one.
    var transcriptPath: String?
    /// The path the hook itself sent. Claude's config directory and prompt backfill read only this one.
    var reportedTranscriptPath: String?
    var isInteractive: Bool?
    /// The agent process, from the provider's own pid field. Only a valid pid is kept.
    var processId: Int?
    var codexOrigin: CodexOrigin?
    var claudeConfigDir: String?
    var herdrPaneId: String?
    var terminal: [String: String]?
    /// Runs without a terminal, as Claude Code's background sessions do.
    var isBackground = false
    var permissionMode: String?
    /// The T3 Code thread the session runs in; nil outside T3 Code.
    var t3ThreadId: String?
    /// Set for a session on Devin's servers, followed through Devin's API; it has no local process or folder.
    var devinCloud: DevinCloudSessionInfo?
}

struct ToolCall {
    var id: String?
    var name: String?
    var input: [String: AnyCodable]?
    /// The helper a parent's Agent call started, read from that call's result.
    var spawnedAgentId: String?
    /// The T3 Code delegate thread a parent's delegate call started, read from that call's result.
    var t3DelegatedThreadId: String?
}

struct TranscriptSync {
    var messages: [AssistantMessage]
    var interrupted: Bool
    var watcherActive: Bool
}

struct PromptRecord {
    var text: String?
    var hasAttachments = false
    var imageAttachments: [UserPromptImageAttachment] = []
    var hasOtherAttachments = false

    nonisolated init(
        text: String? = nil,
        hasAttachments: Bool = false,
        imageAttachments: [UserPromptImageAttachment] = [],
        hasOtherAttachments: Bool = false
    ) {
        self.text = text
        self.hasAttachments = hasAttachments
        self.imageAttachments = imageAttachments
        self.hasOtherAttachments = hasOtherAttachments
    }

    nonisolated init(_ content: UserPromptContent) {
        self.init(
            text: content.text,
            hasAttachments: content.hasAttachments,
            imageAttachments: content.imageAttachments,
            hasOtherAttachments: content.hasOtherAttachments
        )
    }
}

enum UsageTrigger: Equatable { case sessionStarted, promptSubmitted, turnEnded, lastSessionEnded }
/// How a provider's transcript file is parsed.
nonisolated enum TranscriptFormat: Sendable {
    case claudeJSONL, codexRollout
    /// Read only for the user cancelling, which Gemini CLI and Copilot CLI tell no hook.
    case cancelMarks
}

extension AgentObservation {
    /// What the three hook adapters share: the hook's event name and fields become one observation.
    /// Ids and timestamps are made here, at the boundary, so the reducer stays pure.
    /// `helperAgentId` is the envelope's `agent_id` where the provider has helpers (Claude), else nil; `helperAgentType` its `agent_type`.
    nonisolated static func fromHook(
        _ envelope: AgentHookEnvelope,
        event: NormalizedAgentEvent,
        context: ObservedContext,
        tool: String?,
        prompt: PromptRecord,
        permissionSuggestions: [AnyCodable]? = nil,
        requestId: String? = nil,
        helperAgentId: String? = nil,
        helperAgentType: String? = nil,
        lastAssistantMessage: String? = nil,
        now: Date = Date()
    ) -> AgentObservation {
        let sessionKey = ProviderSessionKey(provider: envelope.provider, rawSessionId: envelope.sessionId)
        let helperId = [helperAgentId, envelope.toolUseId].lazy.compactMap { $0 }.first { !$0.isEmpty }
        let call = ToolCall(id: envelope.toolUseId, name: tool, input: envelope.toolInput, spawnedAgentId: envelope.spawnedAgentId, t3DelegatedThreadId: envelope.t3DelegatedThreadId)
        // Helper events carry the parent's session id, marked with agent_id. Other events with one
        // (Stop, a prompt, SessionStart) keep their normal meaning.
        let helper: HelperRef? = switch event {
        case .preToolUse, .postToolUse, .permissionRequest, .subagentStarted, .subagentStop:
            helperAgentId.flatMap { $0.isEmpty ? nil : HelperRef(id: $0, type: helperAgentType.flatMap { $0.isEmpty ? nil : $0 }) }
        default:
            nil
        }

        let kind: Kind = switch event {
        case .userPromptSubmitted:
            .promptSubmitted(prompt)
        case .sessionStarted:
            .sessionStarted
        case .preToolUse:
            .toolStarted(call, requestId: nil)
        case .postToolUse:
            .toolFinished(call, succeeded: true)
        case .permissionRequest:
            .permissionRequested(call, suggestions: permissionSuggestions, requestId: requestId)
        case .preCompact:
            .compacting
        case .stop:
            .turnEnded(reply: reply(lastAssistantMessage, now: now), runningHelpers: envelope.runningSubagents)
        case .subagentStarted:
            .helperStarted(id: helperId ?? "\(SessionLifecycle.anonymousHelperPrefix)\(UUID().uuidString)")
        case .subagentStop:
            .helperStopped(id: helperId)
        case .sessionEnded:
            .ended
        }
        return AgentObservation(sessionKey: sessionKey, context: context, kind: kind, helper: helper)
    }

    private nonisolated static func reply(_ text: String?, now: Date) -> AssistantMessage? {
        guard let text = text?.trimmingCharacters(in: .whitespacesAndNewlines), !text.isEmpty else { return nil }
        return AssistantMessage(id: UUID().uuidString, text: text, timestamp: now)
    }
}
