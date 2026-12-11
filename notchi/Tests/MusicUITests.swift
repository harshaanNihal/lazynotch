import XCTest
@testable import notchi

@MainActor
final class MusicUITests: XCTestCase {
    private var suiteName: String!
    private var defaults: UserDefaults!

    override func setUp() {
        super.setUp()
        suiteName = "com.ruban.notchi.tests.musicui.\(UUID().uuidString)"
        defaults = UserDefaults(suiteName: suiteName)!
        defaults.removePersistentDomain(forName: suiteName)
    }

    override func tearDown() {
        defaults.removePersistentDomain(forName: suiteName)
        super.tearDown()
    }

    func testShowMusicSectionDefaultsToOn() {
        AppSettings.registerDefaults(in: defaults, domainName: suiteName)

        XCTAssertTrue(defaults.bool(forKey: AppSettings.showMusicSectionKey))
    }

    func testShowMusicSectionRemainsOnAfterCleanInstallSetup() {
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

    func testTimeFormatting() {
        XCTAssertEqual(MusicView.formatTime(0), "00:00")
        XCTAssertEqual(MusicView.formatTime(64), "01:04")
        XCTAssertEqual(MusicView.formatTime(102), "01:42")
        XCTAssertEqual(MusicView.formatTime(3661), "1:01:01")
        XCTAssertEqual(MusicView.formatTime(-5), "00:00")
        XCTAssertEqual(MusicView.formatTime(.nan), "00:00")

        XCTAssertEqual(MusicView.formatRemaining(elapsed: 102, duration: 240), "-02:18")
        XCTAssertEqual(MusicView.formatRemaining(elapsed: 64, duration: 222), "-02:38")
        XCTAssertEqual(MusicView.formatRemaining(elapsed: 300, duration: 240), "-00:00")

        XCTAssertEqual(MusicView.elapsedLabel(elapsed: 0, hasPosition: false), "--:--")
        XCTAssertEqual(MusicView.elapsedLabel(elapsed: 64, hasPosition: true), "01:04")
    }

    func testVisualizerSeedAndTrackLine() {
        XCTAssertEqual(
            MusicView.visualizerSeed(for: "Midnight Orbit"),
            MusicView.visualizerSeed(for: "Midnight Orbit")
        )
        XCTAssertNotEqual(
            MusicView.visualizerSeed(for: "Midnight Orbit"),
            MusicView.visualizerSeed(for: "Night Drive")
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
