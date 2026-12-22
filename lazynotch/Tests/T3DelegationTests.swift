import XCTest
@testable import lazynotch

private enum T3Fixture {
    static let parentThreadId = "f54ed277-26c9-4c11-a74e-1427f4f247f0"
    static let delegateThreadA = "thread:delegated-task:command%3Amcp%3A868d6e81%3Adelegate-task%3A3332b8b7"
    static let delegateThreadB = "thread:delegated-task:command%3Amcp%3A868d6e81%3Adelegate-task%3A615870a1"
    static let delegateTitleA = "Wrapped review A: 3D room and render loop"
    static let delegateTitleB = "Wrapped review B: screens, data, generator, scripts"
    static let delegationA = T3Delegation(parentThreadId: parentThreadId, title: delegateTitleA)
    static let delegationB = T3Delegation(parentThreadId: parentThreadId, title: delegateTitleB)
    static let delegations = [delegateThreadA: delegationA, delegateThreadB: delegationB]
    static let stopNoteAlone = "Note: Stop on this thread also stopped these delegated tasks before they finished. "
        + "They will not report back on their own, so check them with task_status and start again what you still need:\n"
        + "- lazyNotch mini sprite test E (task node:delegated-task:1)"
    static let promptAfterStopNote = "sorry open the subagents again"
    static let stopNotePrompt = stopNoteAlone + "\n\nUser message:\n" + promptAfterStopNote
    static let promptMentioningUserMessage = "why does the log say\n\nUser message:\nhello"
}

private final class LookupRecorder: @unchecked Sendable {
    private let lock = NSLock()
    private var recorded: [String] = []
    var threadIds: [String] { lock.withLock { recorded } }
    func record(_ threadId: String) { lock.withLock { recorded.append(threadId) } }
}

@MainActor
final class T3DelegationTests: XCTestCase {
    private var store: SessionStore { SessionStore.shared }

    override func setUp() async throws {
        try await super.setUp()
        store.setClaudeAccountObserverForTesting { _, _ in }
        store.setLastUsedProviderRecorderForTesting { _ in }
        store.setT3DelegationResolverForTesting { _ in nil }
        store.hooklessInputs = { HooklessInputs() }
    }

    override func tearDown() async throws {
        Array(store.sessions.keys).forEach { store.dismissSession($0) }
        store.resetTestingHooks()
        try await super.tearDown()
    }

    // MARK: - Recording delegations

    func testParentsDelegateCallRecordsTheDelegation() {
        delegate(fromSession: "parent", title: T3Fixture.delegateTitleA)

        XCTAssertEqual(store.t3Delegations, [
            T3Fixture.delegateThreadA: T3Delegation(
                parentThreadId: T3Fixture.parentThreadId, title: T3Fixture.delegateTitleA, spawnToolUseId: "call-a"
            ),
        ])
    }

    func testDelegateSessionIsTitledWithTheTitleItsParentGaveIt() {
        delegate(fromSession: "parent", title: T3Fixture.delegateTitleA)
        let delegate = process("delegate", .userPromptSubmitted, prompt: "Review the render loop in depth", thread: T3Fixture.delegateThreadA)

        XCTAssertEqual(store.shortLabel(for: delegate), T3Fixture.delegateTitleA)
        XCTAssertEqual(store.displayTitle(for: delegate), T3Fixture.delegateTitleA)
    }

    func testDelegateCallOutsideT3CodeRecordsNothing() {
        _ = store.process(hookObservation(
            rawSessionId: "parent", transcriptPath: nil, cwd: "/tmp/project", event: .postToolUse,
            tool: "mcp__t3-code__delegate_task", toolUseId: "call-a", t3DelegatedThreadId: T3Fixture.delegateThreadA
        ))

        XCTAssertEqual(store.t3Delegations, [:])
    }

    func testDelegateUnknownToHooksIsLookedUpInT3CodesDatabase() async {
        store.setT3DelegationResolverForTesting { $0 == T3Fixture.delegateThreadB ? T3Fixture.delegationB : nil }

        process("delegate", .userPromptSubmitted, thread: T3Fixture.delegateThreadB)
        _ = await waitUntil { !self.store.t3Delegations.isEmpty }

        XCTAssertEqual(store.t3Delegations, [T3Fixture.delegateThreadB: T3Fixture.delegationB])
    }

