# CN · Closed notch: design review

Scope: `NotchContentView.swift` (closed and header parts), `Views/GlowPetView.swift`, the ears, ring and notch shape (`EarLabels`, `EarTextStyle`, `EarLabelLayout`, `EarReadout`, `UsageRingView`, `NotchShape`, `AgendaEar`, `RollCallDots`, `NotchNeedsYouLeak`, `NotchWakeGlow`), and `Theme/Motion.swift`. Shots: `night/collapsed-*.png` (all 21) and `night/glow-needsyou.png`. I skipped the Island, music and tab-row code, as GROUPS.md asks.

## Evidence caveat (read first)

The collapsed shots are not a clean state matrix. Read them as "what the owner's machine looked like", not "what each state looks like":
- **Real sessions were live during capture.** `scripts/capture_live.sh` launches with the owner's real `CLAUDE_CONFIG_DIR`. As a result:
  - `done-1` reads "lazynotch #1" and `error-1` reads "lazynotch #2". `SessionStore.shortLabel` (SessionStore.swift:331-337) adds "#N" only when a second "lazynotch" session exists.
  - `compacting-3` shows a "shots done" readout from a real session in `design/shots`, and `compacting-5` shows "lazynotch #1 done".
  - The lead creature is often the real working session, so the idle-*, working-* and compacting-* shots look alike for reasons that may not be the state machine.
- **The capture prefs are not the defaults.**
  - The owner has `notchLeftContent = latest` and `notchRightContent = agenda`, while the code defaults are left `.ring` and right `.latest` (NotchContentView.swift:81-82, AppSettings.swift:161).
  - Live ears is on (the default is off, SettingsAlertsView.swift:5).
  - Edge glow is on in "Notch + Top bar" at bright intensity (off by default per DESIGN.md).
  - A first-run user therefore sees the creature in the **right** ear and the ring on the **left**, with no readouts and no glow.
- **The 95% ring is probably real usage.** The capture script does not set `NOTCHDECK_RING_PCT` (DebugEarHooks.swift:6-9).
- **Recapture request:**
  - Use a clean defaults domain and no live agent sessions: `CLAUDE_CONFIG_DIR` pointed at an empty folder.
  - Take one set with defaults, then one with Live ears, wait reminder and edge glow on.
  - Add a hover frame (roll call) and a 2-waiting frame.

Each finding below is tagged **defaults** (every user sees it) or **opt-in** (only after a setting is changed). Its P level is set by that reach. Where a claim rests on code rather than a shot, the Shot column says `source`.

## The group question: does a glance tell the user what each agent is doing and who needs them, without noise?

**"Does anything need me?" Yes, and it is the closed notch's best moment.**
- The needs-you mascot gets the "!" sprite, an amber count and (on Night) a one-off amber leak under the ear.
- Nothing else in the band is amber, so the answer pops at a glance (`collapsed-waiting-*`, `collapsed-question-*`).

**"Who needs me?" No.**
- When an agent really waits, the readout is swapped for count plus ring (`drawsAsLabels`, EarReadout.swift:311-315). The project name is never drawn, even with Live ears on, although its Settings hint promises "Show agent name and status beside the notch" (SettingsAlertsView.swift:35).
- With mascots on by default, every Claude session is the same orange sprite. With five Claude agents, "1 needs you" doesn't say which one (CN3, CN4).

**"What is each agent doing?" No.**
- The closed notch draws exactly one creature, whether 1, 3 or 5 sessions are live.
- The rest of the fleet shows only on hover, as at most three roll-call dots (CN5, CN22).
- By the source geometry, two of those three dots land under the camera housing (CN6).
- With the default mascots, the one creature's mood shows only as a ~3pt shadow tint behind an orange body (CN4).

**Noise.** Mostly calm. Two things work against it:
- At 90% or more, the usage ring becomes the largest and reddest object in the band (CN12, CN13).
- The ears are wider than they need to be on both sides, covering the front app's menus (CN2, CN16).

**Verdict:** The closed notch answers "needs me?" well, and "who" and "what" poorly. The cheapest fixes:
- Name the waiting agent (CN3).
- Show the roll call at rest (CN5).
- Fix the roll call's direction (CN6).

