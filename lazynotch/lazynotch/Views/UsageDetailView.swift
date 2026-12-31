import SwiftUI

struct UsageDetailView: View {
    let claudeUsage: ClaudeUsageService
    let codexUsage: CodexUsageService
    let devinUsage: DevinUsageService
    let costStore: CostHistoryStore
    let codexCostStore: CostHistoryStore
    let devinCostStore: CostHistoryStore
    /// Antigravity's quota and token history; nil leaves it off the page.
    let antigravity: AntigravityUsageStore?
    let defaultProvider: AgentProvider
    /// Every Claude account running lazynotch; with two or more, the Claude tab can switch between them.
    let claudeAccounts: [ClaudeAccountUsage]

    struct ClaudeAccountUsage: Identifiable {
        let id: String
        let name: String
        let color: Color
        let usage: ClaudeUsageService
        /// Nil until the account's cost history has been set up.
        let cost: CostHistoryStore?

        init(id: String, name: String, color: Color, usage: ClaudeUsageService, cost: CostHistoryStore? = nil) {
            self.id = id
            self.name = name
            self.color = color
            self.usage = usage
            self.cost = cost
        }
    }

    /// Picks every Claude account at once: one chart stacked by account, without usage rows.
    static let allClaudeAccountsId = "lazynotch.allClaudeAccounts"

    enum UsageTab: Hashable {
        case provider(AgentProvider)
        case antigravity
        case all
    }

    /// Whether the page shows spend: the cost chart, the by-provider and by-account totals and agent hours.
    /// Off, only quota remains, and the stores it is handed are never started.
    let showsSpend: Bool
    /// Stands in for the cost stores while spend is off, so the shared ones are never built.
    static let unusedCostStore = CostHistoryStore(scanProvider: { _ in [:] })

    /// Told the first card's height as it is laid out; a test holds it to the window.
    var onFirstCardHeight: ((CGFloat) -> Void)?

    @State private var selectedTab: UsageTab
    @State private var selectedClaudeAccountId: String?
    @State private var isClaudeAccountsExpanded = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var selectedRange: CostRange
    @State private var reportMemo = CostReportMemo()
    /// Cards only: the day hovered or pinned in the chart, which the side figures then describe.
    @State private var hoveredDay: DailyCostReport.DayEntry?
    @Environment(\.panelScale) private var panelScale
    @Environment(\.cardPage) private var cardPage

    init(
        claudeUsage: ClaudeUsageService,
        codexUsage: CodexUsageService,
        devinUsage: DevinUsageService,
        costStore: CostHistoryStore,
        codexCostStore: CostHistoryStore,
        devinCostStore: CostHistoryStore,
        antigravity: AntigravityUsageStore? = nil,
        defaultProvider: AgentProvider,
        claudeAccounts: [ClaudeAccountUsage] = [],
        initialClaudeAccountId: String? = nil,
        initialTab: UsageTab? = nil,
        initialRange: CostRange = AppSettings.costRange,
        showsSpend: Bool = true
    ) {
        self.showsSpend = showsSpend
        self.claudeUsage = claudeUsage
        self.codexUsage = codexUsage
        self.devinUsage = devinUsage
        self.costStore = costStore
        self.codexCostStore = codexCostStore
        self.devinCostStore = devinCostStore
        self.antigravity = antigravity
        self.defaultProvider = defaultProvider
        self.claudeAccounts = claudeAccounts
        _selectedClaudeAccountId = State(initialValue: initialClaudeAccountId)
        _selectedTab = State(initialValue: Self.startTab(initial: initialTab, defaultProvider: defaultProvider))
        #if DEBUG
        // Captures: NOTCHDECK_USAGE_TAB=claude|all|antigravity opens that tab.
        switch ProcessInfo.processInfo.environment["NOTCHDECK_USAGE_TAB"] {
        case "claude": _selectedTab = State(initialValue: .provider(.claude))
        case "all": _selectedTab = State(initialValue: .all)
        case "antigravity": _selectedTab = State(initialValue: .antigravity)
        default: break
        }
        #endif
        _selectedRange = State(initialValue: initialRange)
    }

    /// The ring can lead here from a window no provider tab owns (Antigravity); anything else opens on the provider.
    static func startTab(initial: UsageTab?, defaultProvider: AgentProvider) -> UsageTab {
        initial ?? .provider(defaultProvider)
    }

    private func selectRange(_ newRange: CostRange) {
        selectedRange = newRange
        AppSettings.costRange = newRange
    }

    /// Moves only when a store counted new usage; its `lastScan` ticks every poll whether or not anything changed.
    private static func dataSignature(_ store: CostHistoryStore) -> Int {
        store.report.map { $0.windowTokens &+ $0.entries.reduce(0) { $0 &+ $1.requestCount } } ?? 0
    }

    private var allStoreScans: [Date?] {
        let accountScans = claudeAccounts.map { $0.cost?.lastScan }
        return [costStore.lastScan, codexCostStore.lastScan, devinCostStore.lastScan, antigravity?.costStore.lastScan] + accountScans
    }

    /// A store's report for the picked range, built once per scan: only the 30-day one is cached by the store.
    private func storeReport(_ store: CostHistoryStore) -> DailyCostReport? {
        reportMemo.value("store-\(ObjectIdentifier(store).hashValue)", selectedRange, [store.lastScan]) {
            store.report(for: selectedRange)
        }
    }

    private static func hasSpend(in report: DailyCostReport?) -> Bool {
        guard let report else { return false }
        return report.windowCostUSD > 0 || report.windowTokens > 0
    }

    var claudeHasData: Bool {
        claudeUsage.hasUsageData || claudeAccounts.contains { $0.usage.hasUsageData }
            || claudeCostStores.contains { Self.hasSpend(in: storeReport($0)) }
    }

    var showsClaudeAccountPicker: Bool {
        claudeAccounts.count > 1
    }

    var isShowingAllClaudeAccounts: Bool {
        showsSpend && showsClaudeAccountPicker && selectedClaudeAccountId == Self.allClaudeAccountsId
    }

    /// The Claude spend that counts: every account's running lazynotch, else the default one's.
    private var claudeCostStores: [CostHistoryStore] {
        claudeAccounts.isEmpty ? [costStore] : claudeAccounts.compactMap(\.cost)
    }

    /// Every Claude account's spend, one stack per account; nil while no account has a cost history.
    var claudeAccountsCostReport: DailyCostReport? {
        reportMemo.value("claude-accounts", selectedRange, allStoreScans) {
            let series = claudeAccounts.compactMap { account in account.cost.map { (key: account.id, buckets: $0.buckets) } }
            guard !series.isEmpty else { return nil }
            return DailyCostReport.combined(
                series, provider: .claude, range: selectedRange, now: Date(), calendar: costStore.calendar)
        }
    }

    /// The accounts the All tab lists under Claude when expanded, in account order.
    var claudeAccountsWithSpend: [ClaudeAccountUsage] {
        claudeAccounts.filter { account in Self.hasSpend(in: account.cost.flatMap(storeReport)) }
    }

    /// A single account's row would only repeat the Claude total.
    var canExpandClaudeAccounts: Bool {
        claudeAccountsWithSpend.count > 1
    }

