import XCTest
import SwiftUI
@testable import lazynotch

final class CallQuietTests: XCTestCase {
    private var suite = ""
    private var defaults: UserDefaults!
    private var users: [MicUser] = []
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
        CallQuiet(defaults: defaults, micUsers: { [unowned self] in users })
    }

    private func inACall() -> CallQuiet {
        let quiet = makeQuiet()
        users = [chrome]
        quiet.refresh(now: start)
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

    // MARK: Start and end

    func testSettingIsOnByDefaultAndQuietStartsAtOnce() {
        let quiet = inACall()
        XCTAssertTrue(quiet.duringCalls)
        XCTAssertTrue(quiet.isQuiet)
    }

    func testQuietEndsTenSecondsAfterTheMicrophoneStops() {
        let quiet = inACall()
        users = []
        quiet.refresh(now: start + 20)
        quiet.refresh(now: start + 29)
        XCTAssertTrue(quiet.isQuiet, "a short mute does not end it")
        quiet.refresh(now: start + 30)
        XCTAssertFalse(quiet.isQuiet)
    }

    func testAMicrophoneThatComesBackRestartsTheWait() {
        let quiet = inACall()
        users = []
        quiet.refresh(now: start + 1)
        users = [chrome]
        quiet.refresh(now: start + 8)
        users = []
        quiet.refresh(now: start + 12)
        XCTAssertTrue(quiet.isQuiet)
    }

    func testADictationAppDoesNotStartQuiet() {
        let quiet = makeQuiet()
        users = [MicUser(pid: 10, bundleID: "com.electron.wispr-flow")]
        quiet.refresh(now: start)
        XCTAssertFalse(quiet.isQuiet)
    }

    // MARK: Switches

    func testTheSettingOffMeansACallIsNotQuietButQuietNowIs() {
        let quiet = inACall()
        quiet.duringCalls = false
        XCTAssertFalse(quiet.isQuiet)
        quiet.refresh(now: start + 1)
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

    func testNotInACallEndsQuietUntilTheNextCall() {
        let quiet = inACall()
        quiet.notInACall()
        XCTAssertFalse(quiet.isQuiet)
        quiet.refresh(now: start + 5)
        XCTAssertFalse(quiet.isQuiet, "the same call")
        users = []
        quiet.refresh(now: start + 10)
        quiet.refresh(now: start + 20)
        users = [chrome]
        quiet.refresh(now: start + 30)
        XCTAssertTrue(quiet.isQuiet)
    }

    func testShowDoesNotCarryIntoTheNextCallOrSurviveQuietNow() {
        let quiet = inACall()
        quiet.revealed = true
        XCTAssertTrue(quiet.isQuiet)
        XCTAssertFalse(quiet.isHidden)
        users = []
        quiet.refresh(now: start + 1)
        quiet.refresh(now: start + 11)
        users = [chrome]
        quiet.refresh(now: start + 12)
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
