import Foundation

/// One-time cleanup of retired sentiment-analysis Keychain items and UserDefaults keys.
nonisolated enum LegacyCleanup {
    static let completedKey = "legacySentimentCleanupCompleted"
    static let legacyKeychainService = KeychainManager.ownService
    static let legacyKeychainAccounts = [
        "anthropicApiKey",
        "openAIApiKey",
    ]
    static let legacyUserDefaultsKeys = [
        "emotionAnalysisProvider",
        "emotionAnalysisClaudeModel",
        "emotionAnalysisOpenAIModel",
        "emotionAnalysisClaudeBaseURL",
        "emotionAnalysisOpenAIBaseURL",
    ]

    static func run(
        defaults: UserDefaults = .standard,
        deleteKeychainItem: (_ service: String, _ account: String) -> Bool = { service, account in
            KeychainManager.deleteItem(service: service, account: account)
        }
    ) {
        guard !defaults.bool(forKey: completedKey) else { return }

        for account in legacyKeychainAccounts {
            _ = deleteKeychainItem(legacyKeychainService, account)
        }
        for key in legacyUserDefaultsKeys {
            defaults.removeObject(forKey: key)
        }

        defaults.set(true, forKey: completedKey)
    }
}
