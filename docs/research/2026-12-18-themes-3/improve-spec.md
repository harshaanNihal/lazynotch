# Existing themes: improvement spec (2026-12-18, swarm themes3, auditor: fable)

Audited `theme/integration2` at `d9dc42d` (worktree `../lazynotch-theme-int2`) against the renders in `../2026-12-18-themes-2/previews/lead2-b/`. Paths below are relative to that worktree. Match on the quoted text, not on line numbers.

**Result:** 6 recommends, 1 owner call. One base palette changes (Daylight, two roles, one of them drawn). Increase Contrast gets derived ink changes in 9 packs. Amber, the band, every provider tone and every alive colour stay as they are.

**How the numbers were made.** A Python port of the app's `contrastRatio`, `mix`, `readable`, `increasedContrast()`, `tunedSecondaryTones` and HSV hue, plus CIEDE2000 and the Machado 2009 protan and deutan matrices. It reproduces the six ratios printed on every sheet and the S5 table in `../2026-12-18-themes/decision.md`. Scripts, their output and two mockups are in `math/`. Hexes marked "computed" come from the port and can differ from the app by one step in a channel; tests assert ratios, never those hexes.

---

## 1. The eight packs

**Night.** The reference pack and it shows: the widest ink ladder (15.8, 8.0, 5.3 in `night.png`), the best alive against fault separation of the old packs, shared with Minimal Mono (ΔE00 57.4, 2.86:1 in lightness), and the only gradient ground. Weak points are small. Under Increase Contrast the Failed red falls to 4.17:1 on the lifted well, with plan mode at 3.92 and the warm chip at 4.41 (I1). Its "Well and selection" row offers one swatch, its own ground, because dim text holds only 4.57:1 on Night's well and every shared well is lighter (section 4).

**Daylight.** Clean tiers (15.4, 7.1, 5.2) and the ink ring gives the orb its shape on the pale ground (`daylight-moods.png`). It is the pack that Increase Contrast hurts most: all three status inks sit at 4.61 to 4.63 on the well and drop to 3.65 on the lifted well, and all twelve secondary tones drop to 3.57 to 4.13 (I1). `daylight-ic.png` cannot show this, because the sheet prints ratios against the ground only. It also holds the app's only pure-white ink (D1). Its three status inks share one lightness (1.00:1), which matters for colour-blind viewers (section 4).

**Minimal Mono.** State by form works: solid, ring, small dot, all clear in `minimal-mono-moods.png`. Two defects. The asleep dot on the band is the faintest asleep mark of the eleven packs: 6 by 6pt, 28 pixels at 3:1 or more (M1). The card reads "No signature moments" while DESIGN.md names the morphing dot as its moment (M2). The Failed red is 3.93 on the lifted well (I1). Its neutral greys stay (section 4).

**Neo Mirai.** Its own faces, the sun disc and the rail make it the most designed of the old packs. In `all-cards.png` it is also the flattest card: one grey field, although its label leads with "Horizon" (N1). Gold against amber is the closest working and needs-you pair in the app (ΔE00 12.2, 12.1° of hue, 1.19:1; the other packs measure 21.0 to 54.8); no gold fixes it (section 4). Under Increase Contrast the Failed rose is 3.84 and the Auto-mode ink is 4.28 (I1).

**Lab.** Tiles carry mood by fill and outline, and sky is the safest alive colour for colour-blind viewers (deutan ΔE00 39.7 against fault, 44.0 against amber). Failed red is 4.55 on its own well, the thinnest margin of any status ink, and 3.91 on the lifted well (I1). No texture, by design (section 4).

**Fern.** The grain reads in `fern-ground.png` without touching text, and secondary and dim text are the strongest of the old dark packs (9.4, 6.6). Failed coral is 4.32 on the lifted well (I1). Sage against coral is weak for deutan viewers (ΔE00 6.1 at 1.18:1); a redder fault does not buy enough (section 4).

**Velvet.** With Linen, one of the two old packs whose status inks already hold under Increase Contrast (4.62 or more). Orchid against coral is the closest alive and fault pair of the dark packs (ΔE00 27.4), but it holds for colour-blind viewers (35.3 protan, 36.1 deutan) and stays (section 4). Only plan mode dips on the lifted well (4.33, I1).

