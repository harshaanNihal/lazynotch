import SwiftUI

/// One tool call on one quiet line, so the calls between two messages never outweigh the messages.
struct ActivityRowView: View {
    let event: SessionEvent
    /// Where the row sits on Neo Mirai's spine; nil in every other pack.
    let neoRail: NeoRailPosition?
    @Environment(\.panelScale) private var panelScale
    @State private var markerCenterY: CGFloat = 12

    var body: some View {
        rowContent(isNeoMirai: neoRail != nil)
            .padding(.vertical, 2 * panelScale)
            .accessibilityElement(children: .combine)
            .accessibilityValue(toolStatusAccessibilityValue)
            .neoRailRow(
                position: neoRail,
                isFinished: event.status != .running,
                markerClearance: NeoRail.markerClearance,
                markerCenterY: markerCenterY
            )
    }

    private func rowContent(isNeoMirai: Bool) -> some View {
        HStack(spacing: isNeoMirai ? NeoRail.spacing : 8 * panelScale) {
            bullet(isNeoMirai: isNeoMirai)
            if event.description == nil || !SessionEvent.selfDescribingTools.contains(event.tool ?? "") {
                toolName
                    .layoutPriority(1)
            }
            if event.status == .error {
                statusLabel
                    .layoutPriority(1)
            }
            if let description = event.description {
                Text(SetupState.abbreviatingHomeInText(description))
                    .panelMachineText(ink: TerminalColors.dimmedText)
                    .lineLimit(1)
                    .truncationMode(.middle)
            }
        }
    }

    @ViewBuilder
    private func bullet(isNeoMirai: Bool) -> some View {
        if isNeoMirai {
            NeoRailMarker(
                status: event.status,
                aliveColor: NightPalette.glowInk,
                faultColor: TerminalColors.red
            )
            .trackNeoRailMarkerCenter($markerCenterY)
            .accessibilityHidden(true)
        } else {
            ToolStatusMark(status: event.status, color: bulletColor)
                .accessibilityHidden(true)
        }
    }

    private var bulletColor: Color {
        switch event.status {
        case .running: return NightPalette.glowInk
        case .success: return NightPalette.slate
        case .error: return TerminalColors.red
        }
    }

    private var toolName: some View {
        Text(event.tool ?? event.type)
            .panelFont(size: 12, weight: .medium)
            .foregroundColor(TerminalColors.secondaryText)
            .lineLimit(1)
            .truncationMode(.middle)
    }

    private var toolStatusAccessibilityValue: String {
        switch event.status {
        case .running: String(localized: "Running")
        case .success: String(localized: "Completed")
        case .error: ""
        }
    }

    private var statusLabel: some View {
        Text("Failed")
            .panelFont(size: 12)
            .foregroundColor(TerminalColors.red)
    }
}

/// The older calls of a long run of tools, folded to one line that opens to show them.
struct EarlierToolsRowView: View {
    let events: [SessionEvent]
    @Environment(\.panelScale) private var panelScale
    @State private var isExpanded = false

    var body: some View {
        let failed = events.filter { $0.status == .error }.count
        VStack(alignment: .leading, spacing: 0) {
            FoldedRowButton(isExpanded: $isExpanded) {
                Text("\(events.count) earlier tool calls")
                if failed > 0 {
                    Text("\(failed) failed").foregroundColor(TerminalColors.red)
                }
            }

            if isExpanded {
                ForEach(events) { ActivityRowView(event: $0, neoRail: nil) }
            }
        }
    }
}

/// The turns before the current one, folded to one line above it.
struct EarlierTurnsRowView: View {
    let turns: [EarlierTurn]
    @Environment(\.panelScale) private var panelScale
    @State private var isExpanded = false

    var body: some View {
        VStack(alignment: .leading, spacing: 4 * panelScale) {
            FoldedRowButton(isExpanded: $isExpanded) { Text("\(turns.count) earlier messages") }
            if isExpanded {
                ForEach(turns) { turn in
                    UserPromptBubbleView(text: turn.prompt, hasOtherAttachments: false, imageAttachments: [], lineLimit: 2)
                    if let reply = turn.reply {
                        AssistantTextRowView(message: reply, neoRail: nil)
                    }
                }
                Divider()
                    .overlay(TerminalColors.dimmedText.opacity(0.4))
                    .padding(.vertical, 6 * panelScale)
            }
        }
    }
}

/// The quiet line that opens and closes a folded part of the feed.
private struct FoldedRowButton<Label: View>: View {
    @Binding var isExpanded: Bool
    @ViewBuilder let label: Label
    @Environment(\.panelScale) private var panelScale

    var body: some View {
        Button { isExpanded.toggle() } label: {
            HStack(spacing: 8 * panelScale) {
                Image(systemName: "chevron.right")
                    .panelIcon(size: 8, weight: .semibold)
                    .rotationEffect(.degrees(isExpanded ? 90 : 0))
                    .frame(width: 5)
                    .accessibilityHidden(true)
                label
            }
            .panelFont(size: 12)
            .foregroundColor(TerminalColors.dimmedText)
            .frame(minHeight: 24 * panelScale)
            .contentShape(Rectangle())
        }
        .buttonStyle(PressableButtonStyle())
        .accessibilityElement(children: .combine)
        .accessibilityValue(isExpanded ? String(localized: "Expanded") : String(localized: "Collapsed"))
    }
}

/// An answer sent from the question card, kept in the feed on the user's side.
struct AnswerRowView: View {
    let answer: SessionAnswer
    let neoRail: NeoRailPosition?
    @Environment(\.panelScale) private var panelScale
    @State private var markerCenterY: CGFloat = 10

    var body: some View {
        let isNeoMirai = neoRail != nil
        HStack(spacing: NeoRail.spacing) {
            if isNeoMirai {
                marker
                    .frame(width: NeoRail.gutterWidth)
                    .trackNeoRailMarkerCenter($markerCenterY)
            }
            Spacer(minLength: 40)
            Text(answer.text)
                .panelFont(size: 12, weight: .medium)
                .foregroundColor(TerminalColors.primaryText)
                .lineLimit(3)
                .padding(.horizontal, 10 * panelScale)
                .padding(.vertical, 5 * panelScale)
                .background(NightPalette.well, in: RoundedRectangle(cornerRadius: themedRadius(12 * panelScale), style: .continuous))
        }
        .padding(.vertical, 4 * panelScale)
        .accessibilityElement(children: .combine)
        .neoRailRow(
            position: neoRail,
            isFinished: true,
            markerClearance: NeoRail.markerClearance,
            markerCenterY: markerCenterY
        )
    }

    private var marker: some View {
        Image(systemName: "arrow.turn.down.right")
            .panelIcon(size: 9, weight: .semibold)
            .foregroundColor(NightPalette.slate)
            .accessibilityHidden(true)
    }
}

/// Pairs two views that hand over to each other, such as a card's option and the feed row its answer becomes;
/// nil leaves the view as it is.
struct MatchedLanding: ViewModifier {
    let id: String?
    let namespace: Namespace.ID?

    func body(content: Content) -> some View {
        if let id, let namespace {
            content.matchedGeometryEffect(id: id, in: namespace)
        } else {
            content
        }
    }
}
