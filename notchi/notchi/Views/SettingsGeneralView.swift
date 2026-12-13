import ServiceManagement
import SwiftUI
import os.log

private let logger = Logger(subsystem: "com.ruban.notchi", category: "SettingsGeneralView")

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
    @AppStorage(AppSettings.showMenuBarItemKey) private var showMenuBarItem = false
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
                    onReset: resetPanelToggleShortcut,
                    onClear: clearPanelToggleShortcut,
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
                    onClear: clearAskShortcut,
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
                    onClear: clearNextBlockedShortcut,
                    onShortcutChange: updateNextBlockedShortcut
                )
            }

            if let shortcutConflict { SettingsHint(shortcutConflict) }

            SettingsKicker("Panel")

            SettingsToggleRow(icon: "arrow.right.circle", title: "After answering, go to the next waiting agent", hint: "Only when Next agent waiting opened the panel.", isOn: advanceToNextWaiting, action: { advanceToNextWaiting.toggle() })

            SettingsToggleRow(icon: "keyboard.badge.ellipsis", title: "Show key hints on permission requests", isOn: showKeysOnRequestCards, action: { showKeysOnRequestCards.toggle() })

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

            SettingsToggleRow(icon: "eye", title: "Show agents without hooks", hint: "Lists agents Notchfly finds running that it is not connected to.", isOn: showHooklessAgents, action: {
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

    private func resetPanelToggleShortcut() {
        updatePanelToggleShortcut(.defaultTogglePanel)
    }

    private func clearPanelToggleShortcut() {
        panelToggleShortcut = nil
        AppSettings.panelToggleShortcut = nil
        shortcutConflict = nil
        GlobalShortcutService.shared.reloadShortcut()
    }

    private func clearAskShortcut() {
        askShortcut = nil
        AppSettings.askShortcut = nil
        shortcutConflict = nil
        GlobalShortcutService.shared.reloadShortcut()
    }

    private func clearNextBlockedShortcut() {
        nextBlockedShortcut = nil
        AppSettings.nextBlockedShortcut = nil
        shortcutConflict = nil
        GlobalShortcutService.shared.reloadShortcut()
    }

    private func updateAskShortcut(_ shortcut: GlobalShortcut) {
        guard !conflicts(shortcut, with: [panelToggleShortcut, nextBlockedShortcut]) else { return }
        askShortcut = shortcut
        AppSettings.askShortcut = shortcut
        GlobalShortcutService.shared.reloadShortcut()
    }

    private func updateNextBlockedShortcut(_ shortcut: GlobalShortcut) {
        guard !conflicts(shortcut, with: [panelToggleShortcut, askShortcut]) else { return }
        nextBlockedShortcut = shortcut
        AppSettings.nextBlockedShortcut = shortcut
        GlobalShortcutService.shared.reloadShortcut()
    }
}

/// Which sections the panel shows: one page, because it is a product choice and not a panel preference.
struct SectionsSettingsView: View {
    @AppStorage(AppSettings.showDaySectionKey) private var showDay = true
    @AppStorage(AppSettings.showMusicSectionKey) private var showMusic = true
    @AppStorage(AppSettings.showClipsSectionKey) private var showClips = false
    @AppStorage(AppSettings.showRewriteSectionKey) private var showRewrite = true
    @AppStorage(AppSettings.showDispatchSectionKey) private var showDispatch = true

    var body: some View {
        VStack(alignment: .leading, spacing: SettingsLayout.sectionSpacing) {
            SectionDeckPreview()

            SettingsToggleRow(icon: "calendar", title: "Day section", isOn: showDay, action: { showDay.toggle() })

            SettingsToggleRow(icon: "music.note", title: "Music section", isOn: showMusic, action: { showMusic.toggle() })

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
        }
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
        ("esc", "Close the panel"),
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
