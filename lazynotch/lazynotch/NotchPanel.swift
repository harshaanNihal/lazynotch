import AppKit
import Carbon.HIToolbox
import Observation
import QuickLookUI
import SwiftUI

/// A borderless, transparent panel positioned at the MacBook notch area
final class NotchPanel: NSPanel {
    init(frame: CGRect) {
        super.init(
            contentRect: frame,
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )

        isFloatingPanel = true
        becomesKeyOnlyIfNeeded = true

        level = Self.dockedLevel
        collectionBehavior = [
            .fullScreenAuxiliary,
            .stationary,
            .canJoinAllSpaces,
            .ignoresCycle
        ]

        isOpaque = false
        backgroundColor = .clear
        acceptsMouseMovedEvents = true
        hasShadow = false
        isMovable = false
        isExcludedFromWindowsMenu = true
        followTheme()

        // Hit testing is handled by NotchHitTestView (the content view wrapper)
        // which selectively passes through events based on notch/panel rect
    }

    /// Docked, above the menu bar like the notch itself; floating, above other windows but below menus.
    static let dockedLevel = NSWindow.Level.mainMenu + 3

    func setFloating(_ floating: Bool) {
        level = floating ? .floating : Self.dockedLevel
    }

    /// The header was let go: the panel takes its place, and the window snaps back if the header would be out of reach.
    func finishFloatingDrag() {
        let manager = NotchPanelManager.shared
        let target = manager.floatingWindowDidMove(to: frame)
        if target != frame { setFrame(target, display: true) }
        contentView?.updateTrackingAreas()
    }

