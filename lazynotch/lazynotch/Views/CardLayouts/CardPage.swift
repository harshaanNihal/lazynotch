import SwiftUI

/// Set while the open panel draws its pages on cards; nil on the classic layout. A page reads it to pick its arrangement.
struct CardPage: Equatable {
    /// The tallest a page may be without scrolling, in screen points.
    var height: CGFloat
}

extension EnvironmentValues {
    @Entry var cardPage: CardPage?
}

/// A page as one main card and one narrow side card: side by side, or stacked at the Normal size.
///
/// A page is as tall as its content and the panel follows it; past the tallest the whole page scrolls. A page with a scroll
/// view of its own (a list, a conversation, an editor) says `fills` and gets the full height instead.
struct CardSplit<Main: View, Side: View>: View {
    var fills = false
    /// The side comes first: a menu, not details.
    var sideLeads = false
    /// False for a side made of its own small cards, like the agents.
    var sideIsCard = true
    var hasSide = true
    @ViewBuilder let main: () -> Main
    @ViewBuilder let side: () -> Side
    @Environment(\.cardPage) private var cardPage
    @Environment(\.panelScale) private var panelScale

    var body: some View {
        let theme = ThemeStore.shared.resolved
        let gap = theme.material.gap * panelScale
        if hasSide, let width = theme.size.sideWidth {
            HStack(alignment: .top, spacing: gap) {
                if sideLeads { sideColumn(width) }
                mainCard
                if !sideLeads { sideColumn(width) }
            }
            .frame(height: fills ? cardPage?.height : nil)
            // Both cards take the taller one's height.
            .fixedSize(horizontal: false, vertical: !fills)
        } else {
            VStack(alignment: .leading, spacing: gap) {
                if hasSide, sideLeads { stackedSide }
                mainCard.frame(height: fills ? cardPage?.height : nil)
                if hasSide, !sideLeads { stackedSide }
            }
        }
    }

    private var mainCard: some View {
        main()
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .modifier(HomeCard(radius: 18, padding: 15))
    }

    @ViewBuilder
    private func sideColumn(_ width: CGFloat) -> some View {
        if sideIsCard {
            side()
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                .modifier(HomeCard(radius: 18, padding: 13))
                .frame(width: width * panelScale)
        } else {
            side().frame(width: width * panelScale)
        }
    }

    @ViewBuilder
    private var stackedSide: some View {
        if sideIsCard {
            side().frame(maxWidth: .infinity, alignment: .topLeading).modifier(HomeCard(radius: 18, padding: 13))
        } else {
            side()
        }
    }
}

/// The row over every page of cards: the pages as icons, named where there is room, and what the agents need.
struct CardTabRow: View {
    enum Tab: Hashable {
        case page(AuxPage?)
        case usage
    }

    let selection: Tab?
    /// Fleet's own page, which already leads with who needs you. A conversation keeps Fleet selected but is not it.
    let isHome: Bool
    let members: [FlockMember]
    /// The agent whose conversation is open: its request is on screen.
    let openMember: String?
    /// The conversation of the agent that has waited longest, from any page but Fleet.
    let openConversation: (String) -> Void
    let open: (Tab) -> Void
    @Environment(\.panelScale) private var panelScale
    @FocusState private var isFocused: Bool

    static func tabs() -> [(tab: Tab, title: String)] {
        PanelPageTabs.currentTabs().map { (.page($0.page), $0.title) } + [(.usage, String(localized: "Usage"))]
    }

    static func symbol(_ tab: Tab) -> String {
        switch tab {
        case .page(nil): "house"
        case .page(.planner): "calendar"
        case .page(.media): "music.note"
        case .page(.clips): "camera.viewfinder"
        case .page(.ask): "text.bubble"
        case .page(.shelf): "tray"
        case .page(.tools): "wrench.adjustable"
        case .usage: "chart.bar"
        }
    }

    var body: some View {
        let tabs = Self.tabs()
        // Every name where they fit, else only the open page's; what the agents need shortens before a name goes.
        ViewThatFits(in: .horizontal) {
            if ThemeStore.shared.resolved.size != .normal {
                line(tabs, named: true, short: false)
                line(tabs, named: true, short: true)
            }
            line(tabs, named: false, short: false)
            line(tabs, named: false, short: true)
            // Every tab on and an agent waiting at the Normal size. A row that doesn't fit would push the whole page sideways.
            line(tabs, named: false, short: true, isTight: true)
            line(tabs, named: nil, short: true, isTight: true)
        }
        .frame(maxWidth: .infinity, minHeight: 28 * panelScale, alignment: .leading)
        .focusable()
        .focusEffectDisabled()
        .focused($isFocused)
        .environment(\.buttonFocusRing, NSApplication.shared.isFullKeyboardAccessEnabled)
        .onKeyPress(.leftArrow) { step(-1, tabs.map(\.tab)) }
        .onKeyPress(.rightArrow) { step(1, tabs.map(\.tab)) }
        .onChange(of: tabs.map(\.tab)) { _, now in
            // A section switched off while it is open falls back to Fleet.
            if let selection, !now.contains(selection) { open(.page(nil)) }
        }
    }

    /// `named`: every tab, only the open one (false), or none (nil).
    private func line(_ tabs: [(tab: Tab, title: String)], named: Bool?, short: Bool, isTight: Bool = false) -> some View {
        HStack(spacing: 0) {
            row(tabs, named: named, isTight: isTight || ThemeStore.shared.resolved.size == .expanded)
            Spacer(minLength: 6 * panelScale)
            trailing(short: short)
        }
    }

