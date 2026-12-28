import Foundation
import XCTest
@testable import lazynotch

@MainActor
final class SubagentHelpersTests: XCTestCase {
    override func setUp() async throws {
        try await super.setUp()
        SessionStore.shared.setClaudeAccountObserverForTesting { _, _ in }
        SessionStore.shared.setLastUsedProviderRecorderForTesting { _ in }
    }

    override func tearDown() async throws {
        let sessionKeys = Array(SessionStore.shared.sessions.keys)
        sessionKeys.forEach { SessionStore.shared.dismissSession($0) }
        SessionStore.shared.resetTestingHooks()
        LazyNotchStateMachine.shared.resetTestingHooks()
        try await super.tearDown()
    }

    func testStartStartStopGivesOneRunningHelper() {
        let store = SessionStore.shared
        let sessionId = "helpers-count-\(UUID().uuidString)"
        let session = store.process(makeEvent(sessionId: sessionId, event: .userPromptSubmitted))

        _ = store.process(makeEvent(sessionId: sessionId, event: .subagentStarted, agentId: "agent-1"))
        _ = store.process(makeEvent(sessionId: sessionId, event: .subagentStarted, agentId: "agent-2"))
        XCTAssertEqual(session.runningHelpers.count, 2)

        _ = store.process(makeEvent(sessionId: sessionId, event: .subagentStop, agentId: "agent-1"))

        XCTAssertEqual(session.runningHelpers, ["agent-2"])
    }

    func testStopKeepsRecentlyActiveBackgroundHelpers() {
        let store = SessionStore.shared
        let sessionId = "helpers-stop-\(UUID().uuidString)"
        let session = store.process(makeEvent(sessionId: sessionId, event: .userPromptSubmitted))
        _ = store.process(makeEvent(sessionId: sessionId, event: .subagentStarted, agentId: "agent-1"))
        _ = store.process(makeEvent(sessionId: sessionId, event: .subagentStarted, agentId: "agent-2"))

        _ = store.process(makeEvent(sessionId: sessionId, event: .stop))

        XCTAssertEqual(session.runningHelpers, ["agent-1", "agent-2"])
        XCTAssertEqual(session.task, .idle)

        _ = store.process(makeEvent(sessionId: sessionId, event: .subagentStop, agentId: "agent-1"))
        XCTAssertEqual(session.runningHelpers, ["agent-2"])
    }

    func testStopPrunesStaleHelpersOnly() {
        let store = SessionStore.shared
        let sessionId = "helpers-stale-\(UUID().uuidString)"
        let session = store.process(makeEvent(sessionId: sessionId, event: .userPromptSubmitted))
        session.seed {
            $0.insertRunningHelper("old", now: Date(), seenAt: Date().addingTimeInterval(-SessionLifecycle.staleHelperInterval - 60))
            $0.insertRunningHelper("fresh", now: Date())
        }

        _ = store.process(makeEvent(sessionId: sessionId, event: .stop))

        XCTAssertEqual(session.runningHelpers, ["fresh"])
    }

    func testHelperToolEventsLeaveParentQuestionAndTaskAlone() {
        let store = SessionStore.shared
        let sessionId = "helpers-question-\(UUID().uuidString)"
        let session = store.process(makeEvent(sessionId: sessionId, event: .userPromptSubmitted))
        _ = store.process(makeEvent(sessionId: sessionId, event: .preToolUse, tool: "AskUserQuestion", toolUseId: "q1",
            toolInput: ["questions": AnyCodable([["question": "Which path?", "header": "Path", "options": [["label": "Fast"]]]])]))
        XCTAssertEqual(session.task, .waiting)
        XCTAssertFalse(session.pendingQuestions.isEmpty)

        _ = store.process(makeEvent(sessionId: sessionId, event: .preToolUse, tool: "Read", toolUseId: "t1", agentId: "bg-1"))
        _ = store.process(makeEvent(sessionId: sessionId, event: .postToolUse, tool: "Read", toolUseId: "t1", agentId: "bg-1"))

        XCTAssertEqual(session.task, .waiting)
        XCTAssertFalse(session.pendingQuestions.isEmpty)
        XCTAssertEqual(session.runningHelpers, ["bg-1"])
    }

