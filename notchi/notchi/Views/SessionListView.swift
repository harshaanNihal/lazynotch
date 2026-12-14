import SwiftUI

struct SessionListView: View {
    let sessions: [SessionData]
    let titleForSession: (SessionData) -> String
    let selectedSessionId: String?
    @Binding var hoveredSessionId: String?
    let onSelectSession: (String) -> Void
    let onDeleteSession: (String) -> Void
    @Environment(\.panelScale) private var panelScale

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ScrollView {
                VStack(spacing: 2 * panelScale) {
                    let leadId = sessions.first { PetMood(task: $0.state.task, isProcessing: $0.isProcessing) == .needsYou }?.id
                    ForEach(sessions) { session in
                        SessionRowView(
                            session: session,
                            title: titleForSession(session),
                            isSelected: session.id == selectedSessionId,
                            isHovered: session.id == hoveredSessionId,
                            isLead: session.id == leadId,
                            onTap: { onSelectSession(session.id) },
                            onHover: { hovering in
                                if hovering {
                                    hoveredSessionId = session.id
                                } else if hoveredSessionId == session.id {
                                    // SwiftUI may deliver a leave after another row's enter; only the owner clears.
                                    hoveredSessionId = nil
                                }
                            },
                            onDelete: { onDeleteSession(session.id) }
                        )
                    }
                }
            }
            // The list scrolls at 200 pt: a row cut by the edge dissolves ("more below") and the last row clears the fade.
            .contentMargins(.bottom, 16 * panelScale, for: .scrollContent)
            .panelScrollFade(scale: panelScale)
            .frame(maxHeight: 200 * panelScale)
        }
        // The row's own 8pt inset puts its text on the page margin; the hover well bleeds into the gutter.
        .padding(.horizontal, -8 * panelScale)
    }
}
