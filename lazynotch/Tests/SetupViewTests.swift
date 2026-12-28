import XCTest
@testable import lazynotch

@MainActor
final class SetupViewTests: XCTestCase {
    private var suiteName: String!
    private var defaults: UserDefaults!

    override func setUp() {
        super.setUp()
        suiteName = "com.lazynotch.app.tests.setupview.\(UUID().uuidString)"
        defaults = UserDefaults(suiteName: suiteName)!
        defaults.removePersistentDomain(forName: suiteName)
    }

    override func tearDown() {
        defaults.removePersistentDomain(forName: suiteName)
        super.tearDown()
    }

    func testQuietExitOnARerunWritesNothing() {
        AppSettings.setHooksEnabled(true, for: .codex, in: defaults)
        var completed = false
        SetupView.quietExit(isRerun: true, defaults: defaults) { _ in completed = true }

        XCTAssertFalse(completed)
        XCTAssertTrue(AppSettings.areHooksEnabled(for: .codex, in: defaults))
        for provider in AgentProvider.hooked where !provider.capabilities.connectsOnRequest {
            XCTAssertTrue(AppSettings.areHooksEnabled(for: provider, in: defaults))
        }
    }

    func testQuietExitOnFirstRunTurnsEveryHookOffAndCompletes() {
        var completed = false
        SetupView.quietExit(isRerun: false, defaults: defaults) { _ in completed = true }

        XCTAssertTrue(completed)
        for provider in AgentProvider.hooked {
            XCTAssertFalse(AppSettings.areHooksEnabled(for: provider, in: defaults))
        }
    }

    func testInitialSelectionFollowsCurrentStateOnARerunAndDefaultsOnFirstRun() {
        XCTAssertFalse(SetupView.initialSelection(isRerun: true, firstRun: true, current: false))
        XCTAssertTrue(SetupView.initialSelection(isRerun: true, firstRun: false, current: true))
        XCTAssertTrue(SetupView.initialSelection(isRerun: false, firstRun: true, current: false))
        XCTAssertFalse(SetupView.initialSelection(isRerun: false, firstRun: false, current: true))
    }

    func testNoShortcutHintShowsOnlyWhileNoShortcutIsSet() {
        XCTAssertTrue(SetupView.showsNoShortcutHint(in: defaults))
        defaults.set(GlobalShortcut(keyCode: 49, modifiers: 0x100).rawValue, forKey: AppSettings.nextBlockedShortcutKey)
        XCTAssertFalse(SetupView.showsNoShortcutHint(in: defaults))
    }

    private func choice(_ id: String, primary: Bool = true, excluded: Bool = false, on: Bool = true) -> SetupChoice {
        SetupChoice(id: id, provider: .claude, name: id, files: [], isPrimary: primary, isExcluded: excluded, isOn: on)
    }

    func testMainViewListsEveryAccountConnectWouldChangeAndNamesTheRest() {
        let choices = [choice("default"), choice("off", primary: false, on: false), choice("on", primary: false),
                       choice("never", primary: false, excluded: true, on: false)]
        XCTAssertEqual(SetupView.mainChoices(choices, pinned: []).map(\.id), ["default", "on"])
        XCTAssertEqual(SetupView.mainChoices(choices, pinned: ["off"]).map(\.id), ["default", "off", "on"])
        XCTAssertEqual(SetupView.hiddenNote(choices, pinned: []),
                       "1 more Claude account is off. 1 Claude account is set to Never touch. See Customize.")
        XCTAssertNil(SetupView.hiddenNote([choice("default")], pinned: []))
        XCTAssertEqual(SetupView.mainChoices([choice("default", excluded: true, on: false)], pinned: []).count, 1)
    }

    func testConnectSaysWhyItIsOff() {
        XCTAssertNil(SetupView.blockedReason([choice("a")]))
        XCTAssertEqual(SetupView.blockedReason([choice("a", on: false)]), "Turn on at least one agent to connect.")
        XCTAssertEqual(SetupView.blockedReason([choice("a", excluded: true, on: false)]), "Every account found is set to Never touch.")
    }

