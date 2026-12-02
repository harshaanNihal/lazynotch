import AppKit
import SwiftUI

enum ActivityItem: Identifiable {
    case tool(SessionEvent)
    case assistant(AssistantMessage)

    var id: String {
        switch self {
        case .tool(let event): return "tool-\(event.id.uuidString)"
        case .assistant(let msg): return "assistant-\(msg.id)"
        }
    }

    var timestamp: Date {
        switch self {
        case .tool(let event): return event.timestamp
        case .assistant(let msg): return msg.timestamp
        }
    }
}

struct ExpandedPanelView: View {
    let sessionStore: SessionStore
    let usageService: ClaudeUsageService
    let codexUsageService: CodexUsageService
    let devinUsageService: DevinUsageService
    let usageDetailProvider: AgentProvider?
    /// The Claude account whose ring opened the usage page, which can differ from the session in view.
    let usageDetailClaudeAccountId: String?
    @Binding var showingSettings: Bool
    @Binding var settingsPath: [SettingsScreen]
    @Binding var showingSessionActivity: Bool
    @Binding var showingUsageDetail: Bool
    @Binding var auxPage: AuxPage?
    @Binding var isActivityCollapsed: Bool
    @Binding var hoveredSessionId: String?
    private let showGrassIsland = false
    @AppStorage(AppSettings.showGitBranchAndPullRequestKey) private var showGitBranchAndPullRequest = true
    @AppStorage(AppSettings.mainUsageBarPeriodKey) private var mainUsageBarPeriodRaw = MainUsageBarPeriod.session.rawValue
    @Environment(\.panelScale) private var panelScale
    // Reading it parses each agent's config files, so it's checked on appear rather than per render.
    @State private var hooksInstalled: Bool?
    @State private var mutedRepoRoots: Set<String> = MergeGuard.mutedRepoRoots()
    @State private var pendingLiveQuotaConfirmation: LiveQuotaProvider?

    static let compactHeaderClearance: CGFloat = 0
    static let compactFeedMaxHeight: CGFloat = 320
    static let defaultFeedMaxHeight: CGFloat = 200

    static func feedMaxHeight(mode: ExpandedPanelMode, panelScale: CGFloat) -> CGFloat {
        (mode == .compact ? compactFeedMaxHeight : defaultFeedMaxHeight) * panelScale
    }

    init(
        sessionStore: SessionStore,
        usageService: ClaudeUsageService,
        codexUsageService: CodexUsageService,
        devinUsageService: DevinUsageService,
        usageDetailProvider: AgentProvider?,
        usageDetailClaudeAccountId: String? = nil,
        showingSettings: Binding<Bool>,
        settingsPath: Binding<[SettingsScreen]>,
        showingSessionActivity: Binding<Bool>,
        showingUsageDetail: Binding<Bool>,
        auxPage: Binding<AuxPage?>,
        isActivityCollapsed: Binding<Bool>,
        hoveredSessionId: Binding<String?>
    ) {
        self.sessionStore = sessionStore
        self.usageService = usageService
        self.codexUsageService = codexUsageService
        self.devinUsageService = devinUsageService
        self.usageDetailProvider = usageDetailProvider
        self.usageDetailClaudeAccountId = usageDetailClaudeAccountId
        _showingSettings = showingSettings
        _settingsPath = settingsPath
        _showingSessionActivity = showingSessionActivity
        _showingUsageDetail = showingUsageDetail
        _auxPage = auxPage
        _isActivityCollapsed = isActivityCollapsed
        _hoveredSessionId = hoveredSessionId
    }

