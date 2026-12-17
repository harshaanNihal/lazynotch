import SwiftUI

/// The dark/light pairs "Match system appearance" swaps between, by pack id. A pair whose pack isn't registered
/// (yet) has no twin, so the pick simply stays.
enum ThemeTwins {
    static let pairs: [(dark: String, light: String)] = [("night", "daylight"), ("velvet", "linen")]

    static func twin(of pack: ThemePack) -> ThemePack? {
        for pair in pairs {
            if pack.id == pair.dark { return ThemePack.pack(id: pair.light) }
            if pack.id == pair.light { return ThemePack.pack(id: pair.dark) }
        }
        return nil
    }

    static func isLight(_ pack: ThemePack) -> Bool { pack.colorScheme == .light }
}
