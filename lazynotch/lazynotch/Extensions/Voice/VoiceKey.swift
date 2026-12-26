import AppKit
import Carbon.HIToolbox
import IOKit.hidsystem

/// The two keys that can be held: right ⌥ types at the cursor, right ⌘ talks to an agent.
nonisolated enum VoiceKey: CaseIterable, Sendable {
    case option, command

    var keyCode: Int { self == .option ? kVK_RightOption : kVK_RightCommand }
    var rightMask: UInt { UInt(self == .option ? NX_DEVICERALTKEYMASK : NX_DEVICERCMDKEYMASK) }
    var leftMask: UInt { UInt(self == .option ? NX_DEVICELALTKEYMASK : NX_DEVICELCMDKEYMASK) }
    /// The modifiers that make a press not alone.
    var others: NSEvent.ModifierFlags {
        self == .option ? [.command, .control, .shift] : [.option, .control, .shift]
    }
}

/// The key held alone for `holdDelay` starts listening and letting go finishes it; any other key or modifier
/// meanwhile cancels, since ⌥ also types special characters and ⌘ starts shortcuts. Pure: the monitor owns the delay.
struct VoiceKeyDetector {
    static let holdDelay: Duration = .milliseconds(200)

    enum Action: Equatable { case arm, start, finish, cancel }
    private enum Phase { case idle, armed, holding }
    private var phase = Phase.idle
    private let key: VoiceKey

    init(_ key: VoiceKey = .option) {
        self.key = key
    }

