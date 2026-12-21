import XCTest
@testable import lazynotch

@MainActor
private final class FakeBackend: NowPlayingBackend {
    var isAvailable: Bool
    var startCount = 0, stopCount = 0
    var sent: [NowPlayingCommand] = []
    var push: (@MainActor (NowPlayingSnapshot?) -> Void)?
    init(available: Bool = true) { isAvailable = available }
    func start(onUpdate: @escaping @MainActor (NowPlayingSnapshot?) -> Void) { startCount += 1; push = onUpdate }
    func stop() { stopCount += 1; push = nil }
    func send(_ command: NowPlayingCommand) { sent.append(command) }
    var needsPermission = false
}

private func snap(_ title: String, playing: Bool = true, elapsed: TimeInterval? = 10, at t: Date = Date(timeIntervalSince1970: 1000)) -> NowPlayingSnapshot {
    NowPlayingSnapshot(title: title, artist: "A", album: "B", artworkData: nil, duration: 100, elapsed: elapsed,
                       timestamp: t, playbackRate: playing ? 1 : 0, isPlaying: playing, bundleIdentifier: "x", appName: nil)
}

@MainActor
final class NowPlayingTests: XCTestCase {
    func testElapsedExtrapolatesAndClamps() {
        let s = snap("t")
        XCTAssertEqual(s.elapsed(at: Date(timeIntervalSince1970: 1005)), 15)
        XCTAssertEqual(s.elapsed(at: Date(timeIntervalSince1970: 5000)), 100)
        XCTAssertEqual(s.elapsed(at: Date(timeIntervalSince1970: 900)), 10)
        XCTAssertEqual(snap("t", playing: false).elapsed(at: Date(timeIntervalSince1970: 1050)), 10)
        XCTAssertNil(snap("t", elapsed: nil).elapsed(at: Date()))
        var fast = s; fast.playbackRate = 2
        XCTAssertEqual(fast.elapsed(at: Date(timeIntervalSince1970: 1005)), 20)
    }

    func testFallsBackToSecondBackendWhenFirstSilentOrUnavailable() {
        let mr = FakeBackend(), script = FakeBackend()
        let service = NowPlayingService(backends: [(.mediaRemote, mr), (.appleScript, script)], defaults: scratchDefaults())
        service.retain()
        XCTAssertEqual(mr.startCount, 1)
        XCTAssertEqual(script.startCount, 0, "fallback waits for the first backend to report")
        mr.push?(nil)
        XCTAssertEqual(script.startCount, 1)
        script.push?(snap("script"))
        XCTAssertEqual(service.current?.title, "script")
        XCTAssertEqual(service.currentSource, .appleScript)
        mr.push?(snap("mr"))
        XCTAssertEqual(service.current?.title, "mr")
        XCTAssertEqual(script.stopCount, 1, "lower priority backend stops once the first has a track")

        let down = FakeBackend(available: false), up = FakeBackend()
        let s2 = NowPlayingService(backends: [(.mediaRemote, down), (.appleScript, up)], defaults: scratchDefaults())
        s2.retain()
        XCTAssertEqual(down.startCount, 0)
        XCTAssertEqual(up.startCount, 1)
        XCTAssertEqual(s2.sources, [.appleScript])
    }

    func testRetainReleaseStartsAndStops() {
        let b = FakeBackend()
        let service = NowPlayingService(backends: [(.mediaRemote, b)], defaults: scratchDefaults())
        service.retain(); service.retain()
        XCTAssertEqual(b.startCount, 1)
        b.push?(snap("t"))
        service.release()
        XCTAssertEqual(b.stopCount, 0)
        service.release()
        XCTAssertEqual(b.stopCount, 1)
        XCTAssertNil(service.current)
        service.release()
        XCTAssertEqual(b.stopCount, 1)
    }

