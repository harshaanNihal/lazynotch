import AppKit
import SwiftUI

/// Settings › Providers › Check my setup: a summary, then one line per thing that has to work.
struct SetupCheckView: View {
    let rows: [SetupCheck.Row]
    let checkAgain: () -> Void
    let fix: (SetupCheck.Fix) -> Void
    var report: () -> String = { HookHealthService.shared.diagnosticsReport() }

    @State private var copied = false
    @Environment(\.panelScale) private var panelScale

    var body: some View {
        VStack(alignment: .leading, spacing: 8 * panelScale) {
            Text(summaryText)
                .panelFont(size: 12, tabular: true)
                .foregroundColor(TerminalColors.secondaryText)
                .fixedSize(horizontal: false, vertical: true)

            ScrollView {
                VStack(alignment: .leading, spacing: 8 * panelScale) {
                    ForEach(SetupCheck.Group.allCases, id: \.self) { group in
                        let members = rows.filter { $0.group == group }
                        if !members.isEmpty {
                            SettingsKicker(title(of: group))
                            ForEach(members) { line($0) }
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .topLeading)
            }
            .contentMargins(.bottom, 12 * panelScale, for: .scrollContent)
            .panelScrollFade(scale: panelScale, bottomClearance: 12 * panelScale)

            HStack {
                PanelTextAction(title: "Check again", role: .quiet, action: checkAgain)
                Spacer()
                PanelTextAction(title: copied ? "Copied" : "Copy report", role: .quiet, action: copyReport)
            }
            .padding(.bottom, 8 * panelScale)
        }
    }

    private var summaryText: String { Self.summaryText(SetupCheck.summary(rows)) }

    static func summaryText(_ summary: SetupCheck.Summary) -> String {
        let works = summary.works == 1
            ? String(localized: "\(summary.works) of \(summary.total) works.")
            : String(localized: "\(summary.works) of \(summary.total) work.")
        guard summary.needsYou > 0 else { return works }
        return works + " " + String(localized: "\(summary.needsYou) need you.")
    }

    private func title(of group: SetupCheck.Group) -> LocalizedStringKey {
        switch group {
        case .agents: "Agents"
        case .thisMac: "This Mac"
        case .permissions: "Permissions"
        }
    }

    private func line(_ row: SetupCheck.Row) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 8 * panelScale) {
            HStack(alignment: .firstTextBaseline, spacing: 8 * panelScale) {
                mark(row.status)
                    .frame(width: 14 * panelScale)
                VStack(alignment: .leading, spacing: 2 * panelScale) {
                    Text(verbatim: row.title)
                        .panelFont(size: 12, weight: row.status == .problem ? .semibold : .regular)
                        .foregroundColor(row.status == .neutral ? TerminalColors.secondaryText : TerminalColors.primaryText)
                    if let detail = row.detail {
                        Text(verbatim: detail)
                            .panelFont(size: 10, tabular: true)
                            .foregroundColor(TerminalColors.secondaryText)
                    }
                }
                .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
                if let when = row.when {
                    Text(verbatim: when)
                        .panelFont(size: 10, tabular: true)
                        .foregroundColor(TerminalColors.secondaryText)
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text(verbatim: [row.title, Self.statusWord(row.status), row.detail, row.when].compactMap { $0 }.joined(separator: ", ")))

            if let action = row.fix {
                let isDocs = action.docsURL != nil
                PanelTextAction(
                    title: isDocs ? "Open docs" : "Fix",
                    role: .alive,
                    size: .small,
                    accessibilityLabel: isDocs ? String(localized: "Open docs: \(row.title)") : String(localized: "Fix: \(row.title)")
                ) { fix(action) }
            }
        }
        .frame(minHeight: 24 * panelScale)
    }

    private func mark(_ status: SetupCheck.Status) -> some View {
        let (symbol, color): (String, Color) = switch status {
        case .works: ("checkmark", NightPalette.glowInk)
        case .problem: ("exclamationmark", TerminalColors.red)
        case .neutral: ("minus", TerminalColors.dimmedText)
        case .checking: ("ellipsis", TerminalColors.dimmedText)
        }
        return Image(systemName: symbol)
            .panelIcon(size: 10, weight: .bold)
            .foregroundColor(color)
    }

    static func statusWord(_ status: SetupCheck.Status) -> String? {
        switch status {
        case .works: String(localized: "Works")
        case .problem: String(localized: "Needs attention")
        case .neutral, .checking: nil
        }
    }

    private func copyReport() {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(report(), forType: .string)
        copied = true
        AccessibilityNotification.Announcement(String(localized: "Copied")).post()
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { copied = false }
    }
}
