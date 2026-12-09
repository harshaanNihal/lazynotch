import SwiftUI

struct ActivityRowView: View {
    let event: SessionEvent
    @State private var markerCenterY: CGFloat = 12

    var body: some View {
        let isNeoMirai = NeoRail.isEnabled
        let content = rowContent(isNeoMirai: isNeoMirai)
            .padding(.vertical, 4)

        if isNeoMirai {
            content
                .modifier(NeoRailSpineModifier(
                    position: NeoRail.position(forToolEventId: event.id),
                    isFinished: event.status != .running,
                    markerClearance: NeoRail.markerClearance,
                    markerCenterY: markerCenterY
                ))
        } else {
            content
        }
    }

    private func rowContent(isNeoMirai: Bool) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: isNeoMirai ? NeoRail.spacing : 8) {
                bullet(isNeoMirai: isNeoMirai)
                toolName
                if event.status != .running {
                    statusLabel
                }
            }

            if let description = event.description {
                Text(SetupState.abbreviatingHomeInText(description))
                    .panelFont(size: 12) { $0.italic() }
                    .foregroundColor(TerminalColors.dimmedText)
                    .lineLimit(1)
                    .truncationMode(.middle)
                    .padding(.leading, 13)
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
            .foregroundColor(TerminalColors.primaryText)
    }

    private var statusLabel: some View {
        let isSuccess = event.status == .success
        return Text(isSuccess ? String(localized: "Completed") : String(localized: "Failed"))
            .panelFont(size: 12)
            .foregroundColor(isSuccess ? TerminalColors.secondaryText : TerminalColors.red)
    }
}

/// An answer sent from the question card, kept on record as one line in the feed.
struct AnswerRowView: View {
    let answer: SessionAnswer
    @State private var markerCenterY: CGFloat = 10

    var body: some View {
        let isNeoMirai = NeoRail.isEnabled
        let content = HStack(spacing: isNeoMirai ? NeoRail.spacing : 8) {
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
        .padding(.vertical, 4)

        if isNeoMirai {
            content
                .modifier(NeoRailSpineModifier(
                    position: NeoRail.position(forAnswerId: answer.id),
                    isFinished: true,
                    markerClearance: NeoRail.markerClearance,
                    markerCenterY: markerCenterY
                ))
        } else {
            content
        }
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
