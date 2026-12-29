import SwiftUI

extension ThemeEffect {
    /// The pack's sun, half risen at the foot of the panel and cut by three bands that widen as they sink.
    /// Static, so `ctx.animates` is not read.
    static let neoHorizon = ThemeEffect(id: "neo-horizon") { ctx in
        let p = ctx.theme.palette
        // 0.05 keeps dim text at 4.83:1 over the sun with the pack's gold and 4.64:1 with the Lime accent; 0.06 leaves Lime 4.51.
        let sun = ThemePalette.mix(p.ground, p.aliveFill, 0.05)
        Canvas { context, size in
            let r = min(size.width * 0.30, size.height * 0.34)
            let top = size.height - r
            // Each cut's top edge and height as shares of the radius, measured down from the crown.
            let cuts: [(CGFloat, CGFloat)] = [(0.50, 0.035), (0.64, 0.055), (0.80, 0.08)]
            var lit = Path()
            var y: CGFloat = 0
            for (cut, height) in cuts {
                lit.addRect(CGRect(x: 0, y: top + y * r, width: size.width, height: (cut - y) * r))
                y = cut + height
            }
            lit.addRect(CGRect(x: 0, y: top + y * r, width: size.width, height: (1 - y) * r))
            context.clip(to: lit)
            context.fill(Path(ellipseIn: CGRect(x: size.width / 2 - r, y: top, width: r * 2, height: r * 2)), with: .color(sun))
        }
    }
}
