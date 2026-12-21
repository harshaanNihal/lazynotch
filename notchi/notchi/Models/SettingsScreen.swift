enum SettingsScreen: Hashable {
    case general
    case extensions
    case providers
    case appearance
    case alerts
    case themes
    case localServices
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
