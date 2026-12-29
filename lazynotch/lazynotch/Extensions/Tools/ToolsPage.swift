import SwiftUI

/// One card on the Tools page.
struct ToolCard: Identifiable {
    let id: String
    let view: AnyView
}

/// The Tools tab: Search across the top, then a card for each tool that is on and one for each plugin.
struct ToolsPage: View {
    @AppStorage(ExtensionID.search.key) private var search = false
    @AppStorage(ExtensionID.controls.key) private var controls = false
    @AppStorage(ExtensionID.timers.key) private var timers = false
    @AppStorage(ExtensionID.clipboard.key) private var clipboard = false
    @AppStorage(ExtensionID.system.key) private var system = false
    @AppStorage(ExtensionID.quickTools.key) private var quickTools = false
    @AppStorage(Extensions.pluginsOnKey) private var plugins = ""
    @Environment(\.panelScale) private var panelScale
    @Environment(\.cardPage) private var cardPage

    /// In an order that also keeps two columns about as tall as each other.
    private var cards: [ToolCard] {
        var cards: [ToolCard] = []
        if controls { cards.append(ToolCard(id: "controls", view: AnyView(ControlsCard()))) }
        if timers { cards.append(ToolCard(id: "timers", view: AnyView(TimersCard()))) }
        if clipboard { cards.append(ToolCard(id: "clipboard", view: AnyView(ClipboardCard()))) }
        if quickTools { cards.append(ToolCard(id: "quickTools", view: AnyView(QuickToolsCard()))) }
        if system { cards.append(ToolCard(id: "system", view: AnyView(SystemCard()))) }
        return cards + (plugins.isEmpty ? [] : Extensions.pluginCards())
    }

    var body: some View {
        Group {
            if cardPage == nil {
                ScrollView(showsIndicators: false) { page }
            } else {
                page
            }
        }
        .frame(maxWidth: .infinity, alignment: .topLeading)
        .onAppear { if !plugins.isEmpty { Extensions.pluginsOpened() } }
    }

    private var page: some View {
        let theme = ThemeStore.shared.resolved
        let gap = theme.material.gap * panelScale
        let cards = cards
        let count = theme.size != .normal && cards.count > 1 ? 2 : 1
        return VStack(spacing: gap) {
            if search { SearchCard() }
            HStack(alignment: .top, spacing: gap) {
                ForEach(0..<count, id: \.self) { column in
                    VStack(spacing: gap) {
                        ForEach(cards.enumerated().filter { $0.offset % count == column }.map(\.element)) { $0.view }
                    }
                    .frame(maxWidth: .infinity)
                }
            }
        }
    }
}

/// A tool's card: its name, what belongs beside it, and the tool.
struct ToolFrame<Trailing: View, Content: View>: View {
    let title: LocalizedStringKey
    let icon: String
    @ViewBuilder let trailing: () -> Trailing
    @ViewBuilder let content: () -> Content
    @Environment(\.panelScale) private var panelScale

    var body: some View {
        VStack(alignment: .leading, spacing: 8 * panelScale) {
            HStack(spacing: 7 * panelScale) {
                Image(systemName: icon).panelIcon(size: 12, weight: .medium).foregroundColor(TerminalColors.secondaryText).accessibilityHidden(true)
                Text(title).panelFont(size: 13, weight: .semibold).foregroundColor(TerminalColors.primaryText).accessibilityAddTraits(.isHeader)
                Spacer(minLength: 0)
                trailing()
            }
            content()
        }
        .frame(maxWidth: .infinity, alignment: .topLeading)
        .modifier(HomeCard(radius: 18, padding: 15))
        .accessibilityElement(children: .contain)
    }
}

/// A one-line field sunk into a tool's card.
struct ToolField: View {
    let prompt: LocalizedStringKey
    @Binding var text: String
    var icon: String?
    @Environment(\.panelScale) private var panelScale

    var body: some View {
        HStack(spacing: 7 * panelScale) {
            if let icon { Image(systemName: icon).panelIcon(size: 11, weight: .medium).foregroundColor(TerminalColors.secondaryText).accessibilityHidden(true) }
            TextField("", text: $text)
                .textFieldStyle(.plain)
                .panelFont(size: 12)
                .foregroundColor(TerminalColors.primaryText)
                .overlay(alignment: .leading) {
                    if text.isEmpty {
                        Text(prompt).panelFont(size: 12).foregroundColor(TerminalColors.secondaryText).lineLimit(1).allowsHitTesting(false).accessibilityHidden(true)
                    }
                }
                .accessibilityLabel(Text(prompt))
            if !text.isEmpty {
                ToolIconButton(symbol: "xmark.circle.fill", label: String(localized: "Clear")) { text = "" }
            }
        }
        .padding(.leading, 9 * panelScale)
        .padding(.trailing, (text.isEmpty ? 9 : 3) * panelScale)
        .frame(minHeight: 28 * panelScale)
        .cardSink(radius: 8 * panelScale)
    }
}

/// An icon with a 24 pt target.
struct ToolIconButton: View {
    let symbol: String
    let label: String
    var isOn = false
    let action: () -> Void
    @Environment(\.panelScale) private var panelScale

    var body: some View {
        Button(action: action) {
            Image(systemName: symbol)
                .panelIcon(size: 11, weight: .medium)
                .foregroundColor(isOn ? NightPalette.glowInk : TerminalColors.secondaryText)
                .frame(width: 24 * panelScale, height: 24 * panelScale)
                .contentShape(Rectangle())
        }
        .buttonStyle(PressableButtonStyle())
        .help(label)
        .accessibilityLabel(label)
    }
}

/// A quiet line of words in a tool's card.
struct ToolNote: View {
    let text: Text
    init(_ text: Text) { self.text = text }

    var body: some View {
        text.panelFont(size: 11).foregroundColor(TerminalColors.secondaryText).fixedSize(horizontal: false, vertical: true)
    }
}

/// Words beside the closed notch from a tool. Grey, never amber: a tool is not an agent that needs you.
@MainActor
enum ToolReadout {
    static let prefix = "tool:"

    static func show(_ id: String, name: String, _ line: String, dwell: TimeInterval = 5) {
        EarReadoutController.shared.offer(EarReadout(sessionId: prefix + id, name: name, status: .quiet, ask: line, dwell: dwell, now: Date()))
    }
}