    func testOnlyARerunDisconnectsWhatIsSwitchedOff() {
        XCTAssertTrue(SetupView.disconnects(isRerun: true, isConnected: true, isOn: false))
        XCTAssertFalse(SetupView.disconnects(isRerun: false, isConnected: true, isOn: false))
        XCTAssertFalse(SetupView.disconnects(isRerun: true, isConnected: false, isOn: false))
        XCTAssertFalse(SetupView.disconnects(isRerun: true, isConnected: true, isOn: true))
    }

    func testAReRunNamesWhoseHookConnectWillRemove() {
        var off = choice("Codex", on: false)
        off.isConnected = true
        var excluded = choice("Work", excluded: true, on: false)
        excluded.isConnected = true
        let choices = [choice("Claude"), off, excluded, choice("Devin", on: false)]

        let note = SetupView.removalNote(choices, isRerun: true)
        XCTAssertEqual(note?.contains("Codex"), true)
        XCTAssertEqual(note?.contains("Work"), false)
        XCTAssertEqual(note?.contains("Devin"), false)
        XCTAssertNil(SetupView.removalNote(choices, isRerun: false))
        XCTAssertNil(SetupView.removalNote([off], isRerun: true), "Connect is off, so it removes nothing")
    }

    func testReopeningAfterAClosedTestRunsItAgain() {
        XCTAssertTrue(SetupView.needsTest(didConnect: true, isRunning: false, outcome: nil))
        XCTAssertFalse(SetupView.needsTest(didConnect: true, isRunning: true, outcome: nil))
        XCTAssertFalse(SetupView.needsTest(didConnect: true, isRunning: false, outcome: .received(.claude)))
        XCTAssertFalse(SetupView.needsTest(didConnect: false, isRunning: false, outcome: nil))
    }

    func testTheConnectedLineMatchesEachState() {
        func line(python: Bool = false, running: Bool = false, outcome: SetupHookTest.Outcome? = nil) -> String {
            SetupView.connectedLine(
                connected: [.claude], pythonMissing: python, waitsForCodex: false, isDoneMain: false,
                isRunningTest: running, testOutcome: outcome
            )
        }
        let testing = line(running: true)
        let failed = line(outcome: .noEvent(.claude, reason: nil))
        let noPython = line(python: true)
        XCTAssertEqual(Set([testing, failed, noPython]).count, 3)
        XCTAssertEqual(line(), testing, "about to start")
    }

    func testCodexWaitsUntilApprovedOrHeard() {
        for readiness in [CodexHookReadiness.needsApproval, .disabled, .notRegistered, .unverified, nil] {
            XCTAssertTrue(SetupView.waitsForCodex(connected: true, readiness: readiness, heard: false))
            XCTAssertFalse(SetupView.waitsForCodex(connected: true, readiness: readiness, heard: true))
        }
        XCTAssertFalse(SetupView.waitsForCodex(connected: true, readiness: .approved, heard: false))
        XCTAssertFalse(SetupView.waitsForCodex(connected: false, readiness: nil, heard: false))
    }

    func testDoneBecomesMainOnlyWhenNothingIsLeft() {
        func main(_ connected: [AgentProvider], awake: Set<AgentProvider> = [], codex: Bool = false, tested: Bool = false) -> Bool {
            SetupView.isDoneMain(connected: connected, awake: awake, waitsForCodex: codex, testCompleted: tested)
        }
        XCTAssertFalse(main([.claude]))
        XCTAssertTrue(main([.claude], tested: true))
        XCTAssertTrue(main([.claude, .devin], awake: [.claude], tested: true))
        XCTAssertFalse(main([.claude, .codex], awake: [.claude], codex: true, tested: true))
        XCTAssertTrue(main([.codex]))
        XCTAssertTrue(main([.codex], awake: [.codex]))
        XCTAssertTrue(main([]))
    }
}
