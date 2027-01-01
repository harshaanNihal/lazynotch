import Foundation

/// What a transition asks the world to do. The reducer returns these; the store and the runner execute them.
enum SessionEffect: Equatable {
    // Transcript tracking: the runner owns watchers and the parser
    case markTranscriptPosition(path: String), cancelPositionMark
    case watchTranscript(path: String), stopWatchingTranscript, syncTranscript(path: String)
    case stopTracking(keepTranscriptPosition: Bool)
    case armSleepTimer                          // the runner's timer comes back as .idleTimeout
    case abandonInteraction(requestId: String)  // computed by comparing before/after responseContext.requestId
    // Lookups whose results land on SessionData's enrichment setters, not as observations
    case refreshGitBranch(cwd: String), invalidatePullRequests(cwd: String), refreshDiff, advanceSpinnerVerb
    case resolveHostBundle(processId: Int)
    case backfillPrompt(transcriptPath: String)
    case restoreQuestion(transcriptPath: String)
    /// `recheck` is the re-read after a reply (T3 Code names a thread about a second after its first reply); the store owns the delay.
    case refreshSessionName(processId: Int, recheck: Bool)
    case refreshPermissionMode(transcriptPath: String), noteClaudeAccount, refreshThreadMetadata
    case usage(UsageTrigger)                    // .sessionStarted, .promptSubmitted, .turnEnded
    // The user
    case attention(AttentionMoment)
    case needsYouResolved                       // left .waiting or ended: the ears drop the readout
}

enum SessionReducer {
    /// A Waiting card that nothing answers is cleared by the next transcript sync once it is older than this.
    static let waitingClearGuard: TimeInterval = 2.0

