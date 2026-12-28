import XCTest
@testable import lazynotch

@MainActor
final class ExtensionsTests: XCTestCase {
    private var suiteName: String!
    private var defaults: UserDefaults!

    override func setUp() {
        super.setUp()
        suiteName = "com.lazynotch.app.tests.extensions.\(UUID().uuidString)"
        defaults = UserDefaults(suiteName: suiteName)!
        defaults.removePersistentDomain(forName: suiteName)
    }

    override func tearDown() {
        defaults.removePersistentDomain(forName: suiteName)
        super.tearDown()
    }

    // MARK: Migration

    func testNewInstallTurnsEverythingOffAndMarksIt() {
        XCTAssertTrue(SetupState.configureInitialState(in: defaults, bundleIdentifier: suiteName))

        for id in ExtensionID.allCases { XCTAssertFalse(id.isOn(in: defaults), "\(id)") }
        XCTAssertTrue(defaults.bool(forKey: ExtensionMigration.markerKey))
    }

    func testExistingInstallWithNothingStoredKeepsTodaysBehaviour() {
        defaults.set(true, forKey: AppSettings.showSpriteWhenIdleKey)

        XCTAssertFalse(SetupState.configureInitialState(in: defaults, bundleIdentifier: suiteName))
        AppSettings.registerDefaults(in: defaults, domainName: suiteName)

        for id: ExtensionID in [.day, .music, .dispatch, .mascots, .spend] { XCTAssertTrue(id.isOn(in: defaults), "\(id)") }
        for id: ExtensionID in [.rewrite, .screens, .edgeGlow, .agentTools, .localServices] { XCTAssertFalse(id.isOn(in: defaults), "\(id)") }
        XCTAssertTrue(defaults.bool(forKey: ExtensionMigration.markerKey))
    }

    func testExistingInstallKeepsWhatItStoredAndKeepsItsLocalServices() throws {
        defaults.set(false, forKey: AppSettings.showDaySectionKey)
        defaults.set(true, forKey: AppSettings.showRewriteSectionKey)
        defaults.set(false, forKey: AppSettings.mascotsEnabledKey)
        defaults.set(true, forKey: AppSettings.edgeGlowEnabledKey)
        let url = try XCTUnwrap(URL(string: "http://localhost:3000"))
        defaults.setEncoded([LocalService(name: "web", url: url)], forKey: AppSettings.localServicesKey)

        ExtensionMigration.migrateExistingInstall(in: defaults)

        XCTAssertFalse(ExtensionID.day.isOn(in: defaults))
        XCTAssertTrue(ExtensionID.rewrite.isOn(in: defaults))
        XCTAssertFalse(ExtensionID.mascots.isOn(in: defaults))
        XCTAssertTrue(ExtensionID.edgeGlow.isOn(in: defaults))
        XCTAssertTrue(ExtensionID.localServices.isOn(in: defaults))
    }

    func testMigrationRunsOnceAndNeverUndoesALaterChoice() {
        ExtensionMigration.migrateExistingInstall(in: defaults)
        defaults.set(false, forKey: ExtensionID.music.key)

        ExtensionMigration.migrateExistingInstall(in: defaults)

        XCTAssertFalse(ExtensionID.music.isOn(in: defaults))
    }

    func testExtensionsAreOffByDefaultOnceDefaultsAreRegistered() {
        AppSettings.registerDefaults(in: defaults, domainName: suiteName)

        for id in ExtensionID.allCases { XCTAssertFalse(id.isOn(in: defaults), "\(id)") }
        XCTAssertFalse(MascotSettings.isEnabled(in: defaults))
    }

    // MARK: Capture override

    func testCaptureModeTurnsEverythingOnUnlessTheEnvironmentListsIds() {
        ExtensionMigration.applyCaptureOverride(environment: [:], in: defaults)
        for id in ExtensionID.allCases { XCTAssertTrue(id.isOn(in: defaults), "\(id)") }

        ExtensionMigration.applyCaptureOverride(environment: ["NOTCHDECK_EXTENSIONS": "none"], in: defaults)
        for id in ExtensionID.allCases { XCTAssertFalse(id.isOn(in: defaults), "\(id)") }

        ExtensionMigration.applyCaptureOverride(environment: ["NOTCHDECK_EXTENSIONS": "day, music"], in: defaults)
        XCTAssertEqual(ExtensionID.allCases.filter { $0.isOn(in: defaults) }, [.day, .music])
    }

    // MARK: Switch

    func testSetActivatesOnceAndDeactivatesOnceHoweverOftenItIsCalled() {
        var activations = 0
        var deactivations = 0
        let catalog = [FeatureExtension(
            id: .screens, name: "Screens", summary: "", symbol: "photo",
            activate: { activations += 1 }, deactivate: { deactivations += 1 }
        )]

        Extensions.set(.screens, on: true, in: defaults, catalog: catalog)
        Extensions.set(.screens, on: true, in: defaults, catalog: catalog)
        XCTAssertEqual(activations, 1)
        XCTAssertTrue(ExtensionID.screens.isOn(in: defaults))

        Extensions.set(.screens, on: false, in: defaults, catalog: catalog)
        Extensions.set(.screens, on: false, in: defaults, catalog: catalog)
        XCTAssertEqual(deactivations, 1)
        XCTAssertFalse(ExtensionID.screens.isOn(in: defaults))
    }

