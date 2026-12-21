# Themes 2 review: plug-and-play system and three new packs

Reviewer: `reviewer`, swarm themes2-d696, 2026-12-18.
Reviewed: `theme/integration2` at 4635d27 (`git diff a1da0b3..HEAD`, 48 files), worktree `../lazynotch-theme-int2`.

## Verdict

**Ship after fixes.** 0 blockers, 6 should, 3 nits.

- The plug-and-play claim holds. Each of the three theme commits touched only its pack file, one registry line, its strings, its own test and DESIGN.md.
- The eight legacy packs are untouched. I re-ran `pxdiff` on `plug-baseline` against `int2-b`: all 32 legacy files match at tolerance 0 (only `all-cards.png` differs, by size). The baseline grounds were rendered with the old `FernPaperGrainView`, so the grain move is covered.
- Phosphor delivers the overdrive ask. Constellation is a finished world but the quiet one. Sticker's world works in the panel and is weak on the closed notch, where its flower reads as a round blob: fix 1.
- The binding rules hold: band #000000, amber only for needs-you, fault red, alive hues clear of the provider hues, no white or neutral-grey text. No DESIGN.md Don't is broken. Three bent shape rules are held by tests, but two of them are not written down in DESIGN.md: fix 6.

I did not re-run the full suite; the 2452/0/1 count is the lead's.

## Evidence, and what it cannot show

| Source | What it is | Used for |
|---|---|---|
| `previews/int2-b/` | the real host, offscreen | cards, ink sheets, Increase Contrast sheets, grounds |
| `previews/int2-a` against `int2-b` | two runs | determinism: 0 of 45 files differ (re-run by me) |
| `/tmp/themes2-director/out/sheet-*.png`, `panel-*.png` | the director's stub host | all four moods at 12 to 34pt, a panel mock |
| `/tmp/themes2-review/out/` | my copy of that stub harness | the flower variants in fix 1, mood strips at 15pt |

The stub-host renders are valid for the drawing code: I diffed the three pack files' creature and backdrop code against the director's `Reference.swift`, and they match line for line, bar the Sticker label string.

Gaps in the real-host evidence:

- **Every `<id>-notch.png` is a 320 by 8pt sliver**, in the baseline too. `NotchPanelManager.shared.notchSize.height` is 0 in the test host, so `ClosedNotchPreview` has no height. The notch rows of themes-spec §4.8, §5.8 and §6.8 cannot be judged from these files. Fix 5.
- No real-host render shows a creature asleep, at 15pt, or in the panel (Sticker's ink outline and hard shadow, Constellation's thicker Increase Contrast line). The 14pt card band is the only real-host creature evidence, and it has three moods.
- Motion, glow reveal, wake glow and the two animated backdrops cannot be judged offscreen. See "Check on a device".

## A. Design

### Phosphor: delivers

