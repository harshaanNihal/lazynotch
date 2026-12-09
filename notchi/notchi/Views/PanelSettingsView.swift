import SwiftUI

private struct StatusBadge {
    let text: String
    let color: Color
}

enum PanelUsageBadgeState: Equatable {
    case connected
    case setup

    var text: String {
        switch self {
        case .connected:
            String(localized: "Connected")
        case .setup:
            String(localized: "Set up")
        }
    }

    var color: Color {
        switch self {
        case .connected:
            NightPalette.glowInk
        case .setup:
            TerminalColors.secondaryText
        }
    }

    static func resolve(
        isClaudeUsageConnected: Bool,
        hasActiveClaudeSession: Bool,
        hasActiveCodexSession: Bool,
        codexHooksInstalled: Bool,
        hasActiveDevinSessionWithUsage: Bool = false
    ) -> PanelUsageBadgeState {
        if isClaudeUsageConnected {
            return .connected
        }

        if hasActiveClaudeSession {
            return .setup
        }

        if hasActiveCodexSession, codexHooksInstalled {
            return .connected
        }

        if hasActiveDevinSessionWithUsage {
            return .connected
        }

        return .setup
    }
}

struct PanelSettingsView: View {
    @Binding private var path: [SettingsScreen]
    private let sessionStore: SessionStore
    @State private var claudeHooksStatus = IntegrationCoordinator.shared.installStatus(for: .claude)
    @State private var codexHooksStatus = IntegrationCoordinator.shared.installStatus(for: .codex)
    @State private var devinHooksStatus = IntegrationCoordinator.shared.installStatus(for: .devin)
    @State private var claudeHooksEnabled = AppSettings.areHooksEnabled(for: .claude)
    @State private var codexHooksEnabled = AppSettings.areHooksEnabled(for: .codex)
    @State private var devinHooksEnabled = AppSettings.areHooksEnabled(for: .devin)
    @State private var antigravityConnected = AntigravityUsageStore.shared.isConnected
    @State private var antigravityFailed = false
    @State private var areHooksExpanded = false
    @State private var failedAccountKeys: Set<String> = []
    @State private var codexSetup: CodexHookSetup?
    @State private var isCheckingCodex = false
    @State private var codexCheckRevision = 0
    @State private var codexCheckTask: Task<CodexHookSetup, Never>?
    @State private var showingUsageConfirmation = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private var usageConnected: Bool { ClaudeUsageServices.shared.isAnyAccountConnected }

    init(
        path: Binding<[SettingsScreen]> = .constant([]),
        sessionStore: SessionStore? = nil
    ) {
        _path = path
        self.sessionStore = sessionStore ?? .shared
    }

