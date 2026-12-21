import os
import XCTest
@testable import lazynotch

@MainActor
final class DevinCloudServiceTests: XCTestCase {
    private var delivered: [AgentObservation] = []
    private var savedTokens: [String?] = []
    private var keychainAcceptsChanges = true
    private var spendChangeCount = 0
    private var stamped: [ProviderSessionKey] = []
    private var spendStore = DevinCloudSpendStore(url: FileManager.default.temporaryDirectory.appendingPathComponent("unused.json"))

    override func setUp() async throws {
        try await super.setUp()
        SessionStore.shared.setClaudeAccountObserverForTesting { _, _ in }
        SessionStore.shared.setLastUsedProviderRecorderForTesting { _ in }
        delivered = []
        savedTokens = []
        keychainAcceptsChanges = true
        spendChangeCount = 0
        stamped = []
        // Keep the real spend history, and the real cost store, out of tests.
        let spendURL = FileManager.default.temporaryDirectory.appendingPathComponent("DevinCloudServiceSpend-\(UUID().uuidString).json")
        addTeardownBlock { try? FileManager.default.removeItem(at: spendURL) }
        spendStore = DevinCloudSpendStore(url: spendURL)
    }

    override func tearDown() async throws {
        Array(SessionStore.shared.sessions.keys).forEach { SessionStore.shared.dismissSession($0) }
        SessionStore.shared.resetTestingHooks()
        try await super.tearDown()
    }

    // MARK: - Sessions

    func testWorkingCloudSessionIsShownWorkingAndMarkedCloud() {
        makeService().apply([makeSession("a", detail: "working")], isFirstPoll: true)

        XCTAssertEqual(shownSession("a")?.task, .working)
        XCTAssertNotNil(shownSession("a")?.devinCloudSession)
        XCTAssertEqual(shownSession("a")?.cwd, "")
    }

    func testCloudSessionIsLabelledWithItsTitle() {
        makeService().apply([makeSession("a", detail: "working", title: "Fix misaligned icon")], isFirstPoll: true)

        XCTAssertEqual(shownSession("a").map(SessionStore.shared.shortLabel), "Fix misaligned icon")
    }

    func testUntitledCloudSessionIsLabelledDevinCloud() {
        makeService().apply([makeSession("a", detail: "working")], isFirstPoll: true)

        XCTAssertEqual(shownSession("a").map(SessionStore.shared.shortLabel), "Devin Cloud")
    }

    func testTitleGivenAfterTheSessionAppearedReplacesItsLabel() {
        let service = makeService()
        service.apply([makeSession("a", detail: "working")], isFirstPoll: true)

        service.apply([makeSession("a", detail: "working", title: "Fix misaligned icon")], isFirstPoll: false)

        XCTAssertEqual(shownSession("a").map(SessionStore.shared.shortLabel), "Fix misaligned icon")
    }

    func testCloudSessionShowsThePullRequestDevinReports() {
        var session = makeSession("a", detail: "working")
        session.pullRequests = [DevinCloudSession.PullRequest(url: "https://github.com/o/r/pull/42", state: "open")]

        makeService().apply([session], isFirstPoll: true)

        XCTAssertEqual(shownSession("a")?.devinCloudSession?.pullRequest?.number, 42)
    }

    func testCloudSessionWaitingOnTheUserFinishesItsTurn() {
        let service = makeService()
        service.apply([makeSession("a", detail: "working")], isFirstPoll: true)

        service.apply([makeSession("a", detail: "waiting_for_user")], isFirstPoll: false)

        XCTAssertEqual(shownSession("a")?.task, .idle)
    }

    func testSessionAlreadyWaitingAtTheFirstPollIsNotShown() {
        makeService().apply([makeSession("a", detail: "waiting_for_user")], isFirstPoll: true)

        XCTAssertNil(shownSession("a"))
    }

