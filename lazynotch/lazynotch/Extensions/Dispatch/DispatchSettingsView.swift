import SwiftUI

/// Dispatch's settings: where a new agent starts, when this Mac has more than one way, and when an idle one is put to sleep.
struct DispatchSettingsView: View {
    @AppStorage(DispatchBackend.choiceKey) private var choice = ""
    @AppStorage(AgentSleeper.key) private var sleepAfter = SleepRetirement.never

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
            SettingsChoiceRow(
                title: "Put idle agents to sleep after",
                icon: "moon.zzz",
                selection: $sleepAfter,
                options: SleepRetirement.allCases,
                name: { $0.shortName },
                hint: "Frees their memory. Only agents started here, never one that is working or needs you. Click it under Earlier sessions to go on."
            )
            .onChange(of: sleepAfter) { AgentSleeper.sync() }
        }
    }
}
