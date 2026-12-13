import SwiftUI

struct PanelHeaderButton: View {
    static let baseSize: CGFloat = 32

    let sfSymbol: String
    let label: String
    /// The tooltip; falls back to `label`.
    var help: String? = nil
    /// A toggle that is on (pinned, muted): full ink on the full well, so it reads at a glance.
    var isOn: Bool = false
    let action: () -> Void
    @Environment(\.panelScale) private var panelScale
    @State private var isHovered = false

    var body: some View {
        let palette = ThemeStore.shared.resolved.palette
        let buttonScale: CGFloat = panelScale > 1 ? 17 / 16 : 1
        Button(action: action) {
            Image(systemName: sfSymbol)
                .panelIcon(size: 16 * buttonScale / max(panelScale, 0.001), weight: .medium)
                .foregroundColor(palette.bandInk.opacity(isOn ? 1 : 0.7))
                .frame(width: Self.baseSize * buttonScale, height: Self.baseSize * buttonScale)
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
