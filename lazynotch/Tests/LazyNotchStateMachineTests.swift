import Foundation
import os
import XCTest
@testable import lazynotch

@MainActor
final class LazyNotchStateMachineTests: XCTestCase {
    override func setUp() async throws {
        try await super.setUp()
        // Keep session tests away from the real Claude config folders.
        SessionStore.shared.setClaudeAccountObserverForTesting { _, _ in }
        // Keep the real last-used mascot preference out of tests.
        SessionStore.shared.setLastUsedProviderRecorderForTesting { _ in }
    }

    override func tearDown() async throws {
        let sessionKeys = Array(SessionStore.shared.sessions.keys)
        sessionKeys.forEach { SessionStore.shared.dismissSession($0) }
        LazyNotchStateMachine.shared.resetTestingHooks()
        SessionStore.shared.resetTestingHooks()
        CodexUsageService.shared.clear()
        try await super.tearDown()
    }

    func testAssistantMessagesWakeIdleAndSleepingInteractiveSessionsWithActiveWatcher() {
        let stateMachine = LazyNotchStateMachine.shared
        let result = ParseResult(messages: [makeAssistantMessage()], interrupted: false)

        for initialTask in [LazyNotchTask.idle, .sleeping] {
            let sessionId = "wake-\(initialTask.rawValue)-\(UUID().uuidString)"
            let session = makeInteractiveSession(sessionId: sessionId)
            session.seed { $0.updateTask(initialTask, now: Date()) }
            session.seed { $0.updateProcessingState(isProcessing: false, now: Date()) }

            stateMachine.reconcileFileSyncResult(result, for: session.sessionKey, hasActiveWatcher: true)

            XCTAssertEqual(session.task, .working)
            XCTAssertTrue(session.isProcessing)

            SessionStore.shared.dismissSession(session.sessionKey)
        }
    }

    func testAssistantMessagesDoNotWakeIdleSessionAfterStopWithoutWatcher() {
        let stateMachine = LazyNotchStateMachine.shared
        let sessionId = "stop-\(UUID().uuidString)"
        let session = makeInteractiveSession(sessionId: sessionId)

        _ = SessionStore.shared.process(makeEvent(sessionId: sessionId, event: .stop))
        XCTAssertEqual(session.task, .idle)
        XCTAssertFalse(session.isProcessing)

        let result = ParseResult(messages: [makeAssistantMessage()], interrupted: false)
        stateMachine.reconcileFileSyncResult(result, for: session.sessionKey, hasActiveWatcher: false)

        XCTAssertEqual(session.task, .idle)
        XCTAssertFalse(session.isProcessing)
    }

    func testSleepTimerPutsAQuietSessionToSleepButNeverOneWaitingOnYou() async {
        let stateMachine = LazyNotchStateMachine.shared
        stateMachine.dependencies.sleepDelay = .milliseconds(50)
        let quietId = "timer-quiet-\(UUID().uuidString)"
        let waitingId = "timer-waiting-\(UUID().uuidString)"

        stateMachine.handleEvent(makeEvent(sessionId: quietId, event: .userPromptSubmitted, userPrompt: "hi"))
        stateMachine.handleEvent(makeEvent(sessionId: waitingId, event: .permissionRequest))
        let quiet = SessionStore.shared.session(for: ProviderSessionKey(provider: .claude, rawSessionId: quietId))
        let waiting = SessionStore.shared.session(for: ProviderSessionKey(provider: .claude, rawSessionId: waitingId))

        let slept = await waitUntil(timeout: 2) { quiet?.task == .sleeping }
        XCTAssertTrue(slept, "the timer comes back as an idle observation")
        XCTAssertEqual(waiting?.task, .waiting)
    }

    func testPendingPermissionRequestSurvivesFileSyncReconcile() async throws {
        let stateMachine = LazyNotchStateMachine.shared
        let sessionId = "permission-wait-\(UUID().uuidString)"
        let session = makeInteractiveSession(sessionId: sessionId)

        _ = SessionStore.shared.process(makeEvent(
            sessionId: sessionId,
            event: .permissionRequest
        ))

        XCTAssertEqual(session.task, .waiting)
        XCTAssertFalse(session.pendingQuestions.isEmpty)

        try await Task.sleep(nanoseconds: 2_200_000_000)

        let result = ParseResult(messages: [], interrupted: false)
        stateMachine.reconcileFileSyncResult(result, for: session.sessionKey, hasActiveWatcher: true)

        XCTAssertEqual(session.task, .waiting)
        XCTAssertFalse(session.pendingQuestions.isEmpty)
    }

    func testDevinStopRecordsHookProvidedReply() {
        let sessionId = "devin-reply-\(UUID().uuidString)"
        let reply = "The directory contains:\n- `hooks.log`"

        LazyNotchStateMachine.shared.handleEvent(makeEvent(
            sessionId: sessionId,
            provider: .devin,
            event: .userPromptSubmitted,
            userPrompt: "run ls"
        ))
        LazyNotchStateMachine.shared.handleEvent(makeEvent(
            sessionId: sessionId,
            provider: .devin,
            event: .stop,
            lastAssistantMessage: reply
        ))

        let session = SessionStore.shared.session(for: ProviderSessionKey(provider: .devin, rawSessionId: sessionId))
        XCTAssertEqual(session?.recentAssistantMessages.map(\.text), [reply])
    }