    func testSessionEndClearsRunningHelpers() {
        let store = SessionStore.shared
        let sessionId = "helpers-end-\(UUID().uuidString)"
        let session = store.process(makeEvent(sessionId: sessionId, event: .userPromptSubmitted))
        _ = store.process(makeEvent(sessionId: sessionId, event: .subagentStarted, agentId: "agent-1"))

        _ = store.process(makeEvent(sessionId: sessionId, event: .sessionEnded))

        XCTAssertTrue(session.runningHelpers.isEmpty)
    }

    func testInterruptedFileSyncClearsRunningHelpers() {
        let store = SessionStore.shared
        let sessionId = "helpers-interrupt-\(UUID().uuidString)"
        let session = store.process(makeEvent(sessionId: sessionId, event: .userPromptSubmitted))
        _ = store.process(makeEvent(sessionId: sessionId, event: .subagentStarted, agentId: "agent-1"))
        _ = store.process(makeEvent(sessionId: sessionId, event: .subagentStarted, agentId: "agent-2"))
        XCTAssertEqual(session.task, .working)
        XCTAssertEqual(session.runningHelpers.count, 2)

        LazyNotchStateMachine.shared.reconcileFileSyncResult(
            ParseResult(messages: [], interrupted: true),
            for: session.sessionKey,
            hasActiveWatcher: true
        )

        XCTAssertTrue(session.runningHelpers.isEmpty)
        XCTAssertEqual(session.task, .idle)
        XCTAssertFalse(session.isProcessing)
    }

    func testSubagentStopDoesNotIdleWorkingParent() {
        let store = SessionStore.shared
        let sessionId = "helpers-parent-working-\(UUID().uuidString)"
        let session = store.process(makeEvent(sessionId: sessionId, event: .userPromptSubmitted))
        _ = store.process(makeEvent(sessionId: sessionId, event: .preToolUse, tool: "Agent", toolUseId: "tool-1"))
        _ = store.process(makeEvent(sessionId: sessionId, event: .subagentStarted, agentId: "agent-1"))

        _ = store.process(makeEvent(sessionId: sessionId, event: .subagentStop, agentId: "agent-1"))

        XCTAssertEqual(session.task, .working)
        XCTAssertTrue(session.isProcessing)
        XCTAssertTrue(session.runningHelpers.isEmpty)
    }

    func testSubagentStartDoesNotChangeParentTask() {
        let store = SessionStore.shared
        let sessionId = "helpers-parent-task-\(UUID().uuidString)"
        let session = store.process(makeEvent(sessionId: sessionId, event: .userPromptSubmitted))
        session.seed { $0.updateTask(.waiting, now: Date()) }

        _ = store.process(makeEvent(sessionId: sessionId, event: .subagentStarted, agentId: "agent-1"))

        XCTAssertEqual(session.task, .waiting)
        XCTAssertEqual(session.runningHelpers, ["agent-1"])
    }

    func testSubagentStartDoesNotResetPermissionMode() {
        let store = SessionStore.shared
        let sessionId = "helpers-mode-\(UUID().uuidString)"
        let session = store.process(makeEvent(
            sessionId: sessionId,
            event: .userPromptSubmitted,
            permissionMode: "plan"
        ))
        XCTAssertEqual(session.permissionMode, "plan")

        _ = store.process(makeEvent(
            sessionId: sessionId,
            event: .subagentStarted,
            permissionMode: "default",
            agentId: "agent-1"
        ))

        XCTAssertEqual(session.permissionMode, "plan")
        XCTAssertEqual(session.currentModeDisplay, String(localized: "Plan Mode"))
    }