    func testSuspendedCloudSessionIsRemoved() {
        let service = makeService()
        service.apply([makeSession("a", detail: "working")], isFirstPoll: true)

        service.apply([makeSession("a", status: "suspended", detail: nil)], isFirstPoll: false)

        XCTAssertNil(shownSession("a"))
    }

    func testEndOfACloudSessionTheUserDismissedDeliversNothing() {
        let service = makeService()
        service.apply([makeSession("a", detail: "working")], isFirstPoll: true)
        SessionStore.shared.dismissSession(sessionKey("a"))
        delivered = []

        service.apply([], isFirstPoll: false)

        XCTAssertTrue(delivered.isEmpty)
    }

    func testWorkingChildIsAHelperOfItsParentNotASessionOfItsOwn() {
        makeService().apply([
            makeSession("a", detail: "working"),
            makeSession("child", detail: "working", title: "Review the diff", parent: "a"),
        ], isFirstPoll: true)

        XCTAssertNil(shownSession("child"))
        XCTAssertEqual(shownSession("a")?.runningHelpers, ["child"])
        XCTAssertEqual(shownSession("a")?.feedHelpers.first?.title, "Review the diff")
    }

    func testChildThatStopsWorkingLeavesItsParentsRunningHelpers() {
        let service = makeService()
        service.apply([makeSession("a", detail: "working"), makeSession("child", detail: "working", parent: "a")], isFirstPoll: true)

        service.apply([makeSession("a", detail: "working"), makeSession("child", detail: "finished", parent: "a")], isFirstPoll: false)

        XCTAssertEqual(shownSession("a")?.runningHelpers, [])
    }

    func testSessionTheLocalHooksFollowIsNotTakenOverByTheCloud() {
        _ = SessionStore.shared.process(hookObservation(
            provider: .devin, rawSessionId: "a", transcriptPath: nil, cwd: "/tmp/devin", event: .userPromptSubmitted
        ))

        makeService().apply([makeSession("a", detail: "working", title: "Cloud title")], isFirstPoll: true)

        XCTAssertNil(shownSession("a")?.devinCloudSession)
    }

    func testCloudSessionsAreNotSavedAcrossRelaunches() {
        makeService().apply([makeSession("a", detail: "working")], isFirstPoll: true)

        XCTAssertFalse(SessionStore.shared.persistableSessions.contains { $0.sessionId == "a" })
    }

    // MARK: - Staying awake

    func testWorkingSessionThatFellAsleepIsWokenByTheNextPoll() {
        let service = makeService()
        service.apply([makeSession("a", detail: "working")], isFirstPoll: true)
        putToSleep("a")

        service.apply([makeSession("a", detail: "working")], isFirstPoll: false)

        XCTAssertEqual(shownSession("a")?.task, .working)
    }

    func testWaitingSessionWithAWorkingHelperIsWokenToIdle() {
        let service = makeService()
        service.apply([makeSession("a", detail: "working")], isFirstPoll: true)
        let sessions = [makeSession("a", detail: "waiting_for_user"), makeSession("child", detail: "working", parent: "a")]
        service.apply(sessions, isFirstPoll: false)
        putToSleep("a")

        service.apply(sessions, isFirstPoll: false)

        XCTAssertEqual(shownSession("a")?.task, .idle)
    }

    func testWaitingSessionWithNothingWorkingStaysAsleep() {
        let service = makeService()
        service.apply([makeSession("a", detail: "working")], isFirstPoll: true)
        service.apply([makeSession("a", detail: "waiting_for_user")], isFirstPoll: false)
        putToSleep("a")

        service.apply([makeSession("a", detail: "waiting_for_user")], isFirstPoll: false)

        XCTAssertEqual(shownSession("a")?.task, .sleeping)
    }

