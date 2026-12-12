import Foundation

/// One thing a source saw an agent do. Hooks, transcripts, the Codex thread db, timers and the user all speak this.
struct AgentObservation {
    let sessionKey: ProviderSessionKey
    /// Where the agent runs, as a hook reports it. Nil for non-hook sources (transcript parsing, timers, the user).
    var context: ObservedContext?
    let kind: Kind

    enum Kind {
        // Agent activity (hooks and transcript parsing)
        case sessionStarted
        case promptSubmitted(PromptRecord)
        case toolStarted(ToolCall, requestId: String?)
        case toolFinished(ToolCall, succeeded: Bool)
        case permissionRequested(ToolCall, suggestions: [AnyCodable]?, requestId: String?)
        case compacting
        case turnEnded(reply: AssistantMessage?)        // Devin's last_assistant_message; id made at normalisation
        case helperStarted(id: String)                  // anonymous ids are made at normalisation, not in the reducer
        case helperStopped(id: String?)
        case helperActive(id: String)                   // any helper event that only proves the helper is alive
        case ended                                      // SessionEnd, pid gone, Codex thread archived or deleted
        // Lifecycle signals from non-hook sources
        case transcriptSynced(TranscriptSync)           // messages appended, interrupted, watcher active
        case compactionSignal(CodexCompactionSignal?)
        case idleTimeout                                // the sleep timer fired
        // The user
        case answered(SessionAnswer?, delivered: Bool)  // answer, approve, deny, cancel paths in SessionStore+Approvals
        case interactionExpired(requestId: String)      // the hook stopped waiting
        case dismissed                                  // user dismissal or sleep retirement; keeps the transcript position

        var isEnded: Bool {
            if case .ended = self { true } else { false }
        }

        /// The kinds that used to go through `SessionStore.process`: they record the provider as last used.
        var isActivity: Bool {
            switch self {
            case .transcriptSynced, .compactionSignal, .idleTimeout, .answered, .interactionExpired, .dismissed: false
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
            case .sessionStarted, .permissionRequested, .turnEnded, .helperStopped, .ended:
                false
            case .helperActive, .transcriptSynced, .compactionSignal, .idleTimeout, .answered, .interactionExpired, .dismissed:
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
    var permissionMode: String?
}

struct ToolCall {
    var id: String?
    var name: String?
    var input: [String: AnyCodable]?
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
}

enum UsageTrigger: Equatable { case sessionStarted, promptSubmitted, turnEnded, lastSessionEnded }
