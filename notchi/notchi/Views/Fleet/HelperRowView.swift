import SwiftUI

/// One helper (subagent) in its parent's feed: a small theme creature, what it was asked to do, what it is doing
/// now, and how long it has run. Clicking it shows the helper's own tool calls under it.
struct HelperRowView: View {
    let helper: Subagent
    /// Set for a T3 Code delegate: clicking opens its own feed instead of listing its calls here.
    var onOpen: (() -> Void)? = nil
    @Environment(\.panelScale) private var panelScale
    @State private var isExpanded = false

    private static let shownEvents = 6

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Button {
                if let onOpen { onOpen() } else { isExpanded.toggle() }
            } label: {
                row
            }
            .buttonStyle(.plain)
            .disabled(onOpen == nil && helper.events.isEmpty)
            .accessibilityElement(children: .combine)
            .accessibilityHint(accessibilityHint)

            if isExpanded {
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(helper.events.suffix(Self.shownEvents)) { event in
                        ActivityRowView(event: event, neoRail: nil)
                    }
                }
                .padding(.leading, 20 * panelScale)
            }
        }
        .padding(.vertical, 4 * panelScale)
    }

    private var accessibilityHint: String {
        if onOpen != nil { return String(localized: "Opens this delegate's activity") }
        return helper.events.isEmpty ? "" : String(localized: "Shows this helper's tool calls")
    }

    private var row: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8 * panelScale) {
            GlowPet(mood: Self.mood(of: helper), size: 12 * panelScale, label: helper.title)
                .frame(width: 12 * panelScale, height: 12 * panelScale)
                .alignmentGuide(.firstTextBaseline) { $0[VerticalAlignment.center] + 4 * panelScale }
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 2 * panelScale) {
                Text(verbatim: helper.title)
                    .panelFont(size: 13, weight: .semibold)
                    .foregroundColor(TerminalColors.secondaryText)
                    .lineLimit(1)
                    .truncationMode(.tail)
                if let subtitle = helper.subtitle {
                    Text(SetupState.abbreviatingHomeInText(subtitle))
                        .panelMachineText()
                        .foregroundColor(TerminalColors.dimmedText)
                        .lineLimit(1)
                        .truncationMode(.middle)
                }
            }

            Spacer(minLength: 8 * panelScale)

            HelperStatusLabel(helper: helper)

            if onOpen != nil || !helper.events.isEmpty {
                Image(systemName: isExpanded ? "chevron.down" : "chevron.right")
                    .panelFont(size: 9, weight: .semibold)
                    .foregroundColor(TerminalColors.dimmedText)
                    .accessibilityHidden(true)
            }
        }
        .contentShape(Rectangle())
    }

    static func mood(of helper: Subagent) -> PetMood {
        helper.finishedAt != nil ? .idle : PetMood(task: helper.task)
    }
}

/// "Running 23s", counting up until the helper finishes; "Waiting" while its card is open; then "Done 1m 4s".
struct HelperStatusLabel: View {
    let helper: Subagent

    var body: some View {
        Group {
            if let finishedAt = helper.finishedAt {
                label(at: finishedAt)
            } else {
                TimelineView(.periodic(from: helper.startedAt, by: 1)) { label(at: $0.date) }
            }
        }
        .fixedSize()
    }

    private func label(at date: Date) -> some View {
        Text(verbatim: Self.text(for: helper, at: date))
            .panelFont(size: 11) { $0.monospacedDigit() }
            .foregroundColor(helper.finishedAt == nil && helper.task == .waiting ? NightPalette.needsYou : TerminalColors.dimmedText)
    }

    static func text(for helper: Subagent, at date: Date) -> String {
        let status: String = if helper.finishedAt != nil {
            String(localized: "Done", comment: "A helper's status once it finished, followed by how long it ran.")
        } else if helper.task == .waiting {
            String(localized: "Waiting")
        } else {
            String(localized: "Running", comment: "A helper's status, followed by how long it has been running.")
        }
        guard let elapsed = WorkingIndicatorPresentation.elapsedDisplay(since: helper.startedAt, now: date) else { return status }
        return "\(status) \(elapsed)"
    }
}