    func testActivateEnabledStartsOnlyWhatIsOn() {
        var started: [ExtensionID] = []
        let catalog = [ExtensionID.day, .screens, .rewrite].map { id in
            FeatureExtension(id: id, name: "", summary: "", symbol: "", activate: { started.append(id) })
        }
        defaults.set(true, forKey: ExtensionID.screens.key)

        Extensions.activateEnabled(in: defaults, catalog: catalog)

        XCTAssertEqual(started, [.screens])
    }

    func testCatalogListsEveryExtensionOnceGroupByGroup() {
        // Mascots keep their key, but they are a part of the theme now.
        XCTAssertEqual(Set(Extensions.all.map(\.id)), Set(ExtensionID.allCases).subtracting([.mascots]))
        XCTAssertEqual(Extensions.all.count, ExtensionID.allCases.count - 1)
        let groups = Extensions.all.map(\.id.group)
        XCTAssertEqual(groups, ExtensionGroup.allCases.flatMap { group in groups.filter { $0 == group } })
    }

    func testEveryPictureOnThePageIsInTheApp() {
        for id in ExtensionID.allCases {
            guard let picture = id.picture else { continue }
            XCTAssertNotNil(NSImage(named: picture), picture)
        }
    }

    func testTurningRewriteOffReleasesItsHotkey() {
        let ask = GlobalShortcut(keyCode: 40, modifiers: 256)
        defaults.set(ask.rawValue, forKey: AppSettings.askShortcutKey)

        XCTAssertNil(GlobalShortcutService.Hotkey.ask.registeredShortcut(in: defaults))
        defaults.set(true, forKey: ExtensionID.rewrite.key)
        XCTAssertEqual(GlobalShortcutService.Hotkey.ask.registeredShortcut(in: defaults), ask)
    }

    func testLegacyEdgeFlashSurvivesTheExtensionMigration() {
        defaults.set(true, forKey: AppSettings.legacyEdgeFlashEnabledKey)
        ExtensionMigration.migrateExistingInstall(in: defaults)
        AppSettings.migrateEdgeFlash(in: defaults)

        XCTAssertTrue(ExtensionID.edgeGlow.isOn(in: defaults))
        XCTAssertNil(defaults.object(forKey: AppSettings.legacyEdgeFlashEnabledKey))
    }

    func testTurningDayOffEndsARunningFocusSessionSilently() {
        let timer = FocusTimer(defaults: defaults, workspaceNotificationCenter: NotificationCenter())
        timer.start(.focus)
        timer.stopSilently()

        XCTAssertEqual(timer.phase, .idle)
        XCTAssertTrue(timer.sessionsToday.isEmpty)
        XCTAssertEqual(timer.completedFocusSessionsToday, 0)
        XCTAssertNil(defaults.data(forKey: "plannerFocusActiveRun"))
    }

    func testTurningDayOffEndsAPausedFocusSessionToo() {
        let timer = FocusTimer(defaults: defaults, workspaceNotificationCenter: NotificationCenter())
        timer.start(.focus)
        timer.pause()
        timer.stopSilently()
        XCTAssertEqual(timer.phase, .idle)
    }

    func testTurningDayOffBuildsNothing() {
        let timer = FocusTimer.isCreated, planner = PlannerStore.isCreated
        Extensions.feature(.day)?.deactivate()
        XCTAssertEqual(FocusTimer.isCreated, timer)
        XCTAssertEqual(PlannerStore.isCreated, planner)
    }

    func testDispatchBackendIsNotBuiltWhileDispatchIsOff() {
        let before = TmuxService.isCreated
        defaults.set(false, forKey: ExtensionID.dispatch.key)
        let backend = DispatchBackend.backend(in: defaults)
        // Herdr may be installed here; either way the tmux service must not be built for an off Dispatch.
        if !HerdrService.isAvailable { XCTAssertNil(backend) }
        XCTAssertEqual(TmuxService.isCreated, before)
    }

    func testTmuxIsUsedOnlyWhenHerdrIsMissingOrTmuxWasChosen() {
        XCTAssertFalse(DispatchBackend.usesTmux(herdrInstalled: true, tmuxInstalled: true, choice: nil))
        XCTAssertFalse(DispatchBackend.usesTmux(herdrInstalled: true, tmuxInstalled: true, choice: "herdr"))
        XCTAssertTrue(DispatchBackend.usesTmux(herdrInstalled: true, tmuxInstalled: true, choice: "tmux"))
        XCTAssertFalse(DispatchBackend.usesTmux(herdrInstalled: true, tmuxInstalled: false, choice: "tmux"), "a stale choice falls back to Herdr")
        XCTAssertTrue(DispatchBackend.usesTmux(herdrInstalled: false, tmuxInstalled: true, choice: nil))
    }

    func testAgentToolsSettingsStayReachableWhenOff() {
        let agentTools = Extensions.feature(.agentTools)
        XCTAssertEqual(agentTools?.settings, .extension(.agentTools))
        XCTAssertEqual(agentTools?.settingsWhenOff, true, "the remove command must stay findable when it is off")
    }

    func testNoTestWritesTheRealExtensionPreferences() throws {
        let dir = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
        let files = try FileManager.default.contentsOfDirectory(at: dir, includingPropertiesForKeys: nil)
            .filter { $0.pathExtension == "swift" && $0.lastPathComponent != "ExtensionsTests.swift" }
        for file in files {
            for (n, line) in try String(contentsOf: file, encoding: .utf8).components(separatedBy: "\n").enumerated()
            where line.contains("UserDefaults.standard") && (line.contains(".set(") || line.contains("removeObject"))
                && (line.contains("ExtensionID") || line.contains("extension.")) {
                XCTFail("\(file.lastPathComponent):\(n + 1) writes an extension key to the real defaults")
            }
        }
    }
}
