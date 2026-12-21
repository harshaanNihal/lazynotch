# Theme system inventory (2026-12-18)

Read-only inventory. Source checked: `../lazynotch-shots-island` (branch `polish/shots-island`, HEAD `08f7c44`). Paths below are relative to that repo root unless absolute. `lazynotch/lazynotch/...` is the app target; `lazynotch/Tests/...` is XCTest. Status claims rest on file:line reads and `git log -S`; anything not re-read is marked UNVERIFIED. Line numbers drifted from TH.md (2026-12-11) in places; the current line is given.

---

## 1. Current packs

All six are declared as `static let` closures in `lazynotch/lazynotch/Theme/ThemePacks.swift` and listed in `allPacks` at line 14. Each palette is built by `ThemePalette(...)` and finished with `.tunedSecondaryTones(...)` (Night: no tint; others: `tint: inkPrimary, share: 0.14`).

| Pack (id) | Decl. lines | Scheme | Ground / well | Ink primary / secondary | Alive (fill / ink) | Needs-you | Fault red | Font | Avatar | Corners | Motion | Glow |
|---|---|---|---|---|---|---|---|---|---|---|---|---|
| Night (`night`) | 83-184 | dark (nil, l.182) | #0A0D1A / #161C36 (l.85-87) | #E6E8F2 / #9DA6C7 | lime #E9F7A1 / #E9F7A1 (l.88, 112-113) | #FFB454 (l.89) | #FF4D4D (l.94) | `.rounded` system (l.177) | `.glow` (l.178) | `.round` (l.179) | `.lively` (l.180) | `.soft` (l.181) |
| Daylight (`daylight`) | 186-274 | **light** (l.272) | #EEF2F9 / #DCE3F0 (l.189-190) | #121A30 / #465070 (l.191-192) | lime fill #E9F7A1, ink #5F690A (l.196, 199) | fill #FFB454, ink #8C5902 (l.197, 200) | #C31E25 (l.201) | `.rounded` (l.267) | `.orb` (l.268) | `.soft` (l.269) | `.calm` (l.270) | `.off` (l.271) |
| Minimal Mono (`minimal-mono`) | 276-360 | dark (nil, l.358) | #0F1011 / #202123 (l.279-280) | #F1F1F1 / #A9A9A9 (l.281-282) | lime #E9F7A1 (l.286, 300-301) | #FFB454 (l.287) | #FF4D4D (l.288) | `.default` system (l.353) | `.dot` (l.354) | `.square` (l.355) | `.calm` (l.356) | `.off` (l.357) |
| Neo Mirai (`neo-mirai`) | 362-448 | dark (nil, l.446) | #1D1F21 / #232C2B (l.366-367) | #FFF6E6 / #AA9E8A (l.368-369) | gold #D4AF37 (l.373, 403) | #FFB454 (l.374) | #FF5C8A (l.376) | `.default` + **Chakra Petch** body, **Azeret Mono** data, headline follows pack (l.441) | `.sunDisc` (l.442) | `.square` (l.443) | `.calm` (l.444) | `.off` (l.445) |
| Lab (`lab`) | 450-534 | dark (nil, l.532) | #16140F / #2A261E (l.453-454) | #E5DDD2 / #A79E90 (l.455-456) | sky #9CC4E4 (l.460, 474) | #FFB454 (l.461) | #EF5C58 (l.462) | `.monospaced` (l.527), headline follows pack (l.527) | `.monogram` (l.528) | `.square` (l.529) | `.calm` (l.530) | `.off` (l.531) |
| Fern (`fern`) | 536-620 | dark (nil, l.618) | #131C11 / #1E2A1B (l.539-540) | #F0ECE0 / #B4C2AB (l.541-542) | sage #85B57E (l.546, 560) | #FFB454 (l.547) | #FF6B6B (l.548) | `.serif` (l.613) | `.orb` (l.614) | `.soft` (l.615) | `.calm` (l.616) | `.off` (l.617) |

