import SwiftUI

/// The dark/light pairs "Match system appearance" swaps between. A pack with no `twinId`, or whose twin isn't
/// registered, has no twin, so the pick simply stays.
enum ThemeTwins {
    static func twin(of pack: ThemePack) -> ThemePack? { pack.twinId.flatMap(ThemePack.pack(id:)) }

    static func isLight(_ pack: ThemePack) -> Bool { pack.colorScheme == .light }
}
