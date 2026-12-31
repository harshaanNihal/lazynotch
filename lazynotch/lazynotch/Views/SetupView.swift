import SwiftUI

struct SetupView: View {
    let sessionStore: SessionStore

    @Environment(\.panelScale) private var panelScale
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @AppStorage(AppSettings.showDaySectionKey) private var showDaySection = false
    @AppStorage(AppSettings.showMusicSectionKey) private var showMusicSection = false
    @AppStorage(AppSettings.showRewriteSectionKey) private var showRewriteSection = false
    @AppStorage(AppSettings.showClipsSectionKey) private var showClipsSection = false
    @AppStorage(ExtensionID.shelf.key) private var showShelfSection = false
    @AppStorage(AppSettings.showDispatchSectionKey) private var showDispatchSection = false

    private var accountStore: ClaudeAccountStore { .shared }

    @State private var claudeSelections: [String: Bool] = [:]
    @State private var codexEnabled = true
    @State private var devinEnabled = true
    /// Cursor, OpenCode, Gemini CLI and Copilot CLI: off until switched on.
    @State private var optInEnabled: Set<AgentProvider> = []
    /// Setup was already complete when the wizard appeared: it is a re-run from Settings, not first run.
    @State private var isRerun = false
    @State private var expandedPreviews: Set<String> = []
    @State private var isCustomizing = false
    /// See `SetupChoiceScreen.pinned`.
    @State private var pinnedRows: Set<String> = []

    @State private var isClaudeAvailable = false
    @State private var isCodexAvailable = false
    @State private var isDevinAvailable = false
    @State private var optInAvailable: [AgentProvider] = []
    /// Hook previews are built once, when a row is first expanded, not on every render.
    @State private var previews: [String: SetupState.HookPreview] = [:]

    @State private var testTask: Task<Void, Never>?
    @State private var codexSetup: CodexHookSetup?
    @State private var isCheckingCodex = false

    private var setup: SetupState { .shared }
    private var didConnect: Bool { setup.didConnect }

    var body: some View {
        // A real container: on a Group these modifiers would fire again for each half, and
        // `onDisappear` would cancel the test Connect just started.
        VStack(spacing: 0) {
            if didConnect {
                connectedScreen
            } else {
                choiceScreen
            }
        }
        .animation(Motion.select(ThemeStore.shared.resolved.motion, reduceMotion: reduceMotion), value: didConnect)
        .onAppear {
            let coordinator = IntegrationCoordinator.shared
            let rerun = UserDefaults.standard.bool(forKey: AppSettings.setupCompletedKey)
            isRerun = rerun
            isClaudeAvailable = coordinator.isProviderAvailable(for: .claude)
            isCodexAvailable = coordinator.isProviderAvailable(for: .codex)
            isDevinAvailable = coordinator.isProviderAvailable(for: .devin)
            optInAvailable = AgentProvider.optIn.filter { coordinator.isProviderAvailable(for: $0) }
            seedSelections(isRerun: rerun)
            codexEnabled = Self.initialToggle(for: .codex, isRerun: rerun)
            devinEnabled = Self.initialToggle(for: .devin, isRerun: rerun)
            optInEnabled = Set(AgentProvider.optIn.filter { Self.initialToggle(for: $0, isRerun: rerun) })
            // Closing the panel cancelled the test, so reopening runs it again.
            if Self.needsTest(didConnect: didConnect, isRunning: setup.isRunningTest, outcome: setup.testOutcome) { sendTest() }
        }
        .onChange(of: setup.testOutcome) { _, outcome in
            if let outcome { AccessibilityNotification.Announcement(SetupHookTest.message(for: outcome)).post() }
        }
        .onChange(of: accountStore.accounts) { _, _ in
            seedSelections(isRerun: isRerun)
        }
        .onDisappear {
            // An abandoned test can't finish without its timeout task; the rest of the progress stays in SetupState.
            testTask?.cancel()
            setup.isRunningTest = false
        }
    }

    private var choiceScreen: some View {
        SetupChoiceScreen(
            choices: choices,
            pinned: pinnedRows,
            isRerun: isRerun,
            isCustomizing: $isCustomizing,
            previews: previews,
            expanded: expandedPreviews,
            showChanges: togglePreview,
            toggle: toggle,
            connect: applyConnect,
            leave: skipSetup
        ) {
            extrasSection
        }
    }

