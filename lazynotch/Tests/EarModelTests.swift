import XCTest
@testable import lazynotch

@MainActor
final class EarModelTests: XCTestCase {
    private func session(_ id: String, _ provider: AgentProvider = .claude, cwd: String = "/tmp/app", task: LazyNotchTask = .working) -> SessionData {
        let session = SessionData(sessionId: id, provider: provider, cwd: cwd)
        session.seed { $0.updateTask(task, now: Date()) }
        return session
    }

    private func settings(_ left: NotchSlotContent, _ right: NotchSlotContent, usage: Bool = true, last: AgentProvider = .claude) -> EarModel.Settings {
        EarModel.Settings(left: left, right: right, usageEnabled: usage, showNowPlaying: true, closedNotch: .init(), lastUsedProvider: last)
    }

    private func model(
        _ sessions: [SessionData], _ left: NotchSlotContent = .latest, _ right: NotchSlotContent = .ring,
        selection: EarModel.Selection? = nil, readout: EarReadout? = nil, expanded: Bool = false,
        setup: Bool = false, last: AgentProvider = .claude, label: ((SessionData) -> String)? = nil
    ) -> EarModel {
        EarModel.make(
            sessions: sessions, selection: selection, label: label ?? { $0.projectName }, readout: readout,
            settings: settings(left, right, last: last), isExpanded: expanded, isSetupShowing: setup
        )
    }

    private func readout(for session: SessionData) -> EarReadout {
        EarReadout(sessionId: session.id, name: "x", status: .done, now: Date())
    }

    // MARK: Slot lead

    func testProviderSlotsLeadWithTheirProviderAndWaitingBeatsLatest() {
        let claudeLatest = session("c1"), codex = session("x1", .codex), claudeWaiting = session("c2", task: .waiting)
        let sessions = [claudeLatest, codex, claudeWaiting]
        XCTAssertEqual(model(sessions, .claude, .nothing).left?.sessionId, claudeWaiting.id)
        // A pinned slot whose own agent is calm does not hide another provider's waiting agent: the left slot borrows it (D1).
        XCTAssertEqual(model(sessions, .codex, .nothing).left?.sessionId, claudeWaiting.id)
        XCTAssertEqual(model([claudeLatest, codex], .codex, .nothing).left?.sessionId, codex.id)
        // With no creature slot at all, the waiting agent borrows the left slot (D1).
        XCTAssertEqual(model(sessions, .devin, .nothing).left?.sessionId, claudeWaiting.id)
        XCTAssertEqual(model(sessions, .ring, .nothing).left?.sessionId, claudeWaiting.id)
        XCTAssertNil(model([claudeLatest, codex], .devin, .nothing).left)
    }

    func testLatestSlotSkipsTheOtherSlotsProvider() {
        let claude = session("c1"), codex = session("x1", .codex)
        let ears = model([codex, claude], .latest, .codex)
        XCTAssertEqual(ears.left?.sessionId, claude.id)
        XCTAssertEqual(ears.right?.sessionId, codex.id)
        // Both slots follow the same provider: the one with a sprite wins, the other has nothing to show.
        XCTAssertNil(model([claude], .latest, .claude).left)
    }

    func testReadoutPutsItsSessionInTheLatestSlot() {
        let first = session("c1"), named = session("x1", .codex)
        XCTAssertEqual(model([first, named]).left?.sessionId, first.id)
        XCTAssertEqual(model([first, named], readout: readout(for: named)).left?.sessionId, named.id)
        // A readout for the other slot's provider does not steal this slot.
        XCTAssertEqual(model([first, named], .latest, .codex, readout: readout(for: named)).left?.sessionId, first.id)
    }

    func testPinnedSelectionLeadsTheLatestSlotUntilSomethingElseMoves() {
        let busy = session("c1"), picked = session("x1", .codex, task: .idle)
        let pinned = EarModel.Selection(key: picked.sessionKey, at: Date().addingTimeInterval(60))
        XCTAssertEqual(model([busy, picked], selection: pinned).left?.sessionId, picked.id)
        let overridden = EarModel.Selection(key: picked.sessionKey, at: Date().addingTimeInterval(-60))
        XCTAssertEqual(model([busy, picked], selection: overridden).left?.sessionId, busy.id)
    }