## 1. Nielsen scores (closed notch only)

| # | Heuristic | Score | Key issue | Findings that earn the next point |
|---|---|---|---|---|
| 1 | Visibility of system status | 2 | Needs-you is clear, but who needs you, how many agents there are and what the others are doing are invisible; the wait reminder's ear text never renders | CN3, CN5, CN6, CN7, CN4 → 3 |
| 2 | Match with the real world | 3 | Creatures, "done" and "failed" read naturally; a bare "12m" meeting label and the "95" inside the ring are cryptic | CN20, CN11 → 4 |
| 3 | User control and freedom | 3 | A click on a creature opens its session, but a click on a readout or the percent falls through to another app's hidden menu | CN9 → 4 |
| 4 | Consistency and standards | 2 | The number has two presentations, text sizes are off-scale, motion bypasses the tokens, the defaults contradict DESIGN.md, and the broken-hook dot is left-only | CN11, CN17, CN18, CN19, CN23 → 3 |
| 5 | Error prevention | 2 | The grown black is not hit-tested, so clicks land in menus the user cannot see; the ears hide the front app's last menu | CN2, CN9, CN16 → 3 |
| 6 | Recognition rather than recall | 2 | The fleet appears only on hover; the meeting label has no noun | CN5, CN20 → 3 |
| 7 | Flexibility and efficiency | 3 | Slots, Live ears and the reminder are configurable; there is no closed-state path to the waiting agent | CN3 → 4 |
| 8 | Aesthetic and minimalist design | 3 | Calm overall, but the "%" is clipped, the critical ring is oversized, a glow seam shows and readout words float | CN1, CN12, CN28, CN15 → 4 |
| 9 | Recognise, diagnose, recover from errors | 3 | "failed" is red and announced; the broken-hook signal disappears at the default slot order | CN17 → 4 |
| 10 | Help and documentation | 2 | The ring has a tooltip; nothing teaches the hover roll call or what the ear count means | CN5, CN21 → 3 |

Total 25/40.

## 2. Design-specificity verdict

This surface is clearly authored for this product, not generic:
- One creature per agent, the One Amber Rule and the needs-you leak under the ear are ideas you won't find in other notch utilities.
- The ear geometry is measured with care: growth budgets, tabular digits and art-fit for tall mascot sprites.

Where it slips into generic, it does so by accretion rather than intent:
- The ring, percent, count, readout, agenda label and roll call each solve one problem, and each brings its own size, inset and animation.
- The result is a band that is correct in parts but not composed as a whole.

The default mascot (an orange pixel crab in every mood) also overrides the system's main idea, that mood is colour and glow, at exactly the size where that idea matters most.

## 3. Strengths to keep

1. **Needs-you wins cleanly.** The amber count, the "!" sprite and the leak under the ear (light under the door) are the one loud thing in the band, and they are reserved for the one thing that matters. Keep `ClosedNotchMode`'s needs-you-first priority, and keep the leak firing only on a rise in the count (NotchNeedsYouLeak.swift:9-11).
2. **Measured ear growth instead of clipping.** `EarLayout.labelGrowth`, `EarLayout.growth` and the `minGrowth`/`maxGrowth` caps measure text heavier than they draw it, so labels rarely truncate. The method is right; only one constant is off (CN1).
3. **Motion respects Reduce Motion and Still.** Hover scale, wake glow, leak, roll call, bob and ring draw-in all gate on `motionOff` or `Motion.*`, and they fall back to a still frame rather than vanishing. Keep this discipline as the motion tokens are tightened (CN19).

## 4. Top issues

