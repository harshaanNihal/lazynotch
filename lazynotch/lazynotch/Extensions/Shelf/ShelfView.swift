import SwiftUI
import UniformTypeIdentifiers

/// The Shelf tab: kept files as tiles. Everything a drag does here also has a button.
struct ShelfView: View {
    var store: ShelfStore = .shared
    /// What a tile last had to say: a missing file, or how a send went.
    @State private var notes: [ShelfItem.ID: String] = [:]
    @Environment(\.panelScale) private var panelScale
    @Environment(\.cardPage) private var cardPage

    var body: some View {
        // Read here, so the menus follow agents starting and finishing work.
        let agents = store.items.isEmpty ? [] : ShelfActions.restingAgents()
        return Group {
            if cardPage == nil {
                VStack(alignment: .leading, spacing: 10 * panelScale) {
                    header
                    if store.couldNotReadList { unreadNote }
                    if store.items.isEmpty {
                        emptyHint
                    } else {
                        ScrollView(showsIndicators: false) {
                            grid(Array(repeating: GridItem(.flexible(), spacing: 12 * panelScale, alignment: .top), count: 4), agents: agents)
                        }
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            } else {
                CardSplit(hasSide: store.couldNotReadList) {
                    VStack(alignment: .leading, spacing: 10 * panelScale) {
                        header
                        if store.items.isEmpty {
                            emptyHint
                        } else {
                            // As many columns as keep a tile's four actions apart.
                            grid([GridItem(.adaptive(minimum: 100 * panelScale), spacing: 8 * panelScale, alignment: .top)], agents: agents)
                        }
                    }
                } side: {
                    unreadNote.fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .contentShape(Rectangle())
        .dropDestination(for: URL.self) { urls, _ in store.add(urls) > 0 }
        .onAppear { notes = store.quietProblems() }
    }

    private var header: some View {
        HStack(alignment: .lastTextBaseline, spacing: 12 * panelScale) {
            if cardPage == nil {
                PanelHeadline(Self.headline(count: store.items.count))
            } else {
                Text(Self.headline(count: store.items.count)).cardHeadline()
            }
            Spacer(minLength: 0)
            PanelTextAction(title: "Add files…", role: .quiet, size: .small, action: chooseFiles)
            if !store.items.isEmpty {
                PanelTextAction(title: "Clear", role: .quiet, size: .small) { store.clear() }
            }
        }
    }

    private var unreadNote: some View {
        Text("Couldn't read all of the saved list. The old file is kept.")
            .panelFont(size: 11)
            .foregroundColor(TerminalColors.secondaryText)
    }

    private var emptyHint: some View {
        Text("Drag a file to the notch to keep it here.")
            .panelFont(size: 11)
            .foregroundColor(TerminalColors.secondaryText)
    }

    private func grid(_ columns: [GridItem], agents: [FlockMember]) -> some View {
        LazyVGrid(columns: columns, alignment: .leading, spacing: 12 * panelScale) {
            ForEach(store.items) { tile($0, agents: agents) }
        }
    }

    static func headline(count: Int) -> String {
        guard count > 0 else { return String(localized: "Nothing kept") }
        // Inflection ("1 file", "3 files") only works through an AttributedString.
        return String(AttributedString(localized: "^[\(count) file](inflect: true)").characters)
    }

    private func tile(_ item: ShelfItem, agents: [FlockMember]) -> some View {
        VStack(spacing: 3 * panelScale) {
            VStack(spacing: 3 * panelScale) {
                // The icon comes from the name alone, so opening the page touches no file.
                Image(nsImage: NSWorkspace.shared.icon(for: UTType(filenameExtension: (item.name as NSString).pathExtension) ?? .data))
                    .resizable()
                    .frame(width: 32 * panelScale, height: 32 * panelScale)
                    .accessibilityHidden(true)
                Text(verbatim: item.name)
                    .panelFont(size: 11, weight: .medium)
                    .foregroundColor(TerminalColors.primaryText)
                    .lineLimit(1)
                    .truncationMode(.middle)
                Group {
                    if let note = notes[item.id] {
                        Text(verbatim: note)
                    } else {
                        Text(item.added, format: .relative(presentation: .numeric, unitsStyle: .narrow))
                    }
                }
                .panelFont(size: 10)
                .foregroundColor(TerminalColors.secondaryText)
                .lineLimit(1)
            }
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
            .accessibilityElement(children: .combine)
            .help(item.name)
            .onDrag {
                guard let url = url(of: item) else { return NSItemProvider() }
                return NSItemProvider(object: url as NSURL)
            }
            HStack(spacing: cardPage == nil ? 8 * panelScale : 0) {
                Button { airDrop(item) } label: { actionIcon("dot.radiowaves.left.and.right") }
                    .help(String(localized: "AirDrop"))
                    .accessibilityLabel(String(localized: "AirDrop \(item.name)"))
                giveMenu(item, agents: agents)
                    .menuIndicator(.hidden)
                    .fixedSize()
                    .help(String(localized: "Give to an agent"))
                    .accessibilityLabel(String(localized: "Give \(item.name) to an agent"))
                Button { copy(item) } label: { actionIcon("doc.on.doc") }
                    .help(String(localized: "Copy"))
                    .accessibilityLabel(String(localized: "Copy \(item.name)"))
                Button { store.remove(item) } label: { actionIcon("xmark") }
                    .help(String(localized: "Remove from the Shelf"))
                    .accessibilityLabel(String(localized: "Remove \(item.name)"))
            }
            .buttonStyle(PressableButtonStyle())
            .panelIcon(size: 11, weight: .medium)
            .foregroundColor(TerminalColors.secondaryText)
        }
    }

    /// On cards each action gets a 24 pt target of its own.
    private func actionIcon(_ name: String) -> some View {
        let side = cardPage == nil ? nil : 24 * panelScale
        return Image(systemName: name).frame(width: side, height: side).contentShape(Rectangle())
    }

    @ViewBuilder
    private func giveMenu(_ item: ShelfItem, agents: [FlockMember]) -> some View {
        let menu = Menu {
            if agents.isEmpty { Text("No agent can take it now") }
            ForEach(agents) { agent in
                Button(agent.title) { give(item, to: agent) }
            }
        } label: { actionIcon("paperplane") }
        // A borderless menu ignores its label's frame.
        if cardPage == nil { menu.menuStyle(.borderlessButton) } else { menu.menuStyle(.button).buttonStyle(.plain) }
    }

    /// The file behind a tile, looked up because the user asked for it; a problem is written on the tile.
    private func url(of item: ShelfItem) -> URL? {
        let file = store.resolve(item)
        notes[item.id] = file.problem
        if case .at(let url) = file { return url }
        if let problem = file.problem { AccessibilityNotification.Announcement(problem).post() }
        return nil
    }

    /// The button for dragging a tile out: the file goes to the clipboard, ready to paste anywhere.
    private func copy(_ item: ShelfItem) {
        guard let url = url(of: item) else { return }
        NSPasteboard.general.clearContents()
        let message = NSPasteboard.general.writeObjects([url as NSURL]) ? String(localized: "Copied") : String(localized: "Couldn't copy")
        notes[item.id] = message
        AccessibilityNotification.Announcement(message).post()
    }

    private func airDrop(_ item: ShelfItem) {
        guard let url = url(of: item) else { return }
        if !ShelfActions.airDrop([url]) { notes[item.id] = String(localized: "Couldn't send") }
    }

    private func give(_ item: ShelfItem, to agent: FlockMember) {
        guard let url = url(of: item) else { return }
        Task {
            let message = await ShelfActions.give(url, toAgent: agent.id, name: agent.title)
            notes[item.id] = message
            AccessibilityNotification.Announcement(message).post()
        }
    }

    private func chooseFiles() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = true
        panel.allowsMultipleSelection = true
        // The notch panel floats above modal panels, so raise this one over it.
        panel.level = .mainMenu + 4
        NSApp.activate()
        if panel.runModal() == .OK { store.add(panel.urls) }
    }
}