    func testAHeartbeatKeepsTheSleepTimerArmedAndAConversationReadDoesNot() {
        makeService().apply([makeSession("a", detail: "working")], isFirstPoll: true)
        guard let session = shownSession("a") else { return XCTFail("precondition: shown") }

        let heartbeat = SessionReducer.reduce(
            session.lifecycle, AgentObservation(sessionKey: sessionKey("a"), context: nil, kind: .stillWorking),
            capabilities: session.capabilities, now: Date()
        ).1
        let read = SessionReducer.reduce(
            session.lifecycle,
            AgentObservation(sessionKey: sessionKey("a"), context: nil, kind: .conversationRead(prompt: "Fix it", replies: [])),
            capabilities: session.capabilities, now: Date()
        ).1

        XCTAssertTrue(heartbeat.contains(.armSleepTimer))
        XCTAssertFalse(read.contains(.armSleepTimer), "read on every poll, it must not keep a waiting session awake")
    }

    func testPollTrafficIsNotDeliveredAsAgentActivity() {
        let service = makeService()
        service.apply([makeSession("a", detail: "working")], isFirstPoll: true)
        delivered = []

        service.apply([makeSession("a", detail: "working")], isFirstPoll: false)
        service.show(makeTurn(prompt: "Fix the icon", replies: ["On it."]), ofSession: "a")

        XCTAssertTrue(delivered.isEmpty, "heartbeats and conversation reads skip the runner's activity path")
    }

    func testProgressDevinReportsStampsTheQuietWatchAndAnUnchangedPollDoesNot() {
        let service = makeService()
        service.apply([makeSession("a", detail: "working", updatedAt: 100)], isFirstPoll: true)
        stamped = []

        service.apply([makeSession("a", detail: "working", updatedAt: 100)], isFirstPoll: false)
        XCTAssertTrue(stamped.isEmpty, "no progress, no stamp")

        service.apply([makeSession("a", detail: "working", updatedAt: 160)], isFirstPoll: false)
        XCTAssertEqual(stamped, [sessionKey("a")])
    }

    func testAChildsProgressStampsItsParent() {
        let service = makeService()
        service.apply([makeSession("a", detail: "working"), makeSession("child", detail: "working", parent: "a", updatedAt: 100)], isFirstPoll: true)
        stamped = []

        service.apply([makeSession("a", detail: "working"), makeSession("child", detail: "working", parent: "a", updatedAt: 200)], isFirstPoll: false)

        XCTAssertEqual(stamped, [sessionKey("a")])
    }

    func testAHeartbeatKeepsAWorkingChildFromAgingOut() {
        let service = makeService()
        let sessions = [makeSession("a", detail: "working"), makeSession("child", detail: "working", parent: "a")]
        service.apply(sessions, isFirstPoll: true)
        guard let before = shownSession("a")?.lifecycle.helpers["child"]?.lastSeen else { return XCTFail("precondition: helper shown") }

        Thread.sleep(forTimeInterval: 0.01)
        service.apply(sessions, isFirstPoll: false)

        XCTAssertGreaterThan(shownSession("a")?.lifecycle.helpers["child"]?.lastSeen ?? .distantPast, before)
    }

    func testASessionWaitingForApprovalNeedsTheUserInsteadOfHavingFinished() {
        let service = makeService()
        service.apply([makeSession("a", detail: "working")], isFirstPoll: true)

        service.apply([makeSession("a", detail: "waiting_for_approval")], isFirstPoll: false)

        XCTAssertEqual(shownSession("a")?.task, .waiting)
        XCTAssertNil(shownSession("a")?.unseen)
        XCTAssertTrue(shownSession("a")?.lifecycle.isWaitingOnUser ?? false)
    }

    func testASessionAlreadyWaitingForApprovalWhenFirstSeenNeedsTheUser() {
        makeService().apply([makeSession("a", detail: "waiting_for_approval")], isFirstPoll: true)

        XCTAssertEqual(shownSession("a")?.task, .waiting)
    }

    // MARK: - Conversation