    private var panelMode: ExpandedPanelMode {
        NotchContentView.panelMode(
            showGrassIsland: showGrassIsland,
            isActivityCollapsed: isActivityCollapsed
        )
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

    /// The Claude usage for the account being looked at, else the most recently active one.
    private var claudeUsageService: ClaudeUsageService {
        ClaudeUsageServices.shared.service(forSession: usageContextSession) ?? usageService
    }

    private var claudeAccountUsages: [UsageDetailView.ClaudeAccountUsage] {
        let accounts = ClaudeAccountStore.shared
        return accounts.accounts.filter(\.isNotchiEnabled).map { account in
            let usageAccount = accounts.usageAccount(for: account)
            return UsageDetailView.ClaudeAccountUsage(
                id: account.id,
                name: account.name,
                color: account.color.color,
                usage: usageAccount == .default ? usageService : ClaudeUsageServices.shared.service(for: usageAccount),
                cost: ClaudeCostStores.shared.store(for: account)
            )
        }
    }

    private var claudeUsageAccountName: String? {
        ClaudeUsageServices.shared.accountName(forSession: usageContextSession)
    }

    private var usageDetailDefaultProvider: AgentProvider {
        Self.usageDetailDefaultProvider(
            requestedProvider: usageDetailProvider,
            contextSession: usageContextSession,
            lastUsedProvider: AppSettings.lastUsedAgentProvider
        )
    }

    /// Counted like the usage page does: accounts running notchi, else the default store.
    private var hasClaudeCostData: Bool {
        let accounts = claudeAccountUsages
        return accounts.isEmpty
            ? !CostHistoryStore.shared.buckets.isEmpty
            : accounts.contains { $0.cost?.buckets.isEmpty == false }
    }

    private var hasUsageDetailData: Bool {
        usageService.hasUsageData || claudeUsageService.hasUsageData
            || codexUsageService.hasUsageData || devinUsageService.hasUsageData
            || hasClaudeCostData || !CostHistoryStore.sharedCodex.buckets.isEmpty
            || !CostHistoryStore.sharedDevin.buckets.isEmpty
    }

    private var state: NotchiState {
        effectiveSession?.state ?? .idle
    }

    private var currentSpinnerVerb: String {
        effectiveSession?.currentSpinnerVerb ?? SpinnerVerbs.defaultVerb
    }

    private var showIndicator: Bool {
        state.task == .working || state.task == .compacting || state.task == .waiting
    }

    private var isShowingUsageDetail: Bool {
        showingUsageDetail && panelMode != .islandOnly
    }

    private var visibleAuxPage: AuxPage? {
        panelMode == .islandOnly ? nil : auxPage
    }

    /// The tabs sit over the sessions feed and the aux pages; usage detail and island-only have no room for them.
    private var showsPageTabs: Bool {
        panelMode != .islandOnly && (visibleAuxPage != nil || !isShowingUsageDetail)
    }

    private var hasActivity: Bool {
        guard let session = effectiveSession else { return false }
        return !session.recentEvents.isEmpty ||
               !session.recentAssistantMessages.isEmpty ||
               session.isProcessing ||
               showIndicator ||
               session.lastUserPrompt != nil ||
               session.lastUserPromptHasAttachments
    }

    private var unifiedActivityItems: [ActivityItem] {
        guard let session = effectiveSession else { return [] }
        let toolItems = session.recentEvents.map { ActivityItem.tool($0) }
        let messageItems = session.recentAssistantMessages.map { ActivityItem.assistant($0) }
        return (toolItems + messageItems).sorted { $0.timestamp < $1.timestamp }
    }

    private var shouldShowSessionPicker: Bool {
        sessionStore.activeSessionCount >= 2 && !showingSessionActivity
    }

    private var mainUsageBarPeriod: MainUsageBarPeriod {
        AppSettings.mainUsageBarPeriod(fromRaw: mainUsageBarPeriodRaw)
    }

    private var sharedUsageResetLabelPrefix: String? {
        Self.sharedUsageResetLabelPrefix(
            state: sharedUsageBarState,
            activeSessions: sessionStore.sortedSessions,
            requestedPeriod: mainUsageBarPeriod
        )
    }

    private var sharedUsageBarState: SharedUsageBarState? {
        let activeSessions = sessionStore.sortedSessions
        guard Self.shouldShowSharedUsageBar(
            contextSession: usageContextSession,
            activeSessions: activeSessions
        ) else {
            return nil
        }

        if activeSessions.isEmpty {
            return .noActiveSession
        }

        let includesClaude = Self.includesClaudeUsage(activeSessions: activeSessions)
        let includesCodex = Self.includesCodexUsage(activeSessions: activeSessions)
        let includesDevin = Self.includesDevinUsage(activeSessions: activeSessions)
        let period = mainUsageBarPeriod

        let claudeService = claudeUsageService
        let claudePeriod = Self.effectiveMainUsagePeriod(
            for: period,
            sessionUsage: claudeService.currentUsage,
            weeklyUsage: claudeService.currentWeeklyUsage
        )
        let claude = includesClaude ? SharedUsageBarState(
            provider: .claude,
            usage: Self.mainUsage(for: claudePeriod, sessionUsage: claudeService.currentUsage, weeklyUsage: claudeService.currentWeeklyUsage),
            isUsingExtraUsage: Self.mainUsageIsUsingExtraUsage(for: claudePeriod, isUsingExtraUsage: claudeService.isUsingExtraUsage),
            isFastMode: Self.claudeIsFastMode(activeSessions: activeSessions),
            isLoading: claudeService.isLoading,
            error: claudeService.error,
            statusMessage: claudeService.statusMessage,
            isStale: Self.mainUsageIsStale(
                for: claudePeriod,
                isUsageStale: claudeService.isUsageStale,
                isWeeklyUsageHeldOver: claudeService.isWeeklyUsageHeldOver
            ),
            recoveryAction: claudeService.recoveryAction,
            accountName: claudeUsageAccountName,
            period: claudePeriod
        ) : nil

        let codexPeriod = Self.effectiveMainUsagePeriod(
            for: period,
            sessionUsage: codexUsageService.currentUsage,
            weeklyUsage: codexUsageService.currentWeeklyUsage
        )
        let codex = includesCodex ? SharedUsageBarState(
            provider: .codex,
            usage: Self.mainUsage(
                for: codexPeriod,
                sessionUsage: codexUsageService.currentUsage,
                weeklyUsage: codexUsageService.currentWeeklyUsage
            ),
            isUsingExtraUsage: false,
            isLoading: false,
            error: nil,
            statusMessage: codexUsageService.hasUnlimitedCredits && codexUsageService.displayUsage == nil
                ? String(localized: "No spending cap") : nil,
            isStale: codexUsageService.isUsageStale,
            recoveryAction: .none,
            period: codexPeriod
        ) : nil

        let devinPeriod = Self.effectiveMainUsagePeriod(
            for: period,
            sessionUsage: devinUsageService.currentUsage,
            weeklyUsage: devinUsageService.currentWeeklyUsage
        )
        let devin = includesDevin ? SharedUsageBarState(
            provider: .devin,
            usage: Self.mainUsage(
                for: devinPeriod,
                sessionUsage: devinUsageService.currentUsage,
                weeklyUsage: devinUsageService.currentWeeklyUsage
            ),
            isUsingExtraUsage: false,
            isLoading: false,
            error: nil,
            statusMessage: nil,
            isStale: devinUsageService.isUsageStale,
            recoveryAction: .none,
            period: devinPeriod
        ) : nil

        return Self.sharedUsageBarState(
            contextSession: usageContextSession,
            claude: claude,
            codex: codex,
            devin: devin,
            lastUsedProvider: AppSettings.lastUsedAgentProvider,
            claudeUsageEnabled: claudeUsageService.isUsageEnabled,
            codexUsageEnabled: codexUsageService.isUsageEnabled
        )
    }

    private var primaryContentTransition: AnyTransition {
        .asymmetric(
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
        .asymmetric(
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
        GeometryReader { geometry in
            ZStack {
                if !showingSettings && SetupState.shared.isSetupShowing {
                    SetupView(sessionStore: sessionStore)
                        .frame(width: geometry.size.width)
                        .transition(primaryContentTransition)
                } else if !showingSettings {
                    VStack(alignment: .leading, spacing: 0) {
                        if showsPageTabs {
                            pageTabsHeader(geometry: geometry)
                                .transition(.opacity)
                        }

                        if visibleAuxPage == nil && !isShowingUsageDetail && !flockMembers.isEmpty {
                            FlockStrip(
                                members: flockMembers,
                                selectedId: showingSessionActivity ? sessionStore.selectedSessionId : nil,
                                onSelect: selectFlockMember
                            )
                            .padding(.horizontal, 12)
                            .transition(.opacity)
                        }

                        if visibleAuxPage == nil && !isShowingUsageDetail,
                           let bannerCollision = MergeGuard.bannerCollisions(from: activeCollisions, mutedRepoRoots: mutedRepoRoots).first {
                            collisionBanner(bannerCollision)
                                .padding(.horizontal, 12)
                                .padding(.bottom, 4)
                                .transition(.opacity)
                        }

                        if visibleAuxPage == nil && !isShowingUsageDetail && !SignalStore.shared.signals.isEmpty {
                            SignalPills(signals: SignalStore.shared.signals)
                                .padding(.horizontal, 12)
                                .padding(.bottom, 4)
                                .transition(.opacity)
                        }

                        ZStack {
                            if visibleAuxPage == .planner {
                                auxPageContent { PlannerView() }
                                    .transition(primaryContentTransition)
                            } else if visibleAuxPage == .clips {
                                auxPageContent { ClipsView() }
                                    .transition(primaryContentTransition)
                            } else if visibleAuxPage == .ask {
                                auxPageContent { AskView() }
                                    .transition(primaryContentTransition)
                            } else if visibleAuxPage == .dispatch {
                                auxPageContent { DispatchView() }
                                    .transition(primaryContentTransition)
                            } else if isShowingUsageDetail {
                                usageDetailContent(geometry: geometry)
                                    .transition(primaryContentTransition)
                            } else if shouldShowSessionPicker {
                                sessionPickerContent(geometry: geometry)
                                    .transition(primaryContentTransition)
                            } else {
                                activityContent(geometry: geometry)
                                    .transition(primaryContentTransition)
                            }
                        }
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)

                        if !isShowingUsageDetail && visibleAuxPage == nil {
                            LocalServiceLightsView()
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
                                        }
                                    },
                                    onCancel: {
                                        pendingLiveQuotaConfirmation = nil
                                    }
                                )
                                .padding(.horizontal, 12)
                                .padding(.bottom, 6)
                            } else {
                                sharedUsageBar
                                    .padding(.horizontal, 12)
                                    .padding(.bottom, 5)
                            }
                        }
                    }
                }

                if showingSettings {
                    PanelSettingsView(path: $settingsPath)
                        .frame(width: geometry.size.width)
                        .transition(settingsContentTransition)
                }
            }
        }
        .animation(.easeInOut(duration: 0.25), value: showingSettings)
        .animation(.easeInOut(duration: 0.25), value: SetupState.shared.isSetupShowing)
        .animation(.easeInOut(duration: 0.25), value: showingUsageDetail)
        .animation(.easeInOut(duration: 0.25), value: auxPage)
        .animation(.easeInOut(duration: 0.25), value: shouldShowSessionPicker)
        .animation(.easeInOut(duration: 0.25), value: showsPageTabs)
        .onChange(of: showingSettings) { _, isShowing in
            if !isShowing {
                settingsPath = []
            }
            if isShowing {
                showingUsageDetail = false
                auxPage = nil
                pendingLiveQuotaConfirmation = nil
            }
        }
    }

    @ViewBuilder
    private func headerClearanceSpacer(geometry: GeometryProxy) -> some View {
        switch panelMode {
        case .full:
            Spacer()
                .frame(height: geometry.size.height * 0.3)
                .allowsHitTesting(false)
        case .compact:
            Spacer()
                .frame(height: Self.compactHeaderClearance)
                .allowsHitTesting(false)
        case .islandOnly:
            Spacer()
                .allowsHitTesting(false)
        }
    }

    private func pageTabsHeader(geometry: GeometryProxy) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            headerClearanceSpacer(geometry: geometry)

            if panelMode == .full {
                Divider().background(Color.white.opacity(0.08))
            }

            PanelPageTabs(selection: visibleAuxPage, summary: flockSummary, onSelect: selectPage)
                .padding(.horizontal, 12)
                .padding(.top, 4)
        }
    }

    /// Guide words for the tab row: what the flock is doing right now.
    private var flockSummary: String? {
        let moods = flockMembers.map(\.mood)
        let needing = moods.filter { $0 == .needsYou }.count
        let busy = moods.filter { $0 == .working }.count
        let parts = [
            needing > 0 ? String(localized: "\(needing) needs you") : nil,
            busy > 0 ? String(localized: "\(busy) busy") : nil,
        ].compactMap { $0 }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }

    private var activeCollisions: [MergeGuard.Collision] {
        let snapshots: [MergeGuard.SessionSnapshot] = sessionStore.sortedSessions.map { session in
            let roots = GitBranchReader.roots(forRepositoryAt: session.cwd)
            return (
                id: session.id,
                repoRoot: roots?.repoRoot,
                worktreeRoot: roots?.worktreeRoot,
                touched: session.touchedFiles
            )
        }
        return MergeGuard.collisions(sessions: snapshots, now: Date())
    }

    private func collisionCaption(for sessionId: String, in collisions: [MergeGuard.Collision]) -> String? {
        if collisions.contains(where: { $0.severity == .file && $0.sessionIds.contains(sessionId) }) {
            return String(localized: "same file")
        }
        if collisions.contains(where: { $0.severity == .tree && $0.sessionIds.contains(sessionId) }) {
            return String(localized: "same tree")
        }
        return nil
    }

    private func collisionBanner(_ collision: MergeGuard.Collision) -> some View {
        HStack(spacing: 6) {
            Image(systemName: "link")
                .panelIcon(size: 10, weight: .semibold)
                .foregroundColor(TerminalColors.red)
            Text(MergeGuard.bannerTitle(for: collision))
                .panelFont(size: 11, weight: .medium)
                .foregroundColor(TerminalColors.red)
                .lineLimit(1)
                .truncationMode(.middle)
            Spacer(minLength: 6)
            Button(String(localized: "Show both")) {
                showCollidingSessions(collision.sessionIds)
            }
            .panelFont(size: 10, weight: .semibold)
            .foregroundColor(TerminalColors.primaryText)
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(Capsule().fill(NightPalette.well))
            .buttonStyle(.plain)
            .accessibilityLabel(String(localized: "Show both"))
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 5)
        .background(
            RoundedRectangle(cornerRadius: 6, style: .continuous)
                .fill(TerminalColors.red.opacity(0.12))
        )
        .contextMenu {
            if let repoRoot = collision.repoRoot {
                Button(String(localized: "Mute for this repo")) {
                    MergeGuard.muteRepo(repoRoot)
                    mutedRepoRoots.insert(repoRoot)
                }
            }
        }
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

    /// Hooked sessions first, then agents Herdr knows about that have no hooks of their own.
    private var flockMembers: [FlockMember] {
        let collisions = activeCollisions
        let hookedPanes = Set(sessionStore.sortedSessions.compactMap(\.herdrPaneId))
        let sessions = sessionStore.sortedSessions.map { session in
            FlockMember(
                id: session.id,
                title: sessionStore.displayTitle(for: session),
                mood: PetMood(task: session.state.task, isProcessing: session.isProcessing),
                startedAt: session.sessionStartTime,
                collision: collisionCaption(for: session.id, in: collisions)
            )
        }
        let herdrOnly = HerdrService.shared.unhookedAgents
            .filter { !hookedPanes.contains($0.paneId) }
            .map { agent in
                FlockMember(
                    id: "herdr:\(agent.paneId)",
                    title: Self.folderName(agent.cwd, fallback: agent.kind),
                    mood: agent.mood,
                    startedAt: nil,
                    caption: "\(agent.kind) · \(agent.mood.label)"
                )
            }
        let discovered = ProcessDiscoveryService.shared.agents.map { agent in
            FlockMember(
                id: "proc:\(agent.pid)",
                title: Self.folderName(agent.cwd, fallback: agent.name),
                mood: agent.mood,
                startedAt: nil,
                caption: agent.name,
                isUnhooked: true
            )
        }
        return sessions + herdrOnly + discovered
    }

    /// A creature's label is its folder; the agent's name goes in the caption so labels fit.
    static func folderName(_ cwd: String, fallback: String) -> String {
        let folder = (cwd as NSString).lastPathComponent
        return folder.isEmpty || folder == "/" ? fallback : folder
    }

    private func selectFlockMember(_ id: String) {
        if id.hasPrefix("herdr:") {
            HerdrService.shared.focus(paneId: String(id.dropFirst("herdr:".count)))
        } else if id.hasPrefix("proc:"), let pid = pid_t(id.dropFirst("proc:".count)) {
            TerminalJumpService.shared.jump(toProcess: pid)
        } else {
            selectFlockSession(id)
        }
    }

    private func selectFlockSession(_ sessionId: String) {
        auxPage = nil
        showingUsageDetail = false
        if let session = sessionStore.selectSession(matchingStableId: sessionId) {
            TerminalJumpService.shared.jump(to: session)
        }
        showingSessionActivity = true
    }

    private func selectPage(_ page: AuxPage?) {
        guard page != auxPage else { return }
        HapticService.shared.playNavigationTap()
        if page != nil {
            showingSessionActivity = false
        }
        auxPage = page
    }

    @ViewBuilder
    private func sessionPickerContent(geometry: GeometryProxy) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            if !showsPageTabs {
                headerClearanceSpacer(geometry: geometry)
            }

            VStack(alignment: .leading, spacing: 0) {
                if panelMode != .islandOnly {
                    approveAllSafeButton
                    SessionListView(
                        sessions: sessionStore.sortedSessions,
                        titleForSession: { session in
                            sessionStore.displayTitle(for: session)
                        },
                        selectedSessionId: sessionStore.selectedSessionId,
                        hoveredSessionId: $hoveredSessionId,
                        onSelectSession: { sessionId in
                            if let session = sessionStore.selectSession(matchingStableId: sessionId) {
                                TerminalJumpService.shared.jump(to: session)
                            }
                            showingSessionActivity = true
                        },
                        onDeleteSession: { sessionId in
                            NotchiStateMachine.shared.dismissSession(matchingStableId: sessionId)
                        }
                    )
                }

                Spacer()
            }
            .padding(.horizontal, 12)
        }
        .frame(maxWidth: .infinity, alignment: .topLeading)
    }

    @ViewBuilder
    private func usageDetailContent(geometry: GeometryProxy) -> some View {
        let headerClearance: CGFloat = switch panelMode {
        case .full: geometry.size.height * 0.3
        case .compact: Self.compactHeaderClearance
        case .islandOnly: 8
        }
        VStack(spacing: 0) {
            Spacer()
                .frame(height: headerClearance)
                .allowsHitTesting(false)

            UsageDetailView(
                claudeUsage: usageService,
                codexUsage: codexUsageService,
                devinUsage: devinUsageService,
                costStore: CostHistoryStore.shared,
                codexCostStore: CostHistoryStore.sharedCodex,
                devinCostStore: CostHistoryStore.sharedDevin,
                defaultProvider: usageDetailDefaultProvider,
                claudeAccounts: claudeAccountUsages,
                // Opens on the account whose ring or usage bar led here.
                initialClaudeAccountId: usageDetailClaudeAccountId
                    ?? ClaudeUsageServices.shared.account(forSession: usageContextSession)?.id
            )
            .padding(.horizontal, 12)
            .padding(.top, 8)
            .padding(.bottom, 12)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    /// Aux pages only show beside the tabs, which already clear the header.
    private func auxPageContent<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        content()
            .padding(.horizontal, 12)
            .padding(.top, 8)
            .padding(.bottom, 12)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    @ViewBuilder
    private func activityContent(geometry: GeometryProxy) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            if !showsPageTabs {
                headerClearanceSpacer(geometry: geometry)
            }

            VStack(alignment: .leading, spacing: 0) {
                if hasActivity {
                    if panelMode != .compact && !showsPageTabs {
                        Divider().background(Color.white.opacity(0.08))
                    }
                    activitySection
                } else if panelMode != .islandOnly {
                    Spacer()
                    emptyState
                }

                if panelMode != .islandOnly {
                    Spacer()
                }

                if showIndicator && panelMode != .islandOnly {
                    WorkingIndicatorView(
                        state: state,
                        workingVerb: currentSpinnerVerb,
                        workingSince: effectiveSession?.promptSubmitTime,
                        color: NightPalette.glow
                    )
                }

                // Subagents inherit their parent's pane, so a shared pane can't tell who a reply is for.
                if panelMode != .islandOnly,
                   let target = TerminalBackends.replyTarget(for: effectiveSession, among: sessionStore.sortedSessions) {
                    AgentReplyField(target: target)
                        .padding(.top, 6)
                }
            }
            .padding(.horizontal, 12)
        }
        .frame(maxWidth: .infinity, alignment: .topLeading)
    }

    private func hasUnlimitedUsage(provider: AgentProvider) -> Bool {
        switch provider {
        case .codex: codexUsageService.hasUnlimitedCredits
        case .devin: devinUsageService.hasNoQuota
        case .claude: false
        }
    }

    @ViewBuilder
    private var sharedUsageBar: some View {
        if let state = sharedUsageBarState {
            UsageBarView(
                usage: state.usage,
                hasUnlimitedCredits: state.isProviderSpecific && hasUnlimitedUsage(provider: state.provider),
                unlimitedLabel: state.provider == .devin ? devinUsageService.noQuotaLabel : String(localized: "No spending cap"),
                isUsingExtraUsage: state.isUsingExtraUsage,
                isFastMode: state.isFastMode,
                isLoading: state.isLoading,
                error: state.error,
                statusMessage: state.statusMessage,
                isStale: state.isStale,
                recoveryAction: state.recoveryAction,
                label: state.label,
                resetLabelPrefix: sharedUsageResetLabelPrefix,
                paceKey: state.provider == .claude ? UsagePaceStore.claudeKey(for: claudeUsageService) : state.provider.rawValue,
                compact: !shouldShowSessionPicker && panelMode == .islandOnly,
                isEnabled: state.isProviderSpecific
                    ? Self.sharedUsageBarIsEnabled(
                        provider: state.provider,
                        appUsageEnabled: claudeUsageService.isUsageEnabled,
                        codexUsageEnabled: codexUsageService.isUsageEnabled
                    )
                    : true,
                connectPrompt: state.provider == .codex ? "Tap to show Codex usage" : "Tap to show Claude usage",
                onConnect: connectHandler(for: state),
                onRetry: state.provider == .claude && state.isProviderSpecific ? { claudeUsageService.retryNow() } : nil,
                onOpenDetail: hasUsageDetailData ? {
                    withAnimation(.spring(response: 0.35, dampingFraction: 0.85)) {
                        isActivityCollapsed = false
                        showingUsageDetail = true
                    }
                } : nil
            )
        }
    }

    private func connectHandler(for state: SharedUsageBarState) -> (() -> Void)? {
        guard state.isProviderSpecific else { return nil }
        switch state.provider {
        case .claude:
            return {
                if AppSettings.isUsageEnabled {
                    ClaudeUsageServices.shared.connectAndStartPolling()
                } else {
                    pendingLiveQuotaConfirmation = .claude
                }
            }
        case .codex:
            return {
                if AppSettings.isCodexUsageEnabled {
                    CodexUsageService.shared.connectAndStartPolling()
                } else {
                    pendingLiveQuotaConfirmation = .codex
                }
            }
        case .devin:
            return nil
        }
    }

    static func questionResponseHint(for session: SessionData?) -> String? {
        guard session?.provider == .codex else { return nil }
        return String(localized: "Reply directly in the Codex app or CLI")
    }

    static func usageDetailDefaultProvider(
        requestedProvider: AgentProvider?,
        contextSession: SessionData?,
        lastUsedProvider: AgentProvider
    ) -> AgentProvider {
        requestedProvider ?? contextSession?.provider ?? lastUsedProvider
    }

    private var activitySection: some View {
        VStack(alignment: .leading, spacing: 0) {
            if panelMode != .islandOnly {
                let activityItems = unifiedActivityItems
                VStack(alignment: .leading, spacing: 0) {
                    HStack {
                        if let session = effectiveSession {
                            MorphingText(
                                text: sessionStore.displaySessionLabel(for: session),
                                fontSize: 11,
                                fontWeight: .medium,
                                color: TerminalColors.secondaryText
                            )
                            .layoutPriority(1)
                            if showGitBranchAndPullRequest, let branch = session.gitBranch {
                                GitBranchLabel(branch: branch)
                                if let pullRequest = session.gitPullRequest {
                                    GitPullRequestLabel(pullRequest: pullRequest)
                                        .layoutPriority(1)
                                }
                            }
                        }

                        Spacer()

                        if let session = effectiveSession, let contextTokens = session.contextTokens {
                            ContextUsageRing(
                                usage: ContextUsage(usedTokens: contextTokens, windowTokens: session.contextWindowTokens)
                            )
                        }

                        if let session = effectiveSession, let mode = session.currentModeDisplay {
                            ModeBadgeView(mode: mode, rawMode: session.permissionMode)
                        }

                        if let session = effectiveSession, let diffSummary = session.diffSummary {
                            Button {
                                let folder = GitBranchReader.worktreeRoot(forRepositoryAt: session.cwd) ?? session.cwd
                                NSWorkspace.shared.activateFileViewerSelecting([URL(fileURLWithPath: folder, isDirectory: true)])
                            } label: {
                                Text(diffSummary.badgeText)
                                    .panelFont(size: 10, weight: .medium) { $0.monospacedDigit() }
                                    .foregroundColor(TerminalColors.secondaryText)
                                    .padding(.horizontal, 6)
                                    .padding(.vertical, 2)
                                    .background(Capsule().fill(NightPalette.well))
                                    .lineLimit(1)
                                    .fixedSize()
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel(diffSummary.badgeText)
                        }

                        if let session = effectiveSession,
                           session.provider == .claude,
                           session.task == .idle,
                           !session.isProcessing {
                            TimelineView(.periodic(from: .now, by: 1)) { context in
                                if let seconds = Guardrails.cacheSecondsLeft(lastActivity: session.lastActivity, now: context.date) {
                                    let mins = seconds / 60
                                    let secs = seconds % 60
                                    Text(String(format: "cache warm %d:%02d", mins, secs))
                                        .panelFont(size: 10, weight: .medium, design: .monospaced)
                                        .foregroundColor(seconds < 60 ? NightPalette.glow : TerminalColors.secondaryText)
                                        .lineLimit(1)
                                        .accessibilityLabel(Text("Prompt cache warm \(mins) minutes \(secs) seconds"))
                                }
                            }
                        }
                    }
                    .padding(.top, 8)
                    .padding(.bottom, 10)

                    ScrollViewReader { proxy in
                        ScrollView(showsIndicators: false) {
                            VStack(alignment: .leading, spacing: 0) {
                                if effectiveSession?.lastUserPrompt != nil ||
                                    effectiveSession?.lastUserPromptHasAttachments == true {
                                    UserPromptBubbleView(
                                        text: effectiveSession?.lastUserPrompt,
                                        hasOtherAttachments: effectiveSession?.lastUserPromptHasOtherAttachments == true,
                                        imageAttachments: effectiveSession?.lastUserPromptImageAttachments ?? []
                                    )
                                    .padding(.bottom, 8)
                                }

                                ForEach(activityItems) { item in
                                    switch item {
                                    case .tool(let event):
                                        ActivityRowView(event: event)
                                            .id(item.id)
                                    case .assistant(let message):
                                        AssistantTextRowView(message: message) { isExpanded in
                                            scrollActivityItem(
                                                item.id,
                                                expanded: isExpanded,
                                                proxy: proxy
                                            )
                                        }
                                            .id(item.id)
                                    }
                                }

                                let questions = effectiveSession?.pendingQuestions ?? []
                                if !questions.isEmpty {
                                    approveAllSafeButton
                                    let questionProvider = effectiveSession?.provider ?? .claude
                                    let permissionRisk = effectiveSession?.pendingQuestionResponseContext?.permissionRiskClassification(
                                        fallbackCwd: effectiveSession?.cwd ?? ""
                                    )
                                    let submitAnswers: (([Int: Int], [Int: String]) -> Bool)? =
                                        effectiveSession?.pendingQuestionResponseContext == nil ? nil : { selectedOptionIndexesByQuestion, customAnswersByQuestion in
                                            guard let sessionKey = effectiveSession?.sessionKey else { return false }
                                            return sessionStore.answerPendingQuestions(
                                                in: sessionKey,
                                                selectedOptionIndexesByQuestion: selectedOptionIndexesByQuestion,
                                                customAnswersByQuestion: customAnswersByQuestion
                                            )
                                        }
                                    QuestionPromptView(
                                        questions: questions,
                                        provider: questionProvider,
                                        responseHint: Self.questionResponseHint(for: effectiveSession),
                                        permissionRisk: permissionRisk,
                                        onSubmitAnswers: submitAnswers
                                    )
                                    .id("question-prompt")
                                }
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        .frame(maxHeight: Self.feedMaxHeight(mode: panelMode, panelScale: panelScale))
                        .onAppear {
                            if effectiveSession?.pendingQuestions.isEmpty == false {
                                scrollToQuestionPrompt(proxy: proxy)
                            } else if let lastItem = activityItems.last {
                                proxy.scrollTo(lastItem.id, anchor: .bottom)
                            }
                        }
                        .onChange(of: activityItems.last?.id) { _, newId in
                            if let id = newId {
                                withAnimation(.easeOut(duration: 0.2)) {
                                    proxy.scrollTo(id, anchor: .bottom)
                                }
                            }
                        }
                        .onChange(of: effectiveSession?.pendingQuestions.count) { _, count in
                            if let count, count > 0 {
                                scrollToQuestionPrompt(proxy: proxy)
                            }
                        }
                    }

                }
                .transition(.opacity)
            }
        }
    }

    private var approvableSafePermissionCount: Int {
        SessionStore.approvableSafePermissionSessions(from: sessionStore.sortedSessions).count
    }

    @ViewBuilder
    private var approveAllSafeButton: some View {
        let count = approvableSafePermissionCount
        if count > 0 {
            Button {
                let approved = sessionStore.approveAllSafePermissionRequests()
                if approved > 0 {
                    HapticService.shared.playNavigationTap()
                }
            } label: {
                HStack(spacing: 5) {
                    Image(systemName: "checkmark.shield")
                        .panelIcon(size: 10, weight: .semibold)
                    Text("Approve \(count) read-only")
                        .panelFont(size: 11, weight: .medium) { $0.monospacedDigit() }
                }
                .foregroundColor(NightPalette.glow)
                .padding(.horizontal, 10)
                .frame(height: 24 * panelScale)
                .background(Capsule().fill(NightPalette.glow.opacity(0.14)))
                .contentShape(Capsule())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(String(localized: "Approve \(count) read-only"))
            .padding(.bottom, 6)
        }
    }

    private var emptyState: some View {
        VStack(spacing: 8) {
            // onAppear runs before the first frame, so this is set by the time anything draws.
            if let hooksInstalled {
                let presenceOnly = hooksInstalled && !flockMembers.isEmpty
                let title = presenceOnly
                    ? String(localized: "No hooked activity yet")
                    : hooksInstalled ? String(localized: "Waiting for activity") : String(localized: "Hooks not installed")
                let subtitle = presenceOnly
                    ? String(localized: "Agents without hooks show presence only. Click one to jump to its terminal.")
                    : hooksInstalled
                    ? String(localized: "Start Claude Code, Codex or Devin to begin tracking")
                    : String(localized: "Open settings to set up Claude Code, Codex or Devin integration")

                MorphingText(
                    text: title,
                    fontSize: 14,
                    fontWeight: .medium,
                    color: TerminalColors.secondaryText,
                    alignment: .center
                )
                MorphingText(
                    text: subtitle,
                    fontSize: 12,
                    color: TerminalColors.dimmedText,
                    alignment: .center,
                    lineLimit: 2
                )
            }
        }
        .frame(maxWidth: .infinity)
        .onAppear(perform: refreshHooksInstalled)
        // Forget it while hidden, so the next appearance doesn't morph from a stale title.
        .onDisappear { hooksInstalled = nil }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            refreshHooksInstalled()
        }
        .onReceive(NotificationCenter.default.publisher(for: .notchiLaunchHookInstallDidFinish)) { _ in
            refreshHooksInstalled()
        }
    }

    private func refreshHooksInstalled() {
        hooksInstalled = IntegrationCoordinator.shared.hasAnyInstalledHooks()
    }

    private func scrollActivityItem(_ id: String, expanded: Bool, proxy: ScrollViewProxy) {
        Task { @MainActor in
            await Task.yield()
            let anchor: UnitPoint = expanded ? .top : .bottom
            withAnimation(.easeInOut(duration: 0.22)) {
                proxy.scrollTo(id, anchor: anchor)
            }
        }
    }

    private func scrollToQuestionPrompt(proxy: ScrollViewProxy) {
        Task { @MainActor in
            await Task.yield()
            withAnimation(.easeOut(duration: 0.2)) {
                proxy.scrollTo("question-prompt", anchor: .bottom)
            }
        }
    }
}
