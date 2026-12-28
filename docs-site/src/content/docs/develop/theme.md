---
title: "Build a theme"
description: "Add a theme pack to lazyNotch: scaffold it, fill in its look, register it as a theme extension and prove it with tests and stills."
---

Add a theme pack to lazyNotch: scaffold it, fill in its look, register it as a theme extension and prove it with tests and stills.

<dl class="glance">
<div><dt>What you touch</dt><dd>One new pack file, string keys. The scaffolder adds the pack to <code>ThemePack.allPacks</code> and its entry to <code>ThemeExtension.all</code>.</dd></div>
<div><dt>Rebuild</dt><dd>Required. Themes are compiled in; there is no runtime loading.</dd></div>
<div><dt>Default</dt><dd>Off, for new and existing users. Users switch it on in Settings › Extensions › Themes.</dd></div>
<div><dt>Easy to miss</dt><dd>The new tagline (<code>momentsLabel</code>) needs five translations, and <code>DESIGN.md</code> and <code>PRODUCT.md</code> list every pack.</dd></div>
</dl>

## The path {#path}

Paths are relative to `lazynotch/lazynotch/` unless they start with `scripts/`. You need a working build; see [Build, test and capture](/lazynotch/docs/develop/index.html#build-test).

[DESIGN.md](https://github.com/harshaanNihal/lazynotch/blob/planner/DESIGN.md) holds the theme rules.

1. [Scaffold the pack](#scaffold) with `scripts/new-theme.sh`.
2. [Fill in](#fields) palette, type, avatar, corners, motion and glow, and add [code-backed parts](#code-backed) if you want them.
3. [Check the theme extension entry](#register), and merge a pair into one entry.
4. <span class="tag">Optional</span> Make a light and dark pair: [twins](#twins).
5. Check [contrast](#contrast), add [strings](#strings-fonts) (and a font if you need one).
6. Run the [tests](#tests), then [capture stills](#stills).

## Scaffold the pack {#scaffold}

```sh title="Terminal"
scripts/new-theme.sh [--dry-run] <id> "<Display Name>" <dark|light>
scripts/new-theme.sh --dry-run ember "Ember" dark
```

The `id` must be lowercase kebab-case (`^[a-z][a-z0-9]*(-[a-z0-9]+)*$`). The script refuses an id, alias, name, registry entry or file name (case-insensitive) that already exists. `--dry-run` shows what it would do.

It writes `Extensions/Themes/ThemePack+<PascalName>.swift` from a dark or light seed template and inserts `.<camelName>,` into `ThemePack.allPacks` in `Theme/ThemePacks.swift` and a `ThemeExtension` entry into `ThemeExtension.all`. No Xcode project edit is needed.

The file must be named `ThemePack+<static name>.swift` and hold exactly one `static let <name>: ThemePack` with one `ThemePack(id:)`. Every pack file must be in `allPacks` and the other way round; `ThemePackRegistryTests` checks both.

:::note[Note]
The scaffolder adds the `ThemeExtension` entry and its printed checklist has a Gallery step. Without that entry the pack never appears in the gallery. See [the entry](#register).
:::

<details class="more">
<summary>Details: the seed templates</summary>

The dark seed has Square corners and `colorScheme: nil`. The light seed has Round corners and `colorScheme: .light` with `band: ThemePack.night.palette`. Both start with Mono type, the Dot avatar, Calm motion, Soft glow, the `.glowReveal` moment, and commented-out `twinId`, `backdrop` and `creature` stubs.

</details>

## Fill in the pack {#fields}

A pack is a `ThemePack`. Fields, in constructor order: `id`, `aliases`, `displayName`, `accentLabel`, `momentsLabel`, `palette`, `typography`, `avatar`, `corners`, `motion`, `glow`, `colorScheme`, then the optional `twinId`, `moments`, `backdrop`, `creature` and `framing`.

| Field | What it takes |
| --- | --- |
| `palette` | A seed function call with hex values. Ground, well, the ink levels (primary, secondary, dim and dim text), `slateDeep`, the alive colour and the fault colour. |
| `typography` | `ThemeTypography(design:customFamily:)`: a system design (`.rounded`, `.default`, `.serif`, `.monospaced`) or a bundled family name. `dataFamily` gives tabular figures; `headlineFollowsPack` sets page headlines in the pack’s face. |
| `avatar` | `.glow`, `.orb`, `.monogram`, `.dot` or `.sunDisc`. |
| `corners` | `.round`, `.soft` or `.square`. |
| `motion` | `.lively`, `.calm` or `.still`. |
| `glow` | `.off`, `.soft` or `.bright`. |
| `colorScheme` | `.light` for a light pack, otherwise `nil`. |
| `accentLabel`, `momentsLabel` | Localized strings. The accent label is shown as **Default (*label*)**; the moments label is the card’s tagline. |
| `id`, `aliases`, `displayName` | Plain strings. Aliases are lowercase and serve old stored ids and `NOTCHDECK_THEME` shorthands. `displayName` is not translated. |

Start from this template, from `Theme/Packs/README.md`. The name and hex values are placeholders, not a reviewed palette. `ThemePalette.dark(...)` and `ThemePalette.light(..., band:)` come from `Theme/ThemePalette+Seeds.swift`. Amber (Needs you), the black notch band and the provider tones are not parameters.

```swift title="Extensions/Themes/ThemePack+Example.swift"
extension ThemePack {
    /// Example: one sentence naming the world.
    static let example: ThemePack = {
        func hex(_ r: Double, _ g: Double, _ b: Double) -> Color {
            Color(red: r / 255.0, green: g / 255.0, blue: b / 255.0)
        }
        let palette = ThemePalette.dark(
            ground: hex(3, 11, 7),            // #030B07
            well: hex(10, 25, 18),            // #0A1912
            inkPrimary: hex(201, 247, 220),   // #C9F7DC
            inkSecondary: hex(134, 196, 162), // #86C4A2
            inkDim: hex(94, 156, 121),        // shapes, 3:1 on ground
            inkDimText: hex(110, 172, 137),   // small text, 4.5:1
            slateDeep: hex(31, 58, 44),       // #1F3A2C
            alive: hex(61, 245, 160),         // #3DF5A0
            fault: hex(255, 107, 107)         // within 25 deg of red
        )
        return ThemePack(
            id: "example",
            displayName: "Example",
            accentLabel: String(localized: "Green"),
            momentsLabel: String(localized: "Scan lines · slow reveal"),
            palette: palette,
            typography: ThemeTypography(
                design: .monospaced, customFamily: nil,
                headlineFollowsPack: true),
            avatar: .monogram,
            corners: .square,
            motion: .calm,
            glow: .bright,
            colorScheme: nil,
            moments: [.glowReveal]
        )
    }()
}
```

## Plain values and code-backed parts {#code-backed}

Most fields are plain values. Six parts of a pack are chosen from the built-in set or need drawing code.

| Part | Kind | Notes |
| --- | --- | --- |
| `framing` | Plain values | `ThemeFraming(strokeWidth:strokeOpacity:usesPrimaryStroke:shadowOffset:)`. The default `.none` keeps borderless chrome. |
| `moments` | Built-in options | `.glowReveal` is shareable. `.needsYouLeak`, `.rakedArcs`, `.liftShadow` and `.feedRail` belong to Night, Fern, Daylight and Neo Mirai, and a test holds that. A new moment needs core code in the shared views. |
| `backdrop` | Code | A `ThemeEffect(id:) { ctx in ... }` drawing closure, hosted by `PanelGround`. |
| `creature` | Code | A `ThemeCreature(id:label:) { ctx in ... }` drawing closure, hosted by `GlowPet`. |
| `mascot` | Built-in options | A `MascotKind` from the Mascots list as the pack’s own creature, in place of `creature`. It shows until the user picks an Avatar or a mascot. |
| `layout` | Built-in options | `.standard`, `.focusCard` (Omarchy) or `.moment` (Clawdius): the panel’s first page and its size. A new layout needs core code in `Views/CardLayouts/`. `look` sets the Clawdius spacing: `.soft`, `.compact` or `.dense`. |

### Backdrop rules

- It draws only below the notch band and under content. Text keeps 4.5:1 over every pixel, and a test checks it.
- It is dropped when macOS **Increase contrast** is on.
- Read colours from `ctx.theme.palette`.
- An animated backdrop wraps its drawing in a paused `TimelineView` and uses `ctx.animates` to pick its phase (see Details).

```swift title="Extensions/Themes/ThemePack+Example.swift"
private extension ThemeEffect {
    /// Faint scan lines of the alive colour.
    /// Static, so ctx.animates is not read.
    static let exampleScan = ThemeEffect(id: "example-scan") { ctx in
        let line = ctx.theme.palette.aliveFill.opacity(0.05)
        Canvas { context, size in
            for y in stride(from: 0, to: size.height, by: 3) {
                let row = CGRect(x: 0, y: y, width: size.width, height: 1)
                context.fill(Path(row), with: .color(line))
            }
        }
    }
}
```

Then pass `backdrop: .exampleScan` to the pack.

### Creature rules

- Name `avatar: .dot` with it. A test requires it, because every other style brings its own beat or eyes.
- Draw inside `ctx.size` by `ctx.size`. The host clips to that frame and adds the needs-you badge, the bob and the glow.
- Colours arrive resolved: `ctx.color` for the mood, `ctx.ink` for marks on the body, `ctx.outline` for the avatar ring. Never pick amber, fault or a band role yourself.
- Working, idle and asleep must differ by shape in one colour; a test checks it.
- The user’s Avatar pick or a mascot replaces the creature. Its `label` appears as **Default (*label*)**.

<details class="more">
<summary>Details: animation phase, sizes and lane rules</summary>

An animated backdrop wraps its drawing in `TimelineView(.animation(minimumInterval: 1.0 / 12, paused: !ctx.animates))` and uses `ctx.animates ? context.date.timeIntervalSinceReferenceDate : 0` as its phase.

A creature frame is 6 to 34 pt times the panel scale. `ctx.phase` is seconds, and 0 whenever the host holds still (Reduce Motion, Still, a paused view, asleep, or Glow off unless it needs you).

Pack files have lane rules, enforced by `ThemePackRegistryTests`: no `ThemeStore.`, `NightPalette.`, `TerminalColors.`, `repeatForever`, `Timer`, `.blur(` or `.shadow(`, and any `TimelineView(` line must contain `paused:`.

</details>

## Register the theme extension {#register}

`scripts/new-theme.sh` adds one entry to `ThemeExtension.all` in `Extensions/Host/ThemeExtension.swift`. The extension id equals the pack id. For a twin pair, merge both ids into one entry.

```swift title="Extensions/Host/ThemeExtension.swift"
ThemeExtension(id: "ember", packIds: ["ember"]),
ThemeExtension(id: "velvet-linen", packIds: ["velvet", "linen"]),
```

Without the entry the pack never shows in the gallery, because `isPackOn` is false, and `ThemeExtensionsTests` fails. The extension is stored under `extension.theme.<id>` and starts off. Users switch it on in **Settings › Extensions › Themes**, where its row is named from the pack names, for example **Velvet &amp; Linen**. Night and Daylight are the only packs outside this list.

## Twins <span class="tag">Optional</span> {#twins}

For a light and dark pair, set `twinId` on both halves, each naming the other, one light and one dark. A light pack must declare `colorScheme: .light` and its ground must really be light; tests check both ways. The second half can reuse the first half’s backdrop, creature and framing, as Volt Paper, Swiss Carbon and Quartz do. Put both in one `ThemeExtension`.

## Contrast rules {#contrast}

- Keep the hue of the alive colour clear of amber, the provider tones and fault. The alive fill, ink and band colour sit 25 degrees or more from amber, every provider tone and the pack’s fault. Fault stays within 25 degrees of pure red.
- Text inks reach 4.5:1 on the ground and the well. `inkDimText` is the small-text ink; `inkDim` is for shapes at 3:1.
- Give `slateDeep` and `bandSlateDeep` 3:1 on the ground and on black, because the host draws no asleep ring for a pack creature.
- A backdrop must keep text at 4.5:1 over every pixel.

`ThemeContractTests` loops over `allPacks` and checks these, so a pack that breaks a rule fails without a per-pack test.

## Strings and fonts {#strings-fonts}

Add these keys to `Localizable.xcstrings`, in `ja`, `ko`, `vi`, `zh-Hans` and `zh-Hant`. `ThemePackRegistryTests` and `LocalizationCoverageTests` stay red until they exist.

- the `momentsLabel` key;
- the `accentLabel` key, if the colour name is new;
- the creature’s `label` key, if there is one.

<span class="tag">Optional</span> For a custom font, drop the `.ttf` into `Resources/Fonts/` with its licence file (the existing ones are `OFL-ChakraPetch.txt` and `OFL-AzeretMono.txt`). Every `.ttf` is registered at launch, so no code is needed. Name the family in `ThemeTypography(customFamily:)`.

## Tests {#tests}

Optionally add `Tests/ThemePack<Name>Tests.swift` with exact hexes and style, like `ThemePackVelvetTests`. Then run the registry, contract, extension and localization suites, and the full suite. The default `scripts/test.sh` leaves out `ThemeContractTests`, so finish with `all`.

```sh title="Terminal"
xcodebuild test -project lazynotch/lazynotch.xcodeproj -scheme lazynotch \
  -destination 'platform=macOS,arch=arm64' -derivedDataPath build/test \
  CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO \
  -only-testing:Tests/ThemePackRegistryTests \
  -only-testing:Tests/ThemeContractTests \
  -only-testing:Tests/ThemeExtensionsTests \
  -only-testing:Tests/LocalizationCoverageTests
CI=1 scripts/test.sh all
```

Then render the previews twice and compare them. An effect that reads the clock while `animates` is false shows up as a difference.

```sh title="Terminal"
scripts/theme-previews.sh ember-a /tmp/ember-a
scripts/theme-previews.sh ember-b /tmp/ember-b
```

<details class="more">
<summary>Details: what the previews render</summary>

The previews render each pack’s gallery card, ink sheet and closed-notch preview. Compare the two folders with the `pxdiff.swift` tool in `docs/research/2026-12-18-themes-2/`.

</details>

## Capture stills {#stills}

A new pack needs no edit in `shots.sh`; it reads pack ids from the registry. Build the Debug app first (`-derivedDataPath build`, `ENABLE_DEBUG_DYLIB=NO`), then capture only your theme.

```sh title="Terminal"
scripts/shots.sh --only ember/panel-fleet
scripts/shots.sh --only ember
```

Every pack gets a shared subset: the closed notch idle, working and waiting, and the Fleet, Usage, Day, Music and Themes panels. `--only` matches a substring of `<theme>/<shot>` and can repeat. Output goes to `design/shots` in the main checkout as PNGs plus `manifest.json` and an `index.html`.

The script takes over the screen and restores your preferences and the installed app when it exits; see [Build, test and capture](/lazynotch/docs/develop/index.html#build-test). To preview a pack by hand in a Debug build, set `NOTCHDECK_THEME=ember`, and optionally `NOTCHDECK_THEME_OVERRIDES='{"glow":"bright"}'`.

## Existing installs {#existing}

A pack added in a later version is off for existing and new users alike, because the migration enables only the theme extensions that existed when it ran. Users switch it on in **Settings › Extensions**.

## Checklist {#checklist}

- Scaffolded with `scripts/new-theme.sh`; file named `ThemePack+<Name>.swift`; entry in `ThemePack.allPacks`.
- `ThemeExtension(id:packIds:)` in `ThemeExtension.all` (added by the scaffolder), both twins in one entry.
- Palette, typography, avatar, corners, motion and glow filled in; placeholder hexes replaced.
- `twinId` on both halves for a pair; light pack has `colorScheme: .light`.
- Backdrop and creature follow their rules; a creature pack names `avatar: .dot`.
- Contrast: inks at 4.5:1, hue clear of amber, providers and fault.
- Catalog strings in five languages; fonts and licences added if needed.
- `scripts/test.sh all` passes; previews rendered twice and identical.
- Stills captured with `scripts/shots.sh --only <id>`.
- Preview images of your theme attached to the pull request.
- `DESIGN.md` (pack subsection, Signature Moments line, hue in the Provider Hue Rule) and `PRODUCT.md` (Theming pack list) updated; in `README.md`, the theme count and the picture `assets/theme-gallery.png`.
