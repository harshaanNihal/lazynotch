import SwiftUI

/// Settings › Theme › Browse: the store's themes, drawn live from their files.
struct ThemeBrowseView: View {
    private let browser = ThemeBrowser.shared
    /// As in the gallery: the cards of a row share the taller one's height, so their buttons line up.
    @State private var bodyHeights: [String: CGFloat] = [:]
    @Environment(\.panelScale) private var panelScale
    private let columns = [GridItem(.flexible(), spacing: 8, alignment: .top), GridItem(.flexible(), spacing: 8, alignment: .top)]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: SettingsLayout.sectionSpacing) {
                note
                LazyVGrid(columns: columns, spacing: 12) {
                    let ids = browser.items.map(\.id)
                    ForEach(Array(browser.items.enumerated()), id: \.element.id) { index, item in
                        ThemeStoreCard(
                            item: item,
                            minBodyHeight: ThemesSettingsView.rowBodyHeight(index: index, ids: ids, heights: bodyHeights),
                            onBodyHeight: { bodyHeights[item.id] = $0 }
                        )
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .topLeading)
        }
        .contentMargins(.bottom, 12 * panelScale, for: .scrollContent)
        .contentMargins(.top, 10 * panelScale, for: .scrollContent)
        .panelScrollFade(scale: panelScale)
        .task { await browser.load() }
    }

    private var note: some View {
        VStack(alignment: .leading, spacing: 2) {
            Group {
                if browser.isLoading {
                    Text("Looking in the store…")
                } else if browser.catalogue?.unreachable != nil {
                    Text("The store can't be reached. These themes came with lazyNotch, so you can add them offline.")
                } else {
                    Text("Themes from the store on GitHub. lazyNotch only looks there when you open this page.")
                }
            }
            .panelFont(size: 11)
            .foregroundColor(TerminalColors.secondaryText)
            .fixedSize(horizontal: false, vertical: true)
            if let problem = browser.problem {
                Text(verbatim: problem)
                    .panelFont(size: 11)
                    .foregroundColor(TerminalColors.red)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if !browser.isLoading {
                PanelTextAction(title: "Look again", icon: "arrow.clockwise", role: .quiet, size: .small) { Task { await browser.load(again: true) } }
                    .frame(minHeight: 24 * panelScale)
            }
        }
    }
}

private struct ThemeStoreCard: View {
    let item: ThemeBrowser.Item
    let minBodyHeight: CGFloat
    let onBodyHeight: (CGFloat) -> Void
    private let browser = ThemeBrowser.shared
    @Environment(\.panelScale) private var panelScale

    private var name: String { item.pack.displayName }

    var body: some View {
        let isAdded = ThemeLibrary.shared.installed.contains { $0.id == item.id }
        VStack(alignment: .leading, spacing: 4) {
            ThemePackCard(
                name: name,
                moments: String(localized: "By \(item.entry.theme.author)", comment: "Who made a theme."),
                theme: .resolve(pack: item.pack, overrides: ThemeOverrides()),
                isSelected: false,
                minBodyHeight: minBodyHeight,
                onBodyHeight: onBodyHeight
            )
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(name)
            .accessibilityValue(item.pack.momentsLabel)
            .help(item.pack.momentsLabel)
            HStack(spacing: 10) {
                if browser.busyId == item.id {
                    Text("Adding…").panelFont(size: 11).foregroundColor(TerminalColors.secondaryText)
                } else if isAdded {
                    if browser.hasUpdate(item.id) {
                        PanelTextAction(title: "Update", role: .alive, size: .small, accessibilityLabel: String(localized: "Update \(name)")) { Task { await browser.add(item.id) } }
                    } else if ThemeStore.shared.packId == item.id {
                        Text("In use").panelFont(size: 11).foregroundColor(TerminalColors.secondaryText)
                    } else {
                        PanelTextAction(title: "Use", role: .alive, size: .small, accessibilityLabel: String(localized: "Use \(name)")) {
                            if let pack = ThemePack.pack(id: item.id) { ThemeStore.shared.select(pack) }
                        }
                    }
                    Spacer(minLength: 0)
                    PanelTextAction(title: "Remove", role: .quiet, size: .small, accessibilityLabel: String(localized: "Remove \(name)")) { browser.remove(item.id) }
                } else {
                    PanelTextAction(title: "Add", icon: "plus", role: .alive, size: .small, accessibilityLabel: String(localized: "Add \(name)")) { Task { await browser.add(item.id) } }
                }
            }
            .frame(maxWidth: .infinity, minHeight: 24 * panelScale, alignment: .leading)
            .disabled(browser.busyId != nil)
        }
    }
}

/// Settings › General: puts the `lazynotch` command where a terminal finds it.
struct CommandLineToolRow: View {
    @State private var place = CommandLineTool.installed()
    @State private var problem: String?

    var body: some View {
        SettingsRowView(icon: "terminal", title: "The lazynotch command") {
            PanelTextAction(title: place == nil ? "Install" : "Remove", role: place == nil ? .normal : .quiet, size: .small) {
                do {
                    if place == nil { place = try CommandLineTool.install() } else { try CommandLineTool.remove(); place = nil }
                    problem = nil
                } catch { problem = error.localizedDescription }
            }
        }
        SettingsHint("Add, change and make themes and plugins from a terminal.")
        if let problem { SettingsHint(LocalizedStringKey(problem)) }
    }
}
