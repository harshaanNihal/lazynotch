/// Which page the open panel shows. The selected session itself stays in SessionStore.
enum PanelRoute: Equatable {
    /// The Fleet layer a usage or Settings page returns to.
    enum Base: Equatable { case fleet, session }

    struct UsageRequest: Equatable {
        var provider: AgentProvider?
        var claudeAccountId: String?
        var tab: UsageDetailView.UsageTab?

        init(provider: AgentProvider? = nil, claudeAccountId: String? = nil, tab: UsageDetailView.UsageTab? = nil) {
            self.provider = provider
            self.claudeAccountId = claudeAccountId
            self.tab = tab
        }
    }

    case fleet                        // picker with 2+ sessions, else the lone feed or the empty state
    case session                      // the selected session's feed; the strip highlights it
    case hookless(memberId: String)
    case aux(AuxPage)
    case usage(UsageRequest, over: Base)
    case settings([SettingsScreen], over: Base)
}

extension PanelRoute.Base {
    var route: PanelRoute { self == .session ? .session : .fleet }
}

extension PanelRoute {
    /// The Fleet layer under the page: what Back returns to.
    var base: Base {
        switch self {
        case .session: .session
        case .usage(_, let base), .settings(_, let base): base
        case .fleet, .hookless, .aux: .fleet
        }
    }

    var showsSessionActivity: Bool { base == .session }

    var isSettings: Bool {
        if case .settings = self { true } else { false }
    }

    var settingsPath: [SettingsScreen] {
        if case .settings(let path, _) = self { path } else { [] }
    }

    var isUsage: Bool {
        if case .usage = self { true } else { false }
    }

    var usageRequest: UsageRequest? {
        if case .usage(let request, _) = self { request } else { nil }
    }

    var auxPage: AuxPage? {
        if case .aux(let page) = self { page } else { nil }
    }

    var hooklessMemberId: String? {
        if case .hookless(let id) = self { id } else { nil }
    }

    /// The tabs sit over the feed and the aux pages; usage has no room for them.
    var showsPageTabs: Bool { !isUsage }

    /// Which page is on screen, for its transition and its height.
    var pageId: String {
        switch self {
        case .fleet: "fleet"
        case .session: "session"
        case .hookless(let id): "hookless \(id)"
        case .aux(let page): "aux \(page)"
        case .usage: "usage"
        case .settings: "settings"
        }
    }

    /// Esc steps out of a Settings sub-screen or usage first; otherwise it closes the panel.
    /// `menuBeside`: the Settings menu stands beside its pages, so a page of the menu is no step down.
    func escapeStepsBack(menuBeside: Bool = false) -> Bool {
        switch self {
        case .settings(let path, _): path.count > (menuBeside ? 1 : 0)
        case .usage: true
        default: false
        }
    }

    /// Up/Down only switch sessions from Fleet. The caller still checks setup.
    var canMoveSelection: Bool {
        switch self {
        case .fleet, .session, .hookless: true
        default: false
        }
    }

    /// The music line stays on the overview; on a selected creature's detail it splits the creature from its card.
    /// A lone session sits on `.fleet` yet shows its detail there, so one session hides the line too.
    func showsMusicStrip(sessionCount: Int) -> Bool {
        switch self {
        case .session, .hookless: false
        case .fleet: sessionCount != 1
        default: true
        }
    }

    /// `hasHome`: the pack's own Fleet home never turns into the lone session's page, so that page always has a way back.
    func showsBackButton(sessionCount: Int, hasHome: Bool = false) -> Bool {
        switch self {
        case .settings, .usage, .hookless: true
        case .session: sessionCount >= 2 || hasHome
        case .fleet, .aux: false
        }
    }
}

/// The panel's navigation: the route.
/// Side effects (haptics, session selection, jumps, key focus) stay at the call site.
struct PanelNavigation: Equatable {
    private(set) var route: PanelRoute = .fleet

    /// The reset on collapse: a top tab (Day, Music, Screens, Rewrite) reopens where it was; everything else goes back to Fleet.
    mutating func collapse() {
        if case .aux = route { return }
        route = .fleet
    }

    /// Back, Cmd-[ and Esc-with-something-to-step-out-of. True means the caller clears the store selection.
    @discardableResult
    mutating func back(menuBeside: Bool = false) -> Bool {
        switch route {
        case .fleet, .aux:
            return false
        case .session:
            route = .fleet
            return true
        case .hookless:
            route = .fleet
        case .usage(_, let base):
            route = base.route
        case .settings(let path, let base):
            route = path.count <= (menuBeside ? 1 : 0) ? base.route : .settings(Array(path.dropLast()), over: base)
        }
        return false
    }

    mutating func openAux(_ page: AuxPage) {
        route = .aux(page)
    }

    /// A tab click. True when the page changed (the caller plays the haptic).
    @discardableResult
    mutating func selectTab(_ page: AuxPage?) -> Bool {
        guard !route.isSettings, !route.isUsage, page != route.auxPage else { return false }
        route = page.map(PanelRoute.aux) ?? .fleet
        return true
    }

    /// A keyboard jump to a tab (Control-1...7): unlike a click it also leaves Settings and Usage.
    /// Fleet from Settings or Usage returns to the Fleet layer they sit over. True when the page changed.
    @discardableResult
    mutating func jumpToPage(_ page: AuxPage?) -> Bool {
        switch route {
        case .settings(_, let base), .usage(_, let base):
            route = page.map(PanelRoute.aux) ?? base.route
            return true
        default:
            return selectTab(page)
        }
    }

    mutating func showSession() {
        if case .settings(let path, _) = route {
            route = .settings(path, over: .session)
        } else {
            route = .session
        }
    }

    /// The global "open session" shortcut with fewer than two sessions: drops an aux page or usage, nothing else.
    mutating func leaveAuxAndUsage() {
        switch route {
        case .aux: route = .fleet
        case .usage(_, let base): route = base.route
        default: break
        }
    }

    mutating func showHookless(_ memberId: String) {
        route = .hookless(memberId: memberId)
    }

    /// The gear and the empty state keep the session under Settings. Cmd-, does not.
    mutating func openSettings(keepingSession: Bool) {
        if keepingSession {
            switch route {
            case .settings: break
            case .session: route = .settings([], over: .session)
            case .usage(_, let base): route = .settings([], over: base)
            default: route = .settings([], over: .fleet)
            }
        } else {
            route = .settings([], over: .fleet)
        }
    }

    /// The settings sub-screen binding. Ignored outside Settings.
    mutating func setSettingsPath(_ path: [SettingsScreen]) {
        if case .settings(_, let base) = route { route = .settings(path, over: base) }
    }

    mutating func openUsage(_ request: PanelRoute.UsageRequest) {
        switch route {
        case .session: route = .usage(request, over: .session)
        case .usage(_, let base), .settings(_, let base): route = .usage(request, over: base)
        default: route = .usage(request, over: .fleet)
        }
    }

    /// The open-page default branch (`fleet`, `setup`): drops the top layer only.
    mutating func dropOverlay() {
        switch route {
        case .aux: route = .fleet
        case .usage(_, let base), .settings(_, let base): route = base.route
        default: break
        }
    }

    /// The session count fell below two: the feed has no picker to return to.
    mutating func sessionsBelowTwo() {
        switch route {
        case .session: route = .fleet
        case .usage(let request, over: .session): route = .usage(request, over: .fleet)
        case .settings(let path, over: .session): route = .settings(path, over: .fleet)
        default: break
        }
    }

    mutating func hooklessGone() {
        if case .hookless = route { route = .fleet }
    }
}
