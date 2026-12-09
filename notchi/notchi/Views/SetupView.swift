import SwiftUI

struct SetupView: View {
    let sessionStore: SessionStore

    @Environment(\.panelScale) private var panelScale
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @AppStorage(AppSettings.showDaySectionKey) private var showDaySection = false
    @AppStorage(AppSettings.showRewriteSectionKey) private var showRewriteSection = false
    @AppStorage(AppSettings.showClipsSectionKey) private var showClipsSection = false
    @AppStorage(AppSettings.showDispatchSectionKey) private var showDispatchSection = false

    private var accountStore: ClaudeAccountStore { .shared }

    @State private var claudeSelections: [String: Bool] = [:]
    @State private var codexEnabled = true
    @State private var devinEnabled = true
    @State private var expandedPreviews: Set<String> = []

    @State private var isClaudeAvailable = IntegrationCoordinator.shared.isProviderAvailable(for: .claude)
    @State private var isCodexAvailable = IntegrationCoordinator.shared.isProviderAvailable(for: .codex)
    @State private var isDevinAvailable = IntegrationCoordinator.shared.isProviderAvailable(for: .devin)

    @State private var didConnect = false
    @State private var connectedCodex = false
    @State private var isRunningTest = false
    @State private var testCompleted = false
    @State private var testMood: PetMood = .idle
    @State private var testTask: Task<Void, Never>?