    // MARK: Needs you, roll call

    func testCountAppearsFromTwoWaitingSessionsOnTheLeftFirst() {
        let a = session("c1", task: .waiting), b = session("x1", .codex, task: .waiting)
        XCTAssertNil(model([a], .latest, .codex).countSide)
        let both = model([a, b], .latest, .codex)
        XCTAssertEqual(both.needsYouCount, 2)
        XCTAssertEqual(both.countSide, .left)
        XCTAssertEqual(model([a, b], .ring, .latest).countSide, .right)
        XCTAssertEqual(model([a, b], .ring, .ring).countSide, .left)  // D1: the borrowed left creature carries it
        XCTAssertEqual(both.leakSide, .both)
        XCTAssertEqual(model([a, session("x2", .codex)], .claude, .codex).leakSide, .left)
    }

    func testRollCallHangsOffTheRightEarAndExcludesTheLead() {
        let lead = session("c1"), other = session("x1", .codex, task: .idle), waiting = session("x2", .codex, task: .waiting)
        let ears = model([lead, other, waiting], .ring, .claude)
        XCTAssertEqual(ears.rollCallSide, .right)
        XCTAssertEqual(ears.rollCallMoods, [PetMood.idle, .needsYou])
        XCTAssertEqual(ears.rollCallShown, 2)
        XCTAssertEqual(model([lead, other], .latest, .ring).rollCallSide, .left)
    }

    func testRollCallHidesWhileAReadoutShowsOrThePanelIsExpanded() {
        let lead = session("c1"), other = session("x1", .codex)
        XCTAssertEqual(model([lead, other], .ring, .claude, readout: readout(for: other)).rollCallShown, 0)
        XCTAssertEqual(model([lead, other], .ring, .claude, expanded: true).rollCallShown, 0)
        XCTAssertEqual(model([lead, other], .ring, .claude).rollCallShown, 1)
    }

    func testDuplicateNamesGetNumbers() {
        let one = session("c1", cwd: "/a/app"), two = session("c2", cwd: "/b/app"), solo = session("c3", cwd: "/c/zed")
        let numbered = model([one, two], .claude, .nothing, label: { $0 === one ? "app #1" : "app #2" })
        XCTAssertEqual(numbered.left?.label, "app #1")
        XCTAssertEqual(numbered.left?.labelNumber, 1)
        XCTAssertNil(model([solo], .claude, .nothing).left?.labelNumber)
    }

    func testSetupPlaceholderNeedsSetupAndNoSessions() {
        XCTAssertTrue(model([], setup: true).showsSetupPlaceholder)
        XCTAssertFalse(model([], setup: false).showsSetupPlaceholder)
        XCTAssertFalse(model([session("c1")], setup: true).showsSetupPlaceholder)
    }

    // MARK: Ring session

    func testRingFollowsTheSpriteThenTheEffectiveSessionThenLastUsed() {
        let claude = session("c1"), codex = session("x1", .codex)
        XCTAssertEqual(model([claude, codex], .codex, .ring).ringSessionId, codex.id)
        XCTAssertEqual(model([claude, codex], .codex, .ring).ringProvider, .codex)
        // No ear shows a creature: the selected session, else the first, stands in.
        let selected = EarModel.Selection(key: codex.sessionKey, at: nil)
        XCTAssertEqual(model([claude, codex], .ring, .ring, selection: selected).ringSessionId, codex.id)
        XCTAssertEqual(model([claude, codex], .ring, .ring).ringSessionId, claude.id)
        let empty = model([], last: .devin)
        XCTAssertNil(empty.ringSessionId)
        XCTAssertEqual(empty.ringProvider, .devin)
    }

    // MARK: Equality