    func testSendRoutesToSupplyingBackend() {
        let mr = FakeBackend(), script = FakeBackend()
        let service = NowPlayingService(backends: [(.mediaRemote, mr), (.appleScript, script)], defaults: scratchDefaults())
        service.retain()
        mr.push?(nil)
        script.push?(snap("s"))
        service.send(.next)
        XCTAssertEqual(script.sent, [.next])
        XCTAssertTrue(mr.sent.isEmpty)
    }

    func testAppleScriptParsing() {
        let sep = NowPlayingAppleScript.separator
        let now = Date(timeIntervalSince1970: 5)
        let music = NowPlayingAppleScript.parse(output: ["playing", "Song", "Me", "LP", "222,5", "12.25"].joined(separator: sep), bundleID: "com.apple.Music", now: now)
        XCTAssertEqual(music?.snapshot.title, "Song")
        XCTAssertEqual(music?.snapshot.duration, 222.5)
        XCTAssertEqual(music?.snapshot.elapsed, 12.25)
        XCTAssertEqual(music?.snapshot.isPlaying, true)
        XCTAssertEqual(music?.snapshot.appName, "Music")

        let sp = NowPlayingAppleScript.parse(output: ["paused", "S", "A", "B", "180000", "3", "http://i.scdn.co/image/abc"].joined(separator: sep), bundleID: "com.spotify.client", now: now)
        XCTAssertEqual(sp?.snapshot.duration, 180)
        XCTAssertEqual(sp?.snapshot.isPlaying, false)
        XCTAssertEqual(sp?.snapshot.playbackRate, 0)
        XCTAssertEqual(sp?.artworkURL?.absoluteString, "https://i.scdn.co/image/abc")

        XCTAssertNil(NowPlayingAppleScript.parse(output: "stopped", bundleID: "com.apple.Music"))
        XCTAssertNil(NowPlayingAppleScript.parse(output: nil, bundleID: "com.apple.Music"))
        XCTAssertNil(NowPlayingAppleScript.parse(output: "playing\(sep)x", bundleID: "com.apple.Music"))
        XCTAssertEqual(NowPlayingAppleScript.best([snap("p", playing: false), snap("q")])?.title, "q")
    }

