import XCTest
@testable import lazynotch

/// The transition table, one test per row. Pure: no store, no singletons, no sleeps. The clock is `t0 + seconds`.
@MainActor
final class SessionReducerTests: XCTestCase {
    private let t0 = Date(timeIntervalSinceReferenceDate: 10_000)
    private let claudeKey = ProviderSessionKey(provider: .claude, rawSessionId: "reducer-claude")
    private let codexKey = ProviderSessionKey(provider: .codex, rawSessionId: "reducer-codex")
    private let devinKey = ProviderSessionKey(provider: .devin, rawSessionId: "reducer-devin")

    // MARK: Helpers

    private func fresh(isInteractive: Bool = true) -> SessionLifecycle {
        SessionLifecycle(cwd: "/tmp/work", isInteractive: isInteractive, lastActivity: t0)
    }

    private func hookContext(
        transcriptPath: String? = nil,
        processId: Int? = nil,
        permissionMode: String? = nil
    ) -> ObservedContext {
        ObservedContext(
            cwd: "/tmp/work",
            transcriptPath: transcriptPath,
            reportedTranscriptPath: transcriptPath,
            processId: processId,
            permissionMode: permissionMode
        )
    }

    private func hook(
        _ kind: AgentObservation.Kind,
        key: ProviderSessionKey? = nil,
        context: ObservedContext? = nil
    ) -> AgentObservation {
        AgentObservation(sessionKey: key ?? claudeKey, context: context ?? hookContext(), kind: kind)
    }

    private func bare(_ kind: AgentObservation.Kind, key: ProviderSessionKey? = nil) -> AgentObservation {
        AgentObservation(sessionKey: key ?? claudeKey, context: nil, kind: kind)
    }

    private func reduce(
        _ state: SessionLifecycle,
        _ observation: AgentObservation,
        after seconds: TimeInterval = 1,
        terminalFocused: Bool = false
    ) -> (SessionLifecycle, [SessionEffect]) {
        SessionReducer.reduce(
            state, observation, capabilities: observation.sessionKey.provider.capabilities,
            now: t0.addingTimeInterval(seconds), terminalFocused: terminalFocused
        )
    }

    private func call(_ name: String? = "Bash", id: String? = "tool-1", input: [String: AnyCodable]? = nil) -> ToolCall {
        ToolCall(id: id, name: name, input: input)
    }

    private func working(_ state: SessionLifecycle = SessionLifecycle(cwd: "/tmp/work", lastActivity: Date(timeIntervalSinceReferenceDate: 10_000))) -> SessionLifecycle {
        var state = state
        state.updateProcessingState(isProcessing: true, now: t0)
        state.updateTask(.working, now: t0)
        return state
    }

    private func waiting(requestId: String? = "req-1") -> SessionLifecycle {
        var state = working()
        state.updateTask(.waiting, now: t0)
        state.setPendingQuestions(
            [PendingQuestion(question: "Run it?", header: nil, options: [("Yes", nil)])],
            responseContext: requestId.map {
                PendingQuestionResponseContext(
                    requestId: $0, hookEventName: "PermissionRequest", toolInput: nil,
                    permissionSuggestions: nil, kind: .permissionRequest
                )
            },
            now: t0
        )
        return state
    }

    private func questionInput(_ question: String, labels: [String]) -> [String: AnyCodable] {
        let options: [[String: Any]] = labels.map { ["label": $0] }
        let questions: [[String: Any]] = [["question": question, "options": options]]
        return ["questions": AnyCodable(questions)]
    }

    private func answer(_ text: String = "You allowed Bash") -> SessionAnswer {
        SessionAnswer(id: "a1", timestamp: t0, text: text)
    }

    // MARK: Prompt

    func testPromptSubmitStartsATurnAndClearsTheLastOne() {
        var state = fresh()
        state.recordPreToolUse(tool: "Read", toolInput: nil, toolUseId: "old", now: t0)
        state.recordAssistantMessages([AssistantMessage(id: "m", text: "old reply", timestamp: t0)], now: t0)

        let (next, effects) = reduce(state, hook(
            .promptSubmitted(PromptRecord(text: "fix the bug")),
            context: hookContext(transcriptPath: "/tmp/t.jsonl")
        ))

        XCTAssertEqual(next.task, .working)
        XCTAssertTrue(next.isProcessing)
        XCTAssertEqual(next.lastUserPrompt, "fix the bug")
        XCTAssertEqual(next.promptSubmitTime, t0.addingTimeInterval(1))
        XCTAssertTrue(next.recentEvents.isEmpty)
        XCTAssertTrue(next.recentAssistantMessages.isEmpty)
        XCTAssertTrue(effects.contains(.advanceSpinnerVerb))
        XCTAssertTrue(effects.contains(.markTranscriptPosition(path: "/tmp/t.jsonl")))
        XCTAssertTrue(effects.contains(.watchTranscript(path: "/tmp/t.jsonl")))
        XCTAssertTrue(effects.contains(.usage(.promptSubmitted)))
    }

    func testANewPromptKeepsTheLastFiveTurns() {
        var state = fresh()
        for turn in 1...7 {
            state = reduce(state, hook(.promptSubmitted(PromptRecord(text: "ask \(turn)")))).0
            state.recordAssistantMessages([AssistantMessage(id: "r\(turn)", text: "reply \(turn)", timestamp: Date())], now: Date())
        }
        XCTAssertEqual(state.lastUserPrompt, "ask 7")
        XCTAssertEqual(state.earlierTurns.map(\.prompt), ["ask 2", "ask 3", "ask 4", "ask 5", "ask 6"])
        XCTAssertEqual(state.earlierTurns.last?.reply?.text, "reply 6")
    }

    func testPromptWithoutATranscriptCancelsThePositionMarkAndWatchesNothing() {
        let (_, effects) = reduce(fresh(), hook(.promptSubmitted(PromptRecord(text: "hi"))))

        XCTAssertTrue(effects.contains(.cancelPositionMark))
        XCTAssertFalse(effects.contains { if case .watchTranscript = $0 { true } else { false } })
    }

    func testLocalSlashCommandIdlesTheTaskButLeavesTheTurnProcessing() {
        // Quirk kept: the busy table marks the prompt busy, then the slash command only idles the task.
        let (next, effects) = reduce(working(), hook(.promptSubmitted(PromptRecord(text: "/clear"))))

        XCTAssertEqual(next.task, .idle)
        XCTAssertTrue(next.isProcessing)
        XCTAssertFalse(effects.contains(.advanceSpinnerVerb))
        XCTAssertFalse(effects.contains(.usage(.promptSubmitted)))
    }

    func testPromptWithNoTextAndNoAttachmentsKeepsTheLastPrompt() {
        var state = fresh()
        state.lastUserPrompt = "kept"

        let (next, _) = reduce(state, hook(.promptSubmitted(PromptRecord(text: nil))))

        XCTAssertEqual(next.lastUserPrompt, "kept")
        XCTAssertEqual(next.task, .working)
    }

    func testPromptClearsAWaitingCardAndRearmsTheSleepTimer() {
        let (next, effects) = reduce(waiting(), hook(.promptSubmitted(PromptRecord(text: "go"))))

        XCTAssertTrue(next.pendingQuestions.isEmpty)
        XCTAssertNil(next.waitingSince)
        XCTAssertTrue(effects.contains(.armSleepTimer))
    }

    func testNonInteractivePromptStartsNoWatcherAndNoUsageTrigger() {
        let (_, effects) = reduce(fresh(isInteractive: false), hook(
            .promptSubmitted(PromptRecord(text: "hi")),
            context: hookContext(transcriptPath: "/tmp/t.jsonl")
        ))

        XCTAssertTrue(effects.contains(.markTranscriptPosition(path: "/tmp/t.jsonl")))
        XCTAssertFalse(effects.contains(.watchTranscript(path: "/tmp/t.jsonl")))
        XCTAssertFalse(effects.contains(.usage(.promptSubmitted)))
    }

