import SwiftUI

/// Switches the expanded panel between the fleet feed and the optional sections.
struct PanelPageTabs: View {
    static let height: CGFloat = 26

    let selection: AuxPage?
    var summary: String? = nil
    var needsYouCount: Int = 0
    let onSelect: (AuxPage?) -> Void

    static func summaryUsesNeedsYouColor(needsYouCount: Int) -> Bool {
        needsYouCount > 0
    }

    /// Rewrite and Dispatch share one prompt-line tab; it shows while either can work, named for what it does.
    static func promptTabTitle(showRewrite: Bool, showDispatch: Bool, canDispatch: Bool) -> LocalizedStringKey? {
        if showRewrite { return "Rewrite" }
        return showDispatch && canDispatch ? "Dispatch" : nil
    }
    @AppStorage(AppSettings.showDaySectionKey) private var showDay = true
    @AppStorage(AppSettings.showClipsSectionKey) private var showClips = false
    @AppStorage(AppSettings.showRewriteSectionKey) private var showRewrite = true
    @AppStorage(AppSettings.showDispatchSectionKey) private var showDispatch = true
    @Environment(\.panelScale) private var panelScale
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Namespace private var tabWell

    private var tabs: [(page: AuxPage?, title: LocalizedStringKey)] {
        var tabs: [(page: AuxPage?, title: LocalizedStringKey)] = [(nil, "Fleet")]
        if showDay { tabs.append((.planner, "Day")) }
        if showClips { tabs.append((.clips, "Screens")) }
        if let title = Self.promptTabTitle(
            showRewrite: showRewrite,
            showDispatch: showDispatch,
            canDispatch: HerdrService.isAvailable || TmuxService.shared.isAvailable
        ) {
            tabs.append((.ask, title))
        }
        return tabs
    }

    var body: some View {
        HStack(spacing: 2) {
            ForEach(tabs, id: \.page) { tab in
                PanelPageTab(
                    title: tab.title,
                    isSelected: tab.page == selection,
                    showsDot: tab.page == .clips && ClipStore.shared.hasUnseen,
                    springsOpen: tab.page == nil && selection != nil,
                    namespace: tabWell
                ) {
                    onSelect(tab.page)
                }
            }
            Spacer(minLength: 0)
            if let summary {
                let color = Self.summaryUsesNeedsYouColor(needsYouCount: needsYouCount)
                    ? ThemeStore.shared.resolved.palette.needsYouInk
                    : TerminalColors.secondaryText
                ViewThatFits(in: .horizontal) {
                    Text(summary)
                    Text(summary.components(separatedBy: " · ").first ?? summary)
                }
                .panelFont(size: 11, weight: .medium, transform: { $0.monospacedDigit() })
                .foregroundColor(color)
                .lineLimit(1)
                .layoutPriority(-1)
                .contentTransition(.numericText())
                .animation(Motion.select(ThemeStore.shared.resolved.motion, reduceMotion: reduceMotion), value: summary)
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
    /// Fleet opens under a dragged screenshot, so it can be dropped on a creature.
    var springsOpen = false
    let namespace: Namespace.ID
    let action: () -> Void
    @State private var isHovered = false
    @State private var isSpringTarget = false
    @State private var springTask: Task<Void, Never>?
    @Environment(\.panelScale) private var panelScale
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
            let tabShape = RoundedRectangle(cornerRadius: themedRadius(11 * panelScale))
            Button(action: action) {
                HStack(spacing: 4) {
                    Text(title)
                        .panelFont(size: 11, weight: .semibold)
                        .foregroundColor(isSelected || isHovered ? TerminalColors.primaryText : TerminalColors.secondaryText)
                        .lineLimit(1)
                    if showsDot {
                        Circle()
                            .fill(NightPalette.glowInk)
                            .frame(width: 5 * panelScale, height: 5 * panelScale)
                            .accessibilityHidden(true)
                    }
                }
                .padding(.horizontal, 10)
                .frame(height: 22 * panelScale)
                .background {
                    if isSelected {
                        tabShape.fill(NightPalette.well).matchedGeometryEffect(id: "well", in: namespace)
                    }
                }
                .contentShape(tabShape)
                .overlay {
                    if isSpringTarget {
                        tabShape.strokeBorder(TerminalColors.secondaryText, lineWidth: 1)
                    }
                }
            }
        .buttonStyle(PressableButtonStyle())
        .onHover { isHovered = $0 }
        .dropDestination(for: URL.self) { _, _ in false } isTargeted: { springOpen(isOver: $0) }
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityValue(showsDot ? String(localized: "new") : "")
    }

    /// A short dwell, as a Dock folder has, so a drag only passing over doesn't switch pages; instant under Reduce Motion.
    private func springOpen(isOver: Bool) {
        springTask?.cancel()
        isSpringTarget = isOver && springsOpen
        guard isSpringTarget else { return }
        let dwells = Motion.select(ThemeStore.shared.resolved.motion, reduceMotion: reduceMotion) != nil
        springTask = Task { @MainActor in
            if dwells { try? await Task.sleep(for: .milliseconds(400)) }
            guard !Task.isCancelled else { return }
            isSpringTarget = false
            action()
        }
    }
}
