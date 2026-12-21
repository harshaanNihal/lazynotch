import SwiftUI

struct SetupView: View {
    let sessionStore: SessionStore

    @Environment(\.panelScale) private var panelScale
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @AppStorage(AppSettings.showDaySectionKey) private var showDaySection = false
    @AppStorage(AppSettings.showMusicSectionKey) private var showMusicSection = false
    @AppStorage(AppSettings.showRewriteSectionKey) private var showRewriteSection = false
    @AppStorage(AppSettings.showClipsSectionKey) private var showClipsSection = false
    @AppStorage(AppSettings.showDispatchSectionKey) private var showDispatchSection = false

    private var accountStore: ClaudeAccountStore { .shared }

    @State private var claudeSelections: [String: Bool] = [:]
    @State private var codexEnabled = true
    @State private var devinEnabled = true
    /// Setup was already complete when the wizard appeared: it is a re-run from Settings, not first run.
    @State private var isRerun = false
    @State private var expandedPreviews: Set<String> = []

    @State private var isClaudeAvailable = false
    @State private var isCodexAvailable = false
    @State private var isDevinAvailable = false
    /// Hook previews are built once, when a row is first expanded, not on every render.
    @State private var previews: [String: SetupState.HookPreview] = [:]

    @State private var testTask: Task<Void, Never>?
    @State private var codexSetup: CodexHookSetup?
    @State private var isCheckingCodex = false