1. **Nobody is named (CN3).** The product principle is "the closed notch must answer 'does anything need me?'". For a multi-agent developer the next question is always "which one?", and the code deliberately removes the one place that could say it. Variant A (count plus ring) was an owner choice, so this is a Question. But the Live ears setting already promises the name, and with Live ears on the name costs no new UI: just stop suppressing the left line.
2. **The fleet is invisible when closed (CN5, CN6, CN22).** One creature stands for N agents. The only fleet signal is a hover roll call, and by the layout maths most of it draws under the hardware notch. A user with five agents cannot tell, at a glance, that four of them exist.
3. **Mascots at 15pt erase mood (CN4).** On by default, the Claude, Codex and Devin sprites keep their brand body colour in every mood. Working, resting and finished look the same apart from a 3.3pt shadow tint. Mascot art is off-limits, so the question is where mascots appear, not what they look like.
4. **The ears take more menu bar than they need (CN2, CN16, CN9).**
   - At defaults, the percent label's growth is applied to both ears.
   - The base ear carries 16pt of extra width that exists only for the agenda timer.
   - None of the grown black is hit-tested, so it hides the front app's menus ("Help" reads "He" in every shot) and swallows clicks into menus the user can't see.
5. **Clipping on the hero number (CN1).** The "%" of "95%" is cut by the ear's edge. The cause is one constant in `EarLayout.outerRoom`, which forgets the shape's 6pt top flare. The same miss leaves readout text about 3pt from the edge (CN14).

## 5. Persona red flags

**Agent-heavy dev glancing mid-task (from PRODUCT.md).** Three Claude agents run in three repos, and the user glances every few seconds.
- One orange crab sits left of the notch. It looks the same whether its agent is busy or resting (CN4), and nothing says two more agents exist (CN5).
- When one blocks, the amber "1" appears, but the user has to open the panel to learn which repo it is (CN3).
- If they turned on the wait reminder, the "waiting 5m" ear text never appears (CN7).
- If they have Live ears on and an agent finishes, "kumiko done" can sit next to a different agent's creature (CN8).

**Alex, impatient power user.**
- Sees "lazynotch done" in the ear and clicks it. The click lands on the front app's hidden "Uploads" menu (CN9).
- Moves the pointer toward the notch to read the readout, and hover cancels it (CN10).
- Can't reach iTerm's Help menu with the mouse while Notchfly runs, because the ear is hit-tested over it (CN16).

**Sam, VoiceOver user.**
- The closed creature announces "lazynotch, busy" and nothing about the other agents. The roll call is `accessibilityHidden` (CN21).
- The broken-hook warning is spoken only when the creature is in the left ear, which is not the default (CN17).
- The count and percent labels are hidden from VoiceOver by design, which is fine because the sprite and ring speak them.
- The wait reminder posts "name, needs you" instead of the "waiting 5m" it is about, so Sam hears a repeat with no new information (CN7).

## 6. Findings