    private var claudeAccountSeries: [CostSeries] {
        claudeAccounts.map { CostSeries(key: $0.id, name: $0.name, color: $0.color) }
    }

    /// The Claude tab's chart: the picked account's spend, or every account's under All.
    var claudeCostReport: DailyCostReport? {
        if isShowingAllClaudeAccounts { return claudeAccountsCostReport }
        guard let selectedClaudeAccount else { return storeReport(costStore) }
        return selectedClaudeAccount.cost.flatMap(storeReport)
    }

    /// All Claude spend, for the tab comparing providers.
    private var claudeTotalCostReport: DailyCostReport? {
        claudeAccountsCostReport ?? claudeCostStores.first.flatMap(storeReport)
    }

    private var claudeCostBuckets: DayModelBuckets {
        let stores = claudeCostStores
        return stores.count == 1 ? stores[0].buckets : DailyCostReport.merged(stores.map(\.buckets))
    }

    /// The picked account, else the first one listed, which the picker then shows as picked.
    private var selectedClaudeAccount: ClaudeAccountUsage? {
        claudeAccounts.first { $0.id == selectedClaudeAccountId } ?? claudeAccounts.first
    }

    /// The Claude usage the tab shows: the picked account's, else the one this view was given.
    private var selectedClaudeUsage: ClaudeUsageService {
        selectedClaudeAccount?.usage ?? claudeUsage
    }

    static func claudePeriods(_ usage: ClaudeUsageService) -> [UsagePeriodDisplay] {
        let stale = usage.isUsageStale
        let heldOver = usage.isWeeklyUsageHeldOver
        return [
            UsageMetrics.periodDisplay(title: String(localized: "Session"), usage: usage.currentUsage, isStale: stale, length: UsageMetrics.sessionLength),
            UsageMetrics.periodDisplay(title: String(localized: "Weekly"), usage: usage.currentWeeklyUsage, isStale: heldOver, length: UsageMetrics.weekLength),
            UsageMetrics.periodDisplay(
                title: usage.currentModelUsageName.map { String(localized: "\($0) weekly") } ?? String(localized: "Model"),
                usage: usage.currentModelUsage,
                isStale: heldOver,
                length: UsageMetrics.weekLength
            ),
        ].compactMap { $0 }
    }

    var codexHasData: Bool {
        codexUsage.hasUsageData || Self.hasSpend(in: storeReport(codexCostStore))
    }

    var devinHasData: Bool {
        devinUsage.hasUsageData || Self.hasSpend(in: storeReport(devinCostStore))
    }

    var antigravityHasData: Bool {
        antigravity?.isShown == true
    }

    private var antigravityReport: DailyCostReport? {
        antigravity.flatMap { storeReport($0.costStore) }
    }

    private var costsByProvider: [(provider: AgentProvider, report: DailyCostReport?)] {
        [
            (.claude, claudeTotalCostReport),
            (.codex, storeReport(codexCostStore)),
            (.devin, storeReport(devinCostStore)),
        ]
    }

    private var providersWithData: [AgentProvider] {
        Self.providersWithData(claudeHasData: claudeHasData, codexHasData: codexHasData, devinHasData: devinHasData)
    }

    var showsToggle: Bool {
        providersWithData.count + (antigravityHasData ? 1 : 0) > 1
    }

    private var showsAllTab: Bool {
        costsByProvider.filter { Self.hasSpend(in: $0.report) }.count
            + (Self.hasSpend(in: antigravityReport) ? 1 : 0) > 1
    }

    var tabs: [UsageTab] {
        providersWithData.map(UsageTab.provider) + (antigravityHasData ? [.antigravity] : []) + (showsAllTab ? [.all] : [])
    }

    private var resolvedTab: UsageTab {
        // With no other provider's data to fall back on, Antigravity's page is the only one to show.
        if providersWithData.isEmpty, antigravityHasData { return .antigravity }
        switch selectedTab {
        case .all where showsAllTab:
            return .all
        case .antigravity where antigravityHasData:
            return .antigravity
        default:
            let selected: AgentProvider = if case .provider(let provider) = selectedTab { provider } else { defaultProvider }
            return .provider(Self.resolvedProvider(
                selected: selected,
                claudeHasData: claudeHasData,
                codexHasData: codexHasData,
                devinHasData: devinHasData
            ))
        }
    }

    private var resolvedProvider: AgentProvider {
        switch resolvedTab {
        case .provider(let provider): provider
        case .all, .antigravity: defaultProvider
        }
    }

    static func resolvedProvider(
        selected: AgentProvider,
        claudeHasData: Bool,
        codexHasData: Bool,
        devinHasData: Bool = false
    ) -> AgentProvider {
        let withData = providersWithData(claudeHasData: claudeHasData, codexHasData: codexHasData, devinHasData: devinHasData)
        guard let firstWithData = withData.first, !withData.contains(selected) else {
            return selected
        }
        return firstWithData
    }

    private static func providersWithData(claudeHasData: Bool, codexHasData: Bool, devinHasData: Bool) -> [AgentProvider] {
        [(AgentProvider.claude, claudeHasData), (.codex, codexHasData), (.devin, devinHasData)]
            .filter(\.1)
            .map(\.0)
    }

    var periods: [UsagePeriodDisplay] {
        switch resolvedProvider {
        case .claude:
            return Self.claudePeriods(selectedClaudeUsage)
        case .codex:
            let stale = codexUsage.isUsageStale
            return [
                UsageMetrics.periodDisplay(title: String(localized: "Session"), usage: codexUsage.currentUsage, isStale: stale, length: UsageMetrics.sessionLength),
                UsageMetrics.periodDisplay(title: String(localized: "Weekly"), usage: codexUsage.currentWeeklyUsage, isStale: stale, length: UsageMetrics.weekLength),
                UsageMetrics.periodDisplay(title: String(localized: "Reviews"), usage: codexUsage.currentReviewsUsage, isStale: stale),
            ].compactMap { $0 }
        case .devin:
            return [
                UsageMetrics.periodDisplay(title: String(localized: "Daily"), usage: devinUsage.currentUsage, isStale: devinUsage.isUsageStale, length: UsageMetrics.dayLength),
                UsageMetrics.periodDisplay(title: String(localized: "Weekly"), usage: devinUsage.currentWeeklyUsage, isStale: devinUsage.isUsageStale, length: UsageMetrics.weekLength),
            ].compactMap { $0 }
        case .cursor, .opencode, .gemini, .copilot, .antigravity:
            // Cursor has no usage; Antigravity has its own tab and never resolves as the provider here.
            return []
        }
    }

    private var codexCreditsUSD: Double? {
        resolvedProvider == .codex && !codexUsage.hasUnlimitedCredits ? codexUsage.currentExtraCreditsUSD : nil
    }

    private var extraUsage: ExtraUsageDisplay? {
        resolvedProvider == .claude
            ? UsageMetrics.extraUsageDisplay(selectedClaudeUsage.currentExtraUsage)
            : nil
    }

    private var combinedReport: DailyCostReport? {
        showsAllTab ? allTabCostReport(splittingClaudeAccounts: false) : nil
    }

