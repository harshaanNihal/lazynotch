import XCTest
@testable import lazynotch

@MainActor
final class QuietWatchTests: XCTestCase {
    private let t0 = Date(timeIntervalSince1970: 1_000_000)
    private let five: TimeInterval = 300

    private func at(_ seconds: TimeInterval) -> Date { t0.addingTimeInterval(seconds) }

    private func book(_ ids: String..., at time: Date? = nil) -> QuietWatchBook {
        var book = QuietWatchBook()
        book.reconcile(midTurn: Set(ids), now: time ?? t0)
        return book
    }

    // MARK: Book

    func testFiresOnceAtTheThresholdPerQuietStretch() {
        var book = book("a")
        XCTAssertEqual(book.takeNewlyQuiet(threshold: five, now: at(299)), [])
        XCTAssertEqual(book.takeNewlyQuiet(threshold: five, now: at(300)), ["a"])
        XCTAssertEqual(book.takeNewlyQuiet(threshold: five, now: at(900)), [])
        book.stamp("a", now: at(900))
        XCTAssertEqual(book.takeNewlyQuiet(threshold: five, now: at(1199)), [])
        XCTAssertEqual(book.takeNewlyQuiet(threshold: five, now: at(1200)), ["a"])
    }

    func testAnyStampResetsTheClock() {
        var book = book("a")
        book.stamp("a", now: at(250))
        XCTAssertTrue(book.quiet(threshold: five, now: at(500)).isEmpty)
        XCTAssertEqual(Set(book.quiet(threshold: five, now: at(550)).keys), ["a"])
    }

    func testAGrowingTranscriptNeverGoesQuiet() {
        var book = book("codex")
        for second in stride(from: 60.0, through: 3600, by: 60) {
            book.stamp("codex", now: at(second))
            XCTAssertTrue(book.quiet(threshold: five, now: at(second + 30)).isEmpty)
        }
    }

    func testASessionLeavingTheTurnLosesItsStampAndStretch() {
        var book = book("a")
        XCTAssertEqual(book.takeNewlyQuiet(threshold: five, now: at(400)), ["a"])
        book.reconcile(midTurn: [], now: at(401))
        book.reconcile(midTurn: ["a"], now: at(402))
        XCTAssertTrue(book.quiet(threshold: five, now: at(500)).isEmpty)
    }

    func testEarliestDeadlineWinsAndQuietSessionsTickByTheMinute() {
        var book = QuietWatchBook()
        book.reconcile(midTurn: ["a"], now: t0)
        book.stamp("b", now: at(100))
        book.reconcile(midTurn: ["a", "b"], now: at(100))
        XCTAssertEqual(book.nextWake(threshold: five, now: at(110)), at(300))
        // a is quiet since 300; b is due at 400, so b is next, then the minute ticks.
        XCTAssertEqual(book.nextWake(threshold: five, now: at(310)), at(360))
        XCTAssertNil(QuietWatchBook().nextWake(threshold: five, now: t0))
    }

    func testWordNamesTheToolOrSaysQuiet() {
        XCTAssertEqual(QuietWatchBook.word(tool: "Bash", elapsed: 330), "Bash 5m")
        XCTAssertEqual(QuietWatchBook.word(tool: nil, elapsed: 600), "quiet 10m")
    }

    // MARK: Driver

    private func working(_ id: String, tool: String? = nil) -> SessionData {
        let session = SessionData(sessionId: id, provider: .claude, cwd: "/tmp")
        session.seed {
            $0.updateTask(.working, now: t0)
            $0.updateProcessingState(isProcessing: true, now: t0)
            if let tool { $0.recordPreToolUse(tool: tool, toolInput: nil, toolUseId: "t", now: t0) }
        }
        return session
    }

    func testDriverDeliversOnceAndIgnoresNonWorkingSessions() {
        let watch = QuietWatch()
        let busy = working("busy", tool: "Bash")
        let waiting = working("waiting")
        waiting.seed { $0.updateTask(.waiting, now: t0) }
        let idle = SessionData(sessionId: "idle", provider: .claude, cwd: "/tmp")
        var delivered: [String] = []
        func sync(_ seconds: TimeInterval, minutes: Int = 5) {
            watch.sync(sessions: [busy, waiting, idle], minutes: minutes, now: at(seconds)) { _, word in delivered.append(word) }
        }
        sync(0)
        sync(299)
        XCTAssertEqual(delivered, [])
        sync(301)
        sync(400)
        XCTAssertEqual(delivered, ["Bash 5m"])
        XCTAssertEqual(watch.words, [busy.id: "Bash 6m"])
        sync(0, minutes: 0)
        XCTAssertTrue(watch.words.isEmpty)
    }

