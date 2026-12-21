# TH · The theme system

**Scope:**
- `Theme/*`
- the Themes gallery (`Views/ThemesSettingsView.swift`)
- the Customize section (`Views/ThemeCustomizeSection.swift`, `Views/ThemeColoursSection.swift`, `Views/ChartColoursSection.swift`, `Views/Components/SegmentedChoice.swift`)
- how every themed surface follows the pack

**Shots:** `design/shots/{night,daylight,minimal-mono,neo-mirai,lab,fern,mix-1,mix-2,mix-3}/`. Read section 8 (Evidence notes) before relying on any collapsed shot outside night and daylight.

## 1. Nielsen scores (theme system only)

| # | Heuristic | Score | Key issue | Findings that earn the next point |
|---|---|---|---|---|
| 1 | Visibility of system status | 2 | The accent does not reach the black band. The gallery never says a pack is customized. The hover preview scrolls off screen. | TH1, TH8, TH9, TH26 → 3 |
| 2 | Match with the real world | 3 | "Default (Pack)", "Well and selection" and swatches announced as hex are machine words. | TH7, TH13 → 4 |
| 3 | User control and freedom | 3 | Undo after a pack switch is good, but a switch discards every override, and Reset sits far from what it resets. | TH11, TH30 → 4 |
| 4 | Consistency and standards | 2 | Three control idioms in one section. Reset buttons are not `PanelTextAction`. Signature moments are gated two ways. The font axis misses headlines. | TH6, TH10, TH12, TH22, TH28 → 3 |
| 5 | Error prevention | 2 | Curated presets break band ink and icons on Daylight. Glacier sits on Antigravity's hue. The hue guard skips alive vs failed. Alive accepts amber. | TH2, TH3, TH14, TH15, TH20, TH38 → 3 |
| 6 | Recognition rather than recall | 2 | "Default (X)" and "X" are offered side by side. The preview is out of view while you choose. | TH5, TH8, TH13 → 3 |
| 7 | Flexibility and efficiency | 3 | Deep control (11 colour roles, a custom picker), but a mix cannot be kept across packs or saved. | TH30 → 4 |
| 8 | Aesthetic and minimalist design | 3 | The gallery is lovely. Customize is a long tail of about 100 controls, with redundant rows and a dead axis. | TH5, TH6, TH29, TH31 → 4 |
| 9 | Recognize, diagnose and recover from errors | 3 | Warnings are plain and name the target ratio, but none says what to pick instead. | TH14 → 4 |
| 10 | Help and documentation | 2 | Only Motion and Series colours carry a hint. Nothing says which surfaces an axis touches. | TH32 → 3 |

**Total: 25 / 40 (Acceptable).** Cognitive load: 3 of the 8 checklist items fail (minimal choices, one thing at a time, working memory), so the load is moderate.

## 2. Design-specificity verdict

The packs are authored for this product. Each has its own creature grammar, mood-tied signature moments and typographic voice, and every one keeps the black hardware band. The system around them is less authored: Customize reads like a dump of `ThemeOverrides` rather than a designed mix-and-match tool. Because mascots are on by default, the most distinctive part of each pack, its avatar, never reaches a live surface.

## 3. Strengths to keep

1. **One palette, real discipline.** `NightPalette`, `TerminalColors` and `PetMood` all resolve from `ThemeStore.shared.resolved.palette`. Outside `Theme/` and `Mascots/` the only literal colours are:
   - previews and masks;
   - the album-art tint (`ArtworkTint.swift:139`);
   - the edge-glow preset swatches (`EdgeGlowSettings.swift:70-87`, user-chosen effects);
   - one 18% shade (`UserPromptBubbleView.swift:226`).

   Band roles are a separate set, so Daylight keeps a true black band (`ThemePacks.swift:222-230`). Keep the role split and `let bandBlack`.
2. **Live, self-contained gallery cards.** Each card renders its own pack's creatures, ink and type from a `ResolvedTheme`, never from the global store (`ThemesSettingsView.swift:52-110`). The selected card previews hovered overrides, idle cards hold still, and a pack switch offers Undo. This is the best part of the theme UI.
3. **Contrast guardrails.** There is a computed Increase Contrast variant (`ThemePalette.swift:136-160`). Light packs darken chart marks to 3:1 (`ChartPalette.swift:115-118`). Colour picks get plain-language warnings. `ThemeTests` checks the contract per pack. Keep "warn, never block" for the free picker; TH2, TH3 and TH38 show its blind spots.

## 4. Top issues

1. **The accent never reaches the black band (TH1).** `resolve()` writes `aliveFill` and `aliveInk`, but every on-band consumer reads `bandAlive`:
   - the closed-notch usage ring below 50% (`ThemePalette.bandUsageColor`);
   - the mascot's mood glow in the ear;
   - the gallery card's creature row;
   - the agenda ear and island ear.

   `mix-3/panel-settings-themes.png` shows a lime dot beside a lilac check on the same card. `ThemeTests.swift:207-209` locks this behaviour in.
