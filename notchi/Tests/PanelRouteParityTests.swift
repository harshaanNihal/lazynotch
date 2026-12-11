import XCTest
@testable import notchi

// Throwaway (rework D, step 1): deleted in step 2 together with the code it mirrors.
// `LegacyPanelFlags` is transcribed from the CURRENT write sites in NotchContentView.swift, ExpandedPanelView.swift and
// PanelSettingsView.swift (the nine navigation flags), not from PanelRoute, so the two transcriptions check each other.

/// Today's navigation flags plus the `onChange` cascades, applied in the order SwiftUI would run them.
private struct LegacyPanelFlags {
    typealias Tab = UsageDetailView.UsageTab

    var showingSettings = false              // showingPanelSettings
    var settingsPath: [SettingsScreen] = []
    var showingUsage = false                 // showingUsageDetail
    var usageProvider: AgentProvider?        // usageDetailProvider
    var usageAccount: String?                // usageDetailClaudeAccountId
    var usageTab: Tab?                       // usageDetailTab
    var showingSessionActivity = false
    var auxPage: AuxPage?
    var hookless: String?                    // selectedHooklessMemberId

    // Environment the views read.
    var expanded = false
    var sessionCount = 0
    var hooklessTargets: Set<String> = []

    // Last values the onChange modifiers saw.
    private var seenSettings = false, seenUsage = false, seenActivity = false, seenCount = 0
    private var seenAux: AuxPage?

    /// Set by goBack's last branch: the caller must clear the store selection.
    var clearedSelection = false
    /// Set by selectPage when the page changed (haptic).
    var tabChanged = false

    init(sessionCount: Int) {
        self.sessionCount = sessionCount
        seenCount = sessionCount
    }

    // MARK: writes (NotchContentView 626-688, 690-704, 916-1015, 1108-1131)

    mutating func collapse() {
        expanded = false
        showingSettings = false
        settingsPath = []
        showingSessionActivity = false
        showingUsage = false
        auxPage = nil
        usageProvider = nil
        hookless = nil
        settle()
    }

    mutating func expand() { expanded = true }

    mutating func goBack() {
        clearedSelection = false
        if showingSettings {
            switch SettingsScreen.backAction(for: settingsPath) {
            case .popScreen: settingsPath.removeLast()
            case .exitSettings: showingSettings = false
            }
        } else if showingUsage {
            showingUsage = false
            usageProvider = nil
        } else if hookless != nil {
            hookless = nil
        } else if showingSessionActivity {
            showingSessionActivity = false
            clearedSelection = true
        }
        settle()
    }

    mutating func esc() {
        clearedSelection = false
        if (showingSettings && !settingsPath.isEmpty) || showingUsage { goBack() } else { collapse() }
    }

    mutating func showAskPage(page: AuxPage) {
        showingSettings = false
        showingUsage = false
        usageProvider = nil
        showingSessionActivity = false
        auxPage = .ask
        auxPage = page
        settle()
    }

    mutating func cmdComma() {
        auxPage = nil
        showingUsage = false
        showingSessionActivity = false
        settingsPath = []
        showingSettings = true
        settle()
    }

    mutating func openPageDefault() {
        auxPage = nil
        showingUsage = false
        showingSettings = false
        settle()
    }

    mutating func openSession() {
        auxPage = nil
        showingUsage = false
        usageProvider = nil
        if sessionCount >= 2 { showingSessionActivity = true }
        settle()
    }

    mutating func showInFleet() {
        auxPage = nil
        showingUsage = false
        usageProvider = nil
        showingSessionActivity = true
        settle()
    }

    mutating func moveSelection() {
        auxPage = nil
        showingUsage = false
        usageProvider = nil
        showingSessionActivity = true
        settle()
    }

    mutating func gear() {
        settingsPath = []
        auxPage = nil
        showingSettings = true
        settle()
    }

    mutating func sprite() {
        showingSessionActivity = true
        expanded = true
        settle()
    }

    mutating func ring(provider: AgentProvider?, account: String?, tab: Tab?) {
        usageTab = tab
        usageProvider = provider
        usageAccount = account
        showingUsage = true
        expanded = true
        settle()
    }

    // MARK: writes (ExpandedPanelView 382, 506-543, 556-561, 626; PanelSettingsView 234)

    mutating func footer() {
        showingUsage = true
        settle()
    }

    mutating func stripSession() {
        hookless = nil
        auxPage = nil
        showingUsage = false
        showingSessionActivity = true
        settle()
    }

    mutating func stripHookless(_ id: String) {
        auxPage = nil
        showingUsage = false
        showingSessionActivity = false
        hookless = id
        settle()
    }

