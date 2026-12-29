import ServiceManagement
import SwiftUI
import os.log

private let logger = Logger(subsystem: "com.lazynotch.app", category: "SettingsGeneralView")

struct SettingsGeneralView: View {
    @Environment(\.panelScale) private var panelScale
    @State private var panelToggleShortcut = AppSettings.panelToggleShortcut
    @State private var askShortcut = AppSettings.askShortcut
    @State private var nextBlockedShortcut = AppSettings.nextBlockedShortcut
    @State private var launchAtLogin = SMAppService.mainApp.status == .enabled
    @AppStorage(AppSettings.expandOnHoverKey) private var expandOnHover = false
    @AppStorage(AppSettings.showHooklessAgentsKey) private var showHooklessAgents = true
    @AppStorage(AppSettings.keepAwakeWhileAgentsWorkKey) private var keepAwakeWhileAgentsWork = false
    @AppStorage(AppSettings.advanceToNextWaitingKey) private var advanceToNextWaiting = true
    @AppStorage(AppSettings.showKeysOnRequestCardsKey) private var showKeysOnRequestCards = true
    @AppStorage(AppSettings.isHapticFeedbackEnabledKey) private var isHapticFeedbackEnabled = true
    @AppStorage(AppSettings.showMenuBarItemKey) private var showMenuBarItem = false
    @AppStorage(VersionCheck.enabledKey) private var tellAboutNewVersions = false
    @AppStorage(AppSettings.doubleTapOpenEnabledKey) private var doubleTapOpen = false
    @AppStorage(AppSettings.keyboardFocusKey) private var keyboardFocus = KeyboardFocusMode.whenIOpenIt.rawValue
    @AppStorage(AppSettings.doubleTapModifierKey) private var doubleTapModifier = DoubleTapModifier.control.rawValue
    @State private var accessibilityTrusted = false
    @State private var shortcutConflict: LocalizedStringKey?
    @State private var launchAtLoginError: String?