    func testDevinStopWithBlankReplyRecordsNoAssistantMessage() {
        let sessionId = "devin-blank-reply-\(UUID().uuidString)"

        LazyNotchStateMachine.shared.handleEvent(makeEvent(
            sessionId: sessionId,
            provider: .devin,
            event: .userPromptSubmitted,
            userPrompt: "run ls"
        ))
        LazyNotchStateMachine.shared.handleEvent(makeEvent(
            sessionId: sessionId,
            provider: .devin,
            event: .stop,
            lastAssistantMessage: "  \n "
        ))

        let session = SessionStore.shared.session(for: ProviderSessionKey(provider: .devin, rawSessionId: sessionId))
        XCTAssertEqual(session?.recentAssistantMessages.count, 0)
    }

    func testSessionStartForwardsToClaudeUsageHandler() {
        let stateMachine = LazyNotchStateMachine.shared
        var receivedTriggers: [ClaudeUsageResumeTrigger] = []
        stateMachine.dependencies.handleClaudeUsageResumeTrigger = { trigger in
            receivedTriggers.append(trigger)
        }

        stateMachine.handleEvent(makeEvent(
            sessionId: "session-start-\(UUID().uuidString)",
            event: .sessionStarted
        ))

        XCTAssertEqual(receivedTriggers, [.sessionStart])
    }

    func testInteractiveUserPromptSubmitForwardsToClaudeUsageHandler() {
        let stateMachine = LazyNotchStateMachine.shared
        var receivedTriggers: [ClaudeUsageResumeTrigger] = []
        stateMachine.dependencies.handleClaudeUsageResumeTrigger = { trigger in
            receivedTriggers.append(trigger)
        }

        stateMachine.handleEvent(makeEvent(
            sessionId: "prompt-submit-\(UUID().uuidString)",
            event: .userPromptSubmitted,
            userPrompt: "hello"
        ))

        XCTAssertEqual(receivedTriggers, [.userPromptSubmit])
    }

    func testLocalSlashUserPromptSubmitDoesNotForwardToClaudeUsageHandler() {
        let stateMachine = LazyNotchStateMachine.shared
        var receivedTriggers: [ClaudeUsageResumeTrigger] = []
        stateMachine.dependencies.handleClaudeUsageResumeTrigger = { trigger in
            receivedTriggers.append(trigger)
        }

        stateMachine.handleEvent(makeEvent(
            sessionId: "local-prompt-\(UUID().uuidString)",
            event: .userPromptSubmitted,
            userPrompt: "/help"
        ))

        XCTAssertTrue(receivedTriggers.isEmpty)
    }

    func testNonInteractiveUserPromptSubmitDoesNotForwardToClaudeUsageHandler() {
        let stateMachine = LazyNotchStateMachine.shared
        var receivedTriggers: [ClaudeUsageResumeTrigger] = []
        stateMachine.dependencies.handleClaudeUsageResumeTrigger = { trigger in
            receivedTriggers.append(trigger)
        }

        stateMachine.handleEvent(makeEvent(
            sessionId: "noninteractive-prompt-\(UUID().uuidString)",
            event: .userPromptSubmitted,
            userPrompt: "hello",
            interactive: false
        ))

        XCTAssertTrue(receivedTriggers.isEmpty)
    }

    func testAgentHookEnvelopeAllowsMissingTranscriptPathForStaleHooks() throws {
        let data = try JSONSerialization.data(withJSONObject: [
            "session_id": "stale-hook",
            "cwd": "/tmp",
            "event": "SessionStart",
            "status": "waiting_for_input",
        ])

        let event = try JSONDecoder().decode(AgentHookEnvelope.self, from: data)

        XCTAssertNil(event.transcriptPath)
        XCTAssertEqual(event.sessionId, "stale-hook")
        XCTAssertEqual(event.provider, .claude)
    }

    func testCodexPromptSubmitDoesNotForwardToClaudeUsageHandler() {
        let stateMachine = LazyNotchStateMachine.shared
        var receivedTriggers: [ClaudeUsageResumeTrigger] = []
        stateMachine.dependencies.handleClaudeUsageResumeTrigger = { trigger in
            receivedTriggers.append(trigger)
        }

        stateMachine.handleEvent(makeEvent(
            sessionId: "codex-prompt-\(UUID().uuidString)",
            provider: .codex,
            event: .userPromptSubmitted,
            userPrompt: "hello"
        ))

        XCTAssertTrue(receivedTriggers.isEmpty)
    }

    func testCodexSessionStartDoesNotCreateVisibleSession() {
        let stateMachine = LazyNotchStateMachine.shared
        let sessionId = "codex-start-\(UUID().uuidString)"

        // Intentionally omit transcriptPath so this covers the blank-session
        // case without starting a watcher as a side effect.
        stateMachine.handleEvent(makeEvent(
            sessionId: sessionId,
            provider: .codex,
            event: .sessionStarted
        ))

        let sessionKey = ProviderSessionKey(provider: .codex, rawSessionId: sessionId)
        XCTAssertNil(SessionStore.shared.session(for: sessionKey))
        XCTAssertEqual(SessionStore.shared.activeSessionCount, 0)
    }

    func testCodexVisibleSessionPreservesOriginalSessionStartTime() async throws {
        let stateMachine = LazyNotchStateMachine.shared
        let sessionId = "codex-visible-start-\(UUID().uuidString)"
        let sessionKey = ProviderSessionKey(provider: .codex, rawSessionId: sessionId)

        stateMachine.handleEvent(makeEvent(
            sessionId: sessionId,
            provider: .codex,
            event: .sessionStarted
        ))

        try await Task.sleep(nanoseconds: 200_000_000)

        stateMachine.handleEvent(makeEvent(
            sessionId: sessionId,
            provider: .codex,
            event: .userPromptSubmitted,
            userPrompt: "hello"
        ))

        guard let session = SessionStore.shared.session(for: sessionKey),
              let promptSubmitTime = session.promptSubmitTime else {
            return XCTFail("Expected visible Codex session after first real event")
        }

        XCTAssertGreaterThanOrEqual(promptSubmitTime.timeIntervalSince(session.sessionStartTime), 0.15)
    }

