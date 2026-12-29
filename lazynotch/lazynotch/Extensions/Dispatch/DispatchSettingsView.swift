import SwiftUI

/// Dispatch's settings: where a new agent starts, when this Mac has more than one way.
struct DispatchSettingsView: View {
    @AppStorage(DispatchBackend.choiceKey) private var choice = ""

    var body: some View {
        VStack(alignment: .leading, spacing: SettingsLayout.sectionSpacing) {
            if DispatchBackend.installed.count > 1 {
                SettingsChoiceRow(
                    title: "Start agents in",
                    icon: "paperplane",
                    selection: Binding(
                        get: { DispatchBackend.preferred(installed: DispatchBackend.installed, choice: choice) ?? .background },
                        set: { DispatchBackend.choose($0) }
                    ),
                    options: DispatchBackend.installed,
                    name: { $0.name },
                    hint: "With tmux and no session running, it uses the next one."
                )
            } else {
                Text("Agents start without a terminal. Install Herdr or tmux to start them there.")
                    .panelFont(size: 11)
                    .foregroundColor(TerminalColors.secondaryText)
            }
        }
    }
}
