import XCTest
@testable import lazynotch

final class PanelRouteTests: XCTestCase {
    private func nav(_ build: (inout PanelNavigation) -> Void = { _ in }) -> PanelNavigation {
        var n = PanelNavigation()
        build(&n)
        return n
    }

    private var onSession: PanelNavigation { nav { $0.showSession() } }
    private var onAux: PanelNavigation { nav { $0.openAux(.planner) } }
    private var onHookless: PanelNavigation { nav { $0.showHookless("h1") } }
    private let ring = PanelRoute.UsageRequest(provider: .codex, claudeAccountId: "acct", tab: .antigravity)

    // MARK: collapse

    func testCollapseKeepsTheTopTab() {
        var n = onAux
        n.collapse()
        XCTAssertEqual(n.route, .aux(.planner))
    }

    func testCollapseFromEveryOtherStateIsFleetAndForgetsProvider() {
        let states: [PanelNavigation] = [
            nav(), onSession, onHookless,
            nav { $0.openUsage(ring) },
            nav { $0.openSettings(keepingSession: true); $0.setSettingsPath([.general]) },
        ]
        for var state in states {
            state.collapse()
            XCTAssertEqual(state, PanelNavigation())
        }
    }

    // MARK: back

    func testBackReturnsTrueOnlyWhenLeavingSession() {
        var n = onSession
        XCTAssertTrue(n.back())
        XCTAssertEqual(n.route, .fleet)

        for var other in [nav(), onAux, onHookless, nav { $0.openUsage(ring) }, nav { $0.openSettings(keepingSession: true) }] {
            XCTAssertFalse(other.back())
        }
    }

    func testBackOnFleetAndAuxChangesNothing() {
        var fleet = nav()
        fleet.back()
        XCTAssertEqual(fleet, PanelNavigation())
        var aux = onAux
        aux.back()
        XCTAssertEqual(aux.route, .aux(.planner))
    }

    func testBackFromHooklessGoesToFleet() {
        var n = onHookless
        n.back()
        XCTAssertEqual(n.route, .fleet)
    }

    func testBackFromSettingsPopsThenReturnsToBase() {
        var n = onSession
        n.openSettings(keepingSession: true)
        n.setSettingsPath([.extensions, .appearance, .themes])
        n.back(); XCTAssertEqual(n.route.settingsPath, [.extensions, .appearance])
        n.back(); n.back()
        XCTAssertEqual(n.route.settingsPath, [])
        XCTAssertTrue(n.route.isSettings)
        n.back()
        XCTAssertEqual(n.route, .session)
    }

    // MARK: open

    func testOpenAuxFromAnywhereShowsAux() {
        for var n in [nav(), onSession, onHookless, nav { $0.openUsage(ring) }, nav { $0.openSettings(keepingSession: true) }, onAux] {
            n.openAux(.ask)
            XCTAssertEqual(n.route, .aux(.ask))
        }
    }

    func testSelectTab() {
        var n = nav()
        XCTAssertFalse(n.selectTab(nil))
        XCTAssertTrue(n.selectTab(.media)); XCTAssertEqual(n.route, .aux(.media))
        XCTAssertFalse(n.selectTab(.media))
        XCTAssertTrue(n.selectTab(.clips)); XCTAssertEqual(n.route, .aux(.clips))
        XCTAssertTrue(n.selectTab(nil)); XCTAssertEqual(n.route, .fleet)

        var s = onSession
        XCTAssertFalse(s.selectTab(nil))
        XCTAssertEqual(s.route, .session)
        XCTAssertTrue(s.selectTab(.ask))
        XCTAssertEqual(s.route, .aux(.ask))
        XCTAssertFalse(s.route.showsSessionActivity)

        var h = onHookless
        XCTAssertTrue(h.selectTab(.planner))
        XCTAssertEqual(h.route, .aux(.planner))
    }

    func testShowSessionFromEveryState() {
        for var n in [nav(), onSession, onAux, onHookless, nav { $0.openUsage(ring) }] {
            n.showSession()
            XCTAssertEqual(n.route, .session)
        }
    }

    func testShowSessionKeepsSettingsOnTopOfTheSession() {
        var n = nav { $0.openSettings(keepingSession: true); $0.setSettingsPath([.alerts]) }
        n.showSession()
        XCTAssertEqual(n.route, .settings([.alerts], over: .session))
        n.back(); n.back()
        XCTAssertEqual(n.route, .session)
    }

    func testLeaveAuxAndUsage() {
        var aux = onAux; aux.leaveAuxAndUsage(); XCTAssertEqual(aux.route, .fleet)
        var usage = onSession; usage.openUsage(ring); usage.leaveAuxAndUsage(); XCTAssertEqual(usage.route, .session)
        for var n in [nav(), onSession, onHookless, nav { $0.openSettings(keepingSession: true) }] {
            let before = n.route
            n.leaveAuxAndUsage()
            XCTAssertEqual(n.route, before)
        }
    }

