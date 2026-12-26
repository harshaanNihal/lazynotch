import AppKit
import Carbon.HIToolbox
import Foundation
import Observation
import os.log

private let globalShortcutLogger = Logger(subsystem: "com.lazynotch.app", category: "GlobalShortcutService")

/// Whether the open panel was brought up by the next-agent-waiting shortcut; cleared when it folds.
@MainActor @Observable
final class PanelOpenOrigin {
    static let shared = PanelOpenOrigin()
    var openedByNextWaiting = false
}

@MainActor
final class GlobalShortcutService {
    static let shared = GlobalShortcutService()

    nonisolated enum Hotkey: UInt32, CaseIterable {
        case togglePanel = 1
        case ask = 2
        case nextBlocked = 3

        @MainActor var shortcut: GlobalShortcut? {
            shortcut(in: .standard)
        }

        @MainActor func shortcut(in defaults: UserDefaults) -> GlobalShortcut? {
            switch self {
            case .togglePanel: AppSettings.shortcut(forKey: AppSettings.panelToggleShortcutKey, in: defaults)
            case .ask: AppSettings.shortcut(forKey: AppSettings.askShortcutKey, in: defaults)
            case .nextBlocked: AppSettings.nextBlockedShortcut(in: defaults)
            }
        }

        /// What to register: the Rewrite shortcut belongs to the Rewrite extension, so it is not held while that is off.
        @MainActor func registeredShortcut(in defaults: UserDefaults = .standard) -> GlobalShortcut? {
            self == .ask && !ExtensionID.rewrite.isOn(in: defaults) ? nil : shortcut(in: defaults)
        }

        var hotKeyID: EventHotKeyID {
            EventHotKeyID(signature: GlobalShortcutService.hotKeySignature, id: rawValue)
        }
    }

    nonisolated static let hotKeySignature: OSType = 0x4E544348

    private let togglePanel: @MainActor () -> Void
    private let openAsk: @MainActor () -> Void
    private var hotKeyRefs: [Hotkey: EventHotKeyRef] = [:]
    private var eventHandlerRef: EventHandlerRef?
    private var settingsObserver: NSObjectProtocol?
    private var collapseObserver: NSObjectProtocol?
    private var activationObserver: NSObjectProtocol?
    private var lastAttemptedShortcuts: [Hotkey: GlobalShortcut] = [:]
    private var isShortcutSuspended = false

    init(
        togglePanel: @escaping @MainActor () -> Void = { NotchPanelManager.shared.toggle() },
        openAsk: @escaping @MainActor () -> Void = { GlobalShortcutService.openAskWithClipboard() }
    ) {
        self.togglePanel = togglePanel
        self.openAsk = openAsk
    }

    /// Opens the next agent waiting on you; pressing again cycles through them.
    @discardableResult
    static func openNextBlockedSession() -> Bool {
        let store = SessionStore.shared
        let blocked = store.sortedSessions.filter { $0.state.task == .waiting }.map(\.id)
        guard let next = nextBlockedId(blocked: blocked, current: store.selectedSessionId) else { return false }
        NotchPanelManager.shared.expand()
        PanelOpenOrigin.shared.openedByNextWaiting = true
        NotificationCenter.default.post(name: .notchDeckOpenSession, object: next)
        return true
    }

    /// The double-tap action: the same as the next-waiting shortcut, or just open the panel when nobody waits.
    static func openNextBlockedOrJustOpen() {
        if !openNextBlockedSession() { NotchPanelManager.shared.expand() }
    }

    /// Who to show after an answer: the waiting agents after `answered`, wrapping, never `answered` itself.
    nonisolated static func nextWaitingAfterAnswer(waiting: [String], answered: String) -> String? {
        let others = waiting.filter { $0 != answered }
        guard !others.isEmpty else { return nil }
        guard let index = waiting.firstIndex(of: answered) else { return others[0] }
        return (waiting[(index + 1)...] + waiting[..<index]).first { $0 != answered }
    }

    nonisolated static func nextBlockedId(blocked: [String], current: String?) -> String? {
        guard !blocked.isEmpty else { return nil }
        guard let current, let index = blocked.firstIndex(of: current) else { return blocked[0] }
        return blocked[(index + 1) % blocked.count]
    }

    /// Loads the clipboard into Ask and opens the panel on that page, ready to type.
    static func openAskWithClipboard() {
        guard UserDefaults.standard.bool(forKey: AppSettings.showRewriteSectionKey) else { return }
        // Loading a source empties the chat, so a conversation in progress is left alone.
        if AskStore.shared.turns.isEmpty, !AskStore.shared.isRunning { AskStore.shared.loadClipboard() }
        AskStore.shared.requestFocus()
        NotchPanelManager.shared.expand()
        NotificationCenter.default.post(name: .lazyNotchOpenAsk, object: nil)
    }

