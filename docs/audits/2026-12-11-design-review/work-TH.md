# Approved work: TH (41 items)

Each item: the reviewer's finding, the fix, and the owner's decision note where one exists. Verify every cited line before changing it; if the code has moved, find the spot by meaning.

## NF-01 · P0 · Question
- What: Daylight prompt quotes render white code/chips (1.12:1) and cyan links (1.15:1) on light ground
- Fix: Use `ChipSurface.panel` (or resolve `chipForeground` to `palette.inkPrimary`) in `UserPromptBubbleView.swift:140`, and set Daylight's `bubbleLink` (or `UserPromptBubbleView`'s `.tint`) to a dark link ink (e.g., `palette.aliveInk` or darkened `#0052b3` >= 4.5:1 on both `ground` and `well`). - **Suggested command:** `/impeccable colorize` 
- Source: `lazynotch/lazynotch/UI/FileChipText.swift:8-13,349-354`, `lazynotch/lazynotch/UI/UserPromptBubbleView.swift:79-85,137-145`, `lazynotch/lazynotch/Theme/ThemePacks.swift:216,249`
- Owner decision note (overrides the Fix where they differ): Daylight borrows Night's cyan link, which is invisible on a light ground. Use a dark teal for Daylight only.

## TH1 · P1 · Polish
- What: The Accent override sets `aliveFill` and `aliveInk` but not `bandAlive`. These keep the pack's alive colour: the closed-notch ring below 50% (ThemePalette.swift:128), the mascot or avatar mood glow in the ear (`PetMood.bandColor`, Models/PetMood.swift:44, used at GlowPetView.swift:400), AgendaEar.swift:80, 96, IslandEars.swift:76, IslandProgressLine.swift:64, and the gallery card's `onBand: true` creature row. Mono + Lilac shows a lime dot next to a lilac check on one card.
- Fix: In `resolve`, also set `palette.bandAlive = fill`. All five accent fills clear 3:1 on #000000. Change ThemeTests.swift:207-209 to assert `bandAlive == accent.fill`.
- Source: Theme/ThemePacks.swift:49-53

## NF-03 · P1 · Question
- What: `ThemeOverrides` can break the One Amber Rule and collapse contrast via unblocked overrides
- Fix: Derive `isLight` from `ChartPalette.isLight(self)` *after* applying `ground`/`well` overrides; resolve `overrides.accent` after `ground`/`well` against `min(contrast(ground), contrast(well))`; decouple `bandInk`/`bandInkSecondary` on light `ground` (ensure light ink on `#000000`); enforce or auto-clamp hue distance from `needsYou` for non-`needsYou` status/text roles rather than only warning; expand `warnings()` to check `aliveInk`, `needsYouInk`, `fault`, `promptBubbleInk`, and `well`. - **Sugg
- Source: `lazynotch/lazynotch/Theme/ThemeColours.swift:73-99,112-155`, `lazynotch/lazynotch/Theme/ThemePacks.swift:47-55`, `lazynotch/lazynotch/Theme/ThemeTypes.swift:119-129`, `lazynotch/lazynotch/Views/ThemeColoursSection.swift:10,124-133`
- Owner decision note (overrides the Fix where they differ): Same guard as TH38, plus taking light or dark from the picked ground.

## TH4 · P1 · Question
- What: Mascots are on by default and replace the theme avatar on every live surface. All 9 themes' Fleet shots show the same pixel cat and crab. The Avatar axis and the creature-drawn signature moments (Relit, morphing dot, sunrise, horizon drift, split-flap, scan line, leaf light) appear only in previews, so live pack identity shrinks to ground, ink and body font.
- Fix: Owner decision, with mascot code untouched: (a) mascots off by default; (b) each provider defaults to "Theme creature" in every pack except Night; or (c) keep the default and put a pointer under the Avatar row: "Agent mascots are on, so live sessions show mascots. Change in Appearance > Mascots."
- Source: Mascots/MascotCatalog.swift:137; Views/GlowPetView.swift:51
- Owner decision note (overrides the Fix where they differ): With CN4, take option (c): one line under the Avatar row says mascots are on.

