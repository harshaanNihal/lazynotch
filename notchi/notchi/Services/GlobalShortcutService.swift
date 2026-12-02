import Carbon.HIToolbox
import Foundation
import os.log

private let globalShortcutLogger = Logger(subsystem: "com.ruban.notchi", category: "GlobalShortcutService")

@MainActor
final class GlobalShortcutService {
    static let shared = GlobalShortcutService()

    nonisolated enum Hotkey: UInt32, CaseIterable {
        case togglePanel = 1
        case ask = 2
        case nextBlocked = 3

        @MainActor var shortcut: GlobalShortcut {
            switch self {
            case .togglePanel: AppSettings.panelToggleShortcut
            case .ask: AppSettings.askShortcut
            case .nextBlocked: AppSettings.nextBlockedShortcut
            }
        }

        var hotKeyID: EventHotKeyID {
            EventHotKeyID(signature: GlobalShortcutService.hotKeySignature, id: rawValue)
        }
    }

    nonisolated static let hotKeySignature: OSType = 0x4E544348
    nonisolated static let togglePanelHotKeyID = EventHotKeyID(signature: hotKeySignature, id: 1)

    private let togglePanel: @MainActor () -> Void
    private let openAsk: @MainActor () -> Void
    private var hotKeyRefs: [Hotkey: EventHotKeyRef] = [:]
    private var eventHandlerRef: EventHandlerRef?
    private var settingsObserver: NSObjectProtocol?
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
    static func openNextBlockedSession() {
        let store = SessionStore.shared
        let blocked = store.sortedSessions.filter { $0.state.task == .waiting }.map(\.id)
        guard let next = nextBlockedId(blocked: blocked, current: store.selectedSessionId) else { return }
        NotchPanelManager.shared.expand()
        NotificationCenter.default.post(name: .notchDeckOpenSession, object: next)
    }

    nonisolated static func nextBlockedId(blocked: [String], current: String?) -> String? {
        guard !blocked.isEmpty else { return nil }
        guard let current, let index = blocked.firstIndex(of: current) else { return blocked[0] }
        return blocked[(index + 1) % blocked.count]
    }

    /// Loads the clipboard into Ask and opens the panel on that page, ready to type.
    static func openAskWithClipboard() {
        guard UserDefaults.standard.bool(forKey: AppSettings.showRewriteSectionKey) else { return }
        AskStore.shared.loadClipboard()
        AskStore.shared.requestFocus()
        NotchPanelManager.shared.expand()
        NotificationCenter.default.post(name: .notchiOpenAsk, object: nil)
    }

    func start() {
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
        guard eventHandlerRef != nil, !isShortcutSuspended else { return }
        guard Hotkey.allCases.contains(where: { $0.shortcut != lastAttemptedShortcuts[$0] }) else { return }
        reloadShortcut()
    }

    private func registerShortcuts() {
        for hotkey in Hotkey.allCases {
            let shortcut = hotkey.shortcut
            lastAttemptedShortcuts[hotkey] = shortcut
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
                globalShortcutLogger.error("Failed to register \(String(describing: hotkey), privacy: .public) shortcut: \(registerStatus)")
                continue
            }
            hotKeyRefs[hotkey] = registeredHotKeyRef
        }
    }

    private func unregisterShortcuts() {
        for hotKeyRef in hotKeyRefs.values {
            UnregisterEventHotKey(hotKeyRef)
        }
        hotKeyRefs = [:]
    }

    func handleHotKey(signature: OSType, id: UInt32) {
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

    nonisolated static func isTogglePanelHotKey(signature: OSType, id: UInt32) -> Bool {
        signature == togglePanelHotKeyID.signature &&
            id == togglePanelHotKeyID.id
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
