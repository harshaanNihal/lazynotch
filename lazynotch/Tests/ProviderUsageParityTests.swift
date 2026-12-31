import XCTest
@testable import lazynotch

/// B3 parity: the pre-ProviderUsage `UsageWindow.all` and collapsed-ring switches, frozen here, against the
/// `ProviderUsage` surface for every provider state. Services are built with injected state only.
@MainActor
final class ProviderUsageParityTests: XCTestCase {
    // MARK: - Frozen pre-B3 behaviour

    private enum Legacy {
        @MainActor
        static func all(
            claude: [ClaudeUsageService], codex: CodexUsageService?, devin: DevinUsageService?,
            antigravity: AntigravityStatus?
        ) -> [UsageWindow] {
            var windows: [UsageWindow] = []
            func add(_ source: AgentProvider, _ title: String, weekly: Bool, _ period: QuotaPeriod?, stale: Bool) {
                guard let period else { return }
                windows.append(UsageWindow(source: source, title: title, isWeekly: weekly, period: period, isStale: stale))
            }
            for service in claude {
                add(.claude, String(localized: "Session"), weekly: false, service.currentUsage, stale: service.isUsageStale)
                add(.claude, String(localized: "Weekly"), weekly: true, service.currentWeeklyUsage, stale: service.isWeeklyUsageHeldOver)
                add(.claude, service.currentModelUsageName ?? String(localized: "Model"), weekly: true,
                    service.currentModelUsage, stale: service.isWeeklyUsageHeldOver)
            }
            if let codex, codex.isUsageEnabled {
                add(.codex, String(localized: "Session"), weekly: false, codex.currentUsage, stale: codex.isUsageStale)
                add(.codex, String(localized: "Weekly"), weekly: true, codex.currentWeeklyUsage, stale: codex.isUsageStale)
            }
            if let devin {
                add(.devin, String(localized: "Daily"), weekly: false, devin.currentUsage, stale: devin.isUsageStale)
                add(.devin, String(localized: "Weekly"), weekly: true, devin.currentWeeklyUsage, stale: devin.isUsageStale)
            }
            for window in antigravity?.quotas ?? [] {
                let expired = window.period.resetDate.map { $0 <= Date() } ?? false
                add(.antigravity, window.title, weekly: window.name.contains("weekly") || window.name.contains("7d"),
                    window.period, stale: expired)
            }
            return windows
        }

        static func ringUsage(
            provider: AgentProvider, claudeUsage: QuotaPeriod?, codexSessionUsage: QuotaPeriod?,
            codexWeeklyUsage: QuotaPeriod?, devinDailyUsage: QuotaPeriod?, devinWeeklyUsage: QuotaPeriod?
        ) -> QuotaPeriod? {
            switch provider {
            case .claude: claudeUsage
            case .codex: codexSessionUsage ?? codexWeeklyUsage
            case .devin: devinDailyUsage ?? devinWeeklyUsage
            case .cursor, .opencode, .gemini, .copilot, .antigravity: nil
            }
        }

        static func ringContent(
            isUsageEnabled: Bool, provider: AgentProvider, claudeUsage: QuotaPeriod?,
            codexSessionUsage: QuotaPeriod?, codexWeeklyUsage: QuotaPeriod?, codexHasUnlimitedCredits: Bool,
            devinDailyUsage: QuotaPeriod?, devinWeeklyUsage: QuotaPeriod?, devinHasNoQuota: Bool
        ) -> NotchContentView.CollapsedRingContent? {
            guard isUsageEnabled else { return nil }
            if let usage = ringUsage(
                provider: provider, claudeUsage: claudeUsage, codexSessionUsage: codexSessionUsage,
                codexWeeklyUsage: codexWeeklyUsage, devinDailyUsage: devinDailyUsage, devinWeeklyUsage: devinWeeklyUsage
            ) {
                return .percentage(usage.usagePercentage)
            }
            let hasCodexQuota = codexSessionUsage != nil || codexWeeklyUsage != nil
            switch provider {
            case .codex: return codexHasUnlimitedCredits && !hasCodexQuota ? .unlimited : nil
            case .devin: return devinHasNoQuota ? .unlimited : nil
            case .claude, .cursor, .opencode, .gemini, .copilot, .antigravity: return nil
            }
        }

        static func barIsEnabled(provider: AgentProvider, claude: Bool, codex: Bool, antigravityShown: Bool) -> Bool {
            switch provider {
            case .claude: claude
            case .codex: codex
            case .devin: true
            case .antigravity: antigravityShown
            case .cursor, .opencode, .gemini, .copilot: false
            }
        }