## NF-08 · P1 · Question
- What: Complete WCAG contrast audit of all 6 theme packs (`ThemePacks.swift`) flags `codexTone`, `planMode`, and Daylight roles under 4.5:1
- Fix: Lift `planMode` in Daylight, Neo Mirai, Lab, and Fern (and `gitBranch`/`pullRequest`/`chip*` in Daylight) to clear >= 4.5:1 on `well` as well as `ground`; lift `codexTone` slightly or derive a text-safe variant on `well`/`ground`; darken Daylight `claudeTone`/`codexTone`/`devinTone`/`antigravity` when rendered as UI dots outside charts. - **Suggested command:** `/impeccable colorize` 
- Source: `lazynotch/lazynotch/Theme/ThemePacks.swift:78-621`
- Owner decision note (overrides the Fix where they differ): Raise each failing text role to 4.5:1, per pack, at the same hue.

## TH2 · P2 · Polish
- What: A Well pick is copied to `bandWell`. On Daylight every curated Well preset (#e8e2d4, #e4e4ea, #dfe4f2) turns the header buttons on the black band into loud grey discs (4.3:1 against the band). The 70% `bandInk` icon then sits at 2.8:1 at rest and 1.03:1 on hover, so it vanishes under the pointer. `.well` is not `isOnBand`, so no warning shows.
- Fix: Copy a well pick to `bandWell` only when 70% `bandInk` keeps 3:1 on the full-opacity pick; otherwise keep the pack's `bandWell`.
- Source: Theme/ThemeColours.swift:81; Views/Components/PanelHeaderButton.swift:19-21

## TH3 · P2 · Polish
- What: Text picks are copied to `bandInk` and `bandInkSecondary`. On Daylight the curated Primary text preset #121a30, which is the pack's own default, drops these to 1.22:1 on #000000: the ear percentage (EarLabels.swift:25), the header icons (PanelHeaderButton.swift:19), the pace tick (UsageRingView.swift:91), the ≤5-minute meeting in the agenda ear (AgendaEar.swift:103) and the 50–79% ring (ThemePalette.swift:129). The warning fires on a preset that looks like the default.
- Fix: Copy a text pick to its band twin only when it reaches 4.5:1 on #000000; otherwise keep the pack's band ink. Then drop `.bandHidden` for text roles, since the band can no longer break.
- Source: Theme/ThemeColours.swift:90-91

## TH5 · P2 · Polish
- What: Each row offers "Default (Orb)" and "Orb". `select(pack)` clears overrides, so the two can never differ. mix-2 shows "Orb" selected beside an unselected "Default (Orb)". The same holds for Lime on Night and Mono, and Calm on five packs.
- Fix: Pass `options.filter { $0 != packValue }` from `CustomizeRow`, so the pack's own value appears only as "Default (Orb)". In `resolve`, treat an override equal to the pack value as nil.
- Source: Views/Components/SegmentedChoice.swift:29-51; Theme/ThemeStore.swift:114-117

## TH6 · P2 · Polish
- What: Accent and Colours > "Alive (working)" write the same slot, and the first five Alive presets are the Accent hexes. The colour pick is applied after the accent and wins silently, while the Accent row still shows its own choice as selected.
- Fix: Make setting one clear the other: writing `colours["alive"]` sets `accent = nil`, and picking an Accent removes `colours["alive"]`. While a custom alive is set, the Accent row selects nothing and shows the hint "Custom colour set under Colours".
- Source: Theme/ThemePacks.swift:49-54; Theme/ThemeColours.swift:85

## TH7 · P2 · Polish
- What: The Accent default reads "Default (Pack)" with no swatch. Every other row names its default, for example "Default (Glow)".
- Fix: Name the pack's alive colour through a `ThemePack.accentLabel`: Lime (Night, Daylight, Mono), Gold (Neo Mirai), Sky (Lab), Sage (Fern). Give the Default segment a 10pt `pack.palette.aliveFill` swatch.
- Source: Views/ThemeCustomizeSection.swift:27

## TH8 · P2 · Polish
- What: The hover preview draws only on the selected gallery card. The gallery fills the first screen and Customize starts at the fold, so by Font, Corners, Motion or Glow the preview has scrolled away and hovering shows nothing.
- Fix: Pin a 44pt mini preview at the top of Customize, drawn from `pending ?? overrides`: the creature band plus one ink line. Use `.safeAreaInset(edge: .top)` in the settings scroll.
- Source: Views/ThemesSettingsView.swift:24; Views/ThemeCustomizeSection.swift:98-106

## TH9 · P2 · Polish
- What: The gallery never shows that the selected pack is customized. The mix-1, mix-2 and mix-3 cards read just "Neo Mirai", "Daylight" and "Minimal Mono" with a check.
- Fix: When `!store.overrides.isEmpty`, add "Customized" under the selected card's name in `inkSecondary`, 10pt, at the existing 2pt spacing.
- Source: Views/ThemesSettingsView.swift:84-94

## TH10 · P2 · Polish
- What: Three reset actions are raw `Button` + `PressableButtonStyle` with no hover underline. DESIGN says every action is `PanelTextAction`.
- Fix: Replace each with `PanelTextAction(title:, role: .quiet, size: .small)`.
- Source: Views/ThemeCustomizeSection.swift:62-67; Views/ThemeColoursSection.swift:72-75; Views/ChartColoursSection.swift:57-60

## TH11 · P2 · Polish
- What: "Reset to X defaults" sits below Chart colours, which it does not reset (`ChartPalette` is a separate global store). The "Chart colours" heading matches "Customize" (11pt semibold), although it sits inside it.
- Fix: Move the reset into the "Customize" heading line as a trailing quiet `PanelTextAction`. Move `ChartColoursSection()` out of `ThemeCustomizeSection` so it follows Customize as its own section in `ThemesSettingsView`.
- Source: Views/ThemeCustomizeSection.swift:57-68

## TH12 · P2 · Polish
- What: One section uses three control idioms: title-over-segments rows, a disclosure row with an eyedropper icon (Colours), and a `SettingsChoiceRow` with a chart icon (Series colours).
- Fix: Use the CustomizeRow layout throughout: a 10pt medium dimmed title over the control, no icon. Series colours becomes a `SegmentedChoice` (Brand, Moon & teal, Custom). Colours stays collapsed behind a quiet "Show colours" / "Hide colours" text action.
- Source: Views/ThemeCustomizeSection.swift:18-59; Views/ThemeColoursSection.swift:43-50; Views/ChartColoursSection.swift:15-20

## TH13 · P2 · Polish
- What: Preset swatches are announced as "Colour preset, #9df2c6" and have no tooltip. The Accent row calls the same colours Mint, Lilac and so on.
- Fix: Give each preset a name (Lime, Mint, Glacier, Lilac, Orchid, Coral, Mist; Navy, Graphite, Moss for grounds). Use it as `accessibilityLabel` and `.help`.
- Source: Views/ThemeColoursSection.swift:119-120

## TH14 · P2 · Polish
- What: The hue guard compares only needs-you with the other status roles. Alive can take the Coral #ff6b6b preset (Failed's hue), or Resting can match Alive, with no warning. `warnings()` also builds from `pack.palette` and ignores `overrides.accent`.
- Fix: Apply `overrides.accent` before computing. Add clash pairs alive↔failed and alive↔resting (hue < 25° or contrast < 1.5:1), with the message "Close to {role}. Busy and {role} may look the same."
- Source: Theme/ThemeColours.swift:131-132, 148-153

## TH15 · P2 · Question
- What: The Glacier accent #8fe6f5 has exactly the hue of Antigravity's brand teal #4FC3D7 (0.0°) and of `gitBranch` (0.4°). The chart's Moon & teal option was moved off this teal over a 1.6° gap. A Glacier creature reads as an Antigravity provider dot.
- Fix: Owner: retune Glacier at least 25° from #4FC3D7, or accept. Add an accent-vs-provider-tone check beside ThemeTests.swift:410.
- Source: Theme/ThemeTypes.swift:113
- Owner decision note (overrides the Fix where they differ): Glacier currently reads as Antigravity's teal.

## TH18 · P2 · Question
- What: The prompt-bubble preset #c93400 is 0.1° from Neo Mirai's persimmon needs-you and 18° from amber. `promptBubble` is not a status role, so no warning fires.
- Fix: Owner: drop the preset, or include `promptBubble` in the needs-you clash check.
- Source: Views/ThemeColoursSection.swift:16

## TH19 · P2 · Question
- What: The default mascots draw a baked amber "!" for needs-you in every pack. Neo Mirai's needs-you is persimmon, and Colours > Needs you can recolour it, so these combinations show two needs-you colours at once.
- Fix: Owner decision, with mascots unchanged: keep pack-level needs-you colours and accept two colours while mascots are on, or make needs-you amber in every pack and remove `.needsYou` from the Colours rows.
- Source: Mascots/MascotSheets.swift:18; Theme/ThemePacks.swift:388
- Owner decision note (overrides the Fix where they differ): The One Amber Rule: needs-you is amber in every pack, matching the mascots' baked amber "!".

## TH20 · P2 · Question
- What: The Background picker accepts any hex. A dark ground on Daylight keeps `colorScheme: .light`, dark inks, light-mode ink darkening (line 83, now against a dark ground) and light system controls, with only a low-contrast warning.
- Fix: Owner: limit Background and Well picks to the pack's luminance side, or flip `colorScheme` by the picked ground's luminance.
- Source: Theme/ThemeColours.swift:78-83; Theme/ThemePacks.swift:72

## TH21 · P2 · Question
- What: Glow Bright multiplies opacity by 1.4 (DESIGN: "bright (1.4x)"). Needs-you (0.55–0.95) becomes 0.77–1.33 and clips at 1.0 for about 56% of its 1.6s cycle, and working clips the same way. Bright flattens the breathing that signals urgency.
- Fix: Owner: allow redefining Bright as a remap rather than a multiplier: `lo' = min(1, lo × 1.4)`, `hi' = 1.0`, opacity `= lo' + (hi' − lo') × (wave + 1) / 2`. Needs-you then breathes 0.77–1.0 and working 0.35–1.0.
- Source: Views/GlowPetView.swift:59-67, 405
- Owner decision note (overrides the Fix where they differ): Bright should still breathe.

## NF-22 · P2 · Question
- What: `ThemesSettingsView` `ThemePackCard` uses active theme's `NightPalette.glowInk` as selection border across cross-luminance cards
- Fix: Use `theme.palette.aliveInk` for the selected card's stroke so the border matches the card's own ground luminance. - **Suggested command:** `/impeccable colorize` 
- Source: `lazynotch/lazynotch/Views/ThemesSettingsView.swift:108`
- Owner decision note (overrides the Fix where they differ): The selected card's border should use each card's own pack colours.

## TH22 · P2 · Question
- What: The Font axis changes body and kicker only. Headlines and display numbers stay New York, and machine text stays SF Mono. Neo Mirai and Lab set three families on one page, and Font: Mono makes body identical to machine text.
- Fix: Owner: in Lab and Neo Mirai, should the headline follow the pack (Lab: SF Mono semibold 20; Neo Mirai: Chakra Petch Medium 20), with New York kept for Night, Daylight, Mono and Fern?
- Source: UI/PanelTypeRoles.swift:23-29
- Owner decision note (overrides the Fix where they differ): Lab and Neo Mirai headlines follow the pack. The others stay New York.

## TH23 · P2 · Polish
- What: Azeret Mono is bundled and registered but never referenced, although DESIGN promises it for Neo Mirai. Chakra Petch has no tabular figures, so Neo Mirai's body times, counts and costs break the Tabular Time Rule (earlier F3, still open).
- Fix: Add `dataFamily: String?` to `ThemeTypography`, set it to "Azeret Mono" for Neo Mirai, and use it in `font(...)` whenever the caller applies `.monospacedDigit()`. Otherwise delete AzeretMono.ttf and correct DESIGN's Neo Mirai section.
- Source: lazynotch/Resources/Fonts/AzeretMono.ttf; Theme/ThemePacks.swift:439; Theme/ThemeTypes.swift:68-77

## TH24 · P2 · Polish
- What: Chakra Petch ships without SemiBold, so every weight-600 role (card names, creature names, Customize titles, kickers) renders as Medium, and Label and Body flatten in Neo Mirai (earlier F4, still open).
- Fix: Bundle ChakraPetch-SemiBold.ttf (OFL). `registerBundledFonts()` picks it up automatically.
- Source: lazynotch/Resources/Fonts (Light, Regular, Medium only); Theme/ThemeTypes.swift:74

## TH25 · P2 · Polish
- What: With a mono face (Lab, or Font: Mono), the empty-state subtitle truncates to "…Click one to jump to its ter…" at `lineLimit: 2`.
- Fix: `lineLimit: 2` → `3`.
- Source: Views/Fleet/FleetEmptyState.swift:54

## TH26 · P2 · Polish
- What: Gallery cards use `NoHighlightButtonStyle`: no press squash and no keyboard focus indicator, unlike every other control.
- Fix: Use `PressableButtonStyle` (0.97 squash and a 2pt focus underline), or draw a 2pt `inkPrimary` outline when `isFocused`.
- Source: Views/ThemesSettingsView.swift:29

## TH27 · P2 · Polish
- What: The selected segment is marked by a well that is 1.15:1 on the Night and Daylight grounds (1.18 on Mono), so selection reads mostly through the ink shift.
- Fix: Without changing colour: set the selected segment's weight from `.medium` to `.semibold`, and add a 2pt `inkPrimary` underline under its label, as QuietTabs does.
- Source: Views/Components/SegmentedChoice.swift:74, 81

## TH28 · P2 · Question
- What: Signature moments are gated two ways. By avatar style: Relit for any `.glow`, split-flap and scan line for any `.monogram`, horizon for any `.sunDisc`. By pack id: sunrise in Neo Mirai only, leaf light and raked arcs in Fern, lift in Daylight, light under the door in Night. So Lab + Glow gets Relit, but Night + Sun disc gets horizon without sunrise. Customize shows none of this.
- Fix: Owner: gate every creature moment by avatar style and every ground moment by pack. Name each pack's moments in one line on its gallery card.
- Source: Views/Signatures/CreatureSignature.swift:12-21, 40-47; Views/Signatures/FlockMoments.swift:10-16; Views/Signatures/NotchNeedsYouLeak.swift:19

## TH38 · P2 · Question
- What: The contract says amber is never offered as an accent, but Colours > Alive (and Resting and Asleep) accept amber through the free picker with only a hue-clash warning.
- Fix: Owner: reject picks within 25° of the pack's needs-you for the status roles, with the message "Reserved for Needs you", rather than warning.
- Source: Views/ThemeColoursSection.swift:124-131; Theme/ThemeColours.swift:148-153
- Owner decision note (overrides the Fix where they differ): Block amber picks for status roles instead of only warning.

## TH39 · P2 · Question
- What: Mono, Neo Mirai, Lab and Fern inherit Night's secondary chromatic roles, tuned for a navy ground, onto carbon, ink and moss grounds: `acceptEdits`, `bypassPermissions`, `iMessageBlue`, `bubbleLink`, `green` and the five `chip*` tints. Neo Mirai and Fern also inherit `planMode`, `gitBranch`, `pullRequest` and `promptBubbleFill` #0062CC.
- Fix: Owner decision on per-pack secondary tones.
- Source: Theme/ThemePacks.swift:327-343, 416-432, 503-519, 590-606
- Owner decision note (overrides the Fix where they differ): Tune Night's secondary tones for each pack's own ground.

## TH29 · P3 · Question
- What: `VoiceStyle` is stored in packs, overrides and `ResolvedTheme`, and nothing outside `Theme/` reads it. DESIGN accepts this ("Voice has no control yet").
- Fix: Owner: delete `VoiceStyle`, the `voice` fields and the asserts at ThemeTests.swift:183, 195 until a reader exists.
- Source: Theme/ThemeTypes.swift:32-35, 138; Theme/ThemePacks.swift:11, 37, 70
- Owner decision note (overrides the Fix where they differ): Delete Voice until something reads it.

## TH30 · P3 · Question
- What: Switching packs wipes every override, and Undo is the only way back. A user who wants Rounded + Bright everywhere has to re-apply them per pack.
- Fix: Owner: keep the pack-independent overrides (font, motion, glow, corners) across a switch, and clear only the pack-coupled ones (accent, colours, avatar).
- Source: Theme/ThemeStore.swift:112-118
- Owner decision note (overrides the Fix where they differ): Font, motion, glow and corners survive a pack switch. Accent, colours and avatar reset.

## TH31 · P3 · Question
- What: Corners changes only the small themed radii (6pt wells, 14pt pills). mix-2 (Square) and daylight look the same on Fleet, and the panel outline, notch and avatars do not change.
- Fix: Owner: fold Corners into the pack, or let Square also drive the monogram tile, the gallery card and the selection well.
- Source: Theme/ThemeTypes.swift:17-23
- Owner decision note (overrides the Fix where they differ): Square also drives the monogram tile, the gallery card and the selection well.

## TH32 · P3 · Polish
- What: The Motion hint "Still also follows Reduce Motion." is ambiguous.
- Fix: Replace it with "Reduce Motion in System Settings always holds everything still."
- Source: Views/ThemeCustomizeSection.swift:49

## TH33 · P3 · Polish
- What: Each of the 6 row titles and 11 colour-role titles carries `.isHeader`, so the VoiceOver rotor lists 19 headings in one section.
- Fix: Keep `.isHeader` on "Customize", "Colours" and "Chart colours" only. Row titles already reach VoiceOver as the control's `title`.
- Source: Views/ThemeCustomizeSection.swift:92; Views/ThemeColoursSection.swift:100

## TH34 · P3 · Polish
- What: Hovering a colour swatch does not preview on the card, while hovering a segment does.
- Fix: Add `.onHover` to each swatch that sets `pending` to the overrides with that role's hex.
- Source: Views/ThemeColoursSection.swift:114-122

## TH36 · P3 · Question
- What: Lab's sky alive #9CC4E4 is 17.8° from Antigravity's teal and 17.5° from `gitBranch`. Its comment says it is "kept clear" of that teal, but it sits under the app's own 25° rule.
- Fix: Owner decision. Correct the comment and DESIGN's Lab line either way.
- Source: Theme/ThemePacks.swift:459
- Owner decision note (overrides the Fix where they differ): Colour unchanged. Fix only the wrong comment and DESIGN.md's Lab line.

## TH40 · P3 · Question
- What: The Needs-you preset #ffd866 is 1.6° from Devin's brand yellow, so a needs-you creature reads as a Devin provider dot.
- Fix: Owner: drop #ffd866 from the needs-you presets.
- Source: Views/ThemeColoursSection.swift:10

## TH41 · P3 · Question
- What: Colour presets ignore the pack. Every dark pack is offered Night's navy ground (#0a0d1a), Night's inks (#e6e8f2, #9ea6c7, #7e84a5) and Night's lime first, while Lab's bone inks and Neo Mirai's ash never appear.
- Fix: Owner: build each pack's preset row from that pack's own roles first, then the shared extras.
- Source: Views/ThemeColoursSection.swift:9-15