    func testAnEventThatChangesNoEarValueBuildsAnEqualModel() {
        let a = session("c1"), b = session("x1", .codex, task: .idle)
        let before = model([a, b], .latest, .codex)
        a.seed { $0.updateTask(.working, now: Date()) }   // another working event: only lastActivity moves
        b.seed { $0.updateTask(.idle, now: Date()) }
        XCTAssertEqual(model([a, b], .latest, .codex), before)
        b.seed { $0.updateTask(.waiting, now: Date()) }
        XCTAssertNotEqual(model([a, b], .latest, .codex), before)
    }

    // MARK: Waiting agent with no creature slot (D1)

    func testAWaitingAgentBorrowsTheLeftSlotWhenNeitherSlotShowsACreature() {
        let working = session("a"), waiting = session("b", task: .waiting)
        let m = model([working, waiting], .ring, .agenda)
        XCTAssertEqual(m.left?.sessionId, waiting.id)
        XCTAssertTrue(m.leftIsTemporary)
        XCTAssertEqual(m.leakSide, .left)
    }

    func testTheBorrowedSlotClearsOnceTheRequestIsAnswered() {
        let answered = session("a", task: .working), other = session("b")
        let m = model([answered, other], .ring, .agenda)
        XCTAssertNil(m.left)
        XCTAssertFalse(m.leftIsTemporary)
    }

    func testAProviderPinnedCalmSlotStillBorrowsWhenAnotherProvidersAgentWaits() {
        let calmClaude = session("c1", task: .idle), waitingCodex = session("x1", .codex, task: .waiting)
        for (left, right) in [(NotchSlotContent.claude, NotchSlotContent.ring), (.ring, .claude), (.claude, .agenda)] {
            let m = model([calmClaude, waitingCodex], left, right)
            XCTAssertTrue(m.leftIsTemporary)
            XCTAssertEqual(m.left?.sessionId, waitingCodex.id)
        }
        // Two waiting: the borrowed creature carries the count.
        let more = session("x2", .codex, task: .waiting)
        let two = model([calmClaude, waitingCodex, more], .claude, .ring)
        XCTAssertEqual(two.countSide, .left)
        XCTAssertEqual(two.needsYouCount, 2)
    }

    func testNoBorrowingWhenAnEarAlreadyShowsTheWaitingCreature() {
        let calmClaude = session("c1", task: .idle), waitingCodex = session("x1", .codex, task: .waiting)
        XCTAssertFalse(model([calmClaude, waitingCodex], .claude, .codex).leftIsTemporary)
        XCTAssertFalse(model([calmClaude, waitingCodex], .codex, .claude).leftIsTemporary)
        XCTAssertFalse(model([calmClaude, waitingCodex], .ring, .codex).leftIsTemporary)
    }

    func testNoBorrowingWhenASlotAlreadyShowsACreature() {
        let waiting = session("b", task: .waiting)
        XCTAssertFalse(model([waiting], .latest, .ring).leftIsTemporary)
        XCTAssertFalse(model([waiting], .ring, .latest).leftIsTemporary)
    }

    // MARK: Readout queue (D2)

    func testTheReadoutQueueRanksNeedsYouOverFailedOverDone() {
        let now = Date()
        var queue = EarQueue()
        for (id, status) in [("d", EarReadout.Status.done), ("f", .failed), ("n", .needsYou)] {
            queue = queue.offering(EarReadout(sessionId: id, name: id, status: status, now: now), holdFinishes: false, now: now)
        }
        XCTAssertEqual(queue.current?.sessionId, "n")
        XCTAssertEqual(queue.resolvingNeedsYou(sessionId: "n", now: now).current?.sessionId, "f")
    }

    // MARK: Ring model

    private func window(_ percent: Double) -> UsageWindow {
        UsageWindow(source: .claude, title: "Session", isWeekly: false, period: QuotaPeriod(utilization: percent, resetsAt: nil), isStale: false)
    }

    private func ring(_ left: NotchSlotContent, _ right: NotchSlotContent, window: UsageWindow? = nil, fallback: NotchContentView.CollapsedRingContent? = nil, readout: Bool = false, stale: Bool = false, status: EarReadout.Status? = nil, showsEars: Bool = true) -> EarRingModel {
        EarRingModel.make(left: left, right: right, window: window, fallback: fallback, providerIsStale: stale, readoutShowsText: readout, readoutStatus: status, showsEars: showsEars)
    }

