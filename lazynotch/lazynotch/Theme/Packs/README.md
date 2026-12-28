# Adding a theme

The step-by-step guide with the full checklist is [Build a theme](../../../../docs-site/src/content/docs/develop/theme.md). This file is the short reference.

Start with the scaffolder (one file in `Extensions/Themes/` plus one line in the registry; no Xcode project edit because the folders are synchronised):

```bash
scripts/new-theme.sh [--dry-run] <id> "<Display Name>" <dark|light>
```

It validates lowercase kebab-case `id`, refuses collisions, generates `Extensions/Themes/ThemePack+<PascalName>.swift` from the `ThemePalette.dark`/`light` seed template (with hue-clear defaults and commented `backdrop`, `creature`, and `twinId` stubs), inserts `.<camelName>,` into `ThemePack.allPacks`, and prints the remaining checklist.

| # | Touch point | Needed | Note |
|---|---|---|---|
| 1 | `Extensions/Themes/ThemePack+<Name>.swift` | always | the template below. The file name must be `ThemePack+<static name>.swift` |
| 2 | one line in `ThemePack.allPacks` (`Theme/ThemePacks.swift`) | always | `ThemePackRegistryTests` fails without it |
| 2b | a `ThemeExtension` in `ThemeExtension.all` (`Extensions/Host/ThemeExtension.swift`), id = pack id, both twins in one entry | always | the scaffolder adds one per pack; merge a pair by hand. Without it the pack never shows in the gallery, and `ThemeExtensionsTests` fails. It starts off; users switch it on in Settings › Extensions |
| 3 | `Tests/ThemePack<Name>Tests.swift` | optional | exact hexes and style, as `ThemePackVelvetTests`. The contract is already covered by every test that loops `allPacks` |
| 4 | `Localizable.xcstrings`: the `momentsLabel` key, and the `accentLabel` key if the colour name is new, and the creature's `label` key if the pack has one, in ja, zh-Hans, zh-Hant, ko, vi | always | `ThemePackRegistryTests` and `LocalizationCoverageTests` stay red until they exist |
| 5 | `Resources/Fonts/*.ttf` plus its licence | only with a bundled family | every `.ttf` is registered at launch; no code |
| 6 | the twin's `twinId` | only when pairing | both halves name each other, one dark and one light; a test checks it |
| 7 | `DESIGN.md`: a pack subsection, a Signature Moments line and the pack's hue in the Provider Hue Rule sentence. `PRODUCT.md`: the pack list in the Theming bullet | always | prose |

Check with the full suite, then render the previews twice (`scripts/theme-previews.sh <label> <abs dir>`) and run
`swift docs/research/2026-12-18-themes-2/pxdiff.swift <dirA> <dirB>`: an effect that reads the clock while `animates` is false shows up there.

## What a pack can set

| Wanted | Field |
|---|---|
| Colour world | `palette`: `ThemePalette.dark(...)` or `ThemePalette.light(..., band:)` from `ThemePalette+Seeds.swift`. Amber, the black band and the provider tones are not parameters |
| Type | `typography` |
| Avatar style, shape, motion, glow | `avatar`, `corners`, `motion`, `glow` |
| Built-in moments | `moments`. `.glowReveal` is shareable. `.needsYouLeak`, `.rakedArcs`, `.liftShadow`, `.feedRail` belong to Night, Fern, Daylight, Neo Mirai; a test holds that |
| Light and dark pair | `twinId` |
| Texture or ambient motion in the panel | `backdrop`: a `ThemeEffect`, hosted by `PanelGround` |
| Its own creature | `creature`: a `ThemeCreature`, hosted by `GlowPet`. Name `avatar: .dot` with it |
| Card/well border & flat shadow | `framing`: a `ThemeFraming` (default `.none` preserves borderless chrome) |

## Backdrop limits

- Draws only below the band (the host clips and pads) and under content; text keeps 4.5:1 over every pixel (tested).
- Off under Increase Contrast (`ResolvedTheme.resolve` drops it).
- Reads colours from `ctx.theme.palette`. No `ThemeStore.`, `NightPalette.`, `TerminalColors.`, `repeatForever`, `Timer`, `.blur(` or `.shadow(` in a pack file (tested). Hard-coded colours in effect code are caught by review.
- An animated backdrop wraps its drawing in `TimelineView(.animation(minimumInterval: 1.0 / 12, paused: !ctx.animates))` and uses `ctx.animates ? context.date.timeIntervalSinceReferenceDate : 0` as its phase.
- The gallery card draws the backdrop under its text, paused until the card is selected or hovered; the preview harness also writes `<id>-ground.png`.

## Creature limits

- Declare it beside the pack, as `ThemePack+Phosphor.swift` does: `private extension ThemeCreature { static let exampleBlob = ThemeCreature(id: "example-blob", label: String(localized: "Blob")) { ctx in ... } }`, then pass `avatar: .dot` and `creature: .exampleBlob`. `.dot` is required (tested): every other style brings a beat, a drift or live eyes of its own.
- Draw inside `ctx.size` by `ctx.size`, at any size from 6 to 34pt times the panel scale. The host clips to that frame and adds the needs-you badge (a disc 0.52 of the size, centred on the top right corner), the bob and the glow.
- Colours arrive resolved. `ctx.color` is the mood's colour, `ctx.ink` is for marks on the body, and `ctx.outline` is the avatar ring: nil on the band and in dark packs, set in light packs and under Increase Contrast. Never choose amber, fault or a band role in the creature.
- Working, idle and asleep differ by shape in one colour (tested).
- The host draws no asleep ring for a pack creature. Give `slateDeep` and `bandSlateDeep` 3:1 on the ground and on black, or draw `ctx.outline`.
- `ctx.phase` is seconds, and 0 whenever the host holds still: Reduce Motion, Still, a paused view, asleep, or Glow off unless it needs you. A creature that moves while working stops when the user turns Glow off.
- The user's Avatar pick or a mascot replaces the creature. `label` shows in Customize as "Default (<label>)".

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
            fault: hex(255, 107, 107)           // #FF6B6B, red, within 25 degrees of pure red
        )
        // A light pack calls ThemePalette.light(..., band: <its dark twin's palette, or ThemePack.night.palette>)
        // and sets colorScheme: .light.

        return ThemePack(
            id: "example",
            displayName: "Example",
            accentLabel: String(localized: "Green"),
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
`typography`, `avatar`, `corners`, `motion`, `glow`, `colorScheme`, then optional `twinId`, `moments`, `backdrop`, `creature`.
The name, strings and hex values above are placeholders, not a reviewed palette.
