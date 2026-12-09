import AppKit
import SwiftUI

struct ApprovalsSettingsView: View {
    private let log: ApprovalLog
    @State private var records: [ApprovalRecord] = []

    init(log: ApprovalLog = .shared) {
        self.log = log
    }

    var body: some View {
        VStack(alignment: .leading, spacing: SettingsLayout.sectionSpacing) {
            HStack(spacing: 8) {
                Text("Recent permission decisions")
                    .panelFont(size: 11)
                    .foregroundColor(TerminalColors.secondaryText)

                Spacer()

                PanelPillButton(title: "Reveal in Finder", systemImage: "folder", action: revealInFinder)
                    .accessibilityLabel(String(localized: "Reveal in Finder"))
            }

            if records.isEmpty {
                Text("No permission decisions recorded yet.")
                    .panelFont(size: 11)
                    .foregroundColor(TerminalColors.dimmedText)
                    .padding(.top, 8)
                Spacer()
            } else {
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 4) {
                        ForEach(Array(records.enumerated()), id: \.offset) { _, record in
                            ApprovalLogRow(record: record)
                        }
                    }
                }
                .scrollIndicators(.never)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .onAppear(perform: reload)
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in reload() }
    }

    private func reload() {
        records = log.recent(limit: ApprovalLog.defaultRecentLimit)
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

private struct ApprovalLogRow: View {
    let record: ApprovalRecord

    private static let timestampFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateStyle = .none
        formatter.timeStyle = .medium
        return formatter
    }()
    private static let dayTimeFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.setLocalizedDateFormatFromTemplate("EEE jj:mm:ss")
        return formatter
    }()

    private var timestamp: String {
        let formatter = Calendar.current.isDateInToday(record.time) ? Self.timestampFormatter : Self.dayTimeFormatter
        return formatter.string(from: record.time)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack(spacing: 6) {
                Text(record.summary)
                    .panelFont(size: 11, weight: .medium)
                    .foregroundColor(TerminalColors.primaryText)
                    .lineLimit(1)
                    .truncationMode(.tail)

                Spacer(minLength: 4)

                Text(decisionLabel)
                    .panelFont(size: 10, weight: .medium)
                    .foregroundColor(decisionColor)
                    .padding(.horizontal, 5)
                    .padding(.vertical, 1)
                    .background(decisionColor.opacity(0.15))
                    .clipShape(Capsule())
            }

            HStack(spacing: 6) {
                Text(riskLabel)
                    .panelFont(size: 10, weight: riskWeight)
                    .foregroundColor(riskColor)

                Text(verbatim: "·")
                    .panelFont(size: 10)
                    .foregroundColor(TerminalColors.dimmedText)

                Text(actorLabel)
                    .panelFont(size: 10)
                    .foregroundColor(TerminalColors.dimmedText)

                Spacer(minLength: 4)

                Text(timestamp)
                    .panelFont(size: 10) { $0.monospacedDigit() }
                    .foregroundColor(TerminalColors.dimmedText)
            }
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 5)
        .background(TerminalColors.subtleBackground)
        .cornerRadius(6)
        .accessibilityElement(children: .combine)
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

    private var decisionColor: Color {
        switch record.decision {
        case .allow, .allowRemember:
            NightPalette.glowInk
        case .deny:
            TerminalColors.secondaryText
        }
    }

    private var riskLabel: String {
        switch record.risk {
        case .safe:
            String(localized: "Read-only")
        case .review:
            String(localized: "Needs review")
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
            TerminalColors.primaryText
        }
    }

    private var riskWeight: Font.Weight { record.risk == .danger ? .semibold : .medium }

    private var actorLabel: String {
        switch record.by {
        case .user:
            String(localized: "you")
        case .approveAll:
            String(localized: "via approve-all")
        case .collapsed:
            String(localized: "on collapse")
        }
    }
}
