import Foundation

/// Every feature beyond Fleet is an extension with one on/off switch. The switch is a Bool in
/// UserDefaults; features that had a section or feature switch before extensions keep that key, so
/// existing readers and a downgrade to 0.25 still see the same value.
nonisolated enum ExtensionID: String, CaseIterable, Sendable {
    case day, music, screens, rewrite, dispatch, spend, mascots, edgeGlow, agentTools, localServices
    case voice
    case shelf
    case phone
    case search, controls, timers, clipboard, system, quickTools

    var key: String {
        switch self {
        case .day: "showDaySection"
        case .music: "showMusicSection"
        case .screens: "showClipsSection"
        case .rewrite: "showRewriteSection"
        case .dispatch: "showDispatchSection"
        case .spend: "extension.spend"
        case .mascots: "mascotsEnabled"
        case .edgeGlow: "edgeGlowEnabled"
        case .agentTools: "agentToolsEnabled"
        case .localServices: "extension.localServices"
        case .voice: "extension.voice"
        case .shelf: "extension.shelf"
        case .phone, .search, .controls, .timers, .clipboard, .system, .quickTools: "extension.\(rawValue)"
        }
    }

    /// Safe from any thread, including the socket server's off-main hook handling.
    func isOn(in defaults: UserDefaults = .standard) -> Bool { defaults.bool(forKey: key) }
}
