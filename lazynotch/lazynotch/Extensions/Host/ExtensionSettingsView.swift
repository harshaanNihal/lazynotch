import SwiftUI

/// The settings screen an extension's row on the Extensions screen opens.
struct ExtensionSettingsView: View {
    let id: ExtensionID

    @ViewBuilder
    var body: some View {
        switch id {
        case .day: DaySettingsView()
        case .music: MusicSettingsView()
        case .rewrite: RewriteSettingsView()
        case .mascots: EmptyView() // a part of the theme
        case .edgeGlow: EdgeGlowSettingsView()
        case .agentTools: AgentToolsSettingsView()
        case .localServices: LocalServicesSettingsView()
        case .dispatch: DispatchSettingsView()
        case .phone: PhoneSettingsView()
        case .screens, .spend, .shelf, .search, .controls, .timers, .clipboard, .system, .quickTools: EmptyView() // no settings
        case .voice: VoiceSettingsView()
        }
    }
}