**Linen.** Status inks hold on the lifted well (4.54 to 4.66), as designed. Ten of its twelve secondary tones do not (3.71 to 4.35), which nobody measured last round (I1). Needs-you brown against fault crimson is near-identical for deutan viewers (ΔE00 2.8), as in every light pack (section 4).

**All eight, found while checking D1.** No view draws the prompt bubble any more. Since `e1efef6` ("quiet prompt rule") `UserPromptBubbleView` draws the prompt as secondary text beside a 2pt `slateDeep` rule. An unfiltered search finds no reader of `promptBubbleFill` or `promptBubbleInk` outside the palette, the pack files and Customize. So the "Prompt bubble" row in Customize > Colours recolours nothing, in every pack (P1).

---

## 2. Improvements, ranked

| # | Id | Pack(s) | Category | Colour change | Verdict |
|---|---|---|---|---|---|
| 1 | I1 | all, 9 change | IC | Increase Contrast only, derived | recommend |
| 2 | P1 | all | defect | no | recommend |
| 3 | M1 | Minimal Mono (any Dot avatar) | creature | no | recommend |
| 4 | D1 | Daylight | defect | yes, 2 roles | recommend |
| 5 | M2 | Minimal Mono | signature / docs | no | recommend |
| 6 | X1 | docs | docs | no | recommend |
| 7 | N1 | Neo Mirai | backdrop | no palette role; a new 5% tint | owner call |

### I1. Increase Contrast holds every tuned ink on the lifted well

The parked E2 / S5 / U8, widened. `increasedContrast()` lifts the well to 1.4:1 but leaves the inks that were tuned to 4.5:1 on the old well.

**File** `lazynotch/lazynotch/Theme/ThemePalette.swift`

1. `let autoMode: Color` becomes `var autoMode: Color`.
2. In `increasedContrast()`, between `if promptBubbleFill == well { p.promptBubbleFill = p.well }` and `return p`, insert:

```swift
        // Status inks and secondary tones were tuned for the pack's own well; hold each on the lifted one.
        // A role that is the pack's secondary ink follows the promoted secondary ink.
        func held(_ tone: Color) -> Color { tone == inkSecondary ? p.inkSecondary : p.readable(tone) }
        p.aliveInk = held(aliveInk)
        p.needsYouInk = held(needsYouInk)
        p.fault = held(fault)
        p.autoMode = held(autoMode)
        p.planMode = held(planMode)
        p.acceptEdits = held(acceptEdits)
        p.bypassPermissions = held(bypassPermissions)
        p.gitBranch = held(gitBranch)
        p.pullRequest = held(pullRequest)
        p.green = held(green)
        p.bubbleLink = held(bubbleLink)
        p.chipWarm = held(chipWarm)
        p.chipBlue = held(chipBlue)
        p.chipScript = held(chipScript)
        p.chipGreen = held(chipGreen)
        p.chipCyan = held(chipCyan)
```

It must call `p.readable`, not `readable`: only `p` has the lifted well. It must come after `p.inkSecondary = promoted(...)`.

3. The function's doc comment gains: `Status inks and the secondary tones are then re-held at 4.5:1 on the lifted well; fills and band roles do not change.`
4. The doc comment on `onAliveInk` (`white on Daylight's darkened ink`) becomes `the bubble ink on a light pack's darkened ink` (for D1).

**What changes, under Increase Contrast only** (ratio on the lifted well; after-hexes computed). The status inks are below. Every secondary tone's before and after hex is in `math/ic-output.txt`, one line per pack.

| Pack | Before | After |
|---|---|---|
| Night | fault #FF4D4D 4.17; plan mode #48968C 3.92; warm chip #F2617A 4.41 | #FF5D5D 4.53; #5AA098 4.52; #F3647D 4.50 |
| Daylight | alive ink #5F690A 3.65; needs-you ink #8C5902 3.65; fault #C31E25 3.66; all 12 secondary tones 3.57 to 4.13 | #525A09 4.53; #784C02 4.53; #A71A20 4.57; 4.51 to 4.57 |
| Minimal Mono | fault #FF4D4D 3.93 | #FF6767 4.55 |
| Neo Mirai | fault #FF5C8A 3.84; Auto-mode ink #AA9E8A 4.28; plan mode #62A399 3.89; warm chip #F47689 4.19 | #FF789E 4.53; the promoted secondary ink (7:1 or more); #75AEA5 4.51; #F58193 4.53 |
| Lab | fault #EF5C58 3.91; plan mode #5EA096 4.27 | #F1716E 4.52; #64A49A 4.50 |
| Fern | fault #FF6B6B 4.32; plan mode #60A298 4.07; warm chip #F27489 4.37 | #FF7272 4.53; #6EAAA1 4.55; #F2798C 4.50 |
| Velvet | plan mode #60A19A 4.33 | #66A59E 4.56 |
| Linen | 10 secondary tones 3.71 to 4.35 | 4.50 to 4.56 |
| Sticker | 12 secondary tones 3.51 to 4.47 | 4.51 to 4.54 |
| Phosphor, Constellation | nothing under 4.5 | no tone moves |