    func testCloudSessionShowsItsPromptAndDevinsReplies() {
        let service = makeService()
        service.apply([makeSession("a", detail: "working")], isFirstPoll: true)

        service.show(makeTurn(prompt: "Fix the icon", replies: ["On it.", "Pushed the fix."]), ofSession: "a")

        XCTAssertEqual(shownSession("a")?.lastUserPrompt, "Fix the icon")
        XCTAssertEqual(shownSession("a")?.recentAssistantMessages.map(\.text), ["On it.", "Pushed the fix."])
    }

    func testShowingTheSameTurnAgainAddsNoReplies() {
        let service = makeService()
        service.apply([makeSession("a", detail: "working")], isFirstPoll: true)
        let turn = makeTurn(prompt: "Fix the icon", replies: ["On it."])

        service.show(turn, ofSession: "a")
        service.show(turn, ofSession: "a")

        XCTAssertEqual(shownSession("a")?.recentAssistantMessages.map(\.text), ["On it."])
    }

    func testAFinalReplyReadAfterTheStopLeavesTheSessionIdle() {
        let service = makeService()
        service.apply([makeSession("a", detail: "working")], isFirstPoll: true)
        service.apply([makeSession("a", detail: "waiting_for_user")], isFirstPoll: false)

        service.show(makeTurn(prompt: "Fix the icon", replies: ["Done."]), ofSession: "a")

        XCTAssertEqual(shownSession("a")?.task, .idle)
        XCTAssertEqual(delivered.filter { if case .turnEnded = $0.kind { true } else { false } }.count, 1)
    }

    func testRefreshReadsTheShownSessionsNewestExchange() async throws {
        let service = makeService()
        service.apply([makeSession("a", detail: "working")], isFirstPoll: true)

        try await service.refreshConversations(token: "t", identity: Self.identity)

        XCTAssertEqual(shownSession("a")?.lastUserPrompt, "Fix it")
        XCTAssertEqual(shownSession("a")?.recentAssistantMessages.map(\.text), ["Done."])
    }

    func testConversationOfADismissedSessionIsNotRead() async throws {
        let requests = OSAllocatedUnfairLock<[String]>(initialState: [])
        let service = makeService(recordingInto: requests)
        service.apply([makeSession("a", detail: "working")], isFirstPoll: true)
        SessionStore.shared.dismissSession(sessionKey("a"))

        try await service.refreshConversations(token: "t", identity: Self.identity)

        XCTAssertEqual(requests.withLock { $0 }, [])
    }

    // MARK: - Token and network

    func testNoRequestIsSentWithoutASavedToken() async {
        let requests = OSAllocatedUnfairLock<[String]>(initialState: [])
        let service = makeService(recordingInto: requests)

        service.startPolling()
        try? await Task.sleep(for: .milliseconds(50))

        XCTAssertEqual(service.connection, .disconnected)
        XCTAssertEqual(requests.withLock { $0 }, [])
    }

    func testEachRequestIsNotedForThePrivacyLedger() async throws {
        let before = Date()
        let service = makeService()
        try await service.connect(token: "cog_token")
        service.stopPolling()

        XCTAssertGreaterThanOrEqual(NetworkReceipts.lastContact(host: "api.devin.ai") ?? .distantPast, before)
    }

    func testConnectSavesTheTokenWithoutSurroundingWhitespace() async throws {
        let service = makeService()

        try await service.connect(token: "  cog_token \n")
        service.stopPolling()

        XCTAssertEqual(savedTokens, ["cog_token"])
        XCTAssertEqual(service.connection, .connected)
    }

    func testConnectWithATokenDevinRejectsSavesNothing() async {
        let service = makeService(identityStatus: 401)

        do {
            try await service.connect(token: "cog_bad")
            XCTFail("expected the token to be rejected")
        } catch {
            XCTAssertEqual(error as? DevinCloudAPIError, .tokenRejected)
        }
        XCTAssertEqual(savedTokens, [])
    }