        static func hasUnlimited(provider: AgentProvider, codex: Bool, devin: Bool) -> Bool {
            switch provider {
            case .codex: codex
            case .devin: devin
            case .claude, .cursor, .opencode, .gemini, .copilot, .antigravity: false
            }
        }
    }

    // MARK: - Fixtures (injected state only)

    private static let future = Date().addingTimeInterval(3 * 3600)
    private static func period(_ percent: Double) -> QuotaPeriod { QuotaPeriod(utilization: percent, resetDate: future) }

    private func codexService(enabled: Bool) -> CodexUsageService {
        CodexUsageService(dependencies: CodexUsageServiceDependencies(
            loadAuth: { .signedOut }, fetchAPIUsage: { _ in nil }, now: { Date() }, isUsageEnabled: { enabled }
        ))
    }

    private func claudeService(enabled: Bool) -> ClaudeUsageService {
        var dependencies = ClaudeUsageServiceDependencies.live
        dependencies.isUsageEnabled = { enabled }
        return ClaudeUsageService(dependencies: dependencies)
    }

    private func devinService() -> DevinUsageService {
        DevinUsageService(readUsage: { _ in nil }, now: { Date() }, isDesktopRunning: { false })
    }

    private enum State: CaseIterable { case empty, quota, stale, unlimited, unlimitedWithQuota, weeklyOnly }

    private func configure(_ codex: CodexUsageService, _ state: State) {
        switch state {
        case .empty: break
        case .quota: codex.currentUsage = Self.period(40); codex.currentWeeklyUsage = Self.period(70)
        case .stale: codex.currentUsage = Self.period(40); codex.isUsageStale = true
        case .unlimited: codex.hasUnlimitedCredits = true
        case .unlimitedWithQuota: codex.hasUnlimitedCredits = true; codex.currentUsage = Self.period(10)
        case .weeklyOnly: codex.currentWeeklyUsage = Self.period(55)
        }
    }

    private func configure(_ devin: DevinUsageService, _ state: State) {
        switch state {
        case .empty: break
        case .quota: devin.currentUsage = Self.period(20); devin.currentWeeklyUsage = Self.period(60)
        case .stale: devin.currentUsage = Self.period(20); devin.isUsageStale = true
        case .unlimited: devin.hasNoQuota = true
        case .unlimitedWithQuota: devin.hasNoQuota = true; devin.currentWeeklyUsage = Self.period(5)
        case .weeklyOnly: devin.currentWeeklyUsage = Self.period(35)
        }
    }

    private func configure(_ claude: ClaudeUsageService, _ state: State) {
        switch state {
        case .empty, .unlimited, .unlimitedWithQuota: break
        case .quota:
            claude.currentUsage = Self.period(30); claude.currentWeeklyUsage = Self.period(80)
            claude.currentModelUsage = Self.period(90); claude.currentModelUsageName = "Opus"
        case .stale: claude.currentUsage = Self.period(30); claude.isUsageStale = true
        case .weeklyOnly: claude.currentWeeklyUsage = Self.period(45); claude.currentModelUsage = Self.period(15)
        }
    }

    private func antigravityStatus() throws -> AntigravityStatus {
        let soon = ISO8601DateFormatter().string(from: Self.future)
        let past = ISO8601DateFormatter().string(from: Date().addingTimeInterval(-60))
        let payload = """
        {"plan_tier":"Pro","quota":{"gemini-5h":{"remaining_fraction":0.4,"reset_time":"\(soon)"},
        "gemini-weekly":{"remaining_fraction":0.1,"reset_time":"\(soon)"},
        "gemini-7d":{"remaining_fraction":0.9,"reset_time":"\(past)"}}}
        """
        return try XCTUnwrap(AntigravityStatus(payload: Data(payload.utf8)))
    }

    // MARK: - UsageWindow.all

    func testWindowsMatchLegacyForEveryProviderState() {
        for codexEnabled in [true, false] {
            for state in State.allCases {
                let claude = ClaudeUsageService(), codex = codexService(enabled: codexEnabled), devin = devinService()
                configure(claude, state); configure(codex, state); configure(devin, state)
                XCTAssertEqual(
                    UsageWindow.all([claude, codex, devin]),
                    Legacy.all(claude: [claude], codex: codex, devin: devin, antigravity: nil),
                    "state \(state), codexEnabled \(codexEnabled)"
                )
            }
        }
    }

    func testFourArgumentAllStillMatchesLegacyWithoutAntigravity() {
        let claude = ClaudeUsageService(), codex = codexService(enabled: true), devin = devinService()
        configure(claude, .quota); configure(codex, .quota); configure(devin, .quota)
        XCTAssertEqual(
            UsageWindow.all(claude: [claude], codex: codex, devin: devin, antigravity: nil),
            Legacy.all(claude: [claude], codex: codex, devin: devin, antigravity: nil)
        )
        XCTAssertEqual(UsageWindow.all(claude: [claude], codex: nil, devin: nil, antigravity: nil).count, 3)
    }

