import AppKit
import Carbon.HIToolbox
import IOKit.hidsystem

/// Right ⌥ held alone for `holdDelay` starts voice typing and letting go finishes it; any other key or modifier
/// meanwhile cancels, since ⌥ also types special characters. Pure: the monitor owns the delay.
struct VoiceKeyDetector {
    static let holdDelay: Duration = .milliseconds(200)

    enum Action: Equatable { case arm, start, finish, cancel }
    private enum Phase { case idle, armed, holding }
    private var phase = Phase.idle

    /// Feed every flagsChanged event. `flags` is the raw value, whose device bits tell the two ⌥ keys apart.
    mutating func flagsChanged(keyCode: UInt16, flags: UInt) -> Action? {
        let isRightDown = flags & UInt(NX_DEVICERALTKEYMASK) != 0
        if keyCode == UInt16(kVK_RightOption), isRightDown {
            // A fresh press, which also recovers from a key-up no monitor saw.
            let others = !NSEvent.ModifierFlags(rawValue: flags).intersection([.command, .control, .shift]).isEmpty
                || flags & UInt(NX_DEVICELALTKEYMASK) != 0
            phase = others ? .idle : .armed
            return others ? nil : .arm
        }
        guard !isRightDown else { return spoil() }
        defer { phase = .idle }
        switch phase {
        case .idle: return nil
        case .armed: return .cancel
        case .holding: return .finish
        }
    }

    mutating func keyPressed() -> Action? { spoil() }

    mutating func holdElapsed() -> Action? {
        guard phase == .armed else { return nil }
        phase = .holding
        return .start
    }

    private mutating func spoil() -> Action? {
        guard phase != .idle else { return nil }
        phase = .idle
        return .cancel
    }
}

/// The event monitors behind the detector. They exist only while the extension is on.
@MainActor
final class VoiceKeyMonitor {
    private let onAction: (VoiceKeyDetector.Action) -> Void
    private var detector = VoiceKeyDetector()
    private var monitors: [Any] = []
    private var activationObserver: NSObjectProtocol?
    private var holdTask: Task<Void, Never>?
    /// Global monitors installed without Accessibility stay deaf, so they are rebuilt whenever trust changes.
    private var installedWhileTrusted = false

    init(onAction: @escaping (VoiceKeyDetector.Action) -> Void) {
        self.onAction = onAction
    }

    /// Safe to call often.
    func start() {
        if activationObserver == nil {
            // Coming back from System Settings activates some app; that is when new trust can be picked up.
            activationObserver = NSWorkspace.shared.notificationCenter.addObserver(
                forName: NSWorkspace.didActivateApplicationNotification, object: nil, queue: .main
            ) { [weak self] _ in
                MainActor.assumeIsolated { self?.start() }
            }
        }
        if !monitors.isEmpty {
            guard installedWhileTrusted != ModifierDoubleTapService.isTrusted() else { return }
            removeMonitors()
        }
        installedWhileTrusted = ModifierDoubleTapService.isTrusted()
        detector = VoiceKeyDetector()
        // A click or drag with ⌥ held is not speech either.
        let events: NSEvent.EventTypeMask = [.flagsChanged, .keyDown, .leftMouseDown, .rightMouseDown, .otherMouseDown]
        let global = NSEvent.addGlobalMonitorForEvents(matching: events) { [weak self] event in
            MainActor.assumeIsolated { self?.handle(event) }
        }
        let local = NSEvent.addLocalMonitorForEvents(matching: events) { [weak self] event in
            MainActor.assumeIsolated { self?.handle(event) }
            return event
        }
        monitors = [global, local].compactMap { $0 }
    }

    func stop() {
        if let activationObserver { NSWorkspace.shared.notificationCenter.removeObserver(activationObserver) }
        activationObserver = nil
        removeMonitors()
    }

    private func removeMonitors() {
        monitors.forEach { NSEvent.removeMonitor($0) }
        monitors = []
        holdTask?.cancel()
    }

    private func handle(_ event: NSEvent) {
        let action = event.type == .flagsChanged
            ? detector.flagsChanged(keyCode: event.keyCode, flags: event.modifierFlags.rawValue)
            : detector.keyPressed()
        guard let action else { return }
        holdTask?.cancel()
        guard action == .arm else { return onAction(action) }
        holdTask = Task { [weak self] in
            try? await Task.sleep(for: VoiceKeyDetector.holdDelay)
            guard !Task.isCancelled, let self, let start = detector.holdElapsed() else { return }
            onAction(start)
        }
    }

    /// The key's real state, for a release the monitors missed (secure input, a locked screen).
    static func isRightOptionDown() -> Bool {
        CGEventSource.keyState(.combinedSessionState, key: CGKeyCode(kVK_RightOption))
            || CGEventSource.flagsState(.combinedSessionState).rawValue & UInt64(NX_DEVICERALTKEYMASK) != 0
    }
}

/// Esc and ⌥Esc (⌥ is still held while speaking) as hot keys, so the front app never sees them. Held only while
/// a dictation is in progress.
@MainActor
final class VoiceEscapeKey {
    private var refs: [EventHotKeyRef] = []

    func set(_ on: Bool) {
        guard on == refs.isEmpty else { return }
        guard on else {
            refs.forEach { UnregisterEventHotKey($0) }
            refs = []
            return
        }
        for (index, modifiers) in [0, optionKey].enumerated() {
            var ref: EventHotKeyRef?
            let id = EventHotKeyID(signature: Extensions.escapeHotKeySignature, id: UInt32(index))
            RegisterEventHotKey(UInt32(kVK_Escape), UInt32(modifiers), id, GetApplicationEventTarget(), 0, &ref)
            if let ref { refs.append(ref) }
        }
    }
}