    func testAMidTurnSessionTheIdleTimerPutToSleepStillGoesQuiet() {
        let watch = QuietWatch()
        let stalled = working("stalled")
        var delivered: [String] = []
        watch.sync(sessions: [stalled], minutes: 10, now: at(0)) { _, word in delivered.append(word) }
        stalled.seed { $0.updateTask(.sleeping, now: self.at(300)) }  // the 300 s idle timer fires; the turn never ended
        watch.sync(sessions: [stalled], minutes: 10, now: at(601)) { _, word in delivered.append(word) }
        XCTAssertEqual(delivered, ["quiet 10m"])
    }

    func testOffAndTenAndFifteenMinuteThresholds() {
        for (minutes, early, late) in [(0, 99_999.0, 99_999.0), (10, 599, 600), (15, 899, 900)] {
            let watch = QuietWatch()
            let session = working("s")
            var count = 0
            watch.sync(sessions: [session], minutes: minutes, now: t0) { _, _ in count += 1 }
            watch.sync(sessions: [session], minutes: minutes, now: at(early)) { _, _ in count += 1 }
            if minutes == 0 { XCTAssertEqual(count, 0); continue }
            XCTAssertEqual(count, 0, "\(minutes)m fired early")
            watch.sync(sessions: [session], minutes: minutes, now: at(late)) { _, _ in count += 1 }
            XCTAssertEqual(count, 1, "\(minutes)m")
            watch.sync(sessions: [session], minutes: 0, now: at(late))
        }
    }

    func testAStampOnTheDriverClearsTheWord() {
        let watch = QuietWatch()
        let session = working("s")
        watch.sync(sessions: [session], minutes: 5, now: t0) { _, _ in }
        watch.sync(sessions: [session], minutes: 5, now: at(400)) { _, _ in }
        XCTAssertEqual(watch.words.count, 1)
        watch.stamp(session.id, now: at(401))
        watch.sync(sessions: [session], minutes: 5, now: at(402)) { _, _ in }
        XCTAssertTrue(watch.words.isEmpty)
        watch.sync(sessions: [session], minutes: 0, now: at(402))
    }

    // MARK: Settings and policy, on a private suite

    func testDefaultsToFiveAndReadsTheChoices() {
        let suite = "QuietWatchTests-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        XCTAssertEqual(AppSettings.quietWatchDelay(in: defaults), .five)
        for delay in QuietWatchDelay.allCases {
            defaults.set(delay.rawValue, forKey: AppSettings.quietWatchMinutesKey)
            XCTAssertEqual(AppSettings.quietWatchDelay(in: defaults), delay)
        }
        defaults.set(7, forKey: AppSettings.quietWatchMinutesKey)
        XCTAssertEqual(AppSettings.quietWatchDelay(in: defaults), .five)
        AppSettings.registerDefaults(in: defaults, domainName: nil)
        defaults.removeObject(forKey: AppSettings.quietWatchMinutesKey)
        XCTAssertEqual(defaults.integer(forKey: AppSettings.quietWatchMinutesKey), 5)
    }

    func testLiveEarsRegisteredOnAndAnExplicitOffStaysOff() {
        let suite = "QuietWatchTests-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        AppSettings.registerDefaults(in: defaults, domainName: nil)
        XCTAssertTrue(defaults.bool(forKey: AppSettings.liveEarsKey))
        defaults.set(false, forKey: AppSettings.liveEarsKey)
        AppSettings.registerDefaults(in: defaults, domainName: nil)
        XCTAssertFalse(defaults.bool(forKey: AppSettings.liveEarsKey))
    }

    func testQuietNeverMakesSoundOrGlowAndOnlyOnLiveEars() {
        let on = AttentionContext(glow: EdgeGlowSettings(enabled: true, onNeedsYou: true, onFinished: true, onFailed: true))
        XCTAssertEqual(AttentionPolicy.decide(.quiet(word: "quiet 5m"), on), AttentionDecision(ear: .quiet))
        var off = on
        off.liveEars = false
        XCTAssertEqual(AttentionPolicy.decide(.quiet(word: "quiet 5m"), off), AttentionDecision())
        XCTAssertLessThan(EarReadout.Status.quiet.priority, EarReadout.Status.done.priority)
        let readout = EarReadout(sessionId: "a", name: "app", status: .quiet, ask: "Bash 5m", now: t0)
        XCTAssertFalse(readout.nameUsesNeedsYou)
        XCTAssertEqual(EarLayout.statusLine(readout, showingAsk: false), "Bash 5m")
    }
}