    func testCodexPromptNeverTriggersUsageResume() {
        let (_, effects) = reduce(fresh(), hook(.promptSubmitted(PromptRecord(text: "hi")), key: codexKey))

        XCTAssertFalse(effects.contains(.usage(.promptSubmitted)))
    }

    func testHarnessInjectedPromptKeepsTheVisiblePrompt() {
        var state = fresh()
        state.lastUserPrompt = "real prompt"

        let (next, _) = reduce(state, hook(.promptSubmitted(PromptRecord(text: "<system-reminder>x</system-reminder>"))))

        XCTAssertEqual(next.lastUserPrompt, "real prompt")
        XCTAssertEqual(next.promptSubmitTime, t0.addingTimeInterval(1))
    }

    // MARK: Tools

    func testToolStartedRecordsARunningEventAndKeepsWorking() {
        let (next, _) = reduce(fresh(), hook(.toolStarted(call("Bash", input: ["command": AnyCodable("ls")]), requestId: nil)))

        XCTAssertEqual(next.task, .working)
        XCTAssertTrue(next.isProcessing)
        XCTAssertEqual(next.recentEvents.map(\.status), [.running])
        XCTAssertEqual(next.recentEvents.first?.tool, "Bash")
    }

    func testToolStartedClearsAnOpenCard() {
        let (next, effects) = reduce(waiting(), hook(.toolStarted(call("Read"), requestId: nil)))

        XCTAssertTrue(next.pendingQuestions.isEmpty)
        XCTAssertEqual(next.task, .working)
        XCTAssertTrue(effects.contains(.abandonInteraction(requestId: "req-1")))
        XCTAssertTrue(effects.contains(.armSleepTimer))
    }

    func testAskUserQuestionViaPreToolUseWaitsOnTheUserWithTheQuestionCard() {
        let input = questionInput("Which path?", labels: ["Fast", "Safe"])

        let (next, effects) = reduce(working(), hook(.toolStarted(call("AskUserQuestion", input: input), requestId: "ask-1")))

        XCTAssertEqual(next.task, .waiting)
        XCTAssertEqual(next.waitingSince, t0.addingTimeInterval(1))
        XCTAssertEqual(next.pendingQuestions.map(\.question), ["Which path?"])
        XCTAssertEqual(next.pendingQuestionResponseContext?.requestId, "ask-1")
        XCTAssertEqual(next.pendingQuestionResponseContext?.kind, .askUserQuestion)
        XCTAssertEqual(next.pendingQuestionResponseContext?.hookEventName, "PreToolUse")
        XCTAssertTrue(effects.contains(.attention(.needsYou(ask: "Which path?"))))
    }

    func testOnlyClaudeBuildsAResponseContext() {
        let input = questionInput("Q?", labels: ["A"])

        let (next, _) = reduce(working(), hook(.toolStarted(call("AskUserQuestion", input: input), requestId: "ask-1"), key: codexKey))

        XCTAssertEqual(next.task, .waiting)
        XCTAssertNil(next.pendingQuestionResponseContext)
    }

    func testPermissionRequestWaitsWithAPermissionCardAndEndsTheTurn() {
        // Quirk kept: a permission request is "not busy", so it ends the turn (the mascot's clean-turn streak counts it).
        var state = working()
        state.recordPreToolUse(tool: "Bash", toolInput: nil, toolUseId: "t", now: t0)

        let (next, effects) = reduce(state, hook(.permissionRequested(
            call("Bash", id: "t", input: ["command": AnyCodable("rm -rf build")]),
            suggestions: nil,
            requestId: "perm-1"
        )))

        XCTAssertEqual(next.task, .waiting)
        XCTAssertFalse(next.isProcessing)
        XCTAssertEqual(next.cleanTurnStreak, 1)
        XCTAssertEqual(next.lastTurnEndedAt, t0.addingTimeInterval(1))
        XCTAssertEqual(next.pendingQuestions.count, 1)
        XCTAssertEqual(next.pendingQuestionResponseContext?.kind, .permissionRequest)
        XCTAssertEqual(next.pendingQuestionResponseContext?.hookEventName, "PermissionRequest")
        XCTAssertTrue(effects.contains(.attention(.needsYou(ask: next.pendingQuestions.first?.question))))
    }

    func testPermissionRequestForAskUserQuestionBuildsTheQuestionCard() {
        let input = questionInput("Q?", labels: ["A"])

        let (next, _) = reduce(working(), hook(.permissionRequested(call("AskUserQuestion", input: input), suggestions: nil, requestId: "p")))

        XCTAssertEqual(next.pendingQuestionResponseContext?.kind, .askUserQuestion)
        XCTAssertEqual(next.pendingQuestions.map(\.question), ["Q?"])
    }

    func testToolFinishedClosesTheRunningEventAndResumesWorking() {
        var state = working()
        state.recordPreToolUse(tool: "Bash", toolInput: nil, toolUseId: "t1", now: t0)

        let (next, effects) = reduce(state, hook(
            .toolFinished(call("Bash", id: "t1"), succeeded: true),
            context: hookContext(transcriptPath: "/tmp/t.jsonl")
        ))

        XCTAssertEqual(next.recentEvents.map(\.status), [.success])
        XCTAssertEqual(next.task, .working)
        XCTAssertTrue(effects.contains(.syncTranscript(path: "/tmp/t.jsonl")))
    }

    func testATurnTheProviderReportsAsFailedReadsAsFailed() {
        let (next, _) = reduce(working(), hook(.turnEnded(reply: nil, failed: true)))

        XCTAssertEqual(next.unseen, .failed)
        XCTAssertFalse(next.lastTurnWasClean)
    }

    func testFailedToolMakesTheTurnUnclean() {
        var state = working()
        state.recordPreToolUse(tool: "Bash", toolInput: nil, toolUseId: "t1", now: t0)

        let (afterTool, _) = reduce(state, hook(.toolFinished(call("Bash", id: "t1"), succeeded: false)))
        let (afterStop, _) = reduce(afterTool, hook(.turnEnded(reply: nil)), after: 2)

        XCTAssertEqual(afterTool.recentEvents.map(\.status), [.error])
        XCTAssertFalse(afterStop.lastTurnWasClean)
        XCTAssertEqual(afterStop.cleanTurnStreak, 0)
    }

    func testToolFinishedClearsAPermissionCardAndRearms() {
        let (next, effects) = reduce(waiting(), hook(.toolFinished(call("Bash"), succeeded: true)))

        XCTAssertTrue(next.pendingQuestions.isEmpty)
        XCTAssertEqual(next.task, .working)
        XCTAssertTrue(effects.contains(.abandonInteraction(requestId: "req-1")))
        XCTAssertEqual(effects.filter { $0 == .armSleepTimer }.count, 1)
    }

    func testTranscriptParsedToolEventsEmitNoRunnerEffects() {
        // No context: the parser's own events. No sync loop, no attention.
        let (_, effects) = reduce(fresh(), bare(.toolFinished(call("Bash"), succeeded: true), key: codexKey))

        XCTAssertFalse(effects.contains { if case .syncTranscript = $0 { true } else { false } })
        XCTAssertFalse(effects.contains { if case .attention = $0 { true } else { false } })
    }