    func testShowHooklessThenMoveSelectionGoesToSession() {
        var n = onHookless
        XCTAssertTrue(n.route.canMoveSelection)
        n.showSession()
        XCTAssertEqual(n.route, .session)
    }

    func testOpenSettingsKeepingSession() {
        var fromSession = onSession; fromSession.openSettings(keepingSession: true)
        XCTAssertEqual(fromSession.route, .settings([], over: .session))
        var fromFleet = nav(); fromFleet.openSettings(keepingSession: true)
        XCTAssertEqual(fromFleet.route, .settings([], over: .fleet))
        for var n in [onAux, onHookless] {
            n.openSettings(keepingSession: true)
            XCTAssertEqual(n.route, .settings([], over: .fleet))
        }
        var fromUsage = onSession; fromUsage.openUsage(ring); fromUsage.openSettings(keepingSession: true)
        XCTAssertEqual(fromUsage.route, .settings([], over: .session))
        var inSettings = onSession; inSettings.openSettings(keepingSession: true); inSettings.setSettingsPath([.privacy])
        inSettings.openSettings(keepingSession: true)
        XCTAssertEqual(inSettings.route, .settings([.privacy], over: .session))
    }

    func testOpenSettingsDroppingSessionAlwaysLandsOnFleetBase() {
        for var n in [nav(), onSession, onAux, onHookless, nav { $0.openUsage(ring) }, nav { $0.openSettings(keepingSession: true); $0.setSettingsPath([.themes]) }] {
            n.openSettings(keepingSession: false)
            XCTAssertEqual(n.route, .settings([], over: .fleet))
        }
    }

    func testSetSettingsPathIgnoredOutsideSettings() {
        var n = onSession
        n.setSettingsPath([.general])
        XCTAssertEqual(n.route, .session)
    }

    func testOpenUsageKeepsTheLayerUnderneath() {
        var fromFleet = nav(); fromFleet.openUsage(ring)
        XCTAssertEqual(fromFleet.route, .usage(ring, over: .fleet))
        var fromSession = onSession; fromSession.openUsage(ring)
        XCTAssertEqual(fromSession.route, .usage(ring, over: .session))
        var fromHookless = onHookless; fromHookless.openUsage(ring)
        XCTAssertEqual(fromHookless.route, .usage(ring, over: .fleet))
        var fromSettings = onSession; fromSettings.openSettings(keepingSession: true); fromSettings.openUsage(ring)
        XCTAssertEqual(fromSettings.route, .usage(ring, over: .session))
    }

    func testDropOverlay() {
        var aux = onAux; aux.dropOverlay(); XCTAssertEqual(aux.route, .fleet)
        var usage = onSession; usage.openUsage(ring); usage.dropOverlay(); XCTAssertEqual(usage.route, .session)
        var settings = onSession; settings.openSettings(keepingSession: true); settings.dropOverlay(); XCTAssertEqual(settings.route, .session)
        // The feed and the hookless detail stay (today's quirk).
        for var n in [onSession, onHookless, nav()] {
            let before = n.route
            n.dropOverlay()
            XCTAssertEqual(n.route, before)
        }
    }

    func testSessionsBelowTwo() {
        var session = onSession; session.sessionsBelowTwo(); XCTAssertEqual(session.route, .fleet)
        var usage = onSession; usage.openUsage(ring); usage.sessionsBelowTwo()
        XCTAssertEqual(usage.route, .usage(ring, over: .fleet))
        for var n in [nav(), onAux, onHookless] {
            let before = n.route
            n.sessionsBelowTwo()
            XCTAssertEqual(n.route, before)
        }
    }

    func testHooklessGone() {
        var n = onHookless; n.hooklessGone(); XCTAssertEqual(n.route, .fleet)
        var s = onSession; s.hooklessGone(); XCTAssertEqual(s.route, .session)
    }

    // MARK: named sequences

    func testGearFromSessionThenBackReturnsToSession() {
        var n = onSession
        n.openSettings(keepingSession: true)
        n.back()
        XCTAssertEqual(n.route, .session)
    }

    func testCmdCommaThenBackLandsOnThePicker() {
        var n = onSession
        n.openSettings(keepingSession: false)
        n.back()
        XCTAssertEqual(n.route, .fleet)
    }

    func testEscOnSettingsRootCollapsesAndOnSubScreenPops() {
        var n = onSession
        n.openSettings(keepingSession: true)
        XCTAssertFalse(n.route.escapeStepsBack())
        n.setSettingsPath([.appearance])
        XCTAssertTrue(n.route.escapeStepsBack())
        n.back()
        XCTAssertFalse(n.route.escapeStepsBack())
        XCTAssertTrue(nav { $0.openUsage(ring) }.route.escapeStepsBack())
        XCTAssertFalse(onSession.route.escapeStepsBack())
    }