    func start() {
        ModifierDoubleTapService.shared.refresh()
        guard eventHandlerRef == nil else {
            reloadShortcutIfNeeded()
            return
        }

        var eventType = EventTypeSpec(
            eventClass: OSType(kEventClassKeyboard),
            eventKind: UInt32(kEventHotKeyPressed)
        )

        let handlerStatus = InstallEventHandler(
            GetApplicationEventTarget(),
            Self.hotKeyEventHandler,
            1,
            &eventType,
            Unmanaged.passUnretained(self).toOpaque(),
            &eventHandlerRef
        )
        guard handlerStatus == noErr else {
            eventHandlerRef = nil
            globalShortcutLogger.error("Failed to install global shortcut handler: \(handlerStatus)")
            return
        }

        settingsObserver = NotificationCenter.default.addObserver(
            forName: UserDefaults.didChangeNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak service = self] in
                service?.reloadShortcutIfNeeded()
            }
        }

        // A shortcut another app held at launch may be free by now, so retry failed ones on activation.
        activationObserver = NotificationCenter.default.addObserver(
            forName: NSApplication.didBecomeActiveNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak service = self] in
                service?.reloadShortcutIfNeeded()
            }
        }

        collapseObserver = NotificationCenter.default.addObserver(
            forName: .lazyNotchPanelExpansionDidChange,
            object: nil,
            queue: .main
        ) { _ in
            MainActor.assumeIsolated {
                if !NotchPanelManager.shared.isExpanded { PanelOpenOrigin.shared.openedByNextWaiting = false }
            }
        }

        registerShortcuts()
    }

    func stop() {
        unregisterShortcuts()
        lastAttemptedShortcuts = [:]
        isShortcutSuspended = false

        if let eventHandlerRef {
            RemoveEventHandler(eventHandlerRef)
            self.eventHandlerRef = nil
        }

        if let settingsObserver {
            NotificationCenter.default.removeObserver(settingsObserver)
            self.settingsObserver = nil
        }
        if let collapseObserver {
            NotificationCenter.default.removeObserver(collapseObserver)
            self.collapseObserver = nil
        }
        if let activationObserver {
            NotificationCenter.default.removeObserver(activationObserver)
            self.activationObserver = nil
        }
    }

    /// Unregisters every shortcut, so recording a new one in Settings can't trigger any of them.
    func suspendShortcut() {
        isShortcutSuspended = true
        unregisterShortcuts()
    }

    func reloadShortcut() {
        guard eventHandlerRef != nil else { return }
        isShortcutSuspended = false
        unregisterShortcuts()
        registerShortcuts()
    }

    private func reloadShortcutIfNeeded() {
        ModifierDoubleTapService.shared.refresh()
        guard eventHandlerRef != nil, !isShortcutSuspended else { return }
        guard Hotkey.allCases.contains(where: { $0.registeredShortcut() != lastAttemptedShortcuts[$0] }) else { return }
        reloadShortcut()
    }

    private func registerShortcuts() {
        lastAttemptedShortcuts = [:]
        for hotkey in Hotkey.allCases {
            // Unset until the user records one, so there is nothing to register.
            guard let shortcut = hotkey.registeredShortcut() else { continue }
            var registeredHotKeyRef: EventHotKeyRef?
            let registerStatus = RegisterEventHotKey(
                shortcut.keyCode,
                shortcut.modifiers,
                hotkey.hotKeyID,
                GetApplicationEventTarget(),
                0,
                &registeredHotKeyRef
            )
            guard registerStatus == noErr, let registeredHotKeyRef else {
                // Not recorded as attempted, so the next settings change or activation retries it.
                globalShortcutLogger.error("Failed to register \(String(describing: hotkey), privacy: .public) shortcut: \(registerStatus)")
                continue
            }
            hotKeyRefs[hotkey] = registeredHotKeyRef
            lastAttemptedShortcuts[hotkey] = shortcut
        }
    }

    private func unregisterShortcuts() {
        for hotKeyRef in hotKeyRefs.values {
            UnregisterEventHotKey(hotKeyRef)
        }
        hotKeyRefs = [:]
    }

    func handleHotKey(signature: OSType, id: UInt32) {
        if signature == Extensions.escapeHotKeySignature { return Extensions.handleEscapeHotKey(id: id) }
        guard signature == Self.hotKeySignature, let hotkey = Hotkey(rawValue: id) else { return }
        switch hotkey {
        case .togglePanel: togglePanel()
        case .ask: openAsk()
        case .nextBlocked: Self.openNextBlockedSession()
        }
    }

    func handleHotKey(_ hotKeyID: EventHotKeyID) {
        handleHotKey(signature: hotKeyID.signature, id: hotKeyID.id)
    }

    private nonisolated static let hotKeyEventHandler: EventHandlerUPP = { _, eventRef, userData in
        guard let eventRef, let userData else { return noErr }

        var hotKeyID = EventHotKeyID()
        let status = GetEventParameter(
            eventRef,
            EventParamName(kEventParamDirectObject),
            EventParamType(typeEventHotKeyID),
            nil,
            MemoryLayout<EventHotKeyID>.size,
            nil,
            &hotKeyID
        )
        guard status == noErr else { return status }

        let service = Unmanaged<GlobalShortcutService>.fromOpaque(userData).takeUnretainedValue()
        let capturedHotKeyID = hotKeyID
        Task { @MainActor in
            service.handleHotKey(capturedHotKeyID)
        }

        return noErr
    }
}
