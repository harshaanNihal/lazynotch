import XCTest
@testable import lazynotch

@MainActor
final class MusicUITests: XCTestCase {
    private var suiteName: String!
    private var defaults: UserDefaults!

    override func setUp() {
        super.setUp()
        suiteName = "com.lazynotch.app.tests.musicui.\(UUID().uuidString)"
        defaults = UserDefaults(suiteName: suiteName)!
        defaults.removePersistentDomain(forName: suiteName)
    }

    override func tearDown() {
        defaults.removePersistentDomain(forName: suiteName)
        super.tearDown()
    }

    func testMusicIsOffByDefault() {
        AppSettings.registerDefaults(in: defaults, domainName: suiteName)

        XCTAssertFalse(defaults.bool(forKey: AppSettings.showMusicSectionKey))
    }

    func testMusicStaysOffAfterCleanInstallSetup() {
        _ = SetupState.configureInitialState(in: defaults, bundleIdentifier: suiteName)
        AppSettings.registerDefaults(in: defaults, domainName: suiteName)

        XCTAssertFalse(defaults.bool(forKey: AppSettings.showMusicSectionKey))
    }

    func testMusicStaysOnForAnExistingInstallThatNeverChoseIt() {
        defaults.set(true, forKey: AppSettings.showSpriteWhenIdleKey)
        _ = SetupState.configureInitialState(in: defaults, bundleIdentifier: suiteName)
        AppSettings.registerDefaults(in: defaults, domainName: suiteName)

        XCTAssertTrue(defaults.bool(forKey: AppSettings.showMusicSectionKey))
    }

    func testVisibleTabsPlacesMusicBetweenDayAndScreens() {
        let tabs = PanelPageTabs.visibleTabs(
            showDay: true,
            showMusic: true,
            showClips: true,
            showRewrite: true,
            showDispatch: false,
            canDispatch: false
        )

        XCTAssertEqual(tabs.map(\.title), ["Fleet", "Day", "Music", "Screens", "Rewrite"])
        XCTAssertEqual(tabs.map(\.page), [nil, .planner, .media, .clips, .ask])

        let withoutMusic = PanelPageTabs.visibleTabs(
            showDay: true,
            showMusic: false,
            showClips: true,
            showRewrite: true,
            showDispatch: false,
            canDispatch: false
        )
        XCTAssertEqual(withoutMusic.map(\.title), ["Fleet", "Day", "Screens", "Rewrite"])
    }

    func testAuxPageRouting() {
        XCTAssertEqual(NotchContentView.auxPage(forRoute: "media"), .media)
        XCTAssertEqual(NotchContentView.auxPage(forRoute: "day"), .planner)
        XCTAssertEqual(NotchContentView.auxPage(forRoute: "clips"), .clips)
        XCTAssertEqual(NotchContentView.auxPage(forRoute: "rewrite"), .ask)
        XCTAssertNil(NotchContentView.auxPage(forRoute: "fleet"))
        XCTAssertNil(NotchContentView.auxPage(forRoute: ""))
        XCTAssertFalse(PanelPageTabs.showsFleetMasthead(selection: .media, headline: "4 agents need you"))
    }

    func testVisualizerSeedAndTrackLine() {
        XCTAssertEqual(
            SynthVisualizer.seed(for: "Midnight Orbit"),
            SynthVisualizer.seed(for: "Midnight Orbit")
        )
        XCTAssertNotEqual(
            SynthVisualizer.seed(for: "Midnight Orbit"),
            SynthVisualizer.seed(for: "Night Drive")
        )

        XCTAssertEqual(
            FleetMusicStrip.trackLine(title: "Midnight Orbit", artist: "Klara Vance"),
            "Midnight Orbit · Klara Vance"
        )
        XCTAssertEqual(
            FleetMusicStrip.trackLine(title: "Ambient", artist: ""),
            "Ambient"
        )
    }
}
