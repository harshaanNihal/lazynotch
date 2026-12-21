import XCTest
@testable import lazynotch

@MainActor
final class SleepRetirementTests: XCTestCase {
    private static let thirtyMinutes: TimeInterval = 1_800
    private static let fiveHours: TimeInterval = 18_000
    private static let justUnderFiveHours: TimeInterval = 17_999
    private static let sixHours: TimeInterval = 21_600

    override func setUp() async throws {
        try await super.setUp()
        // Keep session tests away from the real Claude config folders.
        SessionStore.shared.setClaudeAccountObserverForTesting { _, _ in }
        // Keep the real last-used mascot preference out of tests.
        SessionStore.shared.setLastUsedProviderRecorderForTesting { _ in }
        LazyNotchStateMachine.shared.dependencies.sleepRetirementAge = { Self.fiveHours }
    }

    override func tearDown() async throws {
        let sessionKeys = Array(SessionStore.shared.sessions.keys)
        sessionKeys.forEach { SessionStore.shared.dismissSession($0) }
        LazyNotchStateMachine.shared.resetTestingHooks()
        SessionStore.shared.resetTestingHooks()
        try await super.tearDown()
    }

    func testSessionAsleepForTheRetirementAgeIsRetired() {
        let session = makeSession(task: .sleeping)

        LazyNotchStateMachine.shared.retireLongSleepingSessions(now: session.lastActivity.addingTimeInterval(Self.fiveHours))

        XCTAssertNil(SessionStore.shared.session(for: session.sessionKey))
    }

    func testSessionAsleepForJustUnderTheRetirementAgeStays() {
        let session = makeSession(task: .sleeping)

        LazyNotchStateMachine.shared.retireLongSleepingSessions(
            now: session.lastActivity.addingTimeInterval(Self.justUnderFiveHours)
        )

        XCTAssertTrue(SessionStore.shared.session(for: session.sessionKey) === session)
    }

    func testShorterRetirementAgeRetiresASessionSooner() {
        LazyNotchStateMachine.shared.dependencies.sleepRetirementAge = { Self.thirtyMinutes }
        let session = makeSession(task: .sleeping)

        LazyNotchStateMachine.shared.retireLongSleepingSessions(
            now: session.lastActivity.addingTimeInterval(Self.thirtyMinutes)
        )

        XCTAssertNil(SessionStore.shared.session(for: session.sessionKey))
    }

    func testIdleSessionStaysHoweverLongItHasBeenQuiet() {
        let session = makeSession(task: .idle)

        LazyNotchStateMachine.shared.retireLongSleepingSessions(now: session.lastActivity.addingTimeInterval(Self.sixHours))

        XCTAssertTrue(SessionStore.shared.session(for: session.sessionKey) === session)
    }

    func testUnseenFinishedSessionIsRetiredCountingFromItsLastActivity() {
        let session = makeSession(task: .idle)
        session.seed { $0.unseen = .finished }

        LazyNotchStateMachine.shared.retireLongSleepingSessions(now: session.lastActivity.addingTimeInterval(Self.justUnderFiveHours))
        XCTAssertTrue(SessionStore.shared.session(for: session.sessionKey) === session)

        LazyNotchStateMachine.shared.retireLongSleepingSessions(now: session.lastActivity.addingTimeInterval(Self.fiveHours))
        XCTAssertNil(SessionStore.shared.session(for: session.sessionKey))
    }

    func testLongSleepingSessionStaysWhenRetirementIsSetToNever() {
        LazyNotchStateMachine.shared.dependencies.sleepRetirementAge = { nil }
        let session = makeSession(task: .sleeping)

        LazyNotchStateMachine.shared.retireLongSleepingSessions(now: session.lastActivity.addingTimeInterval(Self.sixHours))

        XCTAssertTrue(SessionStore.shared.session(for: session.sessionKey) === session)
    }

    func testRetiredSessionComesBackOnItsNextEvent() {
        let session = makeSession(task: .sleeping)
        LazyNotchStateMachine.shared.retireLongSleepingSessions(now: session.lastActivity.addingTimeInterval(Self.fiveHours))

        LazyNotchStateMachine.shared.handleEvent(makeEvent(rawSessionId: session.rawSessionId))

        XCTAssertNotNil(SessionStore.shared.session(for: session.sessionKey))
    }

    func testEachRetirementOptionMapsToItsDurationInSeconds() {
        let expected: [SleepRetirement: TimeInterval?] = [
            .thirtyMinutes: 1_800,
            .oneHour: 3_600,
            .twoHours: 7_200,
            .fiveHours: 18_000,
            .twelveHours: 43_200,
            .oneDay: 86_400,
            .never: nil,
        ]

        for option in SleepRetirement.allCases {
            XCTAssertEqual(option.duration, expected[option], "\(option)")
        }
    }

    func testRetirementSettingDefaultsToFiveHoursWhenUnsetOrUnrecognised() {
        XCTAssertEqual(AppSettings.sleepRetirement(fromRaw: nil), .fiveHours)
        XCTAssertEqual(AppSettings.sleepRetirement(fromRaw: "fortnight"), .fiveHours)
    }

    func testRetirementSettingReadsAStoredNever() {
        XCTAssertEqual(AppSettings.sleepRetirement(fromRaw: "never"), .never)
    }

    private func makeSession(task: LazyNotchTask) -> SessionData {
        let session = SessionStore.shared.process(makeEvent(rawSessionId: "retire-\(UUID().uuidString)"))
        // The Stop event above leaves an unseen mark unless a terminal happens to be in front; these tests pick their own.
        session.seed { $0.updateTask(task, now: Date()); $0.unseen = nil }
        return session
    }

    private func makeEvent(rawSessionId: String) -> AgentObservation {
        hookObservation(
            provider: .claude,
            rawSessionId: rawSessionId,
            transcriptPath: nil,
            cwd: "/tmp",
            event: .stop,
            tool: nil,
            toolInput: nil,
            toolUseId: nil,
            userPrompt: nil,
            permissionMode: nil,
            interactive: true,
            codexProcessId: nil,
            codexOrigin: nil,
            lastAssistantMessage: nil
        )
    }
}
