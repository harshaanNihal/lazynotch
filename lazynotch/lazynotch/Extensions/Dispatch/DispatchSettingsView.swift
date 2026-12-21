import SwiftUI

/// Dispatch's settings: which tool starts the agent, when Herdr and tmux are both installed.
struct DispatchSettingsView: View {
    @AppStorage(DispatchBackend.choiceKey) private var choice = "herdr"

    var body: some View {
        VStack(alignment: .leading, spacing: SettingsLayout.sectionSpacing) {
            if DispatchBackend.bothInstalled {
                SettingsChoiceRow(
                    title: "Start agents in",
                    icon: "paperplane",
                    selection: Binding(
                        get: { choice == "tmux" ? DispatchBackend.tmux : .herdr },
                        set: { DispatchBackend.choose($0) }
                    ),
                    options: [.herdr, .tmux],
                    name: { $0 == .tmux ? "tmux" : "Herdr" },
                    hint: "Uses Herdr while tmux has no session running."
                )
            } else {
                Text("Dispatch uses the one tool that is installed.")
                    .panelFont(size: 11)
                    .foregroundColor(TerminalColors.secondaryText)
            }
        }
    }
}