    private var isSplittingClaudeAccounts: Bool {
        isClaudeAccountsExpanded && canExpandClaudeAccounts
    }

    /// The All tab's chart: one stack per provider, with Claude's split by account when asked.
    func allTabCostReport(splittingClaudeAccounts: Bool) -> DailyCostReport? {
        reportMemo.value("all-\(splittingClaudeAccounts)", selectedRange, allStoreScans) {
            buildAllTabCostReport(splittingClaudeAccounts: splittingClaudeAccounts)
        }
    }

    private func buildAllTabCostReport(splittingClaudeAccounts: Bool) -> DailyCostReport? {
        let otherProviders: [(key: String, buckets: DayModelBuckets)] = [
            (AgentProvider.codex.rawValue, codexCostStore.buckets),
            (AgentProvider.devin.rawValue, devinCostStore.buckets),
            (AgentProvider.antigravity.rawValue, antigravity?.costStore.buckets ?? [:]),
        ]
        let claude: [(key: String, buckets: DayModelBuckets)] = splittingClaudeAccounts
            ? claudeAccountsWithSpend.compactMap { account in account.cost.map { (account.id, $0.buckets) } }
            : [(AgentProvider.claude.rawValue, claudeCostBuckets)]
        return DailyCostReport.combined(
            claude + otherProviders, provider: .claude,
            range: selectedRange, now: Date(), calendar: costStore.calendar)
    }

    private var allTabSeries: [CostSeries] {
        guard isSplittingClaudeAccounts else { return CostSeries.providers }
        let accounts = claudeAccountsWithSpend.map { CostSeries(key: $0.id, name: $0.name, color: $0.color) }
        return accounts + CostSeries.providers.filter { $0.key != AgentProvider.claude.rawValue }
    }

    private static let chartHeight: CGFloat = 120
    private static let pairedChartHeight: CGFloat = 108
    private static let stepperChartHeight: CGFloat = 96
    /// On the narrow card, so that the whole chart is in the first window.
    private static let compactChartHeight: CGFloat = 66
    private static let sectionSpacing: CGFloat = 12

    /// The narrow card has no side: its figures, the ranges and the chart share one window.
    private var isCompact: Bool { cardPage != nil && ThemeStore.shared.resolved.size.sideWidth == nil }

    private var activeChartHeight: CGFloat {
        if isCompact { return Self.compactChartHeight }
        if selectedRange.showsStepper { return Self.stepperChartHeight }
        return selectedRange.showsToday ? Self.pairedChartHeight : Self.chartHeight
    }

    /// When the tab's cost history was last scanned; the Combined tab reads the oldest of the stores it draws on.
    private func costScan(for tab: UsageTab) -> Date? {
        switch tab {
        case .provider(.claude) where isShowingAllClaudeAccounts:
            return claudeAccounts.compactMap { $0.cost?.lastScan }.min()
        case .provider(.claude):
            return (selectedClaudeAccount?.cost ?? costStore).lastScan
        case .provider(.codex): return codexCostStore.lastScan
        case .provider(.devin): return devinCostStore.lastScan
        case .provider(.cursor), .provider(.opencode), .provider(.gemini), .provider(.copilot): return nil
        case .provider(.antigravity), .antigravity: return antigravity?.costStore.lastScan
        case .all: return allStoreScans.compactMap { $0 }.min()
        }
    }

    // MARK: Status line

    static func statusLine(_ service: ClaudeUsageService) -> UsageStatusLine? {
        .make(error: service.error, statusMessage: service.statusMessage, recovery: service.recoveryAction, updatedAt: service.lastUpdated)
    }

    static func statusLine(_ service: CodexUsageService) -> UsageStatusLine? {
        .make(error: service.error, statusMessage: service.statusMessage, recovery: service.recoveryAction, updatedAt: service.lastUpdated)
    }

    static func statusLine(_ service: DevinUsageService) -> UsageStatusLine? {
        .make(error: service.error, statusMessage: service.statusMessage, recovery: service.recoveryAction, updatedAt: service.lastUpdated)
    }

    /// Nil on the pages that draw several providers (Combined, all Claude accounts) and on Antigravity, which has its own caption.
    private var statusLine: UsageStatusLine? {
        switch resolvedTab {
        case .provider(.claude) where isShowingAllClaudeAccounts: nil
        case .provider(.claude): Self.statusLine(selectedClaudeUsage)
        case .provider(.codex): Self.statusLine(codexUsage)
        case .provider(.devin): Self.statusLine(devinUsage)
        case .provider(.cursor), .provider(.opencode), .provider(.gemini), .provider(.copilot), .provider(.antigravity), .antigravity, .all: nil
        }
    }

    private func retryProvider() {
        switch resolvedTab {
        case .provider(.claude): selectedClaudeUsage.retryNow()
        case .provider(.codex): codexUsage.retryNow()
        case .provider(.devin): devinUsage.retryNow()
        case .provider(.cursor), .provider(.opencode), .provider(.gemini), .provider(.copilot), .provider(.antigravity), .antigravity, .all: break
        }
    }

    private func reconnectProvider() {
        switch resolvedTab {
        case .provider(.claude): selectedClaudeUsage.connectAndStartPolling()
        case .provider(.codex): codexUsage.connectAndStartPolling()
        case .provider(.devin), .provider(.cursor), .provider(.opencode), .provider(.gemini), .provider(.copilot), .provider(.antigravity), .antigravity, .all: break
        }
    }

