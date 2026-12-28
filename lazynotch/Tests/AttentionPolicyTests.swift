import XCTest
@testable import lazynotch

/// Every row of the attention matrix (plan §1.3), against every moment. Pure: no settings, no devices.
final class AttentionPolicyTests: XCTestCase {
    private var allGlow: EdgeGlowSettings {
        EdgeGlowSettings(enabled: true, onNeedsYou: true, onFinished: true, onFailed: true)
    }

    private func context(_ edit: (inout AttentionContext) -> Void = { _ in }) -> AttentionContext {
        var context = AttentionContext(glow: allGlow)
        edit(&context)
        return context
    }

    private let needsYou = AttentionMoment.needsYou(ask: "Allow Bash?")
    private let done = AttentionMoment.finished(failed: false, wasBusy: true)
    private let failed = AttentionMoment.finished(failed: true, wasBusy: true)
    private let reminder = AttentionMoment.reminder(minutes: 5)

    private func decide(_ moment: AttentionMoment, _ edit: (inout AttentionContext) -> Void = { _ in }) -> AttentionDecision {
        AttentionPolicy.decide(moment, context(edit))
    }

    // MARK: Baseline

    func testEverythingOnGivesTheFullSetForEachMoment() {
        XCTAssertEqual(decide(needsYou), AttentionDecision(sound: true, glow: .needsYou, ear: .needsYou, announce: true))
        XCTAssertEqual(decide(done), AttentionDecision(sound: true, glow: .done, ear: .done))
        XCTAssertEqual(decide(failed), AttentionDecision(sound: true, glow: .failed, ear: .failed))
        XCTAssertEqual(decide(reminder), AttentionDecision(sound: true, glow: .needsYou, ear: .needsYou, announce: true))
        XCTAssertEqual(decide(.focusReleased), AttentionDecision(sound: true))
    }

    // MARK: Row: session is interactive (sound and announce need it; glow and ears ignore it)

    func testNonInteractiveSessionsGetNoSoundOrAnnouncementButStillGlowAndEars() {
        for moment in [needsYou, done, reminder] {
            XCTAssertFalse(decide(moment) { $0.isInteractive = false }.sound, "\(moment)")
        }
        for moment in [done, reminder] {
            XCTAssertFalse(decide(moment) { $0.isInteractive = false }.announce, "\(moment)")
        }
        // A fresh wait is announced once even for a headless session; the ear used to speak for it.
        XCTAssertTrue(decide(needsYou) { $0.isInteractive = false }.announce)
        XCTAssertEqual(decide(needsYou) { $0.isInteractive = false }.glow, .needsYou)
        XCTAssertEqual(decide(needsYou) { $0.isInteractive = false }.ear, .needsYou)
        XCTAssertEqual(decide(done) { $0.isInteractive = false }.glow, .done)
        XCTAssertEqual(decide(done) { $0.isInteractive = false }.ear, .done)
    }

    func testANonInteractiveFinishIsNotHeldByFocus() {
        let decision = decide(done) { $0.isInteractive = false; $0.focusHoldsFinishes = true }
        XCTAssertFalse(decision.holdFinish)
        XCTAssertFalse(decision.sound)
    }

    // MARK: Row: sound selected / muted

    func testNoSoundSelectedOrMutedSilencesEverySoundAndOnlyTheSound() {
        for edit in [{ (c: inout AttentionContext) in c.soundSelected = false }, { (c: inout AttentionContext) in c.isMuted = true }] {
            for moment in [needsYou, done, failed, reminder, .focusReleased] {
                XCTAssertFalse(decide(moment, edit).sound, "\(moment)")
            }
            XCTAssertEqual(decide(needsYou, edit).ear, .needsYou)
            XCTAssertTrue(decide(needsYou, edit).announce)
        }
    }

    func testTheGlowOnlyWhenMutedOptionNeedsMute() {
        var glow = allGlow
        glow.onlyWhenMuted = true
        for moment in [needsYou, done, failed, reminder] {
            XCTAssertNil(AttentionPolicy.decide(moment, AttentionContext(glow: glow)).glow, "\(moment)")
            XCTAssertNotNil(AttentionPolicy.decide(moment, AttentionContext(isMuted: true, glow: glow)).glow, "\(moment)")
        }
    }