    var body: some View {
        VStack(alignment: .leading, spacing: SettingsLayout.sectionSpacing) {
            SettingsKicker("Keyboard shortcuts")

            SettingsRowView(icon: "keyboard", title: "Toggle panel") {
                ShortcutRecorderView(
                    title: "Toggle panel",
                    shortcut: panelToggleShortcut,
                    onBeginRecording: beginPanelShortcutRecording,
                    onCancelRecording: endPanelShortcutRecording,
                    onClear: clearPanelToggleShortcut,
                    onShortcutChange: updatePanelToggleShortcut
                )
            }

            SettingsRowView(icon: "bell.badge", title: "Next agent waiting") {
                ShortcutRecorderView(
                    title: "Next agent waiting",
                    shortcut: nextBlockedShortcut,
                    onBeginRecording: beginPanelShortcutRecording,
                    onCancelRecording: endPanelShortcutRecording,
                    onClear: clearNextBlockedShortcut,
                    onShortcutChange: updateNextBlockedShortcut
                )
            }

            if let shortcutConflict { SettingsHint(shortcutConflict) }

            SettingsKicker("Panel")

            SettingsToggleRow(icon: "arrow.right.circle", title: "After answering, go to the next waiting agent", hint: "Only when Next agent waiting opened the panel.", isOn: advanceToNextWaiting, action: { advanceToNextWaiting.toggle() })

            SettingsToggleRow(icon: "keyboard.badge.ellipsis", title: "Show key hints on permission requests", isOn: showKeysOnRequestCards, action: { showKeysOnRequestCards.toggle() })

            SettingsToggleRow(icon: "waveform.path", title: "Haptic feedback", hint: "A light tap on the trackpad when you toggle, select or press things in the panel.", isOn: isHapticFeedbackEnabled, action: { isHapticFeedbackEnabled.toggle() })

            SettingsToggleRow(icon: "hand.tap", title: "Open with a double-tap", hint: "Double-tap a modifier key to open the next waiting agent, or the panel. Needs Accessibility access.", isOn: doubleTapOpen, action: toggleDoubleTap)
            if doubleTapOpen {
                SegmentedChoice(
                    options: DoubleTapModifier.allCases,
                    selection: Binding(
                        get: { DoubleTapModifier(rawValue: doubleTapModifier) ?? .control },
                        set: { doubleTapModifier = $0.rawValue }
                    ),
                    name: { $0.symbol },
                    title: "Open with a double-tap"
                )
                .padding(.leading, SettingsRowView<EmptyView>.titleInset(panelScale: panelScale))
                if accessibilityTrusted {
                    SettingsHint("Accessibility is on.")
                } else {
                    PanelTextAction(title: "Needs Accessibility — Open System Settings", icon: "lock.open", action: openAccessibilitySettings)
                        .padding(.leading, SettingsRowView<EmptyView>.titleInset(panelScale: panelScale))
                }
            }

            SettingsChoiceRow(
                title: "Keyboard focus when the panel opens",
                icon: "keyboard.badge.eye",
                selection: Binding(
                    get: { KeyboardFocusMode(rawValue: keyboardFocus) ?? .whenIOpenIt },
                    set: { keyboardFocus = $0.rawValue }
                ),
                options: KeyboardFocusMode.allCases,
                name: { $0.label },
                hint: keyboardFocusHint
            )

            ScreenPickerRow(screenSelector: ScreenSelector.shared)

            SettingsToggleRow(icon: "cursorarrow.motionlines", title: "Expand on hover", isOn: expandOnHover, action: { expandOnHover.toggle() })

            SettingsToggleRow(icon: "eye", title: "Show agents without hooks", hint: "Lists agents lazyNotch finds running that it is not connected to.", isOn: showHooklessAgents, action: {
                showHooklessAgents.toggle()
                SectionServices.hooklessChanged()
            })

            SettingsKicker("System")

            SettingsToggleRow(icon: "power", title: "Launch at login", isOn: launchAtLogin, action: toggleLaunchAtLogin)
            if let launchAtLoginError { SettingsHint(LocalizedStringKey(launchAtLoginError)) }

            SettingsToggleRow(icon: "menubar.rectangle", title: "Show in the menu bar", isOn: showMenuBarItem, action: {
                showMenuBarItem.toggle()
                MenuBarController.shared.sync()
            })

            SettingsToggleRow(icon: "cup.and.saucer", title: "Keep Mac awake while agents work", isOn: keepAwakeWhileAgentsWork, action: {
                keepAwakeWhileAgentsWork.toggle()
                SectionServices.keepAwakeChanged()
            })

            SettingsToggleRow(icon: "arrow.down.circle", title: "Tell me about new versions", hint: "Asks GitHub once a day for the latest release. Nothing is downloaded or installed.", isOn: tellAboutNewVersions, action: {
                tellAboutNewVersions.toggle()
                VersionCheck.shared.sync()
            })
            if let version = VersionCheck.shared.newerVersion { NewVersionLine(version: version) }

            CommandLineToolRow()

            SleepRetirementSettingsView()

            KeyboardShortcutsList()
        }
        .onAppear {
            panelToggleShortcut = AppSettings.panelToggleShortcut
            askShortcut = AppSettings.askShortcut
            nextBlockedShortcut = AppSettings.nextBlockedShortcut
            accessibilityTrusted = ModifierDoubleTapService.isTrusted()
        }
        .task {
            launchAtLogin = SMAppService.mainApp.status == .enabled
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
            launchAtLoginError = nil
        } catch {
            logger.error("Failed to toggle launch at login: \(error.localizedDescription, privacy: .public)")
            launchAtLoginError = error.localizedDescription
        }
    }

    private var keyboardFocusHint: LocalizedStringKey? {
        switch KeyboardFocusMode(rawValue: keyboardFocus) ?? .whenIOpenIt {
        case .whenIOpenIt: "Typing stays in the app you're using until you open the panel yourself."
        case .never: "The panel never takes your typing on its own. Click a text field to type."
        case .always: "Takes your typing whenever the panel opens, even on hover."
        }
    }

    private func beginPanelShortcutRecording() {
        GlobalShortcutService.shared.suspendShortcut()
    }

    private func endPanelShortcutRecording() {
        GlobalShortcutService.shared.reloadShortcut()
    }

    /// Refuses a shortcut another recorder already uses, since the second registration would silently never fire.
    private func conflicts(_ shortcut: GlobalShortcut, with others: [GlobalShortcut?]) -> Bool {
        guard others.contains(shortcut) else { shortcutConflict = nil; return false }
        NSSound.beep()
        GlobalShortcutService.shared.reloadShortcut()
        shortcutConflict = "That shortcut is already used by another action."
        return true
    }

    private func updatePanelToggleShortcut(_ shortcut: GlobalShortcut) {
        guard !conflicts(shortcut, with: [askShortcut, nextBlockedShortcut]) else { return }
        panelToggleShortcut = shortcut
        AppSettings.panelToggleShortcut = shortcut
        GlobalShortcutService.shared.reloadShortcut()
    }