| ID | P | Kind | H | Shot | Source | What is wrong | Fix |
|---|---|---|---|---|---|---|---|
| CN1 | P1 | Polish | 8 | night/collapsed-waiting-1.png | Services/EarLabelLayout.swift:33-35; NotchShape.swift:41-46 | **Defaults.** The "%" of "95%" is clipped by the right ear's edge. `outerRoom` counts the black as reaching `closedBottom` (14pt) past the slots, but the drawn shape's straight side sits `topCornerRadius` (6pt) inside the frame, so the 6pt `labelEdgeInset` is really about 0pt. | In `outerRoom`, set `earVisible = (sideWidth - closedTop) / 2 + closedBottom - closedTop`, so the percent and count keep a real 6pt from the drawn edge. Add a case to EarLabelLayoutTests asserting "100%" ends at least 6pt inside the drawn edge at `maxLabelGrowth`. |
| CN2 | P1 | Polish | 5 | night/collapsed-idle-1.png | NotchContentView.swift:531-536; Services/NotchPanelManager.swift:134-136 | **Defaults.** `earGrowth` pads both sides, so the percent label beside the ring widens the other ear by the same ~23pt. That ear then holds empty black that covers the front app's menu titles ("Help" reads "He" left of an unused gap). | Make growth per side: have `EarLayout.labelGrowth` return `(left, right)`, pad `.leading` and `.trailing` separately, and inset `visibleCollapsedRect` by each side's own growth. A percent on the right then grows only the right ear. |
| CN3 | P1 | Question | 1 | night/collapsed-waiting-3.png | Services/EarReadout.swift:311-315; Views/SettingsAlertsView.swift:35 | **Defaults, and opt-in.** The closed notch never names the agent that needs you. A real needs-you readout is replaced by count plus ring (`drawsAsLabels`), even with Live ears on, whose hint promises "agent name and status". With several sessions of one provider, the ear can't say which one is blocked. | Owner: with Live ears on, keep drawing the left (name) line for real needs-you readouts for their 8s dwell, and draw the count beside the creature as now. Change `earReadoutOverlay` to skip only the right line when `drawsAsLabels`. With Live ears off, leave it as is. |
| CN4 | P1 | Question | 1 | night/collapsed-working-1.png | NotchContentView.swift:1089; Views/GlowPetView.swift:397-405 | **Defaults** (mascots on). At 15pt the upstream mascot keeps its provider body colour (Claude orange) in every mood. Mood shows only as a `glowSpread 0.22` shadow, a radius of about 3.3pt, so working, resting and done look alike. The orange body also sits beside the amber count, a near hue. | Owner: keep the mascot art, amber and needs-you logic untouched, and change where mascots appear. Draw the 15pt ear with the theme creature, and keep mascots in the 22pt flock and the 34pt pop. Expose this as Settings > Appearance > Mascots > "Use in the notch" (default off). |
| CN5 | P1 | Question | 1 | night/collapsed-working-5.png | NotchContentView.swift:1099-1105 | **Defaults.** The closed notch draws one creature for 1, 3 or 5 sessions. The rest of the fleet shows only on hover (`isShown: … isCollapsedHovered`), so a glance can't tell that other agents exist. | Owner: show the roll-call dots at rest whenever there are 2 or more sessions, at their current 6pt size and shape-coded moods, and keep the hover slide-out as the motion. Add the dots' width to the side's growth (see CN6) so they sit in the black. |
| CN6 | P1 | Polish | 1 | source | Views/Signatures/RollCallDots.swift:13-15, 31; NotchContentView.swift:252-256, 1103; Services/EarLabelLayout.swift:30-32 | **Defaults** (hover). The roll call slides toward the notch (`direction` +1 on the left, -1 on the right), at 10, 20 and 30pt from the creature's centre. That centre is 12pt outside the hardware notch edge (18pt on hover): the slot centre sits 3pt inside the edge, plus a 15pt offset, plus 6pt more on hover. Dots 2 and 3 therefore fall at -2pt and -12pt, under the camera housing where there are no pixels. Derived from source; verify on hardware. | Reverse the direction to slide outward (`direction: side == .right ? 1 : -1`) at an 8pt pitch, and add `RollCallDots.maxDots * 8` to that side's growth while the dots show. |
| CN7 | P1 | Polish | 1 | source | Services/EarReadout.swift:232-236, 313-315; Services/WaitReminder.swift:62 | **Opt-in** (Wait reminder + Live ears). The reminder's ear text "waiting 5m" never renders. `remind()` offers a `.needsYou` readout while the agent is still waiting, so `drawsAsLabels` is always true and the overlay and its growth are both zeroed. VoiceOver hears "name, needs you" instead of the reminder. | Add `let isReminder: Bool` to `EarReadout`. Set it in `remind()`, return `false` from `drawsAsLabels` when it is set, and announce "\(name), waiting \(minutes)m". |
| CN8 | P2 | Polish | 4 | night/collapsed-done-5.png | NotchContentView.swift:141-147; Services/SessionStore.swift:31-37 | **Opt-in** (Live ears). During a done or failed readout, the `.latest` ear keeps showing the lead session, and `sortedSessions` puts processing sessions first. So "lazynotch done" sits directly beside another, still-working agent's creature. | While `earReadouts.current` is non-nil, resolve the `.latest` sprite to the session whose `id == readout.sessionId`, and fall back to the lead when that session is gone. |
| CN9 | P2 | Polish | 5 | night/collapsed-done-1.png | Services/NotchPanelManager.swift:133-136 | **Defaults** (the percent growth) and **opt-in** (readouts). The grown black is drawn but not hit-tested, so a click on "95%", "lazynotch #1" or "done" goes to the front app's menu hidden underneath (here iTerm's "Uploads"). | Hit-test `visibleCollapsedRect`. Route a click on a readout to `openSession(readout.sessionId)`, and a click on the percent to `openUsageFromRing()`. |
| CN10 | P2 | Question | 6 | source | NotchContentView.swift:598-600 | **Opt-in** (Live ears). Hovering the notch cancels the readout, so moving the pointer in to read or click it erases it. DESIGN.md states this ("Hover … cancels it"). | Owner: on hover, freeze the readout (stop its dwell timer) and clear it on pointer exit or click, instead of calling `earReadouts.cancel()` on hover-in. |
| CN11 | P2 | Polish | 4 | night/collapsed-done-1.png | NotchContentView.swift:1052; Views/Components/UsageRingView.swift:36-39 | **Opt-in** (Live ears). The usage number jumps between two forms. At rest it is "95%" beside a ring; during a readout `ringPercent` is nil, so `percentLabelOutside` is false and a heavy "95" is drawn inside the 20pt ring, crowding the stroke. | Pass `percentLabelOutside: [leftContent, rightContent].contains { $0 == .ring \|\| $0 == .agenda }`, so the ear never draws the inner number. During a readout the arc stands alone, as DESIGN.md's "percentage steps aside" describes. |
| CN12 | P2 | Polish | 8 | night/collapsed-waiting-1.png | Views/Components/UsageRingView.swift:13-16, 46-50 | **Defaults** (usage at 90% or more). The critical ring grows from 15pt to 20pt, about 22pt outer, to fit an inner number that the ear no longer draws. It becomes the heaviest object in the band, outweighing the 15pt needs-you creature. | Use `criticalDiameter` only when `valueLabel != nil`. With `percentLabelOutside`, keep 15pt and the 3pt stroke at every percentage. |
| CN13 | P2 | Question | 8 | night/collapsed-waiting-1.png | Views/Components/UsageRingView.swift:66-69 | **Defaults.** At 80% or more, the ring is a near-full Fault Red circle in every glance, for days at the end of a weekly window. It competes with amber as the band's loudest colour, against "Quiet until it matters". | Owner (colour): decide whether the ring stays red from 80%, or holds Mist Ink until 95% and uses red only at 100%. The "95%" label already carries the number. |
| CN14 | P2 | Polish | 8 | night/collapsed-error-1.png | Services/EarReadout.swift:157, 187; NotchContentView.swift:706-707 | **Opt-in** (Live ears). Readout text sits about 3pt from the visible black edge ("lazynotch #2"), and "shots" ends 6pt after iTerm's "Uploads" (`compacting-3`). `outerInset` 10 is measured from the frame, and the shape's 6pt flare eats most of it. | `outerInset` 10 → 16 (10 + `closedTop`), and keep `growth` adding it, so the text keeps 10pt from the drawn black. |
| CN15 | P3 | Polish | 8 | night/collapsed-done-1.png | NotchContentView.swift:686-690, 708 | **Opt-in** (Live ears). The name hugs the left ear's outer edge and the status hugs the right's, leaving 20pt to 40pt holes between "done" and the ring and between the name and the creature. The words read as detached from their icons. | Set the name frame to `.trailing` and the status frame to `.leading`, with `innerInset` 8pt to the creature and to the ring's outer edge. Leave `growth` unchanged. |
| CN16 | P2 | Question | 5 | night/collapsed-idle-1.png | Services/NotchPanelManager.swift:82, 282 | **Defaults.** The base ear carries `earExtraWidth` 16 (8pt per side). Its comment says this exists only so a focus timer fits, yet it is hit-tested and covers the front app's last menu title in every state. | Owner: add `earExtraWidth` only when a slot is `.agenda`, which gives back 8pt of menu bar per side for everyone else. |
| CN17 | P2 | Polish | 9 | source | NotchContentView.swift:1016, 1084; NotchContentView.swift:81-82 | **Defaults.** The broken-hook dot and the "a hook needs repair" VoiceOver phrase require `side == .left`, but the default creature is in the right ear (left `.ring`, right `.latest`). A broken hook is never signalled in the closed notch at defaults. | Replace `side == .left` with "the first side whose slot `isSprite`": `side == (leftContent.isSprite ? .left : .right)` in both places. |
| CN18 | P2 | Question | 4 | night/collapsed-idle-1.png | NotchContentView.swift:81-82; Core/AppSettings.swift:161 | **Defaults.** The code defaults to the ring on the left and the creature on the right. DESIGN.md (Ear Creature) says the left ear holds the mascot and count and the right holds the ring, and the shots show a personalised left latest / right agenda. Three sources disagree on what a new user sees. | Owner: pick one. Either change both defaults to left `.latest` and right `.ring` to match DESIGN.md, or rewrite DESIGN.md's Ear Creature paragraph. Then recapture on a clean defaults domain. |
| CN19 | P2 | Polish | 4 | source | NotchContentView.swift:185-204 | **Defaults.** Several closed-notch springs ignore the pack's motion style: hover uses damping 0.74, panel open 0.78 and close 0.88, all hard-coded. Calm packs, which DESIGN.md defines as having no overshoot, still bounce on hover. | `collapsedHoverAnimation` → `Motion.select(style, reduceMotion:)`. In `panelAnimation`, keep the 0.5 and 0.36 responses but take the damping from `Motion.damping(style, reduceMotion:)`, which is 1.0 for Calm. |
| CN20 | P3 | Polish | 6 | source | Views/AgendaEar.swift:99-104 | **Opt-in** (agenda slot). The meeting label is a bare "12m" with no noun or glyph. Beside a usage ring it reads as a timer or a reset countdown. | Prefix `Image(systemName: "calendar")` at `panelIcon(size: 8, weight: .semibold)` in the same ink, with a 2pt gap as `focusPaused` uses. Add its 10pt to `width(of:)` for the meeting case. |
| CN21 | P2 | Polish | 1 | source | NotchContentView.swift:1009-1020; Views/Signatures/RollCallDots.swift:37 | **Defaults.** VoiceOver hears only the lead creature ("lazynotch, busy"). The roll call is `accessibilityHidden`, so the fleet's size and moods are never spoken. | When sessions ≥ 2, append "\(others) other agents: \(n) busy, \(m) resting" to the sprite's `accessibilityLabel`, built from `rollCallMoods`. |
| CN22 | P2 | Polish | 1 | source | Views/Signatures/RollCallDots.swift:15, 18-20 | **Defaults** (hover). The roll call caps at 3 dots with no overflow, so 5 sessions show 3 of the 4 others and the fifth vanishes. | When `moods.count > maxDots`, draw 2 dots plus a "+\(count - 2)" label in `bandInkSecondary`, 10pt semibold, tabular. |
| CN23 | P3 | Polish | 4 | night/collapsed-waiting-1.png | Services/EarLabelLayout.swift:11-14; Views/Components/EarLabels.swift:11, 24 | **Defaults.** Ear text uses 10.5pt, which is off the 10/11/12/13 scale. The count (10.5 bold) and percent (10 semibold) sit as siblings across the notch at two sizes and two weights. | `countSize` 10.5 → 10, matching `percentSize`, both semibold and tabular. Readout `textSize` 10.5 → 11, the label role. Re-run EarLabelLayoutTests. |
| CN24 | P3 | Polish | 4 | night/collapsed-waiting-1.png | NotchContentView.swift:276-278 | **Defaults.** The ring rests 1pt above the creature (`collapsedUsageRingOffsetY` -1), so "95%" and the count "1" don't share a centre line across the notch (about 1.3pt apart in the shot). | Rest offset -1 → 0. On hover, keep the ring at 0 (the sprite doesn't drop on hover) instead of +2. |
| CN25 | P3 | Question | 8 | night/collapsed-waiting-1.png | NotchContentView.swift:471-475 | **Defaults.** With one agent waiting, the amber "1" repeats the "!" the mascot already shows, and its growth widens the ears for no new information. | Owner: show `EarCountLabel` only when `needsYouCount >= 2` (`countSide` returns nil below 2). |
| CN26 | P3 | Question | 8 | source | Views/GlowPetView.swift:62, 186-187 | **Opt-in** (theme avatars). A needs-you creature bobs every 1.2s with a pulsing glow for the whole wait, which can last 30 minutes or more in peripheral vision. | Owner: after `BlockedArc.span` (300s), set the bob amplitude to 0 and hold the glow at 0.85. The full arc already marks "long wait". |
| CN27 | P3 | Question | 1 | source | Models/PetMood.swift:14 | **Opt-in** (theme avatars). Compacting maps to `.working`, so in the ear a compacting agent (busy but not progressing) looks identical to one doing work. | Owner: decide whether compacting needs a closed-notch cue. If yes, hold the working creature's eyes closed while `compacting` is set, a shape-only change with no new colour. |
| CN28 | P3 | Polish | 8 | night/collapsed-waiting-3.png | NotchContentView.swift:568-571; Views/EdgeGlow/EdgeGlowController.swift:66-71 | **Opt-in** (edge glow on, Night leak). As the needs-you glow fades, a 6pt lit strip with a hard vertical edge shows at each ear's top outer corner (x ≈ 248–255pt and 545–551pt in the crop). Cause untraced: it may be the edge glow's outline, taken from `visibleCollapsedRect` when the burst starts, before the ears finish springing to their needs-you growth. | Required result: no hard vertical edge, with the glow at the flare fading with its surroundings. Recapture with the edge glow off to isolate the layer. If it is the edge glow, recompute its outline when `earGrowth` settles (after the `pop` response, 0.42s). |
| CN29 | P3 | Polish | 4 | source | Views/AgendaEar.swift:137 | **Opt-in** (agenda slot). `.minimumScaleFactor(0.8)` can shrink the ear label to 8.4pt, below the 10pt type floor, although `growth` already widens the ear to fit. | Remove `.minimumScaleFactor(0.8)`. |
| CN30 | P3 | Polish | 8 | source | Views/AgendaEar.swift:86 | **Opt-in** (agenda slot, Focus island off). The paused glyph is 6.5pt, too small to read as "pause" beside 10.5pt digits. | `panelIcon(size: 6.5)` → 8, and `width(of:withPause:)` 8.5 → 10. |

