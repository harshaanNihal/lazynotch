import SwiftUI

/// One agent or Claude account Setup found.
struct SetupChoice: Identifiable, Equatable {
    let id: String
    let provider: AgentProvider
    let name: String
    /// The config files Connect changes.
    let files: [String]
    /// The default Claude account, and every other agent found: always on the main view.
    var isPrimary = true
    var isExcluded = false
    var isOn: Bool
    /// Its hook is installed now.
    var isConnected = false
}

/// Before Connect: a short list with switches, and Customize behind it. Data in, actions out.
struct SetupChoiceScreen<Extras: View>: View {
    let choices: [SetupChoice]
    /// Extra accounts that have been on while the screen was open, so a row doesn't vanish as it is switched off.
    let pinned: Set<String>
    let isRerun: Bool
    @Binding var isCustomizing: Bool
    let previews: [String: SetupState.HookPreview]
    let expanded: Set<String>
    let showChanges: (String) -> Void
    let toggle: (String) -> Void
    let connect: () -> Void
    let leave: () -> Void
    @ViewBuilder let extras: Extras

    @Environment(\.panelScale) private var panelScale

    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 8 * panelScale) {
                    SetupHeading(title: String(localized: "Watch your agents from the notch"), line: line)
                    if isCustomizing {
                        customize
                    } else {
                        main
                    }
                }
                .frame(maxWidth: .infinity, alignment: .topLeading)
                .padding(.horizontal, 14 * panelScale)
                .padding(.vertical, 10 * panelScale)
            }
            .scrollIndicators(.automatic)
            // Connect stays in view: a quiet footer, no rule or well.
            footer
                .padding(.horizontal, 14 * panelScale)
                .padding(.vertical, 8 * panelScale)
        }
    }

    private var line: String {
        choices.isEmpty
            ? String(localized: "No supported agent CLIs detected yet. You can connect them later in Settings.")
            : String(localized: "Each one gets a small hook, written to the files below its name.")
    }

    @ViewBuilder
    private var main: some View {
        ForEach(SetupView.mainChoices(choices, pinned: pinned)) { row($0, withChanges: false) }
        if let note = SetupView.hiddenNote(choices, pinned: pinned) {
            Text(note)
                .panelFont(size: 11)
                .foregroundColor(TerminalColors.secondaryText)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    @ViewBuilder
    private var customize: some View {
        if !choices.isEmpty {
            SettingsKicker("Agents")
            ForEach(choices) { row($0, withChanges: true) }
        }
        extras
    }

    private func row(_ choice: SetupChoice, withChanges: Bool) -> some View {
        let isExpanded = expanded.contains(choice.id)
        return VStack(alignment: .leading, spacing: 4 * panelScale) {
            HStack(spacing: 10 * panelScale) {
                GlowPet(mood: .asleep, size: 14 * panelScale, glowSpread: 0.25, label: choice.provider.displayName, mascotSlot: MascotSlot(choice.provider))
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2 * panelScale) {
                    Text(verbatim: choice.name)
                        .panelFont(size: 12, weight: .semibold)
                        .foregroundColor(choice.isExcluded ? TerminalColors.secondaryText : TerminalColors.primaryText)
                    ForEach(choice.files, id: \.self) { file in
                        Text(verbatim: file)
                            .panelMachineText()
                            .lineLimit(1)
                            .truncationMode(.middle)
                    }
                    if withChanges, !choice.isExcluded {
                        PanelTextAction(
                            title: "Show changes",
                            icon: isExpanded ? "chevron.down" : "chevron.right",
                            role: .quiet,
                            size: .tiny,
                            accessibilityLabel: String(localized: "Show changes for \(choice.name)")
                        ) { showChanges(choice.id) }
                    }
                }
                Spacer(minLength: 0)
                if choice.isExcluded {
                    Text("Never touch")
                        .panelFont(size: 10, weight: .medium)
                        .foregroundColor(TerminalColors.dimmedText)
                } else {
                    Button { toggle(choice.id) } label: {
                        ToggleSwitch(isOn: choice.isOn)
                            .frame(minHeight: 24 * panelScale)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(PressableButtonStyle())
                    .accessibilityLabel("Connect \(choice.name)")
                    .accessibilityValue(choice.isOn ? String(localized: "On") : String(localized: "Off"))
                    .accessibilityAddTraits(.isToggle)
                }
            }

            if withChanges, isExpanded, let preview = previews[choice.id] {
                VStack(alignment: .leading, spacing: 4 * panelScale) {
                    ForEach(preview.files, id: \.self) { file in
                        Text(verbatim: file)
                            .panelMachineText()
                            .lineLimit(1)
                            .truncationMode(.middle)
                    }
                    ScrollView([.horizontal, .vertical]) {
                        Text(verbatim: preview.fragment)
                            .panelMachineText()
                            .textSelection(.enabled)
                    }
                    .frame(maxHeight: 110 * panelScale)
                }
            }
        }
        .padding(.vertical, 6 * panelScale)
    }

    private var footer: some View {
        VStack(alignment: .leading, spacing: 4 * panelScale) {
            if let note = SetupView.removalNote(choices, isRerun: isRerun) {
                Text(note)
                    .panelFont(size: 11)
                    .foregroundColor(TerminalColors.secondaryText)
                    .fixedSize(horizontal: false, vertical: true)
            }
            HStack(spacing: 14 * panelScale) {
                if choices.isEmpty {
                    // Nothing to connect: Connect would only report a false "Done".
                    PanelTextAction(title: "Continue", role: .alive, accessibilityLabel: String(localized: "Continue without connecting"), action: leave)
                        .keyboardShortcut(.defaultAction)
                } else {
                    PanelTextAction(title: "Connect", role: .alive, accessibilityLabel: String(localized: "Connect selected agents"), action: connect)
                        .disabled(SetupView.blockedReason(choices) != nil)
                        .keyboardShortcut(.defaultAction)
                }
                PanelTextAction(title: isCustomizing ? "Back" : "Customize", role: .quiet) { isCustomizing.toggle() }
                Spacer()
                if SetupView.showsSecondaryAction(hasAnyAgent: !choices.isEmpty) {
                    PanelTextAction(
                        title: isRerun ? "Close" : "Not now",
                        role: .quiet,
                        accessibilityLabel: isRerun ? String(localized: "Close setup") : String(localized: "Skip setup for now"),
                        action: leave
                    )
                }
            }
            if !choices.isEmpty, let reason = SetupView.blockedReason(choices) {
                Text(reason)
                    .panelFont(size: 10)
                    .foregroundColor(TerminalColors.secondaryText)
            }
            // "Not now" turns every hook off and Setup does not return, so say where it lives.
            Text("Connect agents later in Settings › Providers.")
                .panelFont(size: 10)
                .foregroundColor(TerminalColors.dimmedText)
        }
    }
}

/// After Connect: the creatures, what is left to do, then Done. Data in, actions out.
struct SetupConnectedScreen: View {
    let connected: [AgentProvider]
    let awake: Set<AgentProvider>
    /// Codex is connected: its steps come first.
    let showsCodex: Bool
    let codex: CodexHookSetup?
    let isCheckingCodex: Bool
    let hasCodexSession: Bool
    let isRunningTest: Bool
    let testOutcome: SetupHookTest.Outcome?
    let pythonMissing: Bool
    let showsShortcutHint: Bool
    let recheckCodex: () -> Void
    let sendTest: () -> Void
    let done: () -> Void
    let checkSetup: () -> Void

    @Environment(\.panelScale) private var panelScale

    private var testable: Bool { SetupHookTest.provider(toTest: connected) != nil }
    private var testCompleted: Bool {
        if case .received = testOutcome { return true }
        return false
    }
    private var waitsForCodex: Bool {
        SetupView.waitsForCodex(connected: showsCodex, readiness: codex?.readiness, heard: awake.contains(.codex))
    }
    private var isDoneMain: Bool {
        SetupView.isDoneMain(connected: connected, awake: awake, waitsForCodex: waitsForCodex, testCompleted: testCompleted)
    }

    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 12 * panelScale) {
                    SetupHeading(title: title, line: line)
                    if !connected.isEmpty { flock }
                    if showsCodex { codexStep }
                    testStep
                    hints
                }
                .frame(maxWidth: .infinity, alignment: .topLeading)
                .padding(.horizontal, 14 * panelScale)
                .padding(.vertical, 10 * panelScale)
            }
            .scrollIndicators(.automatic)

            HStack(spacing: 14 * panelScale) {
                PanelTextAction(title: "Done", role: isDoneMain ? .alive : .quiet, action: done)
                    .keyboardShortcut(isDoneMain ? KeyboardShortcut.defaultAction : nil)
                Spacer()
                PanelTextAction(title: "Check my setup", role: .quiet, action: checkSetup)
            }
            .padding(.horizontal, 14 * panelScale)
            .padding(.vertical, 8 * panelScale)
        }
    }

    private var title: String {
        if connected.isEmpty { return String(localized: "Nothing is connected") }
        guard let first = connected.first(where: awake.contains) else { return String(localized: "Hooks added") }
        return String(localized: "\(first == .claude ? String(localized: "Claude Code") : first.displayName) is connected")
    }

    private var line: String {
        SetupView.connectedLine(
            connected: connected, pythonMissing: pythonMissing, waitsForCodex: waitsForCodex,
            isDoneMain: isDoneMain, isRunningTest: isRunningTest, testOutcome: testOutcome
        )
    }

    /// One creature per connected agent: asleep until that agent's first real hook event lands.
    private var flock: some View {
        HStack(spacing: 12 * panelScale) {
            ForEach(connected, id: \.self) { provider in
                let isAwake = awake.contains(provider)
                HStack(spacing: 6 * panelScale) {
                    GlowPet(mood: isAwake ? .working : .asleep, size: 12 * panelScale, label: provider.displayName, mascotSlot: MascotSlot(provider))
                    Text(verbatim: provider.displayName)
                        .panelFont(size: 10, weight: .medium)
                        .foregroundColor(isAwake ? TerminalColors.primaryText : TerminalColors.secondaryText)
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text(verbatim: provider.displayName))
                .accessibilityValue(isAwake ? String(localized: "Event received") : String(localized: "Waiting for its first event"))
            }
            Spacer(minLength: 0)
        }
    }

    private var codexStep: some View {
        VStack(alignment: .leading, spacing: 6 * panelScale) {
            SettingsKicker("Approve Codex hooks")
            // The same view and check as Settings; its own inset is dropped to line up here.
            CodexHookSetupView(setup: codex, isChecking: isCheckingCodex, hasSession: hasCodexSession, recheck: recheckCodex)
                .padding(.horizontal, -SettingsLayout.pickerOptionHorizontalPadding)
        }
    }

    @ViewBuilder
    private var testStep: some View {
        if testable {
            VStack(alignment: .leading, spacing: 6 * panelScale) {
                SettingsKicker("Check the connection")
                if pythonMissing {
                    status(String(localized: "Run xcode-select --install in Terminal to install the Command Line Tools, then choose Send again."), TerminalColors.red)
                } else if isRunningTest {
                    status(String(localized: "Waiting for the event…"), TerminalColors.secondaryText)
                } else if let testOutcome {
                    status(SetupHookTest.message(for: testOutcome), testCompleted ? NightPalette.glowInk : TerminalColors.red)
                }
                if !testCompleted && !isRunningTest {
                    PanelTextAction(title: "Send again", role: .quiet, action: sendTest)
                }
            }
        } else if showsCodex {
            status(SetupHookTest.message(for: .codexOnly), TerminalColors.secondaryText)
        }
    }

    private var hints: some View {
        VStack(alignment: .leading, spacing: 4 * panelScale) {
            Text("Click the notch any time, or open lazyNotch again from Spotlight.")
            if showsShortcutHint { Text("No keyboard shortcut is set. You can set one in Settings › General.") }
        }
        .panelFont(size: 10)
        .foregroundColor(TerminalColors.dimmedText)
        .fixedSize(horizontal: false, vertical: true)
    }

    private func status(_ text: String, _ color: Color) -> some View {
        Text(verbatim: text)
            .panelFont(size: 11)
            .foregroundColor(color)
            .fixedSize(horizontal: false, vertical: true)
    }
}

/// Headline and one line, shared by both halves of Setup.
private struct SetupHeading: View {
    let title: String
    let line: String
    @Environment(\.panelScale) private var panelScale

    var body: some View {
        VStack(alignment: .leading, spacing: 6 * panelScale) {
            PanelHeadline(title)
            Text(verbatim: line)
                .panelFont(size: 12)
                .foregroundColor(TerminalColors.secondaryText)
        }
        .fixedSize(horizontal: false, vertical: true)
    }
}