    private func row(_ tabs: [(tab: Tab, title: String)], named: Bool?, isTight: Bool) -> some View {
        HStack(spacing: 2 * panelScale) {
            ForEach(tabs, id: \.tab) { item in
                CardTab(
                    symbol: Self.symbol(item.tab), title: item.title, isNamed: named.map { $0 || item.tab == selection } ?? false, isOn: item.tab == selection, isTight: isTight,
                    showsDot: page(item.tab).map { PanelPageTabs.showsDot($0) } ?? false, springsOpen: item.tab == .page(nil) && selection != .page(nil),
                    hint: hint(item.tab)
                ) { open(item.tab) }
            }
        }
        .fixedSize()
        .accessibilityElement(children: .contain)
    }

    /// nil for Usage; Fleet is `.some(nil)`.
    private func page(_ tab: Tab) -> AuxPage?? {
        if case .page(let page) = tab { .some(page) } else { nil }
    }

    private func hint(_ tab: Tab) -> String? {
        guard case .page(let page) = tab else { return nil }
        return PanelPageTabs.shortcutNumber(for: page).map { String(localized: "Control-\($0)") }
    }

    private func step(_ by: Int, _ tabs: [Tab]) -> KeyPress.Result {
        guard isFocused, let selection, let index = tabs.firstIndex(of: selection) else { return .ignored }
        let target = tabs[min(max(index + by, 0), tabs.count - 1)]
        if target != selection { open(target) }
        return .handled
    }

    @ViewBuilder
    private func trailing(short: Bool) -> some View {
        let waiting = members.filter { $0.mood == .needsYou && $0.id != openMember }
        if isHome || waiting.isEmpty {
            if !short, let summary = Self.summary(members.map(\.mood)) {
                Text(summary)
                    .panelFont(size: 11, weight: .medium)
                    .foregroundColor(TerminalColors.dimmedText)
                    .lineLimit(1)
                    .fixedSize()
            }
        } else if let first = waiting.min(by: { ($0.waitingSince ?? .distantFuture) < ($1.waitingSince ?? .distantFuture) }) {
            Button { openConversation(first.id) } label: {
                HStack(spacing: 5 * panelScale) {
                    HomeCreature(member: first, size: 15)
                    Text(short ? "\(waiting.count)" : "\(waiting.count) \(PetMood.needsYou.label)")
                        .panelFont(size: 12, weight: .semibold)
                        .foregroundColor(ThemeStore.shared.resolved.palette.needsYouInk)
                        .lineLimit(1)
                }
                .fixedSize()
                .frame(minHeight: 28 * panelScale)
                .contentShape(Rectangle())
            }
            .buttonStyle(PressableButtonStyle())
            .help(first.title)
            .accessibilityLabel("\(waiting.count) \(PetMood.needsYou.label)")
        }
    }

    /// "1 needs you, 2 busy"; nil with nobody about.
    static func summary(_ moods: [PetMood]) -> String? {
        let counts = [PetMood.needsYou, .working, .idle, .asleep].compactMap { mood -> String? in
            let count = moods.filter { $0 == mood }.count
            return count == 0 ? nil : "\(count) \(mood.label)"
        }
        return counts.isEmpty ? nil : counts.joined(separator: ", ")
    }
}

private struct CardTab: View {
    let symbol: String
    let title: String
    let isNamed: Bool
    let isOn: Bool
    /// At Expanded seven names only just fit.
    let isTight: Bool
    let showsDot: Bool
    let springsOpen: Bool
    let hint: String?
    let action: () -> Void
    @Environment(\.panelScale) private var panelScale
    @State private var isHovered = false
    @State private var spring: Task<Void, Never>?

    var body: some View {
        let theme = ThemeStore.shared.resolved
        let palette = theme.palette
        Button(action: action) {
            HStack(spacing: (isTight ? 4 : 6) * panelScale) {
                Image(systemName: symbol).panelIcon(size: 13, weight: .medium)
                if isNamed { Text(title).panelFont(size: 12, weight: .semibold).lineLimit(1) }
                if showsDot { Circle().fill(NightPalette.glowInk).frame(width: 5 * panelScale, height: 5 * panelScale) }
            }
            .foregroundColor(isOn || isHovered ? palette.inkPrimary : palette.inkSecondary)
            .padding(.horizontal, (isTight ? 6 : 9) * panelScale)
            .frame(minWidth: (isTight ? 28 : 32) * panelScale)
            .frame(height: 28 * panelScale)
            .background(isOn ? palette.well : .clear, in: RoundedRectangle(cornerRadius: themedRadius(9) * panelScale, style: .continuous))
            .contentShape(Rectangle())
        }
        .buttonStyle(PressableButtonStyle())
        .onHover { isHovered = $0 }
        // A dragged file dwelling on Fleet opens it, as a Dock folder does.
        .dropDestination(for: URL.self) { _, _ in false } isTargeted: { isOver in
            spring?.cancel()
            guard isOver, springsOpen else { return }
            spring = Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(400))
                if !Task.isCancelled { action() }
            }
        }
        .accessibilityLabel(title)
        .accessibilityHint(hint ?? "")
        .accessibilityValue(showsDot ? String(localized: "new") : "")
        .accessibilityAddTraits(isOn ? .isSelected : [])
        .help(hint.map { "\(title), \($0)" } ?? title)
    }
}

/// What the pages measured. An object, not view state: a page can measure itself several times in one frame, and state written
/// then can't be read back until the frame ends. By page, because one that is fading out still measures itself.
@MainActor @Observable
final class CardPageHeights {
    var tabRow: CGFloat = 0
    var pages: [String: CGFloat] = [:]

    func total(for pageId: String) -> CGFloat? { pages[pageId].map { $0 + tabRow } }
}
