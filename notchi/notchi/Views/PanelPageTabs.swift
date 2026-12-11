import SwiftUI

/// Pure layout descriptor for `PanelPageTabs`: the tab row's size, height, and spacing do not depend
/// on the selected page, so switching tabs never swaps `QuietTabs` instances or shifts the row.
struct PanelPageTabsLayout: Equatable {
    let tabSize: QuietTabsSize
    let height: CGFloat
    let trailingMinGap: CGFloat

    var tabFontSize: CGFloat { tabSize.fontSize }
    var tabSpacing: CGFloat { tabSize.spacing }
    var tabHorizontalPadding: CGFloat { tabSize.horizontalPadding }
    var tabVerticalPadding: CGFloat { tabSize.verticalPadding }

    static func resolve(for selection: AuxPage?) -> PanelPageTabsLayout {
        PanelPageTabsLayout(
            tabSize: .top,
            height: PanelPageTabs.height,
            trailingMinGap: 8
        )
    }
}

/// Switches the expanded panel between the fleet feed and the optional sections.
struct PanelPageTabs: View {
    static let height: CGFloat = 26

    let selection: AuxPage?
    var summary: String? = nil
    /// Whether Fleet's own headline is shown below the tabs; when true on Fleet, trailing guide words hide to avoid duplication.
    var hasFleetHeadline = false
    var needsYouCount: Int = 0
    let onSelect: (AuxPage?) -> Void

    static func summaryUsesNeedsYouColor(needsYouCount: Int) -> Bool {
        needsYouCount > 0
    }

    static func showsFleetMasthead(selection: AuxPage?, headline: String?) -> Bool {
        selection == nil && headline != nil
    }

    /// Guide words sit in the trailing slot on every page except Fleet while Fleet's own headline shows.
    static func trailingSummary(selection: AuxPage?, summary: String?, hasFleetHeadline: Bool) -> String? {
        guard let summary else { return nil }
        if selection == nil && hasFleetHeadline { return nil }
        return summary
    }

    /// Rewrite and Dispatch share one prompt-line tab; it shows while either can work, named for what it does.
    static func promptTabTitle(showRewrite: Bool, showDispatch: Bool, canDispatch: Bool) -> String? {
        if showRewrite { return "Rewrite" }
        return showDispatch && canDispatch ? "Dispatch" : nil
    }

    /// The one source for which tabs show, shared with the Settings deck preview's VoiceOver label.
    static func visibleTabs(
        showDay: Bool, showMusic: Bool = true, showClips: Bool, showRewrite: Bool, showDispatch: Bool, canDispatch: Bool
    ) -> [(page: AuxPage?, title: String)] {
        var tabs: [(page: AuxPage?, title: String)] = [(nil, "Fleet")]
        if showDay { tabs.append((.planner, "Day")) }
        if showMusic { tabs.append((.media, "Music")) }
        if showClips { tabs.append((.clips, "Screens")) }
        if let title = promptTabTitle(showRewrite: showRewrite, showDispatch: showDispatch, canDispatch: canDispatch) {
            tabs.append((.ask, title))
        }
        return tabs
    }

    @AppStorage(AppSettings.showDaySectionKey) private var showDay = true
    @AppStorage(AppSettings.showMusicSectionKey) private var showMusic = true
    @AppStorage(AppSettings.showClipsSectionKey) private var showClips = false
    @AppStorage(AppSettings.showRewriteSectionKey) private var showRewrite = true
    @AppStorage(AppSettings.showDispatchSectionKey) private var showDispatch = true
    @Environment(\.panelScale) private var panelScale
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var tabs: [(page: AuxPage?, title: String)] {
        Self.visibleTabs(
            showDay: showDay, showMusic: showMusic, showClips: showClips, showRewrite: showRewrite,
            showDispatch: showDispatch, canDispatch: DispatchBackend.current != nil
        )
    }

    private var tabItems: [QuietTabItem<AuxPage?>] {
        tabs.map { tab in
            QuietTabItem(
                id: tab.page, title: String(localized: String.LocalizationValue(tab.title)),
                showsDot: tab.page == .clips && ClipStore.shared.hasUnseen,
                springsOpen: tab.page == nil && selection != nil
            )
        }
    }

    var body: some View {
        let layout = PanelPageTabsLayout.resolve(for: selection)
        let selectAnimation = Motion.select(ThemeStore.shared.resolved.motion, reduceMotion: reduceMotion)
        let visibleSummary = Self.trailingSummary(
            selection: selection,
            summary: summary,
            hasFleetHeadline: hasFleetHeadline
        )
        HStack(spacing: 0) {
            QuietTabs(
                items: tabItems,
                selection: Binding(get: { selection }, set: onSelect),
                size: layout.tabSize
            )
            .fixedSize(horizontal: true, vertical: false)
            Spacer(minLength: layout.trailingMinGap)
            trailingSlot(summary: visibleSummary, selectAnimation: selectAnimation)
        }
        .frame(height: layout.height * panelScale)
        .animation(selectAnimation, value: visibleSummary != nil)
        // A section switched off while it's open falls back to the fleet.
        .onChange(of: tabs.map(\.page)) { _, pages in
            if !pages.contains(selection) { onSelect(nil) }
        }
    }

    @ViewBuilder
    private func trailingSlot(summary: String?, selectAnimation: Animation?) -> some View {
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
            .animation(selectAnimation, value: summary)
            .transition(.opacity)
        }
    }
}