    private var connectedScreen: some View {
        SetupConnectedScreen(
            connected: setup.connectedProviders,
            awake: Set(setup.connectedProviders.filter { setup.isAwake($0) }),
            showsCodex: setup.connectedCodex,
            codex: codexSetup,
            isCheckingCodex: isCheckingCodex,
            hasCodexSession: sessionStore.sortedSessions.contains { $0.provider == .codex },
            isRunningTest: setup.isRunningTest,
            testOutcome: setup.testOutcome,
            pythonMissing: HookHealthService.shared.pythonOK == false,
            showsShortcutHint: Self.showsNoShortcutHint(in: .standard),
            recheckCodex: { Task { await checkCodexSetup() } },
            sendTest: { sendTest(recheckingPython: true) },
            done: finishSetup,
            checkSetup: {
                finishSetup()
                NotificationCenter.default.post(name: .notchDeckOpenPage, object: "checkSetup")
            }
        )
        .task { if setup.connectedCodex { await checkCodexSetup() } }
    }

    private var choices: [SetupChoice] {
        var result: [SetupChoice] = []
        if isClaudeAvailable {
            for account in accountStore.accounts {
                let excluded = accountStore.isExcluded(account)
                result.append(SetupChoice(
                    id: "claude-\(account.key)",
                    provider: .claude,
                    name: account.isDefault ? String(localized: "Claude Code") : "\(String(localized: "Claude Code")) · \(account.name)",
                    files: [SetupState.abbreviatingHome(account.directory.appendingPathComponent("settings.json"))],
                    isPrimary: account.isDefault,
                    isExcluded: excluded,
                    isOn: !excluded && (claudeSelections[account.key] ?? account.isDefault),
                    isConnected: account.isLazyNotchEnabled
                ))
            }
        }
        if isCodexAvailable {
            result.append(SetupChoice(
                id: "codex", provider: .codex, name: AgentProvider.codex.displayName,
                files: ["~/.codex/hooks.json", "~/.codex/config.toml"],
                isOn: codexEnabled,
                isConnected: AppSettings.areHooksEnabled(for: .codex)
            ))
        }
        if isDevinAvailable {
            result.append(SetupChoice(
                id: "devin", provider: .devin, name: AgentProvider.devin.displayName,
                files: ["~/.config/devin/config.json"],
                isOn: devinEnabled,
                isConnected: AppSettings.areHooksEnabled(for: .devin)
            ))
        }
        for provider in optInAvailable {
            let config = CLIHookInstaller(provider)?.configURL ?? CursorHookInstaller.configURL()
            result.append(SetupChoice(
                id: provider.rawValue, provider: provider, name: provider.displayName,
                files: [SetupState.abbreviatingHome(config)],
                isOn: optInEnabled.contains(provider),
                isConnected: AppSettings.areHooksEnabled(for: provider)
            ))
        }
        return result
    }

    private func toggle(_ id: String) {
        switch id {
        case "codex": codexEnabled.toggle()
        case "devin": devinEnabled.toggle()
        case _ where optInAvailable.contains { $0.rawValue == id }:
            optInEnabled.formSymmetricDifference(optInAvailable.filter { $0.rawValue == id })
        default:
            guard let account = accountStore.accounts.first(where: { "claude-\($0.key)" == id }) else { return }
            let isOn = !(claudeSelections[account.key] ?? account.isDefault)
            claudeSelections[account.key] = isOn
            if isOn { pinnedRows.insert(id) }
        }
    }

    private var extrasSection: some View {
        VStack(alignment: .leading, spacing: 6 * panelScale) {
            SettingsKicker("Extensions")
            Text("Choose what the panel adds to Fleet. Change it later in Settings › Extensions.")
                .panelFont(size: 12)
                .foregroundColor(TerminalColors.secondaryText)
                .fixedSize(horizontal: false, vertical: true)
            ExtensionPresetBar()
            VStack(alignment: .leading, spacing: 6 * panelScale) {
                extraToggle(String(localized: "Day · calendar & focus"), name: String(localized: "Day"), isOn: switchFor(.day, showDaySection))
                extraToggle(String(localized: "Music · now playing"), name: String(localized: "Music"), isOn: switchFor(.music, showMusicSection))
                extraToggle(String(localized: "Screens · screenshots"), name: String(localized: "Screens"), isOn: switchFor(.screens, showClipsSection))
                extraToggle(String(localized: "Shelf · files"), name: String(localized: "Shelf"), isOn: switchFor(.shelf, showShelfSection))
                extraToggle(String(localized: "Rewrite · clipboard"), name: String(localized: "Rewrite"), isOn: switchFor(.rewrite, showRewriteSection))
                if DispatchBackend.isInstalled {
                    extraToggle(String(localized: "Dispatch · start agents"), name: String(localized: "Dispatch"), isOn: switchFor(.dispatch, showDispatchSection))
                }
            }
        }
    }

