import SwiftUI

/// The expanded panel's header: back or bell, pin (dock while floating), float once pinned, gear, close. While floating, its empty area drags the panel.
struct PanelHeaderBar: View {
    let showsBack: Bool
    let showsGear: Bool
    let isMuted: Bool
    let isPinned: Bool
    let isFloating: Bool
    let panelScale: CGFloat
    let onBack: () -> Void
    let onMute: () -> Void
    let onPin: () -> Void
    let onFloat: () -> Void
    let onDock: () -> Void
    let onGear: () -> Void
    let onClose: () -> Void

    private var pinButtonLabel: String {
        isPinned ? String(localized: "Unpin panel") : String(localized: "Pin panel")
    }

    var body: some View {
        HStack {
            HStack(spacing: 8 * panelScale) {
                if showsBack {
                    PanelHeaderButton(sfSymbol: "chevron.left", label: String(localized: "Back"), help: String(localized: "Back (⌘[)"), action: onBack)
                        .padding(.leading, 12 * panelScale)
                } else {
                    PanelHeaderButton(
                        sfSymbol: isMuted ? "bell.slash" : "bell",
                        label: isMuted ? String(localized: "Unmute") : String(localized: "Mute"),
                        help: isMuted ? String(localized: "Unmute sounds") : String(localized: "Mute sounds"),
                        isOn: isMuted,
                        action: onMute
                    )
                    .padding(.leading, 12 * panelScale)
                }
                // Pin keeps one slot, right of the bell or back button, on every screen; a floating panel shows Dock there.
                if isFloating {
                    PanelHeaderButton(
                        sfSymbol: "rectangle.topthird.inset.filled",
                        label: String(localized: "Dock panel"),
                        help: String(localized: "Attach the panel to the notch"),
                        action: onDock
                    )
                } else {
                    PanelHeaderButton(
                        sfSymbol: isPinned ? "pin.fill" : "pin",
                        label: pinButtonLabel,
                        help: isPinned ? String(localized: "Let the panel close") : String(localized: "Keep the panel open"),
                        isOn: isPinned,
                        action: onPin
                    )
                }
                if isPinned && !isFloating {
                    PanelHeaderButton(
                        sfSymbol: "arrow.up.forward.square",
                        label: String(localized: "Float panel"),
                        help: String(localized: "Detach the panel from the notch"),
                        action: onFloat
                    )
                }
            }
            Spacer()
            headerButtons
        }
        .padding(.top, NotchContentView.expandedHeaderTopPadding * panelScale)
        .padding(.horizontal, 8 * panelScale)
        .background { if isFloating { HeaderDragArea().padding(.top, -NotchContentView.floatingHeadroom * panelScale) } }
        .environment(\.panelScale, panelScale)
        .environment(\.onBand, true)
        .frame(
            width: NotchConstants.expandedPanelContentWidth * panelScale,
            height: NotchContentView.expandedHeaderRowHeight * panelScale,
            alignment: .top
        )
    }

    private var headerButtons: some View {
        HStack(spacing: 8 * panelScale) {
            if showsGear {
                PanelHeaderButton(sfSymbol: "gearshape", label: String(localized: "Settings"), help: String(localized: "Settings (⌘,)"), action: onGear)
            } else {
                // The gear's slot stays reserved so Close doesn't move.
                Color.clear.frame(width: PanelHeaderButton.baseSize * panelScale, height: PanelHeaderButton.baseSize * panelScale)
            }
            PanelHeaderButton(sfSymbol: "xmark", label: String(localized: "Close"), help: isFloating ? String(localized: "Close") : String(localized: "Close (Esc)"), action: onClose)
        }
        .padding(.trailing, 8)
    }
}

/// The floating panel's handle: a press on the header's empty area drags the panel's window. Buttons sit above it and keep their clicks.
/// It moves the window itself: `performDrag` returns at once and may swallow the mouse-up, which is when the panel's new place is taken.
private struct HeaderDragArea: NSViewRepresentable {
    func makeNSView(context: Context) -> NSView { DragView() }
    func updateNSView(_ nsView: NSView, context: Context) {}

    private final class DragView: NSView {
        /// From the pointer to the window's origin while dragging.
        private var grip: CGPoint?

        override var mouseDownCanMoveWindow: Bool { false }
        override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
        override func mouseDown(with event: NSEvent) {
            guard let window else { return }
            let mouse = NSEvent.mouseLocation
            grip = CGPoint(x: window.frame.minX - mouse.x, y: window.frame.minY - mouse.y)
        }
        override func mouseDragged(with event: NSEvent) {
            guard let grip else { return }
            let mouse = NSEvent.mouseLocation
            window?.setFrameOrigin(CGPoint(x: mouse.x + grip.x, y: mouse.y + grip.y))
        }
        override func mouseUp(with event: NSEvent) {
            guard grip != nil else { return }
            grip = nil
            (window as? NotchPanel)?.finishFloatingDrag()
        }
    }
}
