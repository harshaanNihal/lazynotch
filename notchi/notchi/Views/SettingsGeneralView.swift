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
    @AppStorage(AppSettings.advanceToNextWaitingKey) private var advanceToNextWaiting = true
    @AppStorage(AppSettings.showKeysOnRequestCardsKey) private var showKeysOnRequestCards = true
    @AppStorage(AppSettings.doubleTapOpenEnabledKey) private var doubleTapOpen = false
    @AppStorage(AppSettings.doubleTapModifierKey) private var doubleTapModifier = DoubleTapModifier.control.rawValue
    @State private var accessibilityTrusted = ModifierDoubleTapService.isTrusted()

    var body: some View {
        VStack(alignment: .leading, spacing: SettingsLayout.sectionSpacing) {
            SettingsRowView(icon: "keyboard", title: "Toggle panel") {
                ShortcutRecorderView(
                    title: "Toggle panel",
                    shortcut: panelToggleShortcut,
                    onBeginRecording: beginPanelShortcutRecording,
                    onCancelRecording: endPanelShortcutRecording,
                    onReset: resetPanelToggleShortcut,
                    onShortcutChange: updatePanelToggleShortcut
                )
            }

            SettingsRowView(icon: "sparkles", title: "Rewrite") {
                ShortcutRecorderView(
                    title: "Rewrite",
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
                    title: "Next agent waiting",
                    shortcut: nextBlockedShortcut,
                    defaultShortcut: .defaultNextBlocked,
                    onBeginRecording: beginPanelShortcutRecording,
                    onCancelRecording: endPanelShortcutRecording,
                    onReset: { updateNextBlockedShortcut(.defaultNextBlocked) },
                    onShortcutChange: updateNextBlockedShortcut
                )
            }

            SettingsToggleRow(icon: "arrow.right.circle", title: "After answering, go to the next waiting agent", isOn: advanceToNextWaiting, action: { advanceToNextWaiting.toggle() })
            SettingsHintText("Only when ⌥⌘J opened the panel.")

            SettingsToggleRow(icon: "keyboard.badge.ellipsis", title: "Show keys on request cards", isOn: showKeysOnRequestCards, action: { showKeysOnRequestCards.toggle() })

            SettingsToggleRow(icon: "hand.tap", title: "Open with a double-tap", isOn: doubleTapOpen, action: toggleDoubleTap)
            if doubleTapOpen {
                SettingsHintText("Double-tap the key to open the next waiting agent, or just the panel. Needs Accessibility access.")
                SegmentedChoice(
                    options: DoubleTapModifier.allCases,
                    selection: Binding(
                        get: { DoubleTapModifier(rawValue: doubleTapModifier) ?? .control },
                        set: { doubleTapModifier = $0.rawValue }
                    ),
                    name: { $0.symbol },
                    title: "Open with a double-tap"
                )
                if accessibilityTrusted {
                    SettingsHintText("Accessibility is on.")
                } else {
                    Button(action: openAccessibilitySettings) {
                        Text("Needs Accessibility — Open System Settings")
                            .panelFont(size: 11, weight: .medium)
                            .foregroundColor(TerminalColors.primaryText)
                    }
                    .buttonStyle(.plain)
                }
            }

            ScreenPickerRow(screenSelector: ScreenSelector.shared)

            Color.clear.frame(height: SettingsLayout.sectionSpacing)

            SettingsToggleRow(icon: "cursorarrow.motionlines", title: "Expand on hover", isOn: expandOnHover, action: { expandOnHover.toggle() })

            Color.clear.frame(height: SettingsLayout.sectionSpacing)
            SectionDeckPreview()

            SettingsToggleRow(icon: "calendar", title: "Day section", isOn: showDay, action: { showDay.toggle() })

            SettingsToggleRow(icon: "photo.on.rectangle.angled", title: "Screens section", isOn: showClips, action: {
                showClips.toggle()
                SectionServices.clipsChanged()
            })

            SettingsToggleRow(icon: "text.redaction", title: "Rewrite section", isOn: showRewrite, action: {
                showRewrite.toggle()
                SectionServices.rewriteChanged()
            })

            if DispatchBackend.current != nil {
                SettingsToggleRow(icon: "paperplane", title: "Dispatch section", isOn: showDispatch, action: { showDispatch.toggle() })
            }

            SettingsToggleRow(icon: "eye", title: "Show agents without hooks", isOn: showHooklessAgents, action: {
                showHooklessAgents.toggle()
                SectionServices.hooklessChanged()
            })

            Color.clear.frame(height: SettingsLayout.sectionSpacing)

            SettingsToggleRow(icon: "power", title: "Launch at login", isOn: launchAtLogin, action: toggleLaunchAtLogin)

            SettingsToggleRow(icon: "cup.and.saucer", title: "Keep Mac awake while agents work", isOn: keepAwakeWhileAgentsWork, action: {
                keepAwakeWhileAgentsWork.toggle()
                SectionServices.keepAwakeChanged()
            })

            SleepRetirementSettingsView()

            KeyboardShortcutsList()
        }
        .onAppear {
            panelToggleShortcut = AppSettings.panelToggleShortcut
            askShortcut = AppSettings.askShortcut
            nextBlockedShortcut = AppSettings.nextBlockedShortcut
            accessibilityTrusted = ModifierDoubleTapService.isTrusted()
        }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            accessibilityTrusted = ModifierDoubleTapService.isTrusted()
            ModifierDoubleTapService.shared.refresh()
        }
    }

    private func toggleDoubleTap() {
        doubleTapOpen.toggle()
        if doubleTapOpen { accessibilityTrusted = ModifierDoubleTapService.isTrusted(prompt: true) }
        ModifierDoubleTapService.shared.refresh()
    }

    private func openAccessibilitySettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") {
            NSWorkspace.shared.open(url)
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
    @AppStorage(AppSettings.sleepRetirementKey) private var retirement = SleepRetirement.fiveHours

    var body: some View {
        VStack(alignment: .leading, spacing: SettingsLayout.pickerInset) {
            SettingsRowView(icon: "moon.zzz", title: "Retire sleeping sessions") {
                Text(retirement.displayName)
                    .panelFont(size: 11)
                    .foregroundColor(TerminalColors.secondaryText)
                    .lineLimit(1)
            }

            SegmentedChoice(
                options: SleepRetirement.allCases,
                selection: $retirement,
                name: { $0.shortName },
                title: "Retire sleeping sessions"
            )
        }
    }
}

/// A read-only reference for the fixed keys the panel responds to (see `NotchPanel`); the recorders above are the rebindable ones.
private struct KeyboardShortcutsList: View {
    private static let shortcuts: [(keys: String, action: LocalizedStringKey)] = [
        ("↑ ↓", "Move between agents"),
        ("⌘ ↩", "Approve a permission request"),
        ("⌘ ⌫", "Deny a permission request"),
        ("⇧ ⌘ ↩", "Approve every read-only request"),
        ("⌘ J", "Jump to the agent's terminal"),
        ("⌘ R", "Reply to the agent"),
        ("1–9", "Answer a question with option 1 to 9"),
        ("⌘ 1–9", "Load a clipboard entry in Rewrite"),
        ("⇧ ⌘ C", "Copy the latest Rewrite reply"),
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

private struct SettingsHintText: View {
    let text: LocalizedStringKey
    init(_ text: LocalizedStringKey) { self.text = text }

    var body: some View {
        Text(text)
            .panelFont(size: 10)
            .foregroundColor(TerminalColors.dimmedText)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.leading, 33)
    }
}