    /// Feed every flagsChanged event. `flags` is the raw value, whose device bits tell left and right apart.
    mutating func flagsChanged(keyCode: UInt16, flags: UInt) -> Action? {
        let isRightDown = flags & key.rightMask != 0
        if keyCode == UInt16(key.keyCode), isRightDown {
            // A fresh press, which also recovers from a key-up no monitor saw.
            let others = !NSEvent.ModifierFlags(rawValue: flags).intersection(key.others).isEmpty
                || flags & key.leftMask != 0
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

/// Right ⌥ and right ⌘ held together, for Control the Mac. It starts when the second goes down and ends when either
/// comes up; any other key or modifier meanwhile cancels. Pure, like the detector above.
struct VoiceChordDetector {
    typealias Action = VoiceKeyDetector.Action
    private enum Phase { case idle, armed, holding }
    private var phase = Phase.idle

    var isDown: Bool { phase != .idle }

    mutating func flagsChanged(keyCode: UInt16, flags: UInt) -> Action? {
        let both = VoiceKey.allCases.allSatisfy { flags & $0.rightMask != 0 }
        guard both else {
            defer { phase = .idle }
            switch phase {
            case .idle: return nil
            case .armed: return .cancel
            case .holding: return .finish
            }
        }
        let others = !NSEvent.ModifierFlags(rawValue: flags).intersection([.control, .shift]).isEmpty
            || VoiceKey.allCases.contains { flags & $0.leftMask != 0 }
        if others { return spoil() }
        // A fresh press of one of the two, not another modifier coming up while both stay down.
        guard phase == .idle, VoiceKey.allCases.contains(where: { keyCode == UInt16($0.keyCode) }) else { return nil }
        phase = .armed
        return .arm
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
    private let onAction: (VoiceKey, VoiceKeyDetector.Action) -> Void
    /// Off, right ⌘ is not looked at.
    private let isCommandOn: () -> Bool
    /// Off, the two keys together are not looked at.
    private let isControlOn: () -> Bool
    private let onControl: (VoiceKeyDetector.Action) -> Void
    private var chord = VoiceChordDetector()
    private var chordTask: Task<Void, Never>?
    private var detectors: [VoiceKey: VoiceKeyDetector] = [:]
    private var monitors: [Any] = []
    private var activationObserver: NSObjectProtocol?
    private var holdTasks: [VoiceKey: Task<Void, Never>] = [:]
    /// Global monitors installed without Accessibility stay deaf, so they are rebuilt whenever trust changes.
    private var installedWhileTrusted = false

    init(
        isCommandOn: @escaping () -> Bool, isControlOn: @escaping () -> Bool = { false },
        onControl: @escaping (VoiceKeyDetector.Action) -> Void = { _ in },
        onAction: @escaping (VoiceKey, VoiceKeyDetector.Action) -> Void
    ) {
        self.isCommandOn = isCommandOn
        self.isControlOn = isControlOn
        self.onControl = onControl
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
        detectors = [:]
        chord = VoiceChordDetector()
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
        holdTasks.values.forEach { $0.cancel() }
        chordTask?.cancel()
    }

    func handle(_ event: NSEvent) {
        var together: VoiceKeyDetector.Action?
        if isControlOn() {
            together = event.type == .flagsChanged
                ? chord.flagsChanged(keyCode: event.keyCode, flags: event.modifierFlags.rawValue)
                : chord.keyPressed()
        } else {
            chord = VoiceChordDetector()
        }
        for key in VoiceKey.allCases where key == .option || isCommandOn() {
            var detector = detectors[key] ?? VoiceKeyDetector(key)
            let action = event.type == .flagsChanged
                ? detector.flagsChanged(keyCode: event.keyCode, flags: event.modifierFlags.rawValue)
                : detector.keyPressed()
            detectors[key] = detector
            guard let action else { continue }
            holdTasks[key]?.cancel()
            // With both keys down, one key's "cancel" is the other arriving, not a reason to drop the words.
            if chord.isDown { continue }
            guard action == .arm else {
                onAction(key, action)
                continue
            }
            holdTasks[key] = Task { [weak self] in
                try? await Task.sleep(for: VoiceKeyDetector.holdDelay)
                guard !Task.isCancelled, let self, let start = detectors[key]?.holdElapsed() else { return }
                onAction(key, start)
            }
        }
        guard let together else { return }
        chordTask?.cancel()
        // The second key was only tapped: the first one's dictation is cancelled after all.
        if together == .cancel { VoiceKey.allCases.forEach { onAction($0, .cancel) } }
        onControl(together)
        guard together == .arm else { return }
        chordTask = Task { [weak self] in
            try? await Task.sleep(for: VoiceKeyDetector.holdDelay)
            guard !Task.isCancelled, let self, let start = chord.holdElapsed() else { return }
            onControl(start)
        }
    }

    /// The key's real state, for a release the monitors missed (secure input, a locked screen).
    static func isDown(_ key: VoiceKey) -> Bool {
        CGEventSource.keyState(.combinedSessionState, key: CGKeyCode(key.keyCode))
            || CGEventSource.flagsState(.combinedSessionState).rawValue & UInt64(key.rightMask) != 0
    }

    /// Since the last ordinary key, click or scroll (⌘ and scroll zooms). A system shortcut (⌘Space) may reach no monitor, but it counts here.
    static func secondsSinceOtherInput(_ state: CGEventSourceStateID = .combinedSessionState) -> TimeInterval {
        [CGEventType.keyDown, .leftMouseDown, .rightMouseDown, .otherMouseDown, .scrollWheel]
            .map { CGEventSource.secondsSinceLastEventType(state, eventType: $0) }
            .min() ?? .infinity
    }
}

/// Esc, ⌥Esc and ⌘Esc (⌥ or ⌘ is still held while speaking) as hot keys, so the front app never sees them. Held only
/// while a dictation is in progress or a message is counting down.
///
/// `returnKey` is Return and Enter alone, held only while words wait for it. Never ⌘↩, which approves a permission.
@MainActor
final class VoiceEscapeKey {
    /// One set of hot keys, for dictation and for a job.
    static let shared = VoiceEscapeKey([(kVK_Escape, 0), (kVK_Escape, optionKey), (kVK_Escape, cmdKey)], firstID: 0)
    static let returnKey = VoiceEscapeKey([(kVK_Return, 0), (kVK_ANSI_KeypadEnter, 0)], firstID: returnID)
    /// Hot key ids from here up are Return, below it Esc; both share one signature.
    static let returnID: UInt32 = 10
    private let keys: [(code: Int, modifiers: Int)]
    private let firstID: UInt32
    private var refs: [EventHotKeyRef] = []

    private init(_ keys: [(code: Int, modifiers: Int)], firstID: UInt32) {
        self.keys = keys
        self.firstID = firstID
    }

    func set(_ on: Bool) {
        guard on == refs.isEmpty else { return }
        guard on else {
            refs.forEach { UnregisterEventHotKey($0) }
            refs = []
            return
        }
        for (index, key) in keys.enumerated() {
            var ref: EventHotKeyRef?
            let id = EventHotKeyID(signature: Extensions.escapeHotKeySignature, id: firstID + UInt32(index))
            RegisterEventHotKey(UInt32(key.code), UInt32(key.modifiers), id, GetApplicationEventTarget(), 0, &ref)
            if let ref { refs.append(ref) }
        }
    }
}