2. **Mascots hide the pack avatar on every live surface (TH4).** Mascots are on by default (`MascotCatalog.swift:137`), so all 9 Fleet shots show the same pixel cats and crab. Customize > Avatar and the creature-drawn moments are visible only in previews: Relit, morphing dot, sunrise, horizon drift, split-flap, scan line and leaf light. The glow still shows under mascots (`GlowPetView.swift:403-405`).
3. **The two layers overlap and leak (TH5, TH6, TH11, TH29).**
   - Every row offers "Default (X)" and "X", which can never differ.
   - Accent and Colours > Alive write the same slot, and the colour pick wins silently.
   - Chart colours sit inside Customize but are not part of the theme, so "Reset to X defaults" leaves them alone.
   - `VoiceStyle` is stored everywhere and read nowhere.
4. **Colour picks on a light pack leak onto the band (TH2, TH3).** Daylight's curated Well presets drop the header-button icons to 2.8:1 at rest and 1.03:1 on hover. Its own Primary text preset puts the ear percentage, the header icons and the agenda ear at 1.22:1 on black.
5. **The font axis is only partial (TH22–TH25).**
   - Headlines stay New York and machine text stays SF Mono in every pack.
   - Neo Mirai's Chakra Petch has no semibold and no tabular figures, and the bundled Azeret Mono is unused.
   - In Lab, the wider mono face truncates the Fleet empty state.

## 5. Persona red flags

**Alex (impatient power user).**
- Wants "rounded and bright everywhere". Every pack switch wipes the mix, and Undo is the only way back (TH30).
- Cannot save or name a mix.
- Picking an Avatar changes nothing on live sessions (TH4).
- Six rows each carry a duplicate segment, about 12 dead choices to scan (TH5).

**Sam (accessibility-dependent).**
- Gallery cards have no focus indicator or pressed state (TH26).
- Colour presets are read out as hex, for example "#9df2c6" (TH13).
- The VoiceOver rotor lists 19 headings inside Customize (TH33).
- The selected segment is marked by a 1.15:1 well (TH27).
- Bright glow clips the needs-you breathing flat (TH21).

**Agent-heavy dev glancing mid-task (PRODUCT.md).**
- After picking an accent, the closed-notch ring and the mascot glow still use the old alive colour, so the glance and the panel disagree (TH1).
- In Neo Mirai, gold "alive" sits 0.4° from Devin's provider yellow and 12° from amber. The default mascots draw an amber "!" while the pack's needs-you is persimmon (TH16, TH19).
- On Daylight with a custom well, the bell, pin, gear and close icons sink to 2.8:1 and vanish under the pointer (TH2).

## 6. Findings