    func testFooterUsageFromSessionThenBackReturnsToTheFeed() {
        var n = onSession
        n.openUsage(PanelRoute.UsageRequest())
        XCTAssertTrue(n.route.isUsage)
        n.back()
        XCTAssertEqual(n.route, .session)
        XCTAssertEqual(n.route.showsSessionActivity, true)
    }

    func testSessionCountDroppingUnderSettingsKeepsSettingsAndReturnsToPicker() {
        var n = onSession
        n.openSettings(keepingSession: true)
        n.sessionsBelowTwo()
        XCTAssertEqual(n.route, .settings([], over: .fleet))
        n.back()
        XCTAssertEqual(n.route, .fleet)
    }

    func testFooterUsageFollowsTheSessionNotTheRingsOldProvider() {
        for leave in [{ (n: inout PanelNavigation) in n.openSettings(keepingSession: true); n.back() },   // gear
                      { (n: inout PanelNavigation) in n.openAux(.ask) }] {                                // tab
            var n = nav { $0.openUsage(ring) }
            XCTAssertEqual(n.route.usageRequest?.provider, .codex)
            leave(&n)
            n.showSession()   // pick a session of another provider
            n.openUsage(PanelRoute.UsageRequest())       // footer: no provider, so the context session decides
            XCTAssertNil(n.route.usageRequest?.provider)
        }
    }

    // MARK: jumpToPage (Control-1...5)

    func testJumpToPageLeavesSettingsAndUsage() {
        var settings = nav { $0.openSettings(keepingSession: true); $0.setSettingsPath([.general]) }
        XCTAssertTrue(settings.jumpToPage(.planner))
        XCTAssertEqual(settings.route, .aux(.planner))

        var usage = nav { $0.openUsage(ring) }
        XCTAssertTrue(usage.jumpToPage(.media))
        XCTAssertEqual(usage.route, .aux(.media))
    }

    func testJumpToFleetFromSettingsOrUsageReturnsToTheLayerUnderIt() {
        var settings = nav { $0.showSession(); $0.openSettings(keepingSession: true) }
        XCTAssertTrue(settings.jumpToPage(nil))
        XCTAssertEqual(settings.route, .session)

        var usage = nav { $0.openUsage(ring) }
        XCTAssertTrue(usage.jumpToPage(nil))
        XCTAssertEqual(usage.route, .fleet)
    }

    func testJumpToPageOnAnOrdinaryPageActsLikeATabClick() {
        var n = onAux
        XCTAssertFalse(n.jumpToPage(.planner))
        XCTAssertTrue(n.jumpToPage(.media))
        XCTAssertEqual(n.route, .aux(.media))
        XCTAssertTrue(n.jumpToPage(nil))
        XCTAssertEqual(n.route, .fleet)
    }

    // MARK: derived values

    func testBackButtonDerivation() {
        XCTAssertFalse(PanelRoute.fleet.showsBackButton(sessionCount: 3))
        XCTAssertFalse(PanelRoute.aux(.ask).showsBackButton(sessionCount: 3))
        XCTAssertFalse(PanelRoute.session.showsBackButton(sessionCount: 1))
        XCTAssertTrue(PanelRoute.session.showsBackButton(sessionCount: 2))
        XCTAssertTrue(PanelRoute.hookless(memberId: "h").showsBackButton(sessionCount: 0))
        XCTAssertTrue(PanelRoute.usage(.init(), over: .fleet).showsBackButton(sessionCount: 0))
        XCTAssertTrue(PanelRoute.settings([], over: .fleet).showsBackButton(sessionCount: 0))
    }

    func testPageTabsHideOnlyOnUsage() {
        XCTAssertFalse(PanelRoute.usage(.init(), over: .fleet).showsPageTabs)
        for route in [PanelRoute.fleet, .session, .aux(.clips), .hookless(memberId: "h"), .settings([], over: .fleet)] {
            XCTAssertTrue(route.showsPageTabs)
        }
    }
}

final class PanelDecisionsTests: XCTestCase {
    func testDigitKeysDoNotAnswerPermissionRequests() {
        XCTAssertFalse(QuestionPromptView.answersNumberKeys(isPermissionRequest: true))
    }

    func testDigitKeysStillAnswerMultiOptionQuestions() {
        XCTAssertTrue(QuestionPromptView.answersNumberKeys(isPermissionRequest: false))
    }

