import Foundation

extension AppSettings {
    /// Shows which Claude account the usage belongs to. Off means no profile request is ever made.
    static let showClaudeAccountKey = "showClaudeAccount"

    static var showsClaudeAccount: Bool {
        UserDefaults.standard.bool(forKey: showClaudeAccountKey)
    }
}