    func testMediaRemoteParsing() throws {
        let line = #"{"type":"data","diff":false,"payload":{"title":"T","artist":"Ar","album":"Al","playing":true,"playbackRate":1,"durationMicros":875021000,"elapsedTimeMicros":196097552,"timestampEpochMicros":1796976439560533,"bundleIdentifier":"com.apple.WebKit.GPU","parentApplicationBundleIdentifier":"com.apple.Safari","artworkData":"aGk="}}"#
        let s = try XCTUnwrap(MediaRemoteParser.snapshot(fromLine: Data(line.utf8)))
        XCTAssertEqual(s.title, "T")
        XCTAssertEqual(s.duration ?? 0, 875.021, accuracy: 0.001)
        XCTAssertEqual(s.elapsed ?? 0, 196.097552, accuracy: 0.001)
        XCTAssertEqual(s.bundleIdentifier, "com.apple.Safari")
        XCTAssertEqual(s.artworkData, Data("hi".utf8))
        XCTAssertTrue(s.isPlaying)
        XCTAssertNil(MediaRemoteParser.snapshot(fromLine: Data(#"{"type":"data","diff":false,"payload":{}}"#.utf8)))
        XCTAssertNil(MediaRemoteParser.snapshot(fromLine: Data("garbage".utf8)))
    }

    func testCommandMapping() {
        XCTAssertEqual(MediaRemoteParser.arguments(for: .togglePlayPause), ["send", "2"])
        XCTAssertEqual(MediaRemoteParser.arguments(for: .play), ["send", "0"])
        XCTAssertEqual(MediaRemoteParser.arguments(for: .pause), ["send", "1"])
        XCTAssertEqual(MediaRemoteParser.arguments(for: .next), ["send", "4"])
        XCTAssertEqual(MediaRemoteParser.arguments(for: .previous), ["send", "5"])
        XCTAssertEqual(MediaRemoteParser.arguments(for: .seek(to: 12.5)), ["seek", "12500000"])
        let id = "com.spotify.client"
        XCTAssertEqual(NowPlayingAppleScript.commandScript(.next, bundleID: id), "if application id \"com.spotify.client\" is running then tell application id \"com.spotify.client\" to next track")
        XCTAssertEqual(NowPlayingAppleScript.commandScript(.togglePlayPause, bundleID: "com.apple.Music"), "if application id \"com.apple.Music\" is running then tell application id \"com.apple.Music\" to playpause")
        XCTAssertEqual(NowPlayingAppleScript.commandScript(.seek(to: 3), bundleID: id), "if application id \"com.spotify.client\" is running then tell application id \"com.spotify.client\" to set player position to 3.00")
        XCTAssertTrue(NowPlayingAppleScript.infoScript(bundleID: "com.apple.Music").hasPrefix("if application id \"com.apple.Music\" is running then"))
        XCTAssertNil(NowPlayingAppleScript.commandScript(.play, bundleID: "com.google.Chrome"))
    }

    func testMediaRemoteRestartBudgetBacksOffThenSpendsUntilAnOutputLine() {
        var budget = MediaRemoteRestartBudget()
        XCTAssertEqual(budget.recordExit(), .seconds(2))
        XCTAssertEqual(budget.recordExit(), .seconds(4))
        XCTAssertEqual(budget.recordExit(), .seconds(8))
        XCTAssertEqual(budget.recordExit(), .seconds(16))
        XCTAssertEqual(budget.recordExit(), .seconds(32))
        XCTAssertNil(budget.recordExit())
        budget.recordSuccess()
        XCTAssertEqual(budget.recordExit(), .seconds(2))
    }

    #if DEBUG
    func testSampleBackendPausesOnToggle() {
        let b = SampleNowPlayingBackend()
        var last: NowPlayingSnapshot?
        b.start { last = $0 }
        XCTAssertEqual(last?.title, "Night Drive")
        XCTAssertEqual(last?.duration, 222)
        XCTAssertNotNil(last?.artworkData)
        b.send(.togglePlayPause)
        XCTAssertEqual(last?.isPlaying, false)
    }
    #endif

    func testPreferredSourceIsTriedFirstThenFallsBack() {
        let mr = FakeBackend(), script = FakeBackend()
        let service = NowPlayingService(backends: [(.mediaRemote, mr), (.appleScript, script)], defaults: scratchDefaults())
        service.retain()
        mr.push?(snap("mr"))
        XCTAssertEqual(service.currentSource, .mediaRemote)

        service.prefer(.appleScript)
        XCTAssertEqual(script.startCount, 1)
        XCTAssertEqual(service.current?.title, "mr", "keeps showing the old track while the preferred source answers")
        script.push?(snap("script"))
        XCTAssertEqual(service.currentSource, .appleScript)
        XCTAssertEqual(service.current?.title, "script")

        script.push?(nil)
        mr.push?(snap("mr again"))
        XCTAssertEqual(service.currentSource, .mediaRemote, "an empty preferred source falls back to the normal order")

        service.prefer(nil)
        XCTAssertNil(service.preferred)
    }

    private func scratchDefaults() -> UserDefaults {
        let name = "NowPlayingTests.\(UUID().uuidString)"
        addTeardownBlock { UserDefaults().removePersistentDomain(forName: name) }
        return UserDefaults(suiteName: name)!
    }

    func testPreferredSourceIsRememberedAcrossRelaunch() {
        let defaults = scratchDefaults()
        let first = NowPlayingService(backends: [(.mediaRemote, FakeBackend()), (.appleScript, FakeBackend())], defaults: defaults)
        first.prefer(.appleScript)

        let second = NowPlayingService(backends: [(.mediaRemote, FakeBackend()), (.appleScript, FakeBackend())], defaults: defaults)
        XCTAssertEqual(second.preferred, .appleScript)
        second.prefer(nil)
        let third = NowPlayingService(backends: [(.mediaRemote, FakeBackend())], defaults: defaults)
        XCTAssertNil(third.preferred)
    }

    // MARK: - Automation denied

    private let denied = TerminalBackends.AppleScriptOutcome(value: nil, errorNumber: -1743)
    private let failed = TerminalBackends.AppleScriptOutcome(value: nil, errorNumber: -600)
    private let timedOut = TerminalBackends.AppleScriptOutcome(value: nil, errorNumber: nil)

    func testOutcomeKeepsTheAppleScriptErrorNumber() {
        let error = [NSAppleScript.errorNumber: NSNumber(value: -1743)] as NSDictionary
        let outcome = TerminalBackends.outcome(value: "ignored", error: error)
        XCTAssertEqual(outcome.errorNumber, -1743)
        XCTAssertNil(outcome.value)
        XCTAssertTrue(outcome.isAutomationDenied)
        XCTAssertEqual(TerminalBackends.outcome(value: "ok", error: nil), .init(value: "ok", errorNumber: nil))
    }

    func testOnlyErrorMinus1743MeansPermissionIsNeeded() {
        XCTAssertTrue(NowPlayingAppleScript.needsPermission(outcomes: [denied], parsed: []))
        XCTAssertFalse(NowPlayingAppleScript.needsPermission(outcomes: [failed], parsed: []), "other errors stay 'nothing playing'")
        XCTAssertFalse(NowPlayingAppleScript.needsPermission(outcomes: [timedOut], parsed: []))
        XCTAssertFalse(NowPlayingAppleScript.needsPermission(outcomes: [], parsed: []), "no player running is just silence")
        let stopped = TerminalBackends.AppleScriptOutcome(value: "stopped", errorNumber: nil)
        XCTAssertFalse(NowPlayingAppleScript.needsPermission(outcomes: [stopped], parsed: []))
    }

    func testPermissionIsAStateSeparateFromNothingPlaying() {
        let mr = FakeBackend(), script = FakeBackend()
        let service = NowPlayingService(backends: [(.mediaRemote, mr), (.appleScript, script)], defaults: scratchDefaults())
        service.retain()
        mr.push?(nil)
        XCTAssertFalse(service.needsAutomationPermission, "stopped is not a permission problem")
        script.needsPermission = true
        script.push?(nil)
        XCTAssertTrue(service.needsAutomationPermission)
        XCTAssertNil(service.current)
        script.needsPermission = false
        script.push?(nil)
        XCTAssertFalse(service.needsAutomationPermission)
        script.needsPermission = true
        script.push?(snap("song"))
        XCTAssertFalse(service.needsAutomationPermission, "a track on screen outranks the flag")
        service.release()
        XCTAssertFalse(service.needsAutomationPermission)
    }

    func testJumpDenialIsRecordedPerAppAndClearedByASuccess() {
        let store = TerminalAutomationDenials()
        store.record(denied, forApp: "com.googlecode.iterm2")
        XCTAssertEqual(store.denied, ["com.googlecode.iterm2"])
        store.record(timedOut, forApp: "com.googlecode.iterm2")
        XCTAssertEqual(store.denied, ["com.googlecode.iterm2"], "a timeout does not clear it")
        store.record(.init(value: "ok", errorNumber: nil), forApp: "com.googlecode.iterm2")
        XCTAssertTrue(store.denied.isEmpty)
    }

    func testPollIntervalIsOneSecondOnlyWhilePlaying() {
        XCTAssertEqual(NowPlayingAppleScript.pollInterval(anyRunning: true, isPlaying: true), .seconds(1))
        XCTAssertEqual(NowPlayingAppleScript.pollInterval(anyRunning: true, isPlaying: false), .seconds(5))
        XCTAssertEqual(NowPlayingAppleScript.pollInterval(anyRunning: false, isPlaying: false), .seconds(8))
    }
}
