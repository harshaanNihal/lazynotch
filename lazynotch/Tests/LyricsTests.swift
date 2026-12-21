import XCTest
@testable import lazynotch

@MainActor
final class LyricsTests: XCTestCase {
    private func snapshot(_ bundleID: String? = NowPlayingAppleScript.spotifyID, title: String = "Song") -> NowPlayingSnapshot {
        NowPlayingSnapshot(title: title, artist: "Artist", album: "Album", artworkData: nil, duration: 200.4, elapsed: 0,
                           timestamp: Date(), playbackRate: 1, isPlaying: true, bundleIdentifier: bundleID, appName: nil)
    }

    func testParsesStampsTagsRepeatedStampsAndGaps() {
        let lines = LRC.parse("""
        [ar:Someone]
        [00:12.50]First line
        [00:20.00][01:05.00] Chorus
        [00:30.00]
        not a lyric
        """)
        XCTAssertEqual(lines, [
            LyricLine(time: 12.5, text: "First line"),
            LyricLine(time: 20, text: "Chorus"),
            LyricLine(time: 30, text: ""),
            LyricLine(time: 65, text: "Chorus"),
        ])
    }

    func testTheCurrentLineIsTheLastOneStartedAndGapsShowTheArtist() {
        let lines = LRC.parse("[00:10.00]One\n[00:20.00]\n[00:30.00]Three")
        XCTAssertNil(LRC.currentIndex(in: lines, at: 9.9))
        XCTAssertEqual(LRC.currentIndex(in: lines, at: 10), 0)
        XCTAssertEqual(LRC.currentIndex(in: lines, at: 29), 1)
        XCTAssertEqual(LRC.currentIndex(in: lines, at: 500), 2)
        XCTAssertEqual(IslandPlayerView.lyric(in: lines, at: 15), "One")
        XCTAssertNil(IslandPlayerView.lyric(in: lines, at: 25), "an instrumental gap falls back to the artist")
        XCTAssertNil(IslandPlayerView.lyric(in: lines, at: nil))
    }

    func testTheRequestCarriesTheTrackAndNamesTheClient() throws {
        let request = try XCTUnwrap(LyricsService.request(for: snapshot(title: "A & B")))
        let items = URLComponents(url: try XCTUnwrap(request.url), resolvingAgainstBaseURL: false)?.queryItems ?? []
        XCTAssertEqual(request.url?.host, "lrclib.net")
        XCTAssertEqual(items.first { $0.name == "track_name" }?.value, "A & B")
        XCTAssertEqual(items.first { $0.name == "duration" }?.value, "200")
        XCTAssertTrue(request.value(forHTTPHeaderField: "User-Agent")?.hasPrefix("lazyNotch/") ?? false)
    }

    func testOnlyMusicAndSpotifyTracksAreLookedUp() {
        XCTAssertTrue(LyricsService.isEligible(snapshot(NowPlayingAppleScript.musicID)))
        XCTAssertTrue(LyricsService.isEligible(snapshot(NowPlayingAppleScript.spotifyID)))
        XCTAssertFalse(LyricsService.isEligible(snapshot("com.google.Chrome")), "a browser's title is a tab title")
        XCTAssertFalse(LyricsService.isEligible(snapshot(nil)))
    }

    func testAMissIsRememberedButAFailureIsTriedAgain() async {
        var calls = 0
        var answer: [LyricLine]? = nil
        var enabled = false
        let service = LyricsService(fetch: { _ in calls += 1; return answer }, isEnabled: { enabled })
        let track = snapshot()

        await service.load(track)
        XCTAssertEqual(calls, 0, "nothing leaves the Mac while Show lyrics is off")
        enabled = true

        await service.load(track)
        await service.load(track)
        XCTAssertEqual(calls, 2, "a failed request is not cached")

        answer = []
        await service.load(track)
        await service.load(track)
        XCTAssertEqual(calls, 3, "a miss is cached")
        XCTAssertEqual(service.lines(for: track), [])

        answer = [LyricLine(time: 1, text: "Hi")]
        let other = snapshot(title: "Other")
        await service.load(other)
        XCTAssertEqual(service.lines(for: other), answer)

        await service.load(snapshot("com.google.Chrome"))
        XCTAssertEqual(calls, 4, "a browser track is never sent")

        enabled = false
        XCTAssertEqual(service.lines(for: other), [], "turning it off hides cached lines")
    }
}
