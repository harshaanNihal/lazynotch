import AppKit
import SwiftUI

@MainActor
final class EdgeFlashController {
    static let shared = EdgeFlashController()

    static let barHeight: CGFloat = 3
    static let flashDuration: TimeInterval = 0.6
    static let reduceMotionDuration: TimeInterval = 1.5

    private var panel: NSPanel?
    private var hideTask: Task<Void, Never>?

    private init() {}

    nonisolated static func barFrame(for screen: NSScreen) -> CGRect {
        CGRect(
            x: screen.frame.minX,
            y: screen.visibleFrame.maxY - barHeight,
            width: screen.frame.width,
            height: barHeight
        )
    }

    func flashIfNeeded(isInteractive: Bool) {
        let isSoundMuted = AppSettings.isMuted || AppSettings.notificationSoundSelection == .system(.none)
        guard isInteractive, AppSettings.isEdgeFlashEnabled, isSoundMuted else { return }
        flash()
    }

    func flash(on screen: NSScreen? = nil) {
        guard let targetScreen = screen ?? ScreenSelector.shared.selectedScreen ?? NSScreen.main ?? NSScreen.screens.first else {
            return
        }

        let frame = Self.barFrame(for: targetScreen)
        let panel = ensurePanel(frame: frame)
        panel.contentView?.layer?.backgroundColor = NSColor(NightPalette.needsYou).cgColor
        panel.setFrame(frame, display: true)
        panel.alphaValue = 1
        panel.orderFrontRegardless()

        hideTask?.cancel()

        let reduceMotion = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        let duration = reduceMotion ? Self.reduceMotionDuration : Self.flashDuration

        if !reduceMotion {
            NSAnimationContext.runAnimationGroup { context in
                context.duration = duration
                context.timingFunction = CAMediaTimingFunction(name: .easeOut)
                panel.animator().alphaValue = 0
            }
        }

        hideTask = Task { @MainActor [weak self] in
            try? await Task.sleep(for: .seconds(duration))
            guard !Task.isCancelled else { return }
            self?.panel?.orderOut(nil)
        }
    }

    private func ensurePanel(frame: CGRect) -> NSPanel {
        if let panel {
            return panel
        }

        let newPanel = NSPanel(
            contentRect: frame,
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        newPanel.isFloatingPanel = true
        newPanel.ignoresMouseEvents = true
        newPanel.level = .statusBar
        newPanel.collectionBehavior = [
            .canJoinAllSpaces,
            .fullScreenAuxiliary,
            .stationary,
            .ignoresCycle,
        ]
        newPanel.isOpaque = false
        newPanel.backgroundColor = .clear
        newPanel.hasShadow = false
        newPanel.isExcludedFromWindowsMenu = true

        let barView = NSView(frame: CGRect(origin: .zero, size: frame.size))
        barView.autoresizingMask = [.width, .height]
        barView.wantsLayer = true
        barView.layer?.backgroundColor = NSColor(NightPalette.needsYou).cgColor
        newPanel.contentView = barView

        self.panel = newPanel
        return newPanel
    }
}