    func testTranscriptParsedPermissionRequestWaitsAndAsksForAttention() {
        let (next, effects) = reduce(fresh(), bare(.permissionRequested(call("Bash"), suggestions: nil, requestId: nil), key: codexKey))

        XCTAssertEqual(next.task, .waiting)
        XCTAssertEqual(next.pendingQuestions.count, 1)
        XCTAssertNil(next.pendingQuestionResponseContext)
        XCTAssertTrue(effects.contains(.attention(.needsYou(ask: next.pendingQuestions.first?.question))))
    }

    // MARK: Stop

    func testStopIdlesTheTaskAndAsksForAFinishedMoment() {
        let (next, effects) = reduce(working(), hook(
            .turnEnded(reply: nil),
            context: hookContext(transcriptPath: "/tmp/t.jsonl")
        ))

        XCTAssertEqual(next.task, .idle)
        XCTAssertFalse(next.isProcessing)
        XCTAssertTrue(next.lastTurnWasClean)
        XCTAssertEqual(next.cleanTurnStreak, 1)
        XCTAssertTrue(effects.contains(.attention(.finished(failed: false, wasBusy: true))))
        XCTAssertTrue(effects.contains(.stopWatchingTranscript))
        XCTAssertTrue(effects.contains(.syncTranscript(path: "/tmp/t.jsonl")))
        XCTAssertTrue(effects.contains(.usage(.turnEnded)))
    }

    func testStopAfterAFailedToolReportsFailed() {
        var state = working()
        state.recordPreToolUse(tool: "Bash", toolInput: nil, toolUseId: "t", now: t0)
        state.recordPostToolUse(tool: "Bash", toolUseId: "t", success: false, now: t0.addingTimeInterval(0.5))

        let (_, effects) = reduce(state, hook(.turnEnded(reply: nil)))

        XCTAssertTrue(effects.contains(.attention(.finished(failed: true, wasBusy: true))))
    }

    func testStopFromIdleIsNotBusyAndRefreshesNoDiff() {
        let (_, effects) = reduce(fresh(), hook(.turnEnded(reply: nil)))

        XCTAssertTrue(effects.contains(.attention(.finished(failed: false, wasBusy: false))))
        XCTAssertFalse(effects.contains(.refreshDiff))
    }

    func testStopRefreshesTheDiffOnlyWhenTheTaskWasNotIdle() {
        let (_, fromWorking) = reduce(working(), hook(.turnEnded(reply: nil)))
        XCTAssertTrue(fromWorking.contains(.refreshDiff))

        var sleeping = fresh()
        sleeping.updateTask(.sleeping, now: t0)
        let (_, fromSleeping) = reduce(sleeping, hook(.turnEnded(reply: nil)))
        XCTAssertTrue(fromSleeping.contains(.refreshDiff))
    }

    func testStopPrunesHelpersSilentForTenMinutesButKeepsFreshOnes() {
        var state = working()
        state.insertRunningHelper("old", now: t0, seenAt: t0.addingTimeInterval(-SessionLifecycle.staleHelperInterval - 60))
        state.insertRunningHelper("fresh", now: t0)

        let (next, _) = reduce(state, hook(.turnEnded(reply: nil)))

        XCTAssertEqual(next.runningHelpers, ["fresh"])
    }

    func testStopWithoutATranscriptKeepsTheHookReply() {
        let reply = AssistantMessage(id: "r", text: "done", timestamp: t0)

        let (next, effects) = reduce(working(), hook(.turnEnded(reply: reply), key: devinKey))

        XCTAssertEqual(next.recentAssistantMessages.map(\.text), ["done"])
        XCTAssertFalse(effects.contains { if case .syncTranscript = $0 { true } else { false } })
    }

    func testStopWithATranscriptLeavesTheReplyToTheParser() {
        let reply = AssistantMessage(id: "r", text: "done", timestamp: t0)

        let (next, _) = reduce(working(), hook(
            .turnEnded(reply: reply), key: devinKey, context: hookContext(transcriptPath: "/tmp/t.jsonl")
        ))

        XCTAssertTrue(next.recentAssistantMessages.isEmpty)
    }

    func testStopClearsACardLeftBehind() {
        let (next, effects) = reduce(waiting(), hook(.turnEnded(reply: nil)))

        XCTAssertTrue(next.pendingQuestions.isEmpty)
        XCTAssertEqual(next.task, .idle)
        XCTAssertTrue(effects.contains(.abandonInteraction(requestId: "req-1")))
    }

    func testClaudeStopRechecksTheSessionNameAfterTheReply() {
        var state = fresh()
        state.runtime.processId = 4242

        let (_, effects) = reduce(state, hook(.turnEnded(reply: nil)))

        XCTAssertTrue(effects.contains(.refreshSessionName(processId: 4242, recheck: true)))
    }

    // MARK: Helpers

    private func helperHook(_ kind: AgentObservation.Kind, id: String = "h1", type: String? = "Explore", context: ObservedContext? = nil) -> AgentObservation {
        var observation = hook(kind, context: context)
        observation.helper = HelperRef(id: id, type: type)
        return observation
    }

    func testHelperToolEventLeavesProcessingTaskAndRuntimeAlone() {
        var state = working()
        state.updateTask(.waiting, now: t0)

        let (next, effects) = reduce(state, helperHook(.toolStarted(call("Read"), requestId: nil), context: hookContext(processId: 99)))

        XCTAssertEqual(next.runningHelpers, ["h1"])
        XCTAssertTrue(next.isProcessing)
        XCTAssertEqual(next.task, .waiting)
        XCTAssertNil(next.runtime.processId, "a helper event skips the runtime merge")
        XCTAssertEqual(effects, [.armSleepTimer], "a helper at work only keeps its parent awake")
        XCTAssertTrue(next.recentEvents.isEmpty, "a helper's tool calls stay out of the parent's feed")
        XCTAssertEqual(next.helpers["h1"]?.events.map(\.tool), ["Read"])
    }

    func testHelperStartAndStopLeaveTheParentsProcessingAlone() {
        let (started, _) = reduce(fresh(), helperHook(.helperStarted(id: "h1")))
        XCTAssertFalse(started.isProcessing, "a helper starting says nothing about its parent")
        XCTAssertEqual(started.runningHelpers, ["h1"])
        XCTAssertEqual(started.helpers["h1"]?.type, "Explore")

        let (stopped, _) = reduce(working(), helperHook(.helperStopped(id: "h1")), after: 2)
        XCTAssertTrue(stopped.isProcessing, "a helper stopping never flips the parent")
        XCTAssertTrue(stopped.runningHelpers.isEmpty)
    }

    func testHelperGetsTheDescriptionOfTheParentsAgentCall() {
        let agentCall = call("Agent", id: "spawn-1", input: [
            "subagent_type": AnyCodable("Explore"), "description": AnyCodable("Find auth handlers"),
        ])
        let (spawned, _) = reduce(working(), hook(.toolStarted(agentCall, requestId: nil)))
        let (started, _) = reduce(spawned, helperHook(.helperStarted(id: "h1")), after: 2)

        XCTAssertEqual(started.helpers["h1"]?.title, "Find auth handlers")
        XCTAssertEqual(started.helpers["h1"]?.label, "Explore · Find auth handlers")
        XCTAssertEqual(started.helpers["h1"]?.spawnToolUseId, "spawn-1")
    }

    func testAgentResultLinksTheExactHelperOverCallOrder() {
        var state = working()
        for (id, description) in [("spawn-1", "First"), ("spawn-2", "Second")] {
            state = reduce(state, hook(.toolStarted(call("Agent", id: id, input: [
                "subagent_type": AnyCodable("Explore"), "description": AnyCodable(description),
            ]), requestId: nil))).0
        }
        // The second call's result names h1 before h1 reports in.
        var result = call("Agent", id: "spawn-2", input: ["subagent_type": AnyCodable("Explore"), "description": AnyCodable("Second")])
        result.spawnedAgentId = "h1"
        state = reduce(state, hook(.toolFinished(result, succeeded: true))).0
        state = reduce(state, helperHook(.helperStarted(id: "h1"))).0

        XCTAssertEqual(state.helpers["h1"]?.title, "Second")
    }

