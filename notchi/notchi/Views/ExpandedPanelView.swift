import AppKit
import SwiftUI

enum ActivityItem: Identifiable {
    case tool(SessionEvent)
    case assistant(AssistantMessage)
    case answer(SessionAnswer)

    var id: String {
        switch self {
        case .tool(let event): return "tool-\(event.id.uuidString)"
        case .assistant(let msg): return "assistant-\(msg.id)"
        case .answer(let answer): return answer.id
        }
    }

    var timestamp: Date {
        switch self {
        case .tool(let event): return event.timestamp
        case .assistant(let msg): return msg.timestamp
        case .answer(let answer): return answer.timestamp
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
    @Binding var hoveredSessionId: String?
    @AppStorage(AppSettings.showGitBranchAndPullRequestKey) private var showGitBranchAndPullRequest = true
    @AppStorage(AppSettings.mainUsageBarPeriodKey) private var mainUsageBarPeriodRaw = MainUsageBarPeriod.session.rawValue
    @AppStorage(AppSettings.showHooklessAgentsKey) private var showHooklessAgents = true
    @AppStorage(AppSettings.readHooklessAgentActivityKey) private var readHooklessAgentActivity = false
    @Environment(\.panelScale) private var panelScale
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.isAnimationPaused) private var isAnimationPaused
    @State private var feedEdges = FeedEdges()
    // Reading it parses each agent's config files, so it's checked on appear rather than per render.
    @State private var hooksInstalled: Bool?
    @State private var mutedRepoRoots: Set<String> = MergeGuard.mutedRepoRoots()
    @State private var pendingLiveQuotaConfirmation: LiveQuotaProvider?
    @State private var selectedHooklessMemberId: String?
    /// Night's glows start covered when the panel opens and come up once the strip appears.
    @State private var flockGlowRevealed = false
    /// The card's chosen option and the feed row it becomes share this.
    @Namespace private var answerNamespace
    /// Bumped by each answer sent from the card; switching sessions also changes the last answer, so it can't drive this.
    @State private var sentAnswers = 0
    /// The empty state's sleeping creature and the strip's first column share this.
    @Namespace private var jarNamespace
    /// The hatched creature in Dispatch's status line and its column in the strip share this.
    @Namespace private var hatchNamespace
    /// Bumped when the pointer enters the collision banner, so the two creatures it names hop.
    @State private var tetherHop = 0

    static let compactFeedMaxHeight: CGFloat = 320

    static func feedMaxHeight(panelScale: CGFloat) -> CGFloat {
        compactFeedMaxHeight * panelScale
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
            || AntigravityUsageStore.shared.isShown
    }

    private var state: NotchiState {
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
        showingUsageDetail
    }

    private var visibleAuxPage: AuxPage? {
        // Dispatch is the Rewrite page's agent mode now; the old page id still lands there.
        auxPage == .dispatch ? .ask : auxPage
    }

    /// The tabs sit over the sessions feed and the aux pages; usage detail has no room for them.
    private var showsPageTabs: Bool {
        visibleAuxPage != nil || !isShowingUsageDetail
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
        let answerItems = session.recentAnswers.map { ActivityItem.answer($0) }
        return (toolItems + messageItems + answerItems).sorted { $0.timestamp < $1.timestamp }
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

        let state = Self.sharedUsageBarState(
            contextSession: usageContextSession,
            claude: claude,
            codex: codex,
            devin: devin,
            lastUsedProvider: AppSettings.lastUsedAgentProvider,
            claudeUsageEnabled: claudeUsageService.isUsageEnabled,
            codexUsageEnabled: codexUsageService.isUsageEnabled
        )
        guard let note = Self.tightestWindowNote(for: state, tightest: tightestUsageWindow) else { return state }
        return state?.withStatusMessage(note)
    }

    /// The same window the closed-notch ring shows.
    private var tightestUsageWindow: UsageWindow? {
        guard AppSettings.isUsageEnabled else { return nil }
        let claude = claudeAccountUsages.map(\.usage)
        return UsageWindow.tightest(
            UsageWindow.all(
                claude: claude.isEmpty ? [usageService] : claude,
                codex: codexUsageService,
                devin: devinUsageService,
                antigravity: AntigravityUsageStore.shared
            ),
            preferring: AppSettings.lastUsedAgentProvider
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
        // Built once per pass: each read sorts the sessions and walks their git roots.
        let collisions = activeCollisions
        let members = makeFlockMembers(collisions: collisions)
        let banners = MergeGuard.bannerCollisions(from: collisions, mutedRepoRoots: mutedRepoRoots)
        return GeometryReader { geometry in
            ZStack {
                if !showingSettings && SetupState.shared.isSetupShowing {
                    SetupView(sessionStore: sessionStore)
                        .frame(width: geometry.size.width)
                        .transition(primaryContentTransition)
                } else if !showingSettings {
                    VStack(alignment: .leading, spacing: 0) {
                        if showsPageTabs {
                            pageTabsHeader(members: members)
                                .transition(.opacity)
                        }

                        if visibleAuxPage == nil && !isShowingUsageDetail && !members.isEmpty {
                            FlockStrip(
                                members: members,
                                selectedId: selectedFlockMemberId,
                                onSelect: selectFlockMember,
                                jarNamespace: morphs ? jarNamespace : nil,
                                tether: banners.first.flatMap { $0.severity == .file ? $0.sessionIds : nil } ?? [],
                                hop: tetherHop
                            )
                            .modifier(GlowRevealModifier(progress: flockGlowRevealed || !revealsFlockGlow ? 1 : 0))
                            .onAppear(perform: revealFlockGlow)
                            .padding(.horizontal, 12)
                            .transition(.opacity)

                            if !QuietFocus.shared.held.isEmpty || !QuietFocus.shared.summary.isEmpty {
                                QuietFocusPill()
                                    .frame(maxWidth: .infinity)
                                    .padding(.bottom, 4)
                                    .transition(.opacity)
                            }
                        }

                        if visibleAuxPage == nil && !isShowingUsageDetail,
                           let bannerCollision = banners.first {
                            collisionBanner(bannerCollision, moreCount: banners.count - 1)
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
                                    .onAppear(perform: openDispatchAsAgentMode)
                            } else if isShowingUsageDetail {
                                usageDetailContent
                                    .transition(primaryContentTransition)
                            } else if let hooklessTarget = selectedHooklessTarget {
                                HooklessAgentDetailView(target: hooklessTarget) {
                                    selectedHooklessMemberId = nil
                                }
                                .id(hooklessTarget.memberId)
                                .padding(.horizontal, 12)
                                .transition(primaryContentTransition)
                            } else if shouldShowSessionPicker {
                                sessionPickerContent
                                    .transition(primaryContentTransition)
                            } else {
                                activityContent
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
                    // One transaction for the strip and everything it pushes, so the layout moves with the pet.
                    .animation(
                        Motion.pop(ThemeStore.shared.resolved.motion, reduceMotion: reduceMotion || isAnimationPaused),
                        value: Self.needsYouIds(members)
                    )
                    .animation(jarAnimation, value: members.isEmpty)
                }

                if showingSettings {
                    PanelSettingsView(path: $settingsPath)
                        .frame(width: geometry.size.width)
                        .transition(settingsContentTransition)
                }
            }
        }
        .animation(layoutEase, value: showingSettings)
        .animation(layoutEase, value: SetupState.shared.isSetupShowing)
        .animation(layoutEase, value: showingUsageDetail)
        .animation(DispatchStore.shared.flightActive ? jarAnimation : Motion.select(ThemeStore.shared.resolved.motion, reduceMotion: reduceMotion), value: auxPage)
        .environment(\.hatchNamespace, morphs ? hatchNamespace : nil)
        .animation(layoutEase, value: shouldShowSessionPicker)
        .animation(layoutEase, value: selectedHooklessTarget?.memberId)
        .animation(layoutEase, value: showsPageTabs)
        .onChange(of: showingSettings) { _, isShowing in
            if !isShowing {
                settingsPath = []
            }
            if isShowing {
                showingUsageDetail = false
                auxPage = nil
                pendingLiveQuotaConfirmation = nil
                selectedHooklessMemberId = nil
            }
        }
        .onChange(of: auxPage) { _, page in
            if page != nil { selectedHooklessMemberId = nil }
            openDispatchAsAgentMode()
        }
        .onChange(of: showingUsageDetail) { _, showing in
            if showing { selectedHooklessMemberId = nil }
        }
        .onChange(of: showingSessionActivity) { _, showing in
            if showing { selectedHooklessMemberId = nil }
        }
        .onChange(of: readHooklessAgentActivity) { _, enabled in
            if !enabled { selectedHooklessMemberId = nil }
        }
        .onChange(of: showHooklessAgents) { _, shown in
            if !shown { selectedHooklessMemberId = nil }
        }
        .onChange(of: selectedHooklessTarget) { _, target in
            if target == nil, selectedHooklessMemberId != nil {
                selectedHooklessMemberId = nil
            }
        }
    }

    private func pageTabsHeader(members: [FlockMember]) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            PanelPageTabs(
                selection: visibleAuxPage,
                summary: flockSummary(members),
                needsYouCount: members.filter { $0.mood == .needsYou }.count,
                onSelect: selectPage
            )
                .padding(.horizontal, 12)
                .padding(.top, 4)
        }
    }

    /// Guide words for the tab row: what the flock is doing right now.
    private func flockSummary(_ members: [FlockMember]) -> String? {
        let moods = members.map(\.mood)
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

    private func collisionCaption(for sessionId: String, in collisions: [MergeGuard.Collision]) -> (long: String, short: String)? {
        if collisions.contains(where: { $0.severity == .file && $0.sessionIds.contains(sessionId) }) {
            return (String(localized: "same file"), String(localized: "file", comment: "Short form of 'same file' for a narrow column."))
        }
        if collisions.contains(where: { $0.severity == .tree && $0.sessionIds.contains(sessionId) }) {
            return (String(localized: "same tree"), String(localized: "tree", comment: "Short form of 'same tree' for a narrow column."))
        }
        return nil
    }

    private func collisionBanner(_ collision: MergeGuard.Collision, moreCount: Int) -> some View {
        let showBothShape = RoundedRectangle(cornerRadius: themedRadius(10), style: .continuous)
        let bannerTitle = Text(MergeGuard.bannerTitle(for: collision, fileNameOnly: true))
            .panelFont(size: 11, weight: .medium)
            .foregroundColor(TerminalColors.primaryText)
            .lineLimit(1)
            .truncationMode(.middle)

        return HStack(spacing: 6) {
            Image(systemName: "link")
                .panelIcon(size: 10, weight: .semibold)
                .foregroundColor(TerminalColors.red)
            if let filePath = collision.filePath, !filePath.isEmpty {
                bannerTitle
                    .help(SetupState.abbreviatingHomeInText(filePath))
            } else {
                bannerTitle
            }
            if moreCount > 0 {
                Text("+\(moreCount) more")
                    .panelFont(size: 10, weight: .medium)
                    .foregroundColor(TerminalColors.secondaryText)
                    .lineLimit(1)
                    .fixedSize()
            }
            Spacer(minLength: 6)
            Button(String(localized: "Show both")) {
                showCollidingSessions(collision.sessionIds)
            }
            .panelFont(size: 10, weight: .semibold)
            .foregroundColor(TerminalColors.primaryText)
            .padding(.horizontal, 8 * panelScale)
            .padding(.vertical, 3 * panelScale)
            .background(showBothShape.fill(TerminalColors.primaryText.opacity(0.14)))
            .contentShape(showBothShape)
            .buttonStyle(.plain)
            .accessibilityLabel(String(localized: "Show both"))
            if let repoRoot = collision.repoRoot {
                Menu {
                    Button(String(localized: "Mute for this repo")) {
                        MergeGuard.muteRepo(repoRoot)
                        mutedRepoRoots.insert(repoRoot)
                    }
                } label: {
                    Image(systemName: "ellipsis")
                        .panelIcon(size: 10, weight: .semibold)
                        .foregroundColor(TerminalColors.secondaryText)
                        .frame(width: 20 * panelScale, height: 20 * panelScale)
                        .contentShape(Rectangle())
                }
                .menuStyle(.borderlessButton)
                .menuIndicator(.hidden)
                .fixedSize()
                .accessibilityLabel(String(localized: "More options"))
            }
        }
        .padding(.horizontal, 8 * panelScale)
        .padding(.vertical, 5 * panelScale)
        .background(
            RoundedRectangle(cornerRadius: themedRadius(6), style: .continuous)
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
        .onHover { if $0 { tetherHop += 1 } }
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
        return showingSessionActivity ? sessionStore.selectedSessionId : nil
    }

    private var selectedHooklessTarget: HooklessAgentTarget? {
        guard showHooklessAgents, readHooklessAgentActivity, let id = selectedHooklessMemberId else {
            return nil
        }
        if id.hasPrefix("herdr:") {
            let paneId = String(id.dropFirst("herdr:".count))
            let hookedPanes = Set(sessionStore.sortedSessions.compactMap(\.herdrPaneId))
            guard !hookedPanes.contains(paneId),
                  let agent = HerdrService.shared.unhookedAgents.first(where: { $0.paneId == paneId }),
                  let activity = ProcessDiscoveryService.shared.activity(for: agent) else {
                return nil
            }
            return .herdr(
                paneId: agent.paneId,
                kind: agent.kind,
                cwd: agent.cwd,
                mood: activity.mood ?? agent.mood,
                activity: activity
            )
        } else if id.hasPrefix("proc:"), let pid = pid_t(id.dropFirst("proc:".count)) {
            guard let agent = ProcessDiscoveryService.shared.agents.first(where: { $0.pid == pid }),
                  let activity = agent.activity else {
                return nil
            }
            return .process(
                pid: agent.pid,
                name: agent.name,
                cwd: agent.cwd,
                mood: activity.mood ?? agent.mood,
                activity: activity
            )
        }
        return nil
    }

    private struct FeedEdges: Equatable {
        var top = false
        var bottom = false
    }

    private static func needsYouIds(_ members: [FlockMember]) -> [String] {
        members.filter { $0.mood == .needsYou }.map(\.id).sorted()
    }

    /// Needs-you agents first, then hooked sessions, Herdr-only agents, and discovered processes.
    private var flockMembers: [FlockMember] { makeFlockMembers(collisions: activeCollisions) }

    private func makeFlockMembers(collisions: [MergeGuard.Collision]) -> [FlockMember] {
        let hookedPanes = Set(sessionStore.sortedSessions.compactMap(\.herdrPaneId))
        let sessions = sessionStore.stableSessions.map { session in
            FlockMember(
                id: session.id,
                title: sessionStore.shortLabel(for: session),
                mood: PetMood(task: session.state.task, isProcessing: session.isProcessing),
                startedAt: session.sessionStartTime,
                waitingSince: session.waitingSince,
                mascotSlot: MascotSlot(session.provider),
                emotion: session.mascotEmotion,
                compacting: session.task == .compacting,
                collision: collisionCaption(for: session.id, in: collisions)?.long,
                collisionShort: collisionCaption(for: session.id, in: collisions)?.short,
                helperCount: session.runningHelpers.count,
                planFraction: session.planProgress?.fraction,
                plan: session.planProgress
            )
        }
        let herdrOnly = Self.herdrFlockMembers(
            agents: HerdrService.shared.unhookedAgents,
            hookedPanes: hookedPanes,
            showHooklessAgents: showHooklessAgents,
            activityForAgent: { agent in
                readHooklessAgentActivity ? ProcessDiscoveryService.shared.activity(for: agent) : nil
            }
        )
        let discovered: [FlockMember] = showHooklessAgents
            ? ProcessDiscoveryService.shared.agents.map { agent in
                Self.discoveredFlockMember(
                    agent: agent,
                    activity: readHooklessAgentActivity ? agent.activity : nil
                )
            }
            : []
        return Self.ordered(sessions + herdrOnly + discovered)
    }

    static func herdrFlockMembers(
        agents: [HerdrAgent],
        hookedPanes: Set<String>,
        showHooklessAgents: Bool,
        activityForAgent: (HerdrAgent) -> HooklessActivity? = { _ in nil }
    ) -> [FlockMember] {
        guard showHooklessAgents else { return [] }
        return agents
            .filter { !hookedPanes.contains($0.paneId) }
            .compactMap { agent in
                let activity = activityForAgent(agent)
                if HerdrService.hookedKinds.contains(agent.kind), activity == nil {
                    return nil
                }
                return herdrFlockMember(agent: agent, activity: activity)
            }
    }

    static func herdrFlockMember(agent: HerdrAgent, activity: HooklessActivity?) -> FlockMember {
        let mood = activity?.mood ?? agent.mood
        // The creature already shows the mood, so the caption names the model or agent: it fits a 75pt column.
        let caption = activity?.shortModelName ?? agent.kind
        return FlockMember(
            id: "herdr:\(agent.paneId)",
            title: hooklessFlockTitle(activity: activity, cwd: agent.cwd, fallback: agent.kind),
            mood: mood,
            startedAt: activity?.startedAt,
            mascotSlot: MascotSlot(agentName: agent.kind),
            caption: caption,
            isUnhooked: true
        )
    }

    static func discoveredFlockMember(agent: DiscoveredAgent, activity: HooklessActivity?) -> FlockMember {
        let mood = activity?.mood ?? agent.mood
        let caption = activity?.shortModelName ?? agent.name
        return FlockMember(
            id: "proc:\(agent.pid)",
            title: hooklessFlockTitle(activity: activity, cwd: agent.cwd, fallback: agent.name),
            mood: mood,
            startedAt: activity?.startedAt,
            mascotSlot: MascotSlot(agentName: agent.name),
            caption: caption,
            isUnhooked: true
        )
    }

    private static func hooklessFlockTitle(activity: HooklessActivity?, cwd: String, fallback: String) -> String {
        if let name = activity?.sessionName?.trimmingCharacters(in: .whitespacesAndNewlines), !name.isEmpty {
            return name
        }
        return folderName(cwd, fallback: fallback)
    }

    static func ordered(_ members: [FlockMember]) -> [FlockMember] {
        let needing = members.filter { $0.mood == .needsYou }
        let rest = members.filter { $0.mood != .needsYou }
        return needing + rest
    }

    /// A creature's label is its folder; the agent's name goes in the caption so labels fit.
    static func folderName(_ cwd: String, fallback: String) -> String {
        let folder = (cwd as NSString).lastPathComponent
        return folder.isEmpty || folder == "/" ? fallback : folder
    }

    private func selectFlockMember(_ id: String) {
        if id.hasPrefix("herdr:") {
            let paneId = String(id.dropFirst("herdr:".count))
            if readHooklessAgentActivity,
               let agent = HerdrService.shared.unhookedAgents.first(where: { $0.paneId == paneId }),
               ProcessDiscoveryService.shared.activity(for: agent) != nil {
                auxPage = nil
                showingUsageDetail = false
                showingSessionActivity = false
                selectedHooklessMemberId = id
            } else {
                selectedHooklessMemberId = nil
                HerdrService.shared.focus(paneId: paneId)
            }
        } else if id.hasPrefix("proc:"), let pid = pid_t(id.dropFirst("proc:".count)) {
            if readHooklessAgentActivity,
               let agent = ProcessDiscoveryService.shared.agents.first(where: { $0.pid == pid }),
               agent.activity != nil {
                auxPage = nil
                showingUsageDetail = false
                showingSessionActivity = false
                selectedHooklessMemberId = id
            } else {
                selectedHooklessMemberId = nil
                TerminalJumpService.shared.jump(toProcess: pid)
            }
        } else {
            selectedHooklessMemberId = nil
            selectFlockSession(id)
        }
    }

    private func selectFlockSession(_ sessionId: String) {
        auxPage = nil
        showingUsageDetail = false
        QuietFocus.shared.clear(sessionId: sessionId)
        if let session = sessionStore.selectSession(matchingStableId: sessionId) {
            TerminalJumpService.shared.jump(to: session)
        }
        showingSessionActivity = true
    }

    private func openDispatchAsAgentMode() {
        guard auxPage == .dispatch else { return }
        AskStore.shared.isAgentMode = true
        auxPage = .ask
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
    private var sessionPickerContent: some View {
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 0) {
                approveAllSafeButton
                SessionListView(
                    sessions: sessionStore.needsYouFirstSessions,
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

                Spacer()
            }
            .padding(.horizontal, 12)
        }
        .frame(maxWidth: .infinity, alignment: .topLeading)
    }

    @ViewBuilder
    private var usageDetailContent: some View {
        VStack(spacing: 0) {
            UsageDetailView(
                claudeUsage: usageService,
                codexUsage: codexUsageService,
                devinUsage: devinUsageService,
                costStore: CostHistoryStore.shared,
                codexCostStore: CostHistoryStore.sharedCodex,
                devinCostStore: CostHistoryStore.sharedDevin,
                antigravity: AntigravityUsageStore.shared,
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
    private var activityContent: some View {
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 0) {
                if hasActivity {
                    activitySection
                } else {
                    Spacer()
                    emptyState
                }

                Spacer()

                if showIndicator {
                    WorkingIndicatorView(
                        state: state,
                        workingVerb: currentSpinnerVerb,
                        workingSince: effectiveSession?.promptSubmitTime,
                        color: NightPalette.glowInk
                    )
                }

                // Subagents inherit their parent's pane, so a shared pane can't tell who a reply is for.
                if let target = TerminalBackends.replyTarget(for: effectiveSession, among: sessionStore.sortedSessions) {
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
                compact: false,
                isEnabled: state.isProviderSpecific
                    ? Self.sharedUsageBarIsEnabled(
                        provider: state.provider,
                        appUsageEnabled: claudeUsageService.isUsageEnabled,
                        codexUsageEnabled: codexUsageService.isUsageEnabled
                    )
                    : true,
                connectPrompt: state.provider == .codex ? "Click to show Codex usage" : "Click to show Claude usage",
                onConnect: connectHandler(for: state),
                onRetry: state.provider == .claude && state.isProviderSpecific ? { claudeUsageService.retryNow() } : nil,
                onOpenDetail: hasUsageDetailData ? {
                    withAnimation(motionOff ? nil : .spring(response: 0.35, dampingFraction: 0.85)) {
                        showingUsageDetail = true
                    }
                } : nil,
                periodLength: state.period.length(for: state.provider)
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

    static func runningHelpersHeaderText(count: Int, bundle: Bundle = .main) -> String {
        String(localized: "\(count) helpers running", bundle: bundle)
    }

    private var activitySection: some View {
        VStack(alignment: .leading, spacing: 0) {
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

                        if let session = effectiveSession, !session.runningHelpers.isEmpty {
                            let label = Self.runningHelpersHeaderText(count: session.runningHelpers.count)
                            Text(label)
                                .panelFont(size: 10, weight: .medium) { $0.monospacedDigit() }
                                .foregroundColor(NightPalette.glowInk)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(RoundedRectangle(cornerRadius: themedRadius(8), style: .continuous).fill(NightPalette.well))
                                .lineLimit(1)
                                .fixedSize()
                                .accessibilityLabel(label)
                        }

                        if let session = effectiveSession, let contextTokens = session.contextTokens {
                            ContextUsageRing(
                                usage: ContextUsage(usedTokens: contextTokens, windowTokens: session.contextWindowTokens)
                            )
                        }

                        if let session = effectiveSession, let mode = session.currentModeDisplay {
                            ModeBadgeView(mode: mode, rawMode: session.permissionMode)
                        }

                        if let session = effectiveSession, let diffSummary = session.diffSummary {
                            let diffBadgeShape = RoundedRectangle(cornerRadius: themedRadius(8), style: .continuous)
                            Button {
                                let folder = GitBranchReader.worktreeRoot(forRepositoryAt: session.cwd) ?? session.cwd
                                NSWorkspace.shared.activateFileViewerSelecting([URL(fileURLWithPath: folder, isDirectory: true)])
                            } label: {
                                Text(diffSummary.badgeText)
                                    .panelFont(size: 10, weight: .medium) { $0.monospacedDigit() }
                                    .foregroundColor(TerminalColors.secondaryText)
                                    .padding(.horizontal, 6)
                                    .padding(.vertical, 2)
                                    .background(diffBadgeShape.fill(NightPalette.well))
                                    .contentShape(diffBadgeShape)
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
                                        .panelFont(size: 10, weight: .medium, transform: { $0.monospacedDigit() })
                                        .foregroundColor(seconds < 60 ? NightPalette.glowInk : TerminalColors.secondaryText)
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
                                    case .answer(let answer):
                                        AnswerRowView(answer: answer)
                                            .modifier(MatchedLanding(id: morphs ? answer.id : nil, namespace: answerNamespace))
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
                                            let sent = sessionStore.answerPendingQuestions(
                                                in: sessionKey,
                                                selectedOptionIndexesByQuestion: selectedOptionIndexesByQuestion,
                                                customAnswersByQuestion: customAnswersByQuestion
                                            )
                                            if sent {
                                                sentAnswers += 1
                                                if let text = sessionStore.session(for: sessionKey)?.recentAnswers.last?.text {
                                                    AccessibilityNotification.Announcement(text).post()
                                                }
                                            }
                                            return sent
                                        }
                                    QuestionPromptView(
                                        questions: questions,
                                        provider: questionProvider,
                                        responseHint: Self.questionResponseHint(for: effectiveSession),
                                        permissionRisk: permissionRisk,
                                        answerLanding: morphs
                                            ? effectiveSession?.pendingQuestionResponseContext.map { ($0.requestId, answerNamespace) }
                                            : nil,
                                        onSubmitAnswers: submitAnswers,
                                        onAnswerInAgent: submitAnswers == nil && questionProvider == .codex
                                            ? { if let session = effectiveSession { TerminalJumpService.shared.jump(to: session) } }
                                            : nil
                                    )
                                    .id("question-prompt")
                                }
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            // Nearer than the strip's pop, so the card and its answer row move on select.
                            .animation(answerAnimation, value: sentAnswers)
                        }
                        .frame(maxHeight: Self.feedMaxHeight(panelScale: panelScale))
                        .onScrollGeometryChange(for: FeedEdges.self) { geo in
                            FeedEdges(
                                top: geo.contentOffset.y > 1,
                                bottom: geo.contentOffset.y + geo.containerSize.height < geo.contentSize.height - 1
                            )
                        } action: { _, new in
                            if feedEdges != new { feedEdges = new }
                        }
                        .mask {
                            GeometryReader { geo in
                                let stop = min(16 * panelScale, geo.size.height / 4) / max(geo.size.height, 1)
                                LinearGradient(
                                    stops: [
                                        .init(color: feedEdges.top ? .clear : .black, location: 0),
                                        .init(color: .black, location: stop),
                                        .init(color: .black, location: 1 - stop),
                                        .init(color: feedEdges.bottom ? .clear : .black, location: 1),
                                    ],
                                    startPoint: .top,
                                    endPoint: .bottom
                                )
                            }
                        }
                        .onAppear {
                            if effectiveSession?.pendingQuestions.isEmpty == false {
                                scrollToQuestionPrompt(proxy: proxy)
                            } else if let lastItem = activityItems.last {
                                proxy.scrollTo(lastItem.id, anchor: .bottom)
                            }
                        }
                        .onChange(of: activityItems.last?.id) { _, newId in
                            if let id = newId {
                                withAnimation(motionOff ? nil : .easeOut(duration: 0.2)) {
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

    /// The chosen option morphs into its feed row only with full motion; Reduce Motion fades, Still swaps.
    private var morphs: Bool { !motionOff }

    /// The sleeping creature travels up into the strip on pop; Reduce Motion crossfades, Still swaps.
    private var jarAnimation: Animation? {
        let style = ThemeStore.shared.resolved.motion
        if style == .still { return nil }
        return reduceMotion ? .easeInOut(duration: 0.25) : Motion.pop(style, reduceMotion: isAnimationPaused)
    }

    private var answerAnimation: Animation? {
        let style = ThemeStore.shared.resolved.motion
        if style == .still { return nil }
        return reduceMotion ? .easeInOut(duration: 0.2) : Motion.select(style, reduceMotion: isAnimationPaused)
    }

    private var approvableSafePermissionCount: Int {
        SessionStore.approvableSafePermissionSessions(from: sessionStore.sortedSessions).count
    }

    @ViewBuilder
    private var approveAllSafeButton: some View {
        let count = approvableSafePermissionCount
        if count > 0 {
            let pillShape = RoundedRectangle(cornerRadius: themedRadius(12 * panelScale), style: .continuous)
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
                .foregroundColor(NightPalette.glowInk)
                .padding(.horizontal, 10)
                .frame(height: 24 * panelScale)
                .background(pillShape.fill(NightPalette.glowInk.opacity(0.14)))
                .contentShape(pillShape)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(String(localized: "Approve \(count) read-only"))
            .padding(.bottom, 6)
        }
    }

    private var revealsFlockGlow: Bool {
        let resolved = ThemeStore.shared.resolved
        return CreatureSignature.revealsGlow(packId: resolved.packId, glow: resolved.glow, motion: resolved.motion)
    }

    private func revealFlockGlow() {
        guard !flockGlowRevealed else { return }
        if motionOff || isAnimationPaused || !revealsFlockGlow {
            flockGlowRevealed = true
        } else {
            withAnimation(.linear(duration: CreatureSignature.revealDuration)) { flockGlowRevealed = true }
        }
    }

    private var emptyState: some View {
        // Each read walks the sessions' git roots, so it's read once.
        let hasMembers = !flockMembers.isEmpty
        return VStack(spacing: 8) {
            if !hasMembers {
                // Decorative: the text below says nothing is running.
                VStack(spacing: 3 * panelScale) {
                    GlowPet(mood: .asleep, size: 22 * panelScale)
                        .frame(width: 22 * 1.3 * panelScale, height: 22 * 1.2 * panelScale, alignment: .bottom)
                        .modifier(MatchedLanding(id: morphs ? FlockStrip.jarLandingId : nil, namespace: jarNamespace))
                    Rectangle()
                        .fill(NightPalette.slateDeep.opacity(0.5))
                        .frame(width: 60 * panelScale, height: 1)
                }
                .padding(.bottom, 4 * panelScale)
                .accessibilityHidden(true)
            }
            // onAppear runs before the first frame, so this is set by the time anything draws.
            if let hooksInstalled {
                let presenceOnly = hooksInstalled && hasMembers
                let title = presenceOnly
                    ? String(localized: "No activity from these agents yet")
                    : hooksInstalled ? String(localized: "Waiting for activity") : String(localized: "Hooks not installed")
                let subtitle = presenceOnly
                    ? (readHooklessAgentActivity
                        ? String(localized: "Click an agent without hooks to see what it's doing.")
                        : String(localized: "NotchDeck can see these agents running, but not what they are doing. Click one to jump to its terminal."))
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
                if !hooksInstalled {
                    Button { showingSettings = true } label: {
                        Text("Set up hooks")
                            .panelFont(size: 11, weight: .semibold)
                            .foregroundColor(TerminalColors.primaryText)
                            .padding(.horizontal, 12 * panelScale)
                            .padding(.vertical, 5 * panelScale)
                            .background(RoundedRectangle(cornerRadius: themedRadius(10), style: .continuous).fill(TerminalColors.primaryText.opacity(0.14)))
                    }
                    .buttonStyle(PressableButtonStyle())
                    .padding(.top, 4 * panelScale)
                }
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
            withAnimation(motionOff ? nil : .easeInOut(duration: 0.22)) {
                proxy.scrollTo(id, anchor: anchor)
            }
        }
    }

    private func scrollToQuestionPrompt(proxy: ScrollViewProxy) {
        Task { @MainActor in
            await Task.yield()
            withAnimation(motionOff ? nil : .easeOut(duration: 0.2)) {
                proxy.scrollTo("question-prompt", anchor: .bottom)
            }
        }
    }
}