    // MARK: Row: any terminal frontmost (blocks sound only)

    func testAFrontTerminalBlocksTheSoundAndNothingElse() {
        for moment in [needsYou, done, failed, reminder, .focusReleased] {
            XCTAssertFalse(decide(moment) { $0.terminalFocused = true }.sound, "\(moment)")
        }
        let decision = decide(needsYou) { $0.terminalFocused = true }
        XCTAssertEqual(decision, AttentionDecision(sound: false, glow: .needsYou, ear: .needsYou, announce: true))
    }

    // MARK: Row: Focus run holds finishes

    func testFocusHoldsAnInteractiveFinishInsteadOfPlayingItAndBlocksItsGlowAndEar() {
        for moment in [done, failed] {
            XCTAssertEqual(decide(moment) { $0.focusHoldsFinishes = true }, AttentionDecision(holdFinish: true), "\(moment)")
        }
    }

    func testFocusHoldsAFinishWithNothingRunningToo() {
        let decision = decide(.finished(failed: false, wasBusy: false)) { $0.focusHoldsFinishes = true }
        XCTAssertEqual(decision, AttentionDecision(holdFinish: true))
    }

    func testFocusDoesNotHoldNeedsYou() {
        XCTAssertEqual(
            decide(needsYou) { $0.focusHoldsFinishes = true },
            AttentionDecision(sound: true, glow: .needsYou, ear: .needsYou, announce: true)
        )
    }

    func testFocusBlocksTheReminderCompletely() {
        XCTAssertEqual(decide(reminder) { $0.focusHoldsFinishes = true }, AttentionDecision())
    }

    func testReleasingFocusPlaysOneChimeAndNothingElse() {
        XCTAssertEqual(decide(.focusReleased) { $0.focusHoldsFinishes = true }, AttentionDecision(sound: true))
    }

    // MARK: Row: per-status glow toggles

    func testEachGlowToggleGatesItsOwnStatus() {
        func glow(_ moment: AttentionMoment, _ edit: (inout EdgeGlowSettings) -> Void) -> EarReadout.Status? {
            var settings = allGlow
            edit(&settings)
            return AttentionPolicy.decide(moment, AttentionContext(glow: settings)).glow
        }
        XCTAssertNil(glow(needsYou) { $0.onNeedsYou = false })
        XCTAssertNil(glow(reminder) { $0.onNeedsYou = false })
        XCTAssertNil(glow(done) { $0.onFinished = false })
        XCTAssertEqual(glow(failed) { $0.onFinished = false }, .failed)
        XCTAssertNil(glow(failed) { $0.onFailed = false })
        XCTAssertEqual(glow(done) { $0.onFailed = false }, .done)
        XCTAssertNil(glow(needsYou) { $0.enabled = false })
    }

    func testAGlowToggleNeverTouchesTheEarOrTheSound() {
        var glow = allGlow
        glow.enabled = false
        XCTAssertEqual(
            AttentionPolicy.decide(needsYou, AttentionContext(glow: glow)),
            AttentionDecision(sound: true, glow: nil, ear: .needsYou, announce: true)
        )
    }

    // MARK: Row: hidden for fullscreen (glow for done/failed only; the ear's suppression is the ear's own)

    func testHiddenForFullscreenBlocksTheFinishGlowButNotNeedsYou() {
        XCTAssertNil(decide(done) { $0.hiddenForFullscreen = true }.glow)
        XCTAssertNil(decide(failed) { $0.hiddenForFullscreen = true }.glow)
        XCTAssertEqual(decide(needsYou) { $0.hiddenForFullscreen = true }.glow, .needsYou)
        XCTAssertEqual(decide(reminder) { $0.hiddenForFullscreen = true }.glow, .needsYou)
        // The ear controller suppresses its own readouts there, so the policy still offers them.
        XCTAssertEqual(decide(done) { $0.hiddenForFullscreen = true }.ear, .done)
        XCTAssertTrue(decide(done) { $0.hiddenForFullscreen = true }.sound)
    }

    // MARK: Row: live ears setting

