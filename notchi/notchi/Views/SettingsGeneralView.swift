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

    var body: some View {
        VStack(alignment: .leading, spacing: SettingsLayout.sectionSpacing) {
            SoundPickerView()

            SettingsRowView(icon: "keyboard", title: "Toggle Panel") {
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

            Button(action: { expandOnHover.toggle() }) {
                SettingsRowView(icon: "cursorarrow.motionlines", title: "Expand on Hover") {
                    ToggleSwitch(isOn: expandOnHover)
                }
            }
            .buttonStyle(.plain)

            Color.clear.frame(height: SettingsLayout.sectionSpacing)

            Button(action: { showDay.toggle() }) {
                SettingsRowView(icon: "calendar", title: "Day section") {
                    ToggleSwitch(isOn: showDay)
                }
            }
            .buttonStyle(.plain)

            Button(action: {
                showClips.toggle()
                if showClips { ClipStore.shared.start() } else { ClipStore.shared.stop() }
            }) {
                SettingsRowView(icon: "photo.on.rectangle.angled", title: "Clips section") {
                    ToggleSwitch(isOn: showClips)
                }
            }
            .buttonStyle(.plain)
            .accessibilityLabel(String(localized: "Clips section"))
            .accessibilityValue(showClips ? String(localized: "on") : String(localized: "off"))

            Button(action: {
                showRewrite.toggle()
                if showRewrite { ClipboardHistory.shared.start() } else { ClipboardHistory.shared.stop() }
            }) {
                SettingsRowView(icon: "text.redaction", title: "Rewrite section") {
                    ToggleSwitch(isOn: showRewrite)
                }
            }
            .buttonStyle(.plain)

            if HerdrService.isAvailable || TmuxService.shared.isAvailable {
                Button(action: { showDispatch.toggle() }) {
                    SettingsRowView(icon: "paperplane", title: "Dispatch section") {
                        ToggleSwitch(isOn: showDispatch)
                    }
                }
                .buttonStyle(.plain)
            }

            Button(action: {
                showHooklessAgents.toggle()
                if showHooklessAgents {
                    ProcessDiscoveryService.shared.start()
                } else {
                    ProcessDiscoveryService.shared.stop()
                }
            }) {
                SettingsRowView(icon: "eye", title: "Show agents without hooks") {
                    ToggleSwitch(isOn: showHooklessAgents)
                }
            }
            .buttonStyle(.plain)
            .accessibilityLabel(String(localized: "Show agents without hooks"))
            .accessibilityValue(showHooklessAgents ? String(localized: "on") : String(localized: "off"))

            Color.clear.frame(height: SettingsLayout.sectionSpacing)

            Button(action: toggleLaunchAtLogin) {
                SettingsRowView(icon: "power", title: "Launch at Login") {
                    ToggleSwitch(isOn: launchAtLogin)
                }
            }
            .buttonStyle(.plain)

            Button(action: {
                keepAwakeWhileAgentsWork.toggle()
                if keepAwakeWhileAgentsWork {
                    KeepAwake.shared.start()
                } else {
                    KeepAwake.shared.stop()
                }
            }) {
                SettingsRowView(icon: "cup.and.saucer", title: "Keep Mac awake while agents work") {
                    ToggleSwitch(isOn: keepAwakeWhileAgentsWork)
                }
            }
            .buttonStyle(.plain)
            .accessibilityLabel(String(localized: "Keep Mac awake while agents work"))
            .accessibilityValue(keepAwakeWhileAgentsWork ? String(localized: "on") : String(localized: "off"))

            SleepRetirementSettingsView()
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