    func testClaudeSessionStartDoesNotCreateVisibleSession() {
        let stateMachine = LazyNotchStateMachine.shared
        let sessionId = "claude-start-\(UUID().uuidString)"

        stateMachine.handleEvent(makeEvent(
            sessionId: sessionId,
            event: .sessionStarted
        ))

        let sessionKey = ProviderSessionKey(provider: .claude, rawSessionId: sessionId)
        XCTAssertNil(SessionStore.shared.session(for: sessionKey))
        XCTAssertEqual(SessionStore.shared.activeSessionCount, 0)
    }

    func testClaudeVisibleSessionPreservesOriginalSessionStartTime() async throws {
        let stateMachine = LazyNotchStateMachine.shared
        let sessionId = "claude-visible-start-\(UUID().uuidString)"
        let sessionKey = ProviderSessionKey(provider: .claude, rawSessionId: sessionId)

        stateMachine.handleEvent(makeEvent(
            sessionId: sessionId,
            event: .sessionStarted
        ))

        try await Task.sleep(nanoseconds: 200_000_000)

        stateMachine.handleEvent(makeEvent(
            sessionId: sessionId,
            event: .userPromptSubmitted,
            userPrompt: "hello"
        ))

        guard let session = SessionStore.shared.session(for: sessionKey),
              let promptSubmitTime = session.promptSubmitTime else {
            return XCTFail("Expected visible Claude session after first real event")
        }

        XCTAssertGreaterThanOrEqual(promptSubmitTime.timeIntervalSince(session.sessionStartTime), 0.15)
    }

    func testStaleCodexSessionStartTimesAreTrimmedOnNextEvent() {
        let stateMachine = LazyNotchStateMachine.shared
        let staleKey = ProviderSessionKey(provider: .codex, rawSessionId: "stale-\(UUID().uuidString)")

        stateMachine.setPendingSessionStartTimeForTesting(
            Date(timeIntervalSinceNow: -11 * 60),
            sessionKey: staleKey
        )

        stateMachine.handleEvent(makeEvent(
            sessionId: "claude-event-\(UUID().uuidString)",
            event: .sessionStarted
        ))

        XCTAssertNil(stateMachine.pendingSessionStartTimeForTesting(sessionKey: staleKey))
    }

    /// What a transcript sync does with the events the parser found.
    private func applyParsed(_ kinds: [AgentObservation.Kind], for sessionKey: ProviderSessionKey) {
        for kind in kinds {
            SessionStore.shared.apply(AgentObservation(sessionKey: sessionKey, context: nil, kind: kind))
        }
    }

    func testApplyingParsedCodexSessionEventsRecordsBashActivity() {
        let session = SessionStore.shared.process(makeEvent(
            sessionId: "codex-events-\(UUID().uuidString)",
            provider: .codex,
            event: .userPromptSubmitted,
            userPrompt: "hello"
        ))

        applyParsed([
            .toolStarted(ToolCall(id: "call-123", name: "Bash", input: ["command": AnyCodable("pwd")]), requestId: nil),
            .toolFinished(ToolCall(id: "call-123", name: "Bash", input: nil), succeeded: true),
        ], for: session.sessionKey)

        XCTAssertEqual(session.recentEvents.count, 1)
        XCTAssertEqual(session.recentEvents.first?.tool, "Bash")
        XCTAssertEqual(session.recentEvents.first?.description, "pwd")
        XCTAssertEqual(session.recentEvents.first?.status, .success)
    }

    func testApplyingFailedParsedCodexToolRecordsError() {
        let session = SessionStore.shared.process(makeEvent(
            sessionId: "codex-fail-\(UUID().uuidString)",
            provider: .codex,
            event: .userPromptSubmitted,
            userPrompt: "hello"
        ))

        applyParsed([
            .toolStarted(ToolCall(id: "c1", name: "Bash", input: nil), requestId: nil),
            .toolFinished(ToolCall(id: "c1", name: "Bash", input: nil), succeeded: false),
        ], for: session.sessionKey)

        XCTAssertEqual(session.recentEvents.first?.status, .error)
    }

    func testCodexCLISessionEndsAfterProcessMisses() {
        let stateMachine = LazyNotchStateMachine.shared
        stateMachine.dependencies.isProcessAlive = { _ in false }
        let sessionId = "codex-cli-exit-\(UUID().uuidString)"
        let sessionKey = ProviderSessionKey(provider: .codex, rawSessionId: sessionId)

        stateMachine.handleEvent(makeEvent(
            sessionId: sessionId,
            provider: .codex,
            event: .userPromptSubmitted,
            userPrompt: "hello",
            codexProcessId: 12345,
            codexOrigin: .cli
        ))

        XCTAssertNotNil(SessionStore.shared.session(for: sessionKey))

        stateMachine.reconcileProcessLivenessForTesting()
        XCTAssertNotNil(SessionStore.shared.session(for: sessionKey))

        stateMachine.reconcileProcessLivenessForTesting()
        XCTAssertNil(SessionStore.shared.session(for: sessionKey))
    }