    func testFinishedHelperIsNotRevivedByALateToolEventButStartResumesIt() {
        var state = reduce(working(), helperHook(.helperStarted(id: "h1"))).0
        state = reduce(state, helperHook(.helperStopped(id: "h1"))).0
        state = reduce(state, helperHook(.toolFinished(call("Read"), succeeded: true))).0
        XCTAssertTrue(state.runningHelpers.isEmpty)
        XCTAssertNotNil(state.finishedHelpers["h1"]?.finishedAt)

        state = reduce(state, helperHook(.helperStarted(id: "h1"))).0
        XCTAssertEqual(state.runningHelpers, ["h1"])
        XCTAssertNil(state.helpers["h1"]?.finishedAt)
    }

    func testHelpersCardSurvivesTheParentsToolCallsAndStop() {
        var state = reduce(working(), helperHook(.helperStarted(id: "h1"))).0
        state = reduce(state, helperHook(.permissionRequested(call("Bash"), suggestions: nil, requestId: "req-h"))).0
        XCTAssertEqual(state.task, .waiting)
        XCTAssertEqual(state.pendingQuestionLiveHelperId, "h1")
        XCTAssertEqual(state.helpers["h1"]?.task, .waiting)
        XCTAssertTrue(state.isProcessing, "a helper's request doesn't end the parent's turn")

        let (afterTool, toolEffects) = reduce(state, hook(.toolStarted(call("Read", id: "t2"), requestId: nil)))
        XCTAssertEqual(afterTool.task, .waiting)
        XCTAssertEqual(afterTool.pendingQuestionResponseContext?.requestId, "req-h")
        XCTAssertFalse(toolEffects.contains(.abandonInteraction(requestId: "req-h")))

        let (afterStop, stopEffects) = reduce(afterTool, hook(.turnEnded(reply: nil, runningHelpers: [RunningSubagent(id: "h1")])))
        XCTAssertEqual(afterStop.task, .waiting)
        XCTAssertFalse(afterStop.pendingQuestions.isEmpty)
        XCTAssertFalse(stopEffects.contains { if case .attention(.finished) = $0 { true } else { false } })
    }

    func testAnsweringAHelpersCardLeavesAFinishedParentIdle() {
        var state = reduce(working(), helperHook(.helperStarted(id: "h1"))).0
        state = reduce(state, helperHook(.permissionRequested(call("Bash"), suggestions: nil, requestId: "req-h"))).0
        state = reduce(state, hook(.turnEnded(reply: nil, runningHelpers: [RunningSubagent(id: "h1")]))).0

        let (answered, _) = reduce(state, bare(.answered(nil, delivered: true)))

        XCTAssertEqual(answered.task, .idle)
        XCTAssertTrue(answered.pendingQuestions.isEmpty)
        XCTAssertEqual(answered.helpers["h1"]?.task, .working)
    }

    func testHelperStoppingClearsItsOwnCard() {
        var state = reduce(working(), helperHook(.helperStarted(id: "h1"))).0
        state = reduce(state, helperHook(.permissionRequested(call("Bash"), suggestions: nil, requestId: "req-h"))).0

        let (next, effects) = reduce(state, helperHook(.helperStopped(id: "h1")))

        XCTAssertTrue(next.pendingQuestions.isEmpty)
        XCTAssertEqual(next.task, .working)
        XCTAssertTrue(effects.contains(.abandonInteraction(requestId: "req-h")))
    }

    func testStopFinishesHelpersClaudeNoLongerListsAndAddsOnesItDoes() {
        var state = reduce(working(), helperHook(.helperStarted(id: "gone"))).0
        state = reduce(state, hook(.turnEnded(reply: nil, runningHelpers: [
            RunningSubagent(id: "bg", agentType: "general-purpose", description: "Watch the build"),
        ]))).0

        XCTAssertEqual(state.runningHelpers, ["bg"])
        XCTAssertEqual(state.helpers["bg"]?.title, "Watch the build")
        XCTAssertNotNil(state.finishedHelpers["gone"])
    }

    func testASleepingParentWakesWhenAHelperActs() {
        var state = fresh()
        state.updateTask(.sleeping, now: t0)

        let (next, _) = reduce(state, helperHook(.toolStarted(call("Read"), requestId: nil)))

        XCTAssertEqual(next.task, .idle)
    }

    func testHelperActivityAndTranscriptRepliesKeepTheSleepTimerArmed() {
        let (_, helperEffects) = reduce(working(), helperHook(.toolStarted(call("Read"), requestId: nil)))
        XCTAssertTrue(helperEffects.contains(.armSleepTimer))

        let (_, replyEffects) = reduce(working(), bare(sync(messages: 1)))
        XCTAssertTrue(replyEffects.contains(.armSleepTimer))
    }

    func testATaskNotificationKeepsTheFeedAndAHelpersCard() {
        var state = reduce(working(), hook(.toolStarted(call("Bash", id: "own"), requestId: nil))).0
        state = reduce(state, helperHook(.helperStarted(id: "h1"))).0
        state = reduce(state, helperHook(.permissionRequested(call("Bash"), suggestions: nil, requestId: "req-h"))).0

        let (next, _) = reduce(state, hook(.promptSubmitted(PromptRecord(text: "<task-notification>done</task-notification>"))))

        XCTAssertEqual(next.recentEvents.count, 1)
        XCTAssertFalse(next.pendingQuestions.isEmpty)
        XCTAssertEqual(next.task, .waiting)
    }

    func testANewPromptClearsFinishedHelpersFromTheFeed() {
        var state = reduce(working(), helperHook(.helperStarted(id: "h1"))).0
        state = reduce(state, helperHook(.helperStopped(id: "h1"))).0
        XCTAssertEqual(state.feedHelpers.map(\.id), ["h1"])

        state = reduce(state, hook(.promptSubmitted(PromptRecord(text: "next")))).0

        XCTAssertTrue(state.feedHelpers.isEmpty)
    }

    func testTranscriptInterruptDropsHelpersEvenWhileOneIsWaiting() {
        var state = waiting()
        state.insertRunningHelper("h", now: t0)
        state.pendingQuestionHelperId = "h"

        let (next, _) = reduce(state, bare(sync(interrupted: true)))

        XCTAssertEqual(next.task, .waiting)
        XCTAssertTrue(next.runningHelpers.isEmpty)
    }

    func testHelperStoppedWithoutAnIdRemovesOneAnonymousHelper() {
        var state = fresh()
        state.insertRunningHelper("\(SessionLifecycle.anonymousHelperPrefix)1", now: t0)
        state.insertRunningHelper("named", now: t0)

        let (next, _) = reduce(state, hook(.helperStopped(id: nil)))

        XCTAssertEqual(next.runningHelpers, ["named"])
    }

    // MARK: Cards: abandon

    func testReplacingACardAbandonsTheOldRequest() {
        let (next, effects) = reduce(waiting(requestId: "old"), hook(.permissionRequested(call("Bash"), suggestions: nil, requestId: "new")))

        XCTAssertEqual(next.pendingQuestionResponseContext?.requestId, "new")
        XCTAssertTrue(effects.contains(.abandonInteraction(requestId: "old")))
    }

    func testTheSameRequestIsNotAbandoned() {
        let (_, effects) = reduce(waiting(requestId: "same"), hook(.permissionRequested(call("Bash"), suggestions: nil, requestId: "same")))

        XCTAssertFalse(effects.contains(.abandonInteraction(requestId: "same")))
    }