    func testOrdinaryT3ThreadIsNotLookedUpInT3CodesDatabase() async {
        let lookups = LookupRecorder()
        store.setT3DelegationResolverForTesting { lookups.record($0); return nil }

        process("ordinary", .userPromptSubmitted, thread: T3Fixture.parentThreadId)
        try? await Task.sleep(for: .milliseconds(100))

        XCTAssertEqual(lookups.threadIds, [])
    }

    func testDelegateIsLookedUpOnceAcrossItsEvents() async {
        let lookups = LookupRecorder()
        store.setT3DelegationResolverForTesting { lookups.record($0); return nil }

        for event in [NormalizedAgentEvent.userPromptSubmitted, .preToolUse, .stop] {
            process("delegate", event, thread: T3Fixture.delegateThreadA)
        }
        _ = await waitUntil { !lookups.threadIds.isEmpty }
        try? await Task.sleep(for: .milliseconds(100))

        XCTAssertEqual(lookups.threadIds, [T3Fixture.delegateThreadA])
    }

    // MARK: - Fleet grouping

    func testAWorkingDelegateSitsInItsChatsFeedInsteadOfTheFlock() {
        process("parent", .userPromptSubmitted, thread: T3Fixture.parentThreadId)
        delegate(fromSession: "parent", title: T3Fixture.delegateTitleA)
        let delegate = process("delegate", .userPromptSubmitted, thread: T3Fixture.delegateThreadA)
        process("delegate", .preToolUse, tool: "Read", thread: T3Fixture.delegateThreadA)
        let parent = session("parent")

        let members = roster.makeFlockMembers(collisions: [])
        XCTAssertEqual(members.map(\.id), [parent.id])
        XCTAssertEqual(members.first?.helperCount, 1)

        let items = SessionFeedView.activityItems(for: parent, delegates: store.t3DelegateHelpers(of: parent))
        let helperRows = items.compactMap { if case .helper(let helper) = $0 { helper } else { nil } }
        XCTAssertEqual(helperRows.map(\.id), [delegate.id])
        XCTAssertEqual(helperRows.first?.title, T3Fixture.delegateTitleA)
        XCTAssertFalse(items.contains { if case .tool(let event) = $0 { event.toolUseId == "call-a" } else { false } },
                       "the delegate's row replaces the call that started it")
    }

    func testWithNothingSelectedTheFeedShowsTheChatNotItsWorkingDelegate() {
        process("parent", .userPromptSubmitted, thread: T3Fixture.parentThreadId)
        delegate(fromSession: "parent", title: T3Fixture.delegateTitleA)
        process("delegate", .userPromptSubmitted, thread: T3Fixture.delegateThreadA)
        store.clearSelectedSession()

        XCTAssertEqual(store.effectiveSession?.id, session("parent").id)
        XCTAssertEqual(store.fleetSessions.map(\.id), [session("parent").id])
    }

    func testAGroupedDelegateIsNotAnotherSessionInThePickerCountOrKeyboardCycle() {
        process("parent", .userPromptSubmitted, thread: T3Fixture.parentThreadId)
        delegate(fromSession: "parent", title: T3Fixture.delegateTitleA)
        process("delegate", .userPromptSubmitted, thread: T3Fixture.delegateThreadA)

        XCTAssertEqual(store.activeSessionCount, 1)
        XCTAssertEqual(store.needsYouFirstSessions.map(\.id), [session("parent").id])
    }

    func testADelegateWaitingOnTheUserCountsAndIsPicked() {
        process("parent", .userPromptSubmitted, thread: T3Fixture.parentThreadId)
        delegate(fromSession: "parent", title: T3Fixture.delegateTitleA)
        let delegate = process("delegate", .permissionRequest, tool: "Bash", thread: T3Fixture.delegateThreadA)

        XCTAssertEqual(store.activeSessionCount, 2)
        XCTAssertTrue(store.needsYouFirstSessions.contains { $0.id == delegate.id })
    }