    var body: some View {
        let slides = !reduceMotion && ThemeStore.shared.resolved.motion != .still
        ZStack {
            if path.isEmpty {
                mainSettings
                    .transition(.asymmetric(
                        insertion: !slides ? .opacity : .move(edge: .leading).combined(with: .opacity),
                        removal: !slides ? .opacity : .move(edge: .leading).combined(with: .opacity)
                    ))
            }

            if let screen = path.last {
                subScreen(for: screen)
                    .transition(.asymmetric(
                        insertion: !slides ? .opacity : .move(edge: .trailing).combined(with: .opacity),
                        removal: !slides ? .opacity : .move(edge: .trailing).combined(with: .opacity)
                    ))
            }
        }
        .animation(ThemeStore.shared.resolved.motion == .still ? nil : .easeInOut(duration: 0.2), value: path)
        .padding(.horizontal, SettingsLayout.panelHorizontalPadding)
        .padding(.top, SettingsLayout.topPadding)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .onAppear {
            refreshHookStatuses()
        }
        .task(id: codexCheckRevision) {
            await checkCodexSetup()
        }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            if areHooksExpanded { refreshHookStatuses() }
        }
    }

    private func subScreen(for screen: SettingsScreen) -> some View {
        VStack(alignment: .leading, spacing: SettingsLayout.sectionSpacing) {
            if let title = subScreenTitle(screen) {
                Text(title)
                    .panelFont(size: 13, weight: .semibold)
                    .foregroundColor(TerminalColors.primaryText)
                    .accessibilityAddTraits(.isHeader)
            }
            subScreenContent(for: screen)
        }
    }

    private func subScreenTitle(_ screen: SettingsScreen) -> LocalizedStringKey? {
        switch screen {
        case .general: "General"
        case .appearance: "Appearance"
        case .alerts: "Alerts"
        case .themes: "Theme"
        case .localServices: "Local services"
        case .approvals: "Approvals"
        case .privacy: "What NotchDeck touches"
        case .claudeAccount: nil
        }
    }

    @ViewBuilder
    private func subScreenContent(for screen: SettingsScreen) -> some View {
        switch screen {
        case .general:
            SettingsGeneralView()
        case .appearance:
            SettingsAppearanceView(path: $path)
        case .alerts:
            SettingsAlertsView()
        case .themes:
            ThemesSettingsView()
        case .localServices:
            LocalServicesSettingsView()
        case .claudeAccount(let id):
            ClaudeAccountSettingsView(accountId: id)
        case .approvals:
            ApprovalsSettingsView()
        case .privacy:
            PrivacySettingsView()
        }
    }

    private var mainSettings: some View {
        VStack(alignment: .leading, spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: SettingsLayout.sectionSpacing) {
                    navigationRow(icon: "gearshape", title: "General", screen: .general)
                    navigationRow(icon: "paintbrush", title: "Appearance", screen: .appearance)
                    navigationRow(icon: "bell.badge", title: "Alerts", screen: .alerts)
                    navigationRow(icon: "network", title: "Local services", screen: .localServices)
                    navigationRow(icon: "checkmark.shield", title: "Approvals", screen: .approvals)
                    navigationRow(icon: "lock.shield", title: "What NotchDeck touches", screen: .privacy)
                    Color.clear.frame(height: SettingsLayout.sectionSpacing)
                    integrationsSection
                    Color.clear.frame(height: SettingsLayout.sectionSpacing)
                    aboutSection
                }
            }
            .scrollIndicators(.never)

            Spacer()

            quitSection
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    private func navigationRow(icon: String, title: LocalizedStringKey, screen: SettingsScreen) -> some View {
        Button(action: { path.append(screen) }) {
            SettingsRowView(icon: icon, title: title) {
                Image(systemName: "chevron.right")
                    .panelFont(size: 9, weight: .semibold)
                    .foregroundColor(TerminalColors.dimmedText)
            }
        }
        .buttonStyle(.plain)
    }

    private var integrationsSection: some View {
        VStack(alignment: .leading, spacing: SettingsLayout.sectionSpacing) {
            Button(action: toggleHooksExpanded) {
                SettingsRowView(assetIcon: "ProvidersBot", title: "Providers") {
                    HStack(spacing: 6) {
                        if !areHooksExpanded {
                            let status = hooksSummaryStatus()
                            let members = flockMembers()
                            if !members.isEmpty {
                                ProvidersFlock(members: members, summary: status.text)
                            }
                            if members.isEmpty || hooksSummaryNeedsAction {
                                statusBadge(status)
                            }
                        }
                        Image(systemName: areHooksExpanded ? "chevron.up" : "chevron.down")
                            .panelFont(size: 9, weight: .semibold)
                            .foregroundColor(TerminalColors.dimmedText)
                    }
                }
            }
            .buttonStyle(.plain)

            if areHooksExpanded {
                hooksProviderList
            }

            Button(action: connectUsage) {
                SettingsRowView(icon: "gauge.with.dots.needle.33percent", title: "Usage") {
                    let status = usageStatus()
                    statusBadge(status)
                }
            }
            .buttonStyle(.plain)

            if showingUsageConfirmation {
                LiveQuotaConfirmationCard(
                    provider: .claude,
                    onConfirm: {
                        showingUsageConfirmation = false
                        ClaudeUsageServices.shared.connectAndStartPolling()
                    },
                    onCancel: {
                        showingUsageConfirmation = false
                    }
                )
            }
        }
    }

    private var hooksProviderList: some View {
        VStack(alignment: .leading, spacing: 4) {
            ForEach(ClaudeAccountStore.shared.accounts) { account in
                claudeAccountRow(account)
                if let healthItem = HookHealthService.shared.item(forClaudeAccountKey: account.key) {
                    HookHealthRow(item: healthItem) {
                        reconnectHook(healthItem)
                    }
                }
            }
            hookProviderRow(for: .codex, status: codexHooksStatus)
            if let codexHealth = HookHealthService.shared.item(for: .codex) {
                HookHealthRow(item: codexHealth) {
                    reconnectHook(codexHealth)
                }
            }
            if codexHooksStatus == .installed, codexSetup?.readiness != .approved {
                CodexHookSetupView(
                    setup: codexSetup,
                    isChecking: isCheckingCodex,
                    hasSession: hasCodexSession,
                    recheck: refreshHookStatuses
                )
            }
            hookProviderRow(for: .devin, status: devinHooksStatus)
            if let devinHealth = HookHealthService.shared.item(for: .devin) {
                HookHealthRow(item: devinHealth) {
                    reconnectHook(devinHealth)
                }
            }
            if AntigravityUsageStore.shared.statusline.isAvailable {
                antigravityRow
            }
            HookDiagnosticsCopyButton()
        }
        .padding(.vertical, SettingsLayout.pickerInset)
        .background(TerminalColors.subtleBackground)
        .cornerRadius(themedRadius(8))
    }

    /// Opt-in: points the Antigravity CLI's statusline at NotchDeck's relay, restoring it when turned off.
    private var antigravityRow: some View {
        providerRow(
            dotColor: TerminalColors.antigravityAccent,
            title: UsageDetailView.antigravityName,
            detail: nil,
            heartbeat: nil,
            badge: hookProviderStatus(antigravityFailed ? .failed : antigravityConnected ? .installed : .notInstalled),
            isOn: antigravityConnected,
            isAvailable: true,
            toggle: {
                do {
                    try AntigravityUsageStore.shared.setConnected(!antigravityConnected)
                    antigravityFailed = false
                } catch {
                    antigravityFailed = true
                }
                antigravityConnected = AntigravityUsageStore.shared.isConnected
            },
            open: nil
        )
    }

    private func hookProviderRow(for provider: AgentProvider, status: AgentHookInstallStatus) -> some View {
        providerRow(
            dotColor: provider.accentColor,
            title: provider.displayName,
            detail: nil,
            heartbeat: HookHealthService.shared.lastEventAtByProvider[provider],
            badge: provider == .codex && status == .installed ? codexSetupBadge() : hookProviderStatus(status),
            isOn: hooksEnabled(for: provider),
            isAvailable: status != .providerUnavailable,
            toggle: { toggleHooks(for: provider) },
            open: nil
        )
    }

    /// Each Claude config folder is its own provider entry, like Codex and Devin.
    private func claudeAccountRow(_ account: ClaudeAccount) -> some View {
        let isAvailable = FileManager.default.fileExists(atPath: account.directory.path)
        let status: AgentHookInstallStatus = if !isAvailable {
            .providerUnavailable
        } else if failedAccountKeys.contains(account.key) {
            .failed
        } else {
            account.isNotchiEnabled ? .installed : .disabled
        }
        return providerRow(
            dotColor: account.color.color,
            title: AgentProvider.claude.displayName,
            detail: ClaudeAccountStore.shared.accounts.count > 1 ? account.name : nil,
            // ponytail: events carry no per-account signal here, so every Claude account's dot breathes together.
            heartbeat: HookHealthService.shared.lastEventAtByProvider[.claude],
            badge: hookProviderStatus(status),
            isOn: account.isNotchiEnabled,
            isAvailable: isAvailable,
            toggle: { toggleNotchi(for: account) },
            open: { path.append(.claudeAccount(id: account.id)) }
        )
    }

    /// Shared layout so every provider's dot, badge, switch and chevron column line up.
    private func providerRow(
        dotColor: Color,
        title: String,
        detail: String?,
        heartbeat: Date?,
        badge: StatusBadge,
        isOn: Bool,
        isAvailable: Bool,
        toggle: @escaping () -> Void,
        open: (() -> Void)?
    ) -> some View {
        HStack(spacing: 8) {
            Button(action: toggle) {
                HStack(spacing: 8) {
                    HeartbeatDot(color: dotColor, size: Self.providerDotSize * SettingsLayout.scale, beat: heartbeat)

                    HStack(spacing: 4) {
                        Text(title)
                            .foregroundColor(TerminalColors.primaryText)
                        if let detail {
                            Text(detail)
                                .foregroundColor(TerminalColors.secondaryText)
                        }
                    }
                    .panelFont(size: 11)
                    .lineLimit(1)

                    Spacer()

                    statusBadge(badge)

                    // A provider that isn't installed can't be on, whatever the saved preference says.
                    ToggleSwitch(isOn: isOn && isAvailable)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .disabled(!isAvailable)
            .accessibilityLabel(Text(verbatim: [title, detail].compactMap { $0 }.joined(separator: " ")))
            .accessibilityValue(isOn && isAvailable ? String(localized: "On") : String(localized: "Off"))
            .accessibilityAddTraits(.isToggle)

            Group {
                if let open {
                    Button(action: open) {
                        Image(systemName: "chevron.right")
                            .panelFont(size: 9, weight: .semibold)
                            .foregroundColor(TerminalColors.dimmedText)
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .help(String(localized: "Account settings"))
                    .accessibilityLabel(String(localized: "Account settings"))
                } else {
                    Color.clear
                }
            }
            .frame(width: Self.providerChevronWidth * SettingsLayout.scale)
        }
        .padding(.horizontal, SettingsLayout.pickerOptionHorizontalPadding)
        .padding(.vertical, SettingsLayout.pickerOptionVerticalPadding)
    }

    private static let providerDotSize: CGFloat = 8
    private static let providerChevronWidth: CGFloat = 12

    private func toggleNotchi(for account: ClaudeAccount) {
        if ClaudeAccountStore.shared.setNotchiEnabled(!account.isNotchiEnabled, for: account) {
            failedAccountKeys.remove(account.key)
        } else {
            failedAccountKeys.insert(account.key)
        }
        claudeHooksEnabled = AppSettings.areHooksEnabled(for: .claude)
        claudeHooksStatus = IntegrationCoordinator.shared.installStatus(for: .claude)
        HookHealthService.shared.refresh()
    }

    private func reconnectHook(_ item: HookHealthItem) {
        HookHealthService.shared.reconnect(item)
        refreshHookStatuses()
    }

    /// NotchDeck has no update feed yet, so no update check; the credits name where it started and who drew the mascots.
    private var aboutSection: some View {
        VStack(alignment: .leading, spacing: 2) {
            externalLinkRow(icon: "info.circle", title: "Credits", action: openUpstreamRepo)
                .overlay(alignment: .trailing) {
                    Text("v\(Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.0")")
                        .panelFont(size: 10)
                        .foregroundColor(TerminalColors.dimmedText)
                        .padding(.trailing, 22)
                }
            if ThemeStore.shared.packId == ThemePack.neoMirai.id {
                Text("Neo Mirai is inspired by the Impeccable Neo Mirai world.")
                    .panelFont(size: 10)
                    .foregroundColor(TerminalColors.dimmedText)
                    .padding(.leading, 28)
            }
            Text("Started as a fork of Notchi by sk-ruban (GPL-3.0).")
                .panelFont(size: 10)
                .foregroundColor(TerminalColors.dimmedText)
                .padding(.leading, 28)
            Text(verbatim: MascotCredits.line)
                .panelFont(size: 10)
                .foregroundColor(TerminalColors.dimmedText)
                .padding(.leading, 28)
            }
    }

    private func externalLinkRow(
        icon: String,
        title: LocalizedStringKey,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            SettingsRowView(icon: icon, title: title) {
                Image(systemName: "arrow.up.right")
                    .panelFont(size: 10)
                    .foregroundColor(TerminalColors.dimmedText)
            }
        }
        .buttonStyle(.plain)
    }

    private func openUpstreamRepo() {
        NSWorkspace.shared.open(URL(string: "https://github.com/sk-ruban/notchi")!)
    }

    private var quitSection: some View {
        Button(action: {
            NSApplication.shared.terminate(nil)
        }) {
            HStack {
                Image(systemName: "xmark.circle")
                    .panelFont(size: 13)
                Text("Quit NotchDeck")
                    .panelFont(size: 12, weight: .medium)
            }
            .foregroundColor(TerminalColors.primaryText)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.vertical, SettingsLayout.quitButtonVerticalPadding)
            .padding(.horizontal, SettingsLayout.quitButtonHorizontalPadding)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func connectUsage() {
        if AppSettings.isUsageEnabled {
            ClaudeUsageServices.shared.connectAndStartPolling()
        } else {
            showingUsageConfirmation.toggle()
        }
    }

    private func toggleHooksExpanded() {
        withAnimation(Motion.select(ThemeStore.shared.resolved.motion, reduceMotion: reduceMotion)) {
            areHooksExpanded.toggle()
        }
        if areHooksExpanded {
            refreshHookStatuses()
        }
    }

    private func hooksSummaryStatus() -> StatusBadge {
        let states = availableHookStates()

        guard !states.isEmpty else {
            return StatusBadge(text: String(localized: "Unavailable"), color: TerminalColors.secondaryText)
        }

        let enabledStates = states.filter { $0 != .disabled }
        guard !enabledStates.isEmpty else {
            return StatusBadge(text: String(localized: "Off"), color: TerminalColors.dimmedText)
        }

        if enabledStates.contains(.failed) {
            return StatusBadge(text: String(localized: "Error"), color: TerminalColors.red)
        }

        if codexHooksStatus == .installed, codexSetup?.readiness != .approved {
            return codexSetupBadge(includeProvider: true)
        }

        let installedCount = enabledStates.filter { $0 == .installed }.count
        if installedCount == enabledStates.count {
            return StatusBadge(text: String(localized: "Installed"), color: NightPalette.glowInk)
        }

        if installedCount > 0 {
            return StatusBadge(text: String(localized: "Partial"), color: TerminalColors.secondaryText)
        }

        return StatusBadge(text: String(localized: "Set up"), color: TerminalColors.secondaryText)
    }

    /// Error and "Codex needs approval" keep their words beside the flock; every other summary is the flock alone.
    private var hooksSummaryNeedsAction: Bool {
        availableHookStates().contains(.failed)
            || (codexHooksStatus == .installed && codexSetup != nil && codexSetup?.readiness != .approved)
    }

    private func flockMembers() -> [ProvidersFlock.Member] {
        [(AgentProvider.claude, claudeHooksStatus), (.codex, codexHooksStatus), (.devin, devinHooksStatus)]
            .filter { $0.1 != .providerUnavailable }
            .map { provider, status in
                ProvidersFlock.Member(
                    provider: provider,
                    isInstalled: status == .installed,
                    lastEventAt: HookHealthService.shared.lastEventAtByProvider[provider]
                )
            }
    }

    private func availableHookStates() -> [AgentHookInstallStatus] {
        [claudeHooksStatus, codexHooksStatus, devinHooksStatus].filter { status in
            status != .providerUnavailable
        }
    }

    private func hookProviderStatus(_ status: AgentHookInstallStatus) -> StatusBadge {
        switch status {
        case .installed:
            StatusBadge(text: String(localized: "Installed"), color: NightPalette.glowInk)
        case .notInstalled:
            StatusBadge(text: String(localized: "Install"), color: TerminalColors.secondaryText)
        case .providerUnavailable:
            StatusBadge(text: String(localized: "Not found"), color: TerminalColors.secondaryText)
        case .failed:
            StatusBadge(text: String(localized: "Error"), color: TerminalColors.red)
        case .disabled:
            StatusBadge(text: String(localized: "Off"), color: TerminalColors.dimmedText)
        }
    }

    private var hasCodexSession: Bool {
        sessionStore.sortedSessions.contains { $0.provider == .codex }
    }

    private func codexSetupBadge(includeProvider: Bool = false) -> StatusBadge {
        guard let codexSetup else {
            return StatusBadge(text: String(localized: "Checking…"), color: TerminalColors.dimmedText)
        }
        switch codexSetup.readiness {
        case .approved:
            return StatusBadge(text: String(localized: "Installed"), color: NightPalette.glowInk)
        case .needsApproval:
            return StatusBadge(
                text: includeProvider ? String(localized: "Codex needs approval") : String(localized: "Needs approval"),
                color: TerminalColors.secondaryText
            )
        case .disabled:
            return StatusBadge(text: String(localized: "Disabled in Codex"), color: TerminalColors.secondaryText)
        case .notRegistered:
            return StatusBadge(text: String(localized: "Set up"), color: TerminalColors.secondaryText)
        case .unverified:
            return StatusBadge(text: String(localized: "Not verified"), color: TerminalColors.secondaryText)
        }
    }

    private func checkCodexSetup() async {
        guard codexHooksStatus == .installed else {
            codexSetup = nil
            isCheckingCodex = false
            return
        }
        isCheckingCodex = true
        let applicationURLs = ["com.openai.codex", "com.openai.chat"].compactMap {
            NSWorkspace.shared.urlForApplication(withBundleIdentifier: $0)
        }
        _ = await codexCheckTask?.value
        guard !Task.isCancelled else { return }
        let task = Task.detached(priority: .utility) {
            CodexHookStatusService.check(applicationURLs: applicationURLs)
        }
        codexCheckTask = task
        let result = await task.value
        if codexCheckTask == task { codexCheckTask = nil }
        guard !Task.isCancelled else { return }
        codexSetup = result
        isCheckingCodex = false
    }

    private func usageStatus() -> StatusBadge {
        let sessions = sessionStore.sortedSessions
        let state = PanelUsageBadgeState.resolve(
            isClaudeUsageConnected: usageConnected,
            hasActiveClaudeSession: sessions.contains { $0.provider == .claude },
            hasActiveCodexSession: sessions.contains { $0.provider == .codex },
            codexHooksInstalled: codexHooksStatus == .installed,
            hasActiveDevinSessionWithUsage: sessions.contains { $0.provider == .devin }
                && DevinUsageService.shared.hasUsageData
        )
        return StatusBadge(text: state.text, color: state.color)
    }

    private func hooksEnabled(for provider: AgentProvider) -> Bool {
        switch provider {
        case .claude:
            claudeHooksEnabled
        case .codex:
            codexHooksEnabled
        case .devin:
            devinHooksEnabled
        }
    }

    private func toggleHooks(for provider: AgentProvider) {
        let requestedEnabled = !hooksEnabled(for: provider)
        let status = IntegrationCoordinator.shared.setHooksEnabled(requestedEnabled, for: provider)
        // Enabling can fail (provider missing, install error), in which case the
        // preference is not persisted — read it back instead of assuming.
        let enabled = AppSettings.areHooksEnabled(for: provider)

        switch provider {
        case .claude:
            claudeHooksEnabled = enabled
            claudeHooksStatus = status
            ClaudeAccountStore.shared.refresh()
        case .codex:
            codexHooksEnabled = enabled
            codexHooksStatus = status
            codexSetup = nil
            codexCheckRevision += 1
        case .devin:
            devinHooksEnabled = enabled
            devinHooksStatus = status
        }
    }

    private func refreshHookStatuses() {
        ClaudeAccountStore.shared.refresh()
        claudeHooksStatus = IntegrationCoordinator.shared.installStatus(for: .claude)
        codexHooksStatus = IntegrationCoordinator.shared.installStatus(for: .codex)
        devinHooksStatus = IntegrationCoordinator.shared.installStatus(for: .devin)
        claudeHooksEnabled = AppSettings.areHooksEnabled(for: .claude)
        codexHooksEnabled = AppSettings.areHooksEnabled(for: .codex)
        devinHooksEnabled = AppSettings.areHooksEnabled(for: .devin)
        AntigravityUsageStore.shared.reload()
        antigravityConnected = AntigravityUsageStore.shared.isConnected
        codexCheckRevision += 1
    }

    private func statusBadge(_ text: String, color: Color) -> some View {
        SettingsStatusBadge(text: text, color: color)
    }

    private func statusBadge(_ status: StatusBadge) -> some View {
        statusBadge(status.text, color: status.color)
    }
}

/// One 9pt creature per hooked provider in the collapsed Providers row: lime after an event in the last
/// five minutes, asleep when quiet, a hollow ring when not installed. Never amber, and always still.
struct ProvidersFlock: View {
    struct Member: Equatable {
        let provider: AgentProvider
        let isInstalled: Bool
        let lastEventAt: Date?
    }

    enum Look: Equatable { case recent, quiet, notInstalled }

    static let recentWindow: TimeInterval = 5 * 60

    static func look(for member: Member, now: Date) -> Look {
        guard member.isInstalled else { return .notInstalled }
        guard let lastEventAt = member.lastEventAt, now.timeIntervalSince(lastEventAt) < recentWindow else { return .quiet }
        return .recent
    }

    let members: [Member]
    let summary: String
    @Environment(\.panelScale) private var panelScale

    var body: some View {
        // The five-minute boundary is re-read once a minute, only while this row is on screen.
        TimelineView(.everyMinute) { context in
            HStack(spacing: 3 * panelScale) {
                ForEach(members, id: \.provider) { member in
                    creature(member, look: Self.look(for: member, now: context.date))
                }
            }
            .environment(\.isAnimationPaused, true)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text(verbatim: ([summary] + members.map { description($0, now: context.date) }).joined(separator: ". ")))
        }
    }

    @ViewBuilder
    private func creature(_ member: Member, look: Look) -> some View {
        let size = 9 * panelScale
        switch look {
        case .recent:
            GlowPet(mood: .working, size: size, glowSpread: 0.25, label: member.provider.displayName, mascotSlot: MascotSlot(member.provider))
        case .quiet:
            GlowPet(mood: .asleep, size: size, glowSpread: 0.25, label: member.provider.displayName, mascotSlot: MascotSlot(member.provider))
        case .notInstalled:
            Circle()
                .strokeBorder(NightPalette.slate, lineWidth: 1)
                .frame(width: size, height: size)
        }
    }

    private func description(_ member: Member, now: Date) -> String {
        let name = member.provider.displayName
        switch Self.look(for: member, now: now) {
        case .recent: return String(localized: "\(name), event in the last 5 minutes")
        case .quiet: return String(localized: "\(name), quiet")
        case .notInstalled: return String(localized: "\(name), not connected")
        }
    }
}

/// A provider's dot that gives one soft lime breath when a real hook event lands.
private struct HeartbeatDot: View {
    let color: Color
    let size: CGFloat
    let beat: Date?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isLit = false
    @State private var lastBeat = Date.distantPast

    /// Tool events arrive in bursts; one breath per burst is enough.
    private static let minimumGap: TimeInterval = 2

    var body: some View {
        let animation = Motion.select(ThemeStore.shared.resolved.motion, reduceMotion: reduceMotion)
        Circle()
            .fill(isLit ? NightPalette.glowInk : color)
            // Reduce Motion and Still: the ink alone cuts to lime for 0.4s.
            .scaleEffect(isLit && animation != nil ? 1.5 : 1)
            .frame(width: size, height: size)
            .onChange(of: beat) { _, beat in
                guard let beat, beat.timeIntervalSince(lastBeat) > Self.minimumGap else { return }
                lastBeat = beat
                withAnimation(animation) { isLit = true }
                Task { @MainActor in
                    try? await Task.sleep(for: .milliseconds(400))
                    withAnimation(animation) { isLit = false }
                }
            }
    }
}

#Preview {
    PanelSettingsView()
        .frame(width: 402, height: 400)
        .background(Color.black)
}