    func testEndingAbandonsTheOpenRequestAndStopsTracking() {
        let (next, effects) = reduce(waiting(requestId: "open"), hook(.ended))

        XCTAssertFalse(next.isProcessing)
        XCTAssertTrue(effects.contains(.abandonInteraction(requestId: "open")))
        XCTAssertTrue(effects.contains(.stopTracking(keepTranscriptPosition: false)))
        XCTAssertFalse(effects.contains(.armSleepTimer))
    }

    func testEndingClearsHelpersAndThePlan() {
        var state = working()
        state.insertRunningHelper("h", now: t0)

        let (next, _) = reduce(state, bare(.ended))

        XCTAssertTrue(next.runningHelpers.isEmpty)
        XCTAssertFalse(next.isProcessing)
    }

    func testDismissingAbandonsTheRequestAndKeepsTheTranscriptPosition() {
        let (next, effects) = reduce(waiting(requestId: "open"), bare(.dismissed))

        XCTAssertFalse(next.isProcessing)
        XCTAssertEqual(effects, [.abandonInteraction(requestId: "open"), .stopTracking(keepTranscriptPosition: true), .needsYouResolved])
    }

    // MARK: Sleep

    func testIdleTimeoutSleepsAnIdleSession() {
        let (next, effects) = reduce(fresh(), bare(.idleTimeout))

        XCTAssertEqual(next.task, .sleeping)
        XCTAssertTrue(effects.isEmpty)
    }

    func testIdleTimeoutIsIgnoredWhileWaiting() {
        let (next, _) = reduce(waiting(), bare(.idleTimeout))

        XCTAssertEqual(next.task, .waiting)
    }

    func testIdleTimeoutIsIgnoredWhileACardIsOpenEvenIfTheTaskMovedOn() {
        var state = waiting()
        state.updateTask(.working, now: t0)

        let (next, _) = reduce(state, bare(.idleTimeout))

        XCTAssertEqual(next.task, .working)
    }

    func testSleepTimerRearmsWhenTheWaitEnds() {
        var state = fresh()
        state.updateTask(.waiting, now: t0)

        let (leftWaiting, effects) = reduce(state, hook(.toolFinished(call(), succeeded: true)))

        XCTAssertEqual(leftWaiting.task, .working)
        XCTAssertTrue(effects.contains(.armSleepTimer))
    }

    func testClearingANonEmptyCardRearmsButClearingNothingDoesNot() {
        let (_, withCard) = reduce(waiting(), hook(.toolStarted(call("Read"), requestId: nil)))
        XCTAssertTrue(withCard.contains(.armSleepTimer))

        let (_, withoutCard) = reduce(working(), hook(.toolStarted(call("Read"), requestId: nil)))
        XCTAssertFalse(withoutCard.contains(.armSleepTimer), "the runner's tail re-arms hook events; the reducer only adds the transition cases")
    }

    func testTranscriptParsedToolEventsDoNotRearmTheTimer() {
        let (_, effects) = reduce(working(), bare(.toolStarted(call("Read"), requestId: nil), key: codexKey))

        XCTAssertFalse(effects.contains(.armSleepTimer))
    }

    // MARK: Compaction

    func testCompactionHookMovesToCompacting() {
        let (next, _) = reduce(working(), hook(.compacting))

        XCTAssertEqual(next.task, .compacting)
        XCTAssertTrue(next.isProcessing)
    }

    func testTokenLimitSignalCompactsAProcessingCodexSession() {
        let (next, _) = reduce(working(), bare(.compactionSignal(signal(limit: true, at: 1)), key: codexKey))

        XCTAssertEqual(next.task, .compacting)
    }

    func testAnActiveCompactionSignalHoldsCompactingAgainstAWorkingWrite() {
        var state = working()
        state.promptSubmitTime = t0
        let (compacting, _) = reduce(state, bare(.compactionSignal(signal(limit: true, at: 1)), key: codexKey))

        let (afterTool, _) = reduce(compacting, hook(.toolFinished(call(), succeeded: true), key: codexKey), after: 3)

        XCTAssertEqual(afterTool.task, .compacting)
        XCTAssertEqual(afterTool.lastActivity, t0.addingTimeInterval(3))
    }

    func testAClearedSignalReleasesTheHold() {
        var state = working()
        state.promptSubmitTime = t0
        let (compacting, _) = reduce(state, bare(.compactionSignal(signal(limit: true, at: 1)), key: codexKey))
        let (cleared, _) = reduce(compacting, bare(.compactionSignal(nil), key: codexKey), after: 2)

        let (afterTool, _) = reduce(cleared, hook(.toolFinished(call(), succeeded: true), key: codexKey), after: 3)

        XCTAssertEqual(afterTool.task, .working)
    }

    func testSignalBelowTheLimitReturnsCompactingToWorking() {
        var state = working()
        state.promptSubmitTime = t0
        let (compacting, _) = reduce(state, bare(.compactionSignal(signal(limit: true, at: 1)), key: codexKey))

        let (next, _) = reduce(compacting, bare(.compactionSignal(signal(limit: false, at: 3)), key: codexKey), after: 3)

        XCTAssertEqual(next.task, .working)
    }

    func testASignalFromBeforeThisPromptIsIgnored() {
        var state = working()
        state.promptSubmitTime = t0.addingTimeInterval(5)

        let (next, _) = reduce(state, bare(.compactionSignal(signal(limit: true, at: 1)), key: codexKey))

        XCTAssertEqual(next.task, .working)
        XCTAssertNil(next.compactionSignal)
    }

    func testCompactionSignalsAreIgnoredForOtherProviders() {
        let (next, _) = reduce(working(), bare(.compactionSignal(signal(limit: true, at: 1))))

        XCTAssertEqual(next.task, .working)
    }

    func testSignalIsIgnoredWhileNotProcessing() {
        let (next, _) = reduce(fresh(), bare(.compactionSignal(signal(limit: true, at: 1)), key: codexKey))

        XCTAssertEqual(next.task, .idle)
        XCTAssertNotNil(next.compactionSignal)
    }

    private func signal(limit: Bool, at seconds: TimeInterval) -> CodexCompactionSignal {
        CodexCompactionSignal(
            observedAt: t0.addingTimeInterval(seconds),
            totalUsageTokens: 1,
            estimatedTokenCount: nil,
            autoCompactLimit: 1,
            tokenLimitReached: limit
        )
    }

    // MARK: Transcript sync

    private func sync(messages: Int = 0, interrupted: Bool = false, watcher: Bool = true) -> AgentObservation.Kind {
        .transcriptSynced(TranscriptSync(
            messages: (0..<messages).map { AssistantMessage(id: "m\($0)", text: "still going", timestamp: t0) },
            interrupted: interrupted,
            watcherActive: watcher
        ))
    }

    func testTranscriptMessagesReviveAnIdleOrSleepingSessionWithAWatcher() {
        for start in [LazyNotchTask.idle, .sleeping] {
            var state = fresh()
            state.updateTask(start, now: t0)

            let (next, effects) = reduce(state, bare(sync(messages: 1)))

            XCTAssertEqual(next.task, .working, "\(start)")
            XCTAssertTrue(next.isProcessing)
            XCTAssertEqual(next.recentAssistantMessages.count, 1)
            XCTAssertTrue(effects.contains(.armSleepTimer))
        }
    }

    func testTranscriptMessagesDoNotReviveWithoutAWatcherOrForANonInteractiveSession() {
        let (noWatcher, _) = reduce(fresh(), bare(sync(messages: 1, watcher: false)))
        XCTAssertEqual(noWatcher.task, .idle)
        XCTAssertFalse(noWatcher.isProcessing)
        XCTAssertEqual(noWatcher.recentAssistantMessages.count, 1)

        let (headless, _) = reduce(fresh(isInteractive: false), bare(sync(messages: 1)))
        XCTAssertEqual(headless.task, .idle)
    }

