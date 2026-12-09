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
            VStack(alignment: .leading, spacing: 10 * panelScale) {
                header

                if !didConnect {
                    providerRows
                    extrasSection
                    actionButtons
                } else {
                    postConnectSection
                }
            }
            .padding(.horizontal, 14 * panelScale)
            .padding(.vertical, 10 * panelScale)
        }
        .scrollIndicators(.hidden)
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
        HStack(spacing: 8 * panelScale) {
            // Asleep after Connect until the test's event actually arrives through the socket.
            GlowPet(mood: didConnect ? (testCompleted ? .working : .asleep) : .idle, size: 18 * panelScale, label: "A")
                .accessibilityHidden(true)

            Text("Connect your agents")
                .panelFont(size: 13, weight: .semibold)
                .foregroundColor(TerminalColors.primaryText)

            Spacer()
        }
    }

    @ViewBuilder
    private var providerRows: some View {
        VStack(alignment: .leading, spacing: 6 * panelScale) {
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
                        .panelFont(size: 10)
                        .foregroundColor(TerminalColors.dimmedText)
                }
                Spacer()
                Text("Never touch")
                    .panelFont(size: 10, weight: .medium)
                    .foregroundColor(TerminalColors.dimmedText)
            }
            .padding(.horizontal, 10 * panelScale)
            .padding(.vertical, 8 * panelScale)
            .background(NightPalette.well.opacity(0.35), in: RoundedRectangle(cornerRadius: themedRadius(6)))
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

        return VStack(alignment: .leading, spacing: 6 * panelScale) {
            HStack(spacing: 8 * panelScale) {
                VStack(alignment: .leading, spacing: 2 * panelScale) {
                    Text(name)
                        .panelFont(size: 12, weight: .semibold)
                        .foregroundColor(TerminalColors.primaryText)
                    Text(configPath)
                        .panelFont(size: 10)
                        .foregroundColor(TerminalColors.secondaryText)
                        .lineLimit(1)
                        .truncationMode(.middle)
                }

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

            if isExpanded {
                VStack(alignment: .leading, spacing: 4 * panelScale) {
                    ForEach(preview.files, id: \.self) { file in
                        Text(file)
                            .panelFont(size: 10, weight: .medium)
                            .foregroundColor(TerminalColors.primaryText)
                    }

                    ScrollView(.horizontal) {
                        Text(preview.fragment)
                            .font(PanelTypography.font(size: 10 * panelScale, design: .monospaced))
                            .foregroundColor(TerminalColors.secondaryText)
                            .textSelection(.enabled)
                    }
                    .frame(maxHeight: 110 * panelScale)
                    .padding(6 * panelScale)
                    .background(NightPalette.ground, in: RoundedRectangle(cornerRadius: themedRadius(4)))
                }
            }
        }
        .padding(.horizontal, 10 * panelScale)
        .padding(.vertical, 8 * panelScale)
        .background(NightPalette.well.opacity(0.5), in: RoundedRectangle(cornerRadius: themedRadius(6)))
    }

    private var extrasSection: some View {
        VStack(alignment: .leading, spacing: 6 * panelScale) {
            Text("Extras")
                .panelFont(size: 10, weight: .medium)
                .foregroundColor(TerminalColors.secondaryText)

            VStack(alignment: .leading, spacing: 6 * panelScale) {
                extraToggle(title: String(localized: "Day · calendar & focus"), isOn: $showDaySection)
                extraToggle(title: String(localized: "Screens · screenshots"), isOn: $showClipsSection)
                extraToggle(title: String(localized: "Rewrite · clipboard"), isOn: $showRewriteSection)
                if DispatchBackend.current != nil {
                    extraToggle(title: String(localized: "Dispatch · start agents"), isOn: $showDispatchSection)
                }
                Spacer()
            }
        }
        .padding(.horizontal, 10 * panelScale)
        .padding(.vertical, 8 * panelScale)
        .background(NightPalette.well.opacity(0.35), in: RoundedRectangle(cornerRadius: themedRadius(6)))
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
        HStack(spacing: 8 * panelScale) {
            CapsuleButton(
                title: "Connect",
                kind: .primary,
                accessibilityLabel: String(localized: "Connect selected agents"),
                horizontalPadding: 14 * panelScale,
                verticalPadding: 6 * panelScale,
                action: applyConnect
            )

            CapsuleButton(
                title: "Skip for now",
                kind: .quiet,
                accessibilityLabel: String(localized: "Skip setup for now"),
                horizontalPadding: 12 * panelScale,
                verticalPadding: 6 * panelScale,
                action: skipSetup
            )

            Spacer()
        }
        .padding(.top, 2 * panelScale)
    }

    @ViewBuilder
    private var postConnectSection: some View {
        VStack(alignment: .leading, spacing: 10 * panelScale) {
            if !connectedProviders.isEmpty {
                connectedFlock
            }

            if connectedCodex {
                VStack(alignment: .leading, spacing: 3 * panelScale) {
                    Text("Codex hook approval")
                        .panelFont(size: 11, weight: .semibold)
                        .foregroundColor(TerminalColors.primaryText)
                    Text("Open Codex in Terminal, run /hooks and approve all 3 NotchDeck hooks (notchi-codex-hook.sh), then send a message in a new Codex chat.")
                        .panelFont(size: 10)
                        .foregroundColor(TerminalColors.secondaryText)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.horizontal, 10 * panelScale)
                .padding(.vertical, 8 * panelScale)
                .background(NightPalette.well.opacity(0.5), in: RoundedRectangle(cornerRadius: themedRadius(6)))
            }

            HStack(spacing: 8 * panelScale) {
                if !testCompleted, SetupHookTest.provider(toTest: connectedProviders) != nil {
                    CapsuleButton(
                        title: isRunningTest ? "Testing…" : "Send a test",
                        kind: .primary,
                        accessibilityLabel: isRunningTest ? String(localized: "Testing…") : String(localized: "Send a test"),
                        horizontalPadding: 14 * panelScale,
                        verticalPadding: 6 * panelScale,
                        action: runLiveTest
                    )
                    .disabled(isRunningTest)
                }

                // With nothing to test (Codex alone), there is no test to skip.
                let isDone = testCompleted || SetupHookTest.provider(toTest: connectedProviders) == nil
                CapsuleButton(
                    title: isDone ? "Done" : "Skip test",
                    kind: isDone ? .primary : .quiet,
                    accessibilityLabel: isDone ? String(localized: "Done") : String(localized: "Skip test"),
                    horizontalPadding: 12 * panelScale,
                    verticalPadding: 6 * panelScale,
                    action: finishSetup
                )

                Spacer()
            }

            if let text = testStatusText {
                Text(text)
                    .panelFont(size: 10)
                    .foregroundColor(testStatusColor)
                    .fixedSize(horizontal: false, vertical: true)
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
        if reduceMotion || ThemeStore.shared.resolved.motion == .still {
            if expandedPreviews.contains(id) { expandedPreviews.remove(id) } else { expandedPreviews.insert(id) }
        } else {
            withAnimation(.easeInOut(duration: 0.18)) {
                if expandedPreviews.contains(id) { expandedPreviews.remove(id) } else { expandedPreviews.insert(id) }
            }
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