| ID | P | Kind | H | Shot | Source | What is wrong | Fix |
|---|---|---|---|---|---|---|---|
| TH1 | P1 | Polish | 4 | mix-3/panel-settings-themes.png | Theme/ThemePacks.swift:49-53 | The Accent override sets `aliveFill` and `aliveInk` but not `bandAlive`. These keep the pack's alive colour: the closed-notch ring below 50% (ThemePalette.swift:128), the mascot or avatar mood glow in the ear (`PetMood.bandColor`, Models/PetMood.swift:44, used at GlowPetView.swift:400), AgendaEar.swift:80, 96, IslandEars.swift:76, IslandProgressLine.swift:64, and the gallery card's `onBand: true` creature row. Mono + Lilac shows a lime dot next to a lilac check on one card. | In `resolve`, also set `palette.bandAlive = fill`. All five accent fills clear 3:1 on #000000. Change ThemeTests.swift:207-209 to assert `bandAlive == accent.fill`. |
| TH2 | P2 | Polish | 5 | source | Theme/ThemeColours.swift:81; Views/Components/PanelHeaderButton.swift:19-21 | A Well pick is copied to `bandWell`. On Daylight every curated Well preset (#e8e2d4, #e4e4ea, #dfe4f2) turns the header buttons on the black band into loud grey discs (4.3:1 against the band). The 70% `bandInk` icon then sits at 2.8:1 at rest and 1.03:1 on hover, so it vanishes under the pointer. `.well` is not `isOnBand`, so no warning shows. | Copy a well pick to `bandWell` only when 70% `bandInk` keeps 3:1 on the full-opacity pick; otherwise keep the pack's `bandWell`. |
| TH3 | P2 | Polish | 5 | source | Theme/ThemeColours.swift:90-91 | Text picks are copied to `bandInk` and `bandInkSecondary`. On Daylight the curated Primary text preset #121a30, which is the pack's own default, drops these to 1.22:1 on #000000: the ear percentage (EarLabels.swift:25), the header icons (PanelHeaderButton.swift:19), the pace tick (UsageRingView.swift:91), the ≤5-minute meeting in the agenda ear (AgendaEar.swift:103) and the 50–79% ring (ThemePalette.swift:129). The warning fires on a preset that looks like the default. | Copy a text pick to its band twin only when it reaches 4.5:1 on #000000; otherwise keep the pack's band ink. Then drop `.bandHidden` for text roles, since the band can no longer break. |
| TH4 | P1 | Question | 4 | lab/panel-fleet.png | Mascots/MascotCatalog.swift:137; Views/GlowPetView.swift:51 | Mascots are on by default and replace the theme avatar on every live surface. All 9 themes' Fleet shots show the same pixel cat and crab. The Avatar axis and the creature-drawn signature moments (Relit, morphing dot, sunrise, horizon drift, split-flap, scan line, leaf light) appear only in previews, so live pack identity shrinks to ground, ink and body font. | Owner decision, with mascot code untouched: (a) mascots off by default; (b) each provider defaults to "Theme creature" in every pack except Night; or (c) keep the default and put a pointer under the Avatar row: "Agent mascots are on, so live sessions show mascots. Change in Appearance > Mascots." |
| TH5 | P2 | Polish | 6 | mix-2/panel-settings-themes.png | Views/Components/SegmentedChoice.swift:29-51; Theme/ThemeStore.swift:114-117 | Each row offers "Default (Orb)" and "Orb". `select(pack)` clears overrides, so the two can never differ. mix-2 shows "Orb" selected beside an unselected "Default (Orb)". The same holds for Lime on Night and Mono, and Calm on five packs. | Pass `options.filter { $0 != packValue }` from `CustomizeRow`, so the pack's own value appears only as "Default (Orb)". In `resolve`, treat an override equal to the pack value as nil. |
| TH6 | P2 | Polish | 4 | source | Theme/ThemePacks.swift:49-54; Theme/ThemeColours.swift:85 | Accent and Colours > "Alive (working)" write the same slot, and the first five Alive presets are the Accent hexes. The colour pick is applied after the accent and wins silently, while the Accent row still shows its own choice as selected. | Make setting one clear the other: writing `colours["alive"]` sets `accent = nil`, and picking an Accent removes `colours["alive"]`. While a custom alive is set, the Accent row selects nothing and shows the hint "Custom colour set under Colours". |
| TH7 | P2 | Polish | 6 | source | Views/ThemeCustomizeSection.swift:27 | The Accent default reads "Default (Pack)" with no swatch. Every other row names its default, for example "Default (Glow)". | Name the pack's alive colour through a `ThemePack.accentLabel`: Lime (Night, Daylight, Mono), Gold (Neo Mirai), Sky (Lab), Sage (Fern). Give the Default segment a 10pt `pack.palette.aliveFill` swatch. |
| TH8 | P2 | Polish | 1 | daylight/panel-settings-themes.png | Views/ThemesSettingsView.swift:24; Views/ThemeCustomizeSection.swift:98-106 | The hover preview draws only on the selected gallery card. The gallery fills the first screen and Customize starts at the fold, so by Font, Corners, Motion or Glow the preview has scrolled away and hovering shows nothing. | Pin a 44pt mini preview at the top of Customize, drawn from `pending ?? overrides`: the creature band plus one ink line. Use `.safeAreaInset(edge: .top)` in the settings scroll. |
| TH9 | P2 | Polish | 1 | mix-1/panel-settings-themes.png | Views/ThemesSettingsView.swift:84-94 | The gallery never shows that the selected pack is customized. The mix-1, mix-2 and mix-3 cards read just "Neo Mirai", "Daylight" and "Minimal Mono" with a check. | When `!store.overrides.isEmpty`, add "Customized" under the selected card's name in `inkSecondary`, 10pt, at the existing 2pt spacing. |
| TH10 | P2 | Polish | 4 | source | Views/ThemeCustomizeSection.swift:62-67; Views/ThemeColoursSection.swift:72-75; Views/ChartColoursSection.swift:57-60 | Three reset actions are raw `Button` + `PressableButtonStyle` with no hover underline. DESIGN says every action is `PanelTextAction`. | Replace each with `PanelTextAction(title:, role: .quiet, size: .small)`. |
| TH11 | P2 | Polish | 3 | source | Views/ThemeCustomizeSection.swift:57-68 | "Reset to X defaults" sits below Chart colours, which it does not reset (`ChartPalette` is a separate global store). The "Chart colours" heading matches "Customize" (11pt semibold), although it sits inside it. | Move the reset into the "Customize" heading line as a trailing quiet `PanelTextAction`. Move `ChartColoursSection()` out of `ThemeCustomizeSection` so it follows Customize as its own section in `ThemesSettingsView`. |
| TH12 | P2 | Polish | 4 | source | Views/ThemeCustomizeSection.swift:18-59; Views/ThemeColoursSection.swift:43-50; Views/ChartColoursSection.swift:15-20 | One section uses three control idioms: title-over-segments rows, a disclosure row with an eyedropper icon (Colours), and a `SettingsChoiceRow` with a chart icon (Series colours). | Use the CustomizeRow layout throughout: a 10pt medium dimmed title over the control, no icon. Series colours becomes a `SegmentedChoice` (Brand, Moon & teal, Custom). Colours stays collapsed behind a quiet "Show colours" / "Hide colours" text action. |
| TH13 | P2 | Polish | 6 | source | Views/ThemeColoursSection.swift:119-120 | Preset swatches are announced as "Colour preset, #9df2c6" and have no tooltip. The Accent row calls the same colours Mint, Lilac and so on. | Give each preset a name (Lime, Mint, Glacier, Lilac, Orchid, Coral, Mist; Navy, Graphite, Moss for grounds). Use it as `accessibilityLabel` and `.help`. |
| TH14 | P2 | Polish | 5 | source | Theme/ThemeColours.swift:131-132, 148-153 | The hue guard compares only needs-you with the other status roles. Alive can take the Coral #ff6b6b preset (Failed's hue), or Resting can match Alive, with no warning. `warnings()` also builds from `pack.palette` and ignores `overrides.accent`. | Apply `overrides.accent` before computing. Add clash pairs alive↔failed and alive↔resting (hue < 25° or contrast < 1.5:1), with the message "Close to {role}. Busy and {role} may look the same." |
| TH15 | P2 | Question | 4 | source | Theme/ThemeTypes.swift:113 | The Glacier accent #8fe6f5 has exactly the hue of Antigravity's brand teal #4FC3D7 (0.0°) and of `gitBranch` (0.4°). The chart's Moon & teal option was moved off this teal over a 1.6° gap. A Glacier creature reads as an Antigravity provider dot. | Owner: retune Glacier at least 25° from #4FC3D7, or accept. Add an accent-vs-provider-tone check beside ThemeTests.swift:410. |
| TH16 | P2 | Question | 4 | neo-mirai/panel-settings-themes.png | Theme/ThemePacks.swift:370 | Neo Mirai's gold alive #D4AF37 is 0.4° from Devin's brand yellow and 12° from amber, so in this pack warm means busy. Earlier critique F11 is still open. | Owner decision on gold. |
| TH17 | P3 | Question | 4 | source | Theme/ThemeTypes.swift:112, 114 | Lilac is 7° from the acceptEdits mode purple (#AF87FF). Mint is 8.6° from pullRequest green (#5EE9B5). A busy creature can match a mode badge. | Owner decision. |
| TH18 | P2 | Question | 5 | source | Views/ThemeColoursSection.swift:16 | The prompt-bubble preset #c93400 is 0.1° from Neo Mirai's persimmon needs-you and 18° from amber. `promptBubble` is not a status role, so no warning fires. | Owner: drop the preset, or include `promptBubble` in the needs-you clash check. |
| TH19 | P2 | Question | 4 | source | Mascots/MascotSheets.swift:18; Theme/ThemePacks.swift:388 | The default mascots draw a baked amber "!" for needs-you in every pack. Neo Mirai's needs-you is persimmon, and Colours > Needs you can recolour it, so these combinations show two needs-you colours at once. | Owner decision, with mascots unchanged: keep pack-level needs-you colours and accept two colours while mascots are on, or make needs-you amber in every pack and remove `.needsYou` from the Colours rows. |
| TH20 | P2 | Question | 5 | source | Theme/ThemeColours.swift:78-83; Theme/ThemePacks.swift:72 | The Background picker accepts any hex. A dark ground on Daylight keeps `colorScheme: .light`, dark inks, light-mode ink darkening (line 83, now against a dark ground) and light system controls, with only a low-contrast warning. | Owner: limit Background and Well picks to the pack's luminance side, or flip `colorScheme` by the picked ground's luminance. |
| TH21 | P2 | Question | 8 | source | Views/GlowPetView.swift:59-67, 405 | Glow Bright multiplies opacity by 1.4 (DESIGN: "bright (1.4x)"). Needs-you (0.55–0.95) becomes 0.77–1.33 and clips at 1.0 for about 56% of its 1.6s cycle, and working clips the same way. Bright flattens the breathing that signals urgency. | Owner: allow redefining Bright as a remap rather than a multiplier: `lo' = min(1, lo × 1.4)`, `hi' = 1.0`, opacity `= lo' + (hi' − lo') × (wave + 1) / 2`. Needs-you then breathes 0.77–1.0 and working 0.35–1.0. |
| TH22 | P2 | Question | 4 | neo-mirai/panel-usage.png | UI/PanelTypeRoles.swift:23-29 | The Font axis changes body and kicker only. Headlines and display numbers stay New York, and machine text stays SF Mono. Neo Mirai and Lab set three families on one page, and Font: Mono makes body identical to machine text. | Owner: in Lab and Neo Mirai, should the headline follow the pack (Lab: SF Mono semibold 20; Neo Mirai: Chakra Petch Medium 20), with New York kept for Night, Daylight, Mono and Fern? |
| TH23 | P2 | Polish | 4 | source | lazynotch/Resources/Fonts/AzeretMono.ttf; Theme/ThemePacks.swift:439; Theme/ThemeTypes.swift:68-77 | Azeret Mono is bundled and registered but never referenced, although DESIGN promises it for Neo Mirai. Chakra Petch has no tabular figures, so Neo Mirai's body times, counts and costs break the Tabular Time Rule (earlier F3, still open). | Add `dataFamily: String?` to `ThemeTypography`, set it to "Azeret Mono" for Neo Mirai, and use it in `font(...)` whenever the caller applies `.monospacedDigit()`. Otherwise delete AzeretMono.ttf and correct DESIGN's Neo Mirai section. |
| TH24 | P2 | Polish | 4 | source | lazynotch/Resources/Fonts (Light, Regular, Medium only); Theme/ThemeTypes.swift:74 | Chakra Petch ships without SemiBold, so every weight-600 role (card names, creature names, Customize titles, kickers) renders as Medium, and Label and Body flatten in Neo Mirai (earlier F4, still open). | Bundle ChakraPetch-SemiBold.ttf (OFL). `registerBundledFonts()` picks it up automatically. |
| TH25 | P2 | Polish | 8 | lab/panel-fleet.png | Views/Fleet/FleetEmptyState.swift:54 | With a mono face (Lab, or Font: Mono), the empty-state subtitle truncates to "…Click one to jump to its ter…" at `lineLimit: 2`. | `lineLimit: 2` → `3`. |
| TH26 | P2 | Polish | 1 | source | Views/ThemesSettingsView.swift:29 | Gallery cards use `NoHighlightButtonStyle`: no press squash and no keyboard focus indicator, unlike every other control. | Use `PressableButtonStyle` (0.97 squash and a 2pt focus underline), or draw a 2pt `inkPrimary` outline when `isFocused`. |
| TH27 | P2 | Polish | 6 | daylight/panel-settings-themes.png | Views/Components/SegmentedChoice.swift:74, 81 | The selected segment is marked by a well that is 1.15:1 on the Night and Daylight grounds (1.18 on Mono), so selection reads mostly through the ink shift. | Without changing colour: set the selected segment's weight from `.medium` to `.semibold`, and add a 2pt `inkPrimary` underline under its label, as QuietTabs does. |
| TH28 | P2 | Question | 4 | source | Views/Signatures/CreatureSignature.swift:12-21, 40-47; Views/Signatures/FlockMoments.swift:10-16; Views/Signatures/NotchNeedsYouLeak.swift:19 | Signature moments are gated two ways. By avatar style: Relit for any `.glow`, split-flap and scan line for any `.monogram`, horizon for any `.sunDisc`. By pack id: sunrise in Neo Mirai only, leaf light and raked arcs in Fern, lift in Daylight, light under the door in Night. So Lab + Glow gets Relit, but Night + Sun disc gets horizon without sunrise. Customize shows none of this. | Owner: gate every creature moment by avatar style and every ground moment by pack. Name each pack's moments in one line on its gallery card. |
| TH29 | P3 | Question | 8 | source | Theme/ThemeTypes.swift:32-35, 138; Theme/ThemePacks.swift:11, 37, 70 | `VoiceStyle` is stored in packs, overrides and `ResolvedTheme`, and nothing outside `Theme/` reads it. DESIGN accepts this ("Voice has no control yet"). | Owner: delete `VoiceStyle`, the `voice` fields and the asserts at ThemeTests.swift:183, 195 until a reader exists. |
| TH30 | P3 | Question | 7 | source | Theme/ThemeStore.swift:112-118 | Switching packs wipes every override, and Undo is the only way back. A user who wants Rounded + Bright everywhere has to re-apply them per pack. | Owner: keep the pack-independent overrides (font, motion, glow, corners) across a switch, and clear only the pack-coupled ones (accent, colours, avatar). |
| TH31 | P3 | Question | 8 | mix-2/panel-fleet.png | Theme/ThemeTypes.swift:17-23 | Corners changes only the small themed radii (6pt wells, 14pt pills). mix-2 (Square) and daylight look the same on Fleet, and the panel outline, notch and avatars do not change. | Owner: fold Corners into the pack, or let Square also drive the monogram tile, the gallery card and the selection well. |
| TH32 | P3 | Polish | 10 | source | Views/ThemeCustomizeSection.swift:49 | The Motion hint "Still also follows Reduce Motion." is ambiguous. | Replace it with "Reduce Motion in System Settings always holds everything still." |
| TH33 | P3 | Polish | 4 | source | Views/ThemeCustomizeSection.swift:92; Views/ThemeColoursSection.swift:100 | Each of the 6 row titles and 11 colour-role titles carries `.isHeader`, so the VoiceOver rotor lists 19 headings in one section. | Keep `.isHeader` on "Customize", "Colours" and "Chart colours" only. Row titles already reach VoiceOver as the control's `title`. |
| TH34 | P3 | Polish | 4 | source | Views/ThemeColoursSection.swift:114-122 | Hovering a colour swatch does not preview on the card, while hovering a segment does. | Add `.onHover` to each swatch that sets `pending` to the overrides with that role's hex. |
| TH35 | P3 | Question | 8 | minimal-mono/panel-fleet.png | Theme/ThemePacks.swift:276, 363 | The Mono ground (#0f1011) and Neo Mirai ground (#1D1F21) are both neutral grey and only 1.15:1 apart. With mascots on, Mono's live Fleet is Night on a grey ground. | Owner decision. |
| TH36 | P3 | Question | 4 | source | Theme/ThemePacks.swift:459 | Lab's sky alive #9CC4E4 is 17.8° from Antigravity's teal and 17.5° from `gitBranch`. Its comment says it is "kept clear" of that teal, but it sits under the app's own 25° rule. | Owner decision. Correct the comment and DESIGN's Lab line either way. |
| TH37 | P3 | Question | 4 | source | Theme/ThemeTypes.swift:111 | The Lime accent (Night's alive) is 23.5° from Devin's brand yellow #F5CC42, under the 25° rule, so a busy creature and a Devin provider dot are close. | Owner decision. |
| TH38 | P2 | Question | 5 | source | Views/ThemeColoursSection.swift:124-131; Theme/ThemeColours.swift:148-153 | The contract says amber is never offered as an accent, but Colours > Alive (and Resting and Asleep) accept amber through the free picker with only a hue-clash warning. | Owner: reject picks within 25° of the pack's needs-you for the status roles, with the message "Reserved for Needs you", rather than warning. |
| TH39 | P2 | Question | 4 | source | Theme/ThemePacks.swift:327-343, 416-432, 503-519, 590-606 | Mono, Neo Mirai, Lab and Fern inherit Night's secondary chromatic roles, tuned for a navy ground, onto carbon, ink and moss grounds: `acceptEdits`, `bypassPermissions`, `iMessageBlue`, `bubbleLink`, `green` and the five `chip*` tints. Neo Mirai and Fern also inherit `planMode`, `gitBranch`, `pullRequest` and `promptBubbleFill` #0062CC. | Owner decision on per-pack secondary tones. |
| TH40 | P3 | Question | 5 | source | Views/ThemeColoursSection.swift:10 | The Needs-you preset #ffd866 is 1.6° from Devin's brand yellow, so a needs-you creature reads as a Devin provider dot. | Owner: drop #ffd866 from the needs-you presets. |
| TH41 | P3 | Question | 6 | source | Views/ThemeColoursSection.swift:9-15 | Colour presets ignore the pack. Every dark pack is offered Night's navy ground (#0a0d1a), Night's inks (#e6e8f2, #9ea6c7, #7e84a5) and Night's lime first, while Lab's bone inks and Neo Mirai's ash never appear. | Owner: build each pack's preset row from that pack's own roles first, then the shared extras. |

Counts: P0 0 · P1 2 · P2 27 · P3 12 (41 findings).

## 7. Provocative questions

1. If mascots are on by default and draw over the avatar everywhere, what is a theme pack *for*? Should choosing a non-Night pack switch mascots to "Theme creature", the way a watch face changes its complications?
2. Should needs-you be the one colour that is the same in every pack (amber), so a user who switches packs never relearns the only signal that matters? Neo Mirai's persimmon and the recolourable Needs-you role both argue against it.
3. Is Customize meant for the 5% who tinker, or for everyone? If for everyone, it should be four axes (Avatar, Accent, Font, Motion) and a "Save as my theme" button. If for tinkerers, it deserves its own pushed page with a sticky preview, not a tail under the gallery.
4. Daylight exists and Night exists. Why can't the notch follow the system appearance between them?

## 8. Evidence notes

**Mascots and states**
- Mascots are on in every capture, so no theme avatar appears on Fleet or in the ears. Avatars are visible only on the gallery cards and in the Customize Avatar row.
- Only night and daylight show needs-you and working sessions on Fleet. Every other pack shows "All quiet".
- Every Day shot is the calendar-permission empty state.

**Customize is cut off.** Every themes shot ends at the Avatar row. I judged the rest of Customize from source.

**The collapsed captures are unreliable outside night and daylight.**
- The `neo-mirai` collapsed ring samples #ef5c58, which is Lab's fault colour, not Neo Mirai's #FF5C8A. Those captures do not show Neo Mirai.
- The `lab` ring arc has the same extent (x 1031–1038, y 14–46 px) in the idle, working and waiting captures, so it is not an animation in flight. Something clips the left of the ring.
- `minimal-mono` shows no ring at all.
- The cause is not established. Nothing in `NotchContentView.swift` reads corners or avatar style.
- The amber glow beside the notch in the non-Night waiting shots measures the same pixel colour in every pack (#f1bf80 at 800,64), so it is not evidence about the pack either.
- `fern/*` and all three `mix-*` collapsed shots show the skip-listed music island.

**Two mix overrides change nothing.** mix-2's `avatar: orb` is Daylight's default, and mix-3's `motion: calm` is Mono's default (see TH5). The mixes therefore exercise only font, corners, accent and glow.

## 9. Answers to the group questions

**Is each pack coherent on every surface?**
- **Night and Fern** are coherent apart from the skip-listed rounded tabs.
- **Daylight** is coherent: true black band, darkened inks, chart marks lifted to 3:1. It is weak on the near-invisible selection well (TH27) and on band leaks once colours are customized (TH2, TH3).
- **Minimal Mono** is coherent but barely distinct from Night once mascots cover the dots (TH4, TH35).
- **Lab** holds its mono voice, but truncates text (TH25) and switches to New York for headlines (TH22).
- **Neo Mirai** is the least coherent: three typefaces, no semibold, no tabular digits, Azeret unused, gold on Devin's hue, and an amber mascot "!" beside persimmon needs-you (TH16, TH19, TH22–TH24).

**Do all surfaces follow the theme, or do some hard-code Night?** Colour adherence is excellent (strength 1). The exceptions, each listed:
1. **The accent stops at the band.** These ignore the accent because `bandAlive` is never updated (TH1): the closed-notch ring below 50%, the ear mascot or avatar glow, the gallery-card creature rows, AgendaEar, IslandEars and IslandProgressLine.
2. **Daylight band roles** are deliberately Night's (`ThemePacks.swift:222-230`), as the black-band contract requires.
3. **Night's secondary chromatic roles** are inherited by Mono, Neo Mirai, Lab and Fern (TH39).
4. **Provider tones** for Claude, Codex, Devin and Antigravity are `night.*` in every pack, by the Provider Brand Rule. That is correct.
5. **Colour presets** lead with Night's hexes in every dark pack (TH41).
6. **Type that is fixed in every pack:**
   - Headlines and display numbers are New York: `PanelTypeRoles.swift:26`, `UsageDetailView.swift:599, 823`, `UsageRows.swift:66, 127`, `CostDashboardView.swift:291`, `PlannerFocusView.swift:37`, `SetupView.swift:552`, `CodexHookSetupView.swift:82`.
   - Machine text is SF Mono (`PanelTypeRoles.swift:28`).
   - Tab rows are rounded (`QuietTabs.swift:69`, skip-listed).
7. **Mascots** ignore the theme by design, apart from the glow behind them.

**Can mix-and-match produce broken combinations?**
- **Amber accent:** yes, through Colours. Accent never offers amber, but Colours > Alive accepts it from the free picker with only a warning (TH38). The Coral preset shares Failed's hue with no warning at all (TH14).
- **Failing contrast:** yes, from curated presets. On Daylight, the Well presets drop the header icons to 2.8:1 at rest and 1.03:1 on hover (TH2), and the pack's own Primary text preset puts band text at 1.22:1 (TH3). A dark Background on Daylight keeps light-scheme inks (TH20).
- **Broken black band:** the #000000 itself cannot change (`let bandBlack`), but everything drawn on it can (TH2, TH3).
- **Hue collisions:** Glacier lands on Antigravity's teal (TH15), #c93400 on persimmon (TH18), #ffd866 on Devin yellow (TH40). Bright glow clips the needs-you pulse (TH21).

**Is the Customize screen clear and pleasant?** It is clear row by row: plain labels, Default first, hover preview, Undo. As a whole it is not pleasant. It runs about 100 controls in three idioms (TH12). Half the segments duplicate the default (TH5). Its preview scrolls away (TH8). Reset sits far from what it resets (TH11). Two controls fight over one slot (TH6).

**Is this a theme system a senior designer would be proud of?** The packs and the palette plumbing, yes. The system UX, not yet; see section 10.

## 10. Theme system architecture

**The model.** There are five layers, and the user is shown only the first two:
1. **Pack.** A `ThemePack` is a complete bundle: palette, typography, avatar, corners, motion, voice and glow.
2. **Overrides.** `ThemeOverrides` puts seven optional axes and a free map of colour roles on top, merged by `ResolvedTheme.resolve`.
3. **Signature moments** are gated partly by pack id and partly by avatar style (TH28).
4. **Mascots** override the avatar from another screen (TH4).
5. **Chart colours** are a global store displayed inside Customize (TH11).

**Is mix-and-match understandable?** At layer one, yes. "Pick a pack" is understood instantly, and the live cards make it delightful. Layer two fails the basic test that one choice controls one thing:
- **Overlapping controls:** Accent and Colours > Alive set one slot. Avatar and Mascots decide one creature.
- **Choices that do nothing:** "Default (X)" and "X" can never differ.
- **Hidden reach:** Accent changes the panel but not the band (TH1). Font changes body text but not headlines. Corners changes almost nothing (TH31).
- **Mixes do not last:** overrides die on every pack switch, so a mix cannot outlive the pack it was made on (TH30).

A user cannot predict what a change will do, and the preview that would tell them scrolls away (TH8).

**Are the axes the right ones?**
- **Right and earning their place:**
  - **Avatar** carries the product's identity, though mascots mute it.
  - **Accent** is the one hue users most want to own.
  - **Motion** is a real comfort and accessibility need.
  - **Glow** is identity in Night, and it survives under mascots.
- **Redundant or weak:**
  - **Voice** has no reader (TH29).
  - **Corners** has almost no visible effect (TH31).
  - **Colours > Alive** duplicates Accent (TH6).
  - **Colours > Needs you** contradicts the reserved needs-you colour, and mascots ignore it anyway (TH19, TH38).
  - **Chart colours** is not a theme setting and belongs beside Usage.
- **Missing:**
  - **Light or dark appearance.** Night has no light twin and Daylight no dark twin. "Follow system: Night ↔ Daylight" is the axis Mac users expect most.
  - **A headline face.** It is the most visible type and the one the Font axis cannot reach (TH22).
  - **A pointer from the Avatar row to Appearance > Mascots,** so the user learns why Avatar seems to do nothing (TH4).

**What would make it feel first-class?**
1. **One rule for reach.** Every axis changes every surface it names, panel and band alike (TH1, TH22), and each row's hint says where it applies: "Accent: creatures, meters, notch ring."
2. **Remove the no-ops.** Drop the duplicate "X" segments (TH5), make Accent and Alive mutually exclusive (TH6), delete Voice (TH29) and move chart colours out (TH11). Customize drops from about 100 controls to about 60.
3. **A sticky live preview** above Customize, drawn from `pending` (TH8). Better still, each card plays its pack's signature moment on hover.
4. **Make the mix an object.** Show "Customized" on the card (TH9), carry the pack-independent overrides across switches (TH30), and let the user save the current mix as a named seventh card ("My Night"). That step turns two layers into real mix-and-match.
5. **Guard the contract in code, not warnings.** Fix the band leaks (TH2, TH3), the hue checks (TH14, TH15, TH18, TH38, TH40) and the light/dark crossing (TH20). Add a ThemeTests case that loops over every pack × accent × curated preset. Curated presets should be unable to break the contract; only the free picker should ever need a warning.

## 11. Earlier critiques (2026-12-09): status

| Finding | Status | Evidence |
|---|---|---|
| Neo Mirai F1, fault vs persimmon | Fixed | ThemePacks.swift:373 (#FF5C8A) |
| Neo Mirai F2, persimmon ink on well | Fixed | ThemePacks.swift:374 (#EC7044) |
| Neo Mirai F3, no tabular digits, Azeret | **Open** | TH23 |
| Neo Mirai F4, no SemiBold | **Open** | TH24 |
| Neo Mirai F8, documented but not shipped | Partly | Rail shipped (NeoRail.swift). Azeret not shipped. DESIGN's "slow ease-out" contradicts `.calm` |
| Neo Mirai F11, gold near Devin yellow | **Open** (owner) | TH16 |
| Neo Mirai P3, cyan branch | **Open** | ThemePacks.swift:420 `night.gitBranch` |
| Neo Mirai P3, gallery tile has no mood legend | **Open** | ThemesSettingsView.swift:68: letters A, B, C only |
| Neo Mirai F13 / Night F14 / Mono F9 / Fern F9, Increase Contrast | Fixed | ThemePalette.swift:136-160; ThemeStore.swift:86-97 |
| Daylight F11 / Lab F9, SignalStore amber | Fixed | SignalStore pill uses `TerminalColors.red` or `glowInk` |
| Daylight F3, NSAppearance | Likely fixed | NotchContentView.swift:561 `.preferredColorScheme(...)`; not visually re-checked |
| Daylight F12 / Fern, GlowPet ignores Still | Fixed | GlowPetView.swift:75, 169 |
| Fern F3, wake glow in glow-off packs | Fixed | NotchContentView.swift:411 |
| Fern P3, "ThemeTests band loop skips Fern and Lab" | Fixed | ThemeTests.swift:354-358 loops `allPacks` |
| Mono F2, blue prompt bubble | Fixed | ThemePacks.swift:334 (well) |
| Mono F3, inherits Night's chromatic roles | Partly | Mono's planMode, gitBranch, pullRequest and bubble are neutral (ThemePacks.swift:327-335); acceptEdits, bypass and the chips are still Night's (TH39) |
| Mono F5 / Night tones / Lab P3, well 1.15–1.18:1 | **Open** | TH27 |
| Mono P3, voice unread | **Open** | TH29 |
| Lab F8, branch cyan and bubble | Fixed | ThemePacks.swift:507 (gitBranch inkSecondary), :510 (bubble well) |
| Lab P3, ring round caps read as a spinner | **Open** | UsageRingView.swift:87 `lineCap: .round` |
| Lab F7, ring draw-in ignores Reduce Motion | Fixed | UsageRingView.swift:106 `Motion.pop(..., reduceMotion:)` |
| Lab F14, previews pass no label | Fixed | ThemesSettingsView.swift:68-69 |
| Mono F4 / Lab F5 / Neo Mirai F9, hard-coded radii | Mostly fixed | 2 literal `cornerRadius: N` left vs 42 `themedRadius` calls |
| Lab F1/F3, Mono F1, Neo Mirai F5/F6, Night F1/F5/F6/F7, Daylight F1/F2 (avatar mood forms, asleep contrast, flock and strip details) | Not re-checked | Mascots cover avatars in every shot |

## Out of scope, noticed

- `Views/Components/QuietTabs.swift:69` hard-codes `design: .rounded`, so the main tabs, Day sub-tabs and usage range tabs ignore the pack font in Lab, Fern and Neo Mirai (skip-listed owner).
- `mix-1/collapsed-waiting-1.png` shows the music island while an agent needs you. DESIGN says needs-you always wins (Island and CN).
- The `neo-mirai` collapsed captures render Lab's fault colour, and the `lab` ring is clipped identically in three captures. Recapture before the CN review relies on them; the clipping cause is not established (CN).
- In the flat packs, the Fleet headline and tab row sit about 6pt under the hard band edge (`daylight/panel-fleet.png`). Night's gradient hides this (masthead placement, skip-listed).
- The "NOTCHFLY" kicker above the "Theme" headline restates the app name, against the DESIGN eyebrow Don't (ST).
