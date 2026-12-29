import AppKit
import SwiftUI

/// Find an app or a file: type, move with the arrows, Return opens it.
struct SearchCard: View {
    private let search = ToolSearch.shared
    @State private var text = CaptureMode.isOn && ProcessInfo.processInfo.environment["NOTCHFLY_TOUR_SEARCH"] != nil ? "cal" : ""
    @State private var selected = 0
    @FocusState private var isFocused: Bool
    @Environment(\.panelScale) private var panelScale

    var body: some View {
        let hits = search.hits
        VStack(alignment: .leading, spacing: 6 * panelScale) {
            ToolField(prompt: "Find an app or a file", text: $text, icon: "magnifyingglass")
                .focused($isFocused)
                .onSubmit { if hits.indices.contains(selected) { open(hits[selected]) } }
                .onKeyPress(.downArrow) { move(1, in: hits.count) }
                .onKeyPress(.upArrow) { move(-1, in: hits.count) }
            if !hits.isEmpty {
                VStack(spacing: 0) {
                    ForEach(Array(hits.enumerated()), id: \.element.id) { index, hit in
                        SearchRow(hit: hit, isSelected: index == selected) { open(hit) }
                    }
                }
                .padding(.horizontal, -7 * panelScale)
            }
        }
        .modifier(HomeCard(radius: 18, padding: 12))
        .onAppear {
            search.look(for: text)
            // The page's one field worth typing in at once; the panel is key only when it was opened by hand or shortcut.
            isFocused = true
        }
        .onDisappear { search.look(for: "") }
        .onChange(of: text) {
            selected = 0
            search.look(for: text)
        }
        .onChange(of: hits.count) { if selected >= hits.count { selected = 0 } }
    }

    private func move(_ by: Int, in count: Int) -> KeyPress.Result {
        guard count > 0 else { return .ignored }
        selected = min(max(selected + by, 0), count - 1)
        return .handled
    }

    private func open(_ hit: ToolSearch.Hit) {
        NSWorkspace.shared.open(hit.url)
        text = ""
        if !NotchPanelManager.shared.isPinned { NotchPanelManager.shared.collapse() }
    }
}

private struct SearchRow: View {
    let hit: ToolSearch.Hit
    let isSelected: Bool
    let open: () -> Void
    @State private var isHovered = false
    @Environment(\.panelScale) private var panelScale

    var body: some View {
        Button(action: open) {
            HStack(spacing: 8 * panelScale) {
                Image(nsImage: NSWorkspace.shared.icon(forFile: hit.url.path)).resizable().frame(width: 18 * panelScale, height: 18 * panelScale).accessibilityHidden(true)
                Text(verbatim: hit.name).panelFont(size: 12, weight: .medium).foregroundColor(TerminalColors.primaryText).lineLimit(1).truncationMode(.middle).layoutPriority(1)
                Spacer(minLength: 8 * panelScale)
                Text(verbatim: hit.place).panelFont(size: 11).foregroundColor(TerminalColors.secondaryText).lineLimit(1).truncationMode(.head)
            }
            .padding(.horizontal, 7 * panelScale)
            .frame(minHeight: 26 * panelScale)
            .background(RoundedRectangle(cornerRadius: themedRadius(6 * panelScale), style: .continuous).fill(isSelected || isHovered ? cardLift : .clear))
            .contentShape(Rectangle())
        }
        .buttonStyle(PressableButtonStyle())
        .onHover { isHovered = $0 }
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .contextMenu { Button("Show in Finder") { NSWorkspace.shared.activateFileViewerSelecting([hit.url]) } }
        .accessibilityAction(named: Text("Show in Finder")) { NSWorkspace.shared.activateFileViewerSelecting([hit.url]) }
    }
}
