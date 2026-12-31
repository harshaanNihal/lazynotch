import AppKit
import SwiftUI

struct ExpandedPanelView: View {
    let sessionStore: SessionStore
    let usageService: ClaudeUsageService
    let codexUsageService: CodexUsageService
    let devinUsageService: DevinUsageService
    @Binding var nav: PanelNavigation
    @Binding var hoveredSessionId: String?
    /// How the pages are arranged; `.standard` is the classic column.
    let layout: PanelLayout
    /// The tallest the pages may be, in screen points.
    let maxHeight: CGFloat
    let heights: CardPageHeights
    let onMeasured: () -> Void
    @AppStorage(AppSettings.showHooklessAgentsKey) private var showHooklessAgents = true
    @AppStorage(AppSettings.readHooklessAgentActivityKey) private var readHooklessAgentActivity = false
    @AppStorage(AppSettings.showMusicSectionKey) private var showMusicSection = false
    @AppStorage(AppSettings.showDaySectionKey) private var dayOn = false
    @AppStorage(ExtensionID.localServices.key) private var localServicesOn = false
    @AppStorage(AppSettings.showDispatchSectionKey) private var dispatchOn = false
    @AppStorage(AppSettings.agentToolsEnabledKey) private var agentToolsOn = false
    @AppStorage(ExtensionID.spend.key) private var spendOn = false
    @Environment(\.panelScale) private var panelScale
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.isAnimationPaused) private var isAnimationPaused
    /// ⌘R found no terminal to reply into; the hint fades after a few seconds.
    @State private var showsReplyUnavailableHint = false
    @State private var replyHintDismissTask: Task<Void, Never>?
    @State private var mutedRepoRoots: Set<String> = MergeGuard.mutedRepoRoots()
    @State private var pendingLiveQuotaConfirmation: AgentProvider?
    /// Night's glows start covered when the panel opens and come up once the strip appears.
    @State private var flockGlowRevealed = false
    /// The card's chosen option and the feed row it becomes share this.
    @Namespace private var answerNamespace
    /// The empty state's sleeping creature and the strip's first column share this.
    @Namespace private var jarNamespace
    /// The hatched creature in Dispatch's status line and its column in the strip share this.
    @Namespace private var hatchNamespace
    /// Bumped when the pointer enters the collision banner, so the two creatures it names hop.
    @State private var tetherHop = 0
    /// Resolved off the main thread so `body` never stats the filesystem per render.
    @State private var cachedRootsByCwd: [String: GitRoots] = [:]

    static let compactFeedMaxHeight: CGFloat = 320

    static func feedMaxHeight(panelScale: CGFloat) -> CGFloat {
        compactFeedMaxHeight * panelScale
    }

    init(
        sessionStore: SessionStore,
        usageService: ClaudeUsageService,
        codexUsageService: CodexUsageService,
        devinUsageService: DevinUsageService,
        nav: Binding<PanelNavigation>,
        hoveredSessionId: Binding<String?>,
        layout: PanelLayout = .standard,
        maxHeight: CGFloat = PanelBox.standard.height,
        heights: CardPageHeights = CardPageHeights(),
        onMeasured: @escaping () -> Void = {}
    ) {
        self.layout = layout
        self.maxHeight = maxHeight
        self.heights = heights
        self.onMeasured = onMeasured
        self.sessionStore = sessionStore
        self.usageService = usageService
        self.codexUsageService = codexUsageService
        self.devinUsageService = devinUsageService
        _nav = nav
        _hoveredSessionId = hoveredSessionId
    }

    private var effectiveSession: SessionData? {
        sessionStore.effectiveSession
    }

    private var hoveredSession: SessionData? {
        guard let hoveredSessionId else { return nil }
        return sessionStore.sortedSessions.first { $0.id == hoveredSessionId }
    }

    private var usageContextSession: SessionData? {
        hoveredSession ?? effectiveSession
    }

    private var claudeAccountUsages: [UsageDetailView.ClaudeAccountUsage] {
        let accounts = ClaudeAccountStore.shared
        return accounts.accounts.filter(\.isLazyNotchEnabled).map { account in
            let usageAccount = accounts.usageAccount(for: account)
            return UsageDetailView.ClaudeAccountUsage(
                id: account.id,
                name: account.name,
                color: account.color.color,
                usage: usageAccount == .default ? usageService : ClaudeUsageServices.shared.service(for: usageAccount),
                cost: spendOn ? ClaudeCostStores.shared.store(for: account) : nil
            )
        }
    }

    private var usageDetailDefaultProvider: AgentProvider {
        Self.usageDetailDefaultProvider(
            requestedProvider: nav.route.usageRequest?.provider,
            contextSession: usageContextSession,
            lastUsedProvider: AppSettings.lastUsedAgentProvider
        )
    }

    private var state: LazyNotchState {
        effectiveSession?.state ?? .idle
    }

    private var currentSpinnerVerb: String {
        if let step = effectiveSession?.planProgress?.current {
            return step.count > 40 ? String(step.prefix(39)) + "…" : step
        }
        return effectiveSession?.currentSpinnerVerb ?? SpinnerVerbs.defaultVerb
    }

    private var showIndicator: Bool {
        state.task == .working || state.task == .compacting || state.task == .waiting
    }

    private var isShowingUsageDetail: Bool {
        nav.route.isUsage
    }

    private var auxPage: AuxPage? { nav.route.auxPage }

    private var hasActivity: Bool {
        #if DEBUG
        if ProcessInfo.processInfo.environment["NOTCHDECK_EMPTY"] == "1" { return false }
        #endif
        guard let session = effectiveSession else { return false }
        return !session.recentEvents.isEmpty ||
               !session.recentAssistantMessages.isEmpty ||
               !session.pendingQuestions.isEmpty ||
               session.isProcessing ||
               showIndicator ||
               session.lastUserPrompt != nil ||
               session.lastUserPromptHasAttachments
    }

    /// A session's conversation fills the page, chosen from the strip or the only one there is.
    private var showsFeed: Bool {
        auxPage == nil && !isShowingUsageDetail && selectedHooklessTarget == nil && !shouldShowSessionPicker && hasActivity
    }

    static func shouldShowWorkingIndicator(task: LazyNotchTask, hasPendingQuestions: Bool) -> Bool {
        switch task {
        case .working, .compacting:
            return true
        case .waiting:
            // A visible request card already states the agent is waiting; repeating "Waiting..." below it is noise.
            return !hasPendingQuestions
        case .idle, .sleeping:
            return false
        }
    }

    private var shouldShowSessionPicker: Bool {
        sessionStore.activeSessionCount >= 2 && !nav.route.showsSessionActivity
    }

    /// The window the closed-notch ring shows on Automatic. Never narrowed to the ring's chosen provider, so the footer still warns about the others.
    private var tightestUsageWindow: UsageWindow? {
        UsageWindow.tightest(
            defaultClaude: usageService,
            codex: codexUsageService,
            devin: devinUsageService,
            preferring: AppSettings.lastUsedAgentProvider,
            only: nil
        )
    }

    private var roster: FlockRoster {
        FlockRoster(
            sessionStore: sessionStore,
            showHooklessAgents: showHooklessAgents,
            readHooklessAgentActivity: readHooklessAgentActivity
        )
    }

    private var motionOff: Bool { reduceMotion || ThemeStore.shared.resolved.motion == .still }

    /// The 0.25s layout ease, switched off for Reduce Motion and Still.
    private var layoutEase: Animation? { motionOff ? nil : .easeInOut(duration: 0.25) }

    private var primaryContentTransition: AnyTransition {
        if ThemeStore.shared.resolved.motion == .still { return .identity }
        if reduceMotion { return AnyTransition.opacity.animation(.easeInOut(duration: 0.25)) }
        return .asymmetric(
            insertion: .modifier(
                active: PanelSwapTransitionModifier(blur: 10, opacity: 0, xOffset: -18),
                identity: .identity
            )
            .animation(.easeOut(duration: 0.22).delay(0.04)),
            removal: .modifier(
                active: PanelSwapTransitionModifier(blur: 8, opacity: 0, xOffset: -10),
                identity: .identity
            )
            .animation(.easeIn(duration: 0.14))
        )
    }

    private var settingsContentTransition: AnyTransition {
        if ThemeStore.shared.resolved.motion == .still { return .identity }
        if reduceMotion { return .opacity }
        return .asymmetric(
            insertion: .modifier(
                active: PanelSwapTransitionModifier(blur: 12, opacity: 0, xOffset: 22),
                identity: .identity
            )
            .animation(.easeOut(duration: 0.22).delay(0.05)),
            removal: .modifier(
                active: PanelSwapTransitionModifier(blur: 8, opacity: 0, xOffset: 10),
                identity: .identity
            )
            .animation(.easeIn(duration: 0.14))
        )
    }

    var body: some View {
        // Built once per pass: git roots are resolved off-main-thread in `.task`.
        let roster = self.roster
        let collisions = roster.activeCollisions(rootsByCwd: cachedRootsByCwd)
        #if DEBUG
        // `NOTCHDECK_EMPTY=1` forces the empty Fleet over live sessions, for captures.
        let members = ProcessInfo.processInfo.environment["NOTCHDECK_EMPTY"] == "1" ? [] : roster.makeFlockMembers(collisions: collisions)
        #else
        let members = roster.makeFlockMembers(collisions: collisions)
        #endif
        let banners = MergeGuard.bannerCollisions(from: collisions, mutedRepoRoots: mutedRepoRoots)
        let fleetHeadline = members.isEmpty ? nil : FleetHeadline(moods: members.map(\.mood))
        // An open conversation gets the height: the headline yields to the tab row's guide words and the strip to one line.
        let showsFeed = self.showsFeed
        return GeometryReader { geometry in
            ZStack {
                if !nav.route.isSettings && SetupState.shared.isSetupShowing {
                    SetupView(sessionStore: sessionStore)
                        .frame(width: geometry.size.width)
                        .transition(primaryContentTransition)
                } else if layout.usesCards {
                    cardPages(members: members, banners: banners)
                        .transition(primaryContentTransition)
                } else if !nav.route.isSettings {
                    VStack(alignment: .leading, spacing: 0) {
                        if nav.route.showsPageTabs {
                            pageTabsHeader(
                                members: members,
                                roster: roster,
                                hasFleetHeadline: fleetHeadline != nil && !showsFeed
                            )
                            .transition(.opacity)
                        }

                        if !isShowingUsageDetail,
                           let fleetHeadline,
                           PanelPageTabs.showsFleetMasthead(selection: auxPage, headline: fleetHeadline.text) {
                            FleetMasthead(
                                headline: showsFeed ? nil : fleetHeadline.text,
                                isNeedsYou: fleetHeadline.isNeedsYou,
                                sessionStore: sessionStore,
                                onOpenProviders: openProviders
                            )
                            .panelContentInset()
                            .padding(.top, showsFeed ? 0 : 8)
                            .transition(.opacity)
                        }

                        if auxPage == nil && !isShowingUsageDetail && !members.isEmpty {
                            FlockStrip(
                                members: members,
                                selectedId: selectedFlockMemberId,
                                onSelect: selectFlockMember,
                                jarNamespace: morphs ? jarNamespace : nil,
                                tether: banners.first.flatMap { $0.severity == .file ? $0.sessionIds : nil } ?? [],
                                hop: tetherHop,
                                compact: showsFeed
                            )
                            .modifier(GlowRevealModifier(progress: flockGlowRevealed || !revealsFlockGlow ? 1 : 0))
                            .onAppear(perform: revealFlockGlow)
                            .padding(.horizontal, 12)
                            // The needs-you masthead (headline, Approve chip) sits right above; the "!" badges need air under it.
                            .padding(.top, fleetHeadline?.isNeedsYou == true && !showsFeed ? 8 : 0)
                            .transition(.opacity)

                            quietFocusPill
                        }

                        if auxPage == nil && !isShowingUsageDetail {
                            fleetNotices(banners)
                        }

                        if auxPage == nil && !isShowingUsageDetail && showMusicSection && nav.route.showsMusicStrip(sessionCount: sessionStore.activeSessionCount) {
                            FleetMusicStrip(onOpenMusic: { selectPage(.media) })
                                .panelContentInset()
                                .transition(.opacity)
                        }

                        ZStack {
                            if auxPage == .planner {
                                auxPageContent { PlannerView() }
                                    .transition(primaryContentTransition)
                            } else if auxPage == .media {
                                auxPageContent { MusicView() }
                                    .transition(primaryContentTransition)
                            } else if auxPage == .clips {
                                auxPageContent { ClipsView() }
                                    .transition(primaryContentTransition)
                            } else if auxPage == .ask {
                                auxPageContent { AskView() }
                                    .transition(primaryContentTransition)
                            } else if auxPage == .shelf {
                                auxPageContent { Extensions.shelfPage }
                                    .transition(primaryContentTransition)
                            } else if auxPage == .tools {
                                auxPageContent { Extensions.toolsPage }
                                    .transition(primaryContentTransition)
                            } else if isShowingUsageDetail {
                                usageDetailContent
                                    .transition(primaryContentTransition)
                            } else if let hooklessTarget = selectedHooklessTarget {
                                HooklessAgentDetailView(target: hooklessTarget)
                                .id(hooklessTarget.memberId)
                                .panelContentInset()
                                .transition(primaryContentTransition)
                            } else if shouldShowSessionPicker {
                                sessionPickerContent
                                    .transition(primaryContentTransition)
                            } else {
                                activityContent(hasMembers: !members.isEmpty)
                                    .transition(primaryContentTransition)
                            }
                        }
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)

                        if !isShowingUsageDetail && auxPage == nil {
                            if localServicesOn { LocalServiceLightsView() }
                            if let confirmation = pendingLiveQuotaConfirmation {
                                LiveQuotaConfirmationCard(
                                    provider: confirmation,
                                    onConfirm: {
                                        pendingLiveQuotaConfirmation = nil
                                        switch confirmation {
                                        case .claude:
                                            ClaudeUsageServices.shared.connectAndStartPolling()
                                        case .codex:
                                            CodexUsageService.shared.connectAndStartPolling()
                                        case .devin, .cursor, .opencode, .gemini, .copilot, .antigravity:
                                            break
                                        }
                                    },
                                    onCancel: {
                                        pendingLiveQuotaConfirmation = nil
                                    }
                                )
                                .panelContentInset()
                                .padding(.bottom, 6)
                            } else {
                                PanelUsageFooter(
                                    sessionStore: sessionStore,
                                    usageService: usageService,
                                    codexUsageService: codexUsageService,
                                    devinUsageService: devinUsageService,
                                    contextSession: usageContextSession,
                                    claudeAccounts: claudeAccountUsages,
                                    tightestWindow: tightestUsageWindow,
                                    pendingConfirmation: $pendingLiveQuotaConfirmation,
                                    onOpenDetail: {
                                        withAnimation(Motion.select(ThemeStore.shared.resolved.motion, reduceMotion: reduceMotion)) {
                                            nav.openUsage(.init())
                                        }
                                    }
                                )
                                .panelContentInset()
                                    .padding(.bottom, 5)
                            }
                        }
                    }
                    // One transaction for the strip and everything it pushes, so the layout moves with the pet.
                    .animation(
                        Motion.pop(ThemeStore.shared.resolved.motion, reduceMotion: reduceMotion || isAnimationPaused),
                        value: FlockRoster.needsYouIds(members)
                    )
                    .animation(jarAnimation, value: members.isEmpty)
                }

                if nav.route.isSettings, !layout.usesCards {
                    PanelSettingsView(path: Binding(
                        get: { nav.route.settingsPath },
                        set: { nav.setSettingsPath($0) }
                    ))
                        .frame(width: geometry.size.width)
                        .transition(settingsContentTransition)
                }
            }
        }
        .animation(layoutEase, value: nav.route.isSettings)
        .animation(layoutEase, value: SetupState.shared.isSetupShowing)
        .animation(layoutEase, value: nav.route.isUsage)
        .animation(dispatchOn && DispatchStore.shared.flightActive ? jarAnimation : Motion.select(ThemeStore.shared.resolved.motion, reduceMotion: reduceMotion), value: nav.route.auxPage)
        .environment(\.hatchNamespace, morphs ? hatchNamespace : nil)
        .animation(layoutEase, value: shouldShowSessionPicker)
        .animation(layoutEase, value: showsFeed)
        .animation(layoutEase, value: selectedHooklessTarget?.memberId)
        .animation(layoutEase, value: nav.route.showsPageTabs)
        // Control-1...7 work on every page, Usage and Settings included, so they live outside the tab row.
        .background { PanelPageShortcuts(onJump: jumpToPage) }
        // On the body, not on activityContent: that view is the opposite branch to the session list this answers.
        .onReceive(NotificationCenter.default.publisher(for: .notchDeckApprovePermission)) { _ in
            _ = Self.openLeadCard(sessions: sessionStore.stableSessions, pickerShowing: shouldShowSessionPicker && !layout.usesCards, route: nav.route, select: selectFlockSession)
        }
        .onChange(of: nav.route.isSettings) { _, isShowing in
            if isShowing { pendingLiveQuotaConfirmation = nil }
        }
        .onChange(of: readHooklessAgentActivity) { _, enabled in
            if !enabled { nav.hooklessGone() }
        }
        .onChange(of: showHooklessAgents) { _, shown in
            if !shown { nav.hooklessGone() }
        }
        .onChange(of: selectedHooklessTarget?.agentKind, initial: true) { _, kind in
            sessionStore.openHooklessAgent = kind
        }
        .onChange(of: selectedHooklessTarget) { _, target in
            if target == nil { nav.hooklessGone() }
        }
        .task(id: sessionStore.sortedSessions.map(\.cwd)) {
            let missing = Set(sessionStore.sortedSessions.map(\.cwd).filter { !$0.isEmpty && cachedRootsByCwd[$0] == nil })
            guard !missing.isEmpty else { return }
            let resolved = await Task.detached(priority: .utility) {
                var map: [String: GitRoots] = [:]
                for cwd in missing {
                    if let roots = GitBranchReader.roots(forRepositoryAt: cwd) {
                        map[cwd] = roots
                    }
                }
                return map
            }.value
            guard !Task.isCancelled else { return }
            for (cwd, roots) in resolved {
                cachedRootsByCwd[cwd] = roots
            }
        }
    }

    @ViewBuilder
    private var quietFocusPill: some View {
        if dayOn, !QuietFocus.shared.held.isEmpty || !QuietFocus.shared.summary.isEmpty {
            QuietFocusPill()
                .frame(maxWidth: .infinity)
                .padding(.bottom, 4)
                .transition(.opacity)
        }
    }

    /// Two agents in one file, and what scripts pushed: said on every pack's Fleet page.
    @ViewBuilder
    private func fleetNotices(_ banners: [MergeGuard.Collision]) -> some View {
        if let bannerCollision = banners.first {
            CollisionBanner(
                collision: bannerCollision,
                moreCount: banners.count - 1,
                onShowBoth: { showCollidingSessions(bannerCollision.sessionIds) },
                onMute: { repoRoot in
                    MergeGuard.muteRepo(repoRoot)
                    mutedRepoRoots.insert(repoRoot)
                },
                onHover: { tetherHop += 1 }
            )
                .panelContentInset()
                .padding(.bottom, 4)
                .transition(.opacity)
        }

        Extensions.scriptQuestions

        if agentToolsOn && !SignalStore.shared.signals.isEmpty {
            SignalPills(signals: SignalStore.shared.signals)
                .panelContentInset()
                .padding(.bottom, 4)
                .transition(.opacity)
        }
    }

    /// Every page on cards: the row of pages, then the page, as tall as it needs. Past the panel's tallest it scrolls.
    private func cardPages(members: [FlockMember], banners: [MergeGuard.Collision]) -> some View {
        let bottom = 16 * panelScale
        let pageId = nav.route.pageId
        return VStack(alignment: .leading, spacing: 0) {
            CardTabRow(
                selection: cardTab, isHome: nav.route == .fleet, members: members, openMember: openMemberId,
                openConversation: openConversation, open: openCardTab
            )
                // The first tab's icon, not its background, lines up with the cards.
                .padding(.leading, -4 * panelScale)
                .panelContentInset()
                .padding(.vertical, 8 * panelScale)
                .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { heights.tabRow = $0; onMeasured() }
            ZStack(alignment: .top) {
                ScrollView(showsIndicators: false) {
                    cardPage(members: members, banners: banners)
                        // Drawn outside the card: a sticker's border, a block's shadow.
                        .padding(.top, 4 * panelScale)
                        .padding(.bottom, bottom)
                        .frame(maxWidth: .infinity, alignment: .topLeading)
                        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { heights.pages[pageId] = $0; onMeasured() }
                }
                .scrollBounceBehavior(.basedOnSize)
                .panelScrollFade(scale: panelScale, bottomClearance: bottom)
                // A new page starts at its top.
                .id(pageId)
                .transition(primaryContentTransition)
            }
        }
        .environment(\.cardPage, CardPage(height: max(0, maxHeight - heights.tabRow - bottom - 4 * panelScale)))
    }

    private var cardTab: CardTabRow.Tab? {
        nav.route.isSettings ? nil : nav.route.isUsage ? .usage : .page(auxPage)
    }

    private var openMemberId: String? {
        switch nav.route {
        case .session: selectedFlockMemberId
        case .hookless(let id): id
        default: nil
        }
    }

    private func openCardTab(_ tab: CardTabRow.Tab) {
        switch tab {
        case .usage:
            guard !nav.route.isUsage else { return }
            HapticService.shared.playNavigationTap()
            nav.openUsage(.init())
        case .page(nil):
            // From a conversation, Fleet is one step back.
            if nav.jumpToPage(nil) { pageChosen(nil) }
            if nav.route != .fleet, nav.back() { sessionStore.clearSelectedSession() }
        case .page(let page):
            jumpToPage(page)
        }
    }

    @ViewBuilder
    private func cardPage(members: [FlockMember], banners: [MergeGuard.Collision]) -> some View {
        switch nav.route {
        case .fleet: homePage(members: members, banners: banners)
        case .session:
            CardSplit(fills: true, sideIsCard: false, hasSide: members.count > 1 && ThemeStore.shared.resolved.size.sideWidth != nil) {
                activityContent(hasMembers: !members.isEmpty)
            } side: {
                sideChips(members)
            }
            .panelContentInset()
        case .hookless:
            if let target = selectedHooklessTarget {
                CardSplit(fills: true, sideIsCard: false, hasSide: members.count > 1 && ThemeStore.shared.resolved.size.sideWidth != nil) {
                    HooklessAgentDetailView(target: target).id(target.memberId)
                } side: {
                    sideChips(members)
                }
                .panelContentInset()
            }
        case .aux(let page):
            Group {
                switch page {
                case .planner: PlannerView()
                case .media: MusicView()
                case .clips: ClipsView()
                case .ask: AskView()
                case .shelf: Extensions.shelfPage
                case .tools: Extensions.toolsPage
                }
            }
            .panelContentInset()
        case .usage: usageDetailView.panelContentInset()
        case .settings:
            PanelSettingsView(path: Binding(get: { nav.route.settingsPath }, set: { nav.setSettingsPath($0) }))
        }
    }

    private func sideChips(_ members: [FlockMember]) -> some View {
        ScrollView(showsIndicators: false) {
            AgentChips(members: members, selectedId: openMemberId, onPick: openConversation)
        }
        .scrollBounceBehavior(.basedOnSize)
    }

    private func homePage(members: [FlockMember], banners: [MergeGuard.Collision]) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            FleetMasthead(headline: nil, isNeedsYou: false, sessionStore: sessionStore, onOpenProviders: openProviders)
                .panelContentInset()
            quietFocusPill
            fleetNotices(banners)
            PanelHome(
                layout: layout, members: members, sessionStore: sessionStore,
                windows: UsageWindow.live(), readHooklessAgentActivity: readHooklessAgentActivity,
                actions: HomeActions(
                    openConversation: openConversation, openPage: selectPage,
                    openUsage: { nav.openUsage($0 == .antigravity ? .init(tab: .antigravity) : .init(provider: $0)) }, openProviders: openProviders
                )
            )
            .panelContentInset()
            if localServicesOn { LocalServiceLightsView() }
        }
    }

    private func pageTabsHeader(members: [FlockMember], roster: FlockRoster, hasFleetHeadline: Bool) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            PanelPageTabs(
                selection: auxPage,
                summary: roster.flockSummary(members),
                // With no agents the empty state carries its own headline, so the row doesn't say "All quiet" too.
                hasFleetHeadline: hasFleetHeadline,
                needsYouCount: members.filter { $0.mood == .needsYou }.count,
                onSelect: selectPage
            )
                // The top tabs pad their labels inward, so the labels land on the shared content inset.
                .padding(.leading, PanelMetrics.contentInset(panelScale: panelScale) - QuietTabsSize.top.horizontalPadding * panelScale)
                .padding(.trailing, PanelMetrics.contentInset(panelScale: panelScale))
                .padding(.top, 4)
        }
    }

    /// Hook problems live in Settings › Providers; the Fleet banner and the empty state both land there, not on the Settings root.
    /// A home's card has its own terminal button, so opening the conversation leaves the terminal where it is.
    private func openConversation(_ rawId: String) {
        guard sessionStore.selectSession(matchingStableId: rawId) != nil else { return selectFlockMember(rawId) }
        if dayOn { QuietFocus.shared.clear(sessionId: rawId) }
        nav.showSession()
    }

    private func openProviders() {
        nav.openSettings(keepingSession: true)
        nav.setSettingsPath([.providers])
    }

    private func showCollidingSessions(_ sessionIds: [String]) {
        let byId = Dictionary(uniqueKeysWithValues: sessionStore.sortedSessions.map { ($0.id, $0) })
        let targets = sessionIds.compactMap { byId[$0] }
        guard !targets.isEmpty else { return }
        Task { @MainActor in
            for (index, session) in targets.enumerated() {
                if index > 0 {
                    try? await Task.sleep(for: .milliseconds(250))
                }
                TerminalJumpService.shared.jump(to: session)
            }
        }
    }

    private var selectedFlockMemberId: String? {
        if let selectedHooklessTarget {
            return selectedHooklessTarget.memberId
        }
        return nav.route.showsSessionActivity ? sessionStore.selectedSessionId : nil
    }

    private var selectedHooklessTarget: HooklessAgentTarget? {
        nav.route.hooklessMemberId.flatMap { roster.hooklessTarget(forMemberId: $0) }
    }

    private func selectFlockMember(_ rawId: String) {
        guard let entry = sessionStore.agents.first(where: { $0.id.raw == rawId }) else { return }
        switch entry.id {
        case .session:
            selectFlockSession(rawId)
        case .herdrPane(let paneId):
            if roster.hooklessTarget(forMemberId: rawId) != nil {
                nav.showHookless(rawId)
            } else {
                nav.hooklessGone()
                HerdrService.shared.focus(paneId: paneId)
            }
        case .process(let pid):
            if roster.hooklessTarget(forMemberId: rawId) != nil {
                nav.showHookless(rawId)
            } else {
                nav.hooklessGone()
                TerminalJumpService.shared.jump(toProcess: pid)
            }
        }
    }

    private func selectFlockSession(_ sessionId: String) {
        if dayOn { QuietFocus.shared.clear(sessionId: sessionId) }
        if let session = sessionStore.selectSession(matchingStableId: sessionId) {
            Self.raiseTerminalUnlessAnswering(session) { TerminalJumpService.shared.jump(to: $0) }
        }
        nav.showSession()
    }

    /// The list's lead row when it is waiting on the user; ⌘↩ there opens its card.
    static func leadSessionNeedingYou(_ sessions: [SessionData]) -> SessionData? {
        SessionStore.needsYouFirst(sessions).first { PetMood(task: $0.state.task, isProcessing: $0.isProcessing) == .needsYou }
    }

    /// ⌘↩ on the session list mounts no card, so it opens the waiting lead's card; the next ⌘↩ answers it.
    /// A lead with no card the panel can answer (a waiting Codex agent) still raises its terminal, as a click does.
    @discardableResult
    static func openLeadCard(sessions: [SessionData], pickerShowing: Bool, route: PanelRoute, select: (String) -> Void) -> Bool {
        guard pickerShowing, route == .fleet, let lead = leadSessionNeedingYou(sessions) else { return false }
        select(lead.id)
        return true
    }

    /// A session whose request the panel can answer shows a card, so its terminal must not take key focus from the card's ⌘↩/⌘⌫.
    /// Only Claude requests carry a response context; any other waiting agent is answered in its terminal.
    static func raiseTerminalUnlessAnswering(_ session: SessionData, raise: (SessionData) -> Void) {
        guard session.pendingQuestionResponseContext == nil else { return }
        raise(session)
    }

    private func jumpToPage(_ page: AuxPage?) {
        let page = ShelfSection.opening(page)
        if nav.jumpToPage(page) { pageChosen(page) }
    }

    private func selectPage(_ page: AuxPage?) {
        let page = ShelfSection.opening(page)
        if nav.selectTab(page) { pageChosen(page) }
    }

    /// The haptic, plus D13: choosing the Rewrite tab loads the clipboard when nothing is loaded. Only an explicit switch does;
    /// a panel that opens already on that tab never reads the pasteboard.
    private func pageChosen(_ page: AuxPage?) {
        HapticService.shared.playNavigationTap()
        if page == .ask { AskStore.shared.loadClipboardIfEmpty() }
    }

    @ViewBuilder
    private var sessionPickerContent: some View {
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 0) {
                SessionListView(
                    sessions: sessionStore.needsYouFirstSessions,
                    titleForSession: { session in
                        sessionStore.displayTitle(for: session)
                    },
                    selectedSessionId: sessionStore.selectedSessionId,
                    hoveredSessionId: $hoveredSessionId,
                    onSelectSession: { sessionId in
                        selectFlockSession(sessionId)
                    },
                    onDeleteSession: { sessionId in
                        LazyNotchStateMachine.shared.dismissSession(matchingStableId: sessionId)
                    }
                )

                Spacer()
            }
            .panelContentInset()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    private var usageDetailView: some View {
        UsageDetailView(
            claudeUsage: usageService,
            codexUsage: codexUsageService,
            devinUsage: devinUsageService,
            costStore: spendOn ? CostHistoryStore.shared : UsageDetailView.unusedCostStore,
            codexCostStore: spendOn ? CostHistoryStore.sharedCodex : UsageDetailView.unusedCostStore,
            devinCostStore: spendOn ? CostHistoryStore.sharedDevin : UsageDetailView.unusedCostStore,
            antigravity: AntigravityUsageStore.shared,
            defaultProvider: usageDetailDefaultProvider,
            claudeAccounts: claudeAccountUsages,
            // Opens on the account whose ring or usage bar led here.
            initialClaudeAccountId: nav.route.usageRequest?.claudeAccountId
                ?? ClaudeUsageServices.shared.account(forSession: usageContextSession)?.id,
            initialTab: nav.route.usageRequest?.tab,
            showsSpend: spendOn
        )
    }

    private var usageDetailContent: some View {
        VStack(spacing: 0) {
            usageDetailView
            .panelContentInset()
            // 4, not the aux pages' 8: the provider tabs' own 5pt padding puts their text level with the page tab row.
            .padding(.top, 4)
            .padding(.bottom, 12)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    /// Aux pages only show beside the tabs, which already clear the header.
    private func auxPageContent<Content: View>(
        @ViewBuilder content: () -> Content
    ) -> some View {
        content()
            .panelContentInset()
            .padding(.top, 8)
            .padding(.bottom, 12)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    @ViewBuilder
    private func activityContent(hasMembers: Bool) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 0) {
                if hasActivity, let session = effectiveSession {
                    SessionFeedView(
                        session: session,
                        sessionStore: sessionStore,
                        answerNamespace: morphs ? answerNamespace : nil
                    )
                } else {
                    Spacer()
                    FleetEmptyState(
                        hasMembers: hasMembers,
                        readHooklessAgentActivity: readHooklessAgentActivity,
                        jarNamespace: morphs ? jarNamespace : nil,
                        // Both empty-state actions are about hooks: land on Providers, not the Settings root.
                        onOpenSettings: openProviders
                    )
                }

                Spacer()

                if Self.shouldShowWorkingIndicator(
                    task: state.task,
                    hasPendingQuestions: !(effectiveSession?.pendingQuestions.isEmpty ?? true)
                ) {
                    HStack(spacing: 8 * panelScale) {
                        WorkingIndicatorView(
                            state: state,
                            workingVerb: currentSpinnerVerb,
                            workingSince: effectiveSession?.promptSubmitTime,
                            // Lime means alive; a waiting agent needs you, so its line takes the needs-you ink like the card above.
                            color: state.task == .waiting ? ThemeStore.shared.resolved.palette.needsYouInk : NightPalette.glowInk
                        )
                        // Waiting with no card: the panel was not told what is wanted, so it says where to look. A cloud session has no terminal.
                        if state.task == .waiting, let session = effectiveSession, session.devinCloudSession == nil {
                            PanelTextAction(title: "Answer in the terminal", role: .needsYou, size: .small) {
                                TerminalJumpService.shared.jump(to: session)
                            }
                        }
                    }
                }

                // Subagents inherit their parent's pane, so a shared pane can't tell who a reply is for.
                if let target = TerminalBackends.replyTarget(for: effectiveSession, among: sessionStore.sortedSessions) {
                    AgentReplyField(target: target, isBlocked: !(effectiveSession?.pendingQuestions.isEmpty ?? true))
                        .padding(.top, 6)
                } else if showsReplyUnavailableHint {
                    Text("Reply works in Herdr, tmux and WezTerm")
                        .panelFont(size: 10, weight: .medium)
                        .foregroundColor(TerminalColors.secondaryText)
                        .padding(.top, 6)
                        .transition(.opacity)
                }
            }
            // A card brings its own padding.
            .padding(.horizontal, layout.usesCards ? 0 : PanelMetrics.contentInset(panelScale: panelScale))
        }
        .onReceive(NotificationCenter.default.publisher(for: .notchDeckFocusReplyField)) { _ in
            // A reply field answers ⌘R itself; this is for the sessions that have none.
            guard Self.shouldShowReplyHint(
                hasSession: effectiveSession != nil,
                hasReplyTarget: TerminalBackends.replyTarget(for: effectiveSession, among: sessionStore.sortedSessions) != nil
            ) else { return }
            showReplyUnavailableHint()
        }
        .frame(maxWidth: .infinity, alignment: .topLeading)
    }

    /// The hint only explains a missing reply target for a selected session; with no session there is nothing to reply to.
    static func shouldShowReplyHint(hasSession: Bool, hasReplyTarget: Bool) -> Bool {
        hasSession && !hasReplyTarget
    }

    private func showReplyUnavailableHint() {
        AccessibilityNotification.Announcement(String(localized: "Reply works in Herdr, tmux and WezTerm")).post()
        withAnimation(Motion.select(ThemeStore.shared.resolved.motion, reduceMotion: reduceMotion)) { showsReplyUnavailableHint = true }
        replyHintDismissTask?.cancel()
        replyHintDismissTask = Task { @MainActor in
            try? await Task.sleep(for: .seconds(4))
            guard !Task.isCancelled else { return }
            withAnimation(Motion.select(ThemeStore.shared.resolved.motion, reduceMotion: reduceMotion)) { showsReplyUnavailableHint = false }
        }
    }

    static func questionResponseHint(for session: SessionData?) -> String? {
        guard let session else { return nil }
        if session.provider == .codex { return String(localized: "Reply directly in the Codex app or CLI") }
        // An expired card says so itself.
        guard session.capabilities.reportsWaits, session.pendingQuestionResponseContext == nil, session.expiredQuestionRequestId == nil else { return nil }
        return String(localized: "This one is answered in the terminal")
    }

    static func usageDetailDefaultProvider(
        requestedProvider: AgentProvider?,
        contextSession: SessionData?,
        lastUsedProvider: AgentProvider
    ) -> AgentProvider {
        requestedProvider ?? contextSession.flatMap { $0.provider.integration.usage == nil ? nil : $0.provider } ?? lastUsedProvider
    }

    static func runningHelpersHeaderText(count: Int, bundle: Bundle = .main) -> String {
        String(localized: "\(count) helpers running", bundle: bundle)
    }

    /// The chosen option morphs into its feed row only with full motion; Reduce Motion fades, Still swaps.
    private var morphs: Bool { !motionOff }

    /// The sleeping creature travels up into the strip on pop; Reduce Motion crossfades, Still swaps.
    private var jarAnimation: Animation? {
        let style = ThemeStore.shared.resolved.motion
        if style == .still { return nil }
        return reduceMotion ? .easeInOut(duration: 0.25) : Motion.pop(style, reduceMotion: isAnimationPaused)
    }

    private var revealsFlockGlow: Bool {
        CreatureSignature.revealsGlow(ThemeStore.shared.resolved)
    }

    private func revealFlockGlow() {
        guard !flockGlowRevealed else { return }
        if motionOff || isAnimationPaused || !revealsFlockGlow {
            flockGlowRevealed = true
        } else {
            withAnimation(.linear(duration: CreatureSignature.revealDuration)) { flockGlowRevealed = true }
        }
    }

}
