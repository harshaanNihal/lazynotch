import XCTest
@testable import lazynotch

@MainActor
final class SetupStateTests: XCTestCase {
    private var suiteName: String!
    private var defaults: UserDefaults!
    private var tempRoot: URL!

    override func setUp() {
        super.setUp()
        suiteName = "com.lazynotch.app.tests.setup.\(UUID().uuidString)"
        defaults = UserDefaults(suiteName: suiteName)!
        defaults.removePersistentDomain(forName: suiteName)
        tempRoot = FileManager.default.temporaryDirectory
            .appendingPathComponent("lazynotch-setup-tests-\(UUID().uuidString)", isDirectory: true)
    }

    override func tearDown() {
        defaults.removePersistentDomain(forName: suiteName)
        try? FileManager.default.removeItem(at: tempRoot)
        super.tearDown()
    }

    func testCleanInstallShowsSetupAndTurnsEveryExtensionOff() {
        let shouldShow = SetupState.configureInitialState(in: defaults, bundleIdentifier: suiteName)

        XCTAssertTrue(shouldShow)
        XCTAssertFalse(defaults.bool(forKey: AppSettings.setupCompletedKey))
        for id in ExtensionID.allCases {
            XCTAssertNotNil(defaults.object(forKey: id.key), "\(id) is written, not left to a default")
            XCTAssertFalse(id.isOn(in: defaults), "\(id)")
        }
        XCTAssertTrue(defaults.bool(forKey: ExtensionMigration.markerKey))
        XCTAssertFalse(SetupState.shouldInstallHooksAtLaunch(in: defaults))
    }

    func testCleanInstallLeavesCodexLiveQuotaOff() {
        // The order at launch: first-run detection writes keys, then the defaults decide whether this was an upgrade.
        SetupState.configureInitialState(in: defaults, bundleIdentifier: suiteName)
        AppSettings.registerDefaults(in: defaults, domainName: suiteName)

        XCTAssertFalse(AppSettings.isCodexUsageEnabled(in: defaults, domainName: suiteName))
    }

    func testUpgradeKeepsCodexLiveQuotaOn() {
        defaults.set(true, forKey: AppSettings.showSpriteWhenIdleKey)
        SetupState.configureInitialState(in: defaults, bundleIdentifier: suiteName)
        AppSettings.registerDefaults(in: defaults, domainName: suiteName)

        XCTAssertTrue(AppSettings.isCodexUsageEnabled(in: defaults, domainName: suiteName))
    }

    func testExistingInstallMarksSetupCompleted() {
        defaults.set(true, forKey: AppSettings.showSpriteWhenIdleKey)

        let shouldShow = SetupState.configureInitialState(in: defaults, bundleIdentifier: suiteName)

        XCTAssertFalse(shouldShow)
        XCTAssertTrue(defaults.bool(forKey: AppSettings.setupCompletedKey))
        XCTAssertTrue(SetupState.shouldInstallHooksAtLaunch(in: defaults))
    }

    func testExistingSetupCompletedFlagIsPreserved() {
        defaults.set(true, forKey: AppSettings.setupCompletedKey)
        defaults.set(false, forKey: AppSettings.showDaySectionKey)

        let shouldShow = SetupState.configureInitialState(in: defaults, bundleIdentifier: suiteName)

        XCTAssertFalse(shouldShow)
        XCTAssertTrue(defaults.bool(forKey: AppSettings.setupCompletedKey))
        XCTAssertFalse(defaults.bool(forKey: AppSettings.showDaySectionKey))
    }

    func testCompletingSetupStartsHooklessDiscovery() {
        let discovery = ProcessDiscoveryService.shared
        discovery.stop()
        addTeardownBlock { @MainActor in discovery.stop() }
        SetupState.configureInitialState(in: defaults, bundleIdentifier: suiteName)
        discovery.start(defaults: defaults)
        XCTAssertFalse(discovery.isPolling, "precondition: discovery waits for setup")

        SetupState.completeSetup(in: defaults)

        XCTAssertTrue(defaults.bool(forKey: AppSettings.setupCompletedKey))
        XCTAssertTrue(discovery.isPolling)
    }

