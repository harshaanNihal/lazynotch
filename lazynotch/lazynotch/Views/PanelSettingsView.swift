import SwiftUI

enum PanelUsageBadgeState: Equatable {
    case connected
    case setup
    case notConnected

    var text: String {
        switch self {
        case .connected:
            String(localized: "Connected")
        case .setup:
            String(localized: "Set up")
        case .notConnected:
            String(localized: "Not connected")
        }
    }

    var color: Color {
        switch self {
        case .connected:
            NightPalette.glowInk
        case .setup, .notConnected:
            TerminalColors.secondaryText
        }
    }

    /// The row is about Claude's live quota only: other providers' sessions don't make it connected.
    static func resolve(isUsageEnabled: Bool, isClaudeUsageConnected: Bool) -> PanelUsageBadgeState {
        if isClaudeUsageConnected { return .connected }
        // Off: the row is the button that turns it on. On but signed out: say so.
        return isUsageEnabled ? .notConnected : .setup
    }
}

struct PanelSettingsView: View {
    @Binding private var path: [SettingsScreen]
    private let sessionStore: SessionStore
    // Filled by `refreshHookStatuses()` off the main thread; a @State default would re-read disk on every re-init.
    @State private var hookStatuses: [AgentProvider: AgentHookInstallStatus] = [:]
    @State private var hooksEnabled: [AgentProvider: Bool] = [:]
    @State private var availableAccountKeys: Set<String> = []
    @State private var antigravityConnected = false
    @State private var antigravityFailed = false
    @State private var failedAccountKeys: Set<String> = []
    @State private var codexSetup: CodexHookSetup?
    @State private var isCheckingCodex = false
    @State private var codexCheckRevision = 0
    @State private var codexCheckTask: Task<CodexHookSetup, Never>?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.panelScale) private var panelScale
    @Environment(\.cardPage) private var cardPage
    private func hookStatus(_ provider: AgentProvider) -> AgentHookInstallStatus {
        hookStatuses[provider] ?? .notInstalled
    }

    private var usageConnected: Bool { ClaudeUsageServices.shared.isAnyAccountConnected }

    init(
        path: Binding<[SettingsScreen]> = .constant([]),
        sessionStore: SessionStore? = nil
    ) {
        _path = path
        self.sessionStore = sessionStore ?? .shared
    }

    /// Whether the menu stands beside the pages, rather than being the first one.
    static var hasMenuBeside: Bool {
        let theme = ThemeStore.shared.resolved
        return theme.layout.usesCards && theme.size.sideWidth != nil
    }

    var body: some View {
        Group {
            if cardPage == nil {
                pages(root: mainSettings)
                    .padding(.top, SettingsLayout.topPadding)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            } else if ThemeStore.shared.resolved.size.sideWidth == nil {
                CardSplit(fills: true, hasSide: false) { pages(root: mainSettings) } side: { EmptyView() }
            } else {
                // The list stays beside the page, so the first page is General, not the list.
                // Theme needs the room more than the menu does; the back arrow leads out of it.
                CardSplit(fills: true, sideLeads: true, hasSide: path.last != .themes) { pages(root: subScreen(for: .general)) } side: { menu }
            }
        }
        .padding(.horizontal, SettingsLayout.panelHorizontalPadding)
        .onAppear {
            refreshHookStatuses()
        }
        .task(id: codexCheckRevision) {
            await checkCodexSetup()
        }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            if path.last == .providers { refreshHookStatuses() }
        }
    }

    private func pages(root: some View) -> some View {
        let slides = !reduceMotion && ThemeStore.shared.resolved.motion != .still
        return ZStack {
            if let screen = path.last {
                subScreen(for: screen)
                    .transition(Self.slide(.trailing, slides))
            } else {
                root
                    .transition(Self.slide(.leading, slides))
            }
        }
        .animation(pageAnimation, value: path)
        .clipped()
    }

    /// The pages as a column beside the open one.
    private var menu: some View {
        VStack(alignment: .leading, spacing: 0) {
            ScrollView(showsIndicators: false) {
                VStack(spacing: 1 * panelScale) {
                    menuRow("gearshape", String(localized: "General"), .general)
                    menuRow("paintbrush", String(localized: "Appearance"), .appearance)
                    menuRow("bell.badge", String(localized: "Alerts"), .alerts)
                    menuRow("square.grid.2x2", String(localized: "Extensions"), .extensions)
                    menuRow("terminal", String(localized: "Providers"), .providers, status: hooksSummaryNeedsAction ? hooksSummaryStatus().text : nil, note: hooksSummaryStatus().text)
                    menuRow("checkmark.shield", String(localized: "Approvals"), .approvals)
                    menuRow("lock.shield", String(localized: "Privacy", comment: "The Settings page that lists what lazyNotch touches."), .privacy)
                    SettingsMenuRow(
                        symbol: "gauge.with.dots.needle.33percent", title: String(localized: "Live Claude quota"),
                        status: nil, note: usageStatus().text, isOn: false
                    ) { path = [.privacy] }
                }
            }
            .scrollBounceBehavior(.basedOnSize)
            Spacer(minLength: 6 * panelScale)
            VStack(alignment: .leading, spacing: 0) {
                version
                quitButton
            }
            .padding(.leading, 9 * panelScale)
        }
    }

    private func menuRow(_ symbol: String, _ title: String, _ screen: SettingsScreen, status: String? = nil, note: String? = nil) -> some View {
        SettingsMenuRow(symbol: symbol, title: title, status: status, note: note, isOn: (path.first ?? .general) == screen) {
            if screen == .providers { refreshHookStatuses() }
            path = [screen]
        }
    }

    /// The spring token; Reduce Motion keeps a plain crossfade, Still keeps nothing.
    private var pageAnimation: Animation? {
        let style = ThemeStore.shared.resolved.motion
        return Motion.select(style, reduceMotion: reduceMotion) ?? (style == .still ? nil : .easeInOut(duration: 0.2))
    }

    private static func slide(_ edge: Edge, _ slides: Bool) -> AnyTransition {
        slides ? .move(edge: edge).combined(with: .opacity) : .opacity
    }

    private func subScreen(for screen: SettingsScreen) -> some View {
        VStack(alignment: .leading, spacing: SettingsLayout.sectionSpacing) {
            if let title = subScreenTitle(screen) {
                SettingsPageHeader(title)
            }
            switch screen {
            case .approvals, .localServices, .themes, .extensions, .checkSetup:
                subScreenContent(for: screen) // pin their own header and scroll only a list
            default:
                ScrollView {
                    subScreenContent(for: screen)
                        .frame(maxWidth: .infinity, alignment: .topLeading)
                }
                .contentMargins(.bottom, 12 * panelScale, for: .scrollContent)
                .panelScrollFade(scale: panelScale, bottomClearance: 12 * panelScale)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                .id(screen)
            }
        }
    }

    private func subScreenTitle(_ screen: SettingsScreen) -> String? {
        switch screen {
        case .general: String(localized: "General")
        case .extensions, .themes: nil // their header holds a count or tabs
        case .providers: String(localized: "Providers")
        case .checkSetup: String(localized: "Check my setup")
        case .appearance: String(localized: "Appearance")
        case .alerts: String(localized: "Alerts")
        case .usageRing: String(localized: "Usage ring")
        case .localServices: String(localized: "Local services")
        case .extension(let id): Extensions.feature(id)?.name
        case .approvals: String(localized: "Approval history")
        case .privacy: String(localized: "What lazyNotch touches")
        case .devinCloud: DevinCloudSessionInfo.providerName
        case .claudeAccount(let id): ClaudeAccountStore.shared.accounts.first { $0.id == id }?.name
        }
    }

    @ViewBuilder
    private func subScreenContent(for screen: SettingsScreen) -> some View {
        switch screen {
        case .general:
            SettingsGeneralView()
        case .extensions:
            ExtensionsSettingsView(path: $path)
        case .providers:
            providersScreen
        case .checkSetup:
            checkSetupScreen
        case .appearance:
            SettingsAppearanceView(path: $path)
        case .alerts:
            SettingsAlertsView()
        case .themes:
            ThemesSettingsView()
        case .usageRing:
            RingSettingsView()
        case .localServices:
            LocalServicesSettingsView()
        case .extension(let id):
            ExtensionSettingsView(id: id)
        case .claudeAccount(let id):
            ClaudeAccountSettingsView(accountId: id)
        case .approvals:
            ApprovalsSettingsView()
        case .privacy:
            PrivacySettingsView()
        case .devinCloud:
            DevinCloudSettingsView()
        }
    }

    private var mainSettings: some View {
        VStack(alignment: .leading, spacing: 0) {
            SettingsPageHeader(String(localized: "Settings"))
                .padding(.bottom, SettingsLayout.sectionSpacing)
            ScrollView {
                VStack(alignment: .leading, spacing: SettingsLayout.sectionSpacing) {
                    SettingsKicker("App")
                    navigationRow(icon: "gearshape", title: "General", screen: .general)
                    navigationRow(icon: "paintbrush", title: "Appearance", screen: .appearance)
                    navigationRow(icon: "bell.badge", title: "Alerts", screen: .alerts)
                    navigationRow(icon: "square.grid.2x2", title: "Extensions", screen: .extensions)
                    SettingsKicker("Connections")
                    integrationsSection
                    SettingsKicker("Agents & data")
                    navigationRow(icon: "checkmark.shield", title: "Approval history", screen: .approvals)
                    navigationRow(icon: "lock.shield", title: "What lazyNotch touches", screen: .privacy)
                }
            }
            .contentMargins(.bottom, 12 * panelScale, for: .scrollContent)
            .panelScrollFade(scale: panelScale, bottomClearance: 12 * panelScale)

            Spacer()

            footer
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    private func navigationRow(icon: String, title: LocalizedStringKey, screen: SettingsScreen) -> some View {
        SettingsNavigationRow(icon: icon, title: title) {
            path.append(screen)
        }
    }

    private var integrationsSection: some View {
        VStack(alignment: .leading, spacing: SettingsLayout.sectionSpacing) {
            Button {
                refreshHookStatuses()
                path.append(.providers)
            } label: {
                SettingsRowView(icon: "terminal", title: "Providers") {
                    HStack(spacing: 6) {
                        let status = hooksSummaryStatus()
                        let members = flockMembers()
                        if !members.isEmpty {
                            ProvidersFlock(members: members, summary: status.text)
                        }
                        if members.isEmpty || hooksSummaryNeedsAction {
                            status
                        }
                        Image(systemName: "chevron.right")
                            .panelIcon(size: 10, weight: .semibold)
                            .foregroundColor(TerminalColors.dimmedText)
                            .accessibilityHidden(true)
                    }
                }
            }
            .buttonStyle(PressableButtonStyle())

            // A navigation row in every state: the switch (and its confirmation) lives on "What lazyNotch touches".
            Button { path.append(.privacy) } label: {
                SettingsRowView(icon: "gauge.with.dots.needle.33percent", title: "Live Claude quota") {
                    HStack(spacing: 6) {
                        usageStatus()
                        Image(systemName: "chevron.right")
                            .panelIcon(size: 10, weight: .semibold)
                            .foregroundColor(TerminalColors.dimmedText)
                            .accessibilityHidden(true)
                    }
                }
            }
            .buttonStyle(PressableButtonStyle())
        }
    }

    /// Providers is a screen of its own, and the home for running setup again.
    private var providersScreen: some View {
        VStack(alignment: .leading, spacing: SettingsLayout.sectionSpacing) {
            hooksProviderList
            HStack(spacing: 12 * panelScale) {
                PanelTextAction(title: "Check my setup", icon: "stethoscope", role: .quiet) { path.append(.checkSetup) }
                PanelTextAction(title: "Run setup again", icon: "arrow.counterclockwise", role: .quiet, action: runSetupAgain)
            }
            .padding(.horizontal, SettingsLayout.pickerOptionHorizontalPadding)
        }
    }

    private var checkSetupScreen: some View {
        let health = HookHealthService.shared
        return SetupCheckView(
            rows: SetupCheck.rows(SetupCheck.Inputs(
                agents: health.statuses,
                codex: codexSetup?.readiness,
                lastEventAt: health.lastEventAtByProvider,
                pythonOK: health.pythonOK,
                isListening: SocketServer.shared.isListening,
                permissions: ExtensionPermissions.current()
            )),
            checkAgain: checkSetupAgain,
            fix: performFix
        )
        .onAppear(perform: checkSetupAgain)
    }

    /// The Codex check starts a process, so it runs only from here and the refresh it shares: never on a timer.
    private func checkSetupAgain() {
        HookHealthService.shared.recheckPythonIfNeeded(force: true)
        HookHealthService.shared.refresh(probingPython: false)
        refreshHookStatuses()
    }

    private func performFix(_ fix: SetupCheck.Fix) {
        switch fix {
        case .reconnect(let id):
            if let item = HookHealthService.shared.statuses.first(where: { $0.id == id }) { reconnectHook(item) }
        case .codexSteps:
            // The steps live on Providers, under the Codex row.
            path = [.providers]
        case .runSetup:
            runSetupAgain()
        case .settings(let pane):
            if let url = pane.url { NSWorkspace.shared.open(url) }
        case .docs:
            if let url = fix.docsURL { NSWorkspace.shared.open(url) }
        }
    }

    private func runSetupAgain() {
        SetupState.shared.resetProgress()
        SetupState.shared.isSetupShowing = true
        NotificationCenter.default.post(name: .notchDeckOpenPage, object: "setup")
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
            hookProviderRow(for: .codex, status: hookStatus(.codex))
            if let codexHealth = HookHealthService.shared.item(for: .codex) {
                HookHealthRow(item: codexHealth) {
                    reconnectHook(codexHealth)
                }
            }
            if hookStatus(.codex) == .installed, codexSetup?.readiness != .approved {
                CodexHookSetupView(
                    setup: codexSetup,
                    isChecking: isCheckingCodex,
                    hasSession: hasCodexSession,
                    recheck: refreshHookStatuses
                )
            }
            hookProviderRow(for: .devin, status: hookStatus(.devin))
            if let devinHealth = HookHealthService.shared.item(for: .devin) {
                HookHealthRow(item: devinHealth) {
                    reconnectHook(devinHealth)
                }
            }
            devinCloudRow
            hookProviderRow(for: .cursor, status: hookStatus(.cursor))
            if let cursorHealth = HookHealthService.shared.item(for: .cursor) {
                HookHealthRow(item: cursorHealth) {
                    reconnectHook(cursorHealth)
                }
            }
            // Listed only where they are installed, so the page doesn't fill up with agents the user doesn't have.
            ForEach([AgentProvider.opencode, .gemini, .copilot].filter { hookStatus($0) != .providerUnavailable }, id: \.self) { provider in
                hookProviderRow(for: provider, status: hookStatus(provider))
                if let health = HookHealthService.shared.item(for: provider) {
                    HookHealthRow(item: health) { reconnectHook(health) }
                }
            }
            if AntigravityUsageStore.shared.statusline.isAvailable {
                antigravityRow
            }
            HookDiagnosticsCopyButton()
        }
        .padding(.vertical, SettingsLayout.pickerInset)
    }

    /// Cloud sessions come from Devin's API, not hooks, so the row opens its token screen and has no switch.
    private var devinCloudRow: some View {
        Button(action: { path.append(.devinCloud) }) {
            HStack(spacing: 8) {
                HeartbeatDot(color: AgentProvider.devin.accentColor, size: Self.providerDotSize * panelScale, beat: nil)
                VStack(alignment: .leading, spacing: 2 * panelScale) {
                    Text(verbatim: DevinCloudSessionInfo.providerName)
                        .panelFont(size: 11)
                        .foregroundColor(TerminalColors.primaryText)
                        .lineLimit(1)
                    Text("Sessions on Devin's servers, with an API key")
                        .panelFont(size: 10)
                        .foregroundColor(TerminalColors.secondaryText)
                        .lineLimit(1)
                }
                Spacer()
                devinCloudBadge
                Image(systemName: "chevron.right")
                    .panelIcon(size: 10, weight: .semibold)
                    .foregroundColor(TerminalColors.dimmedText)
                    .frame(width: Self.providerChevronWidth * panelScale)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(PressableButtonStyle())
    }

    private var devinCloudBadge: SettingsStatusBadge {
        switch DevinCloudService.shared.connection {
        case .connected:
            SettingsStatusBadge(text: PanelUsageBadgeState.connected.text, color: PanelUsageBadgeState.connected.color)
        case .disconnected:
            SettingsStatusBadge(text: PanelUsageBadgeState.setup.text, color: PanelUsageBadgeState.setup.color)
        case .tokenRejected:
            SettingsStatusBadge(text: String(localized: "Error"), color: TerminalColors.red)
        }
    }

    /// Opt-in: points the Antigravity CLI's statusline at lazyNotch's relay, restoring it when turned off.
    private var antigravityRow: some View {
        providerRow(
            dotColor: TerminalColors.antigravityAccent,
            title: UsageDetailView.antigravityName,
            detail: nil,
            capability: AgentProvider.antigravity.capabilities.capabilityLine,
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
            capability: provider.capabilities.capabilityLine,
            heartbeat: HookHealthService.shared.lastEventAtByProvider[provider],
            badge: provider == .codex && status == .installed ? codexSetupBadge() : hookProviderStatus(status),
            isOn: hooksEnabled[provider] ?? false,
            isAvailable: status != .providerUnavailable,
            toggle: { toggleHooks(for: provider) },
            open: nil
        )
    }

    /// Each Claude config folder is its own provider entry, like Codex and Devin.
    private func claudeAccountRow(_ account: ClaudeAccount) -> some View {
        let isAvailable = availableAccountKeys.contains(account.key)
        let status: AgentHookInstallStatus = if !isAvailable {
            .providerUnavailable
        } else if failedAccountKeys.contains(account.key) {
            .failed
        } else {
            account.isLazyNotchEnabled ? .installed : .disabled
        }
        return providerRow(
            dotColor: account.color.color,
            title: AgentProvider.claude.displayName,
            detail: ClaudeAccountStore.shared.accounts.count > 1 ? account.name : nil,
            capability: AgentProvider.claude.capabilities.capabilityLine,
            // ponytail: events carry no per-account signal here, so every Claude account's dot breathes together.
            heartbeat: HookHealthService.shared.lastEventAtByProvider[.claude],
            badge: hookProviderStatus(status),
            isOn: account.isLazyNotchEnabled,
            isAvailable: isAvailable,
            toggle: { toggleLazyNotch(for: account) },
            open: { path.append(.claudeAccount(id: account.id)) }
        )
    }

    /// Shared layout so every provider's dot, badge, switch and chevron column line up.
    private func providerRow(
        dotColor: Color,
        title: String,
        detail: String?,
        capability: String,
        heartbeat: Date?,
        badge: SettingsStatusBadge,
        isOn: Bool,
        isAvailable: Bool,
        toggle: @escaping () -> Void,
        open: (() -> Void)?
    ) -> some View {
        HStack(spacing: 8) {
            Button(action: toggle) {
                HStack(spacing: 8) {
                    HeartbeatDot(color: dotColor, size: Self.providerDotSize * panelScale, beat: heartbeat)

                    VStack(alignment: .leading, spacing: 2 * panelScale) {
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

                        Text(capability)
                            .panelFont(size: 10)
                            .foregroundColor(TerminalColors.secondaryText)
                            .lineLimit(2)
                            .multilineTextAlignment(.leading)
                            .fixedSize(horizontal: false, vertical: true)
                    }

                    Spacer()

                    badge

                    // A provider that isn't installed can't be on, whatever the saved preference says.
                    ToggleSwitch(isOn: isOn && isAvailable)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(PressableButtonStyle())
            .disabled(!isAvailable)
            .accessibilityLabel(Text(verbatim: [title, detail].compactMap { $0 }.joined(separator: " ")))
            .accessibilityValue(Text(verbatim: [isOn && isAvailable ? String(localized: "On") : String(localized: "Off"), badge.text].joined(separator: ", ")))
            .accessibilityAddTraits(.isToggle)

            Group {
                if let open {
                    Button(action: open) {
                        Image(systemName: "chevron.right")
                            .panelIcon(size: 10, weight: .semibold)
                            .foregroundColor(TerminalColors.dimmedText)
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                            .widenHitArea(h: 6 * panelScale)
                    }
                    .buttonStyle(PressableButtonStyle())
                    .help(String(localized: "Account settings"))
                    .accessibilityLabel(String(localized: "Account settings"))
                } else {
                    Color.clear
                }
            }
            .frame(width: Self.providerChevronWidth * panelScale)
        }
        .padding(.horizontal, SettingsLayout.pickerOptionHorizontalPadding)
        .padding(.vertical, SettingsLayout.pickerOptionVerticalPadding)
    }

    private static let providerDotSize: CGFloat = 8
    private static let providerChevronWidth: CGFloat = 12

    private func toggleLazyNotch(for account: ClaudeAccount) {
        if ClaudeAccountStore.shared.setLazyNotchEnabled(!account.isLazyNotchEnabled, for: account) {
            failedAccountKeys.remove(account.key)
        } else {
            failedAccountKeys.insert(account.key)
        }
        hookStatuses[.claude] = IntegrationCoordinator.shared.installStatus(for: .claude)
        HookHealthService.shared.refresh()
    }

    private func reconnectHook(_ item: HookHealthItem) {
        HookHealthService.shared.reconnect(item)
        refreshHookStatuses()
    }

    /// The version check is a switch under General; credits live in the README.
    private var footer: some View {
        HStack(alignment: .center) {
            version
            Spacer()
            quitButton
                .padding(.vertical, SettingsLayout.quitButtonVerticalPadding)
        }
    }

    private var version: some View {
        Text("lazyNotch \(Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.0")")
            .panelFont(size: 10)
            .foregroundColor(TerminalColors.dimmedText)
    }

    private var quitButton: some View {
        PanelTextAction(title: "Quit lazyNotch", role: .quiet, size: .small) {
            NSApplication.shared.terminate(nil)
        }
    }

    private func hooksSummaryStatus() -> SettingsStatusBadge {
        let states = availableHookStates()

        guard !states.isEmpty else {
            return SettingsStatusBadge(text: String(localized: "Unavailable"), color: TerminalColors.secondaryText)
        }

        let enabledStates = states.filter { $0 != .disabled }
        guard !enabledStates.isEmpty else {
            return SettingsStatusBadge(text: String(localized: "Off"), color: TerminalColors.dimmedText)
        }

        if enabledStates.contains(.failed) {
            return SettingsStatusBadge(text: String(localized: "Error"), color: TerminalColors.red)
        }

        if hookStatus(.codex) == .installed, codexSetup?.readiness != .approved {
            return codexSetupBadge(includeProvider: true)
        }

        let installedCount = enabledStates.filter { $0 == .installed }.count
        if installedCount == enabledStates.count {
            return SettingsStatusBadge(text: String(localized: "Installed"), color: NightPalette.glowInk)
        }

        if installedCount > 0 {
            return SettingsStatusBadge(text: String(localized: "Partial"), color: TerminalColors.secondaryText)
        }

        return SettingsStatusBadge(text: String(localized: "Set up"), color: TerminalColors.secondaryText)
    }

    /// Error and "Codex needs approval" keep their words beside the flock; every other summary is the flock alone.
    private var hooksSummaryNeedsAction: Bool {
        availableHookStates().contains(.failed)
            || (hookStatus(.codex) == .installed && codexSetup != nil && codexSetup?.readiness != .approved)
    }

    private func flockMembers() -> [ProvidersFlock.Member] {
        AgentProvider.hooked.map { ($0, hookStatus($0)) }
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
        AgentProvider.hooked.map(hookStatus).filter { status in
            status != .providerUnavailable
        }
    }

    private func hookProviderStatus(_ status: AgentHookInstallStatus) -> SettingsStatusBadge {
        switch status {
        case .installed:
            SettingsStatusBadge(text: String(localized: "Installed"), color: NightPalette.glowInk)
        case .notInstalled:
            SettingsStatusBadge(text: String(localized: "Install"), color: TerminalColors.secondaryText)
        case .providerUnavailable:
            SettingsStatusBadge(text: String(localized: "Not found"), color: TerminalColors.secondaryText)
        case .failed:
            SettingsStatusBadge(text: String(localized: "Error"), color: TerminalColors.red)
        case .disabled:
            SettingsStatusBadge(text: String(localized: "Off"), color: TerminalColors.dimmedText)
        }
    }

    private var hasCodexSession: Bool {
        sessionStore.sortedSessions.contains { $0.provider == .codex }
    }

    private func codexSetupBadge(includeProvider: Bool = false) -> SettingsStatusBadge {
        guard let codexSetup else {
            return SettingsStatusBadge(text: String(localized: "Checking…"), color: TerminalColors.dimmedText)
        }
        switch codexSetup.readiness {
        case .approved:
            return SettingsStatusBadge(text: String(localized: "Installed"), color: NightPalette.glowInk)
        case .needsApproval:
            return SettingsStatusBadge(text: includeProvider ? String(localized: "Codex needs approval") : String(localized: "Needs approval"),
                color: TerminalColors.secondaryText
            )
        case .disabled:
            return SettingsStatusBadge(text: String(localized: "Disabled in Codex"), color: TerminalColors.secondaryText)
        case .notRegistered:
            return SettingsStatusBadge(text: String(localized: "Set up"), color: TerminalColors.secondaryText)
        case .unverified:
            return SettingsStatusBadge(text: String(localized: "Not verified"), color: TerminalColors.secondaryText)
        }
    }

    private func checkCodexSetup() async {
        guard hookStatus(.codex) == .installed else {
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

    private func usageStatus() -> SettingsStatusBadge {
        let state = PanelUsageBadgeState.resolve(isUsageEnabled: AppSettings.isUsageEnabled, isClaudeUsageConnected: usageConnected)
        return SettingsStatusBadge(text: state.text, color: state.color)
    }

    private func toggleHooks(for provider: AgentProvider) {
        let requestedEnabled = !(hooksEnabled[provider] ?? false)
        let status = IntegrationCoordinator.shared.setHooksEnabled(requestedEnabled, for: provider)
        // Enabling can fail (provider missing, install error), in which case the
        // preference is not persisted — read it back instead of assuming.
        let enabled = AppSettings.areHooksEnabled(for: provider)

        hooksEnabled[provider] = enabled
        hookStatuses[provider] = status
        if provider == .codex {
            codexSetup = nil
            codexCheckRevision += 1
        }
    }

    private func refreshHookStatuses() {
        Task {
            await ClaudeAccountStore.shared.refreshInBackground()
            let accounts = ClaudeAccountStore.shared.accounts.map { ($0.key, $0.directory.path) }
            let snapshot = await Task.detached(priority: .userInitiated) {
                (
                    AgentProvider.hooked.map { ($0, IntegrationCoordinator.shared.installStatus(for: $0), AppSettings.areHooksEnabled(for: $0)) },
                    Set(accounts.filter { FileManager.default.fileExists(atPath: $0.1) }.map(\.0))
                )
            }.value
            for (provider, status, enabled) in snapshot.0 {
                hookStatuses[provider] = status
                hooksEnabled[provider] = enabled
            }
            availableAccountKeys = snapshot.1
            AntigravityUsageStore.shared.reload()
            antigravityConnected = AntigravityUsageStore.shared.isConnected
            codexCheckRevision += 1
        }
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
            HStack(spacing: 4 * panelScale) {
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

/// One page in the column beside the open one.
private struct SettingsMenuRow: View {
    let symbol: String
    let title: String
    /// Something to sort out on that page: a dot, with these words for VoiceOver and the tooltip.
    let status: String?
    /// How things stand on that page, under its name.
    var note: String? = nil
    let isOn: Bool
    let action: () -> Void
    @Environment(\.panelScale) private var panelScale
    @State private var isHovered = false

    var body: some View {
        let palette = ThemeStore.shared.resolved.palette
        Button(action: action) {
            HStack(spacing: 9 * panelScale) {
                Image(systemName: symbol).panelIcon(size: 13, weight: .medium).frame(width: 16 * panelScale)
                VStack(alignment: .leading, spacing: 0) {
                    Text(title).panelFont(size: 12, weight: .semibold).lineLimit(1).minimumScaleFactor(0.8)
                    if let note { Text(note).panelFont(size: 10).foregroundColor(palette.inkSecondary).lineLimit(2).multilineTextAlignment(.leading) }
                }
                .padding(.vertical, (note == nil ? 0 : 4) * panelScale)
                Spacer(minLength: 0)
                if status != nil {
                    Circle().fill(palette.inkSecondary).frame(width: 5 * panelScale, height: 5 * panelScale)
                }
            }
            .foregroundColor(isOn || isHovered ? palette.inkPrimary : palette.inkSecondary)
            .padding(.horizontal, 9 * panelScale)
            .frame(minHeight: 31 * panelScale)
            .background(isOn ? palette.inkPrimary.opacity(0.09) : .clear, in: RoundedRectangle(cornerRadius: themedRadius(9) * panelScale, style: .continuous))
            .contentShape(Rectangle())
        }
        .buttonStyle(PressableButtonStyle())
        .onHover { isHovered = $0 }
        .help(status ?? title)
        .accessibilityLabel(title)
        .accessibilityValue(status ?? note ?? "")
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }
}