    private func switchFor(_ id: ExtensionID, _ current: Bool) -> Binding<Bool> {
        Binding(get: { current }, set: { Extensions.set(id, on: $0) })
    }

    /// A real `Toggle` for VoiceOver and the keyboard; `name` is the section's plain name, read without the detail after the dot.
    private func extraToggle(_ title: String, name: String, isOn: Binding<Bool>) -> some View {
        Toggle(isOn: isOn) {
            Text(title)
                .panelFont(size: 11, weight: .medium)
                .foregroundColor(TerminalColors.primaryText)
        }
        .toggleStyle(SetupRowToggleStyle())
        .accessibilityLabel(String(localized: "Enable \(name) section"))
    }

    /// Hotkeys are off by default; say so until the user sets one.
    static func showsNoShortcutHint(in defaults: UserDefaults) -> Bool {
        [AppSettings.panelToggleShortcutKey, AppSettings.askShortcutKey, AppSettings.nextBlockedShortcutKey]
            .allSatisfy { AppSettings.shortcut(forKey: $0, in: defaults) == nil }
    }

    /// With no agent found, "Continue" already leaves, so a second button would be a duplicate.
    static func showsSecondaryAction(hasAnyAgent: Bool) -> Bool { hasAnyAgent }

    static func mainChoices(_ choices: [SetupChoice], pinned: Set<String>) -> [SetupChoice] {
        choices.filter { $0.isPrimary || $0.isOn || pinned.contains($0.id) }
    }

    /// What the main view must say about the accounts it doesn't list.
    static func hiddenNote(_ choices: [SetupChoice], pinned: Set<String>) -> String? {
        let shown = Set(mainChoices(choices, pinned: pinned).map(\.id))
        let hidden = choices.filter { !shown.contains($0.id) }
        let excluded = hidden.count { $0.isExcluded }
        var parts: [String] = []
        if hidden.count > excluded { parts.append(String(localized: "\(hidden.count - excluded) more Claude accounts are off.")) }
        if excluded > 0 { parts.append(String(localized: "\(excluded) Claude accounts are set to Never touch.")) }
        guard !parts.isEmpty else { return nil }
        parts.append(String(localized: "See Customize."))
        return parts.joined(separator: " ")
    }

    /// Why Connect is off, or nil when it can run.
    static func blockedReason(_ choices: [SetupChoice]) -> String? {
        if choices.contains(where: { $0.isOn && !$0.isExcluded }) { return nil }
        return choices.allSatisfy(\.isExcluded)
            ? String(localized: "Every account found is set to Never touch.")
            : String(localized: "Turn on at least one agent to connect.")
    }

    /// Whose hook Connect will remove, or nil. Silent while Connect is off.
    static func removalNote(_ choices: [SetupChoice], isRerun: Bool) -> String? {
        guard blockedReason(choices) == nil else { return nil }
        let names = choices
            .filter { !$0.isExcluded && disconnects(isRerun: isRerun, isConnected: $0.isConnected, isOn: $0.isOn) }
            .map(\.name)
        guard !names.isEmpty else { return nil }
        return String(localized: "Connect removes lazyNotch's hook from: \(names.joined(separator: ", ")).")
    }

    static func needsTest(didConnect: Bool, isRunning: Bool, outcome: SetupHookTest.Outcome?) -> Bool {
        didConnect && !isRunning && outcome == nil
    }

    /// A re-run's switched-off agent loses its hooks. A first run only leaves it alone.
    static func disconnects(isRerun: Bool, isConnected: Bool, isOn: Bool) -> Bool {
        isRerun && isConnected && !isOn
    }

    /// Codex runs hooks only after /hooks approval; a real event proves it happened.
    static func waitsForCodex(connected: Bool, readiness: CodexHookReadiness?, heard: Bool) -> Bool {
        connected && !heard && readiness != .approved
    }

    /// The line under the connected screen's title: one per state.
    static func connectedLine(
        connected: [AgentProvider], pythonMissing: Bool, waitsForCodex: Bool, isDoneMain: Bool,
        isRunningTest: Bool, testOutcome: SetupHookTest.Outcome?
    ) -> String {
        if connected.isEmpty { return String(localized: "Connect agents later in Settings › Providers.") }
        if pythonMissing { return String(localized: "Python for the hooks is missing") }
        if waitsForCodex { return String(localized: "One step left for Codex.") }
        if isDoneMain { return String(localized: "lazyNotch tells you when an agent needs you.") }
        if !isRunningTest, testOutcome != nil { return String(localized: "The test didn't get through.") }
        return String(localized: "Checking the connection.")
    }