In all eleven packs the Auto-mode ink now follows the promoted secondary ink, and so do plan, branch and pull-request labels where a pack sets them to its secondary ink (Minimal Mono, Lab, Phosphor). Today they stay at the base secondary ink while the text beside them is promoted.

Hue is kept in every case (`lightened` mixes toward white, `darkened` scales the channels). Largest status-ink step: ΔE00 5.6 (Daylight fault).

**Tests**

- New `lazynotch/Tests/ThemeIncreaseContrastTests.swift`:

```swift
import SwiftUI
import XCTest
@testable import lazynotch

/// Increase Contrast lifts the well, so every ink tuned for the pack's own well is held again on the lifted one.
@MainActor
final class ThemeIncreaseContrastTests: XCTestCase {
    private typealias P = ThemePalette

    private func tones(_ p: ThemePalette) -> [(String, Color)] {
        [("aliveInk", p.aliveInk), ("needsYouInk", p.needsYouInk), ("fault", p.fault), ("autoMode", p.autoMode),
         ("planMode", p.planMode), ("acceptEdits", p.acceptEdits), ("bypassPermissions", p.bypassPermissions),
         ("gitBranch", p.gitBranch), ("pullRequest", p.pullRequest), ("green", p.green), ("bubbleLink", p.bubbleLink),
         ("chipWarm", p.chipWarm), ("chipBlue", p.chipBlue), ("chipScript", p.chipScript),
         ("chipGreen", p.chipGreen), ("chipCyan", p.chipCyan)]
    }

    func testInksHoldOnTheLiftedWellAndKeepTheirHue() {
        for pack in ThemePack.allPacks {
            let base = pack.palette, ic = base.increasedContrast()
            for (name, c) in tones(ic) {
                XCTAssertGreaterThanOrEqual(P.contrastRatio(c, ic.well), 4.5, "\(pack.id) \(name) on the lifted well")
                XCTAssertGreaterThanOrEqual(P.contrastRatio(c, ic.ground), 4.5, "\(pack.id) \(name) on ground")
            }
            for (was, now) in zip(tones(base), tones(ic)).prefix(3) {
                if let d = P.hueDistance(was.1, now.1) { XCTAssertLessThan(d, 2, "\(pack.id) \(was.0) keeps its hue") }
            }
        }
    }

    func testFillsAndBandRolesAreUntouched() {
        for pack in ThemePack.allPacks {
            let base = pack.palette, ic = base.increasedContrast()
            XCTAssertEqual(ic.aliveFill, base.aliveFill, pack.id)
            XCTAssertEqual(ic.needsYouFill, base.needsYouFill, pack.id)
            XCTAssertEqual(ic.bandAlive, base.bandAlive, pack.id)
            XCTAssertEqual(ic.bandNeedsYou, base.bandNeedsYou, pack.id)
            XCTAssertEqual(ic.bandFault, base.bandFault, pack.id)
        }
    }

    /// These five already held; the fix must not move them.
    func testPacksThatAlreadyHeldKeepTheirStatusInks() throws {
        for id in ["velvet", "linen", "phosphor", "constellation", "sticker"] {
            let base = try XCTUnwrap(ThemePack.pack(id: id)).palette, ic = base.increasedContrast()
            XCTAssertEqual(ic.aliveInk, base.aliveInk, id)
            XCTAssertEqual(ic.needsYouInk, base.needsYouInk, id)
            XCTAssertEqual(ic.fault, base.fault, id)
        }
    }
}
```