    func testMissingAgentIdFallsBackToToolUseIdAndClears() {
        let store = SessionStore.shared
        let sessionId = "helpers-tool-fallback-\(UUID().uuidString)"
        let session = store.process(makeEvent(sessionId: sessionId, event: .userPromptSubmitted))

        _ = store.process(makeEvent(sessionId: sessionId, event: .subagentStarted, toolUseId: "tool-sub-1"))
        XCTAssertEqual(session.runningHelpers, ["tool-sub-1"])

        _ = store.process(makeEvent(sessionId: sessionId, event: .subagentStop, toolUseId: "tool-sub-1"))
        XCTAssertTrue(session.runningHelpers.isEmpty)
    }

    func testMissingAgentIdAndToolUseIdStillCountsAndClears() {
        let store = SessionStore.shared
        let sessionId = "helpers-uuid-fallback-\(UUID().uuidString)"
        let session = store.process(makeEvent(sessionId: sessionId, event: .userPromptSubmitted))

        _ = store.process(makeEvent(sessionId: sessionId, event: .subagentStarted))
        XCTAssertEqual(session.runningHelpers.count, 1)
        XCTAssertTrue(session.runningHelpers.allSatisfy { $0.hasPrefix("anon:") })

        _ = store.process(makeEvent(sessionId: sessionId, event: .subagentStop))
        XCTAssertTrue(session.runningHelpers.isEmpty)

        _ = store.process(makeEvent(sessionId: sessionId, event: .subagentStarted))
        XCTAssertEqual(session.runningHelpers.count, 1)

        _ = store.process(makeEvent(sessionId: sessionId, event: .subagentStop))
        XCTAssertTrue(session.runningHelpers.isEmpty)
    }

    func testAnonymousSubagentStopDoesNotRemoveExplicitUUIDHelper() {
        let store = SessionStore.shared
        let sessionId = "helpers-anon-prefix-\(UUID().uuidString)"
        let realUUID = UUID().uuidString
        let session = store.process(makeEvent(sessionId: sessionId, event: .userPromptSubmitted))

        _ = store.process(makeEvent(sessionId: sessionId, event: .subagentStarted, agentId: realUUID))
        _ = store.process(makeEvent(sessionId: sessionId, event: .subagentStarted))
        XCTAssertEqual(session.runningHelpers.count, 2)

        _ = store.process(makeEvent(sessionId: sessionId, event: .subagentStop))

        XCTAssertEqual(session.runningHelpers, [realUUID])
    }

    func testHookInstallerIncludesSubagentStart() throws {
        let data = try XCTUnwrap(HookInstaller.upsertHookSettings(from: nil, command: HookInstaller.hookCommand))
        let json = try XCTUnwrap(try JSONSerialization.jsonObject(with: data) as? [String: Any])
        let hooks = try XCTUnwrap(json["hooks"] as? [String: Any])
        let subagentStart = try XCTUnwrap(hooks["SubagentStart"] as? [[String: Any]])
        let entryHooks = try XCTUnwrap(subagentStart.first?["hooks"] as? [[String: Any]])

        XCTAssertEqual(entryHooks.first?["command"] as? String, HookInstaller.hookCommand)
        XCTAssertNotNil(hooks["SubagentStop"])
        XCTAssertNotNil(hooks["PostToolUseFailure"])
    }