    /// Done is the main button once everything connected has reported, or nothing is left for the user to do.
    static func isDoneMain(connected: [AgentProvider], awake: Set<AgentProvider>, waitsForCodex: Bool, testCompleted: Bool) -> Bool {
        if connected.allSatisfy(awake.contains) { return true }
        if waitsForCodex { return false }
        return testCompleted || SetupHookTest.provider(toTest: connected) == nil
    }

    private func checkCodexSetup() async {
        // Capture mode spawns nothing.
        guard !CaptureMode.isOn else { return }
        isCheckingCodex = true
        let applicationURLs = ["com.openai.codex", "com.openai.chat"].compactMap {
            NSWorkspace.shared.urlForApplication(withBundleIdentifier: $0)
        }
        let result = await Task.detached(priority: .utility) {
            CodexHookStatusService.check(applicationURLs: applicationURLs)
        }.value
        codexSetup = result
        isCheckingCodex = false
    }

    private func togglePreview(_ id: String) {
        withAnimation(Motion.select(ThemeStore.shared.resolved.motion, reduceMotion: reduceMotion)) {
            if expandedPreviews.contains(id) {
                expandedPreviews.remove(id)
            } else {
                previews[id] = preview(for: id)
                expandedPreviews.insert(id)
            }
        }
    }

    private func preview(for id: String) -> SetupState.HookPreview? {
        switch id {
        case "codex": return SetupState.codexPreview()
        case "devin": return SetupState.devinPreview()
        case "cursor": return SetupState.cursorPreview()
        case "opencode", "gemini", "copilot": return AgentProvider(rawValue: id).flatMap { SetupState.cliPreview($0) }
        default:
            return accountStore.accounts.first { "claude-\($0.key)" == id }
                .map { SetupState.claudePreview(accountDirectory: $0.directory) }
        }
    }

    private func seedSelections(isRerun: Bool) {
        for account in accountStore.accounts where !accountStore.isExcluded(account) {
            if claudeSelections[account.key] == nil {
                let isOn = Self.initialSelection(isRerun: isRerun, firstRun: account.isDefault, current: account.isLazyNotchEnabled)
                claudeSelections[account.key] = isOn
                if isOn { pinnedRows.insert("claude-\(account.key)") }
            }
        }
    }

    /// A re-run starts from what is connected now; first run starts from the defaults.
    static func initialSelection(isRerun: Bool, firstRun: Bool, current: Bool) -> Bool {
        isRerun ? current : firstRun
    }

    static func initialToggle(for provider: AgentProvider, isRerun: Bool, defaults: UserDefaults = .standard) -> Bool {
        initialSelection(
            isRerun: isRerun,
            firstRun: !provider.capabilities.connectsOnRequest,
            current: AppSettings.areHooksEnabled(for: provider, in: defaults)
        )
    }

    private func applyConnect() {
        var anyClaudeEnabled = false
        if isClaudeAvailable {
            for account in accountStore.accounts where !accountStore.isExcluded(account) {
                let isOn = claudeSelections[account.key] ?? account.isDefault
                if isOn {
                    if accountStore.setLazyNotchEnabled(true, for: account) {
                        anyClaudeEnabled = true
                    }
                } else if Self.disconnects(isRerun: isRerun, isConnected: account.isLazyNotchEnabled, isOn: isOn) {
                    accountStore.setLazyNotchEnabled(false, for: account)
                }
            }
        }
        if !anyClaudeEnabled {
            AppSettings.setHooksEnabled(false, for: .claude)
        }

        if isCodexAvailable && codexEnabled {
            let status = IntegrationCoordinator.shared.installHooksIfNeededStatus(for: .codex)
            let installed = status == .installed
            AppSettings.setHooksEnabled(installed, for: .codex)
            setup.connectedCodex = installed
        } else {
            if shouldDisconnect(.codex, isAvailable: isCodexAvailable, isOn: codexEnabled) {
                IntegrationCoordinator.shared.setHooksEnabled(false, for: .codex)
            }
            AppSettings.setHooksEnabled(false, for: .codex)
            setup.connectedCodex = false
        }

        if isDevinAvailable && devinEnabled {
            let status = IntegrationCoordinator.shared.installHooksIfNeededStatus(for: .devin)
            AppSettings.setHooksEnabled(status == .installed, for: .devin)
        } else {
            if shouldDisconnect(.devin, isAvailable: isDevinAvailable, isOn: devinEnabled) {
                IntegrationCoordinator.shared.setHooksEnabled(false, for: .devin)
            }
            AppSettings.setHooksEnabled(false, for: .devin)
        }

        for provider in AgentProvider.optIn {
            let isAvailable = optInAvailable.contains(provider)
            let isOn = optInEnabled.contains(provider)
            if isAvailable && isOn {
                let status = IntegrationCoordinator.shared.installHooksIfNeededStatus(for: provider)
                AppSettings.setHooksEnabled(status == .installed, for: provider)
            } else {
                if shouldDisconnect(provider, isAvailable: isAvailable, isOn: isOn) {
                    IntegrationCoordinator.shared.setHooksEnabled(false, for: provider)
                }
                AppSettings.setHooksEnabled(false, for: provider)
            }
        }

        SetupState.completeSetup()
        setup.connectedProviders = AgentProvider.hooked.filter { AppSettings.areHooksEnabled(for: $0) }
        setup.listenForEvents()
        setup.didConnect = true
        sendTest()
    }