Notes:
- Night is the base: Daylight, Mono, Neo, Lab and Fern all copy Night's provider tones (`claudeTone`, `codexTone`, `devinTone` and their chart shades, `planMode`, `bypassPermissions`, `chip*` through `night.` at l.235-240, 321-327, 378-384, 464-520, 550-606). Only Daylight and the four dark packs re-tune secondary tones.
- Night's secondary ink is #9EA6C7 (`ThemePacks.swift:93`); `inkDim` is slate #6D7499 (l.90); `inkDimText` is l.110.
- Bundled font files: `lazynotch/lazynotch/Resources/Fonts/` contains `ChakraPetch-Light.ttf`, `ChakraPetch-Regular.ttf`, `ChakraPetch-Medium.ttf`, `ChakraPetch-SemiBold.ttf`, `AzeretMono.ttf`, plus `OFL-ChakraPetch.txt` and `OFL-AzeretMono.txt`. Registration: `lazynotch/lazynotch/AppDelegate.swift:25` calls `registerBundledFonts()` (l.93-96), which registers every root-level `.ttf` in the bundle.
- Corner radii: `ThemeTypes.swift:17-22` (`round` = base, `soft` = 0.75x, `square` = min(base, 2)).
- Glow strengths: `ThemeTypes.swift:38-42` (off 0, soft 1, bright).

### Signature moments per pack (gated by avatar style, not pack id, for the creature moments)

| Pack | Avatar | Moment(s) | Code (file:line) |
|---|---|---|---|
| Night | glow | Relit (needs-you to working) | `Views/Signatures/CreatureSignature.swift:44`; night glow reveal `:142-143` (`packId == night && glow != .off && motion != .still`); needs-you leak `Views/Signatures/NotchNeedsYouLeak.swift:28` |
| Daylight | orb | Leaf light (orb) and lift/shadow (`FlockMoments.liftsShadow`) | `CreatureSignature.swift:19`; `Views/Signatures/FlockMoments.swift:15-16`, used `Views/Fleet/FlockStrip.swift:550` |
| Minimal Mono | dot | Morphing dot | `Views/GlowPetView.swift:347` (MorphingDot) |
| Neo Mirai | sunDisc | Horizon drift (size > 15), sunrise on needs-you; rail | `CreatureSignature.swift:17, 46`; `Views/Signatures/NeoRail.swift:32` (packId gate); `Views/Fleet/FlockStrip.swift:494` (`risesFromBaseline`) |
| Lab | monogram | Scan line; split-flap on needs-you | `CreatureSignature.swift:18, 45`; `Views/GlowPetView.swift:217` (SplitFlap) |
| Fern | orb | Leaf light; raked arcs (`FlockMoments.rakes`, packId fern) | `CreatureSignature.swift:19`; `FlockMoments.swift:10-12`; `Views/Signatures/FernPaperGrain.swift:9` (packId gate) |

Roll-call dots: `Views/Ears/CollapsedEarsRow.swift:262` (not pack-gated, UNVERIFIED beyond that).

---

## 2. Palette role contract

### 2a. Roles (`lazynotch/lazynotch/Theme/ThemePalette.swift:4-72`)

