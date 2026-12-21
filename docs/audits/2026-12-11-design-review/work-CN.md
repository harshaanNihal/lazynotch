# Approved work: CN (30 items)

Each item: the reviewer's finding, the fix, and the owner's decision note where one exists. Verify every cited line before changing it; if the code has moved, find the spot by meaning.

## NF-02 · P0 · Polish
- What: VoiceOver traverses panel body before header controls and reads hidden collapsed ear buttons
- Fix: Add `.accessibilityHidden(isExpanded)` to `headerRow` (or `slotContentView` / `ringSlot`), and apply `.accessibilitySortPriority(1)` to the expanded header button bar (`NotchContentView.swift:766-797`) or restructure the `VStack` so the header controls precede `ExpandedPanelView` in tree order. - **Suggested command:** `/impeccable harden`
- Source: `lazynotch/lazynotch/NotchContentView.swift:722-800,998-1006,1054,1119`

## CN1 · P1 · Polish
- What: **Defaults.** The "%" of "95%" is clipped by the right ear's edge. `outerRoom` counts the black as reaching `closedBottom` (14pt) past the slots, but the drawn shape's straight side sits `topCornerRadius` (6pt) inside the frame, so the 6pt `labelEdgeInset` is really about 0pt.
- Fix: In `outerRoom`, set `earVisible = (sideWidth - closedTop) / 2 + closedBottom - closedTop`, so the percent and count keep a real 6pt from the drawn edge. Add a case to EarLabelLayoutTests asserting "100%" ends at least 6pt inside the drawn edge at `maxLabelGrowth`.
- Source: Services/EarLabelLayout.swift:33-35; NotchShape.swift:41-46

## CN2 · P1 · Polish
- What: **Defaults.** `earGrowth` pads both sides, so the percent label beside the ring widens the other ear by the same ~23pt. That ear then holds empty black that covers the front app's menu titles ("Help" reads "He" left of an unused gap).
- Fix: Make growth per side: have `EarLayout.labelGrowth` return `(left, right)`, pad `.leading` and `.trailing` separately, and inset `visibleCollapsedRect` by each side's own growth. A percent on the right then grows only the right ear.
- Source: NotchContentView.swift:531-536; Services/NotchPanelManager.swift:134-136

## CN3 · P1 · Question
- What: **Defaults, and opt-in.** The closed notch never names the agent that needs you. A real needs-you readout is replaced by count plus ring (`drawsAsLabels`), even with Live ears on, whose hint promises "agent name and status". With several sessions of one provider, the ear can't say which one is blocked.
- Fix: Owner: with Live ears on, keep drawing the left (name) line for real needs-you readouts for their 8s dwell, and draw the count beside the creature as now. Change `earReadoutOverlay` to skip only the right line when `drawsAsLabels`. With Live ears off, leave it as is.
- Source: Services/EarReadout.swift:311-315; Views/SettingsAlertsView.swift:35
- Owner decision note (overrides the Fix where they differ): This is what the Live ears setting already promises.

## CN4 · P1 · Question
- What: **Defaults** (mascots on). At 15pt the upstream mascot keeps its provider body colour (Claude orange) in every mood. Mood shows only as a `glowSpread 0.22` shadow, a radius of about 3.3pt, so working, resting and done look alike. The orange body also sits beside the amber count, a near hue.
- Fix: Owner: keep the mascot art, amber and needs-you logic untouched, and change where mascots appear. Draw the 15pt ear with the theme creature, and keep mascots in the 22pt flock and the 34pt pop. Expose this as Settings > Appearance > Mascots > "Use in the notch" (default off).
- Source: NotchContentView.swift:1089; Views/GlowPetView.swift:397-405
- Owner decision note (overrides the Fix where they differ): The ear is where mood has to read at a glance. Mascots keep the Fleet flock and the pop.

## CN5 · P1 · Question
- What: **Defaults.** The closed notch draws one creature for 1, 3 or 5 sessions. The rest of the fleet shows only on hover (`isShown: … isCollapsedHovered`), so a glance can't tell that other agents exist.
- Fix: Owner: show the roll-call dots at rest whenever there are 2 or more sessions, at their current 6pt size and shape-coded moods, and keep the hover slide-out as the motion. Add the dots' width to the side's growth (see CN6) so they sit in the black.
- Source: NotchContentView.swift:1099-1105
- Owner decision note (overrides the Fix where they differ): Without this, you can't see that other agents exist without hovering.