    func testClickingAnAgentWithAPendingRequestDoesNotRaiseItsTerminal() {
        var raised: [String] = []
        ExpandedPanelView.raiseTerminalUnlessAnswering(Self.session("a", pending: true)) { raised.append($0.rawSessionId) }
        XCTAssertTrue(raised.isEmpty)
        ExpandedPanelView.raiseTerminalUnlessAnswering(Self.session("b")) { raised.append($0.rawSessionId) }
        XCTAssertEqual(raised, ["b"])
    }

    func testAWaitingCodexAgentStillRaisesItsTerminal() {
        var raised: [String] = []
        let codex = Self.session("x", pending: true, provider: .codex, answerable: false)
        ExpandedPanelView.raiseTerminalUnlessAnswering(codex) { raised.append($0.rawSessionId) }
        XCTAssertEqual(raised, ["x"])
    }

    func testCommandReturnOnTheListOpensTheLeadsCard() {
        let calm = Self.session("a"), waiting = Self.session("c", pending: true)
        var selected: [String] = []
        XCTAssertTrue(ExpandedPanelView.openLeadCard(sessions: [calm, waiting], pickerShowing: true, route: .fleet) { selected.append($0) })
        XCTAssertEqual(selected, [waiting.id])
        // Not on the list (a card or the session page is up), not on another route, and nobody waiting: nothing opens.
        XCTAssertFalse(ExpandedPanelView.openLeadCard(sessions: [calm, waiting], pickerShowing: false, route: .fleet) { selected.append($0) })
        XCTAssertFalse(ExpandedPanelView.openLeadCard(sessions: [calm, waiting], pickerShowing: true, route: .session) { selected.append($0) })
        XCTAssertFalse(ExpandedPanelView.openLeadCard(sessions: [calm], pickerShowing: true, route: .fleet) { selected.append($0) })
        XCTAssertEqual(selected.count, 1)
    }

    func testCommandReturnOnAWaitingCodexLeadStillRaisesItsTerminal() {
        let codex = Self.session("x", pending: true, provider: .codex, answerable: false)
        var raised: [String] = []
        ExpandedPanelView.openLeadCard(sessions: [codex], pickerShowing: true, route: .fleet) { _ in
            ExpandedPanelView.raiseTerminalUnlessAnswering(codex) { raised.append($0.rawSessionId) }
        }
        XCTAssertEqual(raised, ["x"])
    }

    static func session(_ id: String, pending: Bool = false, provider: AgentProvider = .claude, answerable: Bool = true) -> SessionData {
        let s = SessionData(sessionId: id, provider: provider, cwd: "/tmp/\(id)")
        if pending {
            s.seed {
                $0.updateTask(.waiting, now: Date())
                $0.setPendingQuestions(
                    [PendingQuestion(question: "Run it?", header: nil, options: [("Yes", nil)])],
                    responseContext: answerable
                        ? PendingQuestionResponseContext(requestId: "r-\(id)", hookEventName: "PermissionRequest", toolInput: nil, permissionSuggestions: nil, kind: .permissionRequest)
                        : nil,
                    now: Date()
                )
            }
        }
        return s
    }

    func testLeadRowIsReturnedOnlyWhenItIsWaiting() {
        let calm = [Self.session("a"), Self.session("b")]
        XCTAssertNil(ExpandedPanelView.leadSessionNeedingYou(calm))
        let waiting = Self.session("c", pending: true)
        XCTAssertEqual(ExpandedPanelView.leadSessionNeedingYou(calm + [waiting])?.rawSessionId, "c")
    }

    func testMusicLineShowsOnOverviewOnly() {
        XCTAssertTrue(PanelRoute.fleet.showsMusicStrip(sessionCount: 3))
        XCTAssertTrue(PanelRoute.fleet.showsMusicStrip(sessionCount: 0))
        XCTAssertFalse(PanelRoute.fleet.showsMusicStrip(sessionCount: 1))  // a lone session's detail shows on .fleet
        XCTAssertFalse(PanelRoute.session.showsMusicStrip(sessionCount: 3))
        XCTAssertFalse(PanelRoute.hookless(memberId: "h").showsMusicStrip(sessionCount: 3))
    }

    /// With the menu beside the page, each page of the menu is a first page.
    func testThePagesOfTheMenuAreNoStepDownWhenItStandsBesideThem() {
        var n = PanelNavigation()
        n.openSettings(keepingSession: false)
        n.setSettingsPath([.appearance])
        XCTAssertFalse(n.route.escapeStepsBack(menuBeside: true))
        XCTAssertTrue(n.route.escapeStepsBack())
        n.setSettingsPath([.appearance, .themes])
        XCTAssertTrue(n.route.escapeStepsBack(menuBeside: true))
        n.back(menuBeside: true)
        XCTAssertEqual(n.route.settingsPath, [.appearance])
        n.back(menuBeside: true)
        XCTAssertEqual(n.route, .fleet)
    }
}
