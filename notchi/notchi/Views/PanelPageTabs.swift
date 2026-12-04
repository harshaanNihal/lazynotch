import SwiftUI

/// Switches the expanded panel between the fleet feed and the optional sections.
struct PanelPageTabs: View {
    static let height: CGFloat = 26

    let selection: AuxPage?
    var summary: String? = nil
    let onSelect: (AuxPage?) -> Void
    @AppStorage(AppSettings.showDaySectionKey) private var showDay = true
    @AppStorage(AppSettings.showClipsSectionKey) private var showClips = false
    @AppStorage(AppSettings.showRewriteSectionKey) private var showRewrite = true
    @AppStorage(AppSettings.showDispatchSectionKey) private var showDispatch = true
    @Environment(\.panelScale) private var panelScale

    private var tabs: [(page: AuxPage?, title: LocalizedStringKey)] {
        var tabs: [(page: AuxPage?, title: LocalizedStringKey)] = [(nil, "Fleet")]
        if showDay { tabs.append((.planner, "Day")) }
        if showClips { tabs.append((.clips, "Clips")) }
        if showRewrite { tabs.append((.ask, "Rewrite")) }
        if showDispatch, HerdrService.isAvailable || TmuxService.shared.isAvailable { tabs.append((.dispatch, "Dispatch")) }
        return tabs
    }

    var body: some View {
        HStack(spacing: 2) {
            ForEach(tabs, id: \.page) { tab in
                PanelPageTab(
                    title: tab.title,
                    isSelected: tab.page == selection,
                    showsDot: tab.page == .clips && ClipStore.shared.hasUnseen
                ) {
                    onSelect(tab.page)
                }
            }
            Spacer(minLength: 0)
            if let summary {
                let color = summary.contains(String(localized: "needs you")) ? NightPalette.needsYou : TerminalColors.secondaryText
                ViewThatFits(in: .horizontal) {
                    Text(summary)
                    Text(summary.components(separatedBy: " · ").first ?? summary)
                }
                .panelFont(size: 11, weight: .medium)
                .foregroundColor(color)
                .lineLimit(1)
                .layoutPriority(-1)
            }
        }
        .frame(height: Self.height * panelScale)
        // A section switched off while it's open falls back to the fleet.
        .onChange(of: tabs.map(\.page)) { _, pages in
            if !pages.contains(selection) { onSelect(nil) }
        }
    }
}

private struct PanelPageTab: View {
    let title: LocalizedStringKey
    let isSelected: Bool
    var showsDot = false
    let action: () -> Void
    @State private var isHovered = false
    @Environment(\.panelScale) private var panelScale

    var body: some View {
        Button(action: action) {
            HStack(spacing: 4) {
                Text(title)
                    .panelFont(size: 11, weight: .semibold)
                    .foregroundColor(isSelected || isHovered ? TerminalColors.primaryText : TerminalColors.secondaryText)
                    .lineLimit(1)
                if showsDot {
                    Circle()
                        .fill(NightPalette.glow)
                        .frame(width: 5 * panelScale, height: 5 * panelScale)
                        .accessibilityHidden(true)
                }
            }
            .padding(.horizontal, 10)
            .frame(height: 22 * panelScale)
            .background(Capsule().fill(isSelected ? NightPalette.well : .clear))
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .onHover { isHovered = $0 }
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityValue(showsDot ? String(localized: "new") : "")
    }
}