    /// The whole transition table. No singletons, no Date(), no randomness: the clock and the ids come in.
    static func reduce(
        _ state: SessionLifecycle,
        _ observation: AgentObservation,
        capabilities: ProviderCapabilities,
        now: Date,
        terminalFocused: Bool = false,
        finishIsFinal: Bool = true
    ) -> (SessionLifecycle, [SessionEffect]) {
        var next = state
        var effects: [SessionEffect] = []
        var rearm = false

        switch observation.kind {
        case .helperClaimedTools(let toolUseIds):
            if let helper = observation.helper { next.moveToolCalls(toolUseIds, toHelper: helper.id) }

        case .waitingOnUser:
            rearm = next.updateTask(.waiting, now: now) || rearm

        case .stillWorking:
            // A working cloud child's heartbeat keeps it from aging out as a stale helper when its parent's turn ends.
            if let helper = observation.helper {
                next.touchHelper(helper.id, type: helper.type, description: helper.description, task: .working, now: now)
            }
            if next.task == .sleeping { next.updateTask(next.isProcessing ? .working : .idle, now: now) }
            // At work again means its card was answered in the agent (OpenCode).
            if !next.pendingQuestions.isEmpty, next.isPendingQuestion(ownedBy: observation.helper?.id) {
                if let requestId = next.pendingQuestionResponseContext?.requestId {
                    effects.append(.abandonInteraction(requestId: requestId))
                }
                next.clearPendingQuestions()
                next.updateTask(.working, now: now)
            }
            rearm = true

        case .conversationRead(let prompt, let replies):
            // Read after the poll that delivered the change, so it never revives a session that went idle.
            next.showConversation(prompt: prompt, replies: replies, now: now)

        case .transcriptSynced(let sync):
            // Read before an interrupt drops the helpers: a helper's card is not the session's own.
            let ownsCard = next.isPendingQuestion(ownedBy: nil)
            next.recordAssistantMessagesIfAny(sync.messages, now: now)
            // A reply read from the transcript keeps the session awake, tools or not.
            if !sync.messages.isEmpty { rearm = true }
            if !sync.messages.isEmpty, next.isInteractive, sync.watcherActive,
               next.task == .idle || next.task == .sleeping {
                next.updateTask(.working, now: now)
                next.updateProcessingState(isProcessing: true, now: now)
                rearm = true
            }
            // An interrupt may stop Claude's helpers without a SubagentStop, whatever the parent shows (a helper's card
            // keeps it waiting); live ones reappear on their next event. Codex's helpers record their own end.
            if sync.interrupted, observation.sessionKey.provider == .claude { next.clearRunningHelpers() }
            // An interrupt or a declined question runs no hook, so nothing else would drop the card. A reply only counts
            // once the card has expired: text written just before a question can be read just after it.
            if ownsCard, sync.interrupted || (!sync.messages.isEmpty && next.expiredQuestionRequestId != nil) {
                if let requestId = next.pendingQuestionResponseContext?.requestId {
                    effects.append(.abandonInteraction(requestId: requestId))
                }
                next.clearPendingQuestions()
                rearm = next.updateTask(.working, now: now) || rearm
            }
            if sync.interrupted && next.task == .working {
                next.updateTask(.idle, now: now)
                next.updateProcessingState(isProcessing: false, now: now)
            } else if next.task == .waiting,
                      next.pendingQuestions.isEmpty,
                      now.timeIntervalSince(next.lastActivity) > waitingClearGuard {
                rearm = next.updateTask(.working, now: now) || rearm
            }

        case .compactionSignal(let signal):
            guard capabilities.threadMetadata else { break }
            guard let signal else {
                next.compactionSignal = nil
                break
            }
            // WHY: the latest sqlite row can belong to the previous turn until Codex
            // writes this turn's usage row, so don't let it re-enter compacting.
            if let promptSubmitTime = next.promptSubmitTime, signal.observedAt < promptSubmitTime { break }
            next.compactionSignal = signal
            guard next.isProcessing else { break }
            if signal.tokenLimitReached {
                rearm = next.updateTask(.compacting, now: now)
            } else if next.task == .compacting {
                rearm = next.updateTask(.working, now: now)
            }

        case .idleTimeout:
            // Waiting on the user is not idleness. The timer is re-armed when the wait ends.
            // A finished turn nobody has seen yet stays awake; retirement still counts from the turn end.
            if !next.isWaitingOnUser, next.unseen == nil { next.updateTask(.sleeping, now: now) }

        case .seen:
            // Awake only because it was unseen: let the sleep timer start counting now.
            guard next.unseen != nil else { break }
            next.unseen = nil
            rearm = true

        case .answered(let answer, let delivered):
            if delivered, let answer { next.recordAnswer(answer) }
            let owner = next.pendingQuestionLiveHelperId
            rearm = next.clearPendingQuestions()
            if let owner {
                // A helper's answer doesn't wake a parent whose own turn already ended.
                if delivered { next.helpers[owner]?.task = .working }
                rearm = next.updateTask(next.isProcessing ? .working : .idle, now: now) || rearm
            } else {
                rearm = next.updateTask(delivered ? .working : .idle, now: now) || rearm
            }

        case .interactionExpired(let requestId):
            // The agent is still blocked on the user, who needs the questions to answer in the terminal: keep both.
            if next.pendingQuestionResponseContext?.requestId == requestId { next.expirePendingQuestions() }

        case .dismissed:
            if let requestId = state.pendingQuestionResponseContext?.requestId {
                effects.append(.abandonInteraction(requestId: requestId))
            }
            next.end()
            effects.append(.stopTracking(keepTranscriptPosition: true))

        case .restored(let record):
            restore(&next, &effects, record: record, capabilities: capabilities)

        case .ended:
            if let requestId = state.pendingQuestionResponseContext?.requestId {
                effects.append(.abandonInteraction(requestId: requestId))
            }
            next.updateProcessingState(isProcessing: false, now: now)
            next.end()
            effects.append(.stopTracking(keepTranscriptPosition: false))

        case .sessionStarted, .promptSubmitted, .toolStarted, .toolFinished, .permissionRequested,
             .compacting, .turnEnded, .helperStarted, .helperStopped:
            // A helper's event says nothing about whether the agent itself is at a prompt.
            switch observation.kind {
            case .helperStarted, .helperStopped: break
            default: if observation.helper == nil { next.isUnconfirmed = false }
            }
            activity(&next, &effects, &rearm, observation: observation, previous: state, capabilities: capabilities, now: now, terminalFocused: terminalFocused, finishIsFinal: finishIsFinal)
        }

        if rearm { effects.append(.armSleepTimer) }
        let gone: Bool = switch observation.kind { case .ended, .dismissed: true; default: false }
        if state.task == .waiting, next.task != .waiting || gone { effects.append(.needsYouResolved) }
        return (next, effects)
    }

    /// A turn that hit an error and then carried on (a later reply) is not a failure.
    static func endedOnError(lastFinished: SessionEvent?, lastReplyAt: Date?, since: Date) -> Bool {
        guard let lastFinished, lastFinished.status == .error, lastFinished.timestamp >= since else { return false }
        return lastReplyAt.map { $0 <= lastFinished.timestamp } ?? true
    }

