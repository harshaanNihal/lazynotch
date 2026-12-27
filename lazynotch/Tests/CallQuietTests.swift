import XCTest
import SwiftUI
@testable import lazynotch

/// The microphone users a test sets; read off the main thread while the test waits.
private nonisolated final class Mic: @unchecked Sendable {
    var users: [MicUser] = []
}

final class CallQuietTests: XCTestCase {
    private var suite = ""
    private var defaults: UserDefaults!
    private let mic = Mic()
    private var users: [MicUser] {
        get { mic.users }
        set { mic.users = newValue }
    }
    private let start = Date(timeIntervalSinceReferenceDate: 1_000)
    private let chrome = MicUser(pid: 10, bundleID: "com.google.Chrome")

    override func setUp() {
        super.setUp()
        suite = "CallQuietTests-\(UUID().uuidString)"
        defaults = UserDefaults(suiteName: suite)
        users = []
    }

    override func tearDown() {
        CallQuiet.shared.quietNow = false
        defaults.removePersistentDomain(forName: suite)
        super.tearDown()
    }

    private func makeQuiet() -> CallQuiet {
        CallQuiet(defaults: defaults, micUsers: { [mic] in mic.users })
    }

    private func inACall() async -> CallQuiet {
        let quiet = makeQuiet()
        users = [chrome]
        await quiet.refresh(now: start).value
        return quiet
    }

    // MARK: Matcher

    func testCallAppsAndBrowsersCount() {
        for id in ["us.zoom.xos", "com.microsoft.teams2", "com.apple.FaceTime", "com.apple.avconferenced",
                   "com.tinyspeck.slackmacgap", "com.hnc.Discord", "Cisco-Systems.Spark", "com.apple.Safari",
                   "com.apple.WebKit.GPU", "com.google.Chrome", "com.microsoft.edgemac", "org.mozilla.firefox",
                   "company.thebrowser.Browser", "com.brave.Browser"] {
            XCTAssertTrue(CallApps.isCall([MicUser(pid: 10, bundleID: id)], ownPID: 1), id)
        }
    }

    func testDictationSystemHelpersAndLazyNotchNeverCount() {
        let others = ["com.electron.wispr-flow", "com.electron.wispr-flow.accessibility-mac-app", "com.apple.CoreSpeech",
                      "com.apple.assistantd", "com.lazynotch.app", ""].map { MicUser(pid: 10, bundleID: $0) }
        XCTAssertFalse(CallApps.isCall(others, ownPID: 1))
        XCTAssertFalse(CallApps.isCall([MicUser(pid: 1, bundleID: "com.google.Chrome")], ownPID: 1), "our own process")
    }

    func testAHelperBelongsToItsOutermostApp() {
        XCTAssertEqual(
            CallApps.outerApp(ofExecutable: "/Applications/Google Chrome.app/Contents/Frameworks/F/Helper.app/Contents/MacOS/Helper"),
            "/Applications/Google Chrome.app"
        )
        XCTAssertNil(CallApps.outerApp(ofExecutable: "/usr/libexec/avconferenced"))
    }

    // MARK: Which apps

    func testMoreCallAppsAndBrowsersCount() {
        for id in ["com.operasoftware.Opera", "com.operasoftware.OperaNext", "com.operasoftware.OperaDeveloper",
                   "company.thebrowser.dia", "net.whatsapp.WhatsApp", "ru.keepcoder.Telegram",
                   "com.google.Chrome.canary", "com.google.Chrome.beta", "com.google.Chrome.app.fmgjjmmmlfnkbppncabfkddbjimcfncm",
                   "com.microsoft.edgemac.Dev", "com.brave.Browser.nightly", "com.vivaldi.Vivaldi",
                   "com.apple.SafariTechnologyPreview", "org.mozilla.firefoxdeveloperedition", "org.mozilla.nightly",
                   "org.whispersystems.signal-desktop", "com.tencent.xinWeChat", "com.tencent.meeting",
                   "com.alibaba.DingTalkMac", "com.electron.lark", "com.larksuite.larkApp", "jp.naver.line.mac",
                   "com.kakao.KakaoTalkMac", "com.vng.zalo"] {
            XCTAssertTrue(CallApps.isCallApp(id), id)
        }
        for id in ["com.google.Chromeish", "com.apple.SafariViewService", "org.mozilla.thunderbird", "com.electron.wispr-flow",
                   "com.anthropic.claudefordesktop", "xyz.neosapien.desktop", "com.operasoftware.OperaUpdater"] {
            XCTAssertFalse(CallApps.isCallApp(id), id)
        }
    }

    // MARK: "Not in a call"

