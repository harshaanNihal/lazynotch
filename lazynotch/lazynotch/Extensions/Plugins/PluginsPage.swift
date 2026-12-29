import SwiftUI

/// The Tools tab: a card for each plugin that is on.
struct PluginsPage: View {
    var store: PluginStore = .shared
    @Environment(\.panelScale) private var panelScale
    @Environment(\.cardPage) private var cardPage

    var body: some View {
        let theme = ThemeStore.shared.resolved
        let gap = theme.material.gap * panelScale
        let plugins = store.active
        let isWide = theme.size != .normal && plugins.count > 1
        Group {
            if cardPage == nil {
                ScrollView(showsIndicators: false) { columns(plugins, count: 1, gap: gap) }
            } else {
                columns(plugins, count: isWide ? 2 : 1, gap: gap)
            }
        }
        .frame(maxWidth: .infinity, alignment: .topLeading)
        .onAppear { store.opened() }
    }

    private func columns(_ plugins: [PluginLibrary.Installed], count: Int, gap: CGFloat) -> some View {
        HStack(alignment: .top, spacing: gap) {
            ForEach(0..<count, id: \.self) { column in
                VStack(spacing: gap) {
                    ForEach(plugins.enumerated().filter { $0.offset % count == column }.map(\.element)) { PluginCard(plugin: $0, store: store) }
                }
                .frame(maxWidth: .infinity)
            }
        }
    }
}

private struct PluginCard: View {
    let plugin: PluginLibrary.Installed
    let store: PluginStore
    @State private var typed: [String: String] = [:]
    @Environment(\.panelScale) private var panelScale

    var body: some View {
        let items = store.memories[plugin.id]?.items ?? []
        let isRunning = store.running.contains(plugin.id)
        VStack(alignment: .leading, spacing: 8 * panelScale) {
            HStack(spacing: 7 * panelScale) {
                Image(systemName: plugin.file.icon).panelIcon(size: 12, weight: .medium).foregroundColor(TerminalColors.secondaryText).accessibilityHidden(true)
                Text(verbatim: plugin.file.name).panelFont(size: 13, weight: .semibold).foregroundColor(TerminalColors.primaryText).accessibilityAddTraits(.isHeader)
                Spacer(minLength: 0)
            }
            ForEach(Array(Self.groups(items).enumerated()), id: \.offset) { _, group in
                if case .button = group[0] {
                    SegmentFlow(spacing: 14 * panelScale, expands: false) { ForEach(Array(group.enumerated()), id: \.offset) { _, item in view(item) } }
                } else {
                    view(group[0])
                }
            }
            if let problem = store.problems[plugin.id] {
                Text(verbatim: problem).panelFont(size: 11).foregroundColor(TerminalColors.secondaryText).fixedSize(horizontal: false, vertical: true)
                PanelTextAction(title: "Try again", role: .quiet, size: .small) { store.run(plugin.id) }
            } else if items.isEmpty, isRunning {
                Text("Loading…").panelFont(size: 11).foregroundColor(TerminalColors.secondaryText)
            }
        }
        .frame(maxWidth: .infinity, alignment: .topLeading)
        .modifier(HomeCard(radius: 18, padding: 15))
        .accessibilityElement(children: .contain)
    }

    /// Buttons that follow each other share a line.
    static func groups(_ items: [PluginItem]) -> [[PluginItem]] {
        items.reduce(into: []) { groups, item in
            if case .button = item, case .button? = groups.last?.first { groups[groups.count - 1].append(item) } else { groups.append([item]) }
        }
    }

    /// A plugin's words stay as it wrote them: no Markdown, no links, no look in the app's own translations.
    @ViewBuilder
    private func view(_ item: PluginItem) -> some View {
        switch item {
        case .text(let text, .big):
            Text(verbatim: text).cardHeadline().textSelection(.enabled).fixedSize(horizontal: false, vertical: true)
        case .text(let text, let style):
            Text(verbatim: text).panelFont(size: style == .note ? 11 : 12)
                .foregroundColor(style == .note ? TerminalColors.secondaryText : TerminalColors.primaryText)
                .textSelection(.enabled).fixedSize(horizontal: false, vertical: true)
        case .row(let title, let value, let symbol):
            HStack(spacing: 7 * panelScale) {
                if let symbol, NSImage(systemSymbolName: symbol, accessibilityDescription: nil) != nil {
                    Image(systemName: symbol).panelIcon(size: 12).foregroundColor(TerminalColors.secondaryText).frame(width: 18 * panelScale).accessibilityHidden(true)
                }
                Text(verbatim: title).foregroundColor(TerminalColors.secondaryText)
                Spacer(minLength: 8 * panelScale)
                Text(verbatim: value).foregroundColor(TerminalColors.primaryText).textSelection(.enabled)
            }
            .panelFont(size: 12) { $0.monospacedDigit() }
            .accessibilityElement(children: .combine)
        case .button(let title, let id):
            Button { store.run(plugin.id, .init(kind: "press", id: id)) } label: {
                PanelTextActionLabel(title: "", role: .quiet, size: .small, verbatim: title, trailing: { EmptyView() })
            }
            .buttonStyle(PressableButtonStyle())
            .accessibilityLabel(Text(verbatim: title))
        case .field(let title, let id):
            let text = Binding(get: { typed[id] ?? "" }, set: { typed[id] = String($0.prefix(300)) })
            TextField("", text: text)
                .textFieldStyle(.plain)
                .panelFont(size: 12)
                .foregroundColor(TerminalColors.primaryText)
                .overlay(alignment: .leading) {
                    if text.wrappedValue.isEmpty {
                        Text(verbatim: title).panelFont(size: 12).foregroundColor(TerminalColors.secondaryText).lineLimit(1).allowsHitTesting(false).accessibilityHidden(true)
                    }
                }
                .padding(.horizontal, 9 * panelScale)
                .frame(minHeight: 28 * panelScale)
                .cardSink(radius: 8 * panelScale)
                .accessibilityLabel(Text(verbatim: title))
                .onSubmit {
                    guard !text.wrappedValue.trimmingCharacters(in: .whitespaces).isEmpty else { return }
                    store.run(plugin.id, .init(kind: "enter", id: id, value: text.wrappedValue))
                    typed[id] = nil
                }
        }
    }
}