    func testClaudeSessionEndsAfterProcessMisses() {
        let stateMachine = LazyNotchStateMachine.shared
        stateMachine.dependencies.isProcessAlive = { _ in false }
        let sessionId = "claude-exit-\(UUID().uuidString)"
        let sessionKey = ProviderSessionKey(provider: .claude, rawSessionId: sessionId)

        stateMachine.handleEvent(hookObservation(
            rawSessionId: sessionId,
            transcriptPath: nil,
            cwd: "/tmp",
            event: .userPromptSubmitted,
            userPrompt: "hello",
            interactive: true,
            claudeProcessId: 12345
        ))

        stateMachine.reconcileProcessLivenessForTesting()
        XCTAssertNotNil(SessionStore.shared.session(for: sessionKey))

        stateMachine.reconcileProcessLivenessForTesting()
        XCTAssertNil(SessionStore.shared.session(for: sessionKey))
    }

    func testDevinSessionEndsAfterProcessMisses() {
        let stateMachine = LazyNotchStateMachine.shared
        stateMachine.dependencies.isProcessAlive = { _ in false }
        let sessionId = "devin-exit-\(UUID().uuidString)"
        let sessionKey = ProviderSessionKey(provider: .devin, rawSessionId: sessionId)

        stateMachine.handleEvent(hookObservation(
            provider: .devin,
            rawSessionId: sessionId,
            transcriptPath: nil,
            cwd: "/tmp",
            event: .userPromptSubmitted,
            userPrompt: "hello",
            interactive: true,
            devinProcessId: 12345
        ))

        stateMachine.reconcileProcessLivenessForTesting()
        XCTAssertNotNil(SessionStore.shared.session(for: sessionKey))

        stateMachine.reconcileProcessLivenessForTesting()
        XCTAssertNil(SessionStore.shared.session(for: sessionKey))
    }

    func testClaudeSessionWithoutProcessIdIsNotRemovedByProcessMonitor() {
        let stateMachine = LazyNotchStateMachine.shared
        stateMachine.dependencies.isProcessAlive = { _ in false }
        let sessionId = "claude-no-pid-\(UUID().uuidString)"
        let sessionKey = ProviderSessionKey(provider: .claude, rawSessionId: sessionId)

        stateMachine.handleEvent(makeEvent(
            sessionId: sessionId,
            event: .userPromptSubmitted,
            userPrompt: "hello"
        ))
        stateMachine.reconcileProcessLivenessForTesting()
        stateMachine.reconcileProcessLivenessForTesting()

        XCTAssertNotNil(SessionStore.shared.session(for: sessionKey))
    }

    func testCodexDesktopSessionIsNotRemovedByProcessMonitor() {
        let stateMachine = LazyNotchStateMachine.shared
        stateMachine.dependencies.isProcessAlive = { _ in false }
        let sessionId = "codex-desktop-\(UUID().uuidString)"
        let sessionKey = ProviderSessionKey(provider: .codex, rawSessionId: sessionId)

        stateMachine.handleEvent(makeEvent(
            sessionId: sessionId,
            provider: .codex,
            event: .userPromptSubmitted,
            userPrompt: "hello",
            codexProcessId: 12345,
            codexOrigin: .desktop
        ))

        stateMachine.reconcileProcessLivenessForTesting()
        stateMachine.reconcileProcessLivenessForTesting()

        XCTAssertNotNil(SessionStore.shared.session(for: sessionKey))
    }

    func testCodexDesktopSessionHostedByKnownAppEndsAfterProcessMisses() {
        let stateMachine = LazyNotchStateMachine.shared
        stateMachine.dependencies.isProcessAlive = { _ in false }
        SessionStore.shared.setHostBundleIdentifierResolverForTesting { _ in "com.t3tools.t3code" }
        defer { SessionStore.shared.resetHostBundleIdentifierResolverForTesting() }
        let sessionId = "codex-hosted-exit-\(UUID().uuidString)"
        let sessionKey = ProviderSessionKey(provider: .codex, rawSessionId: sessionId)

        stateMachine.handleEvent(makeEvent(
            sessionId: sessionId,
            provider: .codex,
            event: .userPromptSubmitted,
            userPrompt: "hello",
            codexProcessId: 12345,
            codexOrigin: .desktop
        ))

        XCTAssertEqual(SessionStore.shared.session(for: sessionKey)?.hostBundleIdentifier, "com.t3tools.t3code")

        stateMachine.reconcileProcessLivenessForTesting()
        XCTAssertNotNil(SessionStore.shared.session(for: sessionKey))

        stateMachine.reconcileProcessLivenessForTesting()
        XCTAssertNil(SessionStore.shared.session(for: sessionKey))
    }

    func testArchivedCodexThreadRemovesSessionOnMetadataReconcile() {
        let stateMachine = LazyNotchStateMachine.shared
        stateMachine.setCodexThreadMetadataAutoRefreshEnabledForTesting(false)
        let sessionId = "codex-archived-\(UUID().uuidString)"
        let sessionKey = ProviderSessionKey(provider: .codex, rawSessionId: sessionId)
        SessionStore.shared.setCodexMetadataResolverForTesting { _ in
            CodexThreadMetadata(title: "Archived chat", archived: true)
        }

        stateMachine.handleEvent(makeEvent(
            sessionId: sessionId,
            provider: .codex,
            transcriptPath: "/tmp/archived-rollout.jsonl",
            event: .userPromptSubmitted,
            userPrompt: "hello"
        ))

        XCTAssertNotNil(SessionStore.shared.session(for: sessionKey))

        stateMachine.reconcileCodexThreadMetadataForTesting()

        XCTAssertNil(SessionStore.shared.session(for: sessionKey))
        XCTAssertEqual(SessionStore.shared.activeSessionCount, 0)
    }

