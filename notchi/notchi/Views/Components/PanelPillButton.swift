import SwiftUI

struct PanelPillButton: View {
    let title: LocalizedStringKey
    let systemImage: String
    var isPrimary = false
    let action: () -> Void
    @State private var isHovered = false
    @Environment(\.panelScale) private var panelScale

    var body: some View {
        let pillShape = RoundedRectangle(cornerRadius: themedRadius(12 * panelScale))
        Button(action: action) {
            HStack(spacing: 5) {
                Image(systemName: systemImage)
                    .panelIcon(size: 10, weight: .semibold)
                Text(title)
                    .panelFont(size: 11, weight: .medium)
            }
            .foregroundColor(isPrimary ? ThemeStore.shared.resolved.palette.onAliveInk : TerminalColors.primaryText)
            .padding(.horizontal, 10)
            .frame(height: 24 * panelScale)
            .background(pillShape.fill(isPrimary ? NightPalette.glowInk : isHovered ? TerminalColors.hoverBackground : NightPalette.ink.opacity(0.06)))
            .contentShape(pillShape)
        }
        .buttonStyle(PressableButtonStyle())
        .onHover { isHovered = $0 }
    }
}