- `lazynotch/Tests/ThemeContractTests.swift`, `assertContract`: delete the `bandOnly` parameter, its doc comment line, the `// ponytail:` comment and the `if !bandOnly` guard, so `aliveInk on well` is asserted always. The call site drops `, bandOnly: increase`. This now covers every pack, accent and preset under Increase Contrast.

**Render difference.** `night-ic.png`, `daylight-ic.png`, `minimal-mono-ic.png`, `neo-mirai-ic.png`, `lab-ic.png`, `fern-ic.png`: the Failed line, the 95% figure, and in Daylight also the card outline, check, 42%, chip and the `al` and `ne` swatches. The other five `-ic.png` sheets draw none of the changed roles and stay identical.

**Risk.** Low. No pack palette moves, so no digest changes and nothing changes with Increase Contrast off. Under it, the Failed red is a step pinker in five dark packs and Daylight's three status inks a step deeper. A user's own colour picks are held the same way, which is the intent.

### P1. Customize stops offering a "Prompt bubble" colour that nothing draws

Evidence is in section 1. The row is listed by `ForEach(ThemeColourRole.editable, ...)` in `ThemeColoursSection.swift`; picking a swatch changes only the swatch.

**File** `lazynotch/lazynotch/Theme/ThemeColours.swift`: replace

```swift
    static let editable: [ThemeColourRole] = allCases.filter { $0 != .needsYou }
```

with

```swift
    /// Prompt bubble has no row either: the prompt is secondary text beside a rule, and no view reads the bubble roles.
    // ponytail: promptBubbleFill and promptBubbleInk stay in the palette; delete them when every digest next moves.
    static let editable: [ThemeColourRole] = allCases.filter { $0 != .needsYou && $0 != .promptBubble }
```

and keep the existing doc comment line above it. In `ThemePalette.swift`, the comment `/// The user prompt bubble. Packs default to ...` gains `Not drawn since the quiet prompt rule; kept for stored picks and the digests.`

**Tests.** `lazynotch/Tests/ThemeCustomizeTests.swift`: add `func testPromptBubbleHasNoRowWhileNothingDrawsIt() { XCTAssertFalse(ThemeColourRole.editable.contains(.promptBubble)) }`. The three loops over `editable` (two in `ThemeContractTests`, one in `ThemeCustomizeTests`) run one role fewer and still pass. `promptBubble.presets(in:)` keeps working, so line 210 of `ThemeCustomizeTests` still passes.

**Colour change:** none. **Render difference:** none in the previews; the Colours list is one row shorter in every pack. **Risk.** Low. A stored bubble pick still counts as "Customized" until Reset; it never showed. Removing the two palette roles outright would move all eleven digests for no visible gain, so it waits.

### M1. The asleep dot keeps a 1pt ring

Sampled from `minimal-mono-moods.png` (`math/asleep.swift`): on the band the asleep dot is 6 by 6pt, 122 lit pixels at a mean 2.06:1, and only 28 of them (23%) reach 3:1. That is the fewest of the eleven packs (Constellation 46, Phosphor 80, Neo Mirai 81, Night 156). Cause: the fill is `bandSlateDeep` at 55% opacity (1.27:1), so the ring is the shape, and the ring is stroked at 1pt and then scaled by 0.6 with the dot.

**File** `lazynotch/lazynotch/Views/GlowPetView.swift`, in `face(...)`: inside `if let ring = ringColor ?? asleepRing, !hollow {`, replace `bodyShape.stroke(ring, lineWidth: 1)` with:

```swift
                    // The dot is scaled after this overlay, so its ring is drawn wider to land at 1pt (asleep it was 0.6pt).
                    bodyShape.stroke(ring, lineWidth: style == .dot ? 1 / discScale : 1)
```

Leave the badge's `Circle().stroke(ringColor, lineWidth: 1)` in `pet(...)` alone. Pack creatures do not pass through `face`, so Phosphor, Constellation and Sticker do not change.

**Colour change:** none. **Render difference.** `minimal-mono-moods.png`: the asleep dot's ring, both rows. `minimal-mono-ic-moods.png`: the same, and the ink ring on the needs-you dot in the ground row goes from 1.15pt to 1pt. **Tests.** None pin the width. **Risk.** Low. The Dot avatar picked in Customize on another pack gets the same ring, which is intended. Check on a device at 1x.

### D1. Daylight: no pure-white ink