    // MARK: Relaunch

    /// A saved session comes back asleep or idle, never busy: its request ids died with the app. `restoreQuestion` brings
    /// back a card that is still open, to read here and answer in the terminal.
    /// A pid with no recorded start time is dropped, since reuse could not be detected.
    private static func restore(
        _ next: inout SessionLifecycle,
        _ effects: inout [SessionEffect],
        record: PersistedSession,
        capabilities: ProviderCapabilities
    ) {
        next.task = record.sleeping == true ? .sleeping : .idle
        next.unseen = next.isInteractive ? record.unseen : nil
        next.waitingSince = nil
        next.isProcessing = false
        next.isUnconfirmed = true
        next.lastActivity = record.lastActivity ?? record.startedAt
        next.permissionMode = record.permissionMode ?? "default"
        next.promptBackfillAttempted = true
        if let pid = record.processId, let started = record.processStartedAt, SessionLifecycle.isValidProcessId(pid) {
            next.runtime.processId = pid
            next.runtime.processStartedAt = started
        }
        next.runtime.codexOrigin = record.codexOrigin
        next.runtime.herdrPaneId = record.herdrPaneId
        next.runtime.terminal = record.terminal
        next.runtime.isBackground = record.background == true
        next.runtime.t3ThreadId = record.t3ThreadId
        next.runtime.transcriptPath = record.transcriptPath
        if capabilities.accounts {
            next.runtime.claudeConfigDir = record.claudeConfigDir
            next.runtime.claudeConfigDirectory = SessionData.claudeConfigDirectory(
                transcriptPath: record.transcriptPath, rawConfigDir: record.claudeConfigDir
            )
        }

        // The mark comes first so the first sync doesn't replay history.
        if next.isInteractive, let path = record.transcriptPath {
            effects.append(.markTranscriptPosition(path: path))
            effects.append(.watchTranscript(path: path))
        }
        effects.append(.refreshGitBranch(cwd: next.cwd))
        if capabilities.backfillsPrompt, let path = record.transcriptPath {
            effects.append(.backfillPrompt(transcriptPath: path))
        }
        if record.waiting == true, next.isInteractive, record.provider == .claude, let path = record.transcriptPath {
            effects.append(.restoreQuestion(transcriptPath: path))
        }
        if capabilities.namesSessionsByProcess, let pid = next.runtime.processId {
            effects.append(.refreshSessionName(processId: pid, recheck: false))
        }
        if capabilities.threadMetadata { effects.append(.refreshThreadMetadata) }
        if record.hostBundleId == nil, let pid = next.runtime.processId {
            effects.append(.resolveHostBundle(processId: pid))
        }
        effects.append(.armSleepTimer)
    }

    // MARK: Hook and transcript activity

