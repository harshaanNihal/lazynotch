import SwiftUI

/// Claude sessions that have ended: pinned ones first, then the newest. A click goes on with one.
struct PastSessionsView: View {
    @Bindable var store: DispatchStore
    @State private var showsAll = false
    @State private var isPickingFolder = false
    @Environment(\.panelScale) private var panelScale

    private static let short = 5

    static func ordered(_ sessions: [PastSession], pinned: Set<String>, folder: URL?) -> [PastSession] {
        let shown = sessions.filter { folder == nil || $0.directory == folder }
        return shown.filter { pinned.contains($0.id) } + shown.filter { !pinned.contains($0.id) }
    }

    var body: some View {
        let sessions = Self.ordered(store.pastSessions, pinned: store.pinnedSessions, folder: store.pastFolder)
        let shown = showsAll ? sessions : Array(sessions.prefix(max(Self.short, sessions.count { store.pinnedSessions.contains($0.id) })))
        VStack(alignment: .leading, spacing: 4 * panelScale) {
            HStack(spacing: 8 * panelScale) {
                Text("Earlier sessions")
                    .panelFont(size: 13, weight: .semibold)
                    .foregroundColor(TerminalColors.primaryText)
                    .fixedSize()
                    .accessibilityAddTraits(.isHeader)
                Spacer(minLength: 0)
                folderButton
            }
            if let note = store.resumeNote {
                Text(note.text)
                    .panelFont(size: 11)
                    .foregroundColor(note.isError ? TerminalColors.red : TerminalColors.secondaryText)
                    .fixedSize(horizontal: false, vertical: true)
            }
            VStack(alignment: .leading, spacing: 2 * panelScale) {
                ForEach(shown) { session in
                    PastSessionRow(session: session, isPinned: store.pinnedSessions.contains(session.id), pin: { store.togglePin(session) }) {
                        store.resume(session)
                    }
                    .disabled(store.isResuming)
                }
            }
            .padding(.horizontal, -8 * panelScale)
            if sessions.count > shown.count || showsAll && sessions.count > Self.short {
                PanelTextAction(title: showsAll ? "Show fewer" : "Show all", role: .quiet, size: .small) { showsAll.toggle() }
            }
        }
    }

    private var folderButton: some View {
        let folders = store.pastSessions.map(\.directory).reduce(into: [URL]()) { if !$0.contains($1) { $0.append($1) } }
        let name = store.pastFolder.map { DispatchStore.chipName(for: $0, among: folders) } ?? String(localized: "All folders")
        return Button { isPickingFolder.toggle() } label: {
            HStack(spacing: 4 * panelScale) {
                Text(name).panelFont(size: 11, weight: .medium).lineLimit(1).truncationMode(.middle)
                Image(systemName: "chevron.down").panelIcon(size: 8, weight: .semibold)
            }
            .foregroundColor(TerminalColors.secondaryText)
            .frame(minHeight: 24 * panelScale)
            .contentShape(Rectangle())
        }
        .buttonStyle(PressableButtonStyle())
        .accessibilityLabel(Text(verbatim: "\(String(localized: "Folder")), \(name)"))
        .popover(isPresented: $isPickingFolder, arrowEdge: .bottom) {
            ScrollView {
                VStack(alignment: .leading, spacing: 2 * panelScale) {
                    FolderRow(path: String(localized: "All folders"), isPath: false, mood: nil, isSelected: store.pastFolder == nil) { pick(nil) }
                    ForEach(folders, id: \.self) { folder in
                        FolderRow(path: SetupState.abbreviatingHome(folder), mood: nil, isSelected: store.pastFolder == folder) { pick(folder) }
                    }
                }
                .padding(6 * panelScale)
            }
            .frame(minWidth: 240 * panelScale, maxHeight: 260 * panelScale)
        }
    }

    private func pick(_ folder: URL?) {
        store.pastFolder = folder
        isPickingFolder = false
    }
}

private struct PastSessionRow: View {
    let session: PastSession
    let isPinned: Bool
    let pin: () -> Void
    let open: () -> Void
    @State private var isHovered = false
    @Environment(\.panelScale) private var panelScale

    var body: some View {
        HStack(spacing: 0) {
            Button(action: open) {
                VStack(alignment: .leading, spacing: 1 * panelScale) {
                    Text(session.title)
                        .panelFont(size: 12, weight: .medium)
                        .foregroundColor(TerminalColors.primaryText)
                        .lineLimit(1)
                    HStack(spacing: 4 * panelScale) {
                        Text(session.directory.lastPathComponent).lineLimit(1).truncationMode(.middle)
                        Text(verbatim: "·")
                        Text(session.lastUsed, format: .relative(presentation: .numeric, unitsStyle: .narrow)).fixedSize()
                    }
                    .panelFont(size: 11)
                    .foregroundColor(TerminalColors.secondaryText)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.leading, 8 * panelScale)
                .padding(.vertical, 5 * panelScale)
                .contentShape(Rectangle())
            }
            .help(String(localized: "Go on with this session"))
            .accessibilityElement(children: .combine)
            Button(action: pin) {
                Image(systemName: isPinned ? "pin.fill" : "pin")
                    .panelIcon(size: 11, weight: .medium)
                    .foregroundColor(isPinned ? TerminalColors.primaryText : TerminalColors.secondaryText)
                    .frame(width: 32 * panelScale, height: 32 * panelScale)
                    .contentShape(Rectangle())
            }
            // Always there for the keyboard and VoiceOver; only drawn when it says something.
            .opacity(isPinned || isHovered ? 1 : 0.35)
            .help(isPinned ? String(localized: "Unpin") : String(localized: "Pin"))
            .accessibilityLabel(isPinned ? String(localized: "Unpin") : String(localized: "Pin"))
        }
        .buttonStyle(PressableButtonStyle())
        .background(RoundedRectangle(cornerRadius: themedRadius(8 * panelScale), style: .continuous).fill(isHovered ? TerminalColors.hoverBackground : .clear))
        .onHover { isHovered = $0 }
    }
}