    @ViewBuilder private func statusLineView(_ line: UsageStatusLine) -> some View {
        HStack(alignment: .center, spacing: 6 * panelScale) {
            // The age moves on with the clock, so the line does not read as a snapshot.
            TimelineView(.periodic(from: .now, by: 30)) { context in
                Text([line.message, line.updatedAt.map { UsageStatusLine.updatedText($0, now: context.date) }]
                    .compactMap { $0 }.joined(separator: " · "))
                    .panelFont(size: 10)
                    .foregroundColor(TerminalColors.secondaryText)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
            if line.showsRecovery {
                UsageRecoveryButton(action: line.recovery, isStale: line.message == nil) {
                    line.recovery == .retry ? retryProvider() : reconnectProvider()
                }
            }
        }
        .accessibilityElement(children: .contain)
    }

    /// The report the tab's chart draws.
    private var chartReport: DailyCostReport? {
        switch resolvedTab {
        case .provider(let provider): costReport(for: provider)
        case .antigravity: antigravityReport
        case .all: showsAllTab ? allTabCostReport(splittingClaudeAccounts: isSplittingClaudeAccounts) : nil
        }
    }

    @ViewBuilder private var costDashboard: some View {
        switch resolvedTab {
        case .provider(let provider):
            CostDashboardView(
                report: chartReport,
                sizingPeerReports: (costsByProvider.filter { $0.provider != provider }.map(\.report)
                    + [combinedReport]).compactMap { $0 },
                series: provider == .claude && isShowingAllClaudeAccounts ? claudeAccountSeries : [],
                chartHeight: activeChartHeight,
                range: selectedRange,
                calendar: costStore.calendar,
                onRangeChange: selectRange,
                lastScan: costScan(for: resolvedTab),
                isCompact: isCompact,
                onDayChange: { hoveredDay = $0 })
        case .antigravity:
            CostDashboardView(
                report: chartReport,
                sizingPeerReports: [],
                chartHeight: activeChartHeight,
                range: selectedRange,
                calendar: costStore.calendar,
                onRangeChange: selectRange,
                lastScan: costScan(for: resolvedTab),
                isCompact: isCompact,
                onDayChange: { hoveredDay = $0 })
        case .all:
            CostDashboardView(
                report: chartReport,
                sizingPeerReports: costsByProvider.compactMap(\.report),
                series: allTabSeries,
                chartHeight: activeChartHeight,
                range: selectedRange,
                calendar: costStore.calendar,
                onRangeChange: selectRange,
                lastScan: costScan(for: resolvedTab),
                isCompact: isCompact,
                onDayChange: { hoveredDay = $0 })
        }
    }

    var showsUnlimitedCredits: Bool {
        resolvedProvider == .codex && codexUsage.hasUnlimitedCredits
    }

    var showsStaleUnlimitedCredits: Bool {
        showsUnlimitedCredits && codexUsage.isUsageStale
    }

    var showsDevinNoQuotaPlan: Bool {
        resolvedProvider == .devin && devinUsage.hasNoQuota
    }

    @ViewBuilder private func usageRows(excluding shown: [String] = []) -> some View {
        if resolvedProvider == .claude, let summary = selectedClaudeUsage.claudeProfile?.summary {
            Text(summary)
                .panelFont(size: 10)
                .foregroundColor(TerminalColors.secondaryText)
                .lineLimit(1)
                .truncationMode(.tail)
                .accessibilityLabel(String(localized: "Claude account, \(summary)"))
        }

        ForEach(periods.filter { !shown.contains($0.title) }, id: \.title) { period in
            UsagePeriodRowView(display: period)
        }

        if let extraUsage {
            ExtraUsageRowView(display: extraUsage)
        }

        if showsUnlimitedCredits {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text("No spending cap")
                    .panelFont(size: 13, weight: .semibold)
                    .foregroundColor(TerminalColors.primaryText)
                if showsStaleUnlimitedCredits {
                    Text("stale data")
                        .panelFont(size: 10)
                        .foregroundColor(TerminalColors.secondaryText)
                }
            }
        }

        if let codexCreditsUSD {
            CodexCreditsRowView(remainingUSD: codexCreditsUSD)
        }

        if showsDevinNoQuotaPlan {
            DevinNoQuotaPlanRowView(planName: devinUsage.planName, isStale: devinUsage.isUsageStale)
        }
    }

