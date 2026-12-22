import Foundation

/// Which extensions are on at first launch of a build that has extensions. Everything beyond Fleet is off for a
/// new install; an existing install keeps exactly what it had.
enum ExtensionMigration {
    static let markerKey = "extensionsMigrated"

    /// A new install: every extension off, so Fleet is all there is until someone turns something on.
    static func markNewInstall(in defaults: UserDefaults) {
        for id in ExtensionID.allCases { defaults.set(false, forKey: id.key) }
        for ext in ThemeExtension.all { defaults.set(false, forKey: ext.key) }
        // Written here because the keys above would make `registerDefaults` take a new install for an upgrade.
        defaults.set(false, forKey: AppSettings.isCodexUsageEnabledKey)
        defaults.set(true, forKey: markerKey)
    }

    /// An install from before extensions: write what each feature was effectively set to, once, so the new
    /// off-by-default registration doesn't switch anything off. Run before `AppSettings.registerDefaults`, so a
    /// registered default can't pass for a stored value.
    static func migrateExistingInstall(in defaults: UserDefaults) {
        guard !defaults.bool(forKey: markerKey) else { return }
        func keep(_ id: ExtensionID, whenUnset old: Bool) {
            if defaults.object(forKey: id.key) == nil { defaults.set(old, forKey: id.key) }
        }
        keep(.day, whenUnset: true)
        keep(.music, whenUnset: true)
        keep(.screens, whenUnset: false)
        keep(.rewrite, whenUnset: false)
        keep(.dispatch, whenUnset: true)
        keep(.spend, whenUnset: true)
        keep(.mascots, whenUnset: true)
        // The old edge flash is still pending; `AppSettings.migrateEdgeFlash` turns it into the glow, so don't pre-empt it.
        if defaults.object(forKey: AppSettings.legacyEdgeFlashEnabledKey) == nil { keep(.edgeGlow, whenUnset: false) }
        keep(.agentTools, whenUnset: false)
        let hadServices = !(defaults.decoded([LocalService].self, forKey: AppSettings.localServicesKey) ?? []).isEmpty
        keep(.localServices, whenUnset: hadServices)
        for ext in ThemeExtension.all where defaults.object(forKey: ext.key) == nil { defaults.set(true, forKey: ext.key) }
        defaults.set(true, forKey: markerKey)
    }

    /// Capture mode: every extension on so each shot finds its page, unless `NOTCHDECK_EXTENSIONS` says otherwise.
    /// It is a comma-separated list of extension ids (`day,music`), `themes` for the theme extensions, or `none`.
    static func applyCaptureOverride(environment: [String: String] = ProcessInfo.processInfo.environment, in defaults: UserDefaults = .standard) {
        let raw = environment["NOTCHDECK_EXTENSIONS"]
        let listed = Set((raw ?? "").split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) })
        for id in ExtensionID.allCases { defaults.set(raw == nil || listed.contains(id.rawValue), forKey: id.key) }
        for ext in ThemeExtension.all { defaults.set(raw == nil || listed.contains("themes"), forKey: ext.key) }
    }
}
