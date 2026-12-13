import XCTest
@testable import notchi

final class ClosedNotchModeTests: XCTestCase {
    private func track(playing: Bool) -> NowPlayingSnapshot {
        NowPlayingSnapshot(title: "T", artist: "A", album: "", duration: 200, elapsed: 50, timestamp: Date(), playbackRate: 1, isPlaying: playing)
    }

    func testEveryCombination() {
        let phases: [FocusPhase] = [.idle, .running(kind: .focus, endsAt: .distantFuture), .paused(kind: .rest, remaining: 60)]
        let tracks: [NowPlayingSnapshot?] = [nil, track(playing: false), track(playing: true)]
        for needs in [false, true] {
            for phase in phases {
                for np in tracks {
                    for showNP in [false, true] {
                        for showFocus in [false, true] {
                            let got = ClosedNotchMode.resolve(needsYou: needs, focusPhase: phase, nowPlaying: np,
                                                              settings: .init(showNowPlaying: showNP, showFocus: showFocus))
                            let expected: ClosedNotchMode = needs ? .needsYou
                                : (showFocus && phase != .idle) ? .focus
                                : (showNP && np?.isPlaying == true) ? .music : .slots
                            XCTAssertEqual(got, expected)
                        }
                    }
                }
            }
        }
    }

    func testClockRoundsUpLikeTheFocusPage() {
        XCTAssertEqual(IslandLayout.time(24 * 60 + 59.4), "25:00")
        XCTAssertEqual(IslandLayout.time(61), "1:01")
        XCTAssertEqual(IslandLayout.time(0.4), "0:01")
        XCTAssertEqual(IslandLayout.time(0), "0:00")
        XCTAssertEqual(IslandLayout.time(-3), "0:00")
    }

    func testSettingsDefaultOn() {
        let defaults = UserDefaults(suiteName: "ClosedNotchModeTests")!
        defaults.removePersistentDomain(forName: "ClosedNotchModeTests")
        XCTAssertEqual(ClosedNotchMode.Settings.current(in: defaults), .init())
    }

    func testProgressFractions() {
        XCTAssertEqual(IslandLayout.musicFraction(elapsed: 50, duration: 200), 0.25)
        XCTAssertEqual(IslandLayout.musicFraction(elapsed: 500, duration: 200), 1)
        XCTAssertEqual(IslandLayout.musicFraction(elapsed: nil, duration: 200), 0)
        XCTAssertEqual(IslandLayout.musicFraction(elapsed: 5, duration: 0), 0)
        XCTAssertEqual(IslandLayout.focusRemainingFraction(remaining: 300, duration: 1200), 0.25)
        XCTAssertEqual(IslandLayout.focusRemainingFraction(remaining: -5, duration: 1200), 0)
        XCTAssertEqual(IslandLayout.focusRemainingFraction(remaining: 5, duration: 0), 0)
        XCTAssertEqual(IslandLayout.time(760), "12:40")
    }

    @MainActor
    func testGrowthStaysWithinCaps() {
        for width in [0, 20, 40, 400] as [CGFloat] {
            for mode in [ClosedNotchMode.music, .focus, .slots, .needsYou] {
                let g = IslandLayout.growth(for: mode, timeWidth: width)
                XCTAssertLessThanOrEqual(g, EarLayout.maxGrowth)
                XCTAssertGreaterThanOrEqual(g, 0)
            }
        }
        XCTAssertLessThanOrEqual(IslandLayout.growth(for: .focus, timeWidth: IslandLayout.focusTimeWidth), EarLayout.maxGrowth)
        XCTAssertEqual(IslandLayout.growth(for: .slots, timeWidth: 30), 0)
    }
}