    func testLiveEarsOffRemovesTheEarOnly() {
        for moment in [needsYou, done, failed, reminder] {
            XCTAssertNil(decide(moment) { $0.liveEars = false }.ear, "\(moment)")
        }
        XCTAssertEqual(decide(done) { $0.liveEars = false }, AttentionDecision(sound: true, glow: .done))
    }

    // MARK: Preserved: the chime on every Stop

    func testAStopWithNothingRunningKeepsTheChimeOnly() {
        XCTAssertEqual(decide(.finished(failed: false, wasBusy: false)), AttentionDecision(sound: true))
        XCTAssertEqual(decide(.finished(failed: true, wasBusy: false)), AttentionDecision(sound: true))
    }

    // MARK: Rows owned by the devices stay out of the policy

    func testThePolicyHasNoDeviceRepeatGatesAndNoAutoOpenOutput() {
        // Cooldown, rate limiter, queue, grouping and pane checks are the devices'. And an attention moment never opens the panel.
        let outputs = Mirror(reflecting: AttentionDecision()).children.compactMap(\.label)
        XCTAssertEqual(outputs, ["sound", "glow", "ear", "card", "announce", "holdFinish", "holdForFullscreen"])
    }

    func testTwoIdenticalMomentsDecideTheSameThing() {
        // No hidden state: repeating a moment is the devices' business (cooldowns), not the policy's.
        XCTAssertEqual(decide(needsYou), decide(needsYou))
    }

    // MARK: Approved behaviour changes (plan §3.2 A4)

    func testChange1_ACodexApprovalFromATranscriptGetsTheFullAlert() {
        // The reducer asks for a needs-you moment for it (SessionReducerTests); the policy answers with the whole set.
        let decision = decide(.needsYou(ask: "Run rm -rf build?"))
        XCTAssertTrue(decision.sound)
        XCTAssertEqual(decision.glow, .needsYou)
        XCTAssertEqual(decision.ear, .needsYou)
        XCTAssertTrue(decision.announce)
    }

    func testChange2_AskUserQuestionPlaysTheNeedsYouSound() {
        // AskUserQuestion via PreToolUse is a needs-you moment like any other, so it chimes.
        XCTAssertTrue(decide(.needsYou(ask: "Which path?")).sound)
    }

    func testASecondRequestWhileWaitingChimesAndNothingElse() {
        XCTAssertEqual(decide(.anotherRequest), AttentionDecision(sound: true))
        XCTAssertEqual(decide(.anotherRequest) { $0.terminalFocused = true }, AttentionDecision())
        XCTAssertEqual(decide(.anotherRequest) { $0.soundSelected = false }, AttentionDecision())
    }

    func testChange4_VoiceOverHearsNeedsYouOnceFromTheAnnouncer() {
        XCTAssertTrue(decide(needsYou).announce)
        let readout = EarReadout(sessionId: "a", name: "a", status: .needsYou, ask: "Allow Bash?", now: Date())
        XCTAssertNil(MainActor.assumeIsolated { EarReadoutController.announcement(for: readout) })
    }

    // MARK: Fullscreen: held, then replayed once

    private let sessionA = ProviderSessionKey(provider: .claude, rawSessionId: "a")
    private let sessionB = ProviderSessionKey(provider: .claude, rawSessionId: "b")
    private let t1 = Date(timeIntervalSince1970: 100)
    private let t2 = Date(timeIntervalSince1970: 200)

    func testAFinishUnderFullscreenIsHeldForReplay() {
        XCTAssertTrue(decide(done) { $0.hiddenForFullscreen = true }.holdForFullscreen)
        XCTAssertTrue(decide(failed) { $0.hiddenForFullscreen = true }.holdForFullscreen)
        XCTAssertFalse(decide(done).holdForFullscreen)
        XCTAssertFalse(decide(needsYou) { $0.hiddenForFullscreen = true }.holdForFullscreen)
    }

    func testTheReplayGivesGlowAndEarButNoSound() {
        XCTAssertEqual(decide(.fullscreenReplay(failed: false)), AttentionDecision(glow: .done, ear: .done))
        XCTAssertEqual(decide(.fullscreenReplay(failed: true)), AttentionDecision(glow: .failed, ear: .failed))
    }