    func testTranscriptInterruptIdlesAWorkingSessionAndDropsHelpers() {
        var state = working()
        state.insertRunningHelper("h", now: t0)

        let (next, _) = reduce(state, bare(sync(interrupted: true)))

        XCTAssertEqual(next.task, .idle)
        XCTAssertFalse(next.isProcessing)
        XCTAssertTrue(next.runningHelpers.isEmpty)
    }

    func testTranscriptInterruptDropsTheSessionsOwnCardAndFreesItsHook() {
        let (next, effects) = reduce(waiting(), bare(sync(interrupted: true)))

        XCTAssertEqual(next.task, .idle)
        XCTAssertTrue(next.pendingQuestions.isEmpty)
        XCTAssertTrue(effects.contains(.abandonInteraction(requestId: "req-1")))
    }

    func testTranscriptMessagesLeaveAnAnswerableCardOpen() {
        // The text written just before a question can reach the transcript after the question's hook.
        let (next, _) = reduce(waiting(), bare(sync(messages: 1)))

        XCTAssertEqual(next.task, .waiting)
        XCTAssertEqual(next.pendingQuestions.count, 1)
    }

    func testWaitingWithoutACardResumesWorkingOnlyAfterTheTwoSecondGuard() {
        var state = working()
        state.updateTask(.waiting, now: t0)

        let (tooSoon, _) = reduce(state, bare(sync()), after: 2.0)
        XCTAssertEqual(tooSoon.task, .waiting)

        let (later, effects) = reduce(state, bare(sync()), after: 2.1)
        XCTAssertEqual(later.task, .working)
        XCTAssertTrue(effects.contains(.armSleepTimer))
    }

    func testWaitingWithACardSurvivesTheTranscriptSync() {
        let (next, _) = reduce(waiting(), bare(sync()), after: 60)

        XCTAssertEqual(next.task, .waiting)
        XCTAssertEqual(next.pendingQuestions.count, 1)
    }

    // MARK: Answers

    func testADeliveredAnswerRecordsItClearsTheCardAndResumesWorking() {
        let (next, effects) = reduce(waiting(), bare(.answered(answer(), delivered: true)))

        XCTAssertEqual(next.recentAnswers.map(\.text), ["You allowed Bash"])
        XCTAssertTrue(next.pendingQuestions.isEmpty)
        XCTAssertEqual(next.task, .working)
        XCTAssertEqual(effects, [.armSleepTimer, .needsYouResolved])
    }

    func testAnUndeliveredAnswerDropsTheCardToIdleAndRecordsNothing() {
        let (next, effects) = reduce(waiting(), bare(.answered(answer(), delivered: false)))

        XCTAssertTrue(next.recentAnswers.isEmpty)
        XCTAssertTrue(next.pendingQuestions.isEmpty)
        XCTAssertEqual(next.task, .idle)
        XCTAssertEqual(effects, [.armSleepTimer, .needsYouResolved])
    }

    func testADeliveredCancelWithNoAnswerStillResumesWorking() {
        let (next, _) = reduce(waiting(), bare(.answered(nil, delivered: true)))

        XCTAssertTrue(next.recentAnswers.isEmpty)
        XCTAssertEqual(next.task, .working)
    }

    func testAnswersKeepOnlyTheLastFive() {
        var state = waiting()
        for index in 0..<5 { state.recordAnswer(SessionAnswer(id: "old\(index)", timestamp: t0, text: "old")) }

        let (next, _) = reduce(state, bare(.answered(answer(), delivered: true)))

        XCTAssertEqual(next.recentAnswers.count, 5)
        XCTAssertEqual(next.recentAnswers.last?.id, "a1")
    }

    // MARK: Expiry

    private func expired() -> SessionLifecycle {
        reduce(waiting(requestId: "r1"), bare(.interactionExpired(requestId: "r1"))).0
    }

    func testAnExpiredInteractionKeepsTheQuestionsReadableButNotAnswerable() {
        let (next, effects) = reduce(waiting(requestId: "r1"), bare(.interactionExpired(requestId: "r1")))

        XCTAssertEqual(next.pendingQuestions.map(\.question), ["Run it?"])
        XCTAssertNil(next.pendingQuestionResponseContext)
        XCTAssertEqual(next.expiredQuestionRequestId, "r1")
        XCTAssertEqual(next.task, .waiting)
        XCTAssertTrue(effects.isEmpty)
    }

    func testAnExpiredCardGoesAwayOnceTheAgentMovesOn() {
        let movedOn: [(String, AgentObservation, LazyNotchTask)] = [
            ("answered in the terminal", hook(.toolFinished(call(), succeeded: true)), .working),
            ("tool failed", hook(.toolFinished(call(), succeeded: false)), .working),
            ("next tool", hook(.toolStarted(call("Read"), requestId: nil)), .working),
            ("declined, and the agent replied", bare(sync(messages: 1)), .working),
            ("interrupted", bare(sync(interrupted: true)), .idle),
            ("new prompt", hook(.promptSubmitted(PromptRecord(text: "go"))), .working),
            ("turn ended", hook(.turnEnded(reply: nil)), .idle),
        ]
        for (name, observation, task) in movedOn {
            let (next, effects) = reduce(expired(), observation)
            XCTAssertTrue(next.pendingQuestions.isEmpty, name)
            XCTAssertNil(next.expiredQuestionRequestId, name)
            XCTAssertEqual(next.task, task, name)
            XCTAssertTrue(effects.contains(.needsYouResolved), name)
        }
    }

    func testAnExpiredCardSurvivesATranscriptSyncThatSaysNothingNew() {
        let (next, _) = reduce(expired(), bare(sync()), after: 600)

        XCTAssertEqual(next.pendingQuestions.count, 1)
        XCTAssertEqual(next.task, .waiting)
    }

    func testANewRequestReplacesAnExpiredCardWithAnAnswerableOne() {
        let (next, _) = reduce(expired(), hook(.permissionRequested(call(), suggestions: nil, requestId: "r2")))

        XCTAssertEqual(next.pendingQuestionResponseContext?.requestId, "r2")
        XCTAssertNil(next.expiredQuestionRequestId)
    }

    func testAnExpiryForAnotherRequestChangesNothing() {
        let (next, effects) = reduce(waiting(requestId: "r1"), bare(.interactionExpired(requestId: "r2")))

        XCTAssertEqual(next.pendingQuestions.count, 1)
        XCTAssertTrue(effects.isEmpty)
    }

    // MARK: Session start, runtime, lookups

    func testSessionStartedIsNotBusyAndOnlyCountsAUsageTriggerForClaude() {
        let (claude, claudeEffects) = reduce(fresh(), hook(.sessionStarted))
        XCTAssertFalse(claude.isProcessing)
        XCTAssertEqual(claude.task, .idle)
        XCTAssertTrue(claudeEffects.contains(.usage(.sessionStarted)))

        let (_, devinEffects) = reduce(fresh(), hook(.sessionStarted, key: devinKey))
        XCTAssertFalse(devinEffects.contains(.usage(.sessionStarted)))
    }

    func testCodexSessionStartMarksThePositionAndWatchesTheTranscript() {
        let (_, effects) = reduce(fresh(), hook(.sessionStarted, key: codexKey, context: hookContext(transcriptPath: "/tmp/r.jsonl")))

        XCTAssertTrue(effects.contains(.markTranscriptPosition(path: "/tmp/r.jsonl")))
        XCTAssertTrue(effects.contains(.watchTranscript(path: "/tmp/r.jsonl")))
        XCTAssertTrue(effects.contains(.refreshThreadMetadata))
    }

