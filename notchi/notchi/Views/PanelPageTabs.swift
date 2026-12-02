import SwiftUI

/// Switches the expanded panel between the sessions feed and the auxiliary pages.
struct PanelPageTabs: View {
    static let height: CGFloat = 26

    private static let tabs: [(page: AuxPage?, title: LocalizedStringKey)] = [
        (nil, "Sessions"),
        (.planner, "Planner"),
        (.ask, "Ask"),
    ]

    let selection: AuxPage?
    let onSelect: (AuxPage?) -> Void
    @Environment(\.panelScale) private var panelScale

    var body: some View {
        HStack(spacing: 2) {
            ForEach(Self.tabs, id: \.page) { tab in
                PanelPageTab(title: tab.title, isSelected: tab.page == selection) {
                    onSelect(tab.page)
                }
            }
            Spacer(minLength: 0)
        }
        .frame(height: Self.height * panelScale)
    }
}

private struct PanelPageTab: View {
    let title: LocalizedStringKey
    let isSelected: Bool
    let action: () -> Void
    @State private var isHovered = false
    @Environment(\.panelScale) private var panelScale

    var body: some View {
        Button(action: action) {
            Text(title)
                .panelFont(size: 11, weight: .semibold)
                .foregroundColor(isSelected || isHovered ? TerminalColors.primaryText : TerminalColors.secondaryText)
                .lineLimit(1)
                .padding(.horizontal, 10)
                .frame(height: 22 * panelScale)
                .background(Capsule().fill(isSelected ? TerminalColors.hoverBackground : .clear))
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .onHover { isHovered = $0 }
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}