    func testADelegateSilentLongEnoughToSleepMidTurnIsStillAtWork() {
        process("parent", .userPromptSubmitted, thread: T3Fixture.parentThreadId)
        delegate(fromSession: "parent", title: T3Fixture.delegateTitleA)
        process("delegate", .userPromptSubmitted, thread: T3Fixture.delegateThreadA)
        store.apply(AgentObservation(
            sessionKey: ProviderSessionKey(provider: .claude, rawSessionId: "delegate"), context: nil, kind: .idleTimeout
        ), runEffects: false)
        let sleeping = session("delegate")
        XCTAssertEqual(sleeping.task, .sleeping, "precondition")
        XCTAssertTrue(sleeping.isProcessing, "precondition")

        XCTAssertNil(store.t3DelegateHelpers(of: session("parent")).first?.finishedAt)
        XCTAssertFalse(T3Delegation.stopIsFinalResult(
            ofThread: T3Fixture.parentThreadId, sessions: Array(store.sessions.values), delegations: store.t3Delegations
        ))
    }

    func testADelegateWaitingOnTheUserStaysInTheFlock() {
        process("parent", .userPromptSubmitted, thread: T3Fixture.parentThreadId)
        delegate(fromSession: "parent", title: T3Fixture.delegateTitleA)
        let delegate = process("delegate", .permissionRequest, tool: "Bash", thread: T3Fixture.delegateThreadA)

        XCTAssertTrue(roster.makeFlockMembers(collisions: []).contains { $0.id == delegate.id && $0.mood == .needsYou })
    }

    func testADelegateWhoseChatIsGoneStaysInTheFlock() {
        store.t3Delegations = T3Fixture.delegations
        let delegate = process("delegate", .userPromptSubmitted, thread: T3Fixture.delegateThreadA)

        XCTAssertEqual(roster.makeFlockMembers(collisions: []).map(\.id), [delegate.id])
    }

    // MARK: - Final result

    func testADelegatesStopAnnouncesNothing() {
        store.t3Delegations = T3Fixture.delegations
        let delegate = process("delegate", .userPromptSubmitted, thread: T3Fixture.delegateThreadA)

        let observation = hookObservation(
            rawSessionId: "delegate", transcriptPath: nil, cwd: "/tmp/project", event: .stop, t3ThreadId: T3Fixture.delegateThreadA
        )
        XCTAssertFalse(store.finishIsFinal(observation, session: delegate))
        let (next, effects) = SessionReducer.reduce(
            delegate.lifecycle, observation, capabilities: delegate.capabilities, now: Date(), finishIsFinal: false
        )
        XCTAssertNil(next.unseen)
        XCTAssertFalse(effects.contains { if case .attention = $0 { true } else { false } })
    }

    func testStopOfAChatOutsideT3CodeIsAFinalResult() {
        XCTAssertTrue(T3Delegation.stopIsFinalResult(ofThread: nil, sessions: [], delegations: [:]))
    }

    func testStopOfADelegateNotYetLookedUpIsNotAFinalResult() {
        XCTAssertFalse(T3Delegation.stopIsFinalResult(ofThread: T3Fixture.delegateThreadA, sessions: [], delegations: [:]))
    }

    func testStopOfAChatWithADelegateStillWorkingIsNotAFinalResult() {
        let sessions = [
            process("parent", .stop, thread: T3Fixture.parentThreadId),
            process("delegate-a", .stop, thread: T3Fixture.delegateThreadA),
            process("delegate-b", .userPromptSubmitted, thread: T3Fixture.delegateThreadB),
        ]

        XCTAssertFalse(T3Delegation.stopIsFinalResult(
            ofThread: T3Fixture.parentThreadId, sessions: sessions, delegations: T3Fixture.delegations
        ))
    }

    func testStopOfAChatWithADelegateWaitingOnTheUserIsNotAFinalResult() {
        let sessions = [
            process("parent", .stop, thread: T3Fixture.parentThreadId),
            process("delegate-a", .permissionRequest, tool: "Bash", thread: T3Fixture.delegateThreadA),
        ]

        XCTAssertFalse(T3Delegation.stopIsFinalResult(
            ofThread: T3Fixture.parentThreadId, sessions: sessions, delegations: T3Fixture.delegations
        ))
    }

