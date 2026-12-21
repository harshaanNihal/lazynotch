import Foundation

/// The one switch for a theme extension.
enum ThemeExtensions {
    static func setOn(_ ext: ThemeExtension, _ on: Bool) { UserDefaults.standard.set(on, forKey: ext.key) }
}
