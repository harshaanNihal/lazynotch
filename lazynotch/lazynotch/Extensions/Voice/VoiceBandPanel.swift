import AppKit
import SwiftUI

/// The band's own window, over the notch panel. It exists only while a dictation is on screen, ignores the mouse
/// and never takes the keyboard.
@MainActor
final class VoiceBandPanel {
    /// Room beside the band for its flared corners, and under it for the ripple.
    private static let margin: CGFloat = 10
    private static let rippleRoom: CGFloat = 14
    static let extraWidth: CGFloat = 44
    static let lineHeight: CGFloat = 28
    /// Under the notch when the words are for an agent: its name and the words, then the countdown too.
    static let agentHeight: CGFloat = 44
    static let countdownHeight: CGFloat = 64
    /// An answer also shows the question, on two lines.
    static let answerHeight: CGFloat = 96

    private var panel: NSPanel?
    private var announced: VoiceState?

    /// Hidden: a card shows the words, and the band only speaks to VoiceOver.
    func present(_ state: VoiceState, isHidden: Bool = false) {
        announce(state)
        guard state != .idle, !isHidden else {
            panel?.orderOut(nil)
            panel = nil
            return
        }
        guard panel == nil else { return }

        let manager = NotchPanelManager.shared
        // Not `visibleCollapsedRect`: that is empty while the notch hides for a full-screen app.
        let notch = manager.notchRect
        let left = max(Self.extraWidth, manager.earGrowthLeft)
        let right = max(Self.extraWidth, manager.earGrowthRight)
        let band = CGSize(width: notch.width + left + right, height: notch.height + Self.lineHeight)
        // The window is kept from one dictation to the next, so it is always sized for the tallest state.
        let height = notch.height + Self.answerHeight + Self.rippleRoom
        let frame = CGRect(
            x: notch.minX - left - Self.margin,
            y: notch.maxY - height,
            width: band.width + Self.margin * 2,
            height: height
        )

        let panel = NSPanel(contentRect: frame, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        panel.isReleasedWhenClosed = false
        panel.isFloatingPanel = true
        panel.ignoresMouseEvents = true
        panel.level = NotchPanel.dockedLevel + 1
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.isExcludedFromWindowsMenu = true
        panel.contentView = NSHostingView(rootView: VoiceBandView(
            store: VoiceStore.shared, bandWidth: band.width, notchHeight: notch.height
        ))
        panel.setFrame(frame, display: false)
        panel.orderFrontRegardless()
        self.panel = panel
    }

    /// Done and messages only: a start announcement would be heard by the microphone.
    private func announce(_ state: VoiceState) {
        guard state != announced else { return }
        switch state {
        case .done: AccessibilityNotification.Announcement(String(localized: "Typed")).post()
        case .message(let text): AccessibilityNotification.Announcement(text).post()
        case .sending(_, let until):
            let store = VoiceStore.shared
            guard let name = store.question?.name ?? store.agent?.name else { return }
            let message = switch (until == nil, CallQuiet.shared.isQuiet) {
            case (true, false): String(localized: "Press Return to send to \(name), or Escape to stop.")
            case (true, true): String(localized: "Press Return to send, or Escape to stop.")
            case (false, false): String(localized: "Sending to \(name). Press Escape to stop.")
            case (false, true): String(localized: "Sending. Press Escape to stop.")
            }
            AccessibilityNotification.Announcement(message).post()
        case .sent(let name):
            AccessibilityNotification.Announcement(CallQuiet.shared.isQuiet ? String(localized: "Sent") : String(localized: "Sent to \(name)")).post()
        default: return announced = nil
        }
        announced = state
    }
}
