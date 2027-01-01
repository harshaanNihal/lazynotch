import SwiftUI

struct PanelHeaderButton: View {
    static let baseSize: CGFloat = 32
    static let smallestSize: CGFloat = 24

    let sfSymbol: String
    let label: String
    /// The tooltip; falls back to `label`.
    var help: String? = nil
    /// A toggle that is on (pinned, muted): full ink on the full well, so it reads at a glance.
    var isOn: Bool = false
    /// Smaller only where the camera housing leaves too little room.
    var size: CGFloat = baseSize
    let action: () -> Void
    @Environment(\.panelScale) private var panelScale
    @State private var isHovered = false

    static func scale(_ panelScale: CGFloat) -> CGFloat { panelScale > 1 ? 17 / 16 : 1 }

    var body: some View {
        let palette = ThemeStore.shared.resolved.palette
        let buttonScale = Self.scale(panelScale)
        Button(action: action) {
            Image(systemName: sfSymbol)
                .panelIcon(size: size / 2 * buttonScale / max(panelScale, 0.001), weight: .medium)
                .foregroundColor(palette.bandInk.opacity(isOn ? 1 : 0.7))
                .frame(width: size * buttonScale, height: size * buttonScale)
                .background(isHovered || isOn ? palette.bandWell : palette.bandWell.opacity(0.5))
                .clipShape(Circle())
        }
        .buttonStyle(PressableButtonStyle())
        .environment(\.focusRingIsCircular, true)
        .accessibilityLabel(label)
        .help(help ?? label)
        .onHover { hovering in
            isHovered = hovering
        }
    }
}
