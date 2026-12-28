import XCTest
import SwiftUI
@testable import lazynotch

final class MusicSurfacesTests: XCTestCase {
    func testOneTimeFormat() {
        XCTAssertEqual(MusicTime.clock(65), "1:05")
        XCTAssertEqual(MusicTime.clock(3723), "1:02:03")
        XCTAssertEqual(MusicTime.clock(-4), "0:00")
        XCTAssertEqual(MusicTime.clock(.nan), "--:--")
        XCTAssertEqual(MusicTime.clock(nil), "--:--")
        XCTAssertEqual(MusicTime.remaining(elapsed: 50, duration: 200), "-2:30")
        XCTAssertEqual(MusicTime.remaining(elapsed: nil, duration: 200), "--:--")
        XCTAssertEqual(MusicTime.remaining(elapsed: 10, duration: 0), "--:--")
        XCTAssertEqual(MusicTime.remaining(elapsed: 300, duration: 240), "-0:00")
    }

    /// Elapsed and remaining are floored the same way, so they always add up to the length.
    func testElapsedAndRemainingNeverDisagree() {
        for elapsed in stride(from: 70.0, through: 72.0, by: 0.25) {
            XCTAssertEqual(MusicTime.clock(elapsed), "1:" + String(Int(elapsed) - 60))
            XCTAssertEqual(MusicTime.remaining(elapsed: elapsed, duration: 222), "-" + MusicTime.clock(222 - floor(elapsed)))
        }
    }

    func testSeekTargetClamps() {
        XCTAssertEqual(MusicView.seekTarget(elapsed: 5, delta: -10, duration: 100), 0)
        XCTAssertEqual(MusicView.seekTarget(elapsed: 95, delta: 10, duration: 100), 100)
        XCTAssertEqual(MusicView.seekTarget(elapsed: 50, delta: 10, duration: 100), 60)
    }

    func testSwitchTargetOnlyWhenThereIsSomewhereToGo() {
        let both: [NowPlayingSource] = [.mediaRemote, .appleScript]
        XCTAssertNil(MusicView.switchTarget(sources: [.mediaRemote], current: .mediaRemote, preferred: nil, playerName: "Music"))
        XCTAssertNil(MusicView.switchTarget(sources: both, current: .mediaRemote, preferred: nil, playerName: nil))
        XCTAssertNil(MusicView.switchTarget(sources: [.sample], current: .sample, preferred: nil, playerName: nil))
        XCTAssertEqual(MusicView.switchTarget(sources: both, current: .mediaRemote, preferred: nil, playerName: "Spotify")?.source, .appleScript)
        let back = MusicView.switchTarget(sources: both, current: .appleScript, preferred: .appleScript, playerName: "Music")
        XCTAssertNotNil(back)
        XCTAssertNil(back?.source)
    }

    func testBackdropKeepsInkContrastAndNeverGoesAmber() {
        let ink = ArtworkTint.RGB(r: 0.62, g: 0.69, b: 0.80)
        let dark = MusicBackdrop.Tone.make(isLight: false, inkLuminances: [ArtworkTint.relativeLuminance(ink), 0.9])
        let samples: [ArtworkTint.RGB] = [
            .init(r: 1, g: 1, b: 1), .init(r: 1, g: 0.55, b: 0), .init(r: 0.95, g: 0.8, b: 0.1),
            .init(r: 0, g: 1, b: 0), .init(r: 0.2, g: 0.3, b: 0.9), .init(r: 0, g: 0, b: 0),
        ]
        for c in samples {
            let out = MusicBackdrop.toned(c, tone: dark)
            let lum = ArtworkTint.relativeLuminance(out)
            XCTAssertGreaterThanOrEqual((ArtworkTint.relativeLuminance(ink) + 0.05) / (lum + 0.05), 4.5, "\(c)")
            if ArtworkTint.hsb(of: c).s > 0.5, ArtworkTint.warmHueRange.contains(ArtworkTint.hsb(of: c).h) {
                XCTAssertLessThan(ArtworkTint.hsb(of: out).s, 0.3, "warm covers are desaturated: \(c)")
            }
        }

        let inkDark = 0.02
        let light = MusicBackdrop.Tone.make(isLight: true, inkLuminances: [inkDark])
        for c in samples {
            let lum = ArtworkTint.relativeLuminance(MusicBackdrop.toned(c, tone: light))
            XCTAssertGreaterThanOrEqual((lum + 0.05) / (inkDark + 0.05), 4.5, "\(c)")
        }
    }

    func testBackdropRendersFromArtwork() throws {
        let data = try XCTUnwrap(NSImage(size: NSSize(width: 40, height: 40), flipped: false) { rect in
            NSColor.systemBlue.setFill(); rect.fill(); return true
        }.tiffRepresentation)
        let image = try XCTUnwrap(MusicBackdrop.render(from: data, tone: .make(isLight: false, inkLuminances: [0.4])))
        XCTAssertEqual(image.width, MusicBackdrop.width)
        XCTAssertEqual(MusicBackdrop.alpha(x: MusicBackdrop.width / 2, y: MusicBackdrop.height - 1), 0, accuracy: 0.001)
        // No hard seam: the first row is clear and the wash reaches full strength a few rows down.
        XCTAssertEqual(MusicBackdrop.alpha(x: MusicBackdrop.width / 2, y: 0), 0, accuracy: 0.001)
        XCTAssertEqual(MusicBackdrop.alpha(x: MusicBackdrop.width / 2, y: 4), 1, accuracy: 0.001)
    }