    func testNotInACallCoversOnlyTheProcessesOfThatMoment() async {
        let quiet = await inACall()
        quiet.notInACall()
        users = [chrome, MicUser(pid: 11, bundleID: "us.zoom.xos")]
        await quiet.refresh(now: start + 3600).value
        XCTAssertTrue(quiet.isQuiet, "a new call while the dismissed app still holds the microphone")
        users = [chrome]
        await quiet.refresh(now: start + 3601).value
        XCTAssertTrue(quiet.isQuiet, "a short mute does not end it")
        await quiet.refresh(now: start + 3611).value
        XCTAssertFalse(quiet.isQuiet, "only the dismissed app is left")
    }

    func testAReusedProcessNumberIsANewCall() async {
        let quiet = await inACall()
        quiet.notInACall()
        users = [MicUser(pid: chrome.pid, started: 99, bundleID: chrome.bundleID)]
        await quiet.refresh(now: start + 1).value
        XCTAssertTrue(quiet.isQuiet)
    }

    // MARK: Reading off the main thread

    func testTheMicrophoneIsReadOffTheMainThreadOneReadingAtATime() async {
        let probe = ReadProbe()
        let quiet = CallQuiet(defaults: defaults, micUsers: { probe.read() })
        let first = quiet.refresh(now: start)
        for _ in 0..<5 { quiet.refresh(now: start) }
        await first.value
        XCTAssertEqual(probe.onMain, 0)
        XCTAssertEqual(probe.most, 1, "never two at once")
        XCTAssertEqual(probe.count, 1, "requests before the read began are one reading")
    }

    func testARequestDuringAReadingReadsOnceMore() async {
        let probe = ReadProbe()
        let quiet = CallQuiet(defaults: defaults, micUsers: { probe.read() })
        probe.hold()
        let first = quiet.refresh(now: start)
        await probe.started()
        quiet.refresh(now: start)
        quiet.refresh(now: start)
        probe.release()
        await first.value
        XCTAssertEqual(probe.count, 2)
        XCTAssertEqual(probe.most, 1)
    }

    func testAResultThatArrivesAfterTheSwitchWentOffIsIgnored() async {
        let probe = ReadProbe()
        probe.users = [chrome]
        let quiet = CallQuiet(defaults: defaults, micUsers: { probe.read() })
        probe.hold()
        let reading = quiet.refresh(now: start)
        await probe.started()
        quiet.duringCalls = false
        probe.release()
        await reading.value
        XCTAssertFalse(quiet.inCall)
    }

    // MARK: Start and end

    func testSettingIsOnByDefaultAndQuietStartsAtOnce() async {
        let quiet = await inACall()
        XCTAssertTrue(quiet.duringCalls)
        XCTAssertTrue(quiet.isQuiet)
    }

    func testQuietEndsTenSecondsAfterTheMicrophoneStops() async {
        let quiet = await inACall()
        users = []
        await quiet.refresh(now: start + 20).value
        await quiet.refresh(now: start + 29).value
        XCTAssertTrue(quiet.isQuiet, "a short mute does not end it")
        await quiet.refresh(now: start + 30).value
        XCTAssertFalse(quiet.isQuiet)
    }

    func testAMicrophoneThatComesBackRestartsTheWait() async {
        let quiet = await inACall()
        users = []
        await quiet.refresh(now: start + 1).value
        users = [chrome]
        await quiet.refresh(now: start + 8).value
        users = []
        await quiet.refresh(now: start + 12).value
        XCTAssertTrue(quiet.isQuiet)
    }

    func testADictationAppDoesNotStartQuiet() async {
        let quiet = makeQuiet()
        users = [MicUser(pid: 10, bundleID: "com.electron.wispr-flow")]
        await quiet.refresh(now: start).value
        XCTAssertFalse(quiet.isQuiet)
    }

    // MARK: Switches

    func testTheSettingOffMeansACallIsNotQuietButQuietNowIs() async {
        let quiet = await inACall()
        quiet.duringCalls = false
        XCTAssertFalse(quiet.isQuiet)
        await quiet.refresh(now: start + 1).value
        XCTAssertFalse(quiet.isQuiet)
        quiet.quietNow = true
        XCTAssertTrue(quiet.isQuiet)
        XCTAssertFalse(makeQuiet().duringCalls, "the setting is saved")
    }

    func testQuietNowIsOffByDefaultAndForgottenOnRelaunch() {
        let quiet = makeQuiet()
        XCTAssertFalse(quiet.quietNow)
        quiet.quietNow = true
        XCTAssertFalse(makeQuiet().quietNow)
    }

