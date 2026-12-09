import ServiceManagement
import SwiftUI
import os.log

private let logger = Logger(subsystem: "com.ruban.notchi", category: "SettingsGeneralView")

struct SettingsGeneralView: View {
    @State private var panelToggleShortcut = AppSettings.panelToggleShortcut
    @State private var askShortcut = AppSettings.askShortcut
    @State private var nextBlockedShortcut = AppSettings.nextBlockedShortcut
    @State private var launchAtLogin = SMAppService.mainApp.status == .enabled
    @AppStorage(AppSettings.expandOnHoverKey) private var expandOnHover = false
    @AppStorage(AppSettings.showDaySectionKey) private var showDay = true
    @AppStorage(AppSettings.showClipsSectionKey) private var showClips = false
    @AppStorage(AppSettings.showRewriteSectionKey) private var showRewrite = true
    @AppStorage(AppSettings.showDispatchSectionKey) private var showDispatch = true
    @AppStorage(AppSettings.showHooklessAgentsKey) private var showHooklessAgents = true
    @AppStorage(AppSettings.keepAwakeWhileAgentsWorkKey) private var keepAwakeWhileAgentsWork = false
    @AppStorage(AppSettings.holdSoundsDuringFocusKey) private var holdSoundsDuringFocus = true

    var body: some View {
        VStack(alignment: .leading, spacing: SettingsLayout.sectionSpacing) {
            SoundPickerView()

            SettingsRowView(icon: "keyboard", title: "Toggle panel") {
                ShortcutRecorderView(
                    shortcut: panelToggleShortcut,
                    onBeginRecording: beginPanelShortcutRecording,
                    onCancelRecording: endPanelShortcutRecording,
                    onReset: resetPanelToggleShortcut,
                    onShortcutChange: updatePanelToggleShortcut
                )
            }

            SettingsRowView(icon: "sparkles", title: "Rewrite") {
                ShortcutRecorderView(
                    shortcut: askShortcut,
                    defaultShortcut: .defaultAsk,
                    onBeginRecording: beginPanelShortcutRecording,
                    onCancelRecording: endPanelShortcutRecording,
                    onReset: { updateAskShortcut(.defaultAsk) },
                    onShortcutChange: updateAskShortcut
                )
            }

            SettingsRowView(icon: "bell.badge", title: "Next agent waiting") {
                ShortcutRecorderView(
                    shortcut: nextBlockedShortcut,
                    defaultShortcut: .defaultNextBlocked,
                    onBeginRecording: beginPanelShortcutRecording,
                    onCancelRecording: endPanelShortcutRecording,
                    onReset: { updateNextBlockedShortcut(.defaultNextBlocked) },
                    onShortcutChange: updateNextBlockedShortcut
                )
            }

            ScreenPickerRow(screenSelector: ScreenSelector.shared)

            Color.clear.frame(height: SettingsLayout.sectionSpacing)

            SettingsToggleRow(icon: "cursorarrow.motionlines", title: "Expand on hover", isOn: expandOnHover, action: { expandOnHover.toggle() })

            Color.clear.frame(height: SettingsLayout.sectionSpacing)

            SettingsToggleRow(icon: "calendar", title: "Day section", isOn: showDay, action: { showDay.toggle() })

            SettingsToggleRow(icon: "photo.on.rectangle.angled", title: "Clips section", isOn: showClips, action: {
                showClips.toggle()
                if showClips { ClipStore.shared.start() } else { ClipStore.shared.stop() }
            })

            SettingsToggleRow(icon: "text.redaction", title: "Rewrite section", isOn: showRewrite, action: {
                showRewrite.toggle()
                if showRewrite { ClipboardHistory.shared.start() } else { ClipboardHistory.shared.stop() }
            })

            if HerdrService.isAvailable || TmuxService.shared.isAvailable {
                SettingsToggleRow(icon: "paperplane", title: "Dispatch section", isOn: showDispatch, action: { showDispatch.toggle() })
            }

            SettingsToggleRow(icon: "eye", title: "Show agents without hooks", isOn: showHooklessAgents, action: {
                showHooklessAgents.toggle()
                if showHooklessAgents {
                    ProcessDiscoveryService.shared.start()
                } else {
                    ProcessDiscoveryService.shared.stop()
                }
            })

            Color.clear.frame(height: SettingsLayout.sectionSpacing)

            SettingsToggleRow(icon: "moon", title: "Hold finished-agent sounds during Focus", isOn: holdSoundsDuringFocus, action: { holdSoundsDuringFocus.toggle() })

            SettingsToggleRow(icon: "power", title: "Launch at Login", isOn: launchAtLogin, action: toggleLaunchAtLogin)

            SettingsToggleRow(icon: "cup.and.saucer", title: "Keep Mac awake while agents work", isOn: keepAwakeWhileAgentsWork, action: {
                keepAwakeWhileAgentsWork.toggle()
                if keepAwakeWhileAgentsWork {
                    KeepAwake.shared.start()
                } else {
                    KeepAwake.shared.stop()
                }
            })

            SleepRetirementSettingsView()

            KeyboardShortcutsList()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .onAppear {
            panelToggleShortcut = AppSettings.panelToggleShortcut
            askShortcut = AppSettings.askShortcut
            nextBlockedShortcut = AppSettings.nextBlockedShortcut
        }
    }

    private func toggleLaunchAtLogin() {
        do {
            if launchAtLogin {
                try SMAppService.mainApp.unregister()
            } else {
                try SMAppService.mainApp.register()
            }
            launchAtLogin = SMAppService.mainApp.status == .enabled
        } catch {
            logger.error("Failed to toggle launch at login: \(error.localizedDescription, privacy: .public)")
        }
    }

    private func beginPanelShortcutRecording() {
        GlobalShortcutService.shared.suspendShortcut()
    }

    private func endPanelShortcutRecording() {
        GlobalShortcutService.shared.reloadShortcut()
    }

    private func updatePanelToggleShortcut(_ shortcut: GlobalShortcut) {
        panelToggleShortcut = shortcut
        AppSettings.panelToggleShortcut = shortcut
        GlobalShortcutService.shared.reloadShortcut()
    }

    private func resetPanelToggleShortcut() {
        updatePanelToggleShortcut(.defaultTogglePanel)
    }

    private func updateAskShortcut(_ shortcut: GlobalShortcut) {
        askShortcut = shortcut
        AppSettings.askShortcut = shortcut
        GlobalShortcutService.shared.reloadShortcut()
    }

    private func updateNextBlockedShortcut(_ shortcut: GlobalShortcut) {
        nextBlockedShortcut = shortcut
        AppSettings.nextBlockedShortcut = shortcut
        GlobalShortcutService.shared.reloadShortcut()
    }
}

private struct SleepRetirementSettingsView: View {
    @AppStorage(AppSettings.sleepRetirementKey) private var retirementRaw = SleepRetirement.fiveHours.rawValue