    func testDeletedCodexThreadRemovesSessionOnMetadataReconcile() {
        let stateMachine = LazyNotchStateMachine.shared
        stateMachine.setCodexThreadMetadataAutoRefreshEnabledForTesting(false)
        let sessionId = "codex-deleted-\(UUID().uuidString)"
        let sessionKey = ProviderSessionKey(provider: .codex, rawSessionId: sessionId)
        SessionStore.shared.setCodexTranscriptExistsForTesting { _ in true }
        SessionStore.shared.setCodexMetadataResolverForTesting { _ in
            CodexThreadMetadata(title: "Deleted chat", archived: false)
        }

        stateMachine.handleEvent(makeEvent(
            sessionId: sessionId,
            provider: .codex,
            transcriptPath: "/tmp/deleted-rollout.jsonl",
            event: .userPromptSubmitted,
            userPrompt: "hello"
        ))
        stateMachine.reconcileCodexThreadMetadataForTesting()
        XCTAssertNotNil(SessionStore.shared.session(for: sessionKey))

        SessionStore.shared.setCodexMetadataResolverForTesting { _ in nil }
        SessionStore.shared.setCodexTranscriptExistsForTesting { _ in false }
        stateMachine.reconcileCodexThreadMetadataForTesting()

        XCTAssertNil(SessionStore.shared.session(for: sessionKey))
    }

    func testCodexThreadMetadataReconcileRefreshesTitleAndRemovesArchivedSession() {
        let stateMachine = LazyNotchStateMachine.shared
        stateMachine.setCodexThreadMetadataAutoRefreshEnabledForTesting(false)
        let sessionId = "codex-archive-refresh-\(UUID().uuidString)"
        let sessionKey = ProviderSessionKey(provider: .codex, rawSessionId: sessionId)
        let transcriptPath = "/tmp/archive-refresh-rollout.jsonl"
        SessionStore.shared.setCodexMetadataResolverForTesting { _ in
            CodexThreadMetadata(title: "Initial title", archived: false)
        }

        stateMachine.handleEvent(makeEvent(
            sessionId: sessionId,
            provider: .codex,
            transcriptPath: transcriptPath,
            event: .userPromptSubmitted,
            userPrompt: "hello"
        ))

        XCTAssertNil(SessionStore.shared.session(for: sessionKey)?.codexTitle)

        stateMachine.reconcileCodexThreadMetadataForTesting()

        XCTAssertEqual(SessionStore.shared.session(for: sessionKey)?.codexTitle, "Initial title")

        SessionStore.shared.setCodexMetadataResolverForTesting { path in
            path == transcriptPath
                ? CodexThreadMetadata(title: "Archived title", archived: true)
                : nil
        }

        stateMachine.reconcileCodexThreadMetadataForTesting()

        XCTAssertNil(SessionStore.shared.session(for: sessionKey))
    }

    func testLastCodexSessionEndTriggersCodexUsageRefresh() {
        let stateMachine = LazyNotchStateMachine.shared
        stateMachine.setCodexThreadMetadataAutoRefreshEnabledForTesting(false)
        var endedHookCalls = 0
        stateMachine.dependencies.onCodexSessionsEnded = { endedHookCalls += 1 }
        defer {
            stateMachine.resetTestingHooks()
            CodexUsageService.shared.clear()
        }
        let sessionId = "codex-end-refresh-usage-\(UUID().uuidString)"
        let transcriptPath = "/tmp/codex-end-refresh-usage.jsonl"

        stateMachine.handleEvent(makeEvent(
            sessionId: sessionId,
            provider: .codex,
            transcriptPath: transcriptPath,
            event: .userPromptSubmitted,
            userPrompt: "hello"
        ))

        CodexUsageService.shared.currentUsage = QuotaPeriod(
            utilization: 15,
            resetDate: Date(timeIntervalSinceNow: 300)
        )

        stateMachine.handleEvent(makeEvent(
            sessionId: sessionId,
            provider: .codex,
            transcriptPath: transcriptPath,
            event: .sessionEnded
        ))

        XCTAssertEqual(endedHookCalls, 1)
        XCTAssertEqual(CodexUsageService.shared.currentUsage?.usagePercentage, 15)
    }

    func testDismissingASessionStopsItsTranscriptWatcher() throws {
        let stateMachine = LazyNotchStateMachine.shared
        let transcriptURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("dismiss-\(UUID().uuidString).jsonl")
        try Data().write(to: transcriptURL)
        defer { try? FileManager.default.removeItem(at: transcriptURL) }
        let event = makeEvent(
            sessionId: "dismiss-\(UUID().uuidString)",
            transcriptPath: transcriptURL.path,
            event: .userPromptSubmitted,
            userPrompt: "hello"
        )
        stateMachine.handleEvent(event)
        let session = try XCTUnwrap(SessionStore.shared.session(for: event.sessionKey))
        XCTAssertTrue(stateMachine.hasFileWatcherForTesting(sessionKey: event.sessionKey), "precondition: prompt starts a watcher")

        stateMachine.dismissSession(matchingStableId: session.id)

        XCTAssertFalse(stateMachine.hasFileWatcherForTesting(sessionKey: event.sessionKey))
    }

