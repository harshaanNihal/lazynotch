enum SettingsScreen: Hashable {
    case general
    case extensions
    case providers
    case checkSetup
    case appearance
    case alerts
    case themes
    case usageRing
    case localServices
    /// A feature extension's own settings, reached from its row on the Extensions screen.
    case `extension`(ExtensionID)
    case claudeAccount(id: String)
    case approvals
    case privacy
    case devinCloud
}

enum SettingsBackAction: Equatable {
    case popScreen
    case exitSettings
}

extension SettingsScreen {
    static func backAction(for path: [SettingsScreen]) -> SettingsBackAction {
        path.isEmpty ? .exitSettings : .popScreen
    }
}