    func testHookContextMergesIntoTheRuntimeAndKeepsWhatItAlreadyKnew() {
        var context = hookContext(transcriptPath: "/tmp/t.jsonl", processId: 321)
        context.herdrPaneId = "pane-1"
        context.terminal = ["TERM_PROGRAM": "iTerm.app"]
        let (first, _) = reduce(fresh(), hook(.toolStarted(call(), requestId: nil), context: context))

        XCTAssertEqual(first.runtime.processId, 321)
        XCTAssertEqual(first.runtime.herdrPaneId, "pane-1")
        XCTAssertEqual(first.runtime.terminal, ["TERM_PROGRAM": "iTerm.app"])
        XCTAssertEqual(first.runtime.transcriptPath, "/tmp/t.jsonl")

        let (second, _) = reduce(first, hook(.toolStarted(call(), requestId: nil)), after: 2)
        XCTAssertEqual(second.runtime.processId, 321)
        XCTAssertEqual(second.runtime.herdrPaneId, "pane-1")
        XCTAssertEqual(second.runtime.terminal, ["TERM_PROGRAM": "iTerm.app"])
    }

    func testAnInvalidPidIsNotKept() {
        let (next, effects) = reduce(fresh(), hook(.toolStarted(call(), requestId: nil), context: hookContext(processId: -4)))

        XCTAssertNil(next.runtime.processId)
        XCTAssertFalse(effects.contains { if case .resolveHostBundle = $0 { true } else { false } })
    }

    func testANewPidAsksForTheHostBundleOnce() {
        let (first, firstEffects) = reduce(fresh(), hook(.toolStarted(call(), requestId: nil), context: hookContext(processId: 77)))
        XCTAssertTrue(firstEffects.contains(.resolveHostBundle(processId: 77)))

        let (_, again) = reduce(first, hook(.toolStarted(call(), requestId: nil), context: hookContext(processId: 77)), after: 2)
        XCTAssertFalse(again.contains { if case .resolveHostBundle = $0 { true } else { false } })
    }

    func testClaudeHookRestatesItsConfigDirectoryEveryTime() {
        var context = hookContext(transcriptPath: "/Users/me/.claude-work/projects/x/s.jsonl")
        context.claudeConfigDir = "/Users/me/.claude-work"
        let (first, _) = reduce(fresh(), hook(.toolStarted(call(), requestId: nil), context: context))
        XCTAssertEqual(first.runtime.claudeConfigDir, "/Users/me/.claude-work")
        XCTAssertEqual(first.runtime.claudeConfigDirectory?.path, "/Users/me/.claude-work")

        let (second, _) = reduce(first, hook(.toolStarted(call(), requestId: nil)), after: 2)
        XCTAssertNil(second.runtime.claudeConfigDir)
    }

    func testPermissionModeComesFromTheHookExceptHelperStartAndCodex() {
        let (claude, _) = reduce(fresh(), hook(.toolStarted(call(), requestId: nil), context: hookContext(permissionMode: "plan")))
        XCTAssertEqual(claude.permissionMode, "plan")

        let (helper, _) = reduce(fresh(), hook(.helperStarted(id: "h"), context: hookContext(permissionMode: "plan")))
        XCTAssertEqual(helper.permissionMode, "default")

        let (codex, effects) = reduce(fresh(), hook(
            .toolStarted(call(), requestId: nil), key: codexKey,
            context: hookContext(transcriptPath: "/tmp/r.jsonl", permissionMode: "plan")
        ))
        XCTAssertEqual(codex.permissionMode, "default")
        XCTAssertTrue(effects.contains(.refreshPermissionMode(transcriptPath: "/tmp/r.jsonl")))
    }

    func testPromptBackfillIsRequestedOnceForAClaudeSessionSeenMidFlight() {
        let context = hookContext(transcriptPath: "/tmp/t.jsonl")
        let (first, firstEffects) = reduce(fresh(), hook(.toolStarted(call(), requestId: nil), context: context))
        XCTAssertTrue(firstEffects.contains(.backfillPrompt(transcriptPath: "/tmp/t.jsonl")))

        let (_, second) = reduce(first, hook(.toolStarted(call(), requestId: nil), context: context), after: 2)
        XCTAssertFalse(second.contains { if case .backfillPrompt = $0 { true } else { false } })

        let (_, prompt) = reduce(fresh(), hook(.promptSubmitted(PromptRecord(text: "hi")), context: context))
        XCTAssertFalse(prompt.contains { if case .backfillPrompt = $0 { true } else { false } })
    }

    func testPullRequestToolsInvalidateTheCacheWhenTheyFinish() {
        let push: [String: AnyCodable] = ["command": AnyCodable("git push origin main")]
        let (armed, startEffects) = reduce(fresh(), hook(.toolStarted(call("Bash", id: "push-1", input: push), requestId: nil)))
        XCTAssertEqual(armed.armedPullRequestTools, ["push-1"])
        XCTAssertFalse(startEffects.contains(.invalidatePullRequests(cwd: "/tmp/work")))

        let (done, finishEffects) = reduce(armed, hook(.toolFinished(call("Bash", id: "push-1"), succeeded: true)), after: 2)
        XCTAssertTrue(finishEffects.contains(.invalidatePullRequests(cwd: "/tmp/work")))
        XCTAssertTrue(done.armedPullRequestTools.isEmpty)

        let (_, unrelated) = reduce(fresh(), hook(.toolFinished(call("Bash", id: "ls"), succeeded: true)))
        XCTAssertFalse(unrelated.contains(.invalidatePullRequests(cwd: "/tmp/work")))
    }

    func testEveryHookEventRefreshesTheGitBranchFromTheEventsCwd() {
        var context = hookContext()
        context.cwd = "/tmp/moved"

        let (_, effects) = reduce(fresh(), hook(.compacting, context: context))

        XCTAssertTrue(effects.contains(.refreshGitBranch(cwd: "/tmp/moved")))
    }

    func testEditToolsRecordTheTouchedFile() {
        let (next, _) = reduce(fresh(), hook(.toolStarted(call("Edit", input: ["file_path": AnyCodable("/tmp/work/a.swift")]), requestId: nil)))

        XCTAssertEqual(next.touchedFiles.count, 1)
        XCTAssertTrue(next.touchedFiles.keys.first?.hasSuffix("/a.swift") == true)
    }

    // MARK: Needs-you attention

    func testEnteringWaitingAsksForANeedsYouMomentFromAnySource() {
        let (_, fromHook) = reduce(working(), hook(.permissionRequested(call(), suggestions: nil, requestId: "p")))
        XCTAssertTrue(fromHook.contains { if case .attention(.needsYou) = $0 { true } else { false } })

        // A Codex approval found in the transcript is just as blocking (approved change 1).
        let (_, transcript) = reduce(working(), bare(.permissionRequested(call(), suggestions: nil, requestId: nil), key: codexKey))
        XCTAssertTrue(transcript.contains { if case .attention(.needsYou) = $0 { true } else { false } })
    }

    func testInterruptingYourOwnAgentAsksForNoMoment() {
        // Approved change 3: no "done" ear after an interrupt. Only a Stop hook says "finished".
        let (next, effects) = reduce(working(), bare(sync(interrupted: true)))

        XCTAssertEqual(next.task, .idle)
        XCTAssertFalse(effects.contains { if case .attention = $0 { true } else { false } })
    }

