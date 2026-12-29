import AppKit
import SwiftUI

struct ApprovalsSettingsView: View {
    private let log: ApprovalLog
    /// Enough history to fill the 24-hour strip; the list shows the newest `defaultRecentLimit`.
    @State private var records: [ApprovalRecord] = []
    @State private var frequent: [ApprovalHistory.Entry] = []
    @State private var expanded: Set<String> = []
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private static let stripRecordLimit = 2000

    init(log: ApprovalLog = .shared) {
        self.log = log
    }

    var body: some View {
        VStack(alignment: .leading, spacing: SettingsLayout.sectionSpacing) {
            if !frequent.isEmpty {
                askedMostOften
            }

            HStack(spacing: 8) {
                Text("Recent permission decisions")
                    .panelKicker()
                    .accessibilityAddTraits(.isHeader)

                Spacer()

                PanelTextAction(title: "Reveal in Finder", icon: "folder", role: .quiet, action: revealInFinder)
            }

            if records.isEmpty {
                Text("No permission decisions recorded yet.")
                    .panelFont(size: 11)
                    .foregroundColor(TerminalColors.dimmedText)
                    .padding(.top, 8)
                Spacer()
            } else {
                DecisionStripView(records: records)
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 4) {
                        ForEach(Array(records.prefix(ApprovalLog.defaultRecentLimit).enumerated()), id: \.offset) { _, record in
                            let key = ApprovalLogRow.key(for: record)
                            ApprovalLogRow(record: record, isExpanded: expanded.contains(key)) {
                                withAnimation(Motion.select(ThemeStore.shared.resolved.motion, reduceMotion: reduceMotion)) {
                                    if expanded.contains(key) { expanded.remove(key) } else { expanded.insert(key) }
                                }
                            }
                        }
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .onAppear(perform: reload)
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in reload() }
    }

    private var askedMostOften: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Asked most often")
                .panelKicker()
                .accessibilityAddTraits(.isHeader)
            ForEach(frequent, id: \.id) { entry in
                HStack(spacing: 6) {
                    Text(verbatim: entry.rule)
                        .panelMachineText()
                        .foregroundColor(TerminalColors.primaryText)
                        .lineLimit(1)
                        .truncationMode(.middle)
                    Text(verbatim: URL(fileURLWithPath: entry.cwd).lastPathComponent)
                        .panelFont(size: 10)
                        .foregroundColor(TerminalColors.dimmedText)
                        .lineLimit(1)
                    Spacer(minLength: 4)
                    Text("Allowed \(entry.allows) times")
                        .panelFont(size: 10)
                        .foregroundColor(TerminalColors.secondaryText)
                }
            }
            Text("Choose Don't ask again the next time it asks to stop these prompts in that project.")
                .panelFont(size: 10)
                .foregroundColor(TerminalColors.dimmedText)
        }
    }

    /// The log can hold 2,000 records in up to 5 MB; read and decode off the main thread.
    private func reload() {
        let log = log
        Task {
            let (loaded, asked) = await Task.detached(priority: .userInitiated) {
                let loaded = log.recent(limit: Self.stripRecordLimit)
                return (loaded, ApprovalHistory(records: loaded).frequent(limit: 5))
            }.value
            records = loaded
            frequent = asked
        }
    }

    private func revealInFinder() {
        let logURL = log.fileURL ?? ApprovalLog.defaultFileURL()
        let fileManager = FileManager.default
        if fileManager.fileExists(atPath: logURL.path) {
            NSWorkspace.shared.activateFileViewerSelecting([logURL])
            return
        }

        let directoryURL = logURL.deletingLastPathComponent()
        if !fileManager.fileExists(atPath: directoryURL.path) {
            try? fileManager.createDirectory(at: directoryURL, withIntermediateDirectories: true)
        }
        NSWorkspace.shared.activateFileViewerSelecting([directoryURL])
    }
}

struct ApprovalLogRow: View {
    let record: ApprovalRecord
    let isExpanded: Bool
    let toggle: () -> Void
    @Environment(\.panelScale) private var panelScale

    /// Records carry no id; the time, session and summary together are stable across reloads.
    static func key(for record: ApprovalRecord) -> String {
        "\(record.time.timeIntervalSince1970)|\(record.sessionId)|\(record.summary)"
    }

