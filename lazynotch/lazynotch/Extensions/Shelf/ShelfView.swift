import SwiftUI
import UniformTypeIdentifiers

/// The Shelf tab: kept files as tiles. Everything a drag does here also has a button.
struct ShelfView: View {
    var store: ShelfStore = .shared
    /// What a tile last had to say: a missing file, or how a send went.
    @State private var notes: [ShelfItem.ID: String] = [:]
    @Environment(\.panelScale) private var panelScale

    var body: some View {
        // Read here, so the menus follow agents starting and finishing work.
        let agents = store.items.isEmpty ? [] : ShelfActions.restingAgents()
        return VStack(alignment: .leading, spacing: 10 * panelScale) {
            HStack(alignment: .lastTextBaseline, spacing: 12 * panelScale) {
                PanelHeadline(Self.headline(count: store.items.count))
                Spacer(minLength: 0)
                PanelTextAction(title: "Add files…", role: .quiet, size: .small, action: chooseFiles)
                if !store.items.isEmpty {
                    PanelTextAction(title: "Clear", role: .quiet, size: .small) { store.clear() }
                }
            }
            if store.couldNotReadList {
                Text("Couldn't read all of the saved list. The old file is kept.")
                    .panelFont(size: 11)
                    .foregroundColor(TerminalColors.secondaryText)
            }
            if store.items.isEmpty {
                Text("Drag a file to the notch to keep it here.")
                    .panelFont(size: 11)
                    .foregroundColor(TerminalColors.secondaryText)
            } else {
                ScrollView(showsIndicators: false) {
                    LazyVGrid(
                        columns: Array(repeating: GridItem(.flexible(), spacing: 12 * panelScale, alignment: .top), count: 4),
                        alignment: .leading,
                        spacing: 12 * panelScale
                    ) {
                        ForEach(store.items) { tile($0, agents: agents) }
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .contentShape(Rectangle())
        .dropDestination(for: URL.self) { urls, _ in store.add(urls) > 0 }
        .onAppear { notes = store.quietProblems() }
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
            HStack(spacing: 8 * panelScale) {
                Button { airDrop(item) } label: { Image(systemName: "dot.radiowaves.left.and.right") }
                    .help(String(localized: "AirDrop"))
                    .accessibilityLabel(String(localized: "AirDrop \(item.name)"))
                Menu {
                    if agents.isEmpty { Text("No agent can take it now") }
                    ForEach(agents) { agent in
                        Button(agent.title) { give(item, to: agent) }
                    }
                } label: { Image(systemName: "paperplane") }
                    .menuStyle(.borderlessButton)
                    .menuIndicator(.hidden)
                    .fixedSize()
                    .help(String(localized: "Give to an agent"))
                    .accessibilityLabel(String(localized: "Give \(item.name) to an agent"))
                Button { copy(item) } label: { Image(systemName: "doc.on.doc") }
                    .help(String(localized: "Copy"))
                    .accessibilityLabel(String(localized: "Copy \(item.name)"))
                Button { store.remove(item) } label: { Image(systemName: "xmark") }
                    .help(String(localized: "Remove from the Shelf"))
                    .accessibilityLabel(String(localized: "Remove \(item.name)"))
            }
            .buttonStyle(PressableButtonStyle())
            .panelIcon(size: 11, weight: .medium)
            .foregroundColor(TerminalColors.secondaryText)
        }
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