    private var setup: SetupState { .shared }
    private var didConnect: Bool { setup.didConnect }
    private var connectedCodex: Bool { setup.connectedCodex }
    private var connectedProviders: [AgentProvider] { setup.connectedProviders }
    private var isRunningTest: Bool { setup.isRunningTest }
    private var testOutcome: SetupHookTest.Outcome? { setup.testOutcome }
    private var testCompleted: Bool { setup.testCompleted }

    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                steps
            }
            .scrollIndicators(.automatic)
            // Connect and Skip stay in view: a quiet footer, no rule or well.
            if !didConnect {
                actionButtons
                    .padding(.leading, (14 + 26) * panelScale)
                    .padding(.trailing, 14 * panelScale)
                    .padding(.vertical, 8 * panelScale)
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
            seedSelections(isRerun: rerun)
            codexEnabled = Self.initialSelection(isRerun: rerun, firstRun: true, current: AppSettings.areHooksEnabled(for: .codex))
            devinEnabled = Self.initialSelection(isRerun: rerun, firstRun: true, current: AppSettings.areHooksEnabled(for: .devin))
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

    private var steps: some View {
        VStack(alignment: .leading, spacing: 12 * panelScale) {
            header

            if !didConnect {
                connectStep
                upcomingSteps
                // Extras line up under the step text, past the number.
                extrasSection
                    .padding(.leading, 26 * panelScale)
            } else {
                postConnectSection
            }
        }
        .padding(.horizontal, 14 * panelScale)
        .padding(.vertical, 10 * panelScale)
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 6 * panelScale) {
            HStack(spacing: 8 * panelScale) {
                // Asleep after Connect until the test's event actually arrives through the socket.
                GlowPet(mood: didConnect ? (testCompleted ? .working : .asleep) : .idle, size: 18 * panelScale, label: "A")
                    .accessibilityHidden(true)
                PanelHeadline(String(localized: "Watch your agents from the notch"))
                Spacer(minLength: 0)
            }
            Text("lazyNotch sits in your notch, shows what your coding agents are doing, and tells you when one needs you.")
                .panelFont(size: 12)
                .foregroundColor(TerminalColors.secondaryText)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    /// Step 1 before Connect: pick the agents, see exactly what gets written.
    private var connectStep: some View {
        SetupStep(number: 1, title: "Connect your agents", isDone: false) {
            Text("Pick the agents to watch. Each gets a small hook in its config.")
                .panelFont(size: 12)
                .foregroundColor(TerminalColors.primaryText)
                .fixedSize(horizontal: false, vertical: true)
            providerRows
        }
    }

    /// Before Connect, the rest of setup as titles, so the user can see how long it is.
    @ViewBuilder
    private var upcomingSteps: some View {
        if isClaudeAvailable || isCodexAvailable || isDevinAvailable {
            let codexOn = isCodexAvailable && codexEnabled
            if codexOn {
                SetupStep(number: 2, title: "Approve Codex hooks", isDone: false, isUpcoming: true) {}
            }
            SetupStep(number: codexOn ? 3 : 2, title: "Check the connection", isDone: false, isUpcoming: true) {}
        }
    }

    @ViewBuilder
    private var providerRows: some View {
        VStack(alignment: .leading, spacing: 0) {
            if isClaudeAvailable {
                ForEach(accountStore.accounts) { account in
                    claudeRow(for: account)
                }
            }

            if isCodexAvailable {
                providerRow(
                    id: "codex",
                    name: String(localized: "Codex"),
                    capability: AgentProvider.codex.capabilities.capabilityLine,
                    configPath: "~/.codex/hooks.json",
                    preview: { SetupState.codexPreview() },
                    isOn: $codexEnabled
                )
            }

            if isDevinAvailable {
                providerRow(
                    id: "devin",
                    name: String(localized: "Devin"),
                    capability: AgentProvider.devin.capabilities.capabilityLine,
                    configPath: "~/.config/devin/config.json",
                    preview: { SetupState.devinPreview() },
                    isOn: $devinEnabled
                )
            }

            if !isClaudeAvailable && !isCodexAvailable && !isDevinAvailable {
                Text("No supported agent CLIs detected yet. You can connect them later in Settings.")
                    .panelFont(size: 11)
                    .foregroundColor(TerminalColors.secondaryText)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    @ViewBuilder
    private func claudeRow(for account: ClaudeAccount) -> some View {
        let excluded = accountStore.isExcluded(account)
        let title = account.isDefault
            ? String(localized: "Claude Code")
            : "\(String(localized: "Claude Code")) · \(account.name)"
        let configPath = SetupState.abbreviatingHome(account.directory.appendingPathComponent("settings.json"))

        if excluded {
            HStack(spacing: 8 * panelScale) {
                // Same spacing and 24 pt title line as providerRow, so the title-to-path gap matches the other rows.
                VStack(alignment: .leading, spacing: 4 * panelScale) {
                    Text(title)
                        .panelFont(size: 12, weight: .semibold)
                        .foregroundColor(TerminalColors.secondaryText)
                        .frame(minHeight: 24 * panelScale)
                    Text(configPath)
                        .panelMachineText()
                        .lineLimit(1)
                        .truncationMode(.middle)
                }
                Spacer()
                Text("Never touch")
                    .panelFont(size: 10, weight: .medium)
                    .foregroundColor(TerminalColors.dimmedText)
            }
            .padding(.vertical, 8 * panelScale)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(title), Never touch")
        } else {
            let binding = Binding<Bool>(
                get: { claudeSelections[account.key] ?? account.isDefault },
                set: { claudeSelections[account.key] = $0 }
            )
            providerRow(
                id: "claude-\(account.key)",
                name: title,
                capability: AgentProvider.claude.capabilities.capabilityLine,
                configPath: configPath,
                preview: { SetupState.claudePreview(accountDirectory: account.directory) },
                isOn: binding
            )
        }
    }

    private func providerRow(
        id: String,
        name: String,
        capability: String,
        configPath: String,
        preview: @escaping () -> SetupState.HookPreview,
        isOn: Binding<Bool>
    ) -> some View {
        let isExpanded = expandedPreviews.contains(id)

        return VStack(alignment: .leading, spacing: 4 * panelScale) {
            HStack(spacing: 10 * panelScale) {
                VStack(alignment: .leading, spacing: 2 * panelScale) {
                    Text(name)
                        .panelFont(size: 12, weight: .semibold)
                        .foregroundColor(TerminalColors.primaryText)
                    Text(capability)
                        .panelFont(size: 10)
                        .foregroundColor(TerminalColors.secondaryText)
                        .lineLimit(1)
                }

                Spacer()

                PanelTextAction(
                    title: "Show changes",
                    icon: isExpanded ? "chevron.down" : "chevron.right",
                    role: .quiet,
                    size: .tiny,
                    accessibilityLabel: String(localized: "Show changes for \(name)")
                ) {
                    togglePreview(id, build: preview)
                }

                Button { isOn.wrappedValue.toggle() } label: {
                    ToggleSwitch(isOn: isOn.wrappedValue)
                        .frame(minHeight: 24 * panelScale)
                        .contentShape(Rectangle())
                }
                .buttonStyle(PressableButtonStyle())
                .accessibilityLabel("Connect \(name)")
                .accessibilityValue(isOn.wrappedValue ? String(localized: "On") : String(localized: "Off"))
                .accessibilityAddTraits(.isToggle)
            }

            Text(configPath)
                .panelMachineText()
                .lineLimit(1)
                .truncationMode(.middle)

            if isExpanded, let preview = previews[id] {
                VStack(alignment: .leading, spacing: 4 * panelScale) {
                    ForEach(preview.files, id: \.self) { file in
                        Text(file)
                            .panelMachineText()
                            .lineLimit(1)
                            .truncationMode(.middle)
                    }

                    ScrollView([.horizontal, .vertical]) {
                        Text(preview.fragment)
                            .panelMachineText()
                            .textSelection(.enabled)
                    }
                    .frame(maxHeight: 110 * panelScale)
                }
            }
        }
        .padding(.vertical, 8 * panelScale)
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

    private var hasAnyAgent: Bool { isClaudeAvailable || isCodexAvailable || isDevinAvailable }

    private var hasSelection: Bool {
        (isClaudeAvailable && accountStore.accounts.contains { !accountStore.isExcluded($0) && (claudeSelections[$0.key] ?? $0.isDefault) })
            || (isCodexAvailable && codexEnabled)
            || (isDevinAvailable && devinEnabled)
    }

    /// Hotkeys are off by default; say so until the user sets one.
    static func showsNoShortcutHint(in defaults: UserDefaults) -> Bool {
        [AppSettings.panelToggleShortcutKey, AppSettings.askShortcutKey, AppSettings.nextBlockedShortcutKey]
            .allSatisfy { AppSettings.shortcut(forKey: $0, in: defaults) == nil }
    }

    static func showsSecondaryAction(hasAnyAgent: Bool) -> Bool { hasAnyAgent }

    private var actionButtons: some View {
        VStack(alignment: .leading, spacing: 4 * panelScale) {
            HStack(spacing: 12 * panelScale) {
                if hasAnyAgent {
                    PanelTextAction(
                        title: "Connect",
                        role: .alive,
                        accessibilityLabel: String(localized: "Connect selected agents"),
                        action: applyConnect
                    )
                    .disabled(!hasSelection)
                    .keyboardShortcut(.defaultAction)
                } else {
                    // Nothing to connect: Connect would only report a false "Done".
                    PanelTextAction(
                        title: "Continue",
                        role: .alive,
                        accessibilityLabel: String(localized: "Continue without connecting"),
                        action: skipSetup
                    )
                    .keyboardShortcut(.defaultAction)
                }

                // With no agent found, "Continue" already does this, so a second button would be a duplicate.
                if Self.showsSecondaryAction(hasAnyAgent: hasAnyAgent) {
                    PanelTextAction(
                        title: isRerun ? "Close" : "Skip for now",
                        role: .quiet,
                        accessibilityLabel: isRerun ? String(localized: "Close setup") : String(localized: "Skip setup for now"),
                        action: skipSetup
                    )
                }

                Spacer()
            }
            // Skipping turns every hook off and Setup does not return, so say where it lives.
            Text("Connect agents later in Settings › Providers.")
                .panelFont(size: 10)
                .foregroundColor(TerminalColors.dimmedText)
        }
    }

    private func checkCodexSetup() async {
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

    @ViewBuilder
    private var postConnectSection: some View {
        let testable = SetupHookTest.provider(toTest: connectedProviders) != nil
        let approveNumber = 2
        let testNumber = connectedCodex ? 3 : 2
        VStack(alignment: .leading, spacing: 12 * panelScale) {
            SetupStep(number: 1, title: "Connect your agents", isDone: true) {
                if !connectedProviders.isEmpty {
                    connectedFlock
                }
            }

            if connectedCodex {
                SetupStep(number: approveNumber, title: "Approve Codex hooks", isDone: setup.isAwake(.codex)) {
                    // The same view and check as Settings; its own inset is dropped to sit in the step.
                    CodexHookSetupView(
                        setup: codexSetup,
                        isChecking: isCheckingCodex,
                        hasSession: sessionStore.sortedSessions.contains { $0.provider == .codex },
                        recheck: { Task { await checkCodexSetup() } }
                    )
                    .padding(.horizontal, -SettingsLayout.pickerOptionHorizontalPadding)
                    .task { await checkCodexSetup() }
                }
            }

            if testable {
                SetupStep(number: testNumber, title: "Check the connection", isDone: testCompleted) {
                    Text("Send a test event through the hook to see it arrive here.")
                        .panelFont(size: 12)
                        .foregroundColor(TerminalColors.primaryText)
                        .fixedSize(horizontal: false, vertical: true)
                    if !testCompleted {
                        PanelTextAction(
                            title: isRunningTest ? "Testing…" : "Send a test",
                            accessibilityLabel: isRunningTest ? String(localized: "Testing…") : String(localized: "Send a test"),
                            action: runLiveTest
                        )
                        .disabled(isRunningTest)
                    }
                    if let text = testStatusText {
                        Text(text)
                            .panelFont(size: 10)
                            .foregroundColor(testStatusColor)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            } else if let text = testStatusText {
                Text(text)
                    .panelFont(size: 10)
                    .foregroundColor(testStatusColor)
                    .fixedSize(horizontal: false, vertical: true)
            }

            // With nothing to test (Codex alone), there is no test to skip.
            let isDone = testCompleted || !testable
            PanelTextAction(
                title: isDone ? "Done" : "Skip test",
                role: isDone ? .alive : .quiet,
                accessibilityLabel: isDone ? String(localized: "Done") : String(localized: "Skip test"),
                action: finishSetup
            )
            .keyboardShortcut(isDone ? KeyboardShortcut.defaultAction : nil)
            .padding(.leading, 26 * panelScale)

            Text("Click the notch any time, or open lazyNotch again from Spotlight.")
                .panelFont(size: 10)
                .foregroundColor(TerminalColors.dimmedText)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.leading, 26 * panelScale)

            if Self.showsNoShortcutHint(in: .standard) {
                Text("No keyboard shortcut is set. You can set one in Settings › General.")
                    .panelFont(size: 10)
                    .foregroundColor(TerminalColors.dimmedText)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.leading, 26 * panelScale)
            }
        }
    }

    private var testStatusText: String? {
        if isRunningTest { return String(localized: "Waiting for the event…") }
        if let testOutcome { return SetupHookTest.message(for: testOutcome) }
        return SetupHookTest.provider(toTest: connectedProviders) == nil && connectedCodex
            ? SetupHookTest.message(for: .codexOnly) : nil
    }

    private var testStatusColor: Color {
        switch testOutcome {
        case .received: NightPalette.glowInk
        case .couldNotRun, .noEvent: TerminalColors.red
        case .codexOnly, nil: TerminalColors.secondaryText
        }
    }

    /// One creature per connected agent: asleep until that agent's first real hook event lands.
    private var connectedFlock: some View {
        HStack(spacing: 12 * panelScale) {
            ForEach(connectedProviders, id: \.self) { provider in
                let awake = setup.isAwake(provider)
                HStack(spacing: 6 * panelScale) {
                    GlowPet(mood: awake ? .working : .asleep, size: 12 * panelScale, label: provider.displayName, mascotSlot: MascotSlot(provider))
                    Text(verbatim: provider.displayName)
                        .panelFont(size: 10, weight: .medium)
                        .foregroundColor(awake ? TerminalColors.primaryText : TerminalColors.secondaryText)
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text(verbatim: provider.displayName))
                .accessibilityValue(awake ? String(localized: "Event received") : String(localized: "Waiting for its first event"))
            }
            Spacer(minLength: 0)
        }
    }

    private func togglePreview(_ id: String, build: () -> SetupState.HookPreview) {
        withAnimation(Motion.select(ThemeStore.shared.resolved.motion, reduceMotion: reduceMotion)) {
            if expandedPreviews.contains(id) {
                expandedPreviews.remove(id)
            } else {
                previews[id] = build()
                expandedPreviews.insert(id)
            }
        }
    }

    private func seedSelections(isRerun: Bool) {
        for account in accountStore.accounts where !accountStore.isExcluded(account) {
            if claudeSelections[account.key] == nil {
                claudeSelections[account.key] = Self.initialSelection(isRerun: isRerun, firstRun: account.isDefault, current: account.isLazyNotchEnabled)
            }
        }
    }

    /// A re-run starts from what is connected now; first run starts from the defaults.
    static func initialSelection(isRerun: Bool, firstRun: Bool, current: Bool) -> Bool {
        isRerun ? current : firstRun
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
            AppSettings.setHooksEnabled(false, for: .codex)
            setup.connectedCodex = false
        }

        if isDevinAvailable && devinEnabled {
            let status = IntegrationCoordinator.shared.installHooksIfNeededStatus(for: .devin)
            AppSettings.setHooksEnabled(status == .installed, for: .devin)
        } else {
            AppSettings.setHooksEnabled(false, for: .devin)
        }

        SetupState.completeSetup()
        setup.connectedProviders = AgentProvider.hooked.filter { AppSettings.areHooksEnabled(for: $0) }
        setup.listenForEvents()
        setup.didConnect = true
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
    private func runLiveTest() {
        guard !isRunningTest, let provider = SetupHookTest.provider(toTest: connectedProviders) else { return }
        setup.listenForEvents()
        let sessionId = SetupHookTest.sessionIdPrefix + UUID().uuidString
        setup.testSessionId = sessionId
        setup.testOutcome = nil
        setup.isRunningTest = true

        let payload = SetupHookTest.payload(
            sessionId: sessionId,
            cwd: FileManager.default.homeDirectoryForCurrentUser.path
        )
        guard let script = SetupHookTest.scriptURL(for: provider),
              SetupHookTest.fire(script: script, payload: payload) else {
            setup.isRunningTest = false
            setup.testOutcome = .couldNotRun(provider)
            return
        }

        testTask?.cancel()
        testTask = Task { @MainActor in
            try? await Task.sleep(for: .seconds(SetupHookTest.timeoutSeconds))
            guard !Task.isCancelled, isRunningTest else { return }
            HookHealthService.shared.refresh()
            let reason = HookHealthService.shared.statuses
                .first { $0.provider == provider && $0.state.isBroken }?.state.reason
            setup.isRunningTest = false
            setup.testOutcome = .noEvent(provider, reason: reason)
        }
    }
}

/// One numbered step of the setup list: serif number, title, state, then its plain sentence and actions. No card.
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

private struct SetupStep<Content: View>: View {
    let number: Int
    let title: LocalizedStringKey
    let isDone: Bool
    /// A step still ahead: its title is dimmed.
    var isUpcoming = false
    @ViewBuilder let content: Content
    @Environment(\.panelScale) private var panelScale

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 10 * panelScale) {
            Text(number.formatted())
                .panelFont(size: 16, weight: .semibold, design: .serif)
                .foregroundColor(TerminalColors.secondaryText)
                .frame(width: 16 * panelScale, alignment: .leading)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 6 * panelScale) {
                HStack(spacing: 8 * panelScale) {
                    Text(title)
                        .panelFont(size: 13, weight: .semibold)
                        .foregroundColor(isUpcoming ? TerminalColors.dimmedText : TerminalColors.primaryText)
                        .accessibilityAddTraits(.isHeader)
                    Spacer(minLength: 0)
                    Text(isDone ? "Done" : "To do")
                        .panelFont(size: 10, weight: .medium)
                        .foregroundColor(isDone ? TerminalColors.secondaryText : TerminalColors.dimmedText)
                }
                content
            }
        }
    }
}