    func testNotInACallEndsQuietUntilTheNextCall() async {
        let quiet = await inACall()
        quiet.notInACall()
        XCTAssertFalse(quiet.isQuiet)
        await quiet.refresh(now: start + 5).value
        XCTAssertFalse(quiet.isQuiet, "the same call")
        users = []
        await quiet.refresh(now: start + 10).value
        await quiet.refresh(now: start + 20).value
        users = [chrome]
        await quiet.refresh(now: start + 30).value
        XCTAssertTrue(quiet.isQuiet)
    }

    func testShowDoesNotCarryIntoTheNextCallOrSurviveQuietNow() async {
        let quiet = await inACall()
        quiet.revealed = true
        XCTAssertTrue(quiet.isQuiet)
        XCTAssertFalse(quiet.isHidden)
        users = []
        await quiet.refresh(now: start + 1).value
        await quiet.refresh(now: start + 11).value
        users = [chrome]
        await quiet.refresh(now: start + 12).value
        XCTAssertTrue(quiet.isHidden)
        quiet.revealed = true
        quiet.quietNow = true
        XCTAssertTrue(quiet.isHidden)
    }

    // MARK: Sound

    func testNoMomentMakesASoundOrShowsAnEarWhileQuiet() {
        var context = AttentionContext(glow: EdgeGlowSettings(enabled: true, onNeedsYou: true, onFinished: true, onFailed: true))
        context.isQuiet = true
        for moment in [AttentionMoment.needsYou(ask: "Allow?"), .finished(failed: false, wasBusy: true), .anotherRequest,
                       .reminder(minutes: 5), .quiet(word: "quiet 5m"), .signal, .focusReleased, .fullscreenReplay(failed: false)] {
            let decision = AttentionPolicy.decide(moment, context)
            XCTAssertFalse(decision.sound, "\(moment)")
            XCTAssertNil(decision.ear, "\(moment)")
        }
        let needsYou = AttentionPolicy.decide(.needsYou(ask: nil), context)
        XCTAssertEqual(needsYou.glow, .needsYou)
        XCTAssertTrue(needsYou.announce)
    }

    func testAlertAndFocusSoundsAreSilentWhileQuietButPreviewsPlay() async throws {
        let muted = AppSettings.isMuted
        let selection = AppSettings.notificationSoundSelection
        defer { AppSettings.isMuted = muted; AppSettings.notificationSoundSelection = selection }
        AppSettings.isMuted = false
        AppSettings.notificationSoundSelection = .system(.ping)
        let sound = SoundService.shared
        let monitor = LocalServiceMonitor(services: [])

        CallQuiet.shared.quietNow = true
        sound.previewSound(.system(.pop))
        XCTAssertEqual(sound.lastRequested, .system(.pop), "Settings previews still play")
        sound.playAlertSound()
        let timer = FocusTimer(defaults: defaults, workspaceNotificationCenter: NotificationCenter())
        timer.start(.focus, duration: 0.05)
        try await Task.sleep(for: .milliseconds(200))
        XCTAssertEqual(timer.phase, .idle)
        XCTAssertEqual(sound.lastRequested, .system(.pop))
        withExtendedLifetime(monitor) {}

        CallQuiet.shared.quietNow = false
        sound.playAlertSound()
        XCTAssertEqual(sound.lastRequested, .system(.ping))
        sound.playFocusChime()
        XCTAssertEqual(sound.lastRequested, .system(.glass))
    }

    // MARK: Words

    func testVoiceOverSaysOnlyThatAnAgentNeedsYou() {
        let event = AttentionEvent(sessionKey: ProviderSessionKey(provider: .claude, rawSessionId: "a"),
                                   agentTitle: "secret-project", toolSummary: "rm -rf build", timestamp: start)
        XCTAssertEqual(AttentionAnnouncer.announcements(events: [event], isQuiet: true), ["An agent needs you"])
    }

    func testNoProjectNameReachesTheClosedNotchCreature() {
        let session = SessionData(sessionId: "quiet-ears", provider: .claude, cwd: "/tmp/secret-project")
        let ears = EarModel.current(
            sessions: [session], store: .shared, readout: nil, left: .latest, right: .nothing,
            chosenRingProvider: nil, isExpanded: false
        )
        func label(isQuiet: Bool) -> String {
            let layout = EarRowLayout(
                notchSize: CGSize(width: 200, height: 32), screenHasNotch: true, panelScale: 1, left: .latest, right: .nothing,
                isExpanded: false, isCollapsedHovered: false, isStill: false, motionOff: false, isIsland: false,
                isCompactIdle: false, showsIslandEars: false, isQuiet: isQuiet, compactContentWidth: 200, headerSpritesPaused: false
            )
            let ring = EarRingModel.make(
                ears: ears, ringSession: nil, left: .latest, right: .nothing, readoutShowsText: false,
                readoutStatus: nil, showsEars: true, only: nil
            )
            return CollapsedEarsRow(ears: ears, ring: ring, layout: layout, onOpenSprite: { _ in }, onOpenUsage: {})
                .spriteAccessibilityLabel(side: .left)
        }
        XCTAssertTrue(label(isQuiet: false).contains("secret-project"))
        XCTAssertFalse(label(isQuiet: true).contains("secret-project"))
    }