    private static let chipSpacing: CGFloat = 6
    private static let chipCornerRadius: CGFloat = 6
    private static let chipMinimumTextScale: CGFloat = 0.7

    private var retirement: SleepRetirement { AppSettings.sleepRetirement(fromRaw: retirementRaw) }

    var body: some View {
        VStack(alignment: .leading, spacing: SettingsLayout.pickerInset) {
            SettingsRowView(icon: "moon.zzz", title: "Retire Sleeping Sessions") {
                Text(retirement.displayName)
                    .panelFont(size: 11)
                    .foregroundColor(TerminalColors.secondaryText)
                    .lineLimit(1)
            }

            HStack(spacing: Self.chipSpacing) {
                ForEach(SleepRetirement.allCases) { option in
                    chip(option)
                }
            }
        }
    }

    private func chip(_ option: SleepRetirement) -> some View {
        let isSelected = retirement == option
        return Button(action: { AppSettings.sleepRetirement = option }) {
            Text(option.shortName)
                .panelFont(size: 11, weight: .medium)
                .foregroundColor(isSelected ? TerminalColors.primaryText : TerminalColors.secondaryText)
                .lineLimit(1)
                .minimumScaleFactor(Self.chipMinimumTextScale)
                .padding(.vertical, SettingsLayout.pickerOptionVerticalPadding)
                .frame(maxWidth: .infinity)
                .background(TerminalColors.subtleBackground)
                .clipShape(RoundedRectangle(cornerRadius: Self.chipCornerRadius))
                .overlay {
                    RoundedRectangle(cornerRadius: Self.chipCornerRadius)
                        .stroke(isSelected ? NightPalette.glow : .clear, lineWidth: 1)
                }
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help(option.displayName)
        .accessibilityLabel(option.displayName)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

/// A read-only reference for the fixed keys the panel responds to (see `NotchPanel`); the recorders above are the rebindable ones.
private struct KeyboardShortcutsList: View {
    private static let shortcuts: [(keys: String, action: LocalizedStringKey)] = [
        ("↑ ↓", "Move between agents"),
        ("⌘ ↩", "Approve a permission request"),
        ("⌘ ⌫", "Deny a permission request"),
        ("⌘ J", "Jump to the agent's terminal"),
        ("⌘ R", "Reply to the agent"),
        ("1–9", "Answer a question with option 1 to 9"),
        ("⌘ 1–9", "Load a clipboard entry in Rewrite"),
        ("⌘ ↩", "In Notes, turn the current line into a task"),
        ("esc", "Close the panel"),
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Keyboard shortcuts")
                .panelFont(size: 12, weight: .semibold)
                .foregroundColor(TerminalColors.primaryText)
                .accessibilityAddTraits(.isHeader)

            Grid(alignment: .leading, horizontalSpacing: 10, verticalSpacing: 6) {
                ForEach(Array(Self.shortcuts.enumerated()), id: \.offset) { _, shortcut in
                    GridRow {
                        Text(verbatim: shortcut.keys)
                            .panelFont(size: 10, weight: .medium)
                            .foregroundColor(TerminalColors.secondaryText)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(RoundedRectangle(cornerRadius: 4).fill(TerminalColors.hoverBackground))
                            .gridColumnAlignment(.leading)
                        Text(shortcut.action)
                            .panelFont(size: 11)
                            .foregroundColor(TerminalColors.secondaryText)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
        }
        .padding(.vertical, SettingsLayout.rowVerticalPadding)
    }
}