    private static let timestampFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateStyle = .none
        formatter.timeStyle = .short
        return formatter
    }()
    private static let weekdayTimeFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.setLocalizedDateFormatFromTemplate("EEE jj:mm")
        return formatter
    }()
    private static let dateTimeFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.setLocalizedDateFormatFromTemplate("d MMM jj:mm")
        return formatter
    }()

    /// Today shows the time; within six days the weekday too; older records the date, so a week-old Friday isn't this Friday.
    static func timestamp(for time: Date, now: Date = Date(), calendar: Calendar = .current) -> String {
        let formatter: DateFormatter
        if calendar.isDate(time, inSameDayAs: now) {
            formatter = timestampFormatter
        } else if let days = calendar.dateComponents([.day], from: calendar.startOfDay(for: time), to: calendar.startOfDay(for: now)).day, days < 6 {
            formatter = weekdayTimeFormatter
        } else {
            formatter = dateTimeFormatter
        }
        return formatter.string(from: time)
    }

    private var timestamp: String { Self.timestamp(for: record.time) }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Button(action: toggle) { summaryLines }
                .buttonStyle(PressableButtonStyle())
                .accessibilityElement(children: .combine)
                .accessibilityHint(isExpanded ? String(localized: "Hides the details") : String(localized: "Shows the full command, folder and session"))
            if isExpanded {
                ApprovalRecordDetail(record: record)
            }
        }
        .padding(.vertical, 4)
    }

    private var summaryLines: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 6) {
                Image(systemName: "chevron.right")
                    .panelIcon(size: 10, weight: .semibold)
                    .foregroundColor(TerminalColors.dimmedText)
                    .rotationEffect(.degrees(isExpanded ? 90 : 0))
                    .accessibilityHidden(true)
                summaryText
                    .foregroundColor(TerminalColors.primaryText)
                    .lineLimit(1)
                    .truncationMode(.tail)

                Spacer(minLength: 4)

                Text(decisionLabel)
                    .panelFont(size: 10, weight: .medium)
                    .foregroundColor(decisionTextColor)
            }

            HStack(spacing: 6) {
                // "Needs review" beside "Allowed" read as an unresolved request, so it shows nothing.
                if let riskLabel {
                    Text(riskLabel)
                        .panelFont(size: 10, weight: riskWeight)
                        .foregroundColor(riskColor)

                    Text(verbatim: "·")
                        .panelFont(size: 10)
                        .foregroundColor(TerminalColors.dimmedText)
                }

                Text(actorLabel)
                    .panelFont(size: 10)
                    .foregroundColor(TerminalColors.dimmedText)

                Spacer(minLength: 4)

                Text(timestamp)
                    .panelFont(size: 10) { $0.monospacedDigit() }
                    .foregroundColor(TerminalColors.dimmedText)
            }
            // Lines up under the command, past the chevron.
            .padding(.leading, 14 * panelScale)
        }
        .contentShape(Rectangle())
    }

    /// "Tool: command": the tool name stays rounded, the command takes the machine face.
    private var summaryText: Text {
        let font = PanelTypography.font(size: 11 * PanelTypography.fontScale(panelScale: panelScale), weight: .medium)
        guard let separator = record.summary.range(of: ": ") else {
            return Text(verbatim: record.summary).font(font)
        }
        let command = PanelTypography.font(size: 11 * PanelTypography.fontScale(panelScale: panelScale), weight: .medium, design: .monospaced)
        return Text(verbatim: String(record.summary[..<separator.upperBound])).font(font)
            + Text(verbatim: String(record.summary[separator.upperBound...])).font(command)
    }

    private var decisionLabel: String {
        switch record.decision {
        case .allow:
            String(localized: "Allowed")
        case .allowRemember:
            String(localized: "Remembered")
        case .deny:
            "✕ " + String(localized: "Denied")
        }
    }

    /// Plain ink: Daylight's "Allowed" stays above 4.5:1 only in primary ink.
    private var decisionTextColor: Color {
        record.decision == .deny ? decisionColor : TerminalColors.primaryText
    }

    private var decisionColor: Color {
        switch record.decision {
        case .allow, .allowRemember:
            NightPalette.glowInk
        case .deny:
            TerminalColors.secondaryText
        }
    }

    private var riskLabel: String? {
        switch record.risk {
        case .safe:
            String(localized: "Read-only")
        case .review:
            nil
        case .danger:
            String(localized: "Danger")
        }
    }

    private var riskColor: Color {
        switch record.risk {
        case .safe:
            NightPalette.glowInk
        case .review:
            TerminalColors.secondaryText
        case .danger:
            TerminalColors.red
        }
    }

    private var riskWeight: Font.Weight { record.risk == .danger ? .semibold : .medium }

    private var actorLabel: String {
        switch record.by {
        case .user:
            String(localized: "you")
        case .approveAll:
            String(localized: "via Approve all read-only")
        case .collapsed:
            String(localized: "on collapse")
        case .phone:
            String(localized: "from your phone")
        }
    }
}

/// What the log recorded for one decision: the command as stored, the folder and the session, with Copy.
private struct ApprovalRecordDetail: View {
    let record: ApprovalRecord

    /// The summary is "Tool: detail"; Copy takes the detail alone.
    private var command: String {
        guard let separator = record.summary.range(of: ": ") else { return record.summary }
        return String(record.summary[separator.upperBound...])
    }

    /// The log keeps only the first `summaryDetailMaxLength` characters of a command.
    private var isCapped: Bool {
        command.count >= ApprovalLog.summaryDetailMaxLength
    }

    private var sessionName: String {
        let key = ProviderSessionKey(provider: record.provider, rawSessionId: record.sessionId)
        guard let session = SessionStore.shared.session(for: key) else { return record.sessionId }
        return session.claudeSessionName ?? session.projectName
    }

    private var folder: String {
        let home = FileManager.default.homeDirectoryForCurrentUser.path
        return record.cwd.hasPrefix(home) ? "~" + record.cwd.dropFirst(home.count) : record.cwd
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(verbatim: record.summary)
                .panelMachineText()
                .foregroundColor(TerminalColors.primaryText)
                .fixedSize(horizontal: false, vertical: true)
                .textSelection(.enabled)
            if isCapped {
                Text("Only the first \(ApprovalLog.summaryDetailMaxLength) characters are recorded.")
                    .panelFont(size: 10)
                    .foregroundColor(TerminalColors.dimmedText)
            }
            detailLine("Folder", folder)
            detailLine("Session", "\(record.provider.displayName) · \(sessionName)")
            HStack {
                Spacer()
                PanelTextAction(title: "Copy", icon: "doc.on.doc", role: .quiet, accessibilityLabel: String(localized: "Copy command")) {
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(command, forType: .string)
                }
            }
        }
        .padding(.top, 4)
    }

    private func detailLine(_ title: LocalizedStringKey, _ value: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            Text(title)
                .panelFont(size: 10, weight: .medium)
                .foregroundColor(TerminalColors.dimmedText)
            Text(verbatim: value)
                .panelFont(size: 10)
                .foregroundColor(TerminalColors.secondaryText)
                .lineLimit(2)
                .truncationMode(.middle)
                .textSelection(.enabled)
        }
    }
}