## CN6 · P1 · Polish
- What: **Defaults** (hover). The roll call slides toward the notch (`direction` +1 on the left, -1 on the right), at 10, 20 and 30pt from the creature's centre. That centre is 12pt outside the hardware notch edge (18pt on hover): the slot centre sits 3pt inside the edge, plus a 15pt offset, plus 6pt more on hover. Dots 2 and 3 therefore fall at -2pt and -12pt, under the camera housing where there are no pixels. Derived from source; verify on hardware.
- Fix: Reverse the direction to slide outward (`direction: side == .right ? 1 : -1`) at an 8pt pitch, and add `RollCallDots.maxDots * 8` to that side's growth while the dots show.
- Source: Views/Signatures/RollCallDots.swift:13-15, 31; NotchContentView.swift:252-256, 1103; Services/EarLabelLayout.swift:30-32

## CN7 · P1 · Polish
- What: **Opt-in** (Wait reminder + Live ears). The reminder's ear text "waiting 5m" never renders. `remind()` offers a `.needsYou` readout while the agent is still waiting, so `drawsAsLabels` is always true and the overlay and its growth are both zeroed. VoiceOver hears "name, needs you" instead of the reminder.
- Fix: Add `let isReminder: Bool` to `EarReadout`. Set it in `remind()`, return `false` from `drawsAsLabels` when it is set, and announce "\(name), waiting \(minutes)m".
- Source: Services/EarReadout.swift:232-236, 313-315; Services/WaitReminder.swift:62

## CN8 · P2 · Polish
- What: **Opt-in** (Live ears). During a done or failed readout, the `.latest` ear keeps showing the lead session, and `sortedSessions` puts processing sessions first. So "lazynotch done" sits directly beside another, still-working agent's creature.
- Fix: While `earReadouts.current` is non-nil, resolve the `.latest` sprite to the session whose `id == readout.sessionId`, and fall back to the lead when that session is gone.
- Source: NotchContentView.swift:141-147; Services/SessionStore.swift:31-37

## CN9 · P2 · Polish
- What: **Defaults** (the percent growth) and **opt-in** (readouts). The grown black is drawn but not hit-tested, so a click on "95%", "lazynotch #1" or "done" goes to the front app's menu hidden underneath (here iTerm's "Uploads").
- Fix: Hit-test `visibleCollapsedRect`. Route a click on a readout to `openSession(readout.sessionId)`, and a click on the percent to `openUsageFromRing()`.
- Source: Services/NotchPanelManager.swift:133-136

## CN10 · P2 · Question
- What: **Opt-in** (Live ears). Hovering the notch cancels the readout, so moving the pointer in to read or click it erases it. DESIGN.md states this ("Hover … cancels it").
- Fix: Owner: on hover, freeze the readout (stop its dwell timer) and clear it on pointer exit or click, instead of calling `earReadouts.cancel()` on hover-in.
- Source: NotchContentView.swift:598-600
- Owner decision note (overrides the Fix where they differ): Reaching for the readout shouldn't erase it.

## CN11 · P2 · Polish
- What: **Opt-in** (Live ears). The usage number jumps between two forms. At rest it is "95%" beside a ring; during a readout `ringPercent` is nil, so `percentLabelOutside` is false and a heavy "95" is drawn inside the 20pt ring, crowding the stroke.
- Fix: Pass `percentLabelOutside: [leftContent, rightContent].contains { $0 == .ring \|\|$0 == .agenda }`, so the ear never draws the inner number. During a readout the arc stands alone, as DESIGN.md's "percentage steps aside" describes.
- Source: NotchContentView.swift:1052; Views/Components/UsageRingView.swift:36-39

## CN12 · P2 · Polish
- What: **Defaults** (usage at 90% or more). The critical ring grows from 15pt to 20pt, about 22pt outer, to fit an inner number that the ear no longer draws. It becomes the heaviest object in the band, outweighing the 15pt needs-you creature.
- Fix: Use `criticalDiameter` only when `valueLabel != nil`. With `percentLabelOutside`, keep 15pt and the 3pt stroke at every percentage.
- Source: Views/Components/UsageRingView.swift:13-16, 46-50