    /// The kinds that used to go through `SessionStore.process`, in the order `process` did them.
    private static func activity(
        _ next: inout SessionLifecycle,
        _ effects: inout [SessionEffect],
        _ rearm: inout Bool,
        observation: AgentObservation,
        previous: SessionLifecycle,
        capabilities: ProviderCapabilities,
        now: Date,
        terminalFocused: Bool,
        finishIsFinal: Bool
    ) {
        let provider = observation.sessionKey.provider
        let context = observation.context
        let fromHook = context != nil
        let kind = observation.kind
        let cwd = context?.cwd ?? previous.cwd
        let transcriptPath = context?.transcriptPath

        var tool: ToolCall?
        switch kind {
        case .toolStarted(let call, _), .toolFinished(let call, _), .permissionRequested(let call, _, _): tool = call
        default: break
        }
        let rawInput = tool?.input?.mapValues { $0.value }
        var isPrompt = false
        if case .promptSubmitted = kind { isPrompt = true }
        let helper = observation.helper
        let isHelperLifecycle: Bool = switch kind { case .helperStarted, .helperStopped: true; default: false }

        // A helper's events say nothing about whether its parent is still working.
        if helper == nil, !isHelperLifecycle {
            next.updateProcessingState(isProcessing: kind.marksBusy, now: now)
        }

        if capabilities.backfillsPrompt, !isPrompt, next.lastUserPrompt == nil,
           let reported = context?.reportedTranscriptPath, !reported.isEmpty,
           !next.promptBackfillAttempted {
            next.promptBackfillAttempted = true
            effects.append(.backfillPrompt(transcriptPath: reported))
        }

        if capabilities.permissionModeFromTranscript {
            if let path = context?.reportedTranscriptPath ?? previous.runtime.transcriptPath, !path.isEmpty {
                effects.append(.refreshPermissionMode(transcriptPath: path))
            }
        } else if helper == nil, !isHelperLifecycle, let mode = context?.permissionMode {
            next.permissionMode = mode
        }

        let commandChangesPullRequests = (rawInput?["command"] as? String)
            .map(SessionStore.commandLikelyChangedPullRequests) ?? false
        switch kind {
        case .toolStarted where commandChangesPullRequests:
            next.armedPullRequestTools.insert(tool?.id ?? "")
        case .toolFinished:
            let consumedArm = next.armedPullRequestTools.remove(tool?.id ?? "") != nil
            if consumedArm || commandChangesPullRequests {
                effects.append(.invalidatePullRequests(cwd: cwd))
            }
        default:
            break
        }
        // A helper's events run in its parent's process and folder: the parent's own events keep those current.
        if helper == nil {
            effects.append(.refreshGitBranch(cwd: cwd))

            let previousHostProcessId = next.runtime.processId
            if let context { next.mergeRuntime(context, capabilities: capabilities) }
            if capabilities.accounts { effects.append(.noteClaudeAccount) }
            if capabilities.namesSessionsByProcess, let processId = next.runtime.processId {
                if context?.processId != nil {
                    effects.append(.refreshSessionName(processId: processId, recheck: false))
                } else if case .turnEnded = kind {
                    effects.append(.refreshSessionName(processId: processId, recheck: true))
                }
            }
            if let hostProcessId = next.runtime.processId,
               hostProcessId != previousHostProcessId,
               pid_t(exactly: hostProcessId) != nil {
                effects.append(.resolveHostBundle(processId: hostProcessId))
            }
            if fromHook, capabilities.threadMetadata, context?.reportedTranscriptPath != nil {
                effects.append(.refreshThreadMetadata)
            }
        }

        let previousTask = previous.task
        switch kind {
        case .promptSubmitted(let record):
            if record.text != nil || record.hasAttachments {
                next.recordUserPrompt(record, now: now)
            }
            // A finished helper's notification continues the conversation: its feed stays, and so does a card
            // a still-running helper is waiting on.
            let isTaskNotification = SessionData.isTaskNotificationPrompt(record.text)
            if !isTaskNotification {
                next.clearRecentEvents()
                next.clearAssistantMessages()
            }
            if !isTaskNotification || next.pendingQuestionLiveHelperId == nil {
                rearm = next.clearPendingQuestions() || rearm
            }
            let isSlashCommand = SessionStore.isLocalSlashCommand(record.text)
            if isSlashCommand {
                rearm = next.updateTask(.idle, now: now) || rearm
            } else {
                effects.append(.advanceSpinnerVerb)
                rearm = next.updateTask(next.pendingQuestions.isEmpty ? .working : .waiting, now: now) || rearm
            }
            if fromHook {
                if let transcriptPath {
                    effects.append(.markTranscriptPosition(path: transcriptPath))
                } else {
                    effects.append(.cancelPositionMark)
                }
                if next.isInteractive, let transcriptPath {
                    effects.append(.watchTranscript(path: transcriptPath))
                }
                if next.isInteractive, capabilities.usageResumeTriggers, !isSlashCommand {
                    effects.append(.usage(.promptSubmitted))
                }
            }

        case .compacting:
            rearm = next.updateTask(.compacting, now: now) || rearm

        case .sessionStarted:
            if fromHook {
                if capabilities.marksTranscriptOnSessionStart, let transcriptPath {
                    effects.append(.markTranscriptPosition(path: transcriptPath))
                    if next.isInteractive { effects.append(.watchTranscript(path: transcriptPath)) }
                }
                if capabilities.usageResumeTriggers { effects.append(.usage(.sessionStarted)) }
            }

        case .toolStarted(let call, let requestId):
            let isQuestion = call.name == "AskUserQuestion"
            if fromHook, next.isInteractive { effects += watchForCancel(capabilities, transcriptPath) }
            if let helper {
                next.touchHelper(helper.id, type: helper.type, description: helper.description, task: isQuestion ? .waiting : .working, now: now)
            } else if let name = call.name, SessionEvent.subagentSpawnTools.contains(name) {
                next.recordHelperSpawn(
                    toolUseId: call.id,
                    type: rawInput?["subagent_type"] as? String,
                    description: SessionEvent.spawnDescription(rawInput)
                )
            }
            next.recordPreToolUse(tool: call.name, toolInput: rawInput, toolUseId: call.id, helperId: helper?.id, now: now)
            if let path = MergeGuard.touchedFilePath(tool: call.name, toolInput: rawInput, cwd: next.cwd) {
                next.noteTouchedFile(path, at: now)
            }
            if isQuestion {
                rearm = next.updateTask(.waiting, now: now) || rearm
                next.setPendingQuestions(
                    SessionStore.parseQuestions(from: call.input),
                    responseContext: responseContext(
                        capabilities: capabilities, requestId: requestId, event: .preToolUse, call: call,
                        suggestions: nil, cwd: cwd, kind: .askUserQuestion
                    ),
                    helperId: helper?.id,
                    now: now
                )
            } else {
                rearm = settlePendingQuestion(&next, afterToolEventFrom: helper?.id, now: now) || rearm
            }

        case .permissionRequested(let call, let suggestions, let requestId):
            if let helper { next.touchHelper(helper.id, type: helper.type, description: helper.description, task: .waiting, now: now) }
            if fromHook, next.isInteractive { effects += watchForCancel(capabilities, transcriptPath) }
            rearm = next.updateTask(.waiting, now: now) || rearm
            if call.name == "AskUserQuestion" {
                next.setPendingQuestions(
                    SessionStore.parseQuestions(from: call.input),
                    responseContext: responseContext(
                        capabilities: capabilities, requestId: requestId, event: .permissionRequest, call: call,
                        suggestions: suggestions, cwd: cwd, kind: .askUserQuestion
                    ),
                    helperId: helper?.id,
                    now: now
                )
            } else {
                next.setPendingQuestions(
                    [SessionStore.buildPermissionQuestion(
                        provider: provider, tool: call.name, toolInput: call.input, permissionSuggestions: suggestions
                    )],
                    responseContext: responseContext(
                        capabilities: capabilities, requestId: requestId, event: .permissionRequest, call: call,
                        suggestions: suggestions, cwd: cwd, kind: .permissionRequest
                    ),
                    helperId: helper?.id,
                    now: now
                )
            }

        case .toolFinished(let call, let succeeded):
            if let helper {
                next.touchHelper(helper.id, type: helper.type, description: helper.description, task: .working, now: now)
            } else if let name = call.name, SessionEvent.subagentSpawnTools.contains(name), let spawned = call.spawnedAgentId {
                next.linkHelperSpawn(
                    toolUseId: call.id,
                    helperId: spawned,
                    type: rawInput?["subagent_type"] as? String,
                    description: SessionEvent.spawnDescription(rawInput)
                )
            }
            next.recordPostToolUse(tool: call.name, toolInput: rawInput, toolUseId: call.id, success: succeeded, helperId: helper?.id, now: now)
            rearm = settlePendingQuestion(&next, afterToolEventFrom: helper?.id, now: now) || rearm
            if helper == nil, fromHook, let transcriptPath { effects.append(.syncTranscript(path: transcriptPath)) }

        case .turnEnded(let reply, let running, let reportedFailure):
            if let running {
                next.reconcileHelpers(running: running, now: now)
            } else {
                next.pruneStaleHelpers(now: now, staleAfter: SessionLifecycle.staleHelperInterval)
            }
            next.clearHelperSpawns()
            if reportedFailure {
                next.lastTurnWasClean = false
                next.cleanTurnStreak = 0
            }
            if next.task != .idle { effects.append(.refreshDiff) }
            // A background helper can still be waiting on its card after the parent's turn ends: the parent keeps
            // waiting, and the finish is not announced over the open card.
            if next.pendingQuestionLiveHelperId != nil, !next.pendingQuestions.isEmpty {
                rearm = next.updateTask(.waiting, now: now) || rearm
            } else {
                rearm = next.clearPendingQuestions() || rearm
                rearm = next.updateTask(.idle, now: now) || rearm
                let failed = reportedFailure || endedOnError(
                    lastFinished: next.recentEvents.last { $0.status != .running },
                    lastReplyAt: next.recentAssistantMessages.last?.timestamp,
                    since: next.promptSubmitTime ?? .distantPast
                )
                // Unseen unless it isn't interactive, or its terminal is in front: the user watched it finish. A T3 Code
                // delegate reporting back, or a chat stopping to wait on its delegates, hands the user nothing yet.
                next.unseen = finishIsFinal && next.isInteractive && !terminalFocused ? (failed ? .failed : .finished) : nil
                if finishIsFinal {
                    effects.append(.attention(.finished(
                        failed: failed,
                        wasBusy: previousTask == .working || previousTask == .compacting
                    )))
                }
            }
            if fromHook {
                effects.append(.stopWatchingTranscript)
                if let transcriptPath {
                    effects.append(.syncTranscript(path: transcriptPath))
                } else if let reply {
                    next.recordAssistantMessages([reply], now: now)
                }
                effects.append(.usage(.turnEnded))
            }

        case .helperStarted(let id):
            next.startHelper(id, type: helper?.type, description: helper?.description, now: now)

        case .helperStopped(let id):
            let stopped = id ?? next.runningHelpers.sorted().first { $0.hasPrefix(SessionLifecycle.anonymousHelperPrefix) }
            if let stopped {
                next.finishHelper(stopped, now: now)
                if next.pendingQuestionHelperId == stopped, !next.pendingQuestions.isEmpty {
                    rearm = next.clearPendingQuestions() || rearm
                    rearm = next.updateTask(next.isProcessing ? .working : .idle, now: now) || rearm
                }
            }

        default:
            break
        }

        // A helper at work keeps its parent awake; a sleeping parent wakes when one does something, to waiting
        // when it has an open question.
        if helper != nil || isHelperLifecycle { rearm = true }
        if helper != nil || isHelperLifecycle, next.task == .sleeping {
            let awake: LazyNotchTask = next.isProcessing ? .working : .idle
            next.updateTask(next.pendingQuestions.isEmpty ? awake : .waiting, now: now)
        }

        // Once its card is cleared or replaced, nothing can answer that request, so free its waiting hook.
        if let previousRequestId = previous.pendingQuestionResponseContext?.requestId,
           next.pendingQuestionResponseContext?.requestId != previousRequestId {
            effects.append(.abandonInteraction(requestId: previousRequestId))
        }
        if !observation.isCatchUp, next.task == .waiting {
            if previousTask != .waiting {
                effects.append(.attention(.needsYou(ask: next.pendingQuestions.first?.question)))
            } else if case .permissionRequested(_, _, let requestId?) = kind,
                      requestId != previous.pendingQuestionResponseContext?.requestId {
                // A second request replaced the card (parallel subagents): chime, but don't glow, show or announce again.
                effects.append(.attention(.anotherRequest))
            }
        }
    }