    func testToolFailureEndsTheRunningToolWithoutFailingTheTurn() throws {
        let event = try XCTUnwrap(NormalizedAgentEvent.claudeEvent(named: "PostToolUseFailure"))
        XCTAssertEqual(event, .postToolUse)
        let envelope = try JSONDecoder().decode(
            AgentHookEnvelope.self,
            from: Data(#"{"provider":"claude","session_id":"s","cwd":"/tmp","event":"PostToolUseFailure","tool":"Bash","tool_use_id":"t1"}"#.utf8)
        )
        let observation = try XCTUnwrap(ClaudeIntegration().normalize(envelope))
        guard case .toolFinished(let call, let succeeded) = observation.kind else { return XCTFail("\(observation.kind)") }
        XCTAssertEqual(call.id, "t1")
        XCTAssertTrue(succeeded)
    }

    func testExcludedProfileWithLazyNotchHookIsLeftUntouchedWhileNonExcludedGainsSubagentStart() throws {
        let home = FileManager.default.temporaryDirectory
            .appendingPathComponent("SubagentHelpersInstaller-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: home, withIntermediateDirectories: true)
        addTeardownBlock { try? FileManager.default.removeItem(at: home) }

        let suite = "SubagentHelpersTests-\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defaults.removePersistentDomain(forName: suite)
        addTeardownBlock { defaults.removePersistentDomain(forName: suite) }

        let primary = home.appendingPathComponent(".claude", isDirectory: true)
        let excludedDir = home.appendingPathComponent(".claude-excluded", isDirectory: true)
        let activeDir = home.appendingPathComponent(".claude-active", isDirectory: true)
        try FileManager.default.createDirectory(at: primary, withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: excludedDir, withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: activeDir, withIntermediateDirectories: true)

        let existingSettings = try JSONSerialization.data(
            withJSONObject: [
                "theme": "dark",
                "hooks": [
                    "Stop": [
                        ["hooks": [["type": "command", "command": HookInstaller.hookCommand]]]
                    ]
                ],
            ],
            options: [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        )
        let excludedSettingsURL = excludedDir.appendingPathComponent("settings.json")
        let activeSettingsURL = activeDir.appendingPathComponent("settings.json")
        try existingSettings.write(to: excludedSettingsURL)
        try existingSettings.write(to: activeSettingsURL)

        defaults.set([ClaudeAccountStore.key(for: excludedDir)], forKey: ClaudeAccountStore.excludedAccountsKey)

        let migrated = HookInstaller.migrateOtherAccounts(home: home, excluding: primary, in: defaults)

        XCTAssertEqual(migrated.map(ClaudeAccountStore.key(for:)), [ClaudeAccountStore.key(for: activeDir)])
        XCTAssertEqual(try Data(contentsOf: excludedSettingsURL), existingSettings)
        XCTAssertFalse(FileManager.default.fileExists(atPath: excludedDir.appendingPathComponent("hooks/lazynotch-hook.sh").path))

        let activeJSON = try XCTUnwrap(
            try JSONSerialization.jsonObject(with: Data(contentsOf: activeSettingsURL)) as? [String: Any]
        )
        let activeHooks = try XCTUnwrap(activeJSON["hooks"] as? [String: Any])
        XCTAssertNotNil(activeHooks["SubagentStart"])
    }

    func testClaudeAdapterNormalizesSubagentStartAndAgentFields() throws {
        let data = try JSONSerialization.data(withJSONObject: [
            "session_id": "claude-subagent",
            "cwd": "/tmp",
            "event": "SubagentStart",
            "status": "processing",
            "agent_id": "a123",
            "agent_type": "Explore",
        ])
        let envelope = try JSONDecoder().decode(AgentHookEnvelope.self, from: data)

        let event = ClaudeIntegration().normalize(envelope)

        XCTAssertEqual(event?.hookEvent, .subagentStarted)
        guard case .helperStarted(let id)? = event?.kind else { return XCTFail("expected helperStarted, got \(String(describing: event?.kind))") }
        XCTAssertEqual(id, "a123")
    }

    func testClaudeToolEventsWithAnAgentIdAreMarkedAsTheHelpers() throws {
        for event in [NormalizedAgentEvent.preToolUse, .postToolUse] {
            let observation = hookObservation(
                rawSessionId: "helper-tools", transcriptPath: nil, cwd: "/tmp",
                event: event, tool: "Read", agentId: "a123"
            )
            XCTAssertEqual(observation.hookEvent, event)
            XCTAssertEqual(observation.helper, HelperRef(id: "a123", type: nil))
        }
    }

    func testClaudeStopPromptAndStartWithAnAgentIdKeepTheirMeaning() {
        let stop = hookObservation(rawSessionId: "helper-keep", transcriptPath: nil, cwd: "/tmp", event: .stop, agentId: "a123")
        let prompt = hookObservation(
            rawSessionId: "helper-keep", transcriptPath: nil, cwd: "/tmp",
            event: .userPromptSubmitted, userPrompt: "hi", agentId: "a123"
        )
        let start = hookObservation(rawSessionId: "helper-keep", transcriptPath: nil, cwd: "/tmp", event: .sessionStarted, agentId: "a123")

        XCTAssertEqual(stop.hookEvent, .stop)
        XCTAssertEqual(prompt.hookEvent, .userPromptSubmitted)
        XCTAssertEqual(prompt.userPrompt, "hi")
        XCTAssertEqual(start.hookEvent, .sessionStarted)
    }

    func testClaudeAdapterCarriesTheHelperFieldsIntoTheObservation() throws {
        let data = try JSONSerialization.data(withJSONObject: [
            "session_id": "claude-session",
            "cwd": "/tmp",
            "event": "Stop",
            "running_subagents": [["id": "agent-2", "agent_type": "Explore", "description": "Count md files"]],
        ])
        let stop = ClaudeIntegration().normalize(try JSONDecoder().decode(AgentHookEnvelope.self, from: data))
        guard case .turnEnded(_, let running, _)? = stop?.kind else { return XCTFail("expected turnEnded") }
        XCTAssertEqual(running, [RunningSubagent(id: "agent-2", agentType: "Explore", description: "Count md files")])

        let result = try JSONSerialization.data(withJSONObject: [
            "session_id": "claude-session", "cwd": "/tmp", "event": "PostToolUse",
            "tool": "Agent", "tool_use_id": "t1", "spawned_agent_id": "agent-3",
        ])
        let finished = ClaudeIntegration().normalize(try JSONDecoder().decode(AgentHookEnvelope.self, from: result))
        XCTAssertEqual(finished?.toolCall?.spawnedAgentId, "agent-3")
        XCTAssertNil(finished?.helper, "the parent's own Agent call is not a helper event")
    }

    func testAgentAndTaskCallsAreDescribedByTheirTask() {
        for tool in ["Agent", "Task"] {
            XCTAssertEqual(
                SessionEvent.deriveDescription(tool: tool, toolInput: ["description": "Find auth handlers", "prompt": "Look in src"]),
                "Find auth handlers"
            )
        }
    }

    func testAHelpersRowStaysOutOfTheParentsFeedAndKeepsItsName() {
        let store = SessionStore.shared
        let sessionId = "helpers-feed-\(UUID().uuidString)"
        let session = store.process(makeEvent(sessionId: sessionId, event: .userPromptSubmitted))
        _ = store.process(makeEvent(sessionId: sessionId, event: .preToolUse, tool: "Agent", toolUseId: "spawn-1",
            toolInput: ["subagent_type": AnyCodable("Explore"), "description": AnyCodable("Find auth handlers")]))
        _ = store.process(makeEvent(sessionId: sessionId, event: .subagentStarted, agentId: "agent-1", agentType: "Explore"))
        _ = store.process(makeEvent(sessionId: sessionId, event: .preToolUse, tool: "Grep", toolUseId: "t1",
            toolInput: ["pattern": AnyCodable("login")], agentId: "agent-1", agentType: "Explore"))

        XCTAssertEqual(session.recentEvents.map(\.tool), ["Agent"])
        let helper = try? XCTUnwrap(session.feedHelpers.first)
        XCTAssertEqual(helper?.title, "Find auth handlers")
        XCTAssertEqual(helper?.spawnToolUseId, "spawn-1")
        XCTAssertEqual(helper?.events.map(\.tool), ["Grep"])
        XCTAssertEqual(session.task, .working)
        XCTAssertEqual(store.sessions.count, 1, "a helper is never a session of its own, so the flock and the ears don't see it")
    }

    func testMalformedAgentIdAndTypeStillDecodeEnvelope() throws {
        let data = try JSONSerialization.data(withJSONObject: [
            "session_id": "claude-malformed-agent",
            "cwd": "/tmp",
            "event": "SubagentStart",
            "status": "processing",
            "agent_id": 42,
            "agent_type": ["Explore"],
        ])

        let envelope = try JSONDecoder().decode(AgentHookEnvelope.self, from: data)

        XCTAssertEqual(envelope.event, "SubagentStart")
        XCTAssertNil(envelope.agentId)
        XCTAssertNil(envelope.agentType)
    }

    func testDisplayStringsFormatSingularAndPluralHelpers() throws {
        let path = try XCTUnwrap(Bundle.main.path(forResource: "en", ofType: "lproj"))
        let english = try XCTUnwrap(Bundle(path: path))

        XCTAssertEqual(FlockStrip.helperCaptionSuffix(count: 2, bundle: english), "+2")
        XCTAssertEqual(
            FlockStrip.sessionCaption(mood: .working, minutes: 3, helperCount: 2),
            "\(PetMood.working.label) · 3m · \(FlockStrip.helperCaptionSuffix(count: 2))"
        )
        XCTAssertEqual(
            FlockStrip.sessionCaption(mood: .working, minutes: 0.2, helperCount: 1),
            "\(PetMood.working.label) · \(FlockStrip.helperCaptionSuffix(count: 1))"
        )
        XCTAssertEqual(
            FlockStrip.sessionCaption(mood: .working, minutes: 3, helperCount: 0),
            "\(PetMood.working.label) · 3m"
        )
        XCTAssertEqual(
            FlockStrip.helperAccessibilityLabel(count: 1, bundle: english),
            "1 helper running"
        )
        XCTAssertEqual(
            FlockStrip.helperAccessibilityLabel(count: 2, bundle: english),
            "2 helpers running"
        )
        XCTAssertEqual(
            ExpandedPanelView.runningHelpersHeaderText(count: 1, bundle: english),
            "1 helper running"
        )
        XCTAssertEqual(
            ExpandedPanelView.runningHelpersHeaderText(count: 2, bundle: english),
            "2 helpers running"
        )
    }

    private func makeEvent(
        sessionId: String,
        event: NormalizedAgentEvent,
        permissionMode: String? = nil,
        tool: String? = nil,
        toolUseId: String? = nil,
        toolInput: [String: AnyCodable]? = nil,
        agentId: String? = nil,
        agentType: String? = nil
    ) -> AgentObservation {
        hookObservation(
            provider: .claude,
            rawSessionId: sessionId,
            transcriptPath: nil,
            cwd: "/tmp",
            event: event,
            tool: tool,
            toolInput: toolInput,
            toolUseId: toolUseId,
            permissionMode: permissionMode,
            interactive: true,
            agentId: agentId,
            agentType: agentType
        )
    }
}

final class FlockPagingTests: XCTestCase {
    func testLastPageIsPulledBackSoItIsFull() {
        XCTAssertEqual(FlockStrip.pageStarts(count: 7, visible: 3), [0, 3, 4])
        XCTAssertEqual(FlockStrip.pageStarts(count: 6, visible: 3), [0, 3])
        XCTAssertEqual(FlockStrip.pageStarts(count: 3, visible: 3), [0])
        XCTAssertEqual(FlockStrip.currentPage(starts: [0, 3, 4], firstWhole: 4), 2)
        XCTAssertEqual(FlockStrip.currentPage(starts: [0, 3, 4], firstWhole: 2), 1)
    }
}