    func testSessionRevivedAfterDismissalWatchesItsTranscriptAgain() throws {
        let stateMachine = LazyNotchStateMachine.shared
        let transcriptURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("dismiss-rewatch-\(UUID().uuidString).jsonl")
        try Data().write(to: transcriptURL)
        defer { try? FileManager.default.removeItem(at: transcriptURL) }
        let prompt = makeEvent(
            sessionId: "dismiss-rewatch-\(UUID().uuidString)",
            transcriptPath: transcriptURL.path,
            event: .userPromptSubmitted,
            userPrompt: "hello"
        )
        stateMachine.handleEvent(prompt)
        let session = try XCTUnwrap(SessionStore.shared.session(for: prompt.sessionKey))
        stateMachine.dismissSession(matchingStableId: session.id)
        XCTAssertFalse(stateMachine.hasFileWatcherForTesting(sessionKey: prompt.sessionKey), "precondition: dismissal stops the watcher")

        stateMachine.handleEvent(makeEvent(
            sessionId: prompt.sessionKey.rawSessionId,
            transcriptPath: transcriptURL.path,
            event: .postToolUse
        ))

        XCTAssertTrue(stateMachine.hasFileWatcherForTesting(sessionKey: prompt.sessionKey))
    }

    func testSessionRevivedAfterDismissalShowsOnlyRepliesWrittenSince() async throws {
        let stateMachine = LazyNotchStateMachine.shared
        let transcriptURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("dismiss-revive-\(UUID().uuidString).jsonl")
        func replyLine(_ uuid: String, _ text: String) -> String {
            #"{"type":"assistant","uuid":"\#(uuid)","timestamp":"2026-04-07T09:50:04.954Z","message":{"model":"claude-opus-4-6","role":"assistant","content":[{"type":"text","text":"\#(text)"}]}}"# + "\n"
        }
        try Data(replyLine("old", "Old reply").utf8).write(to: transcriptURL)
        defer { try? FileManager.default.removeItem(at: transcriptURL) }
        let prompt = makeEvent(
            sessionId: "dismiss-revive-\(UUID().uuidString)",
            transcriptPath: transcriptURL.path,
            event: .userPromptSubmitted,
            userPrompt: "hello"
        )
        stateMachine.handleEvent(prompt)
        await ConversationParser.shared.markCurrentPosition(sessionKey: prompt.sessionKey, transcriptPath: transcriptURL.path)
        let session = try XCTUnwrap(SessionStore.shared.session(for: prompt.sessionKey))

        // The agent keeps working after the user dismisses its card, so its next event revives the session.
        stateMachine.dismissSession(matchingStableId: session.id)
        try await Task.sleep(for: .milliseconds(100))
        let handle = try XCTUnwrap(FileHandle(forWritingAtPath: transcriptURL.path))
        try handle.seekToEnd()
        try handle.write(contentsOf: Data(replyLine("new", "New reply").utf8))
        try handle.close()
        stateMachine.handleEvent(makeEvent(
            sessionId: prompt.sessionKey.rawSessionId,
            transcriptPath: transcriptURL.path,
            event: .postToolUse
        ))
        let revived = try XCTUnwrap(SessionStore.shared.session(for: prompt.sessionKey))
        _ = await waitUntil(timeout: Self.backgroundLookupTimeout) { !revived.recentAssistantMessages.isEmpty }

        XCTAssertEqual(revived.recentAssistantMessages.map(\.text), ["New reply"])
    }

    func testClaudeEventsWithoutCodexSessionsNeverTriggerCodexUsageRefresh() {
        let stateMachine = LazyNotchStateMachine.shared
        var endedHookCalls = 0
        stateMachine.dependencies.onCodexSessionsEnded = { endedHookCalls += 1 }
        let sessionId = "claude-only-\(UUID().uuidString)"

        stateMachine.handleEvent(makeEvent(
            sessionId: sessionId,
            event: .userPromptSubmitted,
            userPrompt: "hello"
        ))
        stateMachine.handleEvent(makeEvent(sessionId: sessionId, event: .stop))

        XCTAssertEqual(endedHookCalls, 0)
    }

    func testCodexCompactionRefreshDelayUsesDebounceWhenNoRecentRefresh() {
        XCTAssertEqual(
            LazyNotchStateMachine.codexCompactionRefreshDelay(sinceLastRefresh: nil),
            .milliseconds(150)
        )
        XCTAssertEqual(
            LazyNotchStateMachine.codexCompactionRefreshDelay(sinceLastRefresh: .seconds(3)),
            .milliseconds(150)
        )
    }

    func testCodexCompactionRefreshDelayEnforcesMinimumIntervalAfterRecentRefresh() {
        XCTAssertEqual(
            LazyNotchStateMachine.codexCompactionRefreshDelay(sinceLastRefresh: .zero),
            .seconds(2)
        )
        XCTAssertEqual(
            LazyNotchStateMachine.codexCompactionRefreshDelay(sinceLastRefresh: .milliseconds(500)),
            .milliseconds(1500)
        )
        XCTAssertEqual(
            LazyNotchStateMachine.codexCompactionRefreshDelay(sinceLastRefresh: .milliseconds(1900)),
            .milliseconds(150)
        )
    }

    func testTranscriptWriteBurstCoalescesIntoSingleCompactionRefresh() async throws {
        let stateMachine = LazyNotchStateMachine.shared
        stateMachine.setCodexThreadMetadataAutoRefreshEnabledForTesting(false)
        let resolverCalls = OSAllocatedUnfairLock(initialState: 0)
        SessionStore.shared.setCodexCompactionSignalResolverForTesting { _ in
            resolverCalls.withLock { $0 += 1 }
            return [:]
        }
        let sessionId = "codex-write-burst-\(UUID().uuidString)"
        _ = SessionStore.shared.process(makeEvent(
            sessionId: sessionId,
            provider: .codex,
            transcriptPath: "/tmp/write-burst-rollout.jsonl",
            event: .userPromptSubmitted,
            userPrompt: "hello"
        ))

        for _ in 0..<8 {
            stateMachine.requestCodexCompactionSignalRefreshForTesting()
            try await Task.sleep(for: .milliseconds(60))
        }

        XCTAssertEqual(resolverCalls.withLock { $0 }, 1)
    }