    mutating func stripOther() {
        hookless = nil
        settle()
    }

    mutating func selectPage(_ page: AuxPage?) {
        tabChanged = false
        guard page != auxPage else { return }
        tabChanged = true
        if page != nil { showingSessionActivity = false }
        auxPage = page
        settle()
    }

    mutating func pickerRow() {
        showingSessionActivity = true
        settle()
    }

    mutating func emptyStateSettings() {
        showingSettings = true
        settle()
    }

    mutating func pushSettings(_ screen: SettingsScreen) {
        settingsPath.append(screen)
        settle()
    }

    // MARK: free events

    mutating func setCount(_ n: Int) {
        sessionCount = n
        settle()
    }

    mutating func addTarget(_ id: String) { hooklessTargets.insert(id) }

    mutating func removeTarget(_ id: String) {
        hooklessTargets.remove(id)
        settle()
    }

    // MARK: cascades (NotchContentView 706-716; ExpandedPanelView 416-446)

    private mutating func settle() {
        for _ in 0..<10 {
            let curUsage = showingUsage, curSettings = showingSettings, curActivity = showingSessionActivity
            let curAux = auxPage, curCount = sessionCount
            let usageChanged = curUsage != seenUsage, settingsChanged = curSettings != seenSettings
            let activityChanged = curActivity != seenActivity, auxChanged = curAux != seenAux
            let countChanged = curCount != seenCount
            seenUsage = curUsage; seenSettings = curSettings; seenActivity = curActivity
            seenAux = curAux; seenCount = curCount

            if usageChanged && !curUsage { usageAccount = nil; usageTab = nil }              // E8
            if countChanged && curCount < 2 { showingSessionActivity = false }               // E9
            if settingsChanged {                                                             // E15
                if !curSettings { settingsPath = [] } else {
                    showingUsage = false
                    auxPage = nil
                    hookless = nil
                }
            }
            if auxChanged && curAux != nil { hookless = nil }                                // E16
            if usageChanged && curUsage { hookless = nil }
            if activityChanged && curActivity { hookless = nil }
            if let id = hookless, !hooklessTargets.contains(id) { hookless = nil }           // E17

            let stable = showingUsage == seenUsage && showingSettings == seenSettings
                && showingSessionActivity == seenActivity && auxPage == seenAux && sessionCount == seenCount
            if stable { return }
        }
        XCTFail("legacy cascades did not settle")
    }

    // MARK: what the views derive (ExpandedPanelView 135, 165, 239-405, 495; NotchContentView 381, 626)

    struct Derived: Equatable {
        var page: String
        var showsBackButton: Bool
        var showsGear: Bool
        var showsTabs: Bool
        var pickerKey: Bool
        var stripSelection: String?
        var escSteps: Bool
        var canMove: Bool
        var showsSessionActivity: Bool
        var usage: [String]?
        var stickyProvider: AgentProvider?
        var settingsPath: [SettingsScreen]
    }

    var derived: Derived {
        let picker = sessionCount >= 2 && !showingSessionActivity
        let page: String
        if showingSettings { page = "settings" }
        else if let auxPage { page = "aux:\(auxPage)" }
        else if showingUsage { page = "usage" }
        else if let hookless { page = "hookless:\(hookless)" }
        else if picker { page = "picker" }
        else { page = "feed" }
        return Derived(
            page: page,
            showsBackButton: showingSettings || showingUsage || hookless != nil || (sessionCount >= 2 && showingSessionActivity),
            showsGear: !showingSettings,
            showsTabs: auxPage != nil || !showingUsage,
            pickerKey: picker,
            stripSelection: hookless ?? (showingSessionActivity ? "session" : nil),
            escSteps: (showingSettings && !settingsPath.isEmpty) || showingUsage,
            canMove: !showingSettings && auxPage == nil && !showingUsage,
            showsSessionActivity: showingSessionActivity,
            usage: showingUsage ? ["\(String(describing: usageProvider))", "\(String(describing: usageAccount))", "\(String(describing: usageTab))"] : nil,
            stickyProvider: usageProvider,
            settingsPath: settingsPath
        )
    }
}