    private func shouldDisconnect(_ provider: AgentProvider, isAvailable: Bool, isOn: Bool) -> Bool {
        isAvailable && Self.disconnects(isRerun: isRerun, isConnected: AppSettings.areHooksEnabled(for: provider), isOn: isOn)
    }

    private func skipSetup() {
        Self.quietExit(isRerun: isRerun, defaults: .standard)
        SetupState.shared.isSetupShowing = false
    }

    /// First run: skipping turns every hook off and completes setup. A re-run's quiet exit only closes the wizard.
    static func quietExit(
        isRerun: Bool,
        defaults: UserDefaults,
        complete: (UserDefaults) -> Void = { SetupState.completeSetup(in: $0) }
    ) {
        guard !isRerun else { return }
        for provider in AgentProvider.hooked {
            AppSettings.setHooksEnabled(false, for: provider, in: defaults)
        }
        complete(defaults)
    }

    private func finishSetup() {
        testTask?.cancel()
        setup.resetProgress()
        SetupState.shared.isSetupShowing = false
    }

    /// Runs the installed hook script with a real payload and waits for that event to arrive through the socket.
    /// Skipped while python3 is known to be missing: the script can't work, and the screen says how to fix that.
    private func sendTest(recheckingPython: Bool = false) {
        guard !setup.isRunningTest, let provider = SetupHookTest.provider(toTest: setup.connectedProviders) else { return }
        testTask?.cancel()
        testTask = Task { @MainActor in
            guard await HookHealthService.shared.pythonAvailable(force: recheckingPython) != false, !Task.isCancelled else { return }
            setup.listenForEvents()
            let sessionId = SetupHookTest.sessionIdPrefix + UUID().uuidString
            setup.testSessionId = sessionId
            setup.testOutcome = nil
            setup.isRunningTest = true

            let payload = SetupHookTest.payload(
                sessionId: sessionId,
                cwd: FileManager.default.homeDirectoryForCurrentUser.path,
                provider: provider
            )
            guard let script = SetupHookTest.scriptURL(for: provider),
                  SetupHookTest.fire(script: script, payload: payload, provider: provider) else {
                setup.isRunningTest = false
                setup.testOutcome = .couldNotRun(provider)
                return
            }
            try? await Task.sleep(for: .seconds(SetupHookTest.timeoutSeconds))
            guard !Task.isCancelled, setup.isRunningTest else { return }
            HookHealthService.shared.refresh()
            let reason = HookHealthService.shared.statuses
                .first { $0.provider == provider && $0.state.isBroken }?.state.reason
            setup.isRunningTest = false
            setup.testOutcome = .noEvent(provider, reason: reason)
        }
    }
}

/// The switch row style for Setup: label on the left, the app's capsule switch on the right, the whole row is the target.
private struct SetupRowToggleStyle: ToggleStyle {
    @Environment(\.panelScale) private var panelScale

    func makeBody(configuration: Configuration) -> some View {
        Button { configuration.isOn.toggle() } label: {
            HStack {
                configuration.label
                Spacer()
                ToggleSwitch(isOn: configuration.isOn)
            }
            .frame(minHeight: 24 * panelScale)
            .contentShape(Rectangle())
        }
        .buttonStyle(PressableButtonStyle())
        // The Toggle is the one accessible element; this button only supplies the click and press.
        .accessibilityHidden(true)
    }
}