    private static let testRawSessionId = "notchdeck-setup-test"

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
        .onChange(of: accountStore.accounts) { _, _ in
            seedSelections()
        }
        .onChange(of: showRewriteSection) { _, enabled in
            if enabled {
                ClipboardHistory.shared.start()
            } else {
                ClipboardHistory.shared.stop()
            }
        }
        .onChange(of: showClipsSection) { _, enabled in
            if enabled { ClipStore.shared.start() } else { ClipStore.shared.stop() }
        }
        .onDisappear {
            testTask?.cancel()
        }
    }

    private var header: some View {
        HStack(spacing: 8 * panelScale) {
            GlowPet(mood: didConnect ? testMood : .idle, size: 18 * panelScale, label: "A")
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
            .background(NightPalette.well.opacity(0.35), in: RoundedRectangle(cornerRadius: 6))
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
                            .font(PanelTypography.font(size: 9 * panelScale, design: .monospaced))
                            .foregroundColor(TerminalColors.secondaryText)
                            .textSelection(.enabled)
                    }
                    .frame(maxHeight: 110 * panelScale)
                    .padding(6 * panelScale)
                    .background(NightPalette.ground, in: RoundedRectangle(cornerRadius: 4))
                }
            }
        }
        .padding(.horizontal, 10 * panelScale)
        .padding(.vertical, 8 * panelScale)
        .background(NightPalette.well.opacity(0.5), in: RoundedRectangle(cornerRadius: 6))
    }

    private var extrasSection: some View {
        VStack(alignment: .leading, spacing: 6 * panelScale) {
            Text("Extras")
                .panelFont(size: 10, weight: .medium)
                .foregroundColor(TerminalColors.secondaryText)

            VStack(alignment: .leading, spacing: 6 * panelScale) {
                extraToggle(title: String(localized: "Day · calendar & focus"), isOn: $showDaySection)
                extraToggle(title: String(localized: "Clips · screenshots"), isOn: $showClipsSection)
                extraToggle(title: String(localized: "Rewrite · clipboard"), isOn: $showRewriteSection)
                if HerdrService.isAvailable || TmuxService.shared.isAvailable {
                    extraToggle(title: String(localized: "Dispatch · start agents"), isOn: $showDispatchSection)
                }
                Spacer()
            }
        }
        .padding(.horizontal, 10 * panelScale)
        .padding(.vertical, 8 * panelScale)
        .background(NightPalette.well.opacity(0.35), in: RoundedRectangle(cornerRadius: 6))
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
            Button(action: applyConnect) {
                Text("Connect")
                    .panelFont(size: 11, weight: .semibold)
                    .foregroundColor(ThemeStore.shared.resolved.palette.onAccent)
                    .padding(.horizontal, 14 * panelScale)
                    .padding(.vertical, 6 * panelScale)
                    .background(NightPalette.glow, in: Capsule())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Connect selected agents")

            Button(action: skipSetup) {
                Text("Skip for now")
                    .panelFont(size: 11, weight: .medium)
                    .foregroundColor(TerminalColors.secondaryText)
                    .padding(.horizontal, 12 * panelScale)
                    .padding(.vertical, 6 * panelScale)
                    .background(NightPalette.well, in: Capsule())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Skip setup for now")

            Spacer()
        }
        .padding(.top, 2 * panelScale)
    }

    @ViewBuilder
    private var postConnectSection: some View {
        VStack(alignment: .leading, spacing: 10 * panelScale) {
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
                .background(NightPalette.well.opacity(0.5), in: RoundedRectangle(cornerRadius: 6))
            }

            HStack(spacing: 8 * panelScale) {
                if !testCompleted {
                    Button(action: runLiveTest) {
                        Text(isRunningTest ? "Testing…" : "Preview the creature")
                            .panelFont(size: 11, weight: .semibold)
                            .foregroundColor(ThemeStore.shared.resolved.palette.onAccent)
                            .padding(.horizontal, 14 * panelScale)
                            .padding(.vertical, 6 * panelScale)
                            .background(NightPalette.glow, in: Capsule())
                    }
                    .buttonStyle(.plain)
                    .disabled(isRunningTest)
                    .accessibilityLabel("Preview the creature")
                }

                Button(action: finishSetup) {
                    Text(testCompleted ? "Done" : "Skip test")
                        .panelFont(size: 11, weight: .medium)
                        .foregroundColor(testCompleted ? ThemeStore.shared.resolved.palette.onAccent : TerminalColors.secondaryText)
                        .padding(.horizontal, 12 * panelScale)
                        .padding(.vertical, 6 * panelScale)
                        .background(testCompleted ? NightPalette.glow : NightPalette.well, in: Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(testCompleted ? "Done" : "Skip test")

                Spacer()
            }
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
            connectedCodex = installed
        } else {
            AppSettings.setHooksEnabled(false, for: .codex)
            connectedCodex = false
        }

        if isDevinAvailable && devinEnabled {
            let status = IntegrationCoordinator.shared.installHooksIfNeededStatus(for: .devin)
            AppSettings.setHooksEnabled(status == .installed, for: .devin)
        } else {
            AppSettings.setHooksEnabled(false, for: .devin)
        }

        UserDefaults.standard.set(true, forKey: AppSettings.setupCompletedKey)
        didConnect = true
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
        let key = ProviderSessionKey(provider: .claude, rawSessionId: Self.testRawSessionId)
        NotchiStateMachine.shared.dismissSession(matchingStableId: key.stableId)
        SetupState.shared.isSetupShowing = false
    }

    private func runLiveTest() {
        guard !isRunningTest else { return }
        isRunningTest = true
        testCompleted = false

        let homePath = FileManager.default.homeDirectoryForCurrentUser.path
        let testKey = ProviderSessionKey(provider: .claude, rawSessionId: Self.testRawSessionId)

        testTask?.cancel()
        testTask = Task { @MainActor in
            NotchiStateMachine.shared.handleEvent(HookEvent(
                provider: .claude,
                rawSessionId: Self.testRawSessionId,
                transcriptPath: nil,
                cwd: homePath,
                event: .sessionStarted,
                status: "processing"
            ))
            testMood = .working

            try? await Task.sleep(for: .milliseconds(1500))
            guard !Task.isCancelled else { return }

            NotchiStateMachine.shared.handleEvent(HookEvent(
                provider: .claude,
                rawSessionId: Self.testRawSessionId,
                transcriptPath: nil,
                cwd: homePath,
                event: .preToolUse,
                status: "processing",
                tool: "Read",
                toolInput: ["file_path": AnyCodable("\(homePath)/README")]
            ))
            if let session = sessionStore.session(for: testKey) {
                testMood = PetMood(task: session.state.task, isProcessing: session.isProcessing)
            }

            try? await Task.sleep(for: .milliseconds(1500))
            guard !Task.isCancelled else { return }

            NotchiStateMachine.shared.handleEvent(HookEvent(
                provider: .claude,
                rawSessionId: Self.testRawSessionId,
                transcriptPath: nil,
                cwd: homePath,
                event: .stop,
                status: "waiting_for_input"
            ))
            if let session = sessionStore.session(for: testKey) {
                testMood = PetMood(task: session.state.task, isProcessing: session.isProcessing)
            } else {
                testMood = .idle
            }

            isRunningTest = false
            testCompleted = true
            NotchiStateMachine.shared.dismissSession(matchingStableId: testKey.stableId)
        }
    }
}