`onBubble` and `promptBubbleInk` are #FFFFFF, one of the two frozen exemptions to "no pure white or neutral-grey text". `promptBubbleInk` is not drawn (P1). `onBubble` reaches the screen in one place: `onAliveInk`, the knob of a switched-on settings toggle (`SettingsRowViews.swift`, `.fill(isOn ? ...palette.onAliveInk : ...)`).

**File** `lazynotch/lazynotch/Theme/Packs/ThemePack+Daylight.swift`: `onBubble: Color(red: 1, green: 1, blue: 1),` becomes `onBubble: ground,` and `promptBubbleInk: Color(red: 1, green: 1, blue: 1),` becomes `promptBubbleInk: ground,`.

| Role | Before | After | Measured |
|---|---|---|---|
| `onBubble` (toggle knob on the alive-ink track) | #FFFFFF | #EEF2F9, the pack's own ground | saturation 0 to 0.044 (the test floor is 0.03); on #5F690A 5.96 to 5.31, and 5.33 to 5.39 with the other four accents (a shape needs 3.0); ΔE00 4.4 from white |
| `promptBubbleInk` (not drawn) | #FFFFFF | #EEF2F9 | on #0062CC 5.80 to 5.17; kept equal to `onBubble`, which `ThemeTests` asserts |

Why the ground and not Night's Moon ink, which the light seed uses: Moon gives 4.88 on the track, the ground gives 5.31, and it mirrors the dark packs, where the mark on an accent is the ground colour.

**Tests.** `ThemeLegacyPacksTests`: the `daylight` digest changes; copy the new value from the failing assertion, and no other digest may change. `ThemeContractTests`: `neutralInkPackIds` becomes `["minimal-mono"]` (the lead makes this one-line edit at merge, see section 3). `testPromptBubbleDefaultsToDarkenedBlueAndMonoLabGoNeutral` still passes.

**Render difference.** `daylight.png` and `daylight-ic.png`: the word "bubble" on the sheet turns from white to a faint blue-white. In the app: Daylight's toggle knobs. **Risk.** Low.

### M2. Minimal Mono's card names its moment

DESIGN.md's Signature Moments section gives Minimal Mono the morphing dot ("a ring fills inward to solid, swells with the badge on needs-you, hollows out on finish"), and its first paragraph says each gallery card names its pack's moments. The card says "No signature moments". Lab's two moments are named on its card and are gated by avatar style in the same way.

- `lazynotch/lazynotch/Theme/Packs/ThemePack+MinimalMono.swift`: `String(localized: "No signature moments")` becomes `String(localized: "Morphing dot")`.
- `lazynotch/lazynotch/Localizable.xcstrings`: add the key `Morphing dot` with ja `変形するドット`, ko `변하는 점`, vi `Chấm biến hình`, zh-Hans `变形圆点`, zh-Hant `變形圓點`. Remove the key `No signature moments`; nothing else uses it.
- `lazynotch/Tests/ThemeLegacyPacksTests.swift`: the `minimal-mono` row's `moments:` becomes `"Morphing dot"`. The digest does not include the label and stays.

**Colour change:** none. **Render difference.** `minimal-mono.png`, `minimal-mono-ic.png`, `all-cards.png`: the card's last line. **Risk.** Low; it is card copy, so the lead may want the owner to see it.

### X1. Docs

- `lazynotch/lazynotch/Theme/Packs/README.md`: `- The gallery card does not draw the backdrop; the preview harness writes `<id>-ground.png`.` is false since `d3ff6b7`. Replace with `- The gallery card draws the backdrop under its text, paused until the card is selected or hovered; the preview harness also writes `<id>-ground.png`.`
- `DESIGN.md`, Theme contract: after `- Reduce Motion and Increase Contrast are honoured.` add a bullet: `- Increase Contrast lifts the well, then holds the status inks, the mode, git, link and chip tones and the Auto-mode ink at 4.5:1 on the lifted well again. Fills and band colours do not change.` (I1)
- `DESIGN.md`, `### Constellation`: delete `The prompt bubble is a well, so the void keeps one accent.` Nothing draws a bubble. (P1)
- `DESIGN.md`, `- **Dot** (Minimal Mono):` after `small and dim asleep` add ` with a 1pt ring`. (M1)
- `DESIGN.md`, `### Daylight`: append `The knob of a switched-on toggle is the ground colour #eef2f9, so no ink is pure white.` (D1)