    func testTheReplayWaitsOutFullscreenAndFocus() {
        XCTAssertEqual(decide(.fullscreenReplay(failed: false)) { $0.hiddenForFullscreen = true }, AttentionDecision())
        XCTAssertEqual(decide(.fullscreenReplay(failed: false)) { $0.focusHoldsFinishes = true }, AttentionDecision())
    }

    func testAHeldFinishReplaysOnceWhileTheSessionIsStillFinished() {
        let held = AttentionPolicy.holding([], adding: FullscreenHeldFinish(sessionKey: sessionA, failed: false, turnEndedAt: t1, heldAt: t1))
        let state: (ProviderSessionKey) -> HeldSessionState? = { _ in HeldSessionState(isFinished: true, turnEndedAt: self.t1) }
        XCTAssertEqual(AttentionPolicy.replays(held, now: t2, state: state), held)
    }

    func testNothingReplaysWhenTheSessionMovedOn() {
        let held = AttentionPolicy.holding([], adding: FullscreenHeldFinish(sessionKey: sessionA, failed: false, turnEndedAt: t1, heldAt: t1))
        let working: (ProviderSessionKey) -> HeldSessionState? = { _ in HeldSessionState(isFinished: false, turnEndedAt: self.t1) }
        let newerTurn: (ProviderSessionKey) -> HeldSessionState? = { _ in HeldSessionState(isFinished: true, turnEndedAt: self.t2) }
        XCTAssertTrue(AttentionPolicy.replays(held, now: t2, state: working).isEmpty)
        XCTAssertTrue(AttentionPolicy.replays(held, now: t2, state: newerTurn).isEmpty)
        XCTAssertTrue(AttentionPolicy.replays(held, now: t2, state: { _ in nil }).isEmpty)
    }

    func testOnlyTheLatestHeldFinishPerSessionIsKept() {
        var held = AttentionPolicy.holding([], adding: FullscreenHeldFinish(sessionKey: sessionA, failed: false, turnEndedAt: t1, heldAt: t1))
        held = AttentionPolicy.holding(held, adding: FullscreenHeldFinish(sessionKey: sessionB, failed: true, turnEndedAt: t1, heldAt: t1))
        held = AttentionPolicy.holding(held, adding: FullscreenHeldFinish(sessionKey: sessionA, failed: true, turnEndedAt: t2, heldAt: t2))
        XCTAssertEqual(held.count, 2)
        XCTAssertEqual(held.first { $0.sessionKey == sessionA }, FullscreenHeldFinish(sessionKey: sessionA, failed: true, turnEndedAt: t2, heldAt: t2))
        // The first turn is stale once the second is held, so only the second can replay.
        let state: (ProviderSessionKey) -> HeldSessionState? = { _ in HeldSessionState(isFinished: true, turnEndedAt: self.t2) }
        XCTAssertEqual(AttentionPolicy.replays(held, now: t2, state: state).map(\.sessionKey), [sessionA])
    }

    func testAHeldFinishOlderThanTenMinutesIsDropped() {
        let held = AttentionPolicy.holding([], adding: FullscreenHeldFinish(sessionKey: sessionA, failed: false, turnEndedAt: t1, heldAt: t1))
        let state: (ProviderSessionKey) -> HeldSessionState? = { _ in HeldSessionState(isFinished: true, turnEndedAt: self.t1) }
        XCTAssertEqual(AttentionPolicy.replays(held, now: t1.addingTimeInterval(599), state: state), held)
        XCTAssertTrue(AttentionPolicy.replays(held, now: t1.addingTimeInterval(601), state: state).isEmpty)
    }

    func testASessionStillWorkingOrWaitingDoesNotReplay() {
        let held = AttentionPolicy.holding([], adding: FullscreenHeldFinish(sessionKey: sessionA, failed: true, turnEndedAt: t1, heldAt: t1))
        let busy: (ProviderSessionKey) -> HeldSessionState? = { _ in HeldSessionState(isFinished: false, turnEndedAt: self.t1) }
        XCTAssertTrue(AttentionPolicy.replays(held, now: t2, state: busy).isEmpty)
    }
}