## CN14 · P2 · Polish
- What: **Opt-in** (Live ears). Readout text sits about 3pt from the visible black edge ("lazynotch #2"), and "shots" ends 6pt after iTerm's "Uploads" (`compacting-3`). `outerInset` 10 is measured from the frame, and the shape's 6pt flare eats most of it.
- Fix: `outerInset` 10 → 16 (10 + `closedTop`), and keep `growth` adding it, so the text keeps 10pt from the drawn black.
- Source: Services/EarReadout.swift:157, 187; NotchContentView.swift:706-707

## CN16 · P2 · Question
- What: **Defaults.** The base ear carries `earExtraWidth` 16 (8pt per side). Its comment says this exists only so a focus timer fits, yet it is hit-tested and covers the front app's last menu title in every state.
- Fix: Owner: add `earExtraWidth` only when a slot is `.agenda`, which gives back 8pt of menu bar per side for everyone else.
- Source: Services/NotchPanelManager.swift:82, 282
- Owner decision note (overrides the Fix where they differ): This gives back 8pt of the menu bar per side.

## CN17 · P2 · Polish
- What: **Defaults.** The broken-hook dot and the "a hook needs repair" VoiceOver phrase require `side == .left`, but the default creature is in the right ear (left `.ring`, right `.latest`). A broken hook is never signalled in the closed notch at defaults.
- Fix: Replace `side == .left` with "the first side whose slot `isSprite`": `side == (leftContent.isSprite ? .left : .right)` in both places.
- Source: NotchContentView.swift:1016, 1084; NotchContentView.swift:81-82

## CN18 · P2 · Question
- What: **Defaults.** The code defaults to the ring on the left and the creature on the right. DESIGN.md (Ear Creature) says the left ear holds the mascot and count and the right holds the ring, and the shots show a personalised left latest / right agenda. Three sources disagree on what a new user sees.
- Fix: Owner: pick one. Either change both defaults to left `.latest` and right `.ring` to match DESIGN.md, or rewrite DESIGN.md's Ear Creature paragraph. Then recapture on a clean defaults domain.
- Source: NotchContentView.swift:81-82; Core/AppSettings.swift:161
- Owner decision note (overrides the Fix where they differ): Change the code to match DESIGN.md: creature on the left, ring on the right.

## CN19 · P2 · Polish
- What: **Defaults.** Several closed-notch springs ignore the pack's motion style: hover uses damping 0.74, panel open 0.78 and close 0.88, all hard-coded. Calm packs, which DESIGN.md defines as having no overshoot, still bounce on hover.
- Fix: `collapsedHoverAnimation` → `Motion.select(style, reduceMotion:)`. In `panelAnimation`, keep the 0.5 and 0.36 responses but take the damping from `Motion.damping(style, reduceMotion:)`, which is 1.0 for Calm.
- Source: NotchContentView.swift:185-204

## CN21 · P2 · Polish
- What: **Defaults.** VoiceOver hears only the lead creature ("lazynotch, busy"). The roll call is `accessibilityHidden`, so the fleet's size and moods are never spoken.
- Fix: When sessions ≥ 2, append "\(others) other agents: \(n) busy, \(m) resting" to the sprite's `accessibilityLabel`, built from `rollCallMoods`.
- Source: NotchContentView.swift:1009-1020; Views/Signatures/RollCallDots.swift:37

## CN22 · P2 · Polish
- What: **Defaults** (hover). The roll call caps at 3 dots with no overflow, so 5 sessions show 3 of the 4 others and the fifth vanishes.
- Fix: When `moods.count > maxDots`, draw 2 dots plus a "+\(count - 2)" label in `bandInkSecondary`, 10pt semibold, tabular.
- Source: Views/Signatures/RollCallDots.swift:15, 18-20

## CN15 · P3 · Polish
- What: **Opt-in** (Live ears). The name hugs the left ear's outer edge and the status hugs the right's, leaving 20pt to 40pt holes between "done" and the ring and between the name and the creature. The words read as detached from their icons.
- Fix: Set the name frame to `.trailing` and the status frame to `.leading`, with `innerInset` 8pt to the creature and to the ring's outer edge. Leave `growth` unchanged.
- Source: NotchContentView.swift:686-690, 708

