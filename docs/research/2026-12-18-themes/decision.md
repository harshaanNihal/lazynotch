# Theme decision (2026-12-18, swarm themes-df47, author: fable)

Base for all work: `../lazynotch-shots-island`, branch `polish/shots-island` at `6ed346b`. The inventory cites `08f7c44`; line numbers have drifted, so this document names symbols, not lines. Every number below was computed with a port of the app's own `contrastRatio`, HSV hue, `mix`, `darkened(againstAll:)`, `readable` and `increasedContrast()`; none is copied from the research files.

**Decisions in one screen**

| | Decision |
|---|---|
| New packs | Two, built as one light/dark pair: **Velvet** (dark) and **Linen** (light). No third pack this round. |
| System, in order | S1 Match system appearance · S2 contract test and preset filter · S3 saved mix card · S4 reach (Font reaches headlines, row hints) · S5 Increase Contrast status inks (waits for the owner, E2) |
| Harness | One XCTest class that writes PNGs with `ImageRenderer`, switched on by an env var. Merged first. |
| Fonts | System New York (`.serif`). Nothing bundled, no licence to add. |

---

## A. New packs: Velvet and Linen

**Why two, not three.** Both researchers proposed the same three gaps: a warm light pack, a violet dark pack, a sharp technical light pack. The third is "Minimal Mono, light"; Daylight plus Customize (Font: System, Corners: Square, Avatar: Dot) already reaches it, and S3 lets the user keep that mix as a card. Two packs take the light share from 1 of 6 to 2 of 8 and give "Match system" a second pair. The technical light pack is the first candidate for a later round.

**Hue budget (measured from the code values).** `refero.md` puts Codex at about 217°; the real value is 236.1°, so its Vellum iris (254.2°) and Dusk Ledger (255.5°) are 18.1° and 19.4° from Codex and fail. The violet darks at 255° to 272° (refero's Dusk Ledger, agy's Dusk Violet) also sit on the Lilac accent (267.0°) and the `acceptEdits` purple (260.0°).

| Reserved colour | Code value | Hue |
|---|---|---|
| Needs-you amber | #FFB454 | 33.7° |
| Claude orange (`claudeTone`) | #D97857 | 15.3° |
| Devin yellow (`devinTone`) | #F5CC42 | 46.3° |
| Antigravity teal (`TerminalColors.antigravityAccent`) | #4FC3D7 | 188.8° |
| Codex blue (`codexTone`) | #666FF1 | 236.1° |
| Fault red (per pack) | #FF4D4D to #C31E25 | 357° to 0° |