private extension PanelNavigation {
    func derived(sessionCount: Int) -> LegacyPanelFlags.Derived {
        let picker = sessionCount >= 2 && !route.showsSessionActivity
        let page: String
        if route.isSettings { page = "settings" }
        else if let aux = route.auxPage { page = "aux:\(aux)" }
        else if route.isUsage { page = "usage" }
        else if let id = route.hooklessMemberId { page = "hookless:\(id)" }
        else if picker { page = "picker" }
        else { page = "feed" }
        return LegacyPanelFlags.Derived(
            page: page,
            showsBackButton: route.showsBackButton(sessionCount: sessionCount),
            showsGear: !route.isSettings,
            showsTabs: route.showsPageTabs,
            pickerKey: picker,
            stripSelection: route.hooklessMemberId ?? (route.showsSessionActivity ? "session" : nil),
            escSteps: route.escapeStepsBack,
            canMove: route.canMoveSelection,
            showsSessionActivity: route.showsSessionActivity,
            usage: route.usageRequest.map {
                ["\(String(describing: $0.provider))", "\(String(describing: $0.claudeAccountId))", "\(String(describing: $0.tab))"]
            },
            stickyProvider: stickyUsageProvider,
            settingsPath: route.settingsPath
        )
    }
}

private struct SplitMix64: RandomNumberGenerator {
    var state: UInt64
    mutating func next() -> UInt64 {
        state &+= 0x9E3779B97F4A7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58476D1CE4E5B9
        z = (z ^ (z >> 27)) &* 0x94D049BB133111EB
        return z ^ (z >> 31)
    }
}

private enum Action: CustomStringConvertible {
    case expand, close, esc, cmdComma, cmdBracket, backButton
    case openAux(AuxPage), openPageDefault, openSession, showInFleet, moveSelection
    case gear, sprite, ring(AgentProvider?, String?, UsageDetailView.UsageTab?), footer
    case stripSession, stripHookless(String), stripOther, tab(AuxPage?), pickerRow, emptyStateSettings
    case push(SettingsScreen), setCount(Int), addTarget(String), removeTarget(String)
    var description: String { "\(self)" }
}

final class PanelRouteParityTests: XCTestCase {
    private static let targetIds = ["h1", "h2"]
    private static let screens: [SettingsScreen] = [.general, .sections, .appearance, .themes, .claudeAccount(id: "a")]

    /// Only the actions the real UI offers in this state (plan 1.3 / step 1).
    private func legalActions(_ f: LegacyPanelFlags, using rng: inout SplitMix64) -> [Action] {
        var a: [Action] = [.setCount(Int.random(in: 0...3, using: &rng)), .addTarget(Self.targetIds.randomElement(using: &rng)!)]
        if let id = f.hooklessTargets.randomElement(using: &rng) { a.append(.removeTarget(id)) }
        a += [.openSession, .showInFleet]
        let providers: [AgentProvider?] = [nil, .claude, .codex, .devin]
        let tabs: [UsageDetailView.UsageTab?] = [nil, .antigravity, .all, .provider(.codex)]
        if !f.expanded {
            a.append(.expand)
            if f.sessionCount > 0 { a.append(.sprite) }
            a.append(.ring(providers.randomElement(using: &rng)!, [nil, "a1", "a2"].randomElement(using: &rng)!, tabs.randomElement(using: &rng)!))
            return a
        }
        let pages: [AuxPage] = [.planner, .clips, .media, .ask]
        let onFleetLayer = !f.showingSettings && f.auxPage == nil && !f.showingUsage
        let picker = f.sessionCount >= 2 && !f.showingSessionActivity
        a += [.close, .esc, .cmdComma, .cmdBracket, .openPageDefault, .openAux(pages.randomElement(using: &rng)!)]
        if f.derived.showsBackButton { a.append(.backButton) }
        if !f.showingSettings { a.append(.gear) }
        if onFleetLayer && f.sessionCount > 0 { a.append(.moveSelection) }
        if onFleetLayer { a.append(.footer) }
        if !f.showingSettings && (f.auxPage != nil || !f.showingUsage) {
            a.append(.tab(([nil] + pages.map { Optional($0) }).randomElement(using: &rng)!))
        }
        if onFleetLayer && (f.sessionCount > 0 || !f.hooklessTargets.isEmpty) {
            if f.sessionCount > 0 { a.append(.stripSession) }
            if let id = f.hooklessTargets.randomElement(using: &rng) { a.append(.stripHookless(id)) }
            a.append(.stripOther)
        }
        if onFleetLayer && f.hookless == nil && picker { a.append(.pickerRow) }
        if onFleetLayer && f.hookless == nil && !picker { a.append(.emptyStateSettings) }
        if f.showingSettings { a.append(.push(Self.screens.randomElement(using: &rng)!)) }
        return a
    }