### N1. Owner call: Neo Mirai draws the horizon its card already names

Neo Mirai's label is "Horizon · sunrise · agenda rail", but the horizon exists only inside a working sun disc, and mascots replace that in the panel by default. Its card is the flattest in `all-cards.png`. This adds the pack's own sun, half risen at the foot of the panel and cut by three bands, as a static backdrop. It is taste, not a defect, and a new image in an old pack, so it is the owner's call. Mockups: `math/neo-horizon-mock-panel.png` and `math/neo-horizon-mock-card.png` (CoreGraphics with the same geometry and colour, not the real host). **My view:** do it.

**File** `lazynotch/lazynotch/Theme/Packs/ThemePack+NeoMirai.swift`

1. After `moments: [.feedRail]` add `,` and a new line `backdrop: .neoHorizon`.
2. After the closing brace of `extension ThemePack`, add:

```swift
private extension ThemeEffect {
    /// The pack's sun, half risen at the foot of the panel and cut by three bands that widen as they sink.
    /// Static, so `ctx.animates` is not read.
    static let neoHorizon = ThemeEffect(id: "neo-horizon") { ctx in
        let p = ctx.theme.palette
        // 0.05 keeps dim text at 4.83:1 over the sun with the pack's gold and 4.64:1 with the Lime accent; 0.06 leaves Lime 4.51.
        let sun = ThemePalette.mix(p.ground, p.aliveFill, 0.05)
        Canvas { context, size in
            let r = min(size.width * 0.30, size.height * 0.34)
            let top = size.height - r
            // Each cut's top edge and height as shares of the radius, measured down from the crown.
            let cuts: [(CGFloat, CGFloat)] = [(0.50, 0.035), (0.64, 0.055), (0.80, 0.08)]
            var lit = Path()
            var y: CGFloat = 0
            for (cut, height) in cuts {
                lit.addRect(CGRect(x: 0, y: top + y * r, width: size.width, height: (cut - y) * r))
                y = cut + height
            }
            lit.addRect(CGRect(x: 0, y: top + y * r, width: size.width, height: (1 - y) * r))
            context.clip(to: lit)
            context.fill(Path(ellipseIn: CGRect(x: size.width / 2 - r, y: top, width: r * 2, height: r * 2)), with: .color(sun))
        }
    }
}
```

**Colour.** No palette role changes and the digest stays. The sun is #262622 (computed), 1.09:1 over the ground (Phosphor's raster is 1.14). Worst ink over it, by Accent, always dim text: gold 4.83, glacier 4.80, lilac 4.77, orchid 4.77, mint 4.68, Lime 4.64. A selected well stays visible across it (1.06:1 in lightness, and teal against olive in hue).

**Tests.** New `lazynotch/Tests/ThemePackNeoMiraiTests.swift` with one `@MainActor` test: `XCTAssertEqual(ThemePack.neoMirai.backdrop?.id, "neo-horizon")` and `XCTAssertNil(ResolvedTheme.resolve(pack: .neoMirai, overrides: ThemeOverrides(), increaseContrast: true).backdrop)`. `testBackdropsLeaveTheBandAloneAndTheInksReadable` picks the pack up by itself. The label string does not change.

**Docs.** `DESIGN.md`, Signature Moments, the `- **Neo Mirai:**` line: append `; horizon ground (the pack's sun, half risen at the foot of the panel in 5% of the alive colour and cut by three bands; static, off under Increase Contrast).` And `### Neo Mirai`: append `The half sun at the foot of its panel is backdrop under content, as Fern's grain is.`