    func testLeavingWaitingOrEndingAWaitingSessionResolvesNeedsYou() {
        let (answered, a) = reduce(waiting(), bare(.answered(answer(), delivered: true)))
        XCTAssertNotEqual(answered.task, .waiting)
        XCTAssertTrue(a.contains(.needsYouResolved))

        let (_, ended) = reduce(waiting(), bare(.ended))
        XCTAssertTrue(ended.contains(.needsYouResolved))

        let (_, stillWaiting) = reduce(waiting(), bare(.interactionExpired(requestId: "other")))
        XCTAssertFalse(stillWaiting.contains(.needsYouResolved))
        let (_, notWaiting) = reduce(working(), bare(.ended))
        XCTAssertFalse(notWaiting.contains(.needsYouResolved))
    }

    func testASecondPermissionRequestWhileWaitingAsksForTheSoundOnly() {
        let (_, effects) = reduce(waiting(), hook(.permissionRequested(call(), suggestions: nil, requestId: "p2")))

        XCTAssertTrue(effects.contains(.attention(.anotherRequest)))
        XCTAssertFalse(effects.contains { if case .attention(.needsYou) = $0 { true } else { false } })
    }

    func testARepeatOfTheSameRequestOrOneWithoutAnIdStaysSilent() {
        let (_, same) = reduce(waiting(), hook(.permissionRequested(call(), suggestions: nil, requestId: "req-1")))
        XCTAssertFalse(same.contains { if case .attention = $0 { true } else { false } })

        let (_, noId) = reduce(waiting(), bare(.permissionRequested(call(), suggestions: nil, requestId: nil), key: codexKey))
        XCTAssertFalse(noId.contains { if case .attention = $0 { true } else { false } })
    }

    func testAnApprovalReplayedByAFirstTranscriptReadRaisesNoAlert() {
        var catchUp = bare(.permissionRequested(call(), suggestions: nil, requestId: nil), key: codexKey)
        catchUp.isCatchUp = true
        let (next, effects) = reduce(working(), catchUp)

        XCTAssertEqual(next.task, .waiting)
        XCTAssertFalse(effects.contains { if case .attention = $0 { true } else { false } })
    }

    func testAnApprovalFoundAfterTheCursorExistsStillAlerts() {
        let live = bare(.permissionRequested(call(), suggestions: nil, requestId: nil), key: codexKey)
        XCTAssertFalse(live.isCatchUp)
        let (_, effects) = reduce(working(), live)

        XCTAssertTrue(effects.contains { if case .attention(.needsYou) = $0 { true } else { false } })
    }

    // MARK: Busy table

    func testEveryHookKindIsBusyExactlyWhenItsHookNameIs() {
        let bridged: [NormalizedAgentEvent: AgentObservation.Kind] = [
            .userPromptSubmitted: .promptSubmitted(PromptRecord()),
            .sessionStarted: .sessionStarted,
            .preToolUse: .toolStarted(ToolCall(), requestId: nil),
            .postToolUse: .toolFinished(ToolCall(), succeeded: true),
            .permissionRequest: .permissionRequested(ToolCall(), suggestions: nil, requestId: nil),
            .preCompact: .compacting,
            .stop: .turnEnded(reply: nil),
            .subagentStarted: .helperStarted(id: "h"),
            .subagentStop: .helperStopped(id: nil),
            .sessionEnded: .ended,
        ]

        XCTAssertEqual(Set(bridged.keys), Set(NormalizedAgentEvent.allCases))
        for (event, kind) in bridged {
            XCTAssertEqual(kind.marksBusy, event.marksBusy, "\(event)")
        }
    }

    func testTheReducerNeverReadsTheClock() {
        // Same inputs, same outputs, regardless of when it runs.
        let state = working()
        let observation = hook(.turnEnded(reply: nil))
        let first = SessionReducer.reduce(state, observation, capabilities: observation.sessionKey.provider.capabilities, now: t0.addingTimeInterval(5))
        let second = SessionReducer.reduce(state, observation, capabilities: observation.sessionKey.provider.capabilities, now: t0.addingTimeInterval(5))

        XCTAssertEqual(first.1, second.1)
        XCTAssertEqual(first.0.lastActivity, second.0.lastActivity)
        XCTAssertEqual(first.0.lastActivity, t0.addingTimeInterval(5))
    }

    // MARK: Finished but not yet seen

    private func unseenState() -> SessionLifecycle {
        reduce(working(), hook(.turnEnded(reply: nil))).0
    }

    func testTurnEndMarksAnInteractiveSessionUnseen() {
        XCTAssertEqual(unseenState().unseen, .finished)
    }

    func testFailedTurnEndIsUnseenAsFailed() {
        var state = working()
        state.recordPreToolUse(tool: "Bash", toolInput: nil, toolUseId: "t", now: t0)
        state.recordPostToolUse(tool: "Bash", toolUseId: "t", success: false, now: t0.addingTimeInterval(0.5))
        XCTAssertEqual(reduce(state, hook(.turnEnded(reply: nil))).0.unseen, .failed)
    }

    func testNonInteractiveRunsAreNeverUnseen() {
        let state = working(fresh(isInteractive: false))
        XCTAssertNil(reduce(state, hook(.turnEnded(reply: nil))).0.unseen)
    }

    func testTurnEndingWithTheTerminalInFrontIsSeenAtOnce() {
        XCTAssertNil(reduce(working(), hook(.turnEnded(reply: nil)), terminalFocused: true).0.unseen)
    }

    func testEachSeenTriggerClearsTheMark() {
        let state = unseenState()
        XCTAssertNil(reduce(state, bare(.seen)).0.unseen)
        XCTAssertNil(reduce(state, hook(.promptSubmitted(PromptRecord(text: "next")))).0.unseen)
        XCTAssertNil(reduce(state, hook(.toolStarted(call(), requestId: nil))).0.unseen)
        XCTAssertNil(reduce(state, hook(.ended)).0.unseen)
        XCTAssertNil(reduce(state, bare(.dismissed)).0.unseen)
    }

    func testOtherEventsLeaveTheMark() {
        let state = unseenState()
        XCTAssertEqual(reduce(state, bare(.idleTimeout)).0.unseen, .finished)
        XCTAssertEqual(reduce(state, hook(.helperStopped(id: nil))).0.unseen, .finished)
    }

    func testSeenOnAnAlreadySeenSessionChangesNothing() {
        let (next, effects) = reduce(fresh(), bare(.seen))
        XCTAssertTrue(effects.isEmpty)
        XCTAssertEqual(next.task, fresh().task)
    }

    func testIdleTimeoutDoesNotSleepAnUnseenSessionButSeenRearmsTheTimer() {
        let state = unseenState()
        XCTAssertEqual(reduce(state, bare(.idleTimeout)).0.task, .idle)
        let (seen, effects) = reduce(state, bare(.seen))
        XCTAssertEqual(seen.task, .idle)
        XCTAssertTrue(effects.contains(.armSleepTimer))
        XCTAssertEqual(reduce(seen, bare(.idleTimeout)).0.task, .sleeping)
    }

    func testRetirementStillCountsForAnUnseenSession() {
        let session = SessionData(sessionId: "unseen-retire", provider: .claude, cwd: "/tmp/work")
        session.seed { $0 = self.unseenState() }
        let end = session.lastActivity
        XCTAssertFalse(session.hasSlept(for: 3600, now: end.addingTimeInterval(60)))
        XCTAssertTrue(session.hasSlept(for: 3600, now: end.addingTimeInterval(3600)))
    }

    func testRestoreKeepsTheUnseenMarkOnlyForInteractiveSessions() {
        var record = PersistedSession(provider: .claude, sessionId: "r", cwd: "/tmp/work", startedAt: t0)
        record.unseen = .failed
        XCTAssertEqual(reduce(fresh(), bare(.restored(record))).0.unseen, .failed)
        XCTAssertNil(reduce(fresh(isInteractive: false), bare(.restored(record))).0.unseen)
    }
}