    /// Gemini CLI and Copilot CLI write a cancel only to their session file. It may not exist yet at the first prompt, so each
    /// tool and each wait picks it up from where it ends.
    private static func watchForCancel(_ capabilities: ProviderCapabilities, _ path: String?) -> [SessionEffect] {
        guard capabilities.reportsWaits, let path else { return [] }
        return [.markTranscriptPosition(path: path), .watchTranscript(path: path)]
    }

    /// A tool event means its agent moved past any card it raised. The parent keeps waiting while another
    /// agent's card is open; otherwise its own events mean it is working. Returns true when the timer must re-arm.
    private static func settlePendingQuestion(_ next: inout SessionLifecycle, afterToolEventFrom helperId: String?, now: Date) -> Bool {
        var rearm = false
        let settledOwnCard = next.isPendingQuestion(ownedBy: helperId)
        if settledOwnCard { rearm = next.clearPendingQuestions() }
        if helperId == nil {
            rearm = next.updateTask(next.pendingQuestions.isEmpty ? .working : .waiting, now: now) || rearm
        } else if settledOwnCard {
            rearm = next.updateTask(next.isProcessing ? .working : .idle, now: now) || rearm
        }
        return rearm
    }

    private static func responseContext(
        capabilities: ProviderCapabilities,
        requestId: String?,
        event: NormalizedAgentEvent,
        call: ToolCall,
        suggestions: [AnyCodable]?,
        cwd: String,
        kind: PendingQuestionResponseContext.Kind
    ) -> PendingQuestionResponseContext? {
        guard capabilities.permissionPrompts, let requestId else { return nil }
        return PendingQuestionResponseContext(
            requestId: requestId,
            hookEventName: event.rawValue,
            tool: call.name,
            toolInput: call.input,
            permissionSuggestions: suggestions,
            cwd: cwd,
            kind: kind
        )
    }
}

private extension SessionLifecycle {
    mutating func recordAssistantMessagesIfAny(_ messages: [AssistantMessage], now: Date) {
        if !messages.isEmpty { recordAssistantMessages(messages, now: now) }
    }
}