    func testPercentShowsOnlyForRingOrAgendaSlotsAndAReadoutHidesIt() {
        XCTAssertEqual(ring(.latest, .ring, window: window(42)).percent, 42)
        XCTAssertEqual(ring(.agenda, .latest, window: window(42)).percent, 42)
        XCTAssertNil(ring(.latest, .line, window: window(42)).percent)
        XCTAssertNil(ring(.latest, .ring, window: window(42), readout: true).percent)
        XCTAssertEqual(ring(.latest, .ring, window: window(250)).percent, 100)
        XCTAssertNil(ring(.latest, .ring, fallback: .unlimited).percent)
    }

    /// The compact idle notch draws no ears; a reserved percentage would widen the band into an empty black stub.
    func testCompactIdleReservesNoPercentage() {
        XCTAssertNil(ring(.latest, .ring, window: window(42), showsEars: false).percent)
        XCTAssertEqual(ring(.latest, .ring, window: window(42)).percent, 42)
    }

    func testRingVisibilityAndStaleness() {
        XCTAssertTrue(ring(.latest, .ring, window: window(10)).isVisible)
        XCTAssertTrue(ring(.latest, .line, window: window(10)).isVisible)
        XCTAssertFalse(ring(.latest, .agenda, window: window(10)).isVisible)
        XCTAssertFalse(ring(.latest, .ring).isVisible)
        XCTAssertTrue(ring(.latest, .ring, fallback: .percentage(5), stale: true).isStale)
        XCTAssertFalse(ring(.latest, .ring, window: window(10), stale: true).isStale)
    }

    func testRingDimsOnlyBesideADoneOrFailedReadout() {
        XCTAssertTrue(ring(.latest, .ring, window: window(92), readout: true, status: .done).isDimmed)
        XCTAssertTrue(ring(.latest, .ring, window: window(92), readout: true, status: .failed).isDimmed)
        XCTAssertFalse(ring(.latest, .ring, window: window(92), status: .needsYou).isDimmed)
        XCTAssertFalse(ring(.latest, .ring, window: window(92)).isDimmed)
        XCTAssertEqual(EarRingModel.dimmedOpacity, 0.4)
    }

    // MARK: Finished but not yet seen

    func testSortOrderPutsUnseenBeforeWorkingBeforeIdle() {
        let idle = session("i", task: .idle), working = session("w", task: .working)
        working.seed { $0.updateProcessingState(isProcessing: true, now: Date()) }
        let unseen = session("u", task: .idle)
        unseen.seed { $0.unseen = .finished }
        XCTAssertEqual(SessionStore.sorted([idle, working, unseen]).map(\.rawSessionId), ["u", "w", "i"])
    }

    func testFlockOrderIsNeedsYouThenUnseenThenTheRest() {
        func member(_ id: String, _ mood: PetMood, unseen: UnseenFinish? = nil) -> FlockMember {
            FlockMember(id: id, title: id, mood: mood, startedAt: nil, unseen: unseen)
        }
        let ordered = ExpandedPanelView.ordered([member("i", .idle), member("w", .working), member("u", .idle, unseen: .finished), member("n", .needsYou)])
        XCTAssertEqual(ordered.map(\.id), ["n", "u", "i", "w"])
    }

    func testUnseenMarkReachesTheLeadAndTheRollCall() {
        let lead = session("c1", task: .idle), other = session("x1", .codex, task: .idle)
        other.seed { $0.unseen = .failed }
        let ears = model([lead, other], .latest, .ring)
        XCTAssertNil(ears.left?.unseen)
        XCTAssertEqual(ears.rollCallUnseen, [.failed])
        XCTAssertEqual(model([other, lead], .latest, .ring).left?.unseen, .failed)
    }

    func testRollCallOrderingCarriesTheMarkIndex() {
        XCTAssertEqual(RollCallDots.orderedIndices([.idle, .working, .needsYou]), [2, 0, 1])
    }
}