With 25° clearance the open alive hues are 71° to 164° (greens) and 261° to 335° (violet to magenta). Every existing pack is green, yellow or blue. Both new packs take **Orchid, 307.8°**, the exact `AccentChoice.orchid.fill` (#F5B0EC), so `ThemePack.accentChoice` matches it and the Accent row does not offer it twice.

### A1. Character (both packs)

| Field (`ThemePack`) | Velvet | Linen |
|---|---|---|
| `id` / `displayName` | `velvet` / "Velvet" | `linen` / "Linen" |
| Mood | A reading room at night: plum-black field, lilac-white ink, one orchid light. | The same room by day: warm linen paper, plum-black ink, orchid beads ringed in ink. |
| Refero families | Dark and luminous ("premium dark", one accent as the only light) | Editorial and print ("cream and serif") |
| `typography` | `ThemeTypography(design: .serif, customFamily: nil)` | same |
| `avatar` | `.glow` | `.orb` |
| `corners` | `.soft` | `.soft` |
| `motion` | `.calm` | `.calm` |
| `glow` | `.bright` (first pack to default to it) | `.off` |
| `colorScheme` | `nil` | `.light` |
| Twin (S1) | Linen | Velvet |
| `accentLabel` | "Orchid" (existing string) | "Orchid" |
| `momentsLabel` | "Relit · slow reveal" | "Leaf light · linen grain" |
| Moments that play | Relit (style-gated to `.glow`, no code). Glow reveal: add `velvet` to `CreatureSignature.revealsGlow`. The needs-you leak stays Night's. The wake glow already takes `aliveFill`, so it blooms orchid. | Leaf light (style-gated to `.orb`, no code). Paper grain: add `linen` to `FernPaperGrain.isEnabled` (off under Increase Contrast, as in Fern). Lift-and-shadow stays Daylight's. |

Named signatures stay exclusive (light under the door, lift and shadow, raked arcs, rail). The two shared effects are ones no existing card names (E3).

### A2. Palette (`ThemePalette` roles)

| Role | Velvet | Linen |
|---|---|---|
| `bandBlack` | #000000 | #000000 |
| `ground`, `panelTop`, `panelMid`, `panelBottom` | #1C111F | #F4EFE6 |
| `panelTopLocation` | `nil` | `nil` |
| `well` | #2B1D30 | #E8E0D3 |
| `inkPrimary` | #F2E8F3 | #241A28 |
| `inkSecondary` | #BFAEC3 | #594C5E |
| `inkDim` | #84728A | #716376 |
| `inkDimText` | #A090A6 | #625466 |
| `slateDeep` | #523F58 | #B7ABB9 |
| `aliveFill` | `AccentChoice.orchid.fill` #F5B0EC | `AccentChoice.orchid.fill` #F5B0EC |
| `aliveInk` | = `aliveFill` | #8F2480 |
| `needsYouFill` | #FFB454 (`1.0, 0.706, 0.329`) | #FFB454 |
| `needsYouInk` | = `needsYouFill` | #855300 |
| `fault` | #FF6B6B | #B81B22 |
| `onAccent` | `ground` | `inkPrimary` |
| `onBubble` | `inkPrimary` | #F2E8F3 (no pure white) |
| `avatarRing` | `nil` | `inkPrimary` |
| `bandInk` | `inkPrimary` | #F2E8F3 |
| `bandInkSecondary` | `inkSecondary` | #BFAEC3 |
| `bandWell` | `well` | #2B1D30 |
| `bandAlive` | `aliveFill` | #F5B0EC |
| `bandNeedsYou` | #FFB454 | #FFB454 |
| `bandSlate` | `inkDim` | #84728A |
| `bandSlateDeep` | `slateDeep` | #523F58 |
| `bandOnAccent` | `ground` | #1C111F |
| `bandFault` | `fault` | #FF6B6B |
| Provider tones, chart shades, `claudeOrange` | `ThemePack.night.palette.*` | `ThemePack.night.palette.*` |
| `planMode`, `acceptEdits`, `bypassPermissions`, `gitBranch`, `pullRequest`, `green`, `bubbleLink`, `chip*` | Night's values | Daylight's values |
| `autoMode` | `inkSecondary` | `inkSecondary` |
| `iMessageBlue`, `promptBubbleFill` | Night's (#0062CC bubble) | Night's |
| `promptBubbleInk` | `inkPrimary` | `onBubble` |
| Finish | `.tunedSecondaryTones(tint: inkPrimary, share: 0.14)` | same |

Linen's band roles are Velvet's hexes written as literals, so the two pack files do not depend on each other.

### A3. Contract numbers

Hue distance (pass is 25° or more):

| Colour | Hue | Amber | Claude | Devin | Antigravity | Codex | Own fault |
|---|---|---|---|---|---|---|---|
| Orchid fill #F5B0EC (both packs, band and panel) | 307.8° | 85.9 | 67.5 | 98.5 | 119.0 | 71.7 | 52.2 / 49.5 |
| Linen `aliveInk` #8F2480 | 308.4° | 85.3 | 66.9 | 97.9 | 119.6 | 72.3 | 48.9 |
| Velvet `fault` #FF6B6B | 0.0° | 33.7 | n/a | n/a | n/a | n/a | n/a |
| Linen `fault` #B81B22 | 357.3° | 36.4 | n/a | n/a | n/a | n/a | n/a |

Orchid is also 40.8° from Lilac and 47.8° from `acceptEdits`, and 98° or more from lime, gold, sky and sage. Tuned chip tints stay 40° or more from amber in both packs.

Contrast (text needs 4.5, shapes 3.0):

| Check | Velvet | Linen |
|---|---|---|
| `inkPrimary` on ground / well | 15.32 / 13.33 | 14.63 / 12.79 |
| `inkSecondary` on ground / well | 8.75 / 7.61 | 7.00 / 6.12 |
| `inkDimText` on ground / well | 6.12 / 5.32 | 6.15 / 5.38 |
| `inkDim` on ground (shape) | 4.14 | 4.89 |
| `aliveInk` on ground / well | 10.71 / 9.31 | 6.71 / 5.87 |
| `needsYouInk` on ground / well | 10.36 / 9.01 | 5.67 / 4.96 |
| `fault` on ground / well | 6.58 / 5.73 | 5.70 / 4.98 |
| Working, needs-you, idle avatar on ground | 10.71, 10.36, 4.14 | ring `inkPrimary` 14.63 |
| `promptBubbleInk` on #0062CC | 4.87 | 4.87 |
| Worst tuned secondary tone (ground / well) | `planMode` 6.17 / 5.37 | `planMode` 5.34 / 4.67 |
| `testLightPackInksHoldOnTheirOwnWash`: alive chip, alive pill, fault chip, `green` | n/a | 5.72, 5.91, 4.85, 5.68 |
| Band on #000000: `bandInk`, `bandInkSecondary` | 17.61, 10.06 | same hexes |
| Band on #000000: `bandAlive`, `bandNeedsYou`, `bandFault`, `bandSlate` | 12.30, 11.91, 7.57, 4.76 | same hexes |
| Header icon: `mix(bandWell, bandInk, 0.7)` on `bandWell` | 7.21 | same hexes |
| Ground against the black band | 1.15 (Night 1.09, Fern 1.20) | n/a |
| Well against ground | 1.15 | 1.14 |

Daylight's own inks do not carry over: on Linen's well #8C5902 gives 4.52 and #C31E25 fails the wash test at 4.43. That is why Linen has its own `needsYouInk` and `fault`.

**One risk to judge by eye.** Linen's `aliveInk` (deep magenta) and `fault` (crimson) pass the rule at 48.9° but are 1.18:1 apart in lightness, and `usageColor` puts both on one scale (under 50% and 90% or more). The harness sheet shows them side by side. If they read alike, the fallback is `aliveInk` #84278F (293.7°, 6.87 / 6.01 on ground / well, 63.7° from fault, 57.5° from Codex).

### A4. Increase Contrast (`increasedContrast()`, computed)

| | Velvet | Linen |
|---|---|---|
| Lifted `well` (against ground) | #3B2D40 (1.42) | #D0C8BE (1.44) |
| `inkSecondary` on ground / lifted well | #DED1E0, 12.41 / 8.71 | #392E3E, 11.22 / 7.79 |
| `inkDimText` on ground / lifted well | #C9BCCC, 10.05 / 7.06 | #433747, 9.77 / 6.78 |
| `avatarRing` | `inkPrimary` | `inkPrimary` |
| `aliveInk`, `needsYouInk`, `fault` on lifted well | 7.51, 7.27, 4.62 | 4.66, **3.93**, **3.96** |
| Other | glow and reveal unchanged | paper grain off |

Linen's two dips are a gap in the system, not in the pack: every existing pack has it today (S5 table). If the owner approves S5, Linen resolves to `needsYouInk` #784B00 and `fault` #A7191F under Increase Contrast only. If not, Linen ships with those two hexes as its base inks instead (6.54 / 5.72 on ground / well, 4.52 and 4.53 on the lifted well, wash test 5.62 and 5.55), so the new pack never has the gap.

### A5. Why each is distinct

| Pack | Nearest existing | What differs |
|---|---|---|
| Velvet | Night (same creature) | Ground hue 287° plum against 229° navy; orchid against lime (122° apart); New York against SF Rounded; bright glow against soft; soft corners against round; calm against lively; flat field against Night's five-stop fade. It is the only other pack with glow on, so the difference survives mascots: the glow under a mascot is orchid. |
| Velvet | Fern (same serif) | Plum against moss ground; orchid glow creature against sage orb with no glow. |
| Linen | Daylight (same lightness, 1.02:1) | Warm paper (39°) against cool blue-white (218°); plum-black against navy ink; orchid against lime; New York against SF Rounded; paper grain. |
| Linen | Fern (same grammar) | Only the palette differs: Linen shares Fern's face, orb, soft corners, calm motion, no glow, leaf light and grain. They cannot be mistaken, because one is light and one dark (grounds 15.3:1 apart) and orchid is 164.5° from sage. This is the same relation Daylight has to Night. |
| Both | Minimal Mono, Neo Mirai, Lab | Different face, avatar, corners and hue family in every case. |

### A6. Builder notes

- One file per pack: `lazynotch/lazynotch/Theme/Packs/ThemePack+Velvet.swift` and `ThemePack+Linen.swift`, each an `extension ThemePack { static let velvet: ThemePack = { ... }() }` in the shape of `ThemePack.fern`. The project uses synchronized folders, so new files need no project edit.
- Registry lines (shared, see D): `allPacks` becomes `[.night, .daylight, .minimalMono, .neoMirai, .lab, .fern, .velvet, .linen]` so twins share a gallery row; `pack(id:)` gains `"velvet"` and `"linen"`; `accentLabel` and `momentsLabel` gain one case each.
- Write hexes as `Color(red: n / 255.0, ...)` like the other packs. Do not touch any existing pack's values.
- Gate edits: Velvet edits only `CreatureSignature.revealsGlow` (and its assertion in `CreatureSignatureTests`); Linen edits only `FernPaperGrain.isEnabled`.

---

## B. System work, in priority order

| # | Item | Today | Acceptance criteria |
|---|---|---|---|
| S1 | **Match system appearance.** Pairs: Night ↔ Daylight, Velvet ↔ Linen. | Not built | (a) `ThemePack.twin` reads a table in new `Theme/ThemeTwins.swift`; a test asserts each pair resolves both ways and has opposite lightness. (b) `ThemeStore.followsSystem`, stored under a new `AppSettings` key, default off. (c) The system value is injected through `init` like `increaseContrast` and observed on `NSApp.effectiveAppearance`, never on the panel or a SwiftUI scheme (the panel sets its own appearance from the theme and would loop). (d) The pick stays the pick: `packId` and its stored overrides never change on a flip, and a flip never calls `select(_:)`. `currentPack` becomes the shown pack: the pick, or its twin when following, a twin exists and the pick's lightness differs from the system. (e) The twin keeps its own overrides in a second stored `ThemeSelection` (new key). The first time the twin shows, it is seeded from the pick's overrides without `colours`, normalised for the twin. `ThemeStore.overrides` reads and writes the shown side and normalises against the shown pack, so Customize, Reset and "Customized" need no change and an edit on one side cannot strip the other. `select(_:)` and `apply(_:)` discard the twin slot. (f) `NOTCHDECK_THEME` pins the pack; nothing follows. (g) UI: a `SettingsToggleRow` "Match system appearance" above the gallery with "Night in dark mode, Daylight in light mode." or "Lab has no light twin, so it stays."; the check sits on the shown pack and the other twin's card reads "In dark mode" or "In light mode"; clicking either card of the shown pair changes nothing (no `select`, no reset). (h) New `ThemeFollowSystemTests`: flip shows the twin and keeps `packId`; seed; **round trip**: edit Corners and Accent while the twin shows, flip back, the pick's overrides (including a hidden Alive colour) are unchanged, flip again, the twin's edits are still there; no twin stays put; env pin; reload. |
| S2 | **Contract test: every pack × accent × curated preset.** | Loops packs × accents only; no preset loop | New `ThemeContractTests`. (a) Hard contract, for each pack × (no accent + 5 accents), alone and again with each editable role's `presets(in:)` hex applied: `bandBlack` is #000000; `bandInk` and `bandInkSecondary` hold 4.5 on black; `bandAlive`, `bandNeedsYou`, `bandFault`, `bandSlate` hold 3.0; the header icon mix holds 3.0; `aliveInk` holds 4.5 on ground and well; `needsYouFill` is still #FFB454. (b) With no accent, `ThemePalette.warnings` is empty for every curated preset. Known day-one failures: the status rows offer the pack's own `fault` to Alive and `aliveFill` to Failed and Resting, and Coral to Alive. Fix by filtering inside `presets(in:)` (signature unchanged), never by changing a pack colour; a row that drops under 3 presets is topped up from the pack's own tones (`inkDim`, `slateDeep`, `inkSecondary`). With an accent chosen, a hue warning may still show (a Resting pick near that accent); that stays "warn, never block". (c) Pack rule: a pack's alive fill, ink and band colour are 25° or more from amber, each provider tone and the pack's fault. Exempt by id, with a comment that these are owner-kept: `night`, `daylight`, `minimal-mono` (lime, 23.5° from Devin), `neo-mirai` (gold, 0.4° from Devin, 12.1° from amber), `lab` (sky, 17.9° from Antigravity). The test also asserts that each exempt pack still fails, so the list cannot grow quietly. (d) Accents are outside rule (c): their existing tests (25° from amber and from Antigravity teal) stay. Glacier is 21.3° from Codex and Lime 23.5° from Devin; both are owner-kept and not re-tested. |
| S3 | **Saved mix as a card ("My Night").** | Not built | (a) New `Theme/ThemeMix.swift`: `ThemeMix { id, name, packId, overrides }` in its own small observable store, persisted under a new key; a mix whose pack is unknown is dropped on load. (b) "Save as theme" is a `PanelTextAction` beside "Reset to X defaults", shown when the shown overrides are not empty and no mix equals them. It names the mix "My Night", then "My Night 2". (c) Mix cards follow the pack cards in the same grid, drawn by `ThemePackCard` with the line "From Night"; a click calls `apply(ThemeSelection)`; the mix card takes the check when the shown pack and overrides equal it. (d) "Delete theme" in the card's context menu and as a VoiceOver action. (e) New `ThemeMixTests`: save, apply, delete, reload, naming. Rename and export are left out; add when asked. |
| S4 | **Reach.** | TH22 and §10 item 1 partial | (a) In `ResolvedTheme.resolve`, a Font override sets `headlineFollowsPack: true`, so Night + Font: Mono gets mono headlines; packs with no override are unchanged. No assertion in `testLabAndNeoMiraiHeadlinesFollowThePackAndDataFaceIsAzeret` breaks; only its comment goes stale. DESIGN.md's headline line gains "or a Font override". (b) Always-on row hints: Accent "Creatures, meters and the notch ring." (the custom-colour hint still wins), Font "Body text, kickers and headlines.", Corners "Wells, cards and monogram tiles." (c) `risesFromBaseline` in `FlockStrip` follows `resolved.avatar == .sunDisc`, so the sunrise mask is style-gated like its beat (TH28). (d) New `ThemeReachTests`. |
| S5 | **Increase Contrast keeps status inks readable on the lifted well.** Waits for E2. | Gap in every existing pack | `increasedContrast()` runs `readable(_:)` on `aliveInk`, `needsYouInk` and `fault` after the well lift. New `ThemeIncreaseContrastTests`: all three hold 4.5 on ground and lifted well in every pack; fills and band roles are unchanged. |

What S5 changes, under Increase Contrast only (ratio on a selected row today, then after):

| Pack | Ink | Today | After |
|---|---|---|---|
| Night | `fault` #FF4D4D | 4.17 | #FF5D5D, 4.53 |
| Daylight | `aliveInk` #5F690A, `needsYouInk` #8C5902, `fault` #C31E25 | 3.65, 3.65, 3.66 | #525A09, #784C02, #A71A20 (4.53 to 4.57) |
| Minimal Mono | `fault` #FF4D4D | 3.93 | #FF6767, 4.55 |
| Neo Mirai | `fault` #FF5C8A | 3.84 | #FF789E, 4.53 |
| Lab | `fault` #EF5C58 | 3.91 | #F1716E, 4.52 |
| Fern | `fault` #FF6B6B | 4.32 | #FF7272, 4.53 |
| Linen | `needsYouInk`, `fault` | 3.93, 3.96 | #784B00, #A7191F |
| Velvet | none | holds | unchanged |

**Status corrections to the inventory, and what to skip**

| Item | Verdict | Why |
|---|---|---|
| TH2 well picks on the band | Done; skip | The guard in `applyColourOverrides` tests `mix(pick, bandInk, 0.7)` on the full pick, which is the hover state of `PanelHeaderButton`. Rest state has more contrast. S2 keeps it locked. |
| TH4 mascots hide the avatar | Done as decided; skip | Owner chose the pointer under the Avatar row; it shipped. Mascots become an add-on later. |
| TH30 and "overrides carry across switches" | Done as approved; no change | `select(_:)` keeps Font, Corners, Motion, Glow and resets Avatar, Accent, colours with Undo; tests and DESIGN.md lock it. The S1 flip does not pass through `select`, so nothing is lost at sunset. Memory for every pack is not needed; S1 adds one slot for the twin. |
| TH28 moment gating | Rule already holds | Creature moments are style-gated and ground moments pack-gated, which is the approved rule. Only the sunrise mask is left (S4c). |
| Signature moment on card hover (§10 item 3) | Skip | Cards already wake their creatures on hover; the pinned preview shipped. |
| TH12 control idioms, TH31 corners reach | Skip | Not re-audited; no evidence of a current defect. |
| Third pack, bundled fonts, new avatar style, corner or density tokens | Skip | Redesign, not polish; system faces cover both packs. |
| Theme JSON export, terminal palette import, Focus-bound pack (agy) | Skip | Not requested. |

---

## C. Offscreen visual-check harness

| Part | Spec |
|---|---|
| File | New `lazynotch/Tests/ThemePreviewRenderTests.swift` (hosted test, macOS 15, `ImageRenderer`, `@MainActor`). |
| Switch | Env var `NOTCHFLY_THEME_PREVIEWS` holding an **absolute** output directory (builders work in worktrees). Unset: `XCTSkip`. `xcodebuild` only forwards variables with the `TEST_RUNNER_` prefix (see `man xcodebuild`). |
| Command | `TEST_RUNNER_NOTCHFLY_THEME_PREVIEWS=docs/research/2026-12-18-themes/previews/<unit> xcodebuild test -project lazynotch/lazynotch.xcodeproj -scheme lazynotch -derivedDataPath build -only-testing:Tests/ThemePreviewRenderTests CODE_SIGN_IDENTITY=- CODE_SIGN_STYLE=Manual DEVELOPMENT_TEAM= ENABLE_HARDENED_RUNTIME=NO`. Wrap it in `scripts/theme-previews.sh <absolute-dir>`. |
| `<packId>.png`, `<packId>-ic.png` | One sheet per pack from `ResolvedTheme.resolve(pack:overrides:increaseContrast:)`, scale 2, `isAnimationPaused` true: (1) the gallery card, `ThemePackCard`, selected, 168pt wide; (2) a 36pt black band with `GlowPet(size: 15, onBand: true, theme:)` in all four moods, "42%" in `bandInk`, "3 tools" in `bandInkSecondary`, a `bandWell` disc with a 70% `bandInk` glyph; (3) the ground with `GlowPet(size: 22, theme:)` in four moods, one line each in `inkPrimary`, `inkSecondary`, `inkDimText`, the words Busy, Needs you, Failed in `aliveInk`, `needsYouInk`, `fault`, "42%" and "95%" in `usageColor(forPercentUsed:)`, and the same lines again on a `well`; (4) mode, git and link tones, the five chip tints and the prompt bubble. Each label prints its measured ratio. |
| `all-cards.png` | Every card in the two-column gallery order, to judge the packs side by side. |
| `<packId>-notch.png` | The real `ClosedNotchPreview` after `ThemeStore.shared.apply(...)`. Under XCTest the shared store is an isolated suite. This one depends on machine state (music, Focus, slot settings); the sheets do not. |
| Code change | `ThemePackCard` in `ThemesSettingsView.swift` loses `private`. Nothing else in the app changes. |
| Fallback | If `ImageRenderer` returns nil or a blank image for a view, render an offscreen `NSHostingView` through `bitmapImageRepForCachingDisplay(in:)`. Never order a window front; never use ScreenCaptureKit. |
| Pass rule | With the variable set, the test **fails** unless every expected PNG exists, is non-empty and has at least two distinct pixel colours. |

`scripts/shots.sh` stays the tool for full surfaces; it captures only the app's own windows. The lead adds `subset velvet velvet ""` and `subset linen linen ""` to it at the end.

---

## D. Work split

All units branch from `polish/shots-island` at `6ed346b`. Common test command: `xcodebuild test -project lazynotch/lazynotch.xcodeproj -scheme lazynotch -derivedDataPath build -only-testing:Tests/<Class> CODE_SIGN_IDENTITY=- CODE_SIGN_STYLE=Manual DEVELOPMENT_TEAM= ENABLE_HARDENED_RUNTIME=NO`.

| Unit | Model | New files | Existing files touched | Test classes to run |
|---|---|---|---|---|
| U0 harness (C) | Sonnet | `Tests/ThemePreviewRenderTests.swift`, `scripts/theme-previews.sh` | `Views/ThemesSettingsView.swift` (one word) | `ThemePreviewRenderTests`, `ThemesGalleryTests` |
| U1 contract (S2) | Sonnet | `Tests/ThemeContractTests.swift` | `Views/ThemeColoursSection.swift` (`presets(in:)`); `Tests/ThemeCustomizeTests.swift` only if its two preset tests assert a filtered entry | `ThemeContractTests`, `ThemeTests`, `ThemeCustomizeTests` |
| U2 Velvet (A) | Sonnet | `Theme/Packs/ThemePack+Velvet.swift`, `Tests/ThemePackVelvetTests.swift` | registry lines; `Views/Signatures/CreatureSignature.swift`; `Tests/CreatureSignatureTests.swift` | `ThemePackVelvetTests`, `ThemeContractTests`, `ThemeTests`, `ThemeCustomizeTests`, `ThemesGalleryTests`, `ChartPaletteTests`, `EdgeGlowTests`, `NeoRailTests`, `CreatureSignatureTests`, then the harness |
| U3 Linen (A) | Sonnet | `Theme/Packs/ThemePack+Linen.swift`, `Tests/ThemePackLinenTests.swift` | registry lines; `Views/Signatures/FernPaperGrain.swift` | same as U2 with `ThemePackLinenTests` |
| U4 follow system (S1) | Sonnet | `Theme/ThemeTwins.swift`, `Tests/ThemeFollowSystemTests.swift` | `Theme/ThemeStore.swift`, `Core/AppSettings.swift`, `Views/ThemesSettingsView.swift` | `ThemeFollowSystemTests`, `ThemeTests`, `ThemesGalleryTests`, `ThemeCustomizeTests` |
| U5 saved mix (S3), same builder as U4, after it | Sonnet | `Theme/ThemeMix.swift`, `Tests/ThemeMixTests.swift` | `Core/AppSettings.swift`, `Views/ThemesSettingsView.swift`, `Views/ThemeCustomizeSection.swift` | `ThemeMixTests`, `ThemesGalleryTests`, `ThemeGalleryRowTests`, `ThemeCustomizeTests` |
| U6 reach (S4) | Sonnet | `Tests/ThemeReachTests.swift` | `Theme/ThemePacks.swift` (`resolve` only), `Views/ThemeCustomizeSection.swift` (hints), `Views/Fleet/FlockStrip.swift` | `ThemeReachTests`, `ThemeTests`, `ThemeCustomizeTests` |
| U7 strings and docs | Haiku | none | `Localizable.xcstrings` (ja, ko, vi, zh-Hans, zh-Hant), `DESIGN.md`, `PRODUCT.md`, `scripts/shots.sh` | `LocalizationCoverageTests` |
| U8 Increase Contrast (S5), only after a yes to E2 | Sonnet | `Tests/ThemeIncreaseContrastTests.swift` | `Theme/ThemePalette.swift` (`increasedContrast()`) | `ThemeIncreaseContrastTests`, `ThemeTests` |

The per-pack test files assert what the hard-coded lists in `ThemeTests` do not reach: id lookup, `colorScheme`, `panelTopLocation == nil`, the exact alive, amber and fault values, `accentChoice == .orchid`, and the A3 numbers that are not already looped. If E2 is a no, U3 swaps Linen's two inks as A4 says and U8 is dropped.

**Merge order.** U0 → U1 → U2, U3, U6 (built in parallel from U1) → U4 → U5 → U8 if approved → U7 → full suite, the harness for all eight packs, `shots.sh` for `velvet` and `linen` → fable review (`review.md`) → version bump to 0.21.0 by the lead.

**Conflicts the lead resolves**

| File | Who | Resolution |
|---|---|---|
| `ThemePacks.swift`: `allPacks`, `pack(id:)` | U2, U3 (same lines); U6 edits `resolve` only | Final order `..., .fern, .velvet, .linen`. |
| `ThemeLabels.swift`: `accentLabel`, `momentsLabel` | U2, U3 | One shared `case "velvet", "linen"` for Orchid; one moments case each. |
| `ThemesSettingsView.swift` | U0 (access level), U4 (toggle, selection by shown pack), U5 (mix cards; `rowBodyHeight` ids must include mix ids) | Sequential: U0, U4, U5. |
| `ThemeCustomizeSection.swift` | U6 (hints), U5 (Save action) | U6 first. |
| `Core/AppSettings.swift` | U4, U5 (one key each) | Same builder, in order. |
| `Localizable.xcstrings` | everyone's build rewrites it | Builders never commit it; U7 owns it. |
| `ThemeTests.swift` | nobody | New assertions go in the new test files. |
| `DESIGN.md`, `PRODUCT.md` ("six packs"), `shots.sh`, version | U7 and lead only | DESIGN also needs: the two pack sections, the provider-hue rule and its exempt list, twins and the twin's own Customize, saved mixes, the headline line (S4a), and the wake glow described as the pack's alive colour, not lime. |

---

## E. Open questions for the owner

1. **Names.** "Velvet" and "Linen" are display names only; the ids can stay if you rename. Keep them?
2. **Increase Contrast fix (S5).** While Increase Contrast is on, it nudges text inks that sit under 4.5:1 on a selected row: the Failed red in Night, Minimal Mono, Neo Mirai, Lab and Fern, and all three status inks in Daylight (table under S5). Fills, the band and the normal appearance do not change. I recommend yes. If no, S5 is dropped and Linen ships with two slightly darker inks (A4).
3. **Two shared ambient effects.** Velvet uses Night's glow reveal and Linen uses Fern's paper grain; no named signature is shared. If you want those kept exclusive, both packs ship with their avatar moments only and the cards read "Relit" and "Leaf light".
