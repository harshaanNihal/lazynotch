import SwiftUI

extension MascotView {
    /// How far the art spreads past each side of its `size` square, the horizontal sibling of `overhang`.
    /// It is the widest the kind ever draws, in any mood, so the roll call and the ear's growth stay put as the mood changes.
    /// Measured on the shipped sheets: the Claude, Codex and Devin art fills nearly the whole 64pt frame (29 to 32 half-width),
    /// which the frame maps to 12pt at size 15. Bot and Owl are drawn 20 units across, exactly the square.
    static func spread(
        kind: MascotKind, size: CGFloat, accessory: MascotAccessory? = MascotSettings.shared.accessory
    ) -> CGFloat {
        let keys: [String]
        switch kind {
        case .claude, .codex, .devin:
            // The upstream art is scaled by the idle body, so one frame is `width * size / bodyHeight` wide.
            guard let family = kind.upstreamFamily,
                  let reference = MascotSheets.sheet(forKey: "\(family)_idle_neutral") else { return 0 }
            return max(0, CGFloat(reference.width) / 2 * size / CGFloat(reference.bodyHeight) - size / 2)
        case .gopherPixel: keys = ["g_typing", "g_victorious", "g_at-peace", "g_sleeping"]
        case .gopher2bit: keys = ["g2_run", "g2_jump", "g2_idle", "g2_blink"]
        case .ferris:
            // Ferris is drawn at its own aspect, capped at 1.6 times the square.
            let sheets = ["ferris_happy", "ferris_gesture", "ferris_plain"].compactMap { MascotSheets.all[$0] }
            let widths: [CGFloat] = sheets.map { sheet -> CGFloat in
                let aspect = CGFloat(sheet.width) / CGFloat(sheet.height)
                return size * min(aspect, 1.6)
            }
            let widest: CGFloat = widths.max() ?? size
            return max(0, (widest - size) / 2)
        case .bot, .owl, .crab: return 0
        case .faceOrb, .faceCat, .faceDog, .faceHamster:
            return max(0, MascotFaceArt.extent(kind, wearing: accessory).side * size * MascotFaceArt.bodyScale - size / 2)
        }
        let sheets = keys.compactMap { MascotSheets.all[$0] }
        let widths: [CGFloat] = sheets.map { sheet -> CGFloat in
            CGFloat(sheet.width) * size / CGFloat(sheet.bodyHeight)
        }
        let widest: CGFloat = widths.max() ?? size
        return max(0, (widest - size) / 2)
    }
}

extension MascotSettings {
    /// The spread of the creature an ear shows for `provider`, zero for one drawn inside its square.
    func earSpread(provider: AgentProvider?, size: CGFloat) -> CGFloat {
        let own: MascotKind? = switch choice(for: provider.map(MascotSlot.init), inNotch: true) {
        case .mascot(let kind): kind
        case .theme: ThemeStore.shared.resolved.mascot
        case .avatar: nil
        }
        guard let own else { return 0 }
        return MascotView.spread(kind: own, size: size, accessory: accessory)
    }
}