    func testStopOfAChatWhoseDismissedDelegateHasADelegateStillWorkingIsNotAFinalResult() {
        let nestedThreadId = "thread:delegated-task:nested"
        var delegations = T3Fixture.delegations
        delegations[nestedThreadId] = T3Delegation(parentThreadId: T3Fixture.delegateThreadA, title: nil)
        let sessions = [
            process("parent", .stop, thread: T3Fixture.parentThreadId),
            process("nested", .userPromptSubmitted, thread: nestedThreadId),
        ]

        XCTAssertFalse(T3Delegation.stopIsFinalResult(ofThread: T3Fixture.parentThreadId, sessions: sessions, delegations: delegations))
    }

    func testStopOfAChatBesideDelegatesNamingEachOtherAsParentIsAFinalResult() {
        let delegations = [
            T3Fixture.delegateThreadA: T3Delegation(parentThreadId: T3Fixture.delegateThreadB, title: nil),
            T3Fixture.delegateThreadB: T3Delegation(parentThreadId: T3Fixture.delegateThreadA, title: nil),
        ]
        let sessions = [
            process("parent", .stop, thread: T3Fixture.parentThreadId),
            process("delegate-a", .userPromptSubmitted, thread: T3Fixture.delegateThreadA),
        ]

        XCTAssertTrue(T3Delegation.stopIsFinalResult(ofThread: T3Fixture.parentThreadId, sessions: sessions, delegations: delegations))
    }

    func testStopOfAChatWhoseDelegatesHaveAllFinishedIsAFinalResult() {
        let sessions = [
            process("parent", .stop, thread: T3Fixture.parentThreadId),
            process("delegate-a", .stop, thread: T3Fixture.delegateThreadA),
            process("delegate-b", .stop, thread: T3Fixture.delegateThreadB),
        ]

        XCTAssertTrue(T3Delegation.stopIsFinalResult(
            ofThread: T3Fixture.parentThreadId, sessions: sessions, delegations: T3Fixture.delegations
        ))
    }

    func testStopOfAChatBesideAnotherChatsWorkingDelegateIsAFinalResult() {
        let sessions = [
            process("other", .stop, thread: "0b1c2d3e-other-thread"),
            process("parent", .stop, thread: T3Fixture.parentThreadId),
            process("delegate-a", .userPromptSubmitted, thread: T3Fixture.delegateThreadA),
        ]

        XCTAssertTrue(T3Delegation.stopIsFinalResult(
            ofThread: "0b1c2d3e-other-thread", sessions: sessions, delegations: T3Fixture.delegations
        ))
    }

    // MARK: - Prompts

    func testPromptAfterAStopNoteIsRecordedWithoutTheNote() {
        XCTAssertEqual(process("stopped", .userPromptSubmitted, prompt: T3Fixture.stopNotePrompt).lastUserPrompt, T3Fixture.promptAfterStopNote)
    }

    func testPromptThatOnlyMentionsAUserMessageIsRecordedWhole() {
        XCTAssertEqual(
            process("plain", .userPromptSubmitted, prompt: T3Fixture.promptMentioningUserMessage).lastUserPrompt,
            T3Fixture.promptMentioningUserMessage
        )
    }

    func testStopNoteWithoutAUserMessageIsRecordedWhole() {
        XCTAssertEqual(SessionData.strippingT3StopNote(T3Fixture.stopNoteAlone), T3Fixture.stopNoteAlone)
    }

    func testADelegateFinishingWakesItsChatWithAHarnessPrompt() {
        XCTAssertTrue(SessionData.isHarnessInjectedPrompt("Delegated task node:delegated-task:1 finished."))
    }

    // MARK: - Database reader

    func testReadsADelegatesParentAndTitleFromT3CodesDatabase() throws {
        let database = try makeDatabase("""
            INSERT INTO orchestration_v2_projection_threads VALUES
              ('\(T3Fixture.parentThreadId)', 'Greptile Wrapped', '{}'),
              ('\(T3Fixture.delegateThreadA)', '\(T3Fixture.delegateTitleA)',
               '{"lineage":{"parentThreadId":"\(T3Fixture.parentThreadId)","relationshipToParent":"subagent"}}');
            """)

        XCTAssertEqual(T3ThreadLineageReader.delegation(ofThread: T3Fixture.delegateThreadA, databaseURL: database), T3Fixture.delegationA)
    }