    @ViewBuilder private func antigravityRows(excluding shown: [String] = []) -> some View {
        if let status = antigravity?.status {
            ForEach(status.quotas.filter { !shown.contains($0.title) }) { window in
                UsagePeriodRowView(display: UsageMetrics.antigravityDisplay(window: window))
            }
            if let caption = Self.antigravityCaption(planTier: status.planTier, firstDayKey: showsSpend ? antigravity?.costStore.buckets.keys.min() : nil) {
                Text(caption)
                    .panelFont(size: 10)
                    .foregroundColor(TerminalColors.secondaryText)
                    .lineLimit(1)
            }
        } else if antigravity?.isConnected == true {
            // Connected, but Antigravity hasn't refreshed since: say what fills this in.
            Text("Open Antigravity to load your quota. It updates each time Antigravity refreshes.")
                .panelFont(size: 11)
                .foregroundColor(TerminalColors.secondaryText)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    var body: some View {
        Group {
            if cardPage == nil { classicPage } else { cardsPage }
        }
        .onAppear { antigravity?.startPolling() }
        .onDisappear { antigravity?.stopPolling() }
    }

    private var classicPage: some View {
        VStack(alignment: .leading, spacing: Self.sectionSpacing * panelScale) {
            header
                .padding(.bottom, -4 * panelScale)

            ScrollView(.vertical, showsIndicators: false) {
                VStack(alignment: .leading, spacing: Self.sectionSpacing * panelScale) {
                    masthead
                        .padding(.top, 8 * panelScale)

                    if let statusLine {
                        statusLineView(statusLine)
                    }

                    if showsSpend {
                        costDashboard
                            .padding(.bottom, 2)
                    }

                    tabRows()

                    if showsSpend {
                        agentHours
                            .padding(.top, 2)
                    }
                }
                // Clears the bottom fade, so the last line (the cost disclaimer on a short page) is never dissolved.
                .padding(.bottom, 16 * panelScale)
            }
            .scrollBounceBehavior(.basedOnSize)
            // Fades at both edges: rows scrolled under the pinned tabs, and the last row at the panel's foot, dissolve instead of being sliced flat.
            .panelScrollFade(scale: panelScale, bottomClearance: 16 * panelScale)
        }
        .frame(maxWidth: .infinity, alignment: .topLeading)
    }

    @ViewBuilder private func tabRows(excluding shown: [String] = []) -> some View {
        switch resolvedTab {
        case .provider(.claude) where isShowingAllClaudeAccounts:
            claudeAccountBreakdown
        case .provider:
            usageRows(excluding: shown)
        case .antigravity:
            antigravityRows(excluding: shown)
        case .all:
            providerBreakdown
        }
    }

    private var agentHours: some View {
        AgentHoursView(
            claudeProjectsRoots: agentHoursClaudeRoots,
            calendar: costStore.calendar,
            earliestLedgerDayInWindow: earliestLedgerDayInLastWeek,
            refreshToken: [
                Self.dataSignature(costStore),
                Self.dataSignature(codexCostStore),
                Self.dataSignature(devinCostStore),
                antigravity.map { Self.dataSignature($0.costStore) } ?? 0,
            ] + claudeAccounts.compactMap(\.cost).map { Self.dataSignature($0) },
            // Capture mode draws a sample week; the live view would scan the owner's transcripts.
            report: CaptureMode.isOn ? CaptureUsageSample.agentHours(calendar: costStore.calendar) : nil
        )
    }

    // MARK: Cards

    /// One figure on a card: the big one in the main card, the small ones in the side card.
    private struct Figure {
        let title: String
        let value: String
        var line: String?
        /// Set for a limit, which is spoken as "used" and reddens when nearly spent.
        var limit: UsagePeriodDisplay? = nil

        init(title: String, value: String, line: String?) {
            self.title = title
            self.value = value
            self.line = line
        }

        init(_ period: UsagePeriodDisplay) {
            title = period.title
            value = UsageMetrics.percentFigureText(period.percentUsed)
            line = period.isStale
                ? String(localized: "stale data")
                : period.resetText.map { UsageMetrics.resetCaption($0, isAheadOfPace: period.isAheadOfPace) }
            limit = period
        }

        /// One short line under it; the page has the limit's full row further down.
        init(compact period: UsagePeriodDisplay) {
            self.init(period)
            if !period.isStale { line = period.timeToReset.map { String(localized: "in \($0)", comment: "Time until a usage limit resets, under the limit's name and percent, e.g. in 3h 30m") } }
        }

        var ink: Color {
            guard let limit, !limit.isStale, limit.percentUsed >= ThemePalette.usageCriticalPercent else { return NightPalette.ink }
            return TerminalColors.usageColor(forPercentUsed: limit.percentUsed)
        }
    }

    /// The page leads with the picked period's total; the rest of the spend figures, the session and the week stand beside it.
    /// Without spend it leads with the first live limit, else a stale one.
    private var cardFigures: (hero: Figure?, side: [Figure]) {
        let limits = focalDisplays
        let session = limits.first { !$0.isStale } ?? limits.first
        let weekly = limits.first { $0.title == String(localized: "Weekly") && $0.title != session?.title }
        // A tab with neither spend nor limits is an empty state, not a row of zeros.
        guard showsSpend, let report = chartReport, Self.hasSpend(in: report) || !limits.isEmpty else {
            return (session.map { Figure($0) }, weekly.map { [Figure($0)] } ?? [])
        }
        let (total, spend) = CostDashboardView.leadFigures(
            report, selected: hoveredDay.flatMap { day in report.entries.first { $0.id == day.id } },
            range: selectedRange, calendar: costStore.calendar)
        let figure = { (item: CostDashboardView.StatItem) in Figure(title: item.title, value: item.value, line: item.subtitle) }
        let others: [Figure] = spend.map(figure)
        let live: [Figure] = [session, weekly].compactMap { $0 }.map { isCompact ? Figure(compact: $0) : Figure($0) }
        // The top model comes last, and is the one to go where there is room for three.
        let at = isCompact ? 1 : others.count - 1
        let side = others[..<at] + live + others[at...]
        return (figure(total), Array(isCompact ? side.prefix(3) : side))
    }

    /// A figure in the headline face.
    private func figureText(_ text: String, size: CGFloat) -> some View {
        Text(text).panelFont(
            size: size, weight: .semibold,
            design: ThemeStore.shared.resolved.typography.headlineFollowsPack ? nil : .serif, tabular: true)
    }

    private var cardsPage: some View {
        let figures = cardFigures
        // The compact figures are short, so the second card keeps every limit's full row.
        let shown = isCompact && showsSpend ? [] : ([figures.hero].compactMap { $0 } + figures.side).compactMap { $0.limit?.title }
        return VStack(alignment: .leading, spacing: ThemeStore.shared.resolved.material.gap * panelScale) {
            firstCard
                .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { onFirstCardHeight?($0) }
            if showsSpend || hasCardRows(excluding: shown) {
                VStack(alignment: .leading, spacing: Self.sectionSpacing * panelScale) {
                    cardLimitsStrip
                    tabRows(excluding: shown)
                    if isCompact, let statusLine, !Self.needsAttention(statusLine) {
                        statusLineView(statusLine)
                    }
                    if showsSpend {
                        if isCompact, let chartReport {
                            Extensions.costNotes(chartReport, lastScan: costScan(for: resolvedTab))
                        }
                        agentHours
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .modifier(HomeCard(radius: 18, padding: 15))
            }
        }
    }

    /// A line with news or a button stays at the top; "Updated just now" can wait further down a small page.
    private static func needsAttention(_ line: UsageStatusLine) -> Bool { line.message != nil || line.showsRecovery }

    /// The page's first window: the total, the figures beside it and the chart. At the Normal size it fits without scrolling.
    private var firstCard: some View {
        let figures = cardFigures
        return CardSplit(hasSide: !figures.side.isEmpty && !isCompact) {
            VStack(alignment: .leading, spacing: (isCompact ? 7 : 12) * panelScale) {
                if isCompact {
                    if showsToggle { providerSwitch }
                    HStack(alignment: .top, spacing: 10 * panelScale) {
                        VStack(alignment: .leading, spacing: 0) {
                            heroView(figures.hero)
                            if let hero = figures.hero { heroCaption(hero) }
                        }
                        Spacer(minLength: 0)
                        if showsPickerHere { claudeAccountPicker }
                    }
                    if !figures.side.isEmpty { figureRow(figures.side) }
                } else {
                    VStack(alignment: .leading, spacing: 2 * panelScale) {
                        // Only the figure shares the switch's row: a long caption must not push the switch off it.
                        ViewThatFits(in: .horizontal) {
                            HStack(alignment: .top, spacing: 10 * panelScale) {
                                heroView(figures.hero)
                                Spacer(minLength: 0)
                                cardSwitch(alignment: .trailing)
                                    .fixedSize()
                            }
                            VStack(alignment: .leading, spacing: 10 * panelScale) {
                                cardSwitch(alignment: .leading)
                                heroView(figures.hero)
                            }
                        }
                        if let hero = figures.hero {
                            heroCaption(hero)
                        }
                    }
                }
                if let statusLine, !isCompact || Self.needsAttention(statusLine) {
                    statusLineView(statusLine)
                }
                if showsSpend {
                    costDashboard
                }
            }
        } side: {
            VStack(alignment: .leading, spacing: 13 * panelScale) {
                ForEach(figures.side, id: \.title) { sideFigure($0) }
            }
        }
    }

    /// Whether the second card has anything to hold with spend off.
    private func hasCardRows(excluding shown: [String]) -> Bool {
        if !elsewhereEntries.isEmpty { return true }
        switch resolvedTab {
        case .provider:
            return periods.contains { !shown.contains($0.title) } || extraUsage != nil || showsUnlimitedCredits
                || codexCreditsUSD != nil || showsDevinNoQuotaPlan
                || (resolvedProvider == .claude && selectedClaudeUsage.claudeProfile?.summary != nil)
        case .antigravity:
            guard let status = antigravity?.status else { return antigravity?.isConnected == true }
            return status.planTier != nil || status.quotas.contains { !shown.contains($0.title) }
        case .all:
            return false
        }
    }

    @ViewBuilder private func heroView(_ hero: Figure?) -> some View {
        if let hero {
            figureText(hero.value, size: 38)
                .foregroundColor(hero.ink)
                .lineLimit(1)
                .fixedSize()
                .contentTransition(.numericText())
                .animation(Motion.select(ThemeStore.shared.resolved.motion, reduceMotion: reduceMotion), value: hero.value)
                .accessibilityLabel([Self.tabTitle(resolvedTab), hero.title].joined(separator: ", "))
                .accessibilityValue([hero.limit.map { UsageMetrics.percentUsedText($0.percentUsed) } ?? hero.value, hero.line]
                    .compactMap { $0 }.joined(separator: ", "))
                .accessibilityAddTraits(.isHeader)
        } else {
            figureText(Self.tabTitle(resolvedTab), size: 18)
                .foregroundColor(NightPalette.ink)
                .accessibilityAddTraits(.isHeader)
        }
    }

    /// What the big figure is and when it resets; VoiceOver hears both with the figure.
    private func heroCaption(_ hero: Figure) -> some View {
        // With one tab there is no switch to say whose page this is.
        let name = showsToggle ? nil : Self.tabTitle(resolvedTab)
        // A limit is a percent used; a plan's spend figure is a token count, not money.
        let unit: String? = hero.limit != nil ? String(localized: "used")
            : chartReport?.provider.isTokenBased == true ? String(localized: "Tokens") : nil
        // A limit's caption is long and gets its own line; a total reads as one.
        let isLimit = hero.limit != nil
        return VStack(alignment: .leading, spacing: 2 * panelScale) {
            Text([name, hero.title, unit, isLimit ? nil : hero.line].compactMap { $0 }.joined(separator: " · "))
            if isLimit, let line = hero.line {
                Text(line)
            }
        }
        .panelFont(size: 11) { $0.monospacedDigit() }
        .foregroundColor(TerminalColors.secondaryText)
        .fixedSize(horizontal: false, vertical: true)
        .accessibilityHidden(true)
    }

    /// Up to three abreast, in equal columns.
    private func figureRow(_ figures: [Figure]) -> some View {
        HStack(alignment: .top, spacing: 10 * panelScale) {
            ForEach(figures, id: \.title) {
                sideFigure($0, isOneLine: true).frame(maxWidth: .infinity, alignment: .topLeading)
            }
        }
    }

    private func sideFigure(_ figure: Figure, isOneLine: Bool = false) -> some View {
        VStack(alignment: .leading, spacing: 1 * panelScale) {
            Text(figure.title)
                .panelFont(size: 11)
                .foregroundColor(TerminalColors.secondaryText)
                .lineLimit(1)
            figureText(figure.value, size: 18)
                .foregroundColor(figure.ink)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .contentTransition(.numericText())
                .animation(Motion.select(ThemeStore.shared.resolved.motion, reduceMotion: reduceMotion), value: figure.value)
            if let line = figure.line {
                Text(line)
                    .panelFont(size: 11) { $0.monospacedDigit() }
                    .foregroundColor(TerminalColors.secondaryText)
                    .lineLimit(isOneLine ? 1 : nil)
                    .minimumScaleFactor(isOneLine ? 0.8 : 1)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityValue(figure.limit.map { UsageMetrics.percentUsedText($0.percentUsed) } ?? "")
    }

    private func cardSwitch(alignment: HorizontalAlignment) -> some View {
        VStack(alignment: alignment, spacing: 4 * panelScale) {
            if showsToggle { providerSwitch }
            if showsPickerHere { claudeAccountPicker }
        }
    }

    private var showsPickerHere: Bool { resolvedTab == .provider(.claude) && showsClaudeAccountPicker }

    private var providerSwitch: some View {
        SegmentedChoice(
            options: tabs,
            selection: Binding<UsageTab?>(get: { resolvedTab }, set: { if let tab = $0 { selectedTab = tab } }),
            name: Self.tabTitle,
            compact: true
        )
    }

    /// The other providers' headroom: one line, else one under the other, never scrolled sideways.
    @ViewBuilder private var cardLimitsStrip: some View {
        let entries = elsewhereEntries
        if !entries.isEmpty {
            let buttons = ForEach(Array(entries.enumerated()), id: \.offset) { _, entry in
                let tab: UsageTab = entry.source == .antigravity ? .antigravity : .provider(entry.source)
                LimitsStripButton(entry: entry, panelScale: panelScale) { selectedTab = tab }
            }
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 12 * panelScale) { buttons }
                VStack(alignment: .leading, spacing: 8 * panelScale) { buttons }
            }
            .panelFont(size: 11) { $0.monospacedDigit() }
            .lineLimit(1)
        }
    }

    private static let accountDotSize: CGFloat = 8
    private static let accountDotHitSize: CGFloat = 24
    private static let selectedAccountRingWidth: CGFloat = 1.5
    private static let selectedAccountRingInset: CGFloat = -2.5

    /// Sits on the header line, so switching accounts never changes the page's height.
    private var claudeAccountPicker: some View {
        // The name and the All chip use different font sizes, so centring them leaves their bottoms uneven.
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            // The highlighted All chip already says it, so no label then.
            if !isShowingAllClaudeAccounts, let selected = selectedClaudeAccount {
                Text(selected.name)
                    .panelFont(size: 11, weight: .semibold)
                    .foregroundColor(TerminalColors.secondaryText)
                    .lineLimit(1)
            }
            HStack(spacing: 0) {
                if showsSpend {
                    PanelTextAction(
                        title: "All",
                        role: isShowingAllClaudeAccounts ? .normal : .quiet,
                        size: .tiny,
                        hover: .well,
                        accessibilityLabel: String(localized: "All accounts")
                    ) {
                        selectedClaudeAccountId = Self.allClaudeAccountsId
                    }
                    .accessibilityAddTraits(isShowingAllClaudeAccounts ? .isSelected : [])
                }
                ForEach(claudeAccounts) { account in
                    let isSelected = !isShowingAllClaudeAccounts && account.id == selectedClaudeAccount?.id
                    Button(action: { selectedClaudeAccountId = account.id }) {
                        Circle()
                            .fill(account.color)
                            .frame(width: Self.accountDotSize * panelScale, height: Self.accountDotSize * panelScale)
                            .overlay {
                                if isSelected {
                                    Circle()
                                        .stroke(TerminalColors.primaryText, lineWidth: Self.selectedAccountRingWidth)
                                        .padding(Self.selectedAccountRingInset)
                                }
                            }
                            .frame(width: Self.accountDotHitSize * panelScale, height: Self.accountDotHitSize * panelScale)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(PressableButtonStyle())
                    .help(account.name)
                    .accessibilityLabel(account.name)
                    .accessibilityAddTraits(isSelected ? .isSelected : [])
                }
            }
        }
    }

    /// The limit the page leads with: the fullest fresh window of the tab's provider, else its first window.
    static func focalPeriod(_ periods: [UsagePeriodDisplay]) -> UsagePeriodDisplay? {
        periods.filter { !$0.isStale }.max { $0.percentUsed < $1.percentUsed } ?? periods.first
    }

    private var focalDisplays: [UsagePeriodDisplay] {
        switch resolvedTab {
        case .provider(.claude) where isShowingAllClaudeAccounts: []
        case .provider: periods
        case .antigravity:
            (antigravity?.status?.quotas ?? []).map { UsageMetrics.antigravityDisplay(window: $0) }
        case .all: []
        }
    }

    /// "how close am I to the limit": one serif figure for the limit that matters most, then the other providers' headroom.
    @ViewBuilder private var masthead: some View {
        let focal = Self.focalPeriod(focalDisplays)
        if focal != nil || !elsewhereEntries.isEmpty {
            VStack(alignment: .leading, spacing: 4 * panelScale) {
                if let focal {
                    let name = Self.tabTitle(resolvedTab)
                    let secondary = focal.isStale
                        ? String(localized: "stale data")
                        : focal.resetText.map { UsageMetrics.resetCaption($0, isAheadOfPace: focal.isAheadOfPace) }
                    VStack(alignment: .leading, spacing: 2 * panelScale) {
                        Text(verbatim: "\(name) · \(focal.title)")
                            .panelKicker()
                            .lineLimit(1)
                        HStack(alignment: .firstTextBaseline, spacing: 10 * panelScale) {
                            HStack(alignment: .firstTextBaseline, spacing: 4 * panelScale) {
                                Text(UsageMetrics.percentFigureText(focal.percentUsed))
                                    .panelFigure()
                                    .foregroundColor(focal.percentUsed >= ThemePalette.usageCriticalPercent && !focal.isStale
                                        ? TerminalColors.usageColor(forPercentUsed: focal.percentUsed)
                                        : NightPalette.ink)
                                    .lineLimit(1)
                                    .contentTransition(.numericText())
                                    .animation(Motion.select(ThemeStore.shared.resolved.motion, reduceMotion: reduceMotion), value: focal.percentUsed)
                                Text("used")
                                    .panelFont(size: 11)
                                    .foregroundColor(TerminalColors.secondaryText)
                                    .lineLimit(1)
                            }
                            if let secondary {
                                Text(secondary)
                                    .panelFont(size: 11) { $0.monospacedDigit() }
                                    .foregroundColor(TerminalColors.secondaryText)
                                    .lineLimit(1)
                            }
                        }
                    }
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("\(name), \(focal.title)")
                    .accessibilityValue([UsageMetrics.percentUsedText(focal.percentUsed), secondary].compactMap { $0 }.joined(separator: ", "))
                    .accessibilityAddTraits(.isHeader)
                }
                limitsStrip
            }
            .padding(.bottom, 2 * panelScale)
        }
    }

    /// Each provider's tightest fresh window, for comparing headroom without switching tabs.
    var limitsStripEntries: [UsageWindow] {
        let windows = UsageWindow.all(
            claude: claudeAccounts.isEmpty ? [claudeUsage] : claudeAccounts.map(\.usage),
            codex: codexUsage, devin: devinUsage, antigravity: antigravity)
        let sources = windows.reduce(into: [AgentProvider]()) { if !$0.contains($1.source) { $0.append($1.source) } }
        return sources.compactMap { source in
            UsageWindow.tightest(windows.filter { $0.source == source }, preferring: defaultProvider)
        }
    }

    /// With a focal figure the strip is only "elsewhere": the tab's own provider is already the headline.
    private var elsewhereEntries: [UsageWindow] {
        let entries = limitsStripEntries
        guard Self.focalPeriod(focalDisplays) != nil else { return entries.count > 1 ? entries : [] }
        let own: AgentProvider? = switch resolvedTab {
        case .provider(.claude) where isShowingAllClaudeAccounts: nil
        case .provider(let provider): provider
        case .antigravity: .antigravity
        case .all: nil
        }
        return entries.filter { $0.source != own }
    }

    @ViewBuilder private var limitsStrip: some View {
        let entries = elsewhereEntries
        if !entries.isEmpty {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    ForEach(Array(entries.enumerated()), id: \.offset) { index, entry in
                        if index > 0 {
                            Text("·").foregroundColor(TerminalColors.secondaryText).accessibilityHidden(true)
                        }
                        let tab: UsageTab = entry.source == .antigravity ? .antigravity : .provider(entry.source)
                        LimitsStripButton(entry: entry, panelScale: panelScale) { selectedTab = tab }
                    }
                }
                .padding(.vertical, 6 * panelScale)
            }
            .scrollBounceBehavior(.basedOnSize)
            .panelFont(size: 10) { $0.monospacedDigit() }
            .lineLimit(1)
            .padding(.vertical, -6 * panelScale)
        }
    }

    private var showsSeparateAccountPickerRow: Bool {
        resolvedTab == .provider(.claude) && showsClaudeAccountPicker && tabs.count >= 4
    }

    @ViewBuilder
    private var header: some View {
        let showPicker = resolvedTab == .provider(.claude) && showsClaudeAccountPicker
        if showsSeparateAccountPickerRow {
            VStack(alignment: .leading, spacing: 4 * panelScale) {
                providerToggle
                HStack {
                    Spacer(minLength: 0)
                    claudeAccountPicker
                }
            }
        } else if showsToggle || showPicker || Self.focalPeriod(focalDisplays) == nil {
            HStack(spacing: 8 * panelScale) {
                if showsToggle {
                    providerToggle
                        .layoutPriority(1)
                } else if Self.focalPeriod(focalDisplays) == nil {
                    Text(Self.tabTitle(resolvedTab))
                        .panelKicker()
                }

                Spacer(minLength: 0)

                if showPicker {
                    claudeAccountPicker
                }
            }
        }
    }

    private static let breakdownChevronSize: CGFloat = 9
    private static let accountRowIndent: CGFloat = 12

    private var agentHoursClaudeRoots: [URL] {
        let accountRoots = ClaudeAccountStore.shared.accounts
            .filter(\.isLazyNotchEnabled)
            .map { $0.directory.appendingPathComponent("projects", isDirectory: true) }
        return AgentHoursScanner.Sources.deduplicatedURLs(
            AgentHoursScanner.Sources.defaultClaudeProjectsRoots() + accountRoots
        )
    }

    private var earliestLedgerDayInLastWeek: Date? {
        reportMemo.value("earliest-ledger-day", nil, allStoreScans) { buildEarliestLedgerDayInLastWeek() }
    }

    private func buildEarliestLedgerDayInLastWeek() -> Date? {
        let calendar = costStore.calendar
        let todayStart = calendar.startOfDay(for: Date())
        guard let weekStart = calendar.date(byAdding: .day, value: -(AgentHoursReport.maxDays - 1), to: todayStart) else {
            return nil
        }
        let allBuckets = DailyCostReport.merged([
            claudeCostBuckets,
            codexCostStore.buckets,
            devinCostStore.buckets,
            antigravity?.costStore.buckets ?? [:],
        ])
        let startKey = DailyCostReport.dayKey(weekStart, calendar: calendar)
        let todayKey = DailyCostReport.dayKey(todayStart, calendar: calendar)
        guard let earliestKey = allBuckets.keys.filter({ key in
            key.count == 10 && key >= startKey && key <= todayKey && !(allBuckets[key]?.isEmpty ?? true)
        }).min() else {
            return nil
        }
        return DailyCostReport.date(fromDayKey: earliestKey, calendar: calendar)
    }

    /// Provider totals inside the Usage scroll view.
    @ViewBuilder private var providerBreakdown: some View {
        VStack(alignment: .leading, spacing: 10) {
            ForEach(costsByProvider.filter { Self.hasSpend(in: $0.report) }, id: \.provider) { entry in
                if entry.provider == .claude, canExpandClaudeAccounts {
                    Button {
                        withAnimation(Motion.select(ThemeStore.shared.resolved.motion, reduceMotion: reduceMotion)) { isClaudeAccountsExpanded.toggle() }
                    } label: {
                        providerBreakdownRow(
                            name: entry.provider.displayName,
                            color: ChartPalette.current.tone(for: .claude),
                            report: entry.report,
                            isExpanded: isClaudeAccountsExpanded)
                            .widenHitArea(h: 4, v: 5)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(PressableButtonStyle())
                    .accessibilityElement(children: .combine)
                    .accessibilityValue(isClaudeAccountsExpanded ? String(localized: "Expanded") : String(localized: "Collapsed"))
                    if isClaudeAccountsExpanded {
                        ForEach(claudeAccountsWithSpend) { account in
                            providerBreakdownRow(name: account.name, color: readableDotColor(account.color), report: account.cost.flatMap(storeReport))
                                .padding(.leading, Self.accountRowIndent * panelScale)
                        }
                    }
                } else {
                    providerBreakdownRow(
                        name: entry.provider.displayName,
                        color: ChartPalette.current.tone(for: ChartSeries(rawValue: entry.provider.rawValue) ?? .claude),
                        report: entry.report)
                }
            }
            if Self.hasSpend(in: antigravityReport) {
                providerBreakdownRow(
                    name: Self.antigravityName, color: ChartPalette.current.tone(for: .antigravity), report: antigravityReport,
                    showsEstimate: true)
                Text("Antigravity is a plan, so its bars here are an estimate at Gemini API prices.")
                    .panelFont(size: 10)
                    .foregroundColor(TerminalColors.secondaryText)
            }
        }
        .padding(.top, 4 * panelScale)
    }

    /// Claude account rows inside the Usage scroll view.
    @ViewBuilder private var claudeAccountBreakdown: some View {
        VStack(alignment: .leading, spacing: 10 * panelScale) {
            ForEach(claudeAccounts) { account in
                providerBreakdownRow(name: account.name, color: readableDotColor(account.color), report: account.cost.flatMap(storeReport))
            }
        }
        .padding(.top, 4 * panelScale)
    }

    private func readableDotColor(_ color: Color) -> Color {
        let palette = ThemeStore.shared.resolved.palette
        guard ChartPalette.isLight(palette) else { return color }
        return ThemePalette.darkened(color, against: palette.ground, targetContrast: ChartPalette.minimumMarkContrast)
    }

    private func costReport(for provider: AgentProvider) -> DailyCostReport? {
        switch provider {
        case .claude: claudeCostReport
        case .codex: storeReport(codexCostStore)
        case .devin: storeReport(devinCostStore)
        case .antigravity: antigravityReport
        case .cursor, .opencode, .gemini, .copilot: nil
        }
    }

    @ViewBuilder private func providerBreakdownRow(
        name: String, color: Color, report: DailyCostReport?, isExpanded: Bool? = nil, showsEstimate: Bool = false
    ) -> some View
    {
        if let report {
            HStack(spacing: 6) {
                Circle()
                    .fill(color)
                    .frame(width: 6 * panelScale, height: 6 * panelScale)
                    .accessibilityHidden(true)
                Text(name)
                    .panelFont(size: 13, weight: .semibold)
                    .foregroundColor(NightPalette.ink)
                    .lineLimit(1)
                if let isExpanded {
                    Image(systemName: "chevron.down")
                        .panelIcon(size: Self.breakdownChevronSize, weight: .semibold)
                        .foregroundColor(TerminalColors.secondaryText)
                        .rotationEffect(.degrees(isExpanded ? 0 : -90))
                        .accessibilityHidden(true)
                }
                Spacer(minLength: 8)
                Text(Self.breakdownDetail(report, showsEstimate: showsEstimate))
                    .panelFont(size: 11) { $0.monospacedDigit() }
                    .foregroundColor(TerminalColors.secondaryText)
                    .lineLimit(1)
            }
        }
    }

    /// `showsEstimate`: in the All tab a token-based provider's bars are an API-price estimate, so its row shows
    /// that estimate ("≈ $…") and the rows add up to the total above them.
    static func breakdownDetail(_ report: DailyCostReport, showsEstimate: Bool = false) -> String {
        var parts = [String(localized: "\(CostStatFormatter.tokens(report.windowTokens)) tokens")]
        if !report.provider.isTokenBased {
            parts.insert(CostStatFormatter.usd(report.windowCostUSD), at: 0)
        } else if showsEstimate {
            parts.insert("≈ " + CostStatFormatter.usd(report.windowCostUSD), at: 0)
        }
        if let topModel = report.topModel {
            parts.append(CostStatFormatter.modelName(topModel, compact: false))
        }
        return parts.joined(separator: " · ")
    }

    static let antigravityName = "Antigravity"

    /// The plan tier, plus the first day the relay counted: earlier days were never measured, so an empty
    /// chart before it is "not tracked", not "no usage".
    static func antigravityCaption(planTier: String?, firstDayKey: String?, calendar: Calendar = .autoupdatingCurrent) -> String? {
        var parts = planTier.map { [$0] } ?? []
        if let key = firstDayKey, let day = DailyCostReport.date(fromDayKey: key, calendar: calendar) {
            let since = day.formatted(.dateTime.day().month(.abbreviated))
            parts.append(String(localized: "Counting since \(since)"))
        }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }

    private static func tabTitle(_ tab: UsageTab) -> String {
        switch tab {
        case .provider(let provider): provider.displayName
        case .antigravity: antigravityName
        case .all: String(localized: "Combined")
        }
    }

    private var providerToggle: some View {
        let useCompactTabs = tabs.count > 3 || (resolvedTab == .provider(.claude) && showsClaudeAccountPicker)
        return QuietTabs(
            items: tabs.map { QuietTabItem(id: $0, title: Self.tabTitle($0)) },
            selection: Binding(get: { resolvedTab }, set: { selectedTab = $0 }),
            size: useCompactTabs ? .compact : .regular
        )
    }
}


private struct LimitsStripButton: View {
    let entry: UsageWindow
    let panelScale: CGFloat
    let action: () -> Void
    @State private var isHovered = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 4 * panelScale) {
                Circle()
                    .fill(entry.source.dotColor)
                    .frame(width: 6 * panelScale, height: 6 * panelScale)
                    .accessibilityHidden(true)
                Text(entry.isWeekly
                     ? String(localized: "\(entry.source.displayName) weekly \(entry.percentage)%")
                     : String(localized: "\(entry.name) \(entry.percentage)%"))
                    .foregroundColor(entry.percentage >= ThemePalette.usageCriticalPercent
                        ? TerminalColors.usageColor(forPercentUsed: entry.percentage)
                        : (isHovered ? TerminalColors.primaryText : TerminalColors.secondaryText))
                    .underline(isHovered)
            }
            .widenHitArea(h: 4, v: 6)
        }
        .buttonStyle(PressableButtonStyle())
        .onHover { isHovered = $0 }
        .help(entry.tooltip())
        .accessibilityLabel(entry.tooltip())
    }
}

/// Reports built for the Usage page, kept until a store scans again. Building one walks the whole ledger and
/// `body` asks for the same ones many times per pass.
@MainActor
final class CostReportMemo {
    private struct Key: Hashable {
        let tag: String
        let range: CostRange?
        let scans: [Date?]
    }

    private final class Box<T> {
        let value: T
        init(_ value: T) { self.value = value }
    }

    private var values: [Key: Any] = [:]

    func value<T>(_ tag: String, _ range: CostRange?, _ scans: [Date?], _ build: () -> T) -> T {
        let key = Key(tag: tag, range: range, scans: scans)
        if let hit = (values[key] as? Box<T>)?.value { return hit }
        let built = build()
        if values.count > 64 { values.removeAll() }
        values[key] = Box(built)
        return built
    }
}