Count: P0 0 · P1 7 (CN1–CN7) · P2 13 (CN8–CN14, CN16–CN19, CN21, CN22) · P3 10 (CN15, CN20, CN23–CN30). Total 30.

## 7. Provocative questions

1. **Should one creature stand for the whole fleet?** The closed notch spends its ear on "the latest agent". For someone running five, would a row of five 6pt mood dots, with the lead creature only when something needs you, answer more per glance than one detailed sprite?
2. **Is "which one" part of "does anything need me"?** Variant A says no; the Live ears setting says yes. If the answer is yes, the name belongs in the ear by default during needs-you, and the count becomes the extra.
3. **Do mascots belong at 15pt?** At the ear's size, brand-coloured sprites cancel the Firefly Jar's central idea that mood is light. Would the identity hold better if mascots lived in the panel and the notch kept the theme creature?
4. **How much menu bar is Notchfly allowed to take, and when?** Today the ears permanently claim about 30pt to 50pt beside the notch on both sides, and the grown part swallows clicks. A senior Mac designer would set a budget, such as "the hardware notch plus one icon per side at rest", and grow only to say something.

## Out of scope, noticed

- Island: while music plays, the album art replaces the creature in the closed notch (`ClosedNotchMode` priority), so working and finished agents are invisible during music. This bears directly on the CN question; flagged for the Island owner.
- Settings/Alerts (ST): the owner's edge glow fires a bright red flare across the menu bar on every failed turn (`collapsed-error-*`). Consider whether `edgeGlowOnFailed` should default on when it is enabled.
- Perf: `AgendaEar` runs a 1s `TimelineView` even while it shows only the ring fallback (AgendaEar.swift:58).
- Capture tooling: `scripts/capture_live.sh` should launch with an empty `CLAUDE_CONFIG_DIR` and a scratch defaults domain so the shots represent defaults.