    func testConnectWithATokenReplacedWhileDevinCheckedItSavesNothing() async {
        let service = makeService()

        do {
            try await service.connect(token: "cog_old", isStillWanted: { false })
            XCTFail("expected the replaced token to be dropped")
        } catch {
            XCTAssertEqual(error as? DevinCloudService.ConnectError, .tokenReplaced)
        }
        XCTAssertEqual(savedTokens, [])
        XCTAssertEqual(service.connection, .disconnected)
    }

    func testDisconnectDeletesTheTokenAndRemovesTheCloudSessions() throws {
        let service = makeService()
        service.apply([makeSession("a", detail: "working")], isFirstPoll: true)

        try service.disconnect()

        XCTAssertEqual(savedTokens, [nil])
        XCTAssertNil(shownSession("a"))
    }

    func testDisconnectThrowsAndKeepsTheSessionsWhenTheKeychainKeepsTheToken() {
        let service = makeService()
        service.apply([makeSession("a", detail: "working")], isFirstPoll: true)
        keychainAcceptsChanges = false

        XCTAssertThrowsError(try service.disconnect())
        XCTAssertNotNil(shownSession("a"))
    }

    // MARK: - Spend

    func testSpendCaughtUpOnAfterTimeAwayIsShownAtOnce() {
        makeService().recordSpend(of: [], isCatchUp: true, now: Date())

        XCTAssertEqual(spendChangeCount, 1)
    }

    func testRoutineSpendIsLeftForTheCostStoresOwnTimer() {
        makeService().recordSpend(of: [], isCatchUp: false, now: Date())

        XCTAssertEqual(spendChangeCount, 0)
    }

    func testFirstSessionListReachesBackAMonthAsACatchUp() {
        let now = Date(timeIntervalSince1970: 1_800_000_000)
        let list = DevinCloudService.sessionList(at: now, lastListedAt: nil)

        XCTAssertEqual(list.start, now.addingTimeInterval(-30 * 86_400))
        XCTAssertTrue(list.isCatchUp)
    }

    func testSessionListSoonAfterTheLastReachesBackADayAndIsRoutine() {
        let now = Date(timeIntervalSince1970: 1_800_000_000)
        let list = DevinCloudService.sessionList(at: now, lastListedAt: now.addingTimeInterval(-600))

        XCTAssertEqual(list.start, now.addingTimeInterval(-600 - 86_400))
        XCTAssertFalse(list.isCatchUp)
    }

    func testSessionListAfterTwoMonthsAwayReachesBackNoFurtherThanAMonth() {
        let now = Date(timeIntervalSince1970: 1_800_000_000)
        let list = DevinCloudService.sessionList(at: now, lastListedAt: now.addingTimeInterval(-60 * 86_400))

        XCTAssertEqual(list.start, now.addingTimeInterval(-30 * 86_400))
        XCTAssertTrue(list.isCatchUp)
    }

    func testDisconnectRemovesTheRecordedSpend() throws {
        let service = makeService()
        var session = makeSession("a", detail: "working")
        session.onDemandUsage = 2.5
        session.createdAt = Int(Date().timeIntervalSince1970)
        service.recordSpend(of: [session], isCatchUp: true, now: Date())
        XCTAssertFalse(spendStore.buckets.isEmpty, "precondition: spend recorded")

        try service.disconnect()

        XCTAssertTrue(spendStore.buckets.isEmpty)
    }

    // MARK: - Poll pace

    func testPollsEveryTenSecondsWhileASessionIsWorking() {
        XCTAssertEqual(DevinCloudService.pollInterval(following: track([makeSession("a", detail: "working")])), .seconds(10))
    }

    func testPollsEveryThirtySecondsWhileSessionsOnlyWaitOnTheUser() {
        XCTAssertEqual(DevinCloudService.pollInterval(following: track([makeSession("a", detail: "waiting_for_user")])), .seconds(30))
    }

    func testPollsEveryMinuteWhileNoSessionIsLive() {
        XCTAssertEqual(DevinCloudService.pollInterval(following: [:]), .seconds(60))
    }

    // MARK: - Jump

