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
        for provider in AgentProvider.hooked {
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
}
