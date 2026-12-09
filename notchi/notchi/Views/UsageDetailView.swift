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
    /// Every Claude account running notchi; with two or more, the Claude tab can switch between them.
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
    static let allClaudeAccountsId = "notchi.allClaudeAccounts"

    enum UsageTab: Hashable {
        case provider(AgentProvider)
        case antigravity
        case all
    }

    @State private var selectedTab: UsageTab
    @State private var selectedClaudeAccountId: String?
    @State private var isClaudeAccountsExpanded = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var selectedRange: CostRange
    @Environment(\.panelScale) private var panelScale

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
        initialRange: CostRange = AppSettings.costRange
    ) {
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
        _selectedTab = State(initialValue: .provider(defaultProvider))
        #if DEBUG
        // Captures: NOTCHDECK_USAGE_TAB=all|antigravity opens that tab.
        switch ProcessInfo.processInfo.environment["NOTCHDECK_USAGE_TAB"] {
        case "all": _selectedTab = State(initialValue: .all)
        case "antigravity": _selectedTab = State(initialValue: .antigravity)
        default: break
        }
        #endif
        _selectedRange = State(initialValue: initialRange)
    }

    private func selectRange(_ newRange: CostRange) {
        selectedRange = newRange
        AppSettings.costRange = newRange
    }

    private static func hasSpend(in report: DailyCostReport?) -> Bool {
        guard let report else { return false }
        return report.windowCostUSD > 0 || report.windowTokens > 0
    }

    var claudeHasData: Bool {
        claudeUsage.hasUsageData || claudeAccounts.contains { $0.usage.hasUsageData }
            || claudeCostStores.contains { Self.hasSpend(in: $0.report(for: selectedRange)) }
    }

    var showsClaudeAccountPicker: Bool {
        claudeAccounts.count > 1
    }

    var isShowingAllClaudeAccounts: Bool {
        showsClaudeAccountPicker && selectedClaudeAccountId == Self.allClaudeAccountsId
    }

    /// The Claude spend that counts: every account's running notchi, else the default one's.
    private var claudeCostStores: [CostHistoryStore] {
        claudeAccounts.isEmpty ? [costStore] : claudeAccounts.compactMap(\.cost)
    }

    /// Every Claude account's spend, one stack per account; nil while no account has a cost history.
    var claudeAccountsCostReport: DailyCostReport? {
        let series = claudeAccounts.compactMap { account in account.cost.map { (key: account.id, buckets: $0.buckets) } }
        guard !series.isEmpty else { return nil }
        return DailyCostReport.combined(
            series, provider: .claude, range: selectedRange, now: Date(), calendar: costStore.calendar)
    }

    /// The accounts the All tab lists under Claude when expanded, in account order.
    var claudeAccountsWithSpend: [ClaudeAccountUsage] {
        claudeAccounts.filter { account in Self.hasSpend(in: account.cost?.report(for: selectedRange)) }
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
        guard let selectedClaudeAccount else { return costStore.report(for: selectedRange) }
        return selectedClaudeAccount.cost?.report(for: selectedRange)
    }

    /// All Claude spend, for the tab comparing providers.
    private var claudeTotalCostReport: DailyCostReport? {
        claudeAccountsCostReport ?? claudeCostStores.first?.report(for: selectedRange)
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
            UsageMetrics.periodDisplay(title: String(localized: "Session"), usage: usage.currentUsage, isStale: stale),
            UsageMetrics.periodDisplay(title: String(localized: "Weekly"), usage: usage.currentWeeklyUsage, isStale: heldOver),
            UsageMetrics.periodDisplay(
                title: usage.currentModelUsageName.map { String(localized: "\($0) weekly") } ?? String(localized: "Model"),
                usage: usage.currentModelUsage,
                isStale: heldOver
            ),
        ].compactMap { $0 }
    }

    var codexHasData: Bool {
        codexUsage.hasUsageData || Self.hasSpend(in: codexCostStore.report(for: selectedRange))
    }

    var devinHasData: Bool {
        devinUsage.hasUsageData || Self.hasSpend(in: devinCostStore.report(for: selectedRange))
    }

    var antigravityHasData: Bool {
        antigravity?.isShown == true
    }

    private var antigravityReport: DailyCostReport? {
        antigravity?.costStore.report(for: selectedRange)
    }

    private var costsByProvider: [(provider: AgentProvider, buckets: DayModelBuckets, report: DailyCostReport?)] {
        [
            (.claude, claudeCostBuckets, claudeTotalCostReport),
            (.codex, codexCostStore.buckets, codexCostStore.report(for: selectedRange)),
            (.devin, devinCostStore.buckets, devinCostStore.report(for: selectedRange)),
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
        case .antigravity:
            return .provider(Self.resolvedProvider(
                selected: defaultProvider,
                claudeHasData: claudeHasData,
                codexHasData: codexHasData,
                devinHasData: devinHasData
            ))
        case .all:
            return .provider(Self.resolvedProvider(
                selected: defaultProvider,
                claudeHasData: claudeHasData,
                codexHasData: codexHasData,
                devinHasData: devinHasData
            ))
        case .provider(let provider):
            return .provider(Self.resolvedProvider(
                selected: provider,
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
                UsageMetrics.periodDisplay(title: String(localized: "Session"), usage: codexUsage.currentUsage, isStale: stale),
                UsageMetrics.periodDisplay(title: String(localized: "Weekly"), usage: codexUsage.currentWeeklyUsage, isStale: stale),
                UsageMetrics.periodDisplay(title: String(localized: "Reviews"), usage: codexUsage.currentReviewsUsage, isStale: stale),
            ].compactMap { $0 }
        case .devin:
            return [
                UsageMetrics.periodDisplay(title: String(localized: "Daily"), usage: devinUsage.currentUsage, isStale: devinUsage.isUsageStale),
                UsageMetrics.periodDisplay(title: String(localized: "Weekly"), usage: devinUsage.currentWeeklyUsage, isStale: devinUsage.isUsageStale),
            ].compactMap { $0 }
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
        let otherProviders: [(key: String, buckets: DayModelBuckets)] = [
            (CostProvider.codex.rawValue, codexCostStore.buckets),
            (CostProvider.devin.rawValue, devinCostStore.buckets),
            (CostProvider.antigravity.rawValue, antigravity?.costStore.buckets ?? [:]),
        ]
        let claude: [(key: String, buckets: DayModelBuckets)] = splittingClaudeAccounts
            ? claudeAccountsWithSpend.compactMap { account in account.cost.map { (account.id, $0.buckets) } }
            : [(CostProvider.claude.rawValue, claudeCostBuckets)]
        return DailyCostReport.combined(
            claude + otherProviders, provider: .claude,
            range: selectedRange, now: Date(), calendar: costStore.calendar)
    }

    private var allTabSeries: [CostSeries] {
        guard isSplittingClaudeAccounts else { return CostSeries.providers }
        let accounts = claudeAccountsWithSpend.map { CostSeries(key: $0.id, name: $0.name, color: $0.color) }
        return accounts + CostSeries.providers.filter { $0.key != CostProvider.claude.rawValue }
    }

    private static let chartHeight: CGFloat = 120
    private static let pairedChartHeight: CGFloat = 108
    private static let stepperChartHeight: CGFloat = 96
    private static let sectionSpacing: CGFloat = 15

    private var activeChartHeight: CGFloat {
        if selectedRange.showsStepper { return Self.stepperChartHeight }
        return selectedRange.showsToday ? Self.pairedChartHeight : Self.chartHeight
    }

    @ViewBuilder private var costDashboard: some View {
        switch resolvedTab {
        case .provider(let provider):
            CostDashboardView(
                report: costReport(for: provider),
                sizingPeerReports: (costsByProvider.filter { $0.provider != provider }.map(\.report)
                    + [combinedReport]).compactMap { $0 },
                series: provider == .claude && isShowingAllClaudeAccounts ? claudeAccountSeries : [],
                chartHeight: activeChartHeight,
                range: selectedRange,
                calendar: costStore.calendar,
                onRangeChange: selectRange)
        case .antigravity:
            CostDashboardView(
                report: antigravityReport,
                sizingPeerReports: [],
                chartHeight: activeChartHeight,
                range: selectedRange,
                calendar: costStore.calendar,
                onRangeChange: selectRange)
        case .all:
            CostDashboardView(
                report: showsAllTab ? allTabCostReport(splittingClaudeAccounts: isSplittingClaudeAccounts) : nil,
                sizingPeerReports: costsByProvider.compactMap(\.report),
                series: allTabSeries,
                chartHeight: activeChartHeight,
                range: selectedRange,
                calendar: costStore.calendar,
                onRangeChange: selectRange)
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

    private var usageRowCount: Int {
        periods.count + (extraUsage == nil ? 0 : 1) + (codexCreditsUSD == nil ? 0 : 1)
            + (showsUnlimitedCredits ? 1 : 0) + (showsDevinNoQuotaPlan ? 1 : 0)
    }

    @ViewBuilder private var usageRows: some View {
        ForEach(periods, id: \.title) { period in
            UsagePeriodRowView(display: period)
        }

        if let extraUsage {
            ExtraUsageRowView(display: extraUsage)
        }

        if showsUnlimitedCredits {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text("No spending cap")
                    .panelFont(size: 14, weight: .semibold)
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

    @ViewBuilder private var antigravityRows: some View {
        if let status = antigravity?.status {
            ForEach(status.quotas) { window in
                UsagePeriodRowView(display: UsageMetrics.periodDisplay(
                    title: window.title, usage: window.period, isStale: window.period.resetDate.map { $0 <= Date() } ?? false)!)
            }
            if let caption = Self.antigravityCaption(planTier: status.planTier, firstDayKey: antigravity?.costStore.buckets.keys.min()) {
                Text(caption)
                    .panelFont(size: 10)
                    .foregroundColor(TerminalColors.secondaryText)
                    .lineLimit(1)
            }
        } else if antigravity?.isConnected == true {
            // Connected, but agy hasn't refreshed its statusline since: say what fills this in.
            Text("Open agy to load your quota. It updates whenever agy refreshes its status line.")
                .panelFont(size: 11)
                .foregroundColor(TerminalColors.secondaryText)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Self.sectionSpacing) {
            limitsStrip
                .padding(.bottom, -6)

            header
                .padding(.bottom, -4)

            costDashboard
                .padding(.bottom, 2)

            switch resolvedTab {
            case .provider(.claude) where isShowingAllClaudeAccounts:
                claudeAccountBreakdown
            case .provider:
                ScrollView(.vertical, showsIndicators: false) {
                    VStack(alignment: .leading, spacing: Self.sectionSpacing) { usageRows }
                }
                .scrollBounceBehavior(.basedOnSize)
            case .antigravity:
                ScrollView(.vertical, showsIndicators: false) {
                    VStack(alignment: .leading, spacing: Self.sectionSpacing) { antigravityRows }
                }
                .scrollBounceBehavior(.basedOnSize)
            case .all:
                providerBreakdown
            }
        }
        .frame(maxWidth: .infinity, alignment: .topLeading)
        .onAppear { antigravity?.startPolling() }
        .onDisappear { antigravity?.stopPolling() }
    }

    private static let accountDotSize: CGFloat = 8
    private static let accountDotHitSize: CGFloat = 16
    private static let selectedAccountRingWidth: CGFloat = 1.5
    private static let selectedAccountRingInset: CGFloat = -2.5

    /// Sits on the header line, so switching accounts never changes the page's height.
    private var claudeAccountPicker: some View {
        HStack(spacing: 6) {
            // The highlighted All chip already says it, so no label then.
            if !isShowingAllClaudeAccounts, let selected = selectedClaudeAccount {
                Text(selected.name)
                    .panelFont(size: 11, weight: .semibold)
                    .foregroundColor(TerminalColors.secondaryText)
                    .lineLimit(1)
            }
            HStack(spacing: 2) {
                Button(action: { selectedClaudeAccountId = Self.allClaudeAccountsId }) {
                    Text("All")
                        .panelFont(size: 10, weight: .semibold)
                        .foregroundColor(isShowingAllClaudeAccounts ? TerminalColors.primaryText : TerminalColors.dimmedText)
                        .padding(.horizontal, 4)
                        .frame(height: Self.accountDotHitSize * panelScale)
                        .background(
                            RoundedRectangle(cornerRadius: 4)
                                .fill(isShowingAllClaudeAccounts ? TerminalColors.hoverBackground : .clear)
                        )
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .help(String(localized: "All accounts"))
                .accessibilityLabel(String(localized: "All accounts"))
                .accessibilityAddTraits(isShowingAllClaudeAccounts ? .isSelected : [])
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
                    .buttonStyle(.plain)
                    .help(account.name)
                    .accessibilityLabel(account.name)
                    .accessibilityAddTraits(isSelected ? .isSelected : [])
                }
            }
        }
    }

    /// Each provider's tightest fresh window, for comparing headroom without switching tabs.
    var limitsStripEntries: [UsageWindow] {
        let windows = UsageWindow.all(
            claude: claudeAccounts.isEmpty ? [claudeUsage] : claudeAccounts.map(\.usage),
            codex: codexUsage, devin: devinUsage, antigravity: antigravity)
        let sources = windows.reduce(into: [UsageWindow.Source]()) { if !$0.contains($1.source) { $0.append($1.source) } }
        return sources.compactMap { source in
            UsageWindow.tightest(windows.filter { $0.source == source }, preferring: defaultProvider)
        }
    }

    @ViewBuilder private var limitsStrip: some View {
        let entries = limitsStripEntries
        if entries.count > 1 {
            HStack(spacing: 6) {
                ForEach(Array(entries.enumerated()), id: \.offset) { index, entry in
                    if index > 0 {
                        Text("·").foregroundColor(TerminalColors.secondaryText)
                    }
                    let tab: UsageTab = switch entry.source {
                    case .provider(let provider): .provider(provider)
                    case .antigravity: .antigravity
                    }
                    Button(action: { selectedTab = tab }) {
                        HStack(spacing: 4) {
                            Circle().fill(entry.source.dotColor).frame(width: 6 * panelScale, height: 6 * panelScale)
                            Text(entry.isWeekly
                                 ? String(localized: "\(entry.source.displayName) \(entry.percentage)% weekly")
                                 : String(localized: "\(entry.source.displayName) \(entry.percentage)%"))
                                .foregroundColor(TerminalColors.secondaryText)
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .help(entry.tooltip())
                    .accessibilityLabel(entry.tooltip())
                }
            }
            .panelFont(size: 11, weight: .medium) { $0.monospacedDigit() }
            .lineLimit(1)
        }
    }

    private var header: some View {
        HStack(spacing: 10) {
            if showsToggle {
                providerToggle
            } else {
                Text(Self.tabTitle(resolvedTab))
                    .panelFont(size: 13, weight: .semibold)
                    .foregroundColor(TerminalColors.primaryText)
            }

            Spacer()

            if resolvedTab == .provider(.claude), showsClaudeAccountPicker {
                claudeAccountPicker
            }
        }
    }

    private static let breakdownChevronSize: CGFloat = 9
    private static let accountRowIndent: CGFloat = 12

    /// Scrolls within the panel's fixed height once Claude's accounts are expanded.
    @ViewBuilder private var providerBreakdown: some View {
        ScrollView(.vertical, showsIndicators: false) {
            VStack(alignment: .leading, spacing: 10) {
                ForEach(costsByProvider.filter { Self.hasSpend(in: $0.report) }, id: \.provider) { entry in
                    if entry.provider == .claude, canExpandClaudeAccounts {
                        Button {
                            withAnimation(Motion.select(ThemeStore.shared.resolved.motion, reduceMotion: reduceMotion)) { isClaudeAccountsExpanded.toggle() }
                        } label: {
                            providerBreakdownRow(
                                name: entry.provider.displayName,
                                color: TerminalColors.claudeOrange,
                                report: entry.report,
                                isExpanded: isClaudeAccountsExpanded)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        if isClaudeAccountsExpanded {
                            ForEach(claudeAccountsWithSpend) { account in
                                providerBreakdownRow(name: account.name, color: account.color, report: account.cost?.report(for: selectedRange))
                                    .padding(.leading, Self.accountRowIndent * panelScale)
                            }
                        }
                    } else {
                        providerBreakdownRow(
                            name: entry.provider.displayName,
                            color: entry.provider.accentColor,
                            report: entry.report)
                    }
                }
                if Self.hasSpend(in: antigravityReport) {
                    providerBreakdownRow(
                        name: Self.antigravityName, color: TerminalColors.antigravityAccent, report: antigravityReport,
                        showsEstimate: true)
                    Text("Antigravity is a plan, so its bars here are an estimate at Gemini API prices.")
                        .panelFont(size: 10)
                        .foregroundColor(TerminalColors.secondaryText)
                }
            }
            .padding(.top, 5)
        }
        .scrollBounceBehavior(.basedOnSize)
    }

    /// Scrolls within the panel's fixed height, which only fits a handful of accounts.
    @ViewBuilder private var claudeAccountBreakdown: some View {
        ScrollView(.vertical, showsIndicators: false) {
            VStack(alignment: .leading, spacing: 10) {
                ForEach(claudeAccounts) { account in
                    providerBreakdownRow(name: account.name, color: account.color, report: account.cost?.report(for: selectedRange))
                }
            }
            .padding(.top, 5)
        }
        .scrollBounceBehavior(.basedOnSize)
    }

    private func costReport(for provider: AgentProvider) -> DailyCostReport? {
        switch provider {
        case .claude: claudeCostReport
        case .codex: codexCostStore.report(for: selectedRange)
        case .devin: devinCostStore.report(for: selectedRange)
        }
    }

    @ViewBuilder private func providerBreakdownRow(
        name: String, color: Color, report: DailyCostReport?, isExpanded: Bool? = nil, showsEstimate: Bool = false
    ) -> some View
    {
        if let report {
            HStack(spacing: 6) {
                Circle().fill(color).frame(width: 6, height: 6)
                Text(name)
                    .panelFont(size: 13, weight: .semibold)
                    .foregroundColor(TerminalColors.primaryText)
                    .lineLimit(1)
                if let isExpanded {
                    Image(systemName: "chevron.down")
                        .panelIcon(size: Self.breakdownChevronSize, weight: .semibold)
                        .foregroundColor(TerminalColors.secondaryText)
                        .rotationEffect(.degrees(isExpanded ? 0 : -90))
                }
                Spacer(minLength: 8)
                Text(Self.breakdownDetail(report, showsEstimate: showsEstimate))
                    .panelFont(size: 11)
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
        case .all: String(localized: "All")
        }
    }

    private var providerToggle: some View {
        HStack(spacing: 4) {
            ForEach(tabs, id: \.self) { tab in
                let tabShape = RoundedRectangle(cornerRadius: themedRadius(11 * panelScale))
                Button(action: { selectedTab = tab }) {
                    Text(Self.tabTitle(tab))
                        .panelFont(size: 11, weight: .semibold)
                        .foregroundColor(
                            resolvedTab == tab
                                ? TerminalColors.primaryText
                                : TerminalColors.secondaryText
                        )
                        .lineLimit(1)
                        .padding(.horizontal, 10)
                        .frame(height: 22 * panelScale)
                        .background(tabShape.fill(resolvedTab == tab ? NightPalette.well : .clear))
                        .contentShape(tabShape)
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(resolvedTab == tab ? .isSelected : [])
            }
        }
        .padding(.leading, -10)
    }
}

private struct UsageProgressBar: View {
    let percentUsed: Int
    let color: Color
    @Environment(\.panelScale) private var panelScale

    var body: some View {
        GeometryReader { geometry in
            ZStack(alignment: .leading) {
                RoundedRectangle(cornerRadius: 3)
                    .fill(TerminalColors.subtleBackground)
                RoundedRectangle(cornerRadius: 3)
                    .fill(color)
                    .frame(width: geometry.size.width * Double(min(max(percentUsed, 0), 100)) / 100)
            }
        }
        .frame(height: 5 * panelScale)
    }
}

struct UsagePeriodRowView: View {
    let display: UsagePeriodDisplay
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let color = display.isStale
            ? TerminalColors.dimmedText
            : TerminalColors.usageColor(forPercentUsed: display.percentUsed)
        VStack(alignment: .leading, spacing: 7) {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(display.title)
                    .panelFont(size: 13, weight: .semibold)
                    .foregroundColor(TerminalColors.primaryText)
                    .lineLimit(1)
                    .layoutPriority(1)
                if display.isStale {
                    Text("stale data")
                        .panelFont(size: 10)
                        .foregroundColor(TerminalColors.secondaryText)
                        .lineLimit(1)
                } else if let resetText = display.resetText {
                    Text(resetText)
                        .panelFont(size: 10)
                        .foregroundColor(TerminalColors.secondaryText)
                        .lineLimit(1)
                }
                Spacer(minLength: 4)
                Text("\(display.percentUsed)%")
                    .panelFont(size: 11, weight: .semibold, transform: { $0.monospacedDigit() })
                    .foregroundColor(color)
                    .lineLimit(1)
                    .fixedSize()
                    .contentTransition(.numericText())
                    .animation(Motion.select(ThemeStore.shared.resolved.motion, reduceMotion: reduceMotion), value: display.percentUsed)
            }
            UsageProgressBar(percentUsed: display.percentUsed, color: color)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(display.title)
        .accessibilityValue(display.isStale
            ? String(localized: "\(display.percentUsed)%, stale data")
            : [String(localized: "\(display.percentUsed)%"), display.resetText].compactMap { $0 }.joined(separator: ", "))
    }
}

struct DevinNoQuotaPlanRowView: View {
    let planName: String?
    let isStale: Bool

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            if let planName {
                Text("\(planName) plan")
                    .panelFont(size: 14, weight: .semibold)
                    .foregroundColor(TerminalColors.secondaryText)
                    .lineLimit(1)
                    .layoutPriority(1)
            }
            Group {
                if isStale {
                    Text("stale data")
                } else {
                    Text("No daily or weekly quota")
                }
            }
                .panelFont(size: 10)
                .foregroundColor(TerminalColors.dimmedText)
                .lineLimit(1)
        }
    }
}

struct ExtraUsageRowView: View {
    let display: ExtraUsageDisplay
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let color = TerminalColors.usageColor(forPercentUsed: display.percentUsed)
        VStack(alignment: .leading, spacing: 7) {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text("Extra usage")
                    .panelFont(size: 14, weight: .semibold)
                    .foregroundColor(TerminalColors.primaryText)
                    .lineLimit(1)
                    .layoutPriority(1)
                Text(verbatim: "\(Self.currency(display.usedUSD)) / \(Self.currency(display.monthlyLimitUSD))")
                    .panelFont(size: 10)
                    .foregroundColor(TerminalColors.secondaryText)
                    .lineLimit(1)
                Spacer(minLength: 4)
                Text("\(display.percentUsed)%")
                    .panelFont(size: 11, weight: .semibold, transform: { $0.monospacedDigit() })
                    .foregroundColor(color)
                    .lineLimit(1)
                    .fixedSize()
                    .contentTransition(.numericText())
                    .animation(Motion.select(ThemeStore.shared.resolved.motion, reduceMotion: reduceMotion), value: display.percentUsed)
            }
            UsageProgressBar(percentUsed: display.percentUsed, color: color)
        }
    }

    static func currency(_ value: Double) -> String {
        let fractionDigits = value == value.rounded() ? 0 : 2
        return value.formatted(
            .currency(code: "USD")
                .locale(Locale(identifier: "en_US"))
                .precision(.fractionLength(fractionDigits))
        )
    }
}

struct CodexCreditsRowView: View {
    let remainingUSD: Double

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text("Extra usage")
                .panelFont(size: 14, weight: .semibold)
                .foregroundColor(TerminalColors.primaryText)
            HStack {
                Text(String(localized: "\(String(format: "$%.2f", remainingUSD)) remaining"))
                    .foregroundColor(TerminalColors.secondaryText)
                Spacer()
            }
            .panelFont(size: 10)
        }
    }
}