| Group | Roles (ThemePalette field) | Used for |
|---|---|---|
| Grounds | `bandBlack` (let, always #000000 for all packs), `ground`, `well`, `panelTop/Mid/Bottom`, `panelTopLocation` (Night gradient only) | Panel field, wells, band |
| Ink | `inkPrimary`, `inkSecondary`, `inkDim` (decoration), `inkDimText` (small text, 4.5:1), `slateDeep`, `onAccent`, `onBubble`, `avatarRing` | Text tiers, asleep/resting |
| Alive | `aliveFill`, `aliveInk`, `onAliveInk` (computed, l.111) | Working/alive |
| Needs-you | `needsYouFill`, `needsYouInk` | Reserved amber |
| Fault | `fault` | Failed, usage >= 90 (`usageCriticalPercent`, l.119) |
| Band roles (on #000) | `bandInk`, `bandInkSecondary`, `bandWell`, `bandAlive`, `bandNeedsYou`, `bandSlate`, `bandSlateDeep`, `bandOnAccent`, `bandFault` (l.31-40) | Everything drawn on the black band |
| Provider/chart | `claudeTone`, `claudeToneDeep`, `claudeChartShades`, `codexTone(Deep)`, `codexChartShades`, `devinTone(Deep)`, `devinChartShades` (l.42-51); `claudeOrange` (l.66) | Usage charts, provider dots |
| Modes/badges/chips | `planMode`, `acceptEdits`, `autoMode`, `bypassPermissions`, `gitBranch`, `pullRequest`, `iMessageBlue`, `promptBubbleFill/Ink`, `bubbleLink`, `green`, `chipWarm/Blue/Script/Green/Cyan` (l.53-72) | Mode badges, file chips, links |

Usage colour: `usageColor` (l.121-127) uses `aliveInk` <50, `inkPrimary` <90, `fault` >=90; `bandUsageColor` (l.129-135) uses `bandAlive`, `bandInk`, `bandFault`.

### 2b. Reserved colours

- **Amber (needs-you):** `needsYouFill` #FFB454 in all six packs; Daylight ink #8C5902 (`ThemePacks.swift:200`). Reserved by `ThemeColours.swift:116, 171` (`isReservedForNeedsYou`) which refuses any status pick within 25 deg (`hueClashDegrees = 25.0`, `ThemeColours.swift:147`).
- **Fault red:** per pack (table in section 1): #FF4D4D Night/Mono; #C31E25 Daylight; #FF5C8A Neo (rose, >=30 deg from amber per the comment l.375); #EF5C58 Lab; #FF6B6B Fern.
- **Provider brand colours** (`ThemePacks.swift:96-101`): Claude orange #D97857 (`claudeOrange`, deep #C75C30); Codex indigo #666FF1 (deep #4047B8); Devin yellow #F5CC42 (deep #CC9E1A). Antigravity teal is `TerminalColors.antigravityAccent` #4FC3D7 (`lazynotch/lazynotch/UI/TerminalColors.swift:17`), not a pack role. Packs share these via Night.
- **Accent choices** (`ThemeTypes.swift:143-170`): lime #E9F7A1, mint #9DF2C6, glacier #8FBEFF, lilac #D8B8FF, orchid #F5B0EC. Light scheme gets a darkened ink (`resolved(for:on:)`, l.158-166).

### 2c. Hue-distance and contrast rules enforced by ThemeTests (`lazynotch/Tests/ThemeTests.swift`)

Helpers: `hueDegrees` (l.51-68), `hueDistance` (l.70-73, circular min distance). Contrast helpers `wcagLuminance`/`wcagContrast` near l.30-45.

| Test (line) | Rule |
|---|---|
| `testNoAccentFillOrFileChipTintIsNearNeedsYouHue` (l.409-447) | Every pack's needs-you (saturated only) vs every `AccentChoice.fill` >= 25 deg (l.416-422); fault vs needs-you >= 25 deg (l.425); Night chip tints (`chipWarm..chipCyan`) vs Night amber >= 25 deg (l.442) |
| `testNoAccentIsNearAntigravityTeal` (l.449-453) | Each accent vs #4FC3D7 >= 25 deg |
| `testSecondaryTonesAreReadableAndClearOfAmberInEveryPack` (l.456-475) | 12 secondary tones (planMode..bubbleLink) >= 4.5:1 on ground and well for every pack; `chip*` saturated >= 25 deg from amber |
| `testNeoMiraiNeedsYouIsAmberAndFaultIsRoseClearOfIt` (l.343-350) | Neo fault vs needs-you >= 25 deg (l.345) |
| `testDimSlateKeepsAsleepRingPageDotsAndCapsuleAboveThreeToOne` (l.352-358) | Slate >= 3:1 |
| `testPromptBubbleDefaultsToDarkenedBlueAndMonoLabGoNeutral` (l.360-379) | Bubble defaults; Mono and Lab neutral |
| `testAllPacksMeetWCAGContrastRequirements` (l.275-330) | Text/ink contrast per pack |
| `testAwakeAvatarFillsClearGroundInEveryPack` (l.331) | Avatar vs ground >= 3:1 |
| `testAllPacksKeepBrandChartTonesByDefault` (l.158-173) | Brand tones present per pack |
| `testFixedPointBlackBandStopsAndColorSchemePerPack` (l.144-157) | Band stops and colour scheme |
| `testOverridesReplaceOnlyTheirSlotsAndNeverChangeGroundOrInk` (l.175-208) | Overrides never change ground/ink/needsYou; accent sets `aliveFill`, `aliveInk` and `bandAlive` (l.207-209) |

The colour-pick guard uses the same numbers: `minimumTextContrast = 4.5` (`ThemeColours.swift:145`), `minimumShapeContrast = 3.0` (l.146), `huesClash` (l.167-169), `status()` refusal (l.113-117).

---

## 3. TH.md status

Source: `docs/audits/2026-12-11-design-review/TH.md`. The audit's section 4 is numbered 1-5 (TH1-TH5 live in items 1-4; TH22-TH25 in item 5). Commit hashes are from `git log -S` on this branch.

### 3a. Section 4 items

| ID | Issue (short) | Status | Evidence |
|---|---|---|---|
| TH1 | Accent never reaches the band (`bandAlive`) | **DONE** | `ThemePacks.swift:58` (`palette.bandAlive = fill`); `ThemeColours.swift:119`; test asserts it `ThemeTests.swift:209`; band consumers read `bandAlive` (`ThemePalette.swift:131`, `Views/AgendaEar.swift:111`). Commit `9c17aeb`. Gallery creature row and IslandEars not re-read: UNVERIFIED |
| TH2 | Light-pack Well picks drop header icons on the band | **PARTIAL** | Guard present: `ThemeColours.swift:134` (`bandWell` only if mixed-ink vs well >= 3:1). Hover 1.03:1 path (`Views/Components/PanelHeaderButton.swift`) not re-checked: UNVERIFIED. Introducing commit of the guard: UNVERIFIED (`bandWell = c` first appears in `326ac61`) |
| TH3 | Text picks drop band ink to 1.22:1 | **DONE** | `ThemeColours.swift:126, 130`: `bandInk`/`bandInkSecondary` take a pick only if >= 4.5:1 on `#000` (`minimumTextContrast`); otherwise the pack's band ink stays |
| TH4 | Mascots hide the theme avatar on live surfaces | **PARTIAL** | Mascots still default on: `Mascots/MascotCatalog.swift:141-142` (`?? true`; TH.md cited :137). Pointer added: `Views/ThemeCustomizeSection.swift:30` (Avatar row hint, "Change in Appearance > Mascots"). Creature moments still hidden under mascots: structural, not changed |
| TH5 | Duplicate "Default (X)" and "X" segments | **DONE** | `Views/ThemeCustomizeSection.swift:11, 37` filter out the pack's own value; "Default" leading segment (l.77-79). Introducing commit: UNVERIFIED (`b2e5a67` tidied Customize) |

| TH22 | Font axis misses headlines | **PARTIAL** | Headlines follow the pack only for Lab and Neo Mirai: `ThemePacks.swift:441, 527`; `UI/PanelTypeRoles.swift:77` (`followsPack` when `headlineFollowsPack`). Other packs keep the system/serif design; the Font override does not reach headlines (`ThemePacks.swift:63-65` keeps the flag). Commit `9c17aeb`, `b2e5a67` |
| TH23 | Azeret Mono bundled but unused; no tabular digits in Neo | **DONE** | Data face: `ThemeTypes.swift:73-108` (`dataFamily`, `textRuns`, `measuredWidth`); `ThemePacks.swift:441` (`dataFamily: "Azeret Mono"`); `Views/ThemesSettingsView.swift:167`; `Views/Settings/DecisionStrip.swift:86` uses `tabular: true`. Commits `9c17aeb`, `f13febd` |
| TH24 | No Chakra Petch SemiBold | **DONE** | `Resources/Fonts/ChakraPetch-SemiBold.ttf` present in source and in `build/Build/Products/*/lazynotch.app`. Registration is by bundle glob (`AppDelegate.swift:93-96`). Commit `b2e5a67`. Explicit pbxproj reference: none found (folder-based inclusion assumed, UNVERIFIED) |
| TH25 | Lab mono truncates the Fleet empty state | **DONE** | `Views/Fleet/FleetEmptyState.swift:68` `lineLimit: 3`. Commit `b2e5a67` |

TH.md's list also names TH6, TH8, TH9, TH11 and TH29 (inside section 10); status below.

### 3b. TH.md section 10 "What would make it feel first-class"

| # | Item | Status | Evidence |
|---|---|---|---|
| 1 | One rule for reach; row hints say where an axis applies | **PARTIAL** | Hints exist: Avatar `ThemeCustomizeSection.swift:30`, Accent `:39` ("Custom colour set under Colours"), Motion `:59`. Not the proposed wording ("Accent: creatures, meters, notch ring"); font still does not reach headlines (TH22) |
| 2 | Remove no-ops (duplicate X, Accent vs Alive, Voice, chart colours) | **DONE** (count UNVERIFIED) | Duplicate segments removed (TH5 above). Accent/Alive exclusive: `ThemeTypes.swift:201` (`hasCustomAlive`), `ThemeCustomizeSection.swift:40` (`noSelection`). Voice: `VoiceStyle` has no hits in `lazynotch/` (removed in `9c17aeb`). Chart colours moved out: `Views/ThemesSettingsView.swift:34` (`ChartColoursSection()` after Customize). Customize row count still six rows plus Colours (`ThemeCustomizeSection.swift:24-67`), not counted against "about 60" |
| 3 | Sticky live preview above Customize; hover plays signature moment | **PARTIAL** | Pinned strip: `Views/ThemesSettingsView.swift:6-8, 43-44` (`pinsPreview`, commit `b2e5a67`). Signature-on-hover per card: no code found (UNVERIFIED) |
| 4 | Make the mix an object: "Customized", carry overrides across switches, save as a named card | **PARTIAL** | "Customized" label: `ThemesSettingsView.swift:72, 187-188` (commit `0f05d86`). Carry-over: `Theme/ThemeStore.swift:127-136` (`select` keeps font, motion, glow, corners; still clears avatar, accent, colours via `clearedPackBound`). Named "My Night" card: NOT DONE (no code) |
| 5 | Guard the contract in code; loop packs x accents x curated presets | **PARTIAL** | Loops over `allPacks` x `AccentChoice.allCases` at `ThemeTests.swift:409-447`; colour-pick guards `ThemeColours.swift:113-146`. Loop over curated presets (Daylight Well/Text presets): no test found (UNVERIFIED) |

Section 10 "Missing":

| Item | Status | Evidence |
|---|---|---|
| Follow system light/dark (Night <-> Daylight) | **NOT DONE** | No appearance observer or system-scheme switch found; colour scheme fixed per pack (`ThemePacks.swift:12, 272`; `ThemeStore.swift` has no appearance code). Search: `follow`/`effectiveAppearance` returned nothing in Theme/ or Views/Theme* |
| Headline face | **PARTIAL** | Lab and Neo Mirai only (`PanelTypeRoles.swift:77`, `ThemePacks.swift:441, 527`); Font axis does not reach headlines (TH22) |
| Avatar row points to Appearance > Mascots | **DONE** | `ThemeCustomizeSection.swift:30` (commit `b2e5a67`) |

### 3c. Related open items in section 10 (for the lead's reference)

| Item | Status | Evidence |
|---|---|---|
| TH28 signature gating by pack | **PARTIAL** | Creature moments are style-gated now (`CreatureSignature.swift:12-13, 41-42`). Pack-id gates remain: `CreatureSignature.swift:142-143`, `NeoRail.swift:32`, `FernPaperGrain.swift:9`, `NotchNeedsYouLeak.swift:28`, `FlockMoments.swift:11, 16`, `FlockStrip.swift:494`, `Views/ExpandedPanelView.swift:719` |
| TH30 overrides die on pack switch | **PARTIAL** | See 3b item 4 |
| TH38 hue guard lets alive pick amber | **DONE** | `ThemeColours.swift:113-117` refuses status picks within 25 deg of needs-you |
| TH12 three control idioms | UNVERIFIED | not re-checked |
| TH31 corners barely visible | UNVERIFIED | Radii now route through `themedRadius` (commits `a54135f`, `672577d`); visible effect not checked |

---

## 4. How to add a new pack (checklist)

Base: `lazynotch/lazynotch/` unless noted.

1. **Declare the pack.** `Theme/ThemePacks.swift`: add `static let <name>: ThemePack = { ... }()` following the Night/Lab pattern (`:83-184`, `:450-534`). `ThemePalette(...)` takes every role (`Theme/ThemePalette.swift:4-72`), so the compiler enforces completeness. Copy provider tones from `ThemePack.night.palette` (pattern at `ThemePacks.swift:235-240`), then call `.tunedSecondaryTones(...)` (`ThemePalette.swift:228`).
2. **Register it.** `ThemePacks.swift:14` (`allPacks`); id alias switch `ThemePacks.swift:21-31` (`pack(id:)`, lowercased, with aliases).
3. **Labels.** `Theme/ThemeLabels.swift:72-82` (`accentLabel` switch by id, default "Lime"); `:84-93` (`momentsLabel` switch by id, default "No signature moments"). Display name is a plain `displayName` string (`ThemePacks.swift:175` etc.), not in `Localizable.xcstrings` (no hits for pack names). `fontLabel` (`ThemeLabels.swift:65-69`) is automatic.
4. **Fonts.** Drop `.ttf` files in `Resources/Fonts/` (plus `OFL-*.txt`). Registration is automatic (`AppDelegate.swift:93-96`). Set `ThemeTypography(design:, customFamily:, dataFamily:, headlineFollowsPack:)` (`Theme/ThemeTypes.swift:70-77`). Add the family name exactly as the font reports it.
5. **Avatar, corners, motion, glow, scheme.** Set the enum cases in the pack's `ThemePack(...)` return (e.g. `ThemePacks.swift:609-619`). `colorScheme` must be `.light` for light grounds (Daylight, `:272`), which also drives `AccentChoice.resolved` (`ThemeTypes.swift:158`).
6. **Signature moments.** New creature moments belong to an avatar style (`Views/Signatures/CreatureSignature.swift:12-19, 41-46`). Pack-specific effects need a pack-id gate like `NeoRail.swift:32` or `FernPaperGrain.swift:9`, and the momentsLabel line above.
7. **Tests.** Loops over `ThemePack.allPacks` will pick it up automatically: `Tests/ThemeTests.swift` (l.158, 262, 276, 332, 353, 382, 409, 456), `Tests/ThemesGalleryTests.swift:56`, `Tests/ThemeCustomizeTests.swift:189`, `Tests/ChartPaletteTests.swift:17, 104`, `Tests/EdgeGlowTests.swift:65`, `Tests/NeoRailTests.swift:22`. Add an id/alias test beside `ThemeTests.swift:528-545` and a headline-face assertion beside `:496-500` if relevant.
8. **Gallery.** `Views/ThemesSettingsView.swift:67` iterates `ThemePack.allPacks`; no edit needed. Card name is `pack.displayName` (l.68, 79).
9. **Screenshot library.** `scripts/shots.sh`: add a `subset <dir> <id> ""` line near `:285-291` (current list: daylight, minimal-mono, neo-mirai, lab, fern, plus mix-1..3) and a `night`-style `want` block if it needs surfaces. `settings-themes` route maps at `shots.sh:119`.
10. **Docs.** `DESIGN.md:399` "Theme contract" (general rules) and per-pack subsections `DESIGN.md:408-420`; `PRODUCT.md:35` lists the six packs.
11. **Debug launch.** `NOTCHDECK_THEME=<id>` (and `NOTCHDECK_THEME_OVERRIDES`) at `Theme/ThemeStore.swift:76-83`; `settings-themes` route at `NotchContentView.swift:688-690`.

---

## 5. Offscreen or non-screen render paths

No `ImageRenderer`, no offscreen `NSHostingView` snapshot, and no theme gallery snapshot test exist (grep over `lazynotch/` and `scripts/` for `ImageRenderer|bitmapImageRepForCachingDisplay` returned nothing in theme code). The usable paths are:

| Path | What it gives | Where |
|---|---|---|
| `scripts/shots.sh` with `NOTCHDECK_THEME=<id>`, `NOTCHDECK_THEME_OVERRIDES='<json>'`, `NOTCHDECK_OPEN=<route>` | Real app launch in each pack/override; captures only the app's own windows by pid via `build/tools/app-shot` (ScreenCaptureKit), never the full screen (comment at `shots.sh:163-165`). Needs Debug build at `build/Build/Products/Debug/lazynotch.app` (`shots.sh:23`) | `scripts/shots.sh:23, 27, 139-175, 228-241, 285-291` |
| Debug routes | `settings-themes` (`NotchContentView.swift:688-690`), `settings-appearance`, panel routes at `NotchContentView.swift:680-700` | `lazynotch/lazynotch/NotchContentView.swift:680-700` |
| Live preview in Settings | `ClosedNotchPreview()` embedded in Appearance (`Views/SettingsAppearanceView.swift:37`); component at `Views/Settings/ClosedNotchPreview.swift:5` (live SwiftUI, not offscreen) | as listed |
| Gallery cards | Built per `ThemePack` in `Views/ThemesSettingsView.swift:66-80` with `store.packId` selection and `onBodyHeight` measurement; live, not a snapshot | as listed |
| Unit-level theme resolution | `ResolvedTheme.resolve(pack:overrides:increaseContrast:)` (`Theme/ThemePacks.swift:50`) callable from XCTest with no UI; used by `ThemeTests` | `ThemePacks.swift:50`, `Tests/ThemeTests.swift` |

A new offscreen harness would need `ImageRenderer` over `ClosedNotchPreview` or the gallery card, which is not present today.

---

## Open / UNVERIFIED list

- TH2 hover path (`PanelHeaderButton`), and the commit that introduced the `bandWell`/`bandInk` contrast guards.
- TH1 consumers beyond `bandUsageColor` and `AgendaEar` (gallery creature row, IslandEars).
- TH24: explicit Xcode target membership of the SemiBold file (built bundle has it).
- TH12, TH31 visible effect, TH.md section 10 Customize row count.
- Signature-on-hover in the gallery (section 10 item 3).
- Whether a curated-preset loop test exists (section 10 item 5).
