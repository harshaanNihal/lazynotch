import SwiftUI

/// A keyboard shortcut cap rendered in secondary ink on the panel's selection well.
struct KeyCap: View {
    let text: String
    var horizontalPadding: CGFloat = 4
    var verticalPadding: CGFloat = 2

    var body: some View {
        Text(verbatim: text)
            .panelFont(size: 10, weight: .medium)
            .foregroundColor(TerminalColors.secondaryText)
            .padding(.horizontal, horizontalPadding)
            .padding(.vertical, verticalPadding)
            .background(RoundedRectangle(cornerRadius: themedRadius(6), style: .continuous).fill(TerminalColors.hoverBackground))
    }
}