    func testThumbnailDownsamplesToDisplaySize() throws {
        let data = try XCTUnwrap(NSImage(size: NSSize(width: 600, height: 600), flipped: false) { rect in
            NSColor.systemPink.setFill(); rect.fill(); return true
        }.tiffRepresentation)
        let thumb = try XCTUnwrap(ArtworkCache.thumbnail(from: data, maxPixels: 192))
        XCTAssertLessThanOrEqual(max(thumb.width, thumb.height), 192)
    }

    func testVisualizerFrameRateIsCapped() {
        XCTAssertLessThanOrEqual(SynthVisualizer.maxFramesPerSecond, 12)
    }

    func testSteppedKeyframesHoldEachLevelThenJump() {
        let levels = SynthVisualizer.stepLevels(bar: 2, seed: 7, fps: 8)
        XCTAssertEqual(levels.count, 32)
        XCTAssertTrue(levels.allSatisfy { (0.25...1).contains($0) })
        let frames = SynthVisualizer.steppedKeyframes(levels)
        XCTAssertEqual(frames.values.count, levels.count * 2)
        XCTAssertEqual(frames.keyTimes.count, frames.values.count)
        XCTAssertEqual(frames.keyTimes.first, 0)
        XCTAssertEqual(frames.keyTimes.last, 1)
        XCTAssertEqual(frames.keyTimes, frames.keyTimes.sorted())
        XCTAssertEqual(frames.values[0], frames.values[1])
    }

    func testScrubberTintFallsBackWhereTheCardHidesIt() {
        XCTAssertEqual(MusicView.scrubberTint(.white, on: [.black], fallback: .red), .white)
        XCTAssertEqual(MusicView.scrubberTint(.white, on: [.black, Color(white: 0.9)], fallback: .red), .red)
    }

    /// Pictures of the player on cards, for a person to look at, only when `TEST_RUNNER_MUSIC_PICTURES=<dir>` asks.
    @MainActor
    func testCardPictures() async throws {
        guard let out = ProcessInfo.processInfo.environment["MUSIC_PICTURES"] else { throw XCTSkip("MUSIC_PICTURES not set") }
        let before = ThemeStore.shared.snapshot
        defer { ThemeStore.shared.restore(before) }
        let suite = "music-pictures"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let lrc = "[00:40.00]Streetlights blur\n[01:00.00]Radio low, the road is free\n[01:10.00]Night drive, nowhere to be\n[01:20.00]Windows down"
        for (state, hasLyrics, switches) in [("lyrics", true, false), ("lyrics-switch", true, true), ("switch", false, true), ("alone", false, false)] {
            let backends: [(NowPlayingSource, NowPlayingBackend)] = switches
                ? [(.mediaRemote, SampleNowPlayingBackend()), (.appleScript, SampleNowPlayingBackend())]
                : [(.sample, SampleNowPlayingBackend())]
            let service = NowPlayingService(backends: backends, defaults: defaults)
            service.prefer(switches ? .appleScript : nil)
            let lyrics = LyricsService(fetch: { _ in hasLyrics ? LRC.parse(lrc) : [] }, isEnabled: { true })
            for theme in ["night", "swiss-signal", "prism", "sticker", "clawdius"] {
                ThemeStore.shared.apply(ThemeSelection(packId: theme, overrides: ThemeOverrides()))
                for size in PanelSize.allCases {
                    ThemeStore.shared.size = size
                    let view = MusicView(service: service, lyrics: lyrics)
                        .padding(14)
                        .frame(width: size.width)
                        .fixedSize(horizontal: false, vertical: true)
                        .background(ThemeStore.shared.resolved.palette.ground)
                        .environment(\.cardPage, CardPage(height: 380))
                    let host = NSHostingView(rootView: view)
                    let window = NSWindow(contentRect: NSRect(x: -4000, y: -4000, width: size.width, height: 600), styleMask: .borderless, backing: .buffered, defer: false)
                    window.isReleasedWhenClosed = false
                    window.contentView = host
                    window.orderBack(nil)
                    defer { window.close() }
                    try await Task.sleep(for: .milliseconds(500))
                    window.setContentSize(host.fittingSize)
                    try await Task.sleep(for: .milliseconds(100))
                    let rep = try XCTUnwrap(host.bitmapImageRepForCachingDisplay(in: host.bounds))
                    host.cacheDisplay(in: host.bounds, to: rep)
                    try XCTUnwrap(rep.representation(using: .png, properties: [:]))
                        .write(to: URL(fileURLWithPath: out).appendingPathComponent("\(theme)-\(size.rawValue)-\(state).png"))
                }
            }
        }
    }
}