    func testLaunchGateRequiresSetupCompleted() {
        XCTAssertFalse(SetupState.shouldInstallHooksAtLaunch(setupCompleted: false))
        XCTAssertTrue(SetupState.shouldInstallHooksAtLaunch(setupCompleted: true))
    }

    func testClaudePreviewDoesNotWriteFilesAndIncludesCommandAndEvents() {
        let accountDir = tempRoot.appendingPathComponent(".claude", isDirectory: true)
        let preview = SetupState.claudePreview(accountDirectory: accountDir, home: tempRoot)

        XCTAssertFalse(FileManager.default.fileExists(atPath: tempRoot.path))
        XCTAssertEqual(preview.files, [
            "~/.claude/settings.json",
            "~/.claude/hooks/lazynotch-hook.sh",
            "~/Library/Application Support/lazyNotch/hooks/lazynotch-hook.sh",
        ])
        XCTAssertTrue(HookInstaller.isHookInstalled(in: Data(preview.fragment.utf8)))
        XCTAssertTrue(preview.fragment.contains("Library/Application Support/lazyNotch/hooks/lazynotch-hook.sh"))
        for event in ["SessionStart", "PreToolUse", "PermissionRequest", "Stop"] {
            XCTAssertTrue(preview.fragment.contains(event), "Missing \(event)")
        }
    }

    func testCodexPreviewDoesNotWriteFilesAndIncludesCommandAndEvents() {
        let preview = SetupState.codexPreview(home: tempRoot)

        XCTAssertFalse(FileManager.default.fileExists(atPath: tempRoot.path))
        XCTAssertEqual(preview.files, [
            "~/.codex/hooks.json",
            "~/.codex/config.toml",
            "~/.codex/hooks/lazynotch-codex-hook.sh",
        ])
        XCTAssertTrue(preview.fragment.contains("lazynotch-codex-hook.sh"))
        XCTAssertTrue(preview.fragment.contains("[features]"))
        XCTAssertTrue(preview.fragment.contains("hooks = true"))
        for event in ["SessionStart", "UserPromptSubmit", "Stop"] {
            XCTAssertTrue(preview.fragment.contains(event), "Missing \(event)")
        }
    }

    func testDevinPreviewDoesNotWriteFilesAndIncludesCommandAndEvents() {
        let preview = SetupState.devinPreview(home: tempRoot)

        XCTAssertFalse(FileManager.default.fileExists(atPath: tempRoot.path))
        XCTAssertEqual(preview.files, [
            "~/.config/devin/config.json",
            "~/.config/devin/hooks/lazynotch-devin-hook.sh",
        ])
        XCTAssertTrue(preview.fragment.contains("lazynotch-devin-hook.sh"))
        for event in DevinHookInstaller.supportedEvents {
            XCTAssertTrue(preview.fragment.contains(event), "Missing \(event)")
        }
    }

    func testAbbreviatingHomeDoesNotMatchSiblingPrefix() {
        let home = URL(fileURLWithPath: "/Users/alice")
        let sibling = URL(fileURLWithPath: "/Users/alice2/repo")

        XCTAssertEqual(SetupState.abbreviatingHome(sibling, home: home), "/Users/alice2/repo")
    }

    func testProgressSurvivesViewTeardownAndResetsOnFinish() {
        let state = SetupState()
        state.didConnect = true
        state.connectedProviders = [.claude]
        state.isRunningTest = true
        state.testSessionId = SetupHookTest.sessionIdPrefix + "x"

        // A real event lands while no setup view exists (panel closed).
        state.noteArrival(rawSessionId: "real-session", provider: .claude)
        XCTAssertTrue(state.isAwake(.claude))
        state.noteArrival(rawSessionId: SetupHookTest.sessionIdPrefix + "other", provider: .claude)
        XCTAssertNil(state.testOutcome)
        state.noteArrival(rawSessionId: SetupHookTest.sessionIdPrefix + "x", provider: .claude)
        XCTAssertEqual(state.testOutcome, .received(.claude))
        XCTAssertTrue(state.testCompleted)
        XCTAssertFalse(state.isRunningTest)
        XCTAssertTrue(state.didConnect)

        state.resetProgress()
        XCTAssertFalse(state.didConnect)
        XCTAssertTrue(state.heardFrom.isEmpty)
        XCTAssertNil(state.testOutcome)
        XCTAssertTrue(state.connectedProviders.isEmpty)
    }
}
