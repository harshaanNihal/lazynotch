import Foundation

/// Turning a theme extension on or off. Off never leaves the app on a pack the gallery no longer offers.
@MainActor
enum ThemeExtensions {
    static func setOn(
        _ ext: ThemeExtension,
        _ on: Bool,
        defaults: UserDefaults = .standard,
        store: ThemeStore = .shared,
        mixes: ThemeMixStore = .shared
    ) {
        let ownsShown = ext.packIds.contains(store.pickedPack.id) || ext.packIds.contains(store.currentPack.id)
        if !on, ownsShown {
            // Customize picks survive as saved themes (hidden while off, back when on).
            mixes.save(pack: store.pickedPack, overrides: store.selection.overrides)
            if store.showsTwin { mixes.save(pack: store.currentPack, overrides: store.twinOverrides) }
            store.select(ThemeTwins.isLight(store.currentPack) ? .daylight : .night)
        }
        defaults.set(on, forKey: ext.key)
    }
}
