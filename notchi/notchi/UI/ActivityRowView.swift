import SwiftUI

struct ActivityRowView: View {
    let event: SessionEvent

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 8) {
                bullet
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
        .padding(.vertical, 4)
    }

    private var bullet: some View {
        ToolStatusMark(status: event.status, color: bulletColor)
            .accessibilityHidden(true)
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