    func testPanelNavigationMatchesLegacyFlagsOver10000Sequences() {
        var rng = SplitMix64(state: 0xD1)
        var pages = Set<String>()
        var shapes = Set<String>()
        var backTrue = 0

        for sequence in 0..<10_000 {
            var legacy = LegacyPanelFlags(sessionCount: Int.random(in: 0...3, using: &rng))
            var nav = PanelNavigation()
            var log: [Action] = []

            for _ in 0..<40 {
                let action = legalActions(legacy, using: &rng).randomElement(using: &rng)!
                log.append(action)
                var navCleared: Bool?
                var legacyCleared: Bool?

                switch action {
                case .expand: legacy.expand()
                case .close:
                    legacy.collapse(); nav.collapse()
                case .esc:
                    legacy.esc()
                    if nav.route.escapeStepsBack { navCleared = nav.back() } else { nav.collapse() }
                    legacyCleared = legacy.clearedSelection
                case .cmdComma:
                    legacy.cmdComma(); nav.openSettings(keepingSession: false)
                case .cmdBracket, .backButton:
                    legacy.goBack(); navCleared = nav.back(); legacyCleared = legacy.clearedSelection
                case .openAux(let page):
                    legacy.showAskPage(page: page); nav.openAux(page)
                case .openPageDefault:
                    legacy.openPageDefault(); nav.dropOverlay()
                case .openSession:
                    let count = legacy.sessionCount
                    legacy.openSession()
                    if count >= 2 { nav.showSession(forgetsUsageProvider: true) } else { nav.leaveAuxAndUsage() }
                case .showInFleet:
                    legacy.showInFleet(); nav.showSession(forgetsUsageProvider: true)
                case .moveSelection:
                    XCTAssertTrue(nav.route.canMoveSelection, "guard disagrees \(log)")
                    legacy.moveSelection(); nav.showSession(forgetsUsageProvider: true)
                case .gear:
                    legacy.gear(); nav.openSettings(keepingSession: true)
                case .sprite:
                    legacy.sprite(); nav.showSession(forgetsUsageProvider: false)
                case .ring(let provider, let account, let tab):
                    legacy.ring(provider: provider, account: account, tab: tab)
                    nav.openUsage(.init(provider: provider, claudeAccountId: account, tab: tab))
                case .footer:
                    legacy.footer(); nav.openUsage(.init(provider: nav.stickyUsageProvider))
                case .stripSession:
                    legacy.stripSession(); nav.showSession(forgetsUsageProvider: false)
                case .stripHookless(let id):
                    legacy.stripHookless(id); nav.showHookless(id)
                case .stripOther:
                    legacy.stripOther(); nav.hooklessGone()
                case .tab(let page):
                    legacy.selectPage(page)
                    let changed = nav.selectTab(page)
                    XCTAssertEqual(changed, legacy.tabChanged, "tab haptic \(log)")
                case .pickerRow:
                    legacy.pickerRow(); nav.showSession(forgetsUsageProvider: false)
                case .emptyStateSettings:
                    legacy.emptyStateSettings(); nav.openSettings(keepingSession: true)
                case .push(let screen):
                    legacy.pushSettings(screen); nav.setSettingsPath(nav.route.settingsPath + [screen])
                case .setCount(let n):
                    let was = legacy.sessionCount
                    legacy.setCount(n)
                    if n != was && n < 2 { nav.sessionsBelowTwo() }
                case .addTarget(let id): legacy.addTarget(id)
                case .removeTarget(let id):
                    legacy.removeTarget(id)
                    if let current = nav.route.hooklessMemberId, !legacy.hooklessTargets.contains(current) { nav.hooklessGone() }
                }

                if let navCleared { XCTAssertEqual(navCleared, legacyCleared, "back clears selection, seq \(sequence) \(log)") }
                if navCleared == true { backTrue += 1 }
                let expected = legacy.derived
                let actual = nav.derived(sessionCount: legacy.sessionCount)
                if expected != actual {
                    XCTFail("seq \(sequence) diverged after \(log.map(\.description))\nlegacy: \(expected)\nroute:  \(actual)\nnav: \(nav)")
                    return
                }
                pages.insert(expected.page)
                shapes.insert("\(expected.page)|\(expected.showsSessionActivity)|\(expected.stickyProvider != nil)")
            }
        }

        // The generator must actually reach the interesting states, or the comparison proves nothing.
        for needed in ["settings", "usage", "picker", "feed", "aux:planner", "aux:ask", "hookless:h1"] {
            XCTAssertTrue(pages.contains(needed), "never reached \(needed)")
        }
        for needed in ["usage|true|true", "settings|true|false", "settings|false|true", "feed|false|true", "usage|false|false"] {
            XCTAssertTrue(shapes.contains(needed), "never reached \(needed)")
        }
        XCTAssertGreaterThan(backTrue, 100)
    }
}