    /// System placeholders and controls follow the pack: light packs get aqua, dark and nil packs get darkAqua.
    private func followTheme() {
        appearance = NSAppearance(named: ThemeStore.shared.resolved.colorScheme == .light ? .aqua : .darkAqua)
        withObservationTracking {
            _ = ThemeStore.shared.resolved.colorScheme
        } onChange: { [weak self] in
            Task { @MainActor in self?.followTheme() }
        }
    }

    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }

    override func miniaturize(_ sender: Any?) {}

    override func performMiniaturize(_ sender: Any?) {}

    override func acceptsPreviewPanelControl(_ panel: QLPreviewPanel!) -> Bool {
        ExtensionID.screens.isOn() && ClipQuickLookController.shared.canControlPreviewPanel(panel)
    }

    override func beginPreviewPanelControl(_ panel: QLPreviewPanel!) {
        guard ExtensionID.screens.isOn() else { return }
        ClipQuickLookController.shared.beginControllingPreviewPanel(panel, hostPanel: self)
    }

    override func endPreviewPanelControl(_ panel: QLPreviewPanel!) {
        guard ExtensionID.screens.isOn() else { return }
        ClipQuickLookController.shared.endControllingPreviewPanel(panel)
    }

    override func sendEvent(_ event: NSEvent) {
        // Only a click on the visible panel counts, and not in "Never" (a text field still takes keys by itself).
        if event.type == .leftMouseDown, !isKeyWindow,
           NotchPanelManager.shared.interactiveRect.contains(convertPoint(toScreen: event.locationInWindow)),
           shouldTakeKeyboardFocus(reason: .user, setting: AppSettings.keyboardFocus()) {
            makeKey()
        }
        if event.type == .keyDown,
           ExtensionID.screens.isOn(),
           Self.canHandlePanelShortcut(
               isExpanded: NotchPanelManager.shared.isExpanded,
               isKeyWindow: isKeyWindow,
               firstResponder: firstResponder
           ),
           ClipQuickLookController.shared.handleHoveredSpaceKey(event, hostPanel: self) {
            return
        }
        super.sendEvent(event)
    }

    override func keyDown(with event: NSEvent) {
        let canHandleShortcut = Self.canHandlePanelShortcut(
            isExpanded: NotchPanelManager.shared.isExpanded,
            isKeyWindow: isKeyWindow,
            firstResponder: firstResponder
        )
        if ExtensionID.screens.isOn(), ClipQuickLookController.shared.handlePanelKeyDown(
            event,
            canHandleShortcut: canHandleShortcut,
            hostPanel: self
        ) {
            return
        }

        // The island player has no text field, so space is play/pause while it has the keyboard.
        if event.keyCode == UInt16(kVK_Space), ExtensionID.music.isOn(), NotchPanelManager.shared.isIsland,
           event.modifierFlags.intersection([.command, .control, .option, .shift]).isEmpty {
            NowPlayingService.shared.send(.togglePlayPause)
            return
        }

        // Return goes on from the island player to the full panel, like its Open Fleet link.
        if event.keyCode == UInt16(kVK_Return) || event.keyCode == UInt16(kVK_ANSI_KeypadEnter),
           NotchPanelManager.shared.isIsland, !event.isARepeat,
           event.modifierFlags.intersection([.command, .control, .option, .shift]).isEmpty {
            NotchPanelManager.shared.expand(reason: .user)
            NotificationCenter.default.post(name: .notchDeckOpenPage, object: "fleet")
            return
        }

        if event.keyCode == UInt16(kVK_Escape) {
            NotificationCenter.default.post(name: .lazyNotchShouldCollapse, object: nil)
            return
        }

        let modifiers = event.modifierFlags.intersection([.command, .control, .option, .shift])
        if modifiers.isEmpty,
           Self.canHandlePanelShortcut(
               isExpanded: NotchPanelManager.shared.isExpanded,
               isKeyWindow: isKeyWindow,
               firstResponder: firstResponder
           ) {
            if event.keyCode == UInt16(kVK_UpArrow) {
                NotificationCenter.default.post(name: .notchDeckMoveSelection, object: -1)
                return
            }
            if event.keyCode == UInt16(kVK_DownArrow) {
                NotificationCenter.default.post(name: .notchDeckMoveSelection, object: 1)
                return
            }
        }

        if modifiers.isEmpty, !NotchPanelManager.shared.openedByHover,
           let character = event.charactersIgnoringModifiers?.first,
           let optionNumber = Int(String(character)),
           optionNumber > 0 {
            NotificationCenter.default.post(
                name: .lazyNotchQuestionOptionShortcut,
                object: optionNumber
            )
            return
        }

        super.keyDown(with: event)
    }

    /// ⌘↩ and ⌘⌫ post once per press: a held key must not open a card and then answer it, or arm a danger request and then allow it.
    static func answerNotification(keyCode: UInt16, isRepeat: Bool) -> Notification.Name? {
        guard !isRepeat else { return nil }
        switch keyCode {
        case UInt16(kVK_Return), UInt16(kVK_ANSI_KeypadEnter): return .notchDeckApprovePermission
        case UInt16(kVK_Delete): return .notchDeckDenyPermission
        default: return nil
        }
    }

    // Cmd-modified keys reach the window as key equivalents, before (and often instead of) keyDown.
    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        // Swallowed, not passed on: these act on an agent the quiet panel is not showing.
        if event.type == .keyDown,
           Self.isBlockedWhileQuiet(keyCode: event.keyCode, modifiers: event.modifierFlags),
           Self.canHandlePanelShortcut(
               isExpanded: NotchPanelManager.shared.isExpanded,
               isKeyWindow: isKeyWindow,
               firstResponder: firstResponder
           ),
           CallQuiet.shared.isHidden {
            return true
        }

        if isKeyWindow, !CallQuiet.shared.isHidden, ExtensionID.rewrite.isOn(),
           let index = Self.clipboardHistoryIndex(for: event),
           AskStore.shared.loadHistoryEntry(at: index) {
            return true
        }

        // Works while the instruction field has focus, which is where Rewrite leaves it.
        if isKeyWindow, !CallQuiet.shared.isHidden, event.type == .keyDown,
           event.modifierFlags.intersection([.command, .control, .option, .shift]) == [.command, .shift],
           event.keyCode == UInt16(kVK_ANSI_C),
           ExtensionID.rewrite.isOn(),
           AskStore.shared.isPageVisible, AskStore.shared.result != nil {
            AskStore.shared.copyResult()
            return true
        }

        if isKeyWindow, !CallQuiet.shared.isHidden, event.type == .keyDown,
           event.modifierFlags.intersection([.command, .control, .option, .shift]) == [.command],
           event.keyCode == UInt16(kVK_ANSI_V), Extensions.pasteIntoTask() {
            return true
        }

        // Same condition as the pill: two or more read-only requests are waiting.
        if event.type == .keyDown,
           Self.isApproveAllShortcut(keyCode: event.keyCode, modifiers: event.modifierFlags, isRepeat: event.isARepeat),
           Self.canHandlePanelShortcut(
               isExpanded: NotchPanelManager.shared.isExpanded,
               isKeyWindow: isKeyWindow,
               firstResponder: firstResponder
           ),
           !SessionStore.approvableSafePermissionSessions(from: SessionStore.shared.sortedSessions).isEmpty {
            if SessionStore.shared.approveAllSafePermissionRequests() > 0 {
                HapticService.shared.playNavigationTap()
            }
            return true
        }

        // Cmd-, opens the panel's own Settings; the app has no Settings window.
        if isKeyWindow, event.type == .keyDown,
           event.modifierFlags.intersection([.command, .control, .option, .shift]) == [.command],
           event.keyCode == UInt16(kVK_ANSI_Comma) {
            NotchPanelManager.shared.expand(reason: .user)
            NotificationCenter.default.post(name: .notchDeckOpenPage, object: "settings")
            return true
        }

        if event.type == .keyDown,
           Self.canHandlePanelShortcut(
               isExpanded: NotchPanelManager.shared.isExpanded,
               isKeyWindow: isKeyWindow,
               firstResponder: firstResponder
           ),
           event.modifierFlags.intersection([.command, .control, .option, .shift]) == [.command] {
            switch event.keyCode {
            case UInt16(kVK_ANSI_LeftBracket):
                NotificationCenter.default.post(name: .notchDeckOpenPage, object: "back")
                return true
            case UInt16(kVK_ANSI_W):
                NotificationCenter.default.post(name: .lazyNotchShouldCollapse, object: Self.closeRequest)
                return true
            case UInt16(kVK_Return), UInt16(kVK_ANSI_KeypadEnter), UInt16(kVK_Delete):
                // Consumed even when held, so the terminal never sees it; only the first press answers.
                if let name = Self.answerNotification(keyCode: event.keyCode, isRepeat: event.isARepeat) {
                    NotificationCenter.default.post(name: name, object: nil)
                }
                return true
            case UInt16(kVK_ANSI_J):
                if let session = SessionStore.shared.effectiveSession {
                    TerminalJumpService.shared.jump(to: session)
                }
                return true
            case UInt16(kVK_ANSI_R):
                NotificationCenter.default.post(name: .notchDeckFocusReplyField, object: nil)
                return true
            default:
                break
            }
        }

        return super.performKeyEquivalent(with: event)
    }

    /// The `lazyNotchShouldCollapse` object that closes a floating panel too; Esc posts none and leaves a floating panel open.
    static let closeRequest = "close"

    nonisolated static func canHandlePanelShortcut(
        isExpanded: Bool,
        isKeyWindow: Bool,
        firstResponder: AnyObject?
    ) -> Bool {
        isExpanded && isKeyWindow && !(firstResponder is NSTextView) && !(firstResponder is NSTextField)
    }

    /// Shift-Command-Return, ignoring key repeat.
    nonisolated static func isApproveAllShortcut(keyCode: UInt16, modifiers: NSEvent.ModifierFlags, isRepeat: Bool) -> Bool {
        !isRepeat
            && modifiers.intersection([.command, .control, .option, .shift]) == [.command, .shift]
            && (keyCode == UInt16(kVK_Return) || keyCode == UInt16(kVK_ANSI_KeypadEnter))
    }

    /// Approve, approve all, deny, jump to the terminal and reply.
    nonisolated static func isBlockedWhileQuiet(keyCode: UInt16, modifiers: NSEvent.ModifierFlags) -> Bool {
        let returns = [UInt16(kVK_Return), UInt16(kVK_ANSI_KeypadEnter)]
        switch modifiers.intersection([.command, .control, .option, .shift]) {
        case [.command, .shift]: return returns.contains(keyCode)
        case [.command]: return (returns + [UInt16(kVK_Delete), UInt16(kVK_ANSI_J), UInt16(kVK_ANSI_R)]).contains(keyCode)
        default: return false
        }
    }

    /// Cmd+1…9 as a zero-based clipboard history index.
    nonisolated static func clipboardHistoryIndex(for event: NSEvent) -> Int? {
        let modifiers = event.modifierFlags.intersection([.command, .control, .option, .shift])
        guard event.type == .keyDown, modifiers == [.command],
              let character = event.charactersIgnoringModifiers?.first,
              let number = character.wholeNumberValue, (1...9).contains(number)
        else { return nil }
        return number - 1
    }

    nonisolated static func isMiniaturizeShortcut(_ event: NSEvent) -> Bool {
        guard event.keyCode == UInt16(kVK_ANSI_M) else { return false }
        let modifiers = event.modifierFlags.intersection([.command, .control, .option, .shift])
        return modifiers == [.command] || modifiers == [.command, .option]
    }
}

extension Notification.Name {
    static let notchDeckMoveSelection = Notification.Name("notchDeckMoveSelection")
    static let notchDeckApprovePermission = Notification.Name("notchDeckApprovePermission")
    static let notchDeckDenyPermission = Notification.Name("notchDeckDenyPermission")
    static let notchDeckFocusReplyField = Notification.Name("notchDeckFocusReplyField")
}
