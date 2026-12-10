import SwiftUI

struct SetupView: View {
    let sessionStore: SessionStore

    @Environment(\.panelScale) private var panelScale
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @AppStorage(AppSettings.showDaySectionKey) private var showDaySection = true
    @AppStorage(AppSettings.showRewriteSectionKey) private var showRewriteSection = true
    @AppStorage(AppSettings.showClipsSectionKey) private var showClipsSection = false
    @AppStorage(AppSettings.showDispatchSectionKey) private var showDispatchSection = true

    private var accountStore: ClaudeAccountStore { .shared }

    @State private var claudeSelections: [String: Bool] = [:]
    @State private var codexEnabled = true
    @State private var devinEnabled = true
    @State private var expandedPreviews: Set<String> = []

    @State private var isClaudeAvailable = IntegrationCoordinator.shared.isProviderAvailable(for: .claude)
    @State private var isCodexAvailable = IntegrationCoordinator.shared.isProviderAvailable(for: .codex)
    @State private var isDevinAvailable = IntegrationCoordinator.shared.isProviderAvailable(for: .devin)

    @State private var testTask: Task<Void, Never>?

    private var setup: SetupState { .shared }
    private var didConnect: Bool { setup.didConnect }
    private var connectedCodex: Bool { setup.connectedCodex }
    private var connectedProviders: [AgentProvider] { setup.connectedProviders }
    private var isRunningTest: Bool { setup.isRunningTest }
    private var testOutcome: SetupHookTest.Outcome? { setup.testOutcome }
    private var testCompleted: Bool { setup.testCompleted }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14 * panelScale) {
                header

                if !didConnect {
                    connectStep
                    // Extras and actions line up under the step text, past the number.
                    Group {
                        extrasSection
                        actionButtons
                    }
                    .padding(.leading, 26 * panelScale)
                } else {
                    postConnectSection
                }
            }
            .padding(.horizontal, 14 * panelScale)
            .padding(.vertical, 10 * panelScale)
        }
        .scrollIndicators(.hidden)
        .animation(Motion.select(ThemeStore.shared.resolved.motion, reduceMotion: reduceMotion), value: didConnect)
        .onAppear {
            seedSelections()
        }
        .onChange(of: setup.testOutcome) { _, outcome in
            if let outcome { AccessibilityNotification.Announcement(SetupHookTest.message(for: outcome)).post() }
        }
        .onChange(of: accountStore.accounts) { _, _ in
            seedSelections()
        }
        .onChange(of: showRewriteSection) {
            SectionServices.rewriteChanged()
        }
        .onChange(of: showClipsSection) {
            SectionServices.clipsChanged()
        }
        .onDisappear {
            // An abandoned test can't finish without its timeout task; the rest of the progress stays in SetupState.
            testTask?.cancel()
            setup.isRunningTest = false
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 5 * panelScale) {
            HStack(spacing: 8 * panelScale) {
                // Asleep after Connect until the test's event actually arrives through the socket.
                GlowPet(mood: didConnect ? (testCompleted ? .working : .asleep) : .idle, size: 18 * panelScale, label: "A")
                    .accessibilityHidden(true)
                PanelHeadline("Watch your agents from the notch.")
                Spacer(minLength: 0)
            }
            Text("Notchfly sits in your notch, shows what your coding agents are doing, and tells you when one needs you.")
                .panelFont(size: 12)
                .foregroundColor(TerminalColors.secondaryText)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    /// Step 1 before Connect: pick the agents, see exactly what gets written.
    private var connectStep: some View {
        SetupStep(number: 1, kicker: "Connect your agents", isDone: false) {
            Text("Pick the agents to watch. Each gets a small hook in its config.")
                .panelFont(size: 12)
                .foregroundColor(TerminalColors.primaryText)
                .fixedSize(horizontal: false, vertical: true)
            providerRows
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
                    configPath: "~/.codex/hooks.json",
                    preview: SetupState.codexPreview(),
                    isOn: $codexEnabled
                )
            }

            if isDevinAvailable {
                providerRow(
                    id: "devin",
                    name: String(localized: "Devin"),
                    configPath: "~/.config/devin/config.json",
                    preview: SetupState.devinPreview(),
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
                VStack(alignment: .leading, spacing: 2 * panelScale) {
                    Text(title)
                        .panelFont(size: 12, weight: .semibold)
                        .foregroundColor(TerminalColors.secondaryText)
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
            .overlay(alignment: .bottom) { SetupRule() }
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
                configPath: configPath,
                preview: SetupState.claudePreview(accountDirectory: account.directory),
                isOn: binding
            )
        }
    }

    private func providerRow(
        id: String,
        name: String,
        configPath: String,
        preview: SetupState.HookPreview,
        isOn: Binding<Bool>
    ) -> some View {
        let isExpanded = expandedPreviews.contains(id)

        return VStack(alignment: .leading, spacing: 3 * panelScale) {
            HStack(spacing: 10 * panelScale) {
                Text(name)
                    .panelFont(size: 12, weight: .semibold)
                    .foregroundColor(TerminalColors.primaryText)

                Spacer()

                Button {
                    togglePreview(id)
                } label: {
                    HStack(spacing: 3 * panelScale) {
                        Image(systemName: "chevron.right")
                            .panelIcon(size: 9, weight: .semibold)
                            .rotationEffect(.degrees(isExpanded ? 90 : 0))
                        Text("Show changes")
                            .panelFont(size: 10, weight: .medium)
                    }
                    .foregroundColor(TerminalColors.secondaryText)
                    .frame(minHeight: 22)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Show changes for \(name)")

                Button { isOn.wrappedValue.toggle() } label: {
                    ToggleSwitch(isOn: isOn.wrappedValue)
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

            if isExpanded {
                VStack(alignment: .leading, spacing: 4 * panelScale) {
                    ForEach(preview.files, id: \.self) { file in
                        Text(file)
                            .panelMachineText()
                            .lineLimit(1)
                            .truncationMode(.middle)
                    }

                    ScrollView(.horizontal) {
                        Text(preview.fragment)
                            .panelFont(size: 10, design: .monospaced)
                            .foregroundColor(TerminalColors.secondaryText)
                            .textSelection(.enabled)
                    }
                    .frame(maxHeight: 110 * panelScale)
                    .padding(6 * panelScale)
                    .background(NightPalette.ground, in: RoundedRectangle(cornerRadius: themedRadius(4)))
                }
            }
        }
        .padding(.vertical, 8 * panelScale)
        .overlay(alignment: .bottom) { SetupRule() }
    }

    private var extrasSection: some View {
        VStack(alignment: .leading, spacing: 6 * panelScale) {
            Text("Extras")
                .panelKicker()
                .accessibilityAddTraits(.isHeader)

            VStack(alignment: .leading, spacing: 6 * panelScale) {
                extraToggle(title: String(localized: "Day · calendar & focus"), isOn: $showDaySection)
                extraToggle(title: String(localized: "Screens · screenshots"), isOn: $showClipsSection)
                extraToggle(title: String(localized: "Rewrite · clipboard"), isOn: $showRewriteSection)
                if DispatchBackend.current != nil {
                    extraToggle(title: String(localized: "Dispatch · start agents"), isOn: $showDispatchSection)
                }
            }
        }
    }

    private func extraToggle(title: String, isOn: Binding<Bool>) -> some View {
        Button { isOn.wrappedValue.toggle() } label: {
            HStack {
                Text(title)
                    .panelFont(size: 11, weight: .medium)
                    .foregroundColor(TerminalColors.primaryText)
                Spacer()
                ToggleSwitch(isOn: isOn.wrappedValue)
            }
        }
        .buttonStyle(PressableButtonStyle())
        .accessibilityLabel("Enable \(title) section")
        .accessibilityValue(isOn.wrappedValue ? String(localized: "On") : String(localized: "Off"))
        .accessibilityAddTraits(.isToggle)
    }

    private var actionButtons: some View {
        HStack(spacing: 16 * panelScale) {
            SetupAction(
                title: "Connect",
                isPrimary: true,
                accessibilityLabel: String(localized: "Connect selected agents"),
                action: applyConnect
            )

            SetupAction(
                title: "Skip for now",
                isPrimary: false,
                accessibilityLabel: String(localized: "Skip setup for now"),
                action: skipSetup
            )

            Spacer()
        }
    }

    @ViewBuilder
    private var postConnectSection: some View {
        let testable = SetupHookTest.provider(toTest: connectedProviders) != nil
        let approveNumber = 2
        let testNumber = connectedCodex ? 3 : 2
        VStack(alignment: .leading, spacing: 14 * panelScale) {
            SetupStep(number: 1, kicker: "Connect your agents", isDone: true) {
                if !connectedProviders.isEmpty {
                    connectedFlock
                }
            }

            if connectedCodex {
                SetupStep(number: approveNumber, kicker: "Approve Codex hooks", isDone: false) {
                    Text("Open Codex in Terminal, approve all 3 Notchfly hooks, then send a message in a new Codex chat.")
                        .panelFont(size: 12)
                        .foregroundColor(TerminalColors.primaryText)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(verbatim: "/hooks · notchi-codex-hook.sh")
                        .panelMachineText()
                }
            }

            if testable {
                SetupStep(number: testNumber, kicker: "Check the connection", isDone: testCompleted) {
                    Text("Send a test event through the hook to see it arrive here.")
                        .panelFont(size: 12)
                        .foregroundColor(TerminalColors.primaryText)
                        .fixedSize(horizontal: false, vertical: true)
                    if !testCompleted {
                        SetupAction(
                            title: isRunningTest ? "Testing…" : "Send a test",
                            isPrimary: true,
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
            SetupAction(
                title: isDone ? "Done" : "Skip test",
                isPrimary: isDone,
                accessibilityLabel: isDone ? String(localized: "Done") : String(localized: "Skip test"),
                action: finishSetup
            )
            .padding(.leading, 26 * panelScale)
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
                HStack(spacing: 5 * panelScale) {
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

    private func togglePreview(_ id: String) {
        withAnimation(Motion.select(ThemeStore.shared.resolved.motion, reduceMotion: reduceMotion)) {
            if expandedPreviews.contains(id) { expandedPreviews.remove(id) } else { expandedPreviews.insert(id) }
        }
    }

    private func seedSelections() {
        for account in accountStore.accounts where !accountStore.isExcluded(account) {
            if claudeSelections[account.key] == nil {
                claudeSelections[account.key] = account.isDefault
            }
        }
    }

    private func applyConnect() {
        var anyClaudeEnabled = false
        if isClaudeAvailable {
            for account in accountStore.accounts where !accountStore.isExcluded(account) {
                let isOn = claudeSelections[account.key] ?? account.isDefault
                if isOn {
                    if accountStore.setNotchiEnabled(true, for: account) {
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

        UserDefaults.standard.set(true, forKey: AppSettings.setupCompletedKey)
        setup.connectedProviders = AgentProvider.allCases.filter { AppSettings.areHooksEnabled(for: $0) }
        setup.listenForEvents()
        setup.didConnect = true
    }

    private func skipSetup() {
        for provider in AgentProvider.allCases {
            AppSettings.setHooksEnabled(false, for: provider)
        }
        UserDefaults.standard.set(true, forKey: AppSettings.setupCompletedKey)
        SetupState.shared.isSetupShowing = false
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

/// One numbered step of the setup list: serif number, kicker, state, then its plain sentence and actions. No card.
private struct SetupStep<Content: View>: View {
    let number: Int
    let kicker: LocalizedStringKey
    let isDone: Bool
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
                    Text(kicker)
                        .panelKicker()
                        .accessibilityAddTraits(.isHeader)
                    Spacer(minLength: 0)
                    Text(isDone ? "Done" : "To do")
                        .panelFont(size: 10, weight: .medium)
                        .foregroundColor(isDone ? NightPalette.glowInk : TerminalColors.dimmedText)
                }
                content
            }
        }
    }
}

private struct SetupRule: View {
    var body: some View {
        Rectangle().fill(NightPalette.slateDeep.opacity(0.5)).frame(height: 1)
            .accessibilityHidden(true)
    }
}

/// Text-style setup action: no pill, underlined on hover.
private struct SetupAction: View {
    let title: LocalizedStringKey
    let isPrimary: Bool
    let accessibilityLabel: String
    let action: () -> Void
    @Environment(\.isEnabled) private var isEnabled
    @State private var isHovered = false

    var body: some View {
        Button(action: action) {
            Text(title)
                .panelFont(size: 12, weight: isPrimary ? .semibold : .medium)
                .underline(isHovered && isEnabled)
                .foregroundColor(isPrimary ? TerminalColors.primaryText : TerminalColors.secondaryText)
                .opacity(isEnabled ? 1 : 0.5)
                .widenHitArea(h: 4, v: 5)
        }
        .buttonStyle(.plain)
        .onHover { isHovered = $0 }
        .accessibilityLabel(accessibilityLabel)
    }
}
