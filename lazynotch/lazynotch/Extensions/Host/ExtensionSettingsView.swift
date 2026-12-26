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
        case .mascots: MascotSettingsView()
        case .edgeGlow: EdgeGlowSettingsView()
        case .agentTools: AgentToolsSettingsView()
        case .localServices: LocalServicesSettingsView()
        case .dispatch: DispatchSettingsView()
        case .screens, .spend, .shelf: EmptyView() // no settings
        case .voice: VoiceSettingsView()
        }
    }
}