    func testNoReadoutShowsWhileQuiet() {
        var isQuiet = true
        let ears = EarReadoutController(panelManager: NotchPanelManager(), isQuiet: { isQuiet })
        let readout = EarReadout(sessionId: "a", name: "secret-project", status: .done, now: Date())
        ears.offer(readout)
        XCTAssertNil(ears.current)
        isQuiet = false
        ears.offer(readout)
        XCTAssertNotNil(ears.current)
        ears.cancel()
    }

    func testNoSongOrCountdownInTheClosedNotchWhileQuiet() {
        let settings = ClosedNotchMode.Settings.current(in: defaults, isQuiet: true)
        XCTAssertFalse(settings.showNowPlaying)
        XCTAssertFalse(settings.showFocus)
    }

    func testNoSongCoverInTheAppearancePreviewWhileQuiet() {
        XCTAssertFalse(ClosedNotchPreview.islandSettings(showNowPlaying: true, showFocus: true, isQuiet: true).showNowPlaying)
        XCTAssertTrue(ClosedNotchPreview.islandSettings(showNowPlaying: true, showFocus: true, isQuiet: false).showNowPlaying)
    }

    func testSettingsPagesWithNamesStayCovered() {
        XCTAssertFalse(SettingsScreen.approvals.isNamelessWhileQuiet)
        XCTAssertTrue(SettingsScreen.alerts.isNamelessWhileQuiet)
    }

    // MARK: Keyboard

    func testAnswerShortcutsAreBlockedButCloseAndSettingsAreNot() {
        for (code, modifiers) in [(36, NSEvent.ModifierFlags.command), (36, [.command, .shift]), (51, .command), (38, .command), (15, .command)] {
            XCTAssertTrue(NotchPanel.isBlockedWhileQuiet(keyCode: UInt16(code), modifiers: modifiers), "\(code)")
        }
        for code in [13, 43, 33] {   // W, comma, [
            XCTAssertFalse(NotchPanel.isBlockedWhileQuiet(keyCode: UInt16(code), modifiers: .command), "\(code)")
        }
    }

    func testAPermissionCardCannotBeAnsweredByKeyboardWhileHidden() async throws {
        var answered = 0
        let quiet = makeQuiet()

        func approve() async throws {
            let gate = QuietGate(quiet: quiet, route: .fleet, sessions: [], needsYouCount: 1, settingsPath: .constant([])) {
                QuestionPromptView(
                    questions: [PendingQuestion(question: "Run it?", header: nil, options: [("Yes", nil), ("No", nil)], decisions: [.allowOnce, .deny])],
                    isPermissionRequest: true,
                    onSubmitAnswers: { _, _ in answered += 1; return true }
                )
            }
            let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 400, height: 400), styleMask: .borderless, backing: .buffered, defer: false)
            window.isReleasedWhenClosed = false
            window.contentView = NSHostingView(rootView: gate)
            window.contentView?.layoutSubtreeIfNeeded()
            try await Task.sleep(for: .milliseconds(100))
            NotificationCenter.default.post(name: .notchDeckApprovePermission, object: nil)
            try await Task.sleep(for: .milliseconds(100))
            window.contentView = nil
            window.close()
        }

        quiet.quietNow = true
        try await approve()
        XCTAssertEqual(answered, 0)

        quiet.quietNow = false
        try await approve()
        XCTAssertEqual(answered, 1, "the harness does answer a card that is shown")
    }
}

/// Counts readings, and can hold one until the test lets it go.
private nonisolated final class ReadProbe: @unchecked Sendable {
    private let lock = NSLock()
    private let gate = DispatchSemaphore(value: 0)
    private var held = false
    private var running = 0
    private(set) var count = 0
    private(set) var most = 0
    private(set) var onMain = 0
    var users: [MicUser] = []

    func hold() { held = true }
    func release() {
        held = false
        gate.signal()
    }

    func started() async {
        while lock.withLock({ count }) == 0 { try? await Task.sleep(for: .milliseconds(5)) }
    }

    func read() -> [MicUser] {
        let wait = lock.withLock {
            running += 1
            count += 1
            most = max(most, running)
            if Thread.isMainThread { onMain += 1 }
            return held && count == 1
        }
        if wait { gate.wait() }
        lock.withLock { running -= 1 }
        return users
    }
}