## CN20 · P3 · Polish
- What: **Opt-in** (agenda slot). The meeting label is a bare "12m" with no noun or glyph. Beside a usage ring it reads as a timer or a reset countdown.
- Fix: Prefix `Image(systemName: "calendar")` at `panelIcon(size: 8, weight: .semibold)` in the same ink, with a 2pt gap as `focusPaused` uses. Add its 10pt to `width(of:)` for the meeting case.
- Source: Views/AgendaEar.swift:99-104

## CN23 · P3 · Polish
- What: **Defaults.** Ear text uses 10.5pt, which is off the 10/11/12/13 scale. The count (10.5 bold) and percent (10 semibold) sit as siblings across the notch at two sizes and two weights.
- Fix: `countSize` 10.5 → 10, matching `percentSize`, both semibold and tabular. Readout `textSize` 10.5 → 11, the label role. Re-run EarLabelLayoutTests.
- Source: Services/EarLabelLayout.swift:11-14; Views/Components/EarLabels.swift:11, 24

## CN24 · P3 · Polish
- What: **Defaults.** The ring rests 1pt above the creature (`collapsedUsageRingOffsetY` -1), so "95%" and the count "1" don't share a centre line across the notch (about 1.3pt apart in the shot).
- Fix: Rest offset -1 → 0. On hover, keep the ring at 0 (the sprite doesn't drop on hover) instead of +2.
- Source: NotchContentView.swift:276-278

## CN25 · P3 · Question
- What: **Defaults.** With one agent waiting, the amber "1" repeats the "!" the mascot already shows, and its growth widens the ears for no new information.
- Fix: Owner: show `EarCountLabel` only when `needsYouCount >= 2` (`countSide` returns nil below 2).
- Source: NotchContentView.swift:471-475

## CN26 · P3 · Question
- What: **Opt-in** (theme avatars). A needs-you creature bobs every 1.2s with a pulsing glow for the whole wait, which can last 30 minutes or more in peripheral vision.
- Fix: Owner: after `BlockedArc.span` (300s), set the bob amplitude to 0 and hold the glow at 0.85. The full arc already marks "long wait".
- Source: Views/GlowPetView.swift:62, 186-187
- Owner decision note (overrides the Fix where they differ): Half an hour of bobbing in peripheral vision is noise. The arc already marks a long wait.

## CN27 · P3 · Question
- What: **Opt-in** (theme avatars). Compacting maps to `.working`, so in the ear a compacting agent (busy but not progressing) looks identical to one doing work.
- Fix: Owner: decide whether compacting needs a closed-notch cue. If yes, hold the working creature's eyes closed while `compacting` is set, a shape-only change with no new colour.
- Source: Models/PetMood.swift:14
- Owner decision note (overrides the Fix where they differ): This is a change of shape only, with no new colour.

## CN28 · P3 · Polish
- What: **Opt-in** (edge glow on, Night leak). As the needs-you glow fades, a 6pt lit strip with a hard vertical edge shows at each ear's top outer corner (x ≈ 248–255pt and 545–551pt in the crop). Cause untraced: it may be the edge glow's outline, taken from `visibleCollapsedRect` when the burst starts, before the ears finish springing to their needs-you growth.
- Fix: Required result: no hard vertical edge, with the glow at the flare fading with its surroundings. Recapture with the edge glow off to isolate the layer. If it is the edge glow, recompute its outline when `earGrowth` settles (after the `pop` response, 0.42s).
- Source: NotchContentView.swift:568-571; Views/EdgeGlow/EdgeGlowController.swift:66-71

## CN29 · P3 · Polish
- What: **Opt-in** (agenda slot). `.minimumScaleFactor(0.8)` can shrink the ear label to 8.4pt, below the 10pt type floor, although `growth` already widens the ear to fit.
- Fix: Remove `.minimumScaleFactor(0.8)`.
- Source: Views/AgendaEar.swift:137

## CN30 · P3 · Polish
- What: **Opt-in** (agenda slot, Focus island off). The paused glyph is 6.5pt, too small to read as "pause" beside 10.5pt digits.
- Fix: `panelIcon(size: 6.5)` → 8, and `width(of:withPause:)` 8.5 → 10.
- Source: Views/AgendaEar.swift:86

