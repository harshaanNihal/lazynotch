# Adding a theme

A theme is one file in this folder plus one line in the registry.

| # | Touch point | Needed | Note |
|---|---|---|---|
| 1 | `Theme/Packs/ThemePack+<Name>.swift` | always | the template below. The file name must be `ThemePack+<static name>.swift` |
| 2 | one line in `ThemePack.allPacks` (`Theme/ThemePacks.swift`) | always | `ThemePackRegistryTests` fails without it |
| 3 | `Tests/ThemePack<Name>Tests.swift` | optional | exact hexes and style, as `ThemePackVelvetTests`. The contract is already covered by every test that loops `allPacks` |
| 4 | `Localizable.xcstrings`: the `momentsLabel` key, and the `accentLabel` key if the colour name is new, in ja, zh-Hans, zh-Hant, ko, vi | always | `ThemePackRegistryTests` and `LocalizationCoverageTests` stay red until they exist |
| 5 | `Resources/Fonts/*.ttf` plus its licence | only with a bundled family | every `.ttf` is registered at launch; no code |
| 6 | the twin's `twinId` | only when pairing | both halves name each other, one dark and one light; a test checks it |
| 7 | `DESIGN.md`: a pack subsection and a Signature Moments line | always | prose |

Check with the full suite, then render the previews twice (`scripts/theme-previews.sh <label> <abs dir>`) and run
`swift docs/research/<round>/pxdiff.swift <dirA> <dirB>`: an effect that reads the clock while `animates` is false shows up there.

## What a pack can set

| Wanted | Field |
|---|---|
| Colour world | `palette`: `ThemePalette.dark(...)` or `ThemePalette.light(..., band:)` from `ThemePalette+Seeds.swift`. Amber, the black band and the provider tones are not parameters |
| Type | `typography` |
| Creature, shape, motion, glow | `avatar`, `corners`, `motion`, `glow` |
| Built-in moments | `moments`. `.glowReveal` is shareable. `.needsYouLeak`, `.rakedArcs`, `.liftShadow`, `.feedRail` belong to Night, Fern, Daylight, Neo Mirai; a test holds that |
| Light and dark pair | `twinId` |
| Texture or ambient motion in the panel | `backdrop`: a `ThemeEffect`, hosted by `PanelGround` |

## Backdrop limits

- Draws only below the band (the host clips and pads) and under content; text keeps 4.5:1 over every pixel (tested).
- Off under Increase Contrast (`ResolvedTheme.resolve` drops it).
- Reads colours from `ctx.theme.palette`. No `ThemeStore.`, `NightPalette.`, `TerminalColors.`, `repeatForever`, `Timer`, `.blur(` or `.shadow(` in a pack file (tested). Hard-coded colours in effect code are caught by review.
- An animated backdrop wraps its drawing in `TimelineView(.animation(minimumInterval: 1.0 / 12, paused: !ctx.animates))` and uses `ctx.animates ? context.date.timeIntervalSinceReferenceDate : 0` as its phase.
- The gallery card does not draw the backdrop; the preview harness writes `<id>-ground.png`.

## Template

```swift
import SwiftUI

extension ThemePack {
    /// Example: one sentence naming the world.
    static let example: ThemePack = {
        func hex(_ r: Double, _ g: Double, _ b: Double) -> Color { Color(red: r / 255.0, green: g / 255.0, blue: b / 255.0) }
        let palette = ThemePalette.dark(
            ground: hex(3, 11, 7),              // #030B07
            well: hex(10, 25, 18),              // #0A1912
            inkPrimary: hex(201, 247, 220),     // #C9F7DC
            inkSecondary: hex(134, 196, 162),   // #86C4A2
            inkDim: hex(94, 156, 121),          // #5E9C79, shapes, 3:1 on ground
            inkDimText: hex(110, 172, 137),     // small text, 4.5:1 on ground and well
            slateDeep: hex(31, 58, 44),         // #1F3A2C
            alive: hex(61, 245, 160),           // #3DF5A0
            fault: hex(255, 107, 107)           // #FF6B6B, red, 25 degrees or more from amber
        )
        // A light pack calls ThemePalette.light(..., band: <its dark twin's palette, or ThemePack.night.palette>)
        // and sets colorScheme: .light.

        return ThemePack(
            id: "example",
            displayName: "Example",
            accentLabel: String(localized: "Phosphor"),
            momentsLabel: String(localized: "Scan lines · slow reveal"),
            palette: palette,
            typography: ThemeTypography(design: .monospaced, customFamily: nil, headlineFollowsPack: true),
            avatar: .monogram,
            corners: .square,
            motion: .calm,
            glow: .bright,
            colorScheme: nil,
            moments: [.glowReveal],
            backdrop: .exampleScan
        )
    }()
}

private extension ThemeEffect {
    /// Faint scan lines of the alive colour. Static, so `ctx.animates` is not read.
    static let exampleScan = ThemeEffect(id: "example-scan") { ctx in
        let line = ctx.theme.palette.aliveFill.opacity(0.05)
        Canvas { context, size in
            for y in stride(from: 0, to: size.height, by: 3) {
                context.fill(Path(CGRect(x: 0, y: y, width: size.width, height: 1)), with: .color(line))
            }
        }
    }
}
```

`ThemePack` fields in order: `id`, `aliases` (optional, lowercase), `displayName`, `accentLabel`, `momentsLabel`, `palette`,
`typography`, `avatar`, `corners`, `motion`, `glow`, `colorScheme`, then optional `twinId`, `moments`, `backdrop`.
The name, strings and hex values above are placeholders, not a reviewed palette.