    func testCloudSessionOpensInDevinsMacAppWhenJumpedTo() {
        makeService().apply([makeSession("cba79401", detail: "working")], isFirstPoll: true)
        var opened: [String] = []
        let jumpService = TerminalJumpService(openURL: { opened.append($0.absoluteString); return false })

        _ = shownSession("cba79401").map(jumpService.jump)

        XCTAssertEqual(opened, ["devin://session/cba79401"])
    }

    // MARK: - Helpers

    private static let identity = DevinCloudIdentity(userId: "user-1", orgId: "org_1", sessionsOrgId: nil)
    /// One body that answers both `/v3/self` and a session's messages.
    private nonisolated static let identityAndMessages = #"""
        {"user_id": "user-1", "org_id": "org_1", "has_next_page": false, "items": [
          {"event_id": "m1", "source": "user", "message": "Fix it", "created_at": 10},
          {"event_id": "m2", "source": "devin", "message": "Done.", "created_at": 20}
        ]}
        """#

    private func makeService(
        identityStatus: Int = 200,
        recordingInto requests: OSAllocatedUnfairLock<[String]> = OSAllocatedUnfairLock(initialState: [])
    ) -> DevinCloudService {
        let api = DevinCloudAPI(fetch: { request in
            requests.withLock { $0.append(request.url?.path ?? "") }
            let response = try XCTUnwrap(HTTPURLResponse(
                url: request.url ?? DevinCloudAPI.baseURL, statusCode: identityStatus, httpVersion: nil, headerFields: nil
            ))
            return (Data(Self.identityAndMessages.utf8), response)
        })
        return DevinCloudService(
            api: api,
            readToken: { nil },
            saveToken: { [weak self] token in
                self?.savedTokens.append(token)
                return self?.keychainAcceptsChanges ?? false
            },
            sessionStore: .shared,
            handleEvent: { [weak self] observation in
                self?.delivered.append(observation)
                SessionStore.shared.apply(observation, startsPending: false, runEffects: false)
            },
            spendStore: spendStore,
            onSpendChanged: { [weak self] in self?.spendChangeCount += 1 },
            stampProgress: { [weak self] key in self?.stamped.append(key) }
        )
    }

    /// Seen first: a finished turn nobody has looked at stays awake.
    private func putToSleep(_ id: String) {
        SessionStore.shared.apply(AgentObservation(sessionKey: sessionKey(id), context: nil, kind: .seen), runEffects: false)
        SessionStore.shared.apply(AgentObservation(sessionKey: sessionKey(id), context: nil, kind: .idleTimeout), runEffects: false)
        XCTAssertEqual(shownSession(id)?.task, .sleeping, "precondition: asleep")
    }

    private func makeSession(_ id: String, status: String = "running", detail: String?, title: String? = nil, parent: String? = nil, updatedAt: Int? = nil) -> DevinCloudSession {
        DevinCloudSession(id: id, status: status, statusDetail: detail, title: title, parentSessionId: parent, updatedAt: updatedAt)
    }

    private func makeTurn(prompt: String, replies: [String]) -> DevinCloudTurn {
        DevinCloudTurn(
            prompt: DevinCloudMessage(id: "prompt: \(prompt)", source: "user", text: prompt, createdAt: 100),
            replies: replies.enumerated().map { index, reply in
                DevinCloudMessage(id: "reply: \(reply)", source: "devin", text: reply, createdAt: 101 + index)
            }
        )
    }

    private func track(_ sessions: [DevinCloudSession]) -> [String: DevinCloudTrackedSession] {
        DevinCloudSessionDiff.changes(from: [:], to: sessions, isFirstPoll: false).tracked
    }

    private func sessionKey(_ id: String) -> ProviderSessionKey {
        ProviderSessionKey(provider: .devin, rawSessionId: id)
    }

    private func shownSession(_ id: String) -> SessionData? {
        SessionStore.shared.sessions[sessionKey(id)]
    }
}