    func testCompactionRefreshCanRunAgainAfterPreviousCycleCompletes() async throws {
        let stateMachine = LazyNotchStateMachine.shared
        stateMachine.setCodexThreadMetadataAutoRefreshEnabledForTesting(false)
        let resolverCalls = OSAllocatedUnfairLock(initialState: 0)
        SessionStore.shared.setCodexCompactionSignalResolverForTesting { _ in
            resolverCalls.withLock { $0 += 1 }
            return [:]
        }
        let sessionId = "codex-second-cycle-\(UUID().uuidString)"
        _ = SessionStore.shared.process(makeEvent(
            sessionId: sessionId,
            provider: .codex,
            transcriptPath: "/tmp/second-cycle-rollout.jsonl",
            event: .userPromptSubmitted,
            userPrompt: "hello"
        ))

        stateMachine.requestCodexCompactionSignalRefreshForTesting()
        let firstCycleRan = await waitUntil(timeout: Self.backgroundLookupTimeout) { resolverCalls.withLock { $0 } == 1 }
        XCTAssertTrue(firstCycleRan)

        stateMachine.requestCodexCompactionSignalRefreshForTesting()
        let secondCycleRan = await waitUntil(timeout: Self.backgroundLookupTimeout) { resolverCalls.withLock { $0 } == 2 }

        XCTAssertTrue(secondCycleRan)
        XCTAssertEqual(resolverCalls.withLock { $0 }, 2)
    }

    func testCodexThreadMetadataMonitorPollsAtIdleIntervalAfterCodexStop() {
        let stateMachine = LazyNotchStateMachine.shared
        stateMachine.setCodexThreadMetadataAutoRefreshEnabledForTesting(false)
        let expectedIdleInterval: Duration = .seconds(45)
        let sessionId = "codex-idle-monitor-\(UUID().uuidString)"
        let transcriptPath = "/tmp/codex-idle-monitor.jsonl"

        stateMachine.handleEvent(makeEvent(
            sessionId: sessionId,
            provider: .codex,
            transcriptPath: transcriptPath,
            event: .userPromptSubmitted,
            userPrompt: "hello"
        ))
        stateMachine.handleEvent(makeEvent(
            sessionId: sessionId,
            provider: .codex,
            transcriptPath: transcriptPath,
            event: .stop
        ))

        XCTAssertEqual(stateMachine.codexThreadMetadataMonitorIntervalForTesting, expectedIdleInterval)
    }

    func testCodexThreadMetadataMonitorReturnsToActiveIntervalOnNextCodexPrompt() {
        let stateMachine = LazyNotchStateMachine.shared
        stateMachine.setCodexThreadMetadataAutoRefreshEnabledForTesting(false)
        let expectedActiveInterval: Duration = .seconds(5)
        let sessionId = "codex-active-monitor-\(UUID().uuidString)"
        let transcriptPath = "/tmp/codex-active-monitor.jsonl"
        let prompt = makeEvent(
            sessionId: sessionId,
            provider: .codex,
            transcriptPath: transcriptPath,
            event: .userPromptSubmitted,
            userPrompt: "hello"
        )

        stateMachine.handleEvent(prompt)
        stateMachine.handleEvent(makeEvent(
            sessionId: sessionId,
            provider: .codex,
            transcriptPath: transcriptPath,
            event: .stop
        ))
        stateMachine.handleEvent(prompt)

        XCTAssertEqual(stateMachine.codexThreadMetadataMonitorIntervalForTesting, expectedActiveInterval)
    }

    func testCodexStopRefreshesThreadTitleBeforeTheNextIdlePoll() async {
        let stateMachine = LazyNotchStateMachine.shared
        let expectedTitle = "Renamed after the reply"
        let sessionId = "codex-stop-title-\(UUID().uuidString)"
        let sessionKey = ProviderSessionKey(provider: .codex, rawSessionId: sessionId)
        let transcriptPath = "/tmp/codex-stop-title.jsonl"
        SessionStore.shared.setCodexMetadataResolverForTesting { _ in
            CodexThreadMetadata(title: "First title", archived: false)
        }

        stateMachine.handleEvent(makeEvent(
            sessionId: sessionId,
            provider: .codex,
            transcriptPath: transcriptPath,
            event: .userPromptSubmitted,
            userPrompt: "hello"
        ))
        let resolvedFirstTitle = await waitUntil(timeout: Self.backgroundLookupTimeout) {
            SessionStore.shared.session(for: sessionKey)?.codexTitle == "First title"
        }
        XCTAssertTrue(resolvedFirstTitle, "precondition: the first event resolves the thread")

        SessionStore.shared.setCodexMetadataResolverForTesting { _ in
            CodexThreadMetadata(title: expectedTitle, archived: false)
        }
        stateMachine.handleEvent(makeEvent(
            sessionId: sessionId,
            provider: .codex,
            transcriptPath: transcriptPath,
            event: .stop
        ))
        _ = await waitUntil(timeout: Self.backgroundLookupTimeout) {
            SessionStore.shared.session(for: sessionKey)?.codexTitle == expectedTitle
        }

        XCTAssertEqual(SessionStore.shared.session(for: sessionKey)?.codexTitle, expectedTitle)
    }

    // The resolver runs at utility priority and can stall for seconds on a busy CI runner.
    private static let backgroundLookupTimeout: TimeInterval = 20