- A distinct world on the card and in the panel: green on green-black, mono type, a sprite with a strong glow. Beside Lab it does not read as Lab recoloured: different creature, corners, glow, ground and ink.
- Sprite at 14 and 15pt: working, needs-you and idle are clear. Needs-you reads as one raised arm with the badge held in the other, as the spec intends.
- Asleep is an underscore: 10 by 2pt at ear size, #37694D on black, 3.29:1. It reads as a cursor. Owner decision 5.
- Raster backdrop: a texture, not stripes. The band is clean.
- The Increase Contrast sheet is correct: lighter well, lighter secondary and dim text.
- The tube is not quite one hue: accept-edits (#B298FA), bypass (#F7808D), the link tone and the five tool chips keep Night's tones. The spec accepts this. No fix.

### Constellation: coherent, but the quiet one

- The triangle is the best creature of the three for mood by shape: core dot, solid, empty, small. All four read at 15pt.
- On the gallery it is a near-black card with thin triangles and a sans face. Beside Minimal Mono (also near-black, sans, square corners) the difference is the creature, a lavender tint and Avenir Next. The world is in the indigo wells and the drift field, and the card shows neither.
- The backdrop is at its ceiling. At level 0.16 the worst ink over a star is 5.78:1 with the pack's violet and 4.97:1 with the Lime accent. At 0.18 Lime gives 4.65; at 0.20 it gives 4.34. The field cannot get louder without breaking 4.5:1 under Customize. Owner decision 7.
- Needs-you is a solid amber triangle with an "!" badge beside it: the warning-sign idiom. Owner decision 4.
- Alive violet and fault coral have near-equal luminance (1.11:1). They are told apart by hue and by the word beside them, as in Velvet. Acceptable.

### Sticker: the panel works, the notch does not yet

- In the panel the flower has its ink outline and hard shadow, the wells are label white on sky, and the dots are clean. That reads as a sticker sheet.
- On the band the outline is nil by the slot's contract, and the shadow is the body colour at 45%. What is left at 14pt is a flat disc with two eyes and a scallop of 13% of its radius, under 1pt. It reads as a sixth round face with two eyes, after Night, Daylight, Fern, Velvet and Linen. Fix 1 deepens the scallop to 22%; rendered at true size it reads as a flower.
- Asleep is a bare dot: slate on the band, pale with a ring in the panel. On the band it cannot be told from any other dot. Owner decision 3.
- **Pink against orchid (17.2°).** On the band the fills are clearly different colours: #FF3DAE is a saturated hot pink, and Velvet and Linen's #F5B0EC is a pastel. The spec's claim holds there. In the panel it does not: alive text, the selected card outline, the check and the chip all use #8C107B, which is Linen's #8F2480 to the eye. Owner decision 2.
- On the gallery the card is a pale blue card with dark ink, close to Daylight's. The rounded face and the creature separate them; the dots are not drawn on cards.
- The sky ground (#D3E8FF, saturation 0.17) does not read as a Codex surface: it is a page tint, not an accent.
- Increase Contrast turns the well grey-lilac and darker than the page, as the spec says. Status inks hold 4.77 to 4.83 on it. Correct, if drab.

### Across the three

- Distinct from each other: pixel grid and mono, line geometry and a geometric sans, fat rounded shapes. No two share a creature grammar or a type design.
- **Mascots are on by default, and a mascot replaces the pack creature in the panel flock.** So in the default set-up all three creatures are seen on the closed-notch ear and the gallery card, and not in the panel. The ear is where a creature has to work. That is why fix 1 matters, and why the slivers in `<id>-notch.png` are a real gap.
- Type: all three use faces macOS ships. None of the three moments labels truncates at 168pt.
- All seven new strings are in the catalog, translated in ja, zh-Hans, zh-Hant, ko and vi. Only those seven keys were added.

### DESIGN.md rules, checked one by one

| Rule | Phosphor | Constellation | Sticker |
|---|---|---|---|
| Amber only for needs-you (Don't) | kept | kept | kept; #6E4400 is the needs-you text ink |
| Glow is an offset soft shadow, never a ring or outline (Don't, Offset Glow Rule) | kept | kept: the line is the body, the glow is the host's shadow | kept: glow is off, the ink line is a body outline as in Daylight and Linen |
| No pure white or neutral-grey text (Don't) | kept, tested | kept, tested (lowest saturation 0.07) | kept, tested |
| No borders, cards or wells to separate content (Don't) | kept | kept | kept |
| "Everything is soft", no hard corners (line 222) | bent: square cells. Recorded in its subsection. Held by `ThemeCreatureTests` | bent: points and a stroke-only body. **Not recorded.** Held by `ThemeCreatureTests` | kept |
| "The single 1pt flock baseline is the only rule line" (line 222) | bent: raster lines under content. **Not recorded as an exception.** Held by the backdrop test and the Increase Contrast drop | bent: hairlines under content. **Not recorded as an exception.** Same guards | kept |
| "The only lift is light" (line 209) | kept | kept | bent: hard offset shadow. Recorded. Held by `ThemeCreatureTests` and the lane guard |
| Serif for headlines (Do) | follows the pack, as Lab. Recorded | same. Recorded | same. Recorded |
| Frame Budget Rule (12fps cap, paused when hidden) | 12fps, paused | 8fps, paused | no timeline |

Fix 6 writes down the three missing records.

## B. Plug-and-play

- **One file plus one line: yes.** The project uses synchronised folders, so a new pack file needs no Xcode project edit.
- **No id switches left.** I searched app code outside `Theme/Packs/` for quoted pack ids, `ThemePack.<name>` and `packId ==`. What remains is `ThemePack.night` as the fallback pack and as the seeds' source of provider tones.
- **No order or count pins left.** The only pin is `allPacks.first == night`, which is intended. Tests name the legacy packs by id (digests, exempt lists), so a twelfth pack touches none of them.
- **The README is out of date by one commit.** It was written before the creature slot (S1) and never mentions it. A newcomer following it cannot build a pack like the three that just shipped. Fix 2.
- **`avatar: .dot` is a convention with no guard.** `GlowPet` still branches on the avatar style around a pack creature: `.monogram` would flash the built-in tile during the split-flap, and `.sunDisc` would mask the creature at the flock baseline. Only the three per-pack tests pin `.dot`. Fix 3.
- **API size: lean.** Four optional fields on `ThemePack`, two seeds, two closure slots. `ThemeCreatureContext.surface` and `.label` are read by none of the three creatures; they are in the slot as plug-spec §2.3 designed it, and cost nothing. Leave them.
- Two doc touch points are not in the README's table: the Provider Hue Rule sentence in DESIGN.md and the pack list in PRODUCT.md. PRODUCT.md was missed this round (fix 4).

## C. Code

- **Closed notch cost: fine.** `PanelGround` is mounted only while the panel is expanded, so no backdrop runs in the closed notch. Creatures ride the host's existing timeline: 12fps working and 4fps idle with glow on, paused asleep, as Night. Each tick is one `Canvas` of at most 33 rects, 3 points or 7 discs.
- **Paused and Reduce Motion: correct.** Both animated backdrops pass `paused: !ctx.animates` and use `t = 0` when still. `animates` comes from `Motion.holds`, and the environment value set at `NotchContentView.swift:569` reaches the background that hosts `PanelGround`.
- **Sticker halftone with a zero-width canvas:** the divide gives infinity, the radius clamps to 0, the loops end. No crash.
- **Creature animation is tied to Glow.** With Glow off in Customize, `GlowPet.animates` is false for a working pack creature, so the sprite stops stepping and the triangle's core stops breathing. The context's doc comment says so. Owner decision 6.
- **The panel timelines are cheap but constant.** Constellation redraws a full-panel `Canvas` at 8fps, and Phosphor moves a 3% gradient at 12fps, for as long as the panel is open. Acceptable.
- No main-thread work of note. No hard-coded colours in the three packs' drawing code: everything derives from `ctx` or the palette.

## Fixes

Paths are relative to `../lazynotch-theme-int2`. Line numbers are for 4635d27: once a file has been edited they shift, so match on the quoted text. No fix changes a colour, and none changes a legacy pack's pixels.

### 1. should: Sticker's flower reads as a round blob at notch size

`lazynotch/lazynotch/Theme/Packs/ThemePack+Sticker.swift`

- Line 65, replace `let petal = (outer - edge) / 2` with:
  ```swift
                      // Petals 0.4 of the body radius, set 0.6 out: scallops a fifth of the radius, so it reads as a flower at 14pt.
                      let span = outer - edge
                      let petal = span * 0.4
  ```
- Line 69, replace `disc(CGPoint(x: c.x + petal * cos(a), y: c.y + petal * sin(a)), petal + grow)` with `disc(CGPoint(x: c.x + span * 0.6 * cos(a), y: c.y + span * 0.6 * sin(a)), petal + grow)`.

Do not go below 0.4: at 0.36 pinholes open between the petals (rendered). The overall size, eyes, shadow, outline and the asleep dot do not move. Before and after: `/tmp/themes2-review/out/sticker-cur.png` and `sticker-p40a.png` (8x), and the `-2x` files (true size). `p40a` also shows owner decision 3.
Colour change: none. Renders that change: `sticker.png`, `sticker-ic.png`, `sticker-notch.png`, and the Sticker card in `all-cards.png`.

### 2. should: the README does not document the creature slot

`lazynotch/lazynotch/Theme/Packs/README.md`

- Line 7, append to the note: `No Xcode project edit: the folders are synchronised.`
- Line 10, after `the `accentLabel` key if the colour name is new` add `, and the creature's `label` key if the pack has one`.
- Line 13, replace the touch point text with: `` `DESIGN.md`: a pack subsection, a Signature Moments line and the pack's hue in the Provider Hue Rule sentence. `PRODUCT.md`: the pack list in the Theming bullet ``.
- Line 24, rename the row `Creature, shape, motion, glow` to `Avatar style, shape, motion, glow`.
- After line 27, add the row: `` | Its own creature | `creature`: a `ThemeCreature`, hosted by `GlowPet`. Name `avatar: .dot` with it | ``.
- After line 35, add this section:
  ```markdown
  ## Creature limits

  - Declare it beside the pack, as `ThemePack+Phosphor.swift` does: `private extension ThemeCreature { static let exampleBlob = ThemeCreature(id: "example-blob", label: String(localized: "Blob")) { ctx in ... } }`, then pass `avatar: .dot` and `creature: .exampleBlob`. `.dot` is required (tested): every other style brings a beat, a drift or live eyes of its own.
  - Draw inside `ctx.size` by `ctx.size`, at any size from 6 to 34pt times the panel scale. The host clips to that frame and adds the needs-you badge (a disc 0.52 of the size, centred on the top right corner), the bob and the glow.
  - Colours arrive resolved. `ctx.color` is the mood's colour, `ctx.ink` is for marks on the body, and `ctx.outline` is the avatar ring: nil on the band and in dark packs, set in light packs and under Increase Contrast. Never choose amber, fault or a band role in the creature.
  - Working, idle and asleep differ by shape in one colour (tested).
  - The host draws no asleep ring for a pack creature. Give `slateDeep` and `bandSlateDeep` 3:1 on the ground and on black, or draw `ctx.outline`.
  - `ctx.phase` is seconds, and 0 whenever the host holds still: Reduce Motion, Still, a paused view, asleep, or Glow off unless it needs you. A creature that moves while working stops when the user turns Glow off.
  - The user's Avatar pick or a mascot replaces the creature. `label` shows in Customize as "Default (<label>)".
  ```
- Line 63 in the template: `String(localized: "Phosphor")` becomes `String(localized: "Green")`, since Phosphor is now a pack name.
- Line 92: `then optional `twinId`, `moments`, `backdrop`.` becomes `then optional `twinId`, `moments`, `backdrop`, `creature`.`

Colour change: none.

### 3. should: nothing makes a creature pack name `avatar: .dot`

`lazynotch/Tests/ThemeCreatureTests.swift`, inside the class, after `testTheUsersAvatarPickWinsOverThePackCreature` (before the closing brace at line 92):

```swift

    /// Every other style brings a beat, a drift or live eyes that GlowPet would draw around the creature.
    func testCreaturePacksNameTheDotAvatar() {
        for pack in ThemePack.allPacks where pack.creature != nil { XCTAssertEqual(pack.avatar, .dot, pack.id) }
    }
```

Colour change: none.

### 4. should: PRODUCT.md still lists eight packs

`PRODUCT.md:35`: `eight packs (Night, Daylight, Minimal Mono, Neo Mirai, Lab, Fern, Velvet, Linen)` becomes `eleven packs (Night, Daylight, Minimal Mono, Neo Mirai, Lab, Fern, Velvet, Linen, Phosphor, Constellation, Sticker)`.
Colour change: none.

### 5. should: the preview harness cannot show a creature at ear size, asleep or in the panel

`lazynotch/Tests/ThemePreviewRenderTests.swift`

- After line 29 (`expected.append(name + ".png")`), add:
  ```swift
                  try render(Moods(theme: theme), to: out.appendingPathComponent(name + "-moods.png"))
                  expected.append(name + "-moods.png")
  ```
- Before `private struct AllCards` (line 140), add:
  ```swift
      /// Every mood at ear size on the band and at flock size on the ground. The closed-notch strip has no height in the test host.
      private struct Moods: View {
          let theme: ResolvedTheme
          private let moods: [PetMood] = [.working, .needsYou, .idle, .asleep]
          var body: some View {
              VStack(spacing: 0) {
                  HStack(spacing: 10) { ForEach(moods, id: \.self) { GlowPet(mood: $0, size: 15, glowSpread: 0.22, onBand: true, theme: theme, label: "A") } }
                      .padding(8).frame(maxWidth: .infinity).background(Color.black)
                  HStack(spacing: 10) { ForEach(moods, id: \.self) { GlowPet(mood: $0, size: 22, theme: theme, label: "A") } }
                      .padding(8).frame(maxWidth: .infinity).background(theme.palette.ground)
              }
              .frame(width: 320)
          }
      }
  ```

I could not compile this in the worktree; adjust it if the compiler asks. It writes `<id>-moods.png` and `<id>-ic-moods.png` for every pack: 22 new files. No existing file changes, so the legacy comparison stays at 0. After fix 1, render twice, run `pxdiff`, and look at the six files for the three new packs. It is the first real-host view of asleep, of Sticker's outline and shadow, and of Constellation's Increase Contrast line.
Colour change: none.

### 6. should: two bent rules are not written down in DESIGN.md

`DESIGN.md`. Each insert goes just before the subsection's closing `No twin.`

- Phosphor subsection (line 438), insert: `Its raster lines are backdrop under content, not rule lines, as Fern's grain is.`
- Constellation subsection (line 440), insert: `The triangle's points and stroke-only body are its exception to the softness rule, with round joins, and the hairlines of its drift field are backdrop under content, not rule lines.`
- Line 222, at the end of the paragraph that begins `Everything is soft.`, add: `A pack may draw its own creature in place of these (Sprite, Triangle, Flower): the host still supplies its colours, badge, bob and glow, and its moods must differ by shape. A pack backdrop may draw texture under content; it is not a rule line, and it is off under Increase Contrast.`

Colour change: none.

### 7. nit: missing blank line in DESIGN.md

`DESIGN.md:439`: add an empty line before `### Constellation`.
Colour change: none.

### 8. nit: two comments name packs and are already stale

- `lazynotch/lazynotch/Theme/ThemeTypes.swift:229`: `needs-you first (Night, Velvet).` becomes `needs-you first. Any pack may use it.`
- `lazynotch/lazynotch/Views/Signatures/CreatureSignature.swift:141`: `Packs with the glow-reveal moment (Night, Velvet) open` becomes `Packs with the glow-reveal moment open`.

Colour change: none.

### 9. nit: `shots.sh` skips a pack whose `ThemePack(id:` is on one line

The registry test accepts `ThemePack(id: "x", ...` on one line. `pack_ids` needs `ThemePack(` alone with the id on the next line, and prints nothing otherwise.

`scripts/shots.sh:290`: replace the line with
```bash
    tr '\n' ' ' < "$theme/Packs/$file" | grep -oE 'ThemePack\( *id: "[^"]+"' | head -1 | cut -d'"' -f2
```
I ran this over the 11 pack files and it returns the same 11 ids. Colour change: none.

## Owner decisions

These are taste or policy. None blocks the merge.

1. **Gallery cards do not draw backdrops.** So on the gallery Constellation is a near-black card and Sticker a pale blue one, and their worlds show only after selection. Drawing the backdrop in the card body is one edit to `ThemePackCard`. It would also put the grain on Fern's and Linen's cards (about 1.5% lightness), which changes two legacy card renders. My view: worth doing, with the owner's say on the legacy cards.
2. **Sticker's alive text is Linen's magenta.** #8C107B and #8F2480 look the same. The spec's reason is sound: a raspberry ink at the fill's hue would sit 33° from fault red. The cost is that in the panel Sticker's selection, check and chips match Linen's. My view: accept. Any change is a colour change to a new pack.
3. **Sticker asleep: a bare dot, or a small flower.** The spec says a blank dot (§6.3). On the band that dot has no pack identity, and asleep is a common state for the ear. The alternative keeps the flower at 0.6 with no face. In `ThemePack+Sticker.swift`, replace the whole `if ctx.mood == .asleep { ... } else { ... }` block (lines 62 to 71, fix 1 included) with:
   ```swift
                   // Asleep is the same flower at 0.6, with no face.
                   let span = (outer - edge) * (ctx.mood == .asleep ? 0.6 : 1)
                   // Petals 0.4 of the body radius, set 0.6 out: scallops a fifth of the radius, so it reads as a flower at 14pt.
                   let petal = span * 0.4
                   disc(c, petal + grow)
                   for k in 0..<6 {
                       let a = (Double(k) * 60 - 90) * .pi / 180
                       disc(CGPoint(x: c.x + span * 0.6 * cos(a), y: c.y + span * 0.6 * sin(a)), petal + grow)
                   }
   ```
   Then `the asleep dot` (line 14) becomes `the asleep flower`, and `asleep it is a small blank dot` becomes `asleep it is a small flower with no face` at line 45 and at `DESIGN.md:389`. Rendered in `/tmp/themes2-review/out/sticker-p40a.png`. No colour change. My view: do it.
4. **Constellation's needs-you is the warning sign.** A solid amber triangle with "!" is read everywhere as "caution". It is striking, and it is still amber for needs-you only. Confirm it says "needs you" and not "something broke".
5. **Phosphor's asleep is an underscore.** On-brand, and 3.29:1 on black. It is small (10 by 2pt on the ear), it is the creature the empty state shows (`FleetEmptyState`), and in the flock it sits just above the baseline rule as a second line. The alternative, if it reads as a glitch on a device, is the hollow block squashed to three rows. My view: keep.
6. **Turning Glow off stops a pack creature moving.** The sprite stops stepping and the triangle's core stops breathing. Accept and document (fix 2 does), or add a flag on `ThemeCreature` so the host keeps the timeline for a working creature. My view: accept.
7. **Constellation is quiet.** The owner asked for overdrive. The field cannot be raised: the Lime accent already sits at 4.97:1 over the brightest star. If the owner wants it louder, the routes are decision 1, or a rule that Customize accents need not hold 4.5:1 over a backdrop (levels 0.20 to 0.22 keep the pack's own violet at 5.13 to 5.35).
8. **Phosphor's raster could go from 0.07 to 0.10.** Line contrast over the ground goes from 1.14 to 1.22, and the worst ink under the bar stays at 4.96:1 or more with every accent. A small gain, and a colour-level change to a new pack.
9. **Avatar row preview.** "Default (Sprite)" has no swatch, while the five styles beside it do. Adding one changes the row for every pack, the legacy ones too.

## Check on a device

Not judgeable from offscreen renders:

- The closed notch itself, for all three packs, in working, needs-you, idle and asleep.
- The sprite during the needs-you bob. The bob moves by fractions of a point, so the pixel grid will soften as it moves.
- The sprite on a 1x display (the pill on a notchless external screen): half-point cells are not whole pixels there.
- The 1pt hairlines in Constellation's drift at 8fps: shimmer or crawl.
- Whether Phosphor's 3% refresh bar is visible at all. If it is, try `minimumInterval: 1.0 / 6` at `ThemePack+Phosphor.swift:98`: the bar moves under 60pt a second and is 64pt tall, so the step should not show, and the panel wakes half as often.
- Glow reveal, wake glow and edge glow in green and violet.
