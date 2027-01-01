import SwiftUI

/// The expanded panel's header: back or bell, pin (dock while floating), float once pinned, gear, close. While floating, its empty area drags the panel.
struct PanelHeaderBar: View {
    let showsBack: Bool
    let showsGear: Bool
    let isMuted: Bool
    let isPinned: Bool
    let isFloating: Bool
    let panelScale: CGFloat
    var width: CGFloat = PanelBox.standard.width
    /// The camera housing in front of the bar; 0 on a screen without one and while floating.
    var housingWidth: CGFloat = 0
    let onBack: () -> Void
    let onMute: () -> Void
    let onPin: () -> Void
    let onFloat: () -> Void
    let onDock: () -> Void
    let onGear: () -> Void
    let onClose: () -> Void
    /// Bell, pin and Float share the room left of the camera housing, which hides whatever runs into it.
    static let leadingInset: CGFloat = 4
    static let leadingGap: CGFloat = 3
    @FocusState private var isPinSlotFocused: Bool
    @FocusState private var isFloatFocused: Bool

    private var pinButtonLabel: String {
        isPinned ? String(localized: "Unpin panel") : String(localized: "Pin panel")
    }

    /// The largest button that lets three of them end before the housing. It covers more points on the More Space resolution.
    static func buttonSize(width: CGFloat, housingWidth: CGFloat, panelScale: CGFloat) -> CGFloat {
        guard housingWidth > 0 else { return PanelHeaderButton.baseSize }
        let room = (width * panelScale - housingWidth) / 2 - (leadingInset + 2 * leadingGap) * panelScale - 2
        let size = (room / 3 / PanelHeaderButton.scale(panelScale)).rounded(.down)
        return min(max(size, PanelHeaderButton.smallestSize), PanelHeaderButton.baseSize)
    }

    private var buttonSize: CGFloat { Self.buttonSize(width: width, housingWidth: housingWidth, panelScale: panelScale) }

    var body: some View {
        HStack {
            HStack(spacing: Self.leadingGap * panelScale) {
                if showsBack {
                    PanelHeaderButton(sfSymbol: "chevron.left", label: String(localized: "Back"), help: String(localized: "Back (⌘[)"), size: buttonSize, action: onBack)
                } else {
                    PanelHeaderButton(
                        sfSymbol: isMuted ? "bell.slash" : "bell",
                        label: isMuted ? String(localized: "Unmute") : String(localized: "Mute"),
                        help: isMuted ? String(localized: "Unmute sounds") : String(localized: "Mute sounds"),
                        isOn: isMuted,
                        size: buttonSize,
                        action: onMute
                    )
                }
                // Pin keeps one slot, right of the bell or back button, on every screen; a floating panel shows Dock there.
                // One button for both, so keyboard focus stays on the slot.
                PanelHeaderButton(
                    sfSymbol: isFloating ? "rectangle.topthird.inset.filled" : isPinned ? "pin.fill" : "pin",
                    label: isFloating ? String(localized: "Dock panel") : pinButtonLabel,
                    help: isFloating ? String(localized: "Attach the panel to the notch")
                        : isPinned ? String(localized: "Let the panel close") : String(localized: "Keep the panel open"),
                    isOn: isPinned && !isFloating,
                    size: buttonSize,
                    action: isFloating ? onDock : onPin
                )
                .focused($isPinSlotFocused)
                if isPinned && !isFloating {
                    PanelHeaderButton(
                        sfSymbol: "arrow.up.forward.square",
                        label: String(localized: "Float panel"),
                        help: String(localized: "Detach the panel from the notch"),
                        size: buttonSize,
                        action: {
                            // This button goes away; Dock, in the pin's slot, takes its focus.
                            if isFloatFocused { isPinSlotFocused = true }
                            onFloat()
                        }
                    )
                    .focused($isFloatFocused)
                }
            }
            .padding(.leading, Self.leadingInset * panelScale)
            Spacer()
            headerButtons
        }
        .padding(.top, NotchContentView.expandedHeaderTopPadding * panelScale)
        .padding(.trailing, 8 * panelScale)
        .background { if isFloating { HeaderDragArea().padding(.top, -NotchContentView.floatingHeadroom * panelScale) } }
        .environment(\.panelScale, panelScale)
        .environment(\.onBand, true)
        .frame(
            width: width * panelScale,
            height: NotchContentView.expandedHeaderRowHeight * panelScale,
            alignment: .top
        )
    }

    private var headerButtons: some View {
        HStack(spacing: 8 * panelScale) {
            if showsGear {
                PanelHeaderButton(sfSymbol: "gearshape", label: String(localized: "Settings"), help: String(localized: "Settings (⌘,)"), size: buttonSize, action: onGear)
            } else {
                // The gear's slot stays reserved so Close doesn't move.
                Color.clear.frame(width: buttonSize * PanelHeaderButton.scale(panelScale), height: buttonSize * PanelHeaderButton.scale(panelScale))
            }
            PanelHeaderButton(sfSymbol: "xmark", label: String(localized: "Close"), help: isFloating ? String(localized: "Close") : String(localized: "Close (Esc)"), size: buttonSize, action: onClose)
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
        private var hasMoved = false

        override var mouseDownCanMoveWindow: Bool { false }
        override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
        override func mouseDown(with event: NSEvent) {
            guard let window else { return }
            let mouse = NSEvent.mouseLocation
            grip = CGPoint(x: window.frame.minX - mouse.x, y: window.frame.minY - mouse.y)
            hasMoved = false
        }
        override func mouseDragged(with event: NSEvent) {
            // Closed or docked by a shortcut mid-drag: the window is the notch's strip again, not ours to move.
            guard let grip, NotchPanelManager.shared.isFloating else { return self.grip = nil }
            hasMoved = true
            let mouse = NSEvent.mouseLocation
            window?.setFrameOrigin(CGPoint(x: mouse.x + grip.x, y: mouse.y + grip.y))
        }
        override func mouseUp(with event: NSEvent) {
            guard grip != nil, hasMoved else { return }
            grip = nil
            (window as? NotchPanel)?.finishFloatingDrag()
        }
    }
}
