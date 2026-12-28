import AppKit
import SwiftUI

/// The job's two windows: the band under the notch, which takes clicks only while it has a button, and the frame on
/// the item. Neither ever takes the keyboard or brings lazyNotch forward, so the app being worked in keeps both.
@MainActor
final class MacControlPanel {
    private static let frameMargin: CGFloat = 5

    private var panel: NSPanel?
    private var host: ClickHostingView<MacControlBandView>?
    private var frame: NSPanel?
    private var last = MacControlState.idle

    /// A first click counts, though the panel is never key.
    private final class ClickHostingView<Content: View>: NSHostingView<Content> {
        override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    }

    func present(_ state: MacControlState) {
        announce(state)
        last = state
        guard state != .idle else {
            panel?.orderOut(nil)
            panel = nil
            host = nil
            return
        }
        let notch = NotchPanelManager.shared.notchRect
        let width = max(notch.width + 2 * VoiceBandPanel.extraWidth, MacControlBandView.minimumWidth)
        let view = MacControlBandView(
            state: state, width: width, notchHeight: notch.height,
            approve: { MacControlStore.shared.approve() },
            refuse: { MacControlStore.shared.refuse() },
            setAutoSend: { MacControlStore.shared.setAutoSend($0) },
            undo: { MacControlStore.shared.undo() }
        )
        let panel = panel ?? Self.makePanel()
        if let host {
            host.rootView = view
        } else {
            let host = ClickHostingView(rootView: view)
            panel.contentView = host
            self.host = host
        }
        panel.ignoresMouseEvents = !state.hasButtons
        host?.layoutSubtreeIfNeeded()
        // Sized to what it shows, so it covers nothing it doesn't draw on.
        let height = host?.fittingSize.height ?? notch.height
        panel.setFrame(CGRect(x: notch.midX - width / 2, y: notch.maxY - height, width: width, height: height), display: true)
        panel.orderFrontRegardless()
        self.panel = panel
    }

    /// `rect` is in Accessibility's screen points, from the top left of the main display.
    func highlight(_ rect: CGRect?) {
        guard let rect, rect.width > 0, rect.height > 0, let main = NSScreen.screens.first else {
            frame?.orderOut(nil)
            frame = nil
            return
        }
        let flipped = CGRect(x: rect.minX, y: main.frame.maxY - rect.maxY, width: rect.width, height: rect.height)
            .insetBy(dx: -Self.frameMargin, dy: -Self.frameMargin)
        let panel = frame ?? Self.makePanel()
        if frame == nil {
            panel.ignoresMouseEvents = true
            panel.contentView = NSHostingView(rootView: MacControlFrameView())
            panel.setAccessibilityElement(false)
        }
        panel.setFrame(flipped, display: true)
        panel.orderFrontRegardless()
        frame = panel
    }

    private static func makePanel() -> NSPanel {
        let panel = NSPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        panel.isReleasedWhenClosed = false
        panel.isFloatingPanel = true
        panel.becomesKeyOnlyIfNeeded = true
        panel.level = NotchPanel.dockedLevel + 1
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.isExcludedFromWindowsMenu = true
        return panel
    }

    /// The card once, when it appears; then how it ended.
    private func announce(_ state: MacControlState) {
        switch state {
        case .asking(let card):
            if case .asking = last { return }
            AccessibilityNotification.Announcement(String(localized: "\(card.app) asks before “\(card.button)”. Press Escape to stop.")).post()
        case .done(let text, _), .message(let text):
            AccessibilityNotification.Announcement(text).post()
        default: break
        }
    }
}
