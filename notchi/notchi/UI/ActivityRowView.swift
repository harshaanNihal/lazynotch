import SwiftUI

struct ActivityRowView: View {
    let event: SessionEvent
    /// Where the row sits on Neo Mirai's spine; nil in every other pack.
    let neoRail: NeoRailPosition?
    @Environment(\.panelScale) private var panelScale
    @State private var markerCenterY: CGFloat = 12

    var body: some View {
        rowContent(isNeoMirai: neoRail != nil)
            .padding(.vertical, 4 * panelScale)
            .accessibilityElement(children: .combine)
            .neoRailRow(
                position: neoRail,
                isFinished: event.status != .running,
                markerClearance: NeoRail.markerClearance,
                markerCenterY: markerCenterY
            )
    }

    private func rowContent(isNeoMirai: Bool) -> some View {
        VStack(alignment: .leading, spacing: 2 * panelScale) {
            HStack(spacing: isNeoMirai ? NeoRail.spacing : 8 * panelScale) {
                bullet(isNeoMirai: isNeoMirai)
                toolName
                if event.status == .error {
                    statusLabel
                }
            }

            if let description = event.description {
                Text(SetupState.abbreviatingHomeInText(description))
                    .panelMachineText()
                    .foregroundColor(TerminalColors.dimmedText)
                    .lineLimit(1)
                    .truncationMode(.middle)
                    .padding(.leading, isNeoMirai ? NeoRail.gutterWidth + NeoRail.spacing : (5 + 8) * panelScale)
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
            .panelFont(size: 13, weight: .semibold)
            .foregroundColor(TerminalColors.secondaryText)
            .accessibilityValue(toolStatusAccessibilityValue)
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

/// An answer sent from the question card, kept on record as one line in the feed.
struct AnswerRowView: View {
    let answer: SessionAnswer
    let neoRail: NeoRailPosition?
    @Environment(\.panelScale) private var panelScale
    @State private var markerCenterY: CGFloat = 10

    var body: some View {
        let isNeoMirai = neoRail != nil
        HStack(spacing: isNeoMirai ? NeoRail.spacing : 8 * panelScale) {
            if isNeoMirai {
                marker
                    .frame(width: NeoRail.gutterWidth)
                    .trackNeoRailMarkerCenter($markerCenterY)
            } else {
                marker
                    .frame(width: 5)
            }
            Text(answer.text)
                .panelFont(size: 12, weight: .medium)
                .foregroundColor(TerminalColors.secondaryText)
                .lineLimit(1)
                .truncationMode(.middle)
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