    private func clearPanelToggleShortcut() {
        panelToggleShortcut = nil
        AppSettings.panelToggleShortcut = nil
        shortcutConflict = nil
        GlobalShortcutService.shared.reloadShortcut()
    }

    private func clearNextBlockedShortcut() {
        nextBlockedShortcut = nil
        AppSettings.nextBlockedShortcut = nil
        shortcutConflict = nil
        GlobalShortcutService.shared.reloadShortcut()
    }

    private func updateNextBlockedShortcut(_ shortcut: GlobalShortcut) {
        guard !conflicts(shortcut, with: [panelToggleShortcut, askShortcut]) else { return }
        nextBlockedShortcut = shortcut
        AppSettings.nextBlockedShortcut = shortcut
        GlobalShortcutService.shared.reloadShortcut()
    }
}

/// The quiet line under the switch when a newer release exists. It only copies the command.
struct NewVersionLine: View {
    let version: String
    @State private var copied = false
    @Environment(\.panelScale) private var panelScale

    var body: some View {
        VStack(alignment: .leading, spacing: 4 * panelScale) {
            Text("Version \(version) is available.")
                .panelFont(size: 11, tabular: true)
                .foregroundColor(TerminalColors.secondaryText)
            PanelTextAction(title: copied ? "Copied" : "Copy update command", role: .alive, size: .small) {
                NSPasteboard.general.clearContents()
                NSPasteboard.general.setString(VersionCheck.updateCommand, forType: .string)
                copied = true
                AccessibilityNotification.Announcement(String(localized: "Copied")).post()
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { copied = false }
            }
        }
        .padding(.leading, SettingsRowView<EmptyView>.titleInset(panelScale: panelScale))
    }
}

private struct SleepRetirementSettingsView: View {
    @AppStorage(AppSettings.sleepRetirementKey) private var retirement = SleepRetirement.fiveHours

    var body: some View {
        SettingsChoiceRow("Retire sleeping sessions", icon: "moon.zzz", $retirement, name: \.shortName, hint: "Removes a sleeping agent from the flock after this long.")
    }
}

/// A read-only reference for the fixed keys the panel responds to (see `NotchPanel`); the recorders above are the rebindable ones.
private struct KeyboardShortcutsList: View {
    @State private var isExpanded = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private static let shortcuts: [(keys: String, action: LocalizedStringKey)] = [
        ("↑ ↓", "Move between agents"),
        ("⌘↩", "Approve a permission request"),
        ("⌘⌫", "Deny a permission request"),
        ("⇧⌘↩", "Approve every read-only request"),
        ("⌘J", "Jump to the agent's terminal"),
        ("⌘R", "Reply to the agent"),
        ("1–9", "Answer a question with option 1 to 9"),
        ("⌘ 1–9", "Load a clipboard entry in Rewrite"),
        ("⌘ 1–3", "Switch between Day sections"),
        ("⌃ 1–5", "Jump to Fleet, Day, Music, Screens or Rewrite"),
        ("← →", "Move along the page tabs while they have focus"),
        ("⇧⌘C", "Copy the latest Rewrite reply"),
        ("⌘↩", "In Notes, turn the current line into a task"),
        ("space", "Play or pause on Music; start or pause on Focus"),
        ("⌘[", "Go back one screen"),
        ("⌘,", "Open Settings"),
        ("⌘W", "Close the panel"),
        ("↩", "Open Fleet from the compact player"),
        ("esc", "Go back a level in Settings or usage, otherwise close the panel"),
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            SettingsPickerHeader(
                icon: "command",
                title: "Panel keys",
                value: "",
                isExpanded: isExpanded
            ) {
                isExpanded.toggle()
            }

            if isExpanded {
                Grid(alignment: .leading, horizontalSpacing: 10, verticalSpacing: 6) {
                    ForEach(Array(Self.shortcuts.enumerated()), id: \.offset) { _, shortcut in
                        GridRow {
                            KeyCap(text: shortcut.keys, horizontalPadding: 6, verticalPadding: 2)
                                .gridColumnAlignment(.leading)
                            Text(shortcut.action)
                                .panelFont(size: 11)
                                .foregroundColor(TerminalColors.secondaryText)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
                .padding(.top, SettingsLayout.pickerInset)
            }
        }
        .animation(Motion.select(ThemeStore.shared.resolved.motion, reduceMotion: reduceMotion), value: isExpanded)
    }
}
