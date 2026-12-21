import AppKit
import Foundation

/// Two clean taps of one modifier key within `window`, with no other key or modifier between them.
struct ModifierDoubleTapDetector {
    static let window: TimeInterval = 0.35
    private static let relevant: NSEvent.ModifierFlags = [.command, .control, .option, .shift]

    private var isDown = false
    private var isClean = false
    private var lastTapAt: TimeInterval?

    mutating func reset() {
        isDown = false
        isClean = false
        lastTapAt = nil
    }

    /// Any ordinary key between the taps spoils the gesture.
    mutating func keyPressed() { reset() }

    /// Feed every flagsChanged event; true on the second clean tap.
    mutating func flagsChanged(_ flags: NSEvent.ModifierFlags, target: NSEvent.ModifierFlags, at time: TimeInterval) -> Bool {
        let held = flags.intersection(Self.relevant)
        if held == target {
            if !isDown { isDown = true; isClean = true }
            return false
        }
        if held.isEmpty, isDown, isClean {
            isDown = false
            if let last = lastTapAt, time - last <= Self.window {
                reset()
                return true
            }
            lastTapAt = time
            return false
        }
        reset()
        return false
    }
}

/// Opens the panel on a double-tap of ⌃ or ⌥. The monitors exist only while the setting is on.
@MainActor
final class ModifierDoubleTapService {
    static let shared = ModifierDoubleTapService()

    private var detector = ModifierDoubleTapDetector()
    private var globalMonitor: Any?
    private var localMonitor: Any?
    /// Global monitors installed before Accessibility was granted stay deaf, so they are rebuilt once trust arrives.
    private var installedWhileTrusted = false

    static func isTrusted(prompt: Bool = false) -> Bool {
        AXIsProcessTrustedWithOptions(["AXTrustedCheckOptionPrompt": prompt] as CFDictionary)
    }

    /// Installs or removes the monitors to match the setting. Safe to call often.
    func refresh() {
        if AppSettings.doubleTapOpenEnabled() {
            if globalMonitor != nil {
                guard !installedWhileTrusted, Self.isTrusted() else { return }
                removeMonitors()
            }
            installedWhileTrusted = Self.isTrusted()
            detector.reset()
            globalMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.flagsChanged, .keyDown]) { [weak self] event in
                MainActor.assumeIsolated { self?.handle(event) }
            }
            localMonitor = NSEvent.addLocalMonitorForEvents(matching: [.flagsChanged, .keyDown]) { [weak self] event in
                MainActor.assumeIsolated { self?.handle(event) }
                return event
            }
        } else {
            removeMonitors()
        }
    }

    private func removeMonitors() {
        if let globalMonitor { NSEvent.removeMonitor(globalMonitor) }
        if let localMonitor { NSEvent.removeMonitor(localMonitor) }
        globalMonitor = nil
        localMonitor = nil
    }

    private func handle(_ event: NSEvent) {
        if event.type == .keyDown {
            detector.keyPressed()
            return
        }
        let target = AppSettings.doubleTapModifier().flag
        if detector.flagsChanged(event.modifierFlags, target: target, at: event.timestamp) {
            GlobalShortcutService.openNextBlockedOrJustOpen()
        }
    }
}
