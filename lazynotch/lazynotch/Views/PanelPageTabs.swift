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
        if showRewrite { return String(localized: "Rewrite") }
        return showDispatch && canDispatch ? String(localized: "Dispatch") : nil
    }

    /// Control-1...7 jump to these pages in this fixed order, whichever tabs are showing, so a number keeps its meaning.
    static let shortcutPages: [AuxPage?] = [nil, .planner, .media, .clips, .ask, .shelf, .tools]

    /// The page behind Control-`number` (1-based), or nil when the number has no page or its tab is hidden.
    /// The inner optional is the page itself: `.some(nil)` is Fleet.
    static func shortcutTarget(number: Int, visiblePages: [AuxPage?]) -> AuxPage?? {
        guard shortcutPages.indices.contains(number - 1) else { return nil }
        let page = shortcutPages[number - 1]
        return visiblePages.contains(page) ? .some(page) : nil
    }

    /// Something new on a page not opened since.
    static func showsDot(_ page: AuxPage?) -> Bool { (page == .clips || page == .shelf && ShelfSection.isShared()) && ClipStore.shared.hasUnseen }

    /// The tab's Control-number hint, or nil for a page with no shortcut.
    static func shortcutNumber(for page: AuxPage?) -> Int? {
        shortcutPages.firstIndex(of: page).map { $0 + 1 }
    }

    /// Left/Right along the visible tabs, stopping at the ends. Fleet when the current page isn't in the row.
    static func neighbour(of selection: AuxPage?, step: Int, in visiblePages: [AuxPage?]) -> AuxPage? {
        guard let index = visiblePages.firstIndex(of: selection) else { return nil }
        let target = min(max(index + step, 0), visiblePages.count - 1)
        return visiblePages[target]
    }

    /// The one source for which tabs show, shared with the Settings deck preview's VoiceOver label.
    static func visibleTabs(
        showDay: Bool, showMusic: Bool = true, showClips: Bool, showRewrite: Bool, showDispatch: Bool, canDispatch: Bool,
        showShelf: Bool = false, showTools: Bool = false
    ) -> [(page: AuxPage?, title: String)] {
        var tabs: [(page: AuxPage?, title: String)] = [(nil, String(localized: "Fleet"))]
        if showDay { tabs.append((.planner, String(localized: "Day"))) }
        if showMusic { tabs.append((.media, String(localized: "Music"))) }
        if showClips, !showShelf { tabs.append((.clips, String(localized: "Screens"))) }
        if let title = promptTabTitle(showRewrite: showRewrite, showDispatch: showDispatch, canDispatch: canDispatch) {
            tabs.append((.ask, title))
        }
        if showShelf { tabs.append((.shelf, String(localized: "Shelf"))) }
        if showTools { tabs.append((.tools, String(localized: "Tools"))) }
        return tabs
    }

    static var canStartAgent: Bool {
        UserDefaults.standard.bool(forKey: AppSettings.showDispatchSectionKey) && DispatchBackend.current != nil
    }

    /// The tabs as the settings stand now, for a page that is rebuilt whenever Settings closes.
    static func currentTabs(in defaults: UserDefaults = .standard) -> [(page: AuxPage?, title: String)] {
        visibleTabs(
            showDay: defaults.bool(forKey: AppSettings.showDaySectionKey), showMusic: defaults.bool(forKey: AppSettings.showMusicSectionKey),
            showClips: defaults.bool(forKey: AppSettings.showClipsSectionKey), showRewrite: defaults.bool(forKey: AppSettings.showRewriteSectionKey),
            showDispatch: defaults.bool(forKey: AppSettings.showDispatchSectionKey), canDispatch: DispatchBackend.current != nil,
            showShelf: defaults.bool(forKey: ExtensionID.shelf.key), showTools: ToolsShown.current(in: defaults)
        )
    }

    @AppStorage(AppSettings.showDaySectionKey) private var showDay = false
    @AppStorage(AppSettings.showMusicSectionKey) private var showMusic = false
    @AppStorage(AppSettings.showClipsSectionKey) private var showClips = false
    @AppStorage(AppSettings.showRewriteSectionKey) private var showRewrite = false
    @AppStorage(AppSettings.showDispatchSectionKey) private var showDispatch = false
    @AppStorage(ExtensionID.shelf.key) private var showShelf = false
    @ToolsShown private var showTools
    @Environment(\.panelScale) private var panelScale
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @FocusState private var tabRowFocused: Bool

    private var tabs: [(page: AuxPage?, title: String)] {
        Self.visibleTabs(
            showDay: showDay, showMusic: showMusic, showClips: showClips, showRewrite: showRewrite,
            showDispatch: showDispatch, canDispatch: DispatchBackend.current != nil, showShelf: showShelf, showTools: showTools
        )
    }

    private var tabItems: [QuietTabItem<AuxPage?>] {
        tabs.map { tab in
            QuietTabItem(
                id: tab.page, title: tab.title,
                showsDot: Self.showsDot(tab.page),
                springsOpen: tab.page == nil && selection != nil,
                hint: Self.shortcutNumber(for: tab.page).map { String(localized: "Control-\($0)") }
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
            // The underline marks the page. While the row has focus every tab reads as focused, so the button rings show only
            // for Full Keyboard Access users, as macOS does for buttons; otherwise they'd box every tab on each open.
            .environment(\.buttonFocusRing, NSApplication.shared.isFullKeyboardAccessEnabled)
            // Left/Right walk the row only while it has focus, so text fields keep their arrows.
            .focusable()
            .focusEffectDisabled()
            .focused($tabRowFocused)
            .onKeyPress(.leftArrow) { moveSelection(by: -1) }
            .onKeyPress(.rightArrow) { moveSelection(by: 1) }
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

    private func moveSelection(by step: Int) -> KeyPress.Result {
        guard tabRowFocused else { return .ignored }
        let pages = tabs.map(\.page)
        let target = Self.neighbour(of: selection, step: step, in: pages)
        guard pages.contains(selection), target != selection else { return .handled }
        onSelect(target)
        return .handled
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

/// The Control-1...7 page shortcuts. Mounted once in the panel, outside the tab row, so they also work
/// on Usage (which has no tab row) and in Settings. Command-1...9 stay with Rewrite and Day.
struct PanelPageShortcuts: View {
    let onJump: (AuxPage?) -> Void

    @AppStorage(AppSettings.showDaySectionKey) private var showDay = false
    @AppStorage(AppSettings.showMusicSectionKey) private var showMusic = false
    @AppStorage(AppSettings.showClipsSectionKey) private var showClips = false
    @AppStorage(AppSettings.showRewriteSectionKey) private var showRewrite = false
    @AppStorage(AppSettings.showDispatchSectionKey) private var showDispatch = false
    @AppStorage(ExtensionID.shelf.key) private var showShelf = false
    @ToolsShown private var showTools

    private var visiblePages: [AuxPage?] {
        PanelPageTabs.visibleTabs(
            showDay: showDay, showMusic: showMusic, showClips: showClips, showRewrite: showRewrite,
            showDispatch: showDispatch, canDispatch: DispatchBackend.current != nil, showShelf: showShelf, showTools: showTools
        ).map(\.page) + (showClips && showShelf ? [.clips] : [])
    }

    var body: some View {
        ForEach(Array(PanelPageTabs.shortcutPages.indices), id: \.self) { index in
            Button("") {
                if let target = PanelPageTabs.shortcutTarget(number: index + 1, visiblePages: visiblePages) {
                    onJump(target)
                }
            }
            .keyboardShortcut(KeyEquivalent(Character(String(index + 1))), modifiers: .control)
            .opacity(0)
            .accessibilityHidden(true)
        }
    }
}
