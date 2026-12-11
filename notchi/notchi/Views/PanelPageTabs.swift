import SwiftUI

/// Switches the expanded panel between the fleet feed and the optional sections.
struct PanelPageTabs: View {
    static let height: CGFloat = 26

    let selection: AuxPage?
    var summary: String? = nil
    /// The Fleet page's headline; shown above the quiet tabs on the Fleet tab only.
    var headline: String? = nil
    /// Amber headline while an agent needs you.
    var headlineNeedsYou = false
    var needsYouCount: Int = 0
    var sessionStore: SessionStore? = nil
    let onSelect: (AuxPage?) -> Void

    static func summaryUsesNeedsYouColor(needsYouCount: Int) -> Bool {
        needsYouCount > 0
    }

    static func showsFleetMasthead(selection: AuxPage?, headline: String?) -> Bool {
        selection == nil && headline != nil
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
        let selectAnimation = Motion.select(ThemeStore.shared.resolved.motion, reduceMotion: reduceMotion)
        let safeCount = sessionStore.map { SessionStore.approvableSafePermissionSessions(from: $0.sortedSessions).count } ?? 0
        let showsMasthead = Self.showsFleetMasthead(selection: selection, headline: headline)
        Group {
            if showsMasthead, let headline {
                VStack(alignment: .leading, spacing: 6 * panelScale) {
                    HStack(alignment: .center, spacing: 0) {
                        Text(headline)
                            .panelHeadline(isNeedsYou: headlineNeedsYou)
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                            .layoutPriority(-1)
                            .accessibilityAddTraits(.isHeader)
                            .contentTransition(.numericText())
                            .animation(selectAnimation, value: headline)
                        if let sessionStore, safeCount > 0 {
                            Spacer(minLength: 10 * panelScale)
                            ApproveAllSafeButton(sessionStore: sessionStore)
                                .transition(.opacity)
                        }
                    }
                    .frame(minHeight: Self.height * panelScale)
                    .animation(selectAnimation, value: safeCount > 0)

                    QuietTabs(
                        items: tabItems,
                        selection: Binding(get: { selection }, set: onSelect),
                        size: .compact
                    )
                }
            } else {
                HStack(spacing: 0) {
                    QuietTabs(
                        items: tabItems,
                        selection: Binding(get: { selection }, set: onSelect),
                        size: .top
                    )
                    .fixedSize(horizontal: true, vertical: false)
                    Spacer(minLength: 8)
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
                    }
                }
                .frame(height: Self.height * panelScale)
            }
        }
        // A section switched off while it's open falls back to the fleet.
        .onChange(of: tabs.map(\.page)) { _, pages in
            if !pages.contains(selection) { onSelect(nil) }
        }
    }
}
