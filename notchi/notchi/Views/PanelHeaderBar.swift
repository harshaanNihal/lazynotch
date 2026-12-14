import SwiftUI

/// The expanded panel's header: back or bell, pin, gear, close.
struct PanelHeaderBar: View {
    let showsBack: Bool
    let showsGear: Bool
    let isMuted: Bool
    let isPinned: Bool
    let panelScale: CGFloat
    let onBack: () -> Void
    let onMute: () -> Void
    let onPin: () -> Void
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
                // Pin keeps one slot, right of the bell or back button, on every screen.
                PanelHeaderButton(
                    sfSymbol: isPinned ? "pin.fill" : "pin",
                    label: pinButtonLabel,
                    help: isPinned ? String(localized: "Let the panel close") : String(localized: "Keep the panel open"),
                    isOn: isPinned,
                    action: onPin
                )
            }
            Spacer()
            headerButtons
        }
        .padding(.top, NotchContentView.expandedHeaderTopPadding * panelScale)
        .padding(.horizontal, 8 * panelScale)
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
            PanelHeaderButton(sfSymbol: "xmark", label: String(localized: "Close"), help: String(localized: "Close (Esc)"), action: onClose)
        }
        .padding(.trailing, 8)
    }
}
