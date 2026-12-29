import AppKit
import SwiftUI

/// What was copied lately, newest first: type to search, click to copy again.
struct ClipboardCard: View {
    private let history = ClipboardHistory.shared
    @State private var query = ""
    @State private var showsAll = false
    @State private var copied: String?
    @Environment(\.panelScale) private var panelScale

    static let shown = 5

    /// Entries holding every word that was typed.
    static func matches(_ entries: [String], _ query: String) -> [String] {
        let words = query.split(whereSeparator: \.isWhitespace)
        guard !words.isEmpty else { return entries }
        return entries.filter { entry in words.allSatisfy { entry.localizedStandardContains($0) } }
    }

    var body: some View {
        let found = Self.matches(history.entries, query)
        ToolFrame(title: "Clipboard", icon: "doc.on.clipboard", trailing: {
            if !history.entries.isEmpty { PanelTextAction(title: "Clear", role: .quiet, size: .small) { history.clear() } }
        }) {
            if history.entries.isEmpty {
                ToolNote(Text("What you copy shows here. Passwords are left out, and nothing is saved to disk."))
            } else {
                ToolField(prompt: "Search what you copied", text: $query, icon: "magnifyingglass")
                if found.isEmpty { ToolNote(Text("Nothing copied matches.")) }
                VStack(spacing: 0) {
                    // By place: an entry can be a megabyte, too much to hash each time.
                    ForEach(Array((showsAll ? found : Array(found.prefix(Self.shown))).enumerated()), id: \.offset) { _, entry in
                        ClipboardRow(entry: entry, isCopied: copied == entry, forget: { history.forget(entry) }) { copy(entry) }
                    }
                }
                .padding(.horizontal, -8 * panelScale)
                if found.count > Self.shown {
                    PanelTextAction(title: showsAll ? "Show fewer" : "Show all \(found.count)", role: .quiet, size: .small) { showsAll.toggle() }
                }
            }
        }
    }

    private func copy(_ entry: String) {
        NSPasteboard.general.clearContents()
        guard NSPasteboard.general.setString(entry, forType: .string) else { return }
        copied = entry
        AccessibilityNotification.Announcement(String(localized: "Copied")).post()
        Task {
            try? await Task.sleep(for: .seconds(1.5))
            if copied == entry { copied = nil }
        }
    }
}

private struct ClipboardRow: View {
    let entry: String
    let isCopied: Bool
    let forget: () -> Void
    let copy: () -> Void
    @State private var isHovered = false
    @Environment(\.panelScale) private var panelScale

    var body: some View {
        Button(action: copy) {
            HStack(spacing: 8 * panelScale) {
                Text(verbatim: String(entry.prefix(200)).split(whereSeparator: \.isWhitespace).joined(separator: " "))
                    .panelFont(size: 12)
                    .foregroundColor(TerminalColors.primaryText)
                    .lineLimit(1)
                Spacer(minLength: 0)
                if isCopied { Text("Copied").panelFont(size: 11).foregroundColor(NightPalette.glowInk) }
            }
            .padding(.horizontal, 8 * panelScale)
            .frame(minHeight: 26 * panelScale)
            .background(RoundedRectangle(cornerRadius: themedRadius(6 * panelScale), style: .continuous).fill(isHovered ? cardLift : .clear))
            .contentShape(Rectangle())
        }
        .buttonStyle(PressableButtonStyle())
        .onHover { isHovered = $0 }
        .help(String(entry.prefix(600)))
        .accessibilityHint(Text("Copies it again"))
        .contextMenu { Button("Remove", action: forget) }
        .accessibilityAction(named: Text("Remove"), forget)
    }
}