    private func waitUntil(timeout: TimeInterval, condition: @escaping () -> Bool) async -> Bool {
        let deadline = Date().addingTimeInterval(timeout)
        while Date() < deadline {
            if condition() { return true }
            try? await Task.sleep(for: .milliseconds(20))
        }
        return condition()
    }

    private func makeInteractiveSession(sessionId: String) -> SessionData {
        SessionStore.shared.process(makeEvent(
            sessionId: sessionId,
            event: .userPromptSubmitted,
            userPrompt: "hello"
        ))
    }

    private func makeAssistantMessage() -> AssistantMessage {
        AssistantMessage(id: UUID().uuidString, text: "Still working", timestamp: Date())
    }

    private func makeEvent(
        sessionId: String,
        provider: AgentProvider = .claude,
        transcriptPath: String? = nil,
        event: NormalizedAgentEvent,
        userPrompt: String? = nil,
        interactive: Bool = true,
        codexProcessId: Int? = nil,
        codexOrigin: CodexOrigin? = nil,
        lastAssistantMessage: String? = nil
    ) -> AgentObservation {
        hookObservation(
            provider: provider,
            rawSessionId: sessionId,
            transcriptPath: transcriptPath,
            cwd: "/tmp",
            event: event,
            tool: nil,
            toolInput: nil,
            toolUseId: nil,
            userPrompt: userPrompt,
            permissionMode: nil,
            interactive: interactive,
            codexProcessId: codexProcessId,
            codexOrigin: codexOrigin,
            lastAssistantMessage: lastAssistantMessage
        )
    }

    func testStaleFileSyncCompletionKeepsNewerPendingSync() {
        let stateMachine = LazyNotchStateMachine.shared
        let key = ProviderSessionKey(provider: .claude, rawSessionId: "sync-\(UUID().uuidString)")

        let older = stateMachine.scheduleFileSyncForTesting(sessionKey: key, transcriptPath: "/nonexistent/a.jsonl")
        let newer = stateMachine.scheduleFileSyncForTesting(sessionKey: key, transcriptPath: "/nonexistent/a.jsonl")
        XCTAssertNotEqual(older, newer)

        // The cancelled older task finishing late must not drop the newer handle.
        stateMachine.finishFileSync(sessionKey: key, token: older!)
        XCTAssertTrue(stateMachine.hasPendingFileSyncForTesting(key))

        stateMachine.finishFileSync(sessionKey: key, token: newer!)
        XCTAssertFalse(stateMachine.hasPendingFileSyncForTesting(key))
    }

    private func startClaudeSession(pid: Int) -> ProviderSessionKey {
        let sessionId = "pid-reuse-\(UUID().uuidString)"
        LazyNotchStateMachine.shared.handleEvent(hookObservation(
            rawSessionId: sessionId,
            transcriptPath: nil,
            cwd: "/tmp",
            event: .userPromptSubmitted,
            userPrompt: "hello",
            interactive: true,
            claudeProcessId: pid
        ))
        return ProviderSessionKey(provider: .claude, rawSessionId: sessionId)
    }

    func testReusedPidEndsSessionWhenStartTimeChanges() {
        let stateMachine = LazyNotchStateMachine.shared
        var startTime: TimeInterval? = 1_000
        stateMachine.dependencies.isProcessAlive = { _ in true }
        SessionStore.shared.setProcessStartTimeForTesting { _ in startTime }
        let key = startClaudeSession(pid: 4242)

        stateMachine.reconcileProcessLivenessForTesting()
        XCTAssertNotNil(SessionStore.shared.session(for: key))

        startTime = 2_000 // same pid, different process
        stateMachine.reconcileProcessLivenessForTesting()
        XCTAssertNotNil(SessionStore.shared.session(for: key))
        stateMachine.reconcileProcessLivenessForTesting()
        XCTAssertNil(SessionStore.shared.session(for: key))
    }

    func testSameStartTimeKeepsLiveSession() {
        let stateMachine = LazyNotchStateMachine.shared
        stateMachine.dependencies.isProcessAlive = { _ in true }
        SessionStore.shared.setProcessStartTimeForTesting { _ in 1_000.4 }
        let key = startClaudeSession(pid: 4243)

        for _ in 0..<4 { stateMachine.reconcileProcessLivenessForTesting() }
        XCTAssertNotNil(SessionStore.shared.session(for: key))
    }

    func testUnreadableStartTimeFailsOpen() {
        let stateMachine = LazyNotchStateMachine.shared
        var startTime: TimeInterval? = 1_000
        stateMachine.dependencies.isProcessAlive = { _ in true }
        SessionStore.shared.setProcessStartTimeForTesting { _ in startTime }
        let key = startClaudeSession(pid: 4244)
        stateMachine.reconcileProcessLivenessForTesting()

        startTime = nil
        for _ in 0..<4 { stateMachine.reconcileProcessLivenessForTesting() }
        XCTAssertNotNil(SessionStore.shared.session(for: key))
    }

    func testStartTimeFirstReadableLaterIsRecordedNotJudged() {
        let stateMachine = LazyNotchStateMachine.shared
        var startTime: TimeInterval? = nil
        stateMachine.dependencies.isProcessAlive = { _ in true }
        SessionStore.shared.setProcessStartTimeForTesting { _ in startTime }
        let key = startClaudeSession(pid: 4245)

        stateMachine.reconcileProcessLivenessForTesting()
        startTime = 5_000
        for _ in 0..<4 { stateMachine.reconcileProcessLivenessForTesting() }
        XCTAssertNotNil(SessionStore.shared.session(for: key))
    }
}
