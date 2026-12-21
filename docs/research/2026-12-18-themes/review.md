# Finish review (2026-12-18, swarm themes-df47, reviewer: fable)

Reviewed `theme/integration` at `1ab756f` against `6ed346b` (worktree `lazynotch-tint`). I read the whole diff and looked at all 17 PNGs in `previews/integration-2`. Preset claims were checked with a Python port of `presets(in:)`, `warnings` and `applyColourOverrides`; the port reproduces the one failure the builders hit (Velvet's empty Failed row). I did not run the suite, and I ignored U7's files.

## Verdict: ship after fixes

One blocker (fix 1) and seven more material fixes. Both packs are good and need no palette change to ship.

## What the previews show

**Velvet.** Its own object in `all-cards.png`: the plum field is not Night's navy, Mono's graphite or Lab's umber, and the orchid creature with a bright glow is the only pink light in the gallery. The three text tiers are distinct (15.3, 8.8, 6.1). Its weak point is orchid against the coral fault: the closest alive and fault pair of the six dark packs (ΔE00 27, the other five 45 to 57; 1.63:1 in lightness). It holds for colour-blind viewers (ΔE 35 protan, 36 deutan, because orchid carries blue). Keep #FF6B6B: the redder #FF4D4D separates better (ΔE 32) but falls to about 3.9:1 on the Increase Contrast well, the gap E2 left open.

**Linen.** Warm paper against Daylight's blue-white, serif against rounded, a pink bead ringed in ink against lime. It cannot be taken for Daylight or Fern. Every ink measures 5.4 or more on ground and well.

**Linen alive against fault (the flagged risk): keep `aliveInk` #8F2480.** On the sheet it reads purple beside red. ΔE00 is 28.6, level with Daylight's needs-you against fault (27.2), which ships today, and for colour-blind viewers it is far better than Daylight's olive against red (deutan ΔE 40 against 5, protan 39 against 12). The fallback #84278F gains 3 ΔE and pulls the ink 14° off the bead's hue, so it is not worth taking. The sheet has no usage pair, so the owner should still see 42% beside 95% in the app.

**The six existing packs are unchanged in colour.** This rests on the code: no palette file is in the diff, and `ThemePacks.swift` changes only `allPacks`, `pack(id:)` and one typography line in `resolve`. The sheets agree by eye. Pixel diff against `previews/baseline`: outside the creature row the largest channel difference is 1 in 255 (text anti-aliasing; 4 in Night's notch strip). In the creature row the needs-you badge sits about 1px off. On Lab, Minimal Mono and Neo Mirai the two integration runs match each other and both differ from baseline, so it is not render noise, and no line of the diff reaches a card's badge. I take it for a difference in how baseline was rendered; it is on the owner's list. Night, Daylight and Fern also vary between two runs of the same code, because the glow and orb phase is not pinned.

**Limit.** The sheets show the card, six ink lines on the ground and a near-empty notch strip. Wells, usage pairs, chips, the bubble and band inks are judged here from numbers, not pixels (fix 8).

## Material fixes, in order

**1. BLOCKER. Resting and Asleep rows offer Fault Red; on Velvet and Linen it is the only Resting swatch.**
`Views/ThemeColoursSection.swift:11, 22-33, 66`; cause in `Theme/ThemeColours.swift:203`.
`warnings` pairs only alive with failed and alive with resting, so the new `warns()` filter can never reject red on Resting or Asleep, and it removes almost everything else. What the rows offer now:

| Pack | Resting row | Asleep row includes |
|---|---|---|
| Velvet | Coral only (Coral is its fault) | Orchid (its alive), Coral |
| Linen | Coral only | Orchid (its alive), Coral |
| Night, Minimal Mono | fault red, Glacier, Coral, Mist | Lime (alive), fault red, Coral |
| Daylight | fault red, Glacier, Coral, Mist | Lime (alive), fault red, Coral |
| Lab | fault red, Lime, Coral | Sky (alive), fault red, Coral |
| Neo Mirai, Fern | no red | fault red or Coral; Fern also its alive |

DESIGN.md: Fault Red is for "errors and destructive actions only". Two parts. **Already there at `6ed346b`:** every status row offered the pack's fault and alive colours and Coral, 2 reds among Night's 8 Resting swatches. **New in this branch:** the filter removes the rest, so red is 2 of 4 on Night and the only Resting swatch on Velvet and Linen. The second part is the blocker. The fix closes both, so it also changes the Resting and Asleep swatch rows of the six existing packs (swatch rows, not pack colours); the lead should tell the owner. All in `presets(in:)`:
- Line 11: status roles own nothing (`case .alive, .needsYou, .resting, .asleep, .failed: []`). Alive's and Failed's own entries are always filtered out already.
- One more condition in every loop: for `.resting` and `.asleep`, skip a hex when `ThemePalette.huesClash(c, p.fault) || ThemePalette.huesClash(c, p.aliveFill)`.
- Top-up for `.resting` and `.asleep`: two quiet tints the file already names, Haze `#7e84a5` then Pewter `#5a6481`, in place of the pack tones, which never pass on any status row today (so Alive and Failed lose nothing).
- `ThemeContractTests`: no Resting or Asleep preset sits within 25° of the pack's fault or alive fill.

Simulated: no row is empty in any pack, and no new swatch is closer than ΔE 6 to its neighbours or its default. Velvet and Linen Resting become Haze, Pewter. Night, Daylight and Minimal Mono Resting become Glacier, Mist, Haze. Asleep rows keep their pastels less the alive colour and the reds.

**2. Velvet's Failed row is two copies of its default.** Not a blocker; same function as fix 1.
`Views/ThemeColoursSection.swift:34-54, 89-92` (commit `1ab756f`).
The fallback offers #F56767 and #EB6262 beside the default #FF6B6B: ΔE00 2.0 and 4.2, not tellable in a 14pt swatch, and both carry one VoiceOver name ("Velvet failed, darker"). The 12% step fails 4.5 on the well, and the alive steps always clash with alive, so half the loop is dead. Fix: delete the fallback (`darkerSteps`, `darkerBase`, the `presetName` branch, the "darker" string). In the same `out.isEmpty` branch, for `.failed` only, offer one swatch: `ThemePack.night.palette.fault.hexString`, named "Red". Only Velvet reaches that branch, so the other seven Failed rows stay as they are. Velvet gets one redder choice: ΔE 6.1 from its default, the same step Coral already makes beside Night's red, and 4.9 on the well.

**3. Undo does not restore the twin, and a mix click has no Undo.** Not a blocker.
`Views/ThemesSettingsView.swift:82-83, 110-111, 141`; `Theme/ThemeStore.swift:60-66`.
`apply` always clears `twinSlot`, and Undo keeps only `store.selection`, the hidden pick. While the twin shows: change Daylight's Accent, click Lab, press Undo. Daylight returns re-seeded from Night and the Accent is gone. A mix click sets `undo = nil` and replaces every override, including the Font and Corners that `select` keeps. With Match system on in the opposite mode it also wipes the twin's edits and shows the twin, not the mix. Fix:
- `ThemeStore`: `struct Snapshot: Equatable { var selection: ThemeSelection; var twin: ThemeOverrides? }`, `var snapshot`, and `func restore(_ s: Snapshot) { apply(s.selection); if let t = s.twin { twinSlot = t } }`.
- The view holds a `Snapshot` in `undo`, takes it before `select` and before a mix `apply`, and calls `restore`. After a mix click it offers Undo when the shown overrides were not empty and not already a saved mix.
- One test: edit the twin, `select(.lab)`, `restore`, the twin's edit is still there.

**4. Turning the toggle off jumps to the other pack.** Not a blocker.
`Theme/ThemeStore.swift:82-87`.
In light mode with Night picked the panel shows Daylight. Switching "Match system appearance" off flips it to Night at noon. Off should keep what is on screen. Add before `followsSystem = on`, plus one test:
```swift
if !on, let twin = shownTwin {   // the shown twin becomes the pick; the old pick keeps its edits in the slot
    let shown = ThemeSelection(packId: twin.id, overrides: twinOverrides), hidden = selection.overrides
    isApplying = true; selection = shown; twinSlot = hidden; isApplying = false
}
```

**5. Two cards look selected, and a mix applied in the opposite mode shows no sign.** Not a blocker.
`Views/ThemesSettingsView.swift:80, 113, 119, 128`.
With "My Night" active, both it and Night carry the check and the 2pt outline, and VoiceOver reads two selected items. Fix: find `activeMix` once (the shown pack and equal overrides). A pack card is selected only when `activeMix == nil`. The selected mix card draws `pending ?? mix.overrides`, so hover previews still land on a card. When `store.showsTwin && store.selection == mix.selection`, give the mix card the same `modeNote` the pair card gets ("In dark mode").

**6. "Save as theme" gives no feedback.** Not a blocker.
`Views/ThemeCustomizeSection.swift:21-25`.
The action vanishes and the new card appears in the gallery, which has usually scrolled away by then. Fix: when the shown overrides equal a saved mix, show quiet text "Saved as My Night" where the action was (one new string).

**7. System appearance has two sources and rests on an undocumented notification.** Not a blocker.
`Theme/ThemeStore.swift:95-97, 146-156`.
Init reads `AppleInterfaceStyle` from defaults. Changes arrive through `AppleInterfaceThemeChangedNotification` and one main-queue hop, on the stated assumption that `NSApp.effectiveAppearance` is current by then. If it is not, the pack stays on the wrong side until the next flip. Nothing in the app sets `NSApp.appearance`, so the value read is the system's. I could not prove the race by reading. Fix: hold an `NSKeyValueObservation` on `NSApplication.shared` for `\.effectiveAppearance`, which is what S1(c) asked for, and drop the distributed observer. The owner's flip test below settles it either way.

**8. The harness is thinner than section C and tied to one machine.** Not a blocker; no shipped code.
`Tests/ThemePreviewRenderTests.swift:11, 59-85`; `scripts/theme-previews.sh:6-7`.
The sheet lacks the well rows, the `usageColor` 42% and 95% pair, the band row, chips and the bubble, which were the reason for it. The notch strip sits inside the sheet, so the sheets depend on machine state. The script takes a label and writes under a hard-coded `~/...` path. With the variable unset the test returns and counts as passed. Fix: add the missing rows, move the strip to `<pack>-notch.png`, take the absolute directory as `$1`, and `throw XCTSkip`.

New strings from these fixes, for U7: "Red", "Saved as %@". "darker" goes away.

## Checked and correct

- **Flip never resets.** `systemAppearanceChanged` only recomputes. `packId` and the pick's overrides never change, and no flip path reaches `select`. The twin is seeded once without colours; edits on each side survive a round trip.
- **Pair cards while following.** The click is a no-op (`isPair`), the check sits on the shown pack and the note on the other.
- **Env pin.** `persists == false` turns following off and `setFollowsSystem` refuses.
- **Mixes.** Naming ("My Night", "My Night 2"), dedupe on normalised overrides, delete, reload, and dropping a mix whose pack is unknown all work as specified.
- **Reach.** The three changes are as specified. The `ThemeTests` edit is a comment, not a relaxed assertion.
- **Packs.** Every hex matches A2 with the E2 fallback inks. Gates are touched only where A6 says. Linen copies Daylight's raw secondary tones and re-tunes them for its own ground, which is the right reading of A2.
- **Paper grain on Linen** needs no change: on a light ground only the dark half of the tile shows, at about 3%, the mirror of Fern.

## Minor notes

- Linen `inkDimText` #625466 is 1.14:1 from secondary, the flattest step of the eight (Lab 1.18, Daylight 1.35); the two lines look alike on the sheet. Optional: #6C5E70 (5.28 on ground, 4.62 on well, step 1.33). `ThemePack+Linen.swift:26`, `ThemePackLinenTests.swift:61`.
- My spec gap: the Velvet and Linen resting tones are 22.8° and 23.6° from orchid, under the 25° guard the app applies to picks. They are 2.6:1 and 3.3:1 from it in lightness, so they do not read alike, but it is why Lilac is missing from Velvet's Alive row. Optional: Velvet `inkDim` and both `bandSlate` to #847689 (saturation under the guard's floor; 4.29 on ground, 4.93 on black).
- The text-row top-up offers `inkPrimary` as a Secondary or Dim text preset (`ThemeColoursSection.swift:28`). Picking it flattens the tiers. Drop it; two presets are enough.
- Night's "Well and selection" row is now one swatch, the ground colour. The filter is right; the row is thin.
- Pair cards press but do nothing, and their VoiceOver label leaves out "In light mode" and "Customized". Add `.accessibilityValue`.
- "Delete theme" has no confirmation or Undo and lives only in the context menu.
- Stale comments: `ThemeStore.swift:72` (the slot is seeded when first shown, not first edited), `FernPaperGrain.swift:3` ("moss ground"), `CreatureSignature.swift:141` ("uncovers").
- `ThemeMixStore` decodes all or nothing, so one unreadable mix drops the list. Acceptable for now.
- `ThemeReachTests` covers the Font rule only; the hints and the sunrise gate are one-liners I checked by reading.
- Harness: the creature phase is not pinned, and the `-ic` sheets have no strip.

## For the owner's eyes in the real app

`scripts/shots.sh` already runs `subset velvet velvet ""` and `subset linen linen ""`. Look at:

1. `velvet/usage`, `linen/usage`: a meter under 50% beside one at 90% or more (orchid against coral; magenta against crimson).
2. `velvet/fleet`, `linen/fleet`: a Busy row next to a Failed row, and the selected row on the well.
3. `velvet` and `linen` collapsed shots: the bright orchid glow at 15pt on the real notch; Linen's pink bead on the black band.
4. `linen/day-today` at 100%: the grain is there and quiet.
5. `*/settings-themes`: eight cards plus the toggle row; Velvet and Linen share the last row.
6. `lab/settings-themes` against the last release: the needs-you "!" badge on a card sits where it did (the 1px offset above).

Add two samples:
```
subset velvet-mono velvet '{"fontDesign":"monospaced"}'   # Font reaches the headline
subset fern-sun fern '{"avatar":"sunDisc"}'               # sunrise mask on a pack that is not Neo Mirai
```

By hand, since shots cannot reach them:
- Match system on: flip the system appearance both ways with the panel open and closed. Then turn the toggle off in the opposite mode (fix 4).
- Open the panel on Velvet: the slow glow reveal and the wake glow, both orchid.
- Right-click a mix card in the notch panel: does the menu open and the panel stay?
- Customize header on Minimal Mono in Japanese with both "Save as theme" and "Reset to Minimal Mono defaults".
- Increase Contrast on Linen: status inks on a selected row.
- After fix 1: Colours expanded on Velvet and Linen, the Resting, Asleep and Failed rows.