    func testAntigravityWindowsMatchLegacy() throws {
        let status = try antigravityStatus()
        XCTAssertEqual(
            AntigravityUsageStore.windows(of: status),
            Legacy.all(claude: [], codex: nil, devin: nil, antigravity: status)
        )
        XCTAssertEqual(AntigravityUsageStore.windows(of: nil), [])
        XCTAssertEqual(AntigravityUsageStore.windows(of: status).filter(\.isStale).count, 1)
    }

    // MARK: - Collapsed ring

    func testRingContentMatchesLegacyForEveryProviderAndState() {
        for provider in AgentProvider.allCases {
            for state in State.allCases {
                for enabled in [true, false] {
                    let claude = ClaudeUsageService(), codex = codexService(enabled: true), devin = devinService()
                    configure(claude, state); configure(codex, state); configure(devin, state)
                    let legacy = Legacy.ringContent(
                        isUsageEnabled: enabled, provider: provider, claudeUsage: claude.currentUsage,
                        codexSessionUsage: codex.currentUsage, codexWeeklyUsage: codex.currentWeeklyUsage,
                        codexHasUnlimitedCredits: codex.hasUnlimitedCredits, devinDailyUsage: devin.currentUsage,
                        devinWeeklyUsage: devin.currentWeeklyUsage, devinHasNoQuota: devin.hasNoQuota
                    )
                    let usages = ProviderUsages.make(claude: claude, codex: codex, devin: devin)
                    XCTAssertEqual(
                        NotchContentView.collapsedRingContent(isUsageEnabled: enabled, usage: usages[provider]),
                        legacy, "\(provider) \(state) enabled \(enabled)"
                    )
                }
            }
        }
    }

    func testRingShowsNothingForADisabledOrEmptyProvider() {
        XCTAssertNil(NotchContentView.collapsedRingContent(isUsageEnabled: true, usage: nil))
        let empty = devinService()
        XCTAssertNil(NotchContentView.collapsedRingContent(isUsageEnabled: true, usage: empty))
        XCTAssertNil(NotchContentView.collapsedRingContent(isUsageEnabled: false, usage: empty))
    }

    // MARK: - Bar enablement and unlimited

    func testEnablementAndUnlimitedMatchLegacy() {
        for claudeOn in [true, false] {
            for codexOn in [true, false] {
                let claude = claudeService(enabled: claudeOn)
                let codex = codexService(enabled: codexOn), devin = devinService()
                codex.hasUnlimitedCredits = true; devin.hasNoQuota = true
                let usages = ProviderUsages.make(claude: claude, codex: codex, devin: devin)
                for provider in [AgentProvider.claude, .codex, .devin] {
                    XCTAssertEqual(
                        usages[provider]?.isEnabled,
                        Legacy.barIsEnabled(provider: provider, claude: claudeOn, codex: codexOn, antigravityShown: false)
                    )
                    XCTAssertEqual(
                        usages[provider]?.isUnlimited,
                        Legacy.hasUnlimited(provider: provider, codex: true, devin: true)
                    )
                }
            }
        }
    }

    func testClaudeServicesCoverTheirAccountSwitch() {
        let on = ClaudeUsageServices(defaultService: ClaudeUsageService(), isUsageEnabled: { true })
        let off = ClaudeUsageServices(defaultService: ClaudeUsageService(), isUsageEnabled: { false })
        XCTAssertTrue(on.isEnabled)
        XCTAssertFalse(off.isEnabled)
        XCTAssertFalse(on.isUnlimited)
    }

    func testOnlyClaudeAndCodexHaveALiveQuotaDisclosure() {
        XCTAssertNotNil(AgentProvider.claude.integration.liveQuotaDisclosure)
        XCTAssertNotNil(AgentProvider.codex.integration.liveQuotaDisclosure)
        XCTAssertNil(AgentProvider.devin.integration.liveQuotaDisclosure)
        XCTAssertNil(AgentProvider.antigravity.integration.liveQuotaDisclosure)
    }

    func testEveryProviderReachesItsUsageThroughItsIntegration() {
        XCTAssertTrue(AgentProvider.claude.integration.usage is ClaudeUsageServices)
        XCTAssertTrue(AgentProvider.codex.integration.usage is CodexUsageService)
        XCTAssertTrue(AgentProvider.devin.integration.usage is DevinUsageService)
        XCTAssertTrue(AgentProvider.antigravity.integration.usage is AntigravityUsageStore)
    }
}