**Render difference.** `neo-mirai-ground.png` (the half sun, about 56pt high at that size), `neo-mirai.png` and `all-cards.png` (a small sun behind the card's last line). Off under Increase Contrast.

**Risk.** Medium, and only of taste. It is static, costs one `Canvas` draw, and cannot reach the band.

---

## 3. Builder split

Baseline for every comparison: `docs/research/2026-12-18-themes-2/previews/lead2-b` (rendered at `d9dc42d`). After the work: `./scripts/theme-previews.sh <label> <absolute-dir>`, then `swift docs/research/2026-12-18-themes-2/pxdiff.swift <lead2-b> <absolute-dir>`. It prints one `DIFF` line per changed file and exits 1 when any differ; acceptance is that the `DIFF` lines are exactly the list given.

Digests: never compute one by hand. Run `ThemeLegacyPacksTests`, copy the value from the failing assertion, and check that only the named pack failed.

### Unit A: system (I1, P1, M1). Sonnet.

| | |
|---|---|
| Files | `lazynotch/lazynotch/Theme/ThemePalette.swift`, `lazynotch/lazynotch/Theme/ThemeColours.swift`, `lazynotch/lazynotch/Views/GlowPetView.swift`, new `lazynotch/Tests/ThemeIncreaseContrastTests.swift`, `lazynotch/Tests/ThemeContractTests.swift` (`assertContract` and its call site only), `lazynotch/Tests/ThemeCustomizeTests.swift` (one new test). Do not commit `Localizable.xcstrings` if the build rewrites it; Unit B owns it. |
| Tests to run | `ThemeIncreaseContrastTests`, `ThemeContractTests`, `ThemeCustomizeTests`, `ThemeTests`, `ThemePackLinenTests`, `ThemeLegacyPacksTests` (no digest may change), `GlowPetMotionTests`, `ThemeCreatureTests` |
| Renders that change | `night-ic.png`, `daylight-ic.png`, `minimal-mono-ic.png`, `neo-mirai-ic.png`, `lab-ic.png`, `fern-ic.png`, `minimal-mono-moods.png`, `minimal-mono-ic-moods.png` |
| Must stay identical | every other file: all eleven `<id>.png`, `-ground.png`, `-notch.png`, `all-cards.png`; every `-moods.png` and `-ic-moods.png` but Minimal Mono's; `-ic.png` for Velvet, Linen, Phosphor, Constellation, Sticker |

### Unit B: pack files (D1, M2). Sonnet.

| | |
|---|---|
| Files | `ThemePack+Daylight.swift`, `ThemePack+MinimalMono.swift` (both in `lazynotch/lazynotch/Theme/Packs/`), `lazynotch/lazynotch/Localizable.xcstrings` (one key in, one out), `lazynotch/Tests/ThemeLegacyPacksTests.swift` (Daylight digest, Minimal Mono `moments:`) |
| Tests to run | `ThemeLegacyPacksTests`, `ThemeContractTests`, `ThemeTests`, `ThemePackRegistryTests`, `LocalizationCoverageTests`, `ThemePaletteSeedsTests` |
| Known red on this branch alone | `ThemeContractTests.testNeutralInkPacksStillBreakTheRule` fails for `daylight`. Unit B does not edit `ThemeContractTests.swift`: Unit A owns that file. The lead changes `neutralInkPackIds` to `["minimal-mono"]` in the merge commit. |
| Renders that change | `daylight.png`, `daylight-ic.png`, `minimal-mono.png`, `minimal-mono-ic.png`, `all-cards.png` |
| Must stay identical | every other file: all of Night, Neo Mirai, Lab, Fern, Velvet, Linen, Phosphor, Constellation, Sticker; every `-ground.png`, `-notch.png`, `-moods.png`, `-ic-moods.png` |
| Digests | only `daylight` changes |

### Unit C: docs (X1). Haiku, after A and B merge.

Files: `lazynotch/lazynotch/Theme/Packs/README.md`, `DESIGN.md`. No test and no render changes. `PRODUCT.md` needs nothing.

### Unit N, only on a yes to N1. Sonnet, after C.

Files: `lazynotch/lazynotch/Theme/Packs/ThemePack+NeoMirai.swift`, new `lazynotch/Tests/ThemePackNeoMiraiTests.swift`, `DESIGN.md` (two lines). Tests: `ThemePackNeoMiraiTests`, `ThemeContractTests` (the backdrop test), `ThemeLegacyPacksTests` (no digest may change), `ThemePackRegistryTests`, `NeoRailTests`. Renders that change: `neo-mirai.png`, `neo-mirai-ground.png`, `all-cards.png`. Everything else identical. If the backdrop test reports dim text under 4.5 over the sun, lower 0.05 to 0.04 and say so; do not touch an ink.

**After A, B and C:** the `DIFF` list is the union of A and B, eleven files (`daylight-ic.png` and `minimal-mono-ic.png` counted once). Render twice and run `pxdiff` between the two runs: 0 files may differ.

**For the owner's eyes on a device:** the asleep Minimal Mono dot on the real notch; Daylight with Increase Contrast on and a Failed row selected; Daylight's toggle knobs; Customize > Colours without the Prompt bubble row. With N1: the Neo Mirai panel with a selected row over the sun.

---

## 4. Left alone, and why

| Item | Measured | Why it stays |
|---|---|---|
| Velvet: a redder fault (parked last round) | Orchid against #FF6B6B is ΔE00 27.4 (35.3 protan, 36.1 deutan, 1.63:1). #FF5A5A gives 30.2 and Night's #FF4D4D gives 32.4. | I1 removes the Increase Contrast reason it was parked, but the gain is 3 to 5 ΔE on a pair that is already clear, most of all for colour-blind viewers. #FF4D4D is also the one "Red" on Velvet's Failed row, so taking it empties that row, and #FF5A5A sits ΔE00 2.5 from it, so the row would offer a copy of the default. It would also move Linen's `bandFault` literal, two digests, three tests and DESIGN.md. |
| Neo Mirai: gold against amber | ΔE00 12.2, 12.1° of hue, 1.19:1; deutan 4.9, protan 4.1. | Ten golds between 46° and 53° were measured; the best reaches ΔE 17.9 and is no longer gold. Fixing it means leaving the brand swatch, which is a redesign. Needs-you still differs by the badge, the 1.15x size, the sunrise and the amber name. Owner-kept, and it should stay on the exempt list. |
| Night: the one-swatch "Well and selection" row | Dim text holds 4.57:1 on Night's own well. Graphite gives 4.34, Moss 4.08, Slate 3.89. | A wider row needs either a lift to Night's dim text across the whole flagship pack, or new wells at Night's own lightness, which sit ΔE00 2 to 11 from the default and read as copies of it. Neither is worth a swatch. |
| Minimal Mono: neutral greys (the last exemption) | A tint that passes the 0.03 saturation floor moves each ink by ΔE00 2.4 to 3.0 (#EDF1F5, #A5A9AE, #84888D), and dim text on the well from 4.55 to 4.52. | Neutral is the pack's identity. A tint that small is invisible and would only game the test. |
| Light packs: status inks for colour-blind viewers | Daylight's three inks share one lightness (1.00:1). Deutan ΔE00: alive against fault 4.5, needs-you against fault 3.1, alive against needs-you 2.6. Linen and Sticker have the same needs-you against fault gap (2.8, 2.2). | No in-family colour fixes it. Shifting the alive ink from 66° to 120° leaves deutan at 4.6 to 6.5. A lightness stagger deep enough to matter (fault at 8.3:1) reaches 7.6 to 10.0 and turns the red maroon for everyone else. Each of these inks always sits beside a word or a number. A real fix is a shape cue on the usage meter, which is outside theme work. |
| Fern: a redder fault | Sage against coral is deutan ΔE00 6.1 at 1.18:1. #FF4D4D reaches 10.5. | It costs the fault its margin on the well (5.40 to 4.58) for a gain that still leaves the pair close. |
| A prompt bubble colour per pack (Velvet and Linen were candidates for a well) | Nothing draws it (P1). | Void. The six packs that still name the blue bubble change nothing on screen. |
| Backdrops for Night, Daylight, Minimal Mono, Lab, Velvet | | Night already has its gradient and the leak. Velvet's flat field is one of the things that separates it from Night. Minimal Mono is defined by having none. Lab is "matte carbon", and a grid would be invented identity now that Phosphor owns raster lines. Daylight has no texture in its concept. Neo Mirai is the only old pack whose own label names an image it does not draw. |
| Pack creatures for the old packs | Five packs share the round face (`all-cards.png`). | A pack creature must name `avatar: .dot`, which drops the moments tied to the avatar style: Relit, leaf light, lift and shadow. That trades named signatures for a new shape, which is redesign. |
| Hue exemptions: lime (23.5° from Devin yellow), Lab sky (17.8° from Antigravity teal) | unchanged | Owner-kept, and nothing measured this round argues against them. Provider tones, amber and the band were not touched by any proposal. |
| Moving the old packs onto the palette seeds | | A refactor with no visible result; `ThemePaletteSeedsTests` already proves the seeds rebuild four of them. |
| Printing well ratios on the preview sheet | | It would change all 22 sheets and muddy every pixel comparison. `ThemeIncreaseContrastTests` now guards what the sheet could not show. |
