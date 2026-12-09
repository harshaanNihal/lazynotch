enum SettingsScreen: Equatable {
    case general
    case appearance
    case alerts
    case themes
    case localServices
    case claudeAccount(id: String)
    case approvals
    case privacy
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