    func testFindsNoDelegationForAThreadWithoutAParent() throws {
        let database = try makeDatabase("""
            INSERT INTO orchestration_v2_projection_threads VALUES ('\(T3Fixture.parentThreadId)', 'Greptile Wrapped', '{}');
            """)

        XCTAssertNil(T3ThreadLineageReader.delegation(ofThread: T3Fixture.parentThreadId, databaseURL: database))
    }

    func testFindsNoDelegationWhenTheDatabaseHasNoThreadsTable() throws {
        let database = try makeDatabase("", schema: "CREATE TABLE unrelated (id TEXT);")

        XCTAssertNil(T3ThreadLineageReader.delegation(ofThread: T3Fixture.delegateThreadA, databaseURL: database))
    }

    func testFindsNoDelegationWithoutADatabase() {
        let missing = FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID().uuidString).sqlite")

        XCTAssertNil(T3ThreadLineageReader.delegation(ofThread: T3Fixture.delegateThreadA, databaseURL: missing))
    }

    // MARK: - Helpers

    private var roster: FlockRoster {
        FlockRoster(sessionStore: store, showHooklessAgents: false, readHooklessAgentActivity: false)
    }

    private func session(_ id: String) -> SessionData {
        store.sessions[ProviderSessionKey(provider: .claude, rawSessionId: id)]!
    }

    @discardableResult
    private func process(
        _ sessionId: String,
        _ event: NormalizedAgentEvent,
        tool: String? = nil,
        prompt: String? = nil,
        thread: String? = nil
    ) -> SessionData {
        store.process(hookObservation(
            rawSessionId: sessionId, transcriptPath: nil, cwd: "/tmp/project", event: event,
            tool: tool, toolUseId: tool.map { _ in "t-\(sessionId)" }, userPrompt: prompt, t3ThreadId: thread
        ))
    }

    private func delegate(fromSession sessionId: String, title: String) {
        _ = store.process(hookObservation(
            rawSessionId: sessionId, transcriptPath: nil, cwd: "/tmp/project", event: .preToolUse,
            tool: "mcp__t3-code__delegate_task", toolInput: ["title": AnyCodable(title)], toolUseId: "call-a",
            t3ThreadId: T3Fixture.parentThreadId
        ))
        _ = store.process(hookObservation(
            rawSessionId: sessionId, transcriptPath: nil, cwd: "/tmp/project", event: .postToolUse,
            tool: "mcp__t3-code__delegate_task", toolInput: ["title": AnyCodable(title)], toolUseId: "call-a",
            t3ThreadId: T3Fixture.parentThreadId, t3DelegatedThreadId: T3Fixture.delegateThreadA
        ))
    }

    private func makeDatabase(
        _ rows: String,
        schema: String = "CREATE TABLE orchestration_v2_projection_threads (thread_id TEXT PRIMARY KEY, title TEXT NOT NULL, payload_json TEXT NOT NULL);"
    ) throws -> URL {
        let database = FileManager.default.temporaryDirectory.appendingPathComponent("t3-\(UUID().uuidString).sqlite")
        addTeardownBlock { try? FileManager.default.removeItem(at: database) }
        let sqlite = Process()
        sqlite.executableURL = URL(fileURLWithPath: "/usr/bin/sqlite3")
        sqlite.arguments = [database.path, schema + "\n" + rows]
        try sqlite.run()
        sqlite.waitUntilExit()
        XCTAssertEqual(sqlite.terminationStatus, 0, "precondition: the database was created")
        return database
    }

    private func waitUntil(timeout: TimeInterval = 20, condition: @escaping () -> Bool) async -> Bool {
        let deadline = Date().addingTimeInterval(timeout)
        while Date() < deadline {
            if condition() { return true }
            try? await Task.sleep(for: .milliseconds(10))
        }
        return condition()
    }
}
