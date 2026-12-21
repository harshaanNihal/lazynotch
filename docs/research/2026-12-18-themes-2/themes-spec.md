# Themes 2: three overdriven packs

Author: `director`, swarm themes2-d696, 2026-12-18. Base: `planner` a1da0b3, built against `theme/plug` at 7a9687d (M0a to M7 landed).
Reads: `plug-spec.md`, `refero-bold.md`, `agy-bold.md`, last round's `decision.md` and `review.md`, `DESIGN.md`, `PRODUCT.md`, and the built seeds, slot host and contract tests on `theme/plug`.

Every number in this file was computed, not estimated. The palettes ran through a port of the contract tests compiled against the real theme sources and then against plug's built `ThemePalette+Seeds.swift` (identical output). The creatures and backdrops were rendered offscreen from the reference code in section 7 and measured pixel by pixel. Scratch sources are in `/tmp/themes2-director/` (`verify1`, `verify3`: palettes; `verify2`: renders).

## 0. In one page

| | Phosphor | Constellation | Sticker |
|---|---|---|---|
| World | a green-phosphor terminal tube | a star chart in a violet void | a sticker sheet on a sky-blue page |
| Scheme | dark | dark | light |
| Alive | #33FF7E, 142.1° | #C48AFF, 269.7° | #FF3DAE, 325.1° (text ink #8C107B) |
| Ground / well | #04100A / #0C2116 | #07060E / #191536 | #D3E8FF / #F6FAFF |
| Type | system mono, headlines too | Avenir Next, headlines too | system rounded, headlines too |
| Corners, motion, glow | round, calm, bright | square, calm, bright | round, lively, off |
| Creature (slot S1) | Sprite: 7 x 7 pixels | Triangle: drawn in line | Flower: die-cut, hard shadow |
| Backdrop | raster lines, vignette, refresh bar | drifting line triangles and hairlines | static halftone dots |
| Moments | `[.glowReveal]` | `[.glowReveal]` | `[]` |
| Twin | none | none | none |
| Builder | t1 | t2 | t3 |

**Slots needed: `creature` (S1), use plug-spec §2.3 as written.** All three packs use it. Nothing else is requested. Section 2 has the justification.

One finding for the lead and plug, not blocking: the built backdrop test reads pixels through Generic RGB and under-reports contrast on dark grounds by about 14%. The three backdrops here pass under both readings. Section 2.3.

## 1. The pick

### 1.1 Where the overdrive is spent

The owner's rules fix the band (pure black), amber (needs you only), fault (red), the provider hues and the ban on white or grey text. None of that moves. What is left, and what the eight packs barely use:

1. **The creature's outline.** It is the only thing a pack shows on the closed notch and on its gallery card. The eight packs share five outlines. Each pick gets its own.
2. **The whole panel ground.** Fern and Linen put a static fibre grain there. Each pick fills it: lines, a drifting field, a dot screen.
3. **Saturation of the world.** Phosphor tints every ink with its one green. Constellation drops the ground to 1.04:1 over the band so the notch dissolves into the void. Sticker puts white labels on a sky-blue page, with wells lighter than the ground.

### 1.2 Why these three

- **They span the space.** One light and two dark. Green, violet and pink: three hue families, none of them lime, sage, gold, sky or orchid.
- **They are far from each other.** Pixel grid and mono type; thin line geometry and a geometric sans; fat rounded shapes with ink outlines. No two share a creature grammar, a type design or a corner style with the same glow setting.
- **They are far from the eight.** Section 1.3 gives the measured distances and names the three places where a pick sits near an existing pack.
- **Each needs the one-file system and proves it.** Each is one pack file with a palette seed, a creature and a backdrop, plus one registry line. None needs an edit to a shared view after the S1 commit.
- **Refero basis.** Constellation is the Dala style (outlined triangle field, violet on a void). Sticker is the Slush style (hot pink on #D9ECFF sky, die-cut shapes). Phosphor has no close Refero source, as `refero-bold.md` says: Refero's gallery is mostly restrained, and CRT is overdrive past it. Both research notes arrived at a phosphor pack independently (Phosphor, CRT P31), which is the reason it is in.

### 1.3 Hue budget, measured

Reserved hues: amber 33.7°, Claude 15.3°, Devin 46.3°, Antigravity 188.8°, Codex 236.1°, fault about 0°. That leaves two alive corridors, 71° to 164° and 261° to 332°. Inside them, only 137° to 164° and 261° to 283° are also 25° clear of every existing pack's alive colour. Three packs cannot all fit in two windows.

| Alive fill | Amber | Claude | Devin | Antigravity | Codex | Own fault | Nearest existing pack |
|---|---|---|---|---|---|---|---|
| Phosphor #33FF7E, 142.1° | 108.3° | 126.8° | 95.8° | 46.8° | 94.1° | 142.1° | Fern sage, 29.7° |
| Constellation #C48AFF, 269.7° | 124.0° | 105.6° | 136.5° | 80.9° | 33.6° | 90.3° | Velvet and Linen orchid, 38.1° |
| Sticker #FF3DAE, 325.1° | 68.7° | 50.2° | 81.2° | 136.2° | 88.9° | 32.7° | Velvet and Linen orchid, **17.2°** |
| Sticker text ink #8C107B, 308.2° | 85.5° | 67.1° | 98.1° | 119.4° | 72.1° | 49.5° | Linen ink #8F2480, same hue |

All three pass the provider hue rule (25° from amber, each provider and own fault) with room. Phosphor and Constellation take the two fully clear windows. **Sticker does not: it sits 17.2° from orchid.** It earns its place by saturation, value and material, not hue: saturation 0.76 against orchid's 0.28, a difference of 21.4 in OKLab (x100), which is more than twice the gap between two existing accents (Lime and Mint are 9.6 apart, Lilac and Orchid 5.0). The reviewer should judge that claim on the card: a hot pink flower with a hard shadow beside Linen's pale orchid orb.

Three more adjacencies, stated so the reviewer does not find them first:

- **Sticker's text ink equals Linen's.** #8C107B and #8F2480 are 2.5 apart in OKLab. A light pack's alive text must be dark, and dark pink is magenta. The ink is turned 17° away from its fill, toward violet, on purpose: that holds 49.5° from the pack's fault red (#98151A). A raspberry ink at the fill's own hue would sit 33° from fault at the same luminance, which is the worse failure. The pink lives in the fills: creature, check mark fill, and the band.
- **Phosphor's green is 6.9° from the Mint accent, and Constellation's violet is 2.7° from the Lilac accent.** Any pack can take those accents in Customize. The OKLab gaps are 13.2 and 12.0, so the pack colours are visibly stronger than the accents, and a pack is its creature, ground, type and backdrop as well. Customize hides nothing: `accentChoice` is nil for all three, so all five accents stay on offer.
- **Constellation's "accept edits" mode label (#B895FE) is 9.9° from its alive violet.** That tone is the seed's, shared with every seeded dark pack, and it is a word, not a status mark. It stays.

Sticker's ground (#D3E8FF, 211.4°, saturation 0.17) is a pale sky tint. The provider rule covers accents, and the test reads alive roles only, so this is within the rules, but it is a blue page: the reviewer should confirm it does not read as a Codex surface.

### 1.4 Rejected

| Candidate | Why not |
|---|---|
| Volt Brutal (agy) | Chartreuse 86° is a fourth yellow-green beside three lime packs, 18° from lime. Its brutal outlines need the refused surface hook. |
| Swiss Signal (agy) | A sharp technical light pack was judged reachable with Daylight plus Customize last round. Restrained by nature, and its emerald would share Phosphor's window. |
| Liquid Prism (agy) | Frosted glass and specular borders need blur and a surface hook, both refused. Its violet slot goes to Constellation. |
| CRT P31 (agy) | Folded into Phosphor. |
| Riso Zine (agy) | Manila ground collides with Linen. Magenta 320° is squeezed between orchid and fault with no room for an ink. |
| Matrix (refero) | Hue 93° leans on Night's lime. Its pixel sprite is the part worth keeping, and Phosphor has it. |
| Machined (refero) | Skeuomorphic titanium needs ring and numeral hooks that §2.5 refuses. A third violet. |
| Blacklight (own) | UV ground with acid green is Night turned up, not a new world. |

## 2. Slots needed

### 2.1 Slots needed: `creature` (S1). Use plug-spec §2.3 as written.

Used by Phosphor, Constellation and Sticker.

Why data alone cannot do it: a pack is seen through one thing on the closed notch and on its gallery card, its creature, at 14 to 15pt on pure black. The band may not be tinted, textured or overlaid (owner rule, and §2.5 refuses band overlays), and the backdrop slot stops below the band. With data alone a new pack must name one of five `AvatarStyle` cases, and each is already the face of an existing pack: glow is Night and Velvet, orb is Daylight, Fern and Linen, dot is Minimal Mono, sun disc is Neo Mirai, monogram is Lab. So on the closed notch, where the app lives nearly all the time, each new pack would be an existing pack in a new colour. That is the "variation" the owner ruled out. Palette, type, corners, motion, glow, moments and backdrop cannot change an outline. The three picks each need a silhouette no style has (a pixel sprite, a line triangle, a die-cut flower on a hard shadow), with mood carried by shape. One host added once in `GlowPet` serves all three and every later pack, and each theme stays one file.

Minimal API: exactly §2.3. The reference code in section 7 compiles against stubs with those signatures and passes the three limits §2.3 lists (moods differ by shape with one colour, band untouched outside the frame, two renders match). It relies on these readings of §2.3, which plug should confirm in the slot commit:

| Context field | What the reference code assumes | Source |
|---|---|---|
| `color` | `mood.color(in:)` in the panel, `mood.bandColor(in:)` on the band: alive, amber, `inkDim` or `bandSlate`, `slateDeep` or `bandSlateDeep` | §2.3 |
| `ink` | `palette.onAccent` in the panel, `palette.bandOnAccent` on the band, as `GlowPet.pet` sets `accentForeground` today | `GlowPetView.swift:193` |
| `outline` | `palette.avatarRing` in the panel, nil on the band. So nil for a dark pack, the ink for a light pack, and `inkPrimary` for every pack under Increase Contrast | `GlowPetView.swift:195`, `increasedContrast()` |
| `size` | any value the app passes, fractional too: 6, 12, 14, 15, 16, 18, 22, 32, 34, each times the panel scale | `GlowPet(` call sites |
| `phase` | seconds; 0 whenever the host holds still (Reduce Motion, Still, paused, or glow off and not needs-you) | §2.3 |

`ThemeCreature.label` is user-facing: Customize shows "Default (Sprite)". The three labels are new catalog keys (section 3.4).

A pack creature gets no asleep ring from the host (the built-in styles draw one in `inkDim`), so the asleep body must carry its own contrast. The two dark packs hold `slateDeep` at 3.04:1 on the ground and 3.17:1 or more on black. Sticker's asleep dot is 1.53:1 on its ground and is carried by the ink outline the flower draws from `outline` (14.37:1); on the band it has no outline, so Sticker overrides `bandSlateDeep` to 3.53:1 on black.

### 2.2 Not requested

- **No surface or outline hook.** Outlined wells, hard shadows on cards and frosted panels were all on the table (Volt Brutal, Liquid Prism, a fuller Sticker). They need per-row edits to shared views, which is the change §2.5 refuses. Sticker gets its die-cut look inside the creature frame and from a well that is lighter than its ground.
- **No backdrop on the gallery card.** The card shows a pack's creature, inks and type. The backdrop is visible only in `<id>-ground.png`. If the owner wants cards to show backdrops, that is one edit to `ThemePackCard` and it changes Fern's and Linen's cards too: an owner decision, not part of this round.

### 2.3 For the lead and plug: the backdrop test reads pixels through Generic RGB

`testBackdropsLeaveTheBandAloneAndTheInksReadable` does `ThemePalette.contrastRatio(ink, Color(nsColor: a.colorAt(x:y:)))`. `colorAt` returns a colour tagged Generic RGB whose components are already the bitmap's sRGB values, and `contrastRatio` then converts it to sRGB again. Measured through that exact path on flat fills:

| Painted | Read back | Contrast with #9C94C4, real | Through the test |
|---|---|---|---|
| #251B35 | #322645 | 5.79 | 4.99 |
| #082815 | #04341B | 5.62 | 4.93 |
| #D3E8FF | #DBEDFF | 2.25 | 2.36 |

So the test is about 14% strict on dark backdrops and about 5% lenient on light ones. The fix is one line: build the colour from the raw components, `Color(red: ns.redComponent, green: ns.greenComponent, blue: ns.blueComponent)`. It is not blocking: the levels in this spec were set to pass through the test as built, and the tables below give both readings. If plug applies the fix, re-check Linen's grain: it is the one light backdrop shipped, and it has only been measured through the lenient reading. Fern is dark, so the fix only gives its grain more room.

## 3. Rules for the three builders

### 3.1 What each builder touches

On `theme/plug`, after plug's S1 commit:

| # | File | Edit |
|---|---|---|
| 1 | `lazynotch/lazynotch/Theme/Packs/ThemePack+<Name>.swift` | new: the pack, its creature, its backdrop. `<Name>` is `Phosphor`, `Constellation` or `Sticker`; the static is `phosphor`, `constellation`, `sticker` |
| 2 | `lazynotch/lazynotch/Theme/ThemePacks.swift` | one line in `allPacks`, after `.linen`, in the order `.phosphor`, `.constellation`, `.sticker` |
| 3 | `lazynotch/lazynotch/Localizable.xcstrings` | the new keys in section 3.4, each in ja, zh-Hans, zh-Hant, ko, vi |
| 4 | `lazynotch/Tests/ThemePack<Name>Tests.swift` | new, modelled on `ThemePackVelvetTests`: identity and style fields, `creature?.id`, `backdrop?.id`, `moments`, `twinId == nil`, `accentChoice == nil`, and every hex the seed call or an after-seed edit sets |
| 5 | `DESIGN.md` | the pack subsection and Signature Moments bullet given in the pack's section here, and the pack's hue appended to the Provider Hue Rule sentence |

Files 2, 3 and 5 are shared by the three builders. Each adds only its own lines, and the lead resolves the adjacent-line conflicts at merge.

### 3.2 No taste calls

- Every hex, level, radius, period and string here is final. Do not retune.
- The Swift in section 7 is the reference implementation. Copy it into the pack file. Mark `PhosphorSprite`, `ConstellationField` and the `ThemeCreature` and `ThemeEffect` extensions `private`. Change only what the compiler or the real S1 signature demands, and say what changed in the hand-off.
- Roles set after the seed call are not re-tuned by `tunedSecondaryTones`. The after-seed lines are part of the palette.
- If a contract test fails, report the test, the role and the number to the lead. Do not move a colour to make it pass. The palettes were verified against the same checks, so a failure means the code and this spec disagree.
- One step is approved in advance, because the test host may read pixels a little differently from the scratch harness: if `testBackdropsLeaveTheBandAloneAndTheInksReadable` is the only failure, Phosphor lowers its line level from 0.07 to 0.06 and, if that is not enough, its bar from 3% to 2%; Constellation multiplies every star level by 0.85 (0.085, 0.102, 0.123, 0.136) and lowers the hairline from 0.07 to 0.06. Take the step, say so in the hand-off with the test's number before and after, and go no further. Sticker has no such step: its dots are lighter than its ground and cannot lower a dark ink's contrast.
- Pack files may not contain `ThemeStore.`, `NightPalette.`, `TerminalColors.`, `repeatForever`, `Timer`, `.blur(` or `.shadow(`, and a `TimelineView(` line must contain `paused:`. The reference code keeps to that. Mind comments too: the guard is a plain substring match.
- No bundled fonts. All three use faces macOS ships.

### 3.3 Checks every builder runs

1. `scripts/test.sh all` is green. The pack is enrolled in every `allPacks` loop by its registry line.
2. Render twice and compare, as plug-spec §4.1: `render t<n>-a`, `render t<n>-b`, `same t<n>-a t<n>-b` exits 0. A backdrop or creature that reads the clock while still shows up here.
3. The folder gains four files for the pack: `<id>.png`, `<id>-ic.png`, `<id>-notch.png`, `<id>-ground.png`, and `all-cards.png` gains its card.

### 3.4 New strings (English)

| Key | Used as | Pack | In the catalog today |
|---|---|---|---|
| `Green` | `accentLabel` | Phosphor | yes, reuse |
| `Raster · warm-up` | `momentsLabel` | Phosphor | no |
| `Sprite` | creature label | Phosphor | no |
| `Violet` | `accentLabel` | Constellation | no |
| `Slow drift · starlight` | `momentsLabel` | Constellation | no |
| `Triangle` | creature label | Constellation | no |
| `Pink` | `accentLabel` | Sticker | yes, reuse |
| `Die-cut · halftone` | `momentsLabel` | Sticker | no |
| `Flower` | creature label | Sticker | no |

`displayName` is a plain string, as in the eight packs: "Phosphor", "Constellation", "Sticker". The moments labels are 16, 22 and 18 characters: the card is 168pt wide and Phosphor's 10pt mono truncates at about 22.

Suggested translations, in the catalog's existing manner (loanwords in ja and ko, descriptive in zh and vi). A builder may improve them; only presence is tested.

| Key | ja | zh-Hans | zh-Hant | ko | vi |
|---|---|---|---|---|---|
| Raster · warm-up | ラスター · ウォームアップ | 扫描线 · 预热 | 掃描線 · 預熱 | 래스터 · 예열 | Dòng quét · làm nóng |
| Sprite | スプライト | 像素精灵 | 像素精靈 | 스프라이트 | Hình điểm ảnh |
| Violet | バイオレット | 紫罗兰 | 紫羅蘭 | 바이올렛 | Tím violet |
| Slow drift · starlight | ゆるやかな漂い · 星明かり | 缓慢漂移 · 星光 | 緩慢漂移 · 星光 | 느린 흐름 · 별빛 | Trôi chậm · ánh sao |
| Triangle | 三角形 | 三角形 | 三角形 | 삼각형 | Tam giác |
| Die-cut · halftone | ダイカット · ハーフトーン | 模切 · 半色调 | 模切 · 半色調 | 다이컷 · 하프톤 | Cắt khuôn · bán sắc |
| Flower | フラワー | 花朵 | 花朵 | 꽃 | Bông hoa |

### 3.5 What every pack gets without code

Not visible in offscreen renders, so the reviewer cannot judge them and the builder does not build them:

- **Wake glow and Mood edge glow** take the pack's alive colour: green and violet. Sticker's glow is off, so it has no wake glow.
- **Glow reveal** (`.glowReveal`) on Phosphor and Constellation: on open the glows come up, needs-you first.
- **Needs-you badge, pop and bob** are the host's, over every pack creature.
- **Customize.** The Avatar row reads "Default (Sprite)" and so on, and offers all five built-in styles; picking one or a mascot replaces the creature. All five accents are on offer. With an accent picked, the backdrop takes the accent's colour, since it reads `aliveFill`. Measured with each of the five accents, the dark backdrops keep every ink at 4.97:1 or more (real reading). Ground and text picks can break a backdrop's contrast; no test covers that, as with Fern's grain.
- **Mascots** are on by default in the panel flock, so the pack creature shows there only with mascots off. It always shows on the closed-notch ear unless "Use in the notch" is on, and on the gallery card.

## 4. Phosphor

A green-phosphor terminal tube. The panel is the screen: near-black with a green cast, lit in lines, every character the same green at four strengths. The creature is a 7 x 7 pixel sprite.

**Not Lab in green.** Lab is the nearest pack: mono type, a scan line, square tiles. Phosphor differs in every field a pack owns except the type design: a sprite, not a monogram tile; round corners, not square; bright glow, not off; a green-black ground with green inks, not warm carbon with bone ink; a full-field raster, not a hairline on a tile. The reviewer should hold the two cards side by side.

### 4.1 Identity and style

| Field | Value |
|---|---|
| File, static | `ThemePack+Phosphor.swift`, `static let phosphor: ThemePack` |
| `id` | `"phosphor"` |
| `aliases` | none |
| `displayName` | `"Phosphor"` |
| `accentLabel` | `String(localized: "Green")` |
| `momentsLabel` | `String(localized: "Raster · warm-up")` |
| `typography` | `ThemeTypography(design: .monospaced, customFamily: nil, headlineFollowsPack: true)` |
| `avatar` | `.dot` (required by S1) |
| `corners` | `.round` |
| `motion` | `.calm` |
| `glow` | `.bright` |
| `colorScheme` | `nil` |
| `twinId` | none |
| `moments` | `[.glowReveal]` |
| `backdrop` | `.phosphorRaster`, id `"phosphor-raster"` |
| `creature` | `.phosphorSprite`, id `"phosphor-sprite"`, label `String(localized: "Sprite")` |

System mono keeps the full weight ladder (Menlo and PT Mono collapse medium into bold) and covers Vietnamese.

### 4.2 Palette

```swift
var palette = ThemePalette.dark(
    ground: hex(4, 16, 10),             // #04100A
    well: hex(12, 33, 22),              // #0C2116
    inkPrimary: hex(196, 255, 218),     // #C4FFDA
    inkSecondary: hex(134, 214, 167),   // #86D6A7
    inkDim: hex(76, 143, 107),          // #4C8F6B, shapes: the idle sprite
    inkDimText: hex(104, 184, 138),     // #68B88A
    slateDeep: hex(55, 105, 77),        // #37694D, 3:1 on ground and black: the asleep sprite has no ring
    alive: hex(51, 255, 126),           // #33FF7E
    fault: hex(255, 100, 100)           // #FF6464, not #FF6B6B: holds 4.5:1 on the Increase Contrast well
)
// Set after the seed, so not re-tuned. The tube shows one hue: plan, branch and pull request take the secondary ink,
// and the prompt bubble is a well. Accept-edits and bypass keep their tones because they mark risk.
palette.planMode = palette.inkSecondary
palette.gitBranch = palette.inkSecondary
palette.pullRequest = palette.inkSecondary
palette.promptBubbleFill = palette.well
```

Every role after the seed and the edits:

| Role | Hex | Role | Hex |
|---|---|---|---|
| `bandBlack` | #000000 | `bandInk` | #C4FFDA |
| `ground`, `panelTop`, `panelMid`, `panelBottom` | #04100A | `bandInkSecondary` | #86D6A7 |
| `well` | #0C2116 | `bandWell` | #0C2116 |
| `inkPrimary` | #C4FFDA | `bandAlive` | #33FF7E |
| `inkSecondary` | #86D6A7 | `bandNeedsYou` | #FFB454 |
| `inkDim` | #4C8F6B | `bandSlate` | #4C8F6B |
| `inkDimText` | #68B88A | `bandSlateDeep` | #37694D |
| `slateDeep` | #37694D | `bandOnAccent` | #04100A |
| `aliveFill`, `aliveInk` | #33FF7E | `bandFault` | #FF6464 |
| `needsYouFill`, `needsYouInk` | #FFB454 | `planMode`, `autoMode`, `gitBranch`, `pullRequest` | #86D6A7 |
| `fault` | #FF6464 | `acceptEdits` | #B298FA |
| `onAccent` | #04100A | `bypassPermissions` | #F7808D |
| `onBubble`, `promptBubbleInk` | #C4FFDA | `bubbleLink` | #A1F2FA |
| `promptBubbleFill` | #0C2116 | `green` | #73C881 |
| `avatarRing`, `panelTopLocation` | nil | `chipWarm` / `chipBlue` | #EC7788 / #75BBFA |
| `iMessageBlue` | #007AFF | `chipScript` / `chipGreen` / `chipCyan` | #C6E972 / #6DD37F / #66D8D7 |

Provider and chart tones are Night's (the seed takes no parameter for them).

Contrast, WCAG 2:

| Role | On ground | On well | On band black | Floor |
|---|---|---|---|---|
| `inkPrimary` #C4FFDA | 17.22 | 14.99 | 18.66 | 4.5 |
| `inkSecondary` #86D6A7 | 11.25 | 9.79 | 12.19 | 4.5 |
| `inkDimText` #68B88A | 8.13 | 7.08 | 8.81 | 4.5 |
| `aliveInk` #33FF7E | 14.53 | 12.65 | 15.75 | 4.5 |
| `needsYouInk` #FFB454 | 10.99 | 9.57 | 11.91 | 4.5 |
| `fault` #FF6464 | 6.70 | 5.83 | 7.26 | 4.5 |
| `inkDim` #4C8F6B (shape) | 5.03 | 4.38 | 5.45 | 3.0 |
| `slateDeep` #37694D (shape) | 3.04 | 2.64 | 3.29 | 3.0 on ground and black |

Header icon on black 7.92. Prompt bubble ink on its fill 14.99. Worst secondary tone on ground: `chipWarm` 6.07. Ground over band 1.08, well over ground 1.15, secondary over dim text 1.38. Alive against fault: contrast 2.17, hue gap 142.1°. Fault is 0.0° from red and 33.7° from amber. Saturation of every text ink is above the 0.03 floor (the lowest is `inkPrimary`, 0.23). Contract loop: 428 cases pass; the lowest alive ink on a well is 7.46 (Glacier accent on the Slate well preset).

Customize rows the contract checks (none empty, none warns): Alive offers Lime, Glacier, Lilac, Orchid (the built filter leaves Mint out); Failed offers Coral, Mist; Resting offers Mist, Haze, Pewter; Asleep offers Lime, Glacier, Lilac, Orchid, Mist.

### 4.3 Creature: Sprite

A 7 x 7 bitmap in the mood's colour. `#` is lit.

```
working, frame A   working, frame B   needs you    idle       asleep
 .#...#.            .#...#.           #.....#     .......    .......
 .#####.            .#####.           #.###.#     .......    .......
 #######            #######           #######     .#####.    .......
 ##.#.##            ##.#.##           ##.#.##     #.....#    .......
 #######            #######           #######     #.....#    .......
 .#####.            .#####.           .#####.     #.....#    .......
 .#...#.            #.....#           .#...#.     .#####.    .#####.
```

- **Working** alternates frames A and B every 0.5 s of `phase`: the feet step. Still, it holds frame A.
- **Needs you** raises its arms. Amber comes from the host, as do the badge, the pop and the bob. The host's badge is a disc `0.52 x size` across, centred on the frame's top right corner, so it covers the right arm: the sprite reads as holding the badge up, with its left arm raised beside its head. Checked in the mock at 14, 15 and 34pt. That is the intended reading; do not move the arm.
- **Idle** is a hollow block. **Asleep** is an underscore cursor. Mood reads by shape with one colour.
- **Grid.** `cell = floor(size / 7 x 2) / 2` for sizes of 10.5pt and up, so cells are whole pixels at 2x: 2pt at 14 to 17.4pt, 3pt at 22pt, 4.5pt at 32 and 34pt, 1.5pt at 12pt. Below 10.5pt (the 6pt Planner dot) `cell = size / 7`. The sprite is centred on a half-point origin.
- **Band and panel** draw the same shapes. It ignores `outline` and `ink`: the eyes are holes.
- **Cost.** One `Canvas`, one path of at most 33 rects, one fill. No timeline of its own: the host's glow timeline already runs at 12 fps for a working creature in a bright-glow pack, and the frame flips twice a second.
- **Rendered check.** At 12, 13.8, 14, 15, 18, 22 and 34pt the eyes and feet are distinct. At 6pt it is a blob with the right silhouette.

### 4.4 Backdrop: raster

Three layers, top-aligned, all colours from the palette:

1. **Lines.** A static `Canvas`: a 1pt row every 3pt, in the opaque colour `mix(ground, aliveFill, 0.07)` = #072112, 1.14:1 over the ground.
2. **Vignette.** A radial gradient from clear to `bandBlack` at 50%, centred, from `0.3 x reach` to `0.72 x reach`, where `reach` is the larger side. The corners fall off to the band's black. It only darkens.
3. **Refresh bar.** A 64pt vertical gradient, clear to `aliveFill` at 3% to clear, crossing top to bottom once every 9 s. At rest it sits with its top at `height x 0.3 - 32`.

| | |
|---|---|
| Clock | one `TimelineView(.animation(minimumInterval: 1.0 / 12, paused: !ctx.animates))`, wrapping only the bar. The lines and vignette are outside it and are not redrawn |
| Reduce Motion, Still, hidden panel, offscreen | `ctx.animates` is false: the bar holds its resting place, no clock read |
| Increase Contrast | no backdrop (`resolve` drops it) |
| Brightness | the bar moves; it never adds light beyond its 3% |
| Strongest pixel | #082815, a line under the bar's centre, 1.22:1 over the ground |
| Worst ink over it | `fault`: 5.48 real, 4.81 through the test as built. Floor 4.5 |
| With a Customize accent | worst real reading 5.40 (Lime) |

Do not raise 0.07 or 3%: the test-path reading is the binding one at 4.81.

### 4.5 Increase Contrast

Palette: well #1B3326 (1.42 over ground), `inkSecondary` #ABEFC6 (14.62 on ground, 10.27 on the lifted well), `inkDimText` #96DBB2 (12.11, 8.51), avatar ring #C4FFDA. Status inks on the lifted well: alive 10.21, amber 7.72, fault 4.71. No test enforces the status inks there; the pack holds 4.5 anyway. The backdrop is gone. The sprite does not change: every awake mood is already 5:1 or more.

### 4.6 Rules bent, and what polices them

- **"Everything is soft."** The sprite is square cells with hard corners. Lab's square monogram tile is the precedent, and the softness of the app is in its chrome, which is untouched (round corners here). Held by `ThemeCreatureTests`: it stays inside its frame, the band stays black, mood reads by shape.
- **"The single 1pt flock baseline is the only rule line."** The raster lines are texture under content, in the backdrop slot, not rules between content. Fern's grain is the precedent. Held by `testBackdropsLeaveTheBandAloneAndTheInksReadable` and by the Increase Contrast drop.
- **"Serif for headlines."** `headlineFollowsPack` puts headlines in mono, as Lab does.
- **One hue for plan, branch and pull request.** They lose their own tones to the secondary ink. Held by `testSecondaryTonesAreReadableAndClearOfAmberInEveryPack`.

Owner rules, all kept: alive is 46.8° or more from every provider hue and 108.3° from amber; fault is red; the band is #000000; no ink is white or grey.

### 4.7 DESIGN.md text

Signature Moments bullet:

> - **Phosphor:** sprite (a 7 by 7 pixel creature steps between two frames while working, raises its arms when it needs you, is a hollow block at rest and an underscore asleep); raster (lines of the alive colour every 3pt, corners falling off to black, and one faint refresh bar crossing the panel every 9s; still under Reduce Motion, off under Increase Contrast); warm-up (on open the glows come up needs-you first, as in Night).

Pack subsection:

> ### Phosphor
> A green-phosphor terminal tube: green-black ground (#04100A, well #0C2116), every ink a tint of the one green (#C4FFDA, #86D6A7), phosphor green for alive (#33FF7E, 142.1°), amber for needs you, #FF6464 for fault. Monospaced system type in headlines too, round corners, calm motion, bright glow. Its creature is the Sprite, a pack creature drawn on a pixel grid: square cells are its exception to the softness rule, as Lab's tiles are. Plan, branch and pull-request labels take the secondary ink so the tube shows one hue. No twin.

Append to the Provider Hue Rule sentence: "Phosphor uses green, 142.1°."

### 4.8 Acceptance

| Render | The reviewer should see |
|---|---|
| Card (in `phosphor.png` and `all-cards.png`) | On the black band, three sprites at 14pt with soft glows: green with feet; amber with its left arm raised and the host's "!" badge on its top right corner, over the right arm; a dim green hollow block. Below, mono text in two greens on a near-black green ground, round card corners, the line "Raster · warm-up" untruncated. Beside Lab's card it must not read as Lab recoloured |
| Ink sheet `phosphor.png` | Six inks on the well, all legible; the bubble chip is the well colour with primary ink, not blue; "42%" and "95%" readable; contrast list matching the ground column of section 4.2 to the sheet's one decimal |
| `phosphor-ic.png` | A visibly lighter well, lighter secondary and dim text. No raster anywhere (the sheet never draws it; Increase Contrast drops it in the app) |
| `phosphor-notch.png` | Hollow-block sprites in dim green on pure black. Nothing else green on the band |
| `phosphor-ground.png` | Rows 0 to 35 pure black. Below: fine green lines, darker toward the corners, one faint lighter band about a third of the way down. Subtle: a texture, not stripes |
| Twice-rendered | `same` exits 0 |

Tests that must pass: the full suite, and by name `ThemeContractTests` (all, including `testBackdropsLeaveTheBandAloneAndTheInksReadable`, `testFaultIsRedInEveryPack`, `testTextInksAreTintedInEveryPack`, `testPacksKeepTheirAliveHueClearOfAmberProvidersAndFault`, `testEveryPackAccentAndPresetHoldsTheContract`), `ThemeTests` (WCAG, avatar fills, dim slate, Increase Contrast, secondary tones, amber), `ThemeCustomizeTests`, `ChartPaletteTests`, `EdgeGlowTests`, `ThemePackRegistryTests` (all six), `ThemeLegacyPacksTests` (the eight unchanged, named moments still exclusive), `ThemeCreatureTests`, `LocalizationCoverageTests`, `ThemePreviewRenderTests` through the script, and the new `ThemePackPhosphorTests`.

## 5. Constellation

A star chart in a violet void, after Refero's Dala style. The ground is 1.04:1 over the band, so the notch does not end: it opens into the dark. Everything is drawn in line. The one filled shape in the pack is the agent that needs you.

### 5.1 Identity and style

| Field | Value |
|---|---|
| File, static | `ThemePack+Constellation.swift`, `static let constellation: ThemePack` |
| `id` | `"constellation"` |
| `aliases` | none |
| `displayName` | `"Constellation"` |
| `accentLabel` | `String(localized: "Violet")` |
| `momentsLabel` | `String(localized: "Slow drift · starlight")` |
| `typography` | `ThemeTypography(design: .default, customFamily: "Avenir Next", headlineFollowsPack: true)` |
| `avatar` | `.dot` (required by S1) |
| `corners` | `.square` |
| `motion` | `.calm` |
| `glow` | `.bright` |
| `colorScheme` | `nil` |
| `twinId` | none |
| `moments` | `[.glowReveal]` |
| `backdrop` | `.constellationDrift`, id `"constellation-drift"` |
| `creature` | `.constellationTriangle`, id `"constellation-triangle"`, label `String(localized: "Triangle")` |

Avenir Next ships with macOS. Probed: `.custom("Avenir Next", size:).weight(_:)` gives a full ladder (Regular, Medium, Demi Bold, Bold, Heavy), its digits are tabular by default (all ten the same advance at every weight, so no `dataFamily`), and it covers Vietnamese and "·". CJK and Korean fall back to the system faces, as with Chakra Petch. The Font row reads "Default (Avenir Next)".

### 5.2 Palette

```swift
var palette = ThemePalette.dark(
    ground: hex(7, 6, 14),              // #07060E
    well: hex(25, 21, 54),              // #191536
    inkPrimary: hex(236, 232, 250),     // #ECE8FA
    inkSecondary: hex(180, 173, 208),   // #B4ADD0
    inkDim: hex(128, 126, 147),         // #807E93, shapes: the idle triangle
    inkDimText: hex(156, 148, 196),     // #9C94C4
    slateDeep: hex(93, 89, 121),        // #5D5979, 3:1 on ground and black: the asleep triangle has no ring
    alive: hex(196, 138, 255),          // #C48AFF
    fault: hex(255, 107, 107)           // #FF6B6B
)
// Set after the seed, so not re-tuned: the prompt bubble is a well, so the void keeps one accent.
palette.promptBubbleFill = palette.well
```

Every role after the seed and the edit:

| Role | Hex | Role | Hex |
|---|---|---|---|
| `bandBlack` | #000000 | `bandInk` | #ECE8FA |
| `ground`, `panelTop`, `panelMid`, `panelBottom` | #07060E | `bandInkSecondary` | #B4ADD0 |
| `well` | #191536 | `bandWell` | #191536 |
| `inkPrimary` | #ECE8FA | `bandAlive` | #C48AFF |
| `inkSecondary` | #B4ADD0 | `bandNeedsYou` | #FFB454 |
| `inkDim` | #807E93 | `bandSlate` | #807E93 |
| `inkDimText` | #9C94C4 | `bandSlateDeep` | #5D5979 |
| `slateDeep` | #5D5979 | `bandOnAccent` | #07060E |
| `aliveFill`, `aliveInk` | #C48AFF | `bandFault` | #FF6B6B |
| `needsYouFill`, `needsYouInk` | #FFB454 | `planMode` | #5FA19B |
| `fault` | #FF6B6B | `acceptEdits` | #B895FE |
| `onAccent` | #07060E | `autoMode` | #B4ADD0 |
| `onBubble`, `promptBubbleInk` | #ECE8FA | `bypassPermissions` | #FC7D91 |
| `promptBubbleFill` | #191536 | `gitBranch` / `pullRequest` | #97DEED / #72E9BF |
| `avatarRing`, `panelTopLocation` | nil | `bubbleLink` / `green` | #A6EFFE / #79C586 |
| `iMessageBlue` | #007AFF | `chipWarm` / `chipBlue` | #F1748C / #7BB8FE |
| | | `chipScript` / `chipGreen` / `chipCyan` | #CCE676 / #72D083 / #6CD4DB |

Contrast, WCAG 2:

| Role | On ground | On well | On band black | Floor |
|---|---|---|---|---|
| `inkPrimary` #ECE8FA | 16.79 | 14.55 | 17.49 | 4.5 |
| `inkSecondary` #B4ADD0 | 9.44 | 8.18 | 9.83 | 4.5 |
| `inkDimText` #9C94C4 | 7.15 | 6.20 | 7.45 | 4.5 |
| `aliveInk` #C48AFF | 8.09 | 7.01 | 8.43 | 4.5 |
| `needsYouInk` #FFB454 | 11.44 | 9.91 | 11.91 | 4.5 |
| `fault` #FF6B6B | 7.27 | 6.30 | 7.57 | 4.5 |
| `inkDim` #807E93 (shape) | 5.11 | 4.43 | 5.32 | 3.0 |
| `slateDeep` #5D5979 (shape) | 3.04 | 2.64 | 3.17 | 3.0 on ground and black |

Header icon on black 7.64. Prompt bubble ink on its fill 14.55. Worst secondary tone on ground: `planMode` 5.90. Ground over band 1.04, well over ground 1.15, secondary over dim text 1.32. Alive against fault: contrast 1.11, hue gap 90.3°: the two are told apart by hue and by the word beside them, as orchid and coral are in Velvet. Fault is 0.0° from red and 33.7° from amber. Lowest text-ink saturation: `inkPrimary`, 0.07. Contract loop: 428 cases pass; the lowest alive ink on a well is 5.72 (no accent, Slate well preset).

Customize rows: Alive offers Lime, Mint, Lilac, Orchid; Failed offers Lime, Mint; Resting offers Lime, Mint, Pewter; Asleep offers Lime, Mint, Glacier, Orchid, Mist.

### 5.3 Creature: Triangle

An upward equilateral triangle, standing on the frame's baseline. With `s` the size:

| | |
|---|---|
| Circumradius | `r = 0.46 x s`, times 0.6 when asleep |
| Centre | `(s / 2, 0.86 x s - r / 2)`: the base sits at `0.86 x s`, the creature baseline the built-in styles use |
| Line width | `max(1.25, 0.085 x s)`, times 1.25 when `outline` is not nil |
| **Working** | stroked triangle at radius `r - line`, round joins, plus a filled core disc at the centre of radius `(0.085 + 0.025 x sin(2π x phase / 2.4)) x s`: it breathes over 2.4 s. Still, the core holds at `0.085 x s` |
| **Needs you** | the triangle filled, radius `r`. The only filled body in the pack. The host's badge, centred on the frame's top right corner, sits clear of the apex and the right edge at every size |
| **Idle** | the stroked triangle, empty |
| **Asleep** | the stroked triangle at 0.6 scale, empty |

- **Band and panel** draw the same shapes. `outline` is used only as a signal: it is not nil in the panel under Increase Contrast, and the line thickens by a quarter there. `ink` is unused.
- **Cost.** One `Canvas`, one stroked or filled path of three points, at most one disc. No timeline of its own.
- **Rendered check.** At 12 to 34pt the four moods are distinct with one colour. At 6pt the stroke closes up into a small solid triangle and asleep is a dot; the app only draws idle at that size.

### 5.4 Backdrop: slow drift

Fourteen line triangles and nine hairlines between neighbours, drawn in one `Canvas`. The table in section 7 fixes each star's resting place (`u`, `v` as shares of the backdrop), circumradius (3 to 13pt), level, resting turn, drift period (43 to 73 s) and spin period (85 to 180 s per turn, both directions).

- **Place** at time `t`: `(u x W + 6 x sin a, v x H + 4 x cos(a / 1.3))` with `a = 2π x (t / period + turn / 360)`. Each star wanders at most 6pt by 4pt.
- **Triangles** are stroked 1pt, round joins, in the opaque colour `mix(ground, aliveFill, level)`, with levels 0.10, 0.12, 0.145 and 0.16 (1.12:1 to 1.24:1 over the ground). Small stars are the brighter ones.
- **Hairlines** are stroked 1pt in `mix(ground, aliveFill, 0.07)` = #140F1F (1.07:1), drawn first, in two chains: stars 0-1-2-3-4-5 and 6-7-8-9-10.
- **Every colour is opaque**, so where lines cross the pixel is the top line's colour, never a sum.

| | |
|---|---|
| Clock | one `TimelineView(.animation(minimumInterval: 1.0 / 8, paused: !ctx.animates))`. At 8 fps a star moves about 0.1pt a frame |
| Reduce Motion, Still, hidden panel, offscreen | `ctx.animates` is false: `t = 0`, the resting chart |
| Increase Contrast | no backdrop |
| Brightness | nothing brightens or pulses; the field only moves |
| Strongest pixel | #251B35, level 0.16, 1.24:1 over the ground |
| Worst ink over it | `inkDimText`: 5.79 real, 4.99 through the test as built. Floor 4.5 |
| With a Customize accent | worst real reading 4.97 (Lime) |

Do not raise the levels: 0.16 is the highest that keeps the test-path reading near 5.

### 5.5 Increase Contrast

Palette: well #2A2646 (1.40 over ground), `inkSecondary` #D6D0E9 (13.53 on ground, 9.64 on the lifted well), `inkDimText` #C4BEDF (11.31, 8.06), avatar ring #ECE8FA. Status inks on the lifted well: alive 5.77, amber 8.15, fault 5.18. The backdrop is gone. In the panel the triangle's line is a quarter thicker.

### 5.6 Rules bent, and what polices them

- **"Everything is soft."** A triangle has points. Round line joins soften them, and the body is line, not mass. Held by `ThemeCreatureTests`.
- **Stroke-only bodies and "avatar shapes at least 3:1".** The stroke carries the contrast: 8.09 working, 5.11 idle, 3.04 asleep on the ground. Held by `ThemeTests.testAllPacksMeetWCAGContrastRequirements` and `testDimSlateKeepsAsleepRingPageDotsAndCapsuleAboveThreeToOne` on the same roles.
- **"The single 1pt flock baseline is the only rule line."** The hairlines are in the backdrop, under content. Held by the backdrop test and the Increase Contrast drop.
- **The Offset Glow Rule is kept.** The triangle is an outlined body, not an outlined glow: the host's glow is still a soft offset shadow in the mood colour.
- **"Serif for headlines."** `headlineFollowsPack` puts headlines in Avenir Next.

Owner rules, all kept: alive is 33.6° from Codex blue, the nearest provider hue, and 124.0° from amber; fault is red; the band is #000000; no ink is white or grey.

### 5.7 DESIGN.md text

Signature Moments bullet:

> - **Constellation:** triangle (a creature drawn in line: a breathing core while working, empty at rest, smaller asleep, and filled solid only when it needs you); slow drift (fourteen line triangles joined by hairlines wander a few points over about a minute; still under Reduce Motion, off under Increase Contrast); starlight (on open the glows come up needs-you first, as in Night).

Pack subsection:

> ### Constellation
> A star chart in a violet void, after Refero's Dala style: violet-black ground (#07060E, 1.04:1 over the band, so the notch opens into the dark; well #191536), lavender-white ink (#ECE8FA), violet for alive (#C48AFF, 269.7°), amber for needs you, #FF6B6B for fault. Avenir Next in headlines too, square corners, calm motion, bright glow. Its creature is the Triangle, a pack creature drawn in line; the one filled shape in the pack is the agent that needs you. The prompt bubble is a well, so the void keeps one accent. No twin.

Append to the Provider Hue Rule sentence: "Constellation uses violet, 269.7°."

### 5.8 Acceptance

| Render | The reviewer should see |
|---|---|
| Card | On the band, three triangles at 14pt with soft glows: violet outline with a centre dot; solid amber with the "!" badge up and to the right, clear of the apex; grey-violet empty outline. Below, Avenir Next on near-black, square card corners, "Slow drift · starlight" untruncated. The band and the card body are almost one black: intended |
| Ink sheet `constellation.png` | Six inks on an indigo well; bubble chip is the well colour; contrast list matching the ground column of section 5.2 to the sheet's one decimal |
| `constellation-ic.png` | Lighter well and lighter secondary and dim text. No drift field |
| `constellation-notch.png` | Empty triangle outlines in grey-violet on pure black |
| `constellation-ground.png` | Rows 0 to 35 pure black. Below: two zigzag chains of hairlines with small line triangles at the joints and a few loose ones, all faint violet, none brighter than a well. Quiet: found on a second look |
| Twice-rendered | `same` exits 0 |

Tests that must pass: the list in section 4.8, with `ThemePackConstellationTests` as the new file.

## 6. Sticker

A sticker sheet on a sky-blue page, after Refero's Slush style. Wells are label white, lighter than the ground. Creatures are die-cut flowers with an ink outline; a sticker that is working or needs you is peeled up and throws a hard shadow, and one at rest lies flat with its eyes shut.

### 6.1 Identity and style

| Field | Value |
|---|---|
| File, static | `ThemePack+Sticker.swift`, `static let sticker: ThemePack` |
| `id` | `"sticker"` |
| `aliases` | none |
| `displayName` | `"Sticker"` |
| `accentLabel` | `String(localized: "Pink")` |
| `momentsLabel` | `String(localized: "Die-cut · halftone")` |
| `typography` | `ThemeTypography(design: .rounded, customFamily: nil, headlineFollowsPack: true)` |
| `avatar` | `.dot` (required by S1) |
| `corners` | `.round` |
| `motion` | `.lively` |
| `glow` | `.off` |
| `colorScheme` | `.light` |
| `twinId` | none |
| `moments` | `[]` |
| `backdrop` | `.stickerHalftone`, id `"sticker-halftone"` |
| `creature` | `.stickerFlower`, id `"sticker-flower"`, label `String(localized: "Flower")` |

Arial Rounded MT Bold was tried and refused: one weight, no Vietnamese, no "·". System rounded has the ladder and the coverage. With glow off the pack runs no creature timeline except the needs-you bob, and has no wake glow.

### 6.2 Palette

```swift
var palette = ThemePalette.light(
    ground: hex(211, 232, 255),         // #D3E8FF, sky
    well: hex(246, 250, 255),           // #F6FAFF, label white: lighter than the ground
    inkPrimary: hex(26, 16, 51),        // #1A1033
    inkSecondary: hex(71, 60, 107),     // #473C6B
    inkDim: hex(111, 122, 174),         // #6F7AAE, shapes: the resting flower
    inkDimText: hex(90, 80, 127),       // #5A507F
    slateDeep: hex(169, 188, 221),      // #A9BCDD, the asleep dot; the ink outline carries its contrast
    alive: hex(255, 61, 174),           // #FF3DAE, fills and the band
    aliveInk: hex(140, 16, 123),        // #8C107B, text: 49.5 degrees from fault
    needsYouInk: hex(110, 68, 0),       // #6E4400
    fault: hex(152, 21, 26),            // #98151A
    band: ThemePack.night.palette
)
// Set after the seed. Night's deep slate is under 3:1 on black, and the asleep flower has no ring on the band.
palette.bandSlateDeep = hex(90, 98, 134)   // #5A6286
```

The status inks are darker than Linen's (#784B00, #A7191F) because this pack's Increase Contrast well is darker against them; each holds 4.5:1 there.

Every role after the seed and the edit:

| Role | Hex | Role | Hex |
|---|---|---|---|
| `bandBlack` | #000000 | `bandInk` | #E6E8F2 (Night's) |
| `ground`, `panelTop`, `panelMid`, `panelBottom` | #D3E8FF | `bandInkSecondary` | #9EA6C7 (Night's) |
| `well` | #F6FAFF | `bandWell` | #161C36 (Night's) |
| `inkPrimary` | #1A1033 | `bandAlive` | #FF3DAE |
| `inkSecondary` | #473C6B | `bandNeedsYou` | #FFB454 |
| `inkDim` | #6F7AAE | `bandSlate` | #6D7499 (Night's) |
| `inkDimText` | #5A507F | `bandSlateDeep` | #5A6286 (edit) |
| `slateDeep` | #A9BCDD | `bandOnAccent` | #0A0D1A (Night's) |
| `aliveFill` | #FF3DAE | `bandFault` | #FF4C4C (Night's) |
| `aliveInk` | #8C107B | `planMode` | #1E6C68 |
| `needsYouFill` | #FFB454 | `acceptEdits` | #623BAE |
| `needsYouInk` | #6E4400 | `autoMode` | #473C6B |
| `fault` | #98151A | `bypassPermissions` | #A22545 |
| `onAccent`, `avatarRing` | #1A1033 | `gitBranch` / `pullRequest` | #1E6582 / #1A6C50 |
| `onBubble`, `promptBubbleInk` | #E6E8F2 | `bubbleLink` / `green` | #0D5969 / #256937 |
| `promptBubbleFill` | #0062CC | `chipWarm` / `chipBlue` | #A22A45 / #2B56B2 |
| `iMessageBlue` | #007AFF | `chipScript` / `chipGreen` / `chipCyan` | #4E6719 / #256937 / #1A6579 |
| `panelTopLocation` | nil | | |

Panel contrast, WCAG 2:

| Role | On ground | On well | Floor |
|---|---|---|---|
| `inkPrimary` #1A1033 | 14.37 | 17.19 | 4.5 |
| `inkSecondary` #473C6B | 7.88 | 9.42 | 4.5 |
| `inkDimText` #5A507F | 5.80 | 6.94 | 4.5 |
| `aliveInk` #8C107B | 6.77 | 8.09 | 4.5 |
| `needsYouInk` #6E4400 | 6.73 | 8.05 | 4.5 |
| `fault` #98151A | 6.82 | 8.15 | 4.5 |
| `inkDim` #6F7AAE (shape) | 3.30 | 3.95 | 3.0 |
| `avatarRing` #1A1033 (carries every body) | 14.37 | 17.19 | 3.0 |
| `aliveFill` #FF3DAE (ringed fill) | 2.57 | 3.07 | carried by the ring |
| `needsYouFill` #FFB454 (ringed fill) | 1.41 | 1.68 | carried by the ring |
| `slateDeep` #A9BCDD (ringed fill) | 1.53 | 1.83 | carried by the ring |

Band contrast on #000000:

| Role | Ratio | Floor |
|---|---|---|
| `bandInk` #E6E8F2 | 17.20 | 4.5 |
| `bandInkSecondary` #9EA6C7 | 8.72 | 4.5 |
| `bandAlive` #FF3DAE | 6.53 | 3.0 |
| `bandNeedsYou` #FFB454 | 11.91 | 3.0 |
| `bandFault` #FF4C4C | 6.41 | 3.0 |
| `bandSlate` #6D7499 | 4.61 | 3.0 |
| `bandSlateDeep` #5A6286 | 3.53 | 3.0 (this spec's rule) |
| header icon | 7.32 | 3.0 |

Prompt bubble ink on its fill 4.75. Worst secondary tone on ground: `planMode` 4.96. Well over ground 1.20, secondary over dim text 1.36. On the pack's own wash: alive chip 6.68, approve pill 5.90, fault chip 6.72, green 5.29. Alive text against fault text: equal luminance (1.01), hue gap 49.5°, OKLab 15.2: told apart by hue and by the word. Fault is 2.3° from red and 36.0° from amber; `bandFault` 0.0° and 33.7°. Lowest text-ink saturation: `bandInk`, 0.05. Contract loop: 452 cases pass; the lowest alive ink on a well is 4.61 (Orchid accent on the Fog well preset).

Customize rows: Alive offers Lime, Mint, Lilac, Orchid; Failed offers Lime, Mint, Glacier, Lilac, Coral, Mist; Resting offers Lime, Mint, Glacier, Lilac; Asleep adds Mist.

### 6.3 Creature: Flower

A six-petal flower: a centre disc and six discs around it, all the same radius. With `s` the size:

| | |
|---|---|
| `reach` | `max(1, round(0.09 x s))`: the shadow's offset |
| `lifted` | working or needs you |
| `drop` | `reach` when lifted, else 0 |
| `edge` | the outline's width: 0 when `outline` is nil; else 1pt under 20pt, 1.5pt from 20pt |
| `outer` | `(s - reach) / 2`: the sticker's radius with its outline. Constant across moods, so the body does not change size when it lifts |
| Centre | `((s - drop) / 2, (s - drop) / 2)`: lifting moves the body up and left by half the offset |
| Petal radius | `(outer - edge) / 2`; petals at 60° steps starting straight up, their centres one petal radius out |
| Asleep body | one disc of radius `outer x 0.6 - edge`, no petals, no eyes |

Drawn back to front, each a flat fill:

1. **Shadow**, only when lifted: the silhouette grown by `edge` and moved by `(drop, drop)`, in `outline`, or in the body colour at 45% when `outline` is nil.
2. **Outline**, only when `outline` is not nil: the silhouette grown by `edge`, in `outline`.
3. **Body**: the silhouette in `color`.
4. **Eyes**, except asleep: two rounded rects in `ink`, `0.2 x outer` wide, centred at `x = ±0.3 x outer`, `y = -0.02 x outer` from the centre. Open (lifted): `0.38 x outer` tall. Shut (idle): `max(1, 0.09 x outer)` tall.

| Mood | Panel (outline is the ink) | Band (outline nil) |
|---|---|---|
| Working | pink flower, ink outline, hard ink shadow, eyes open | pink flower, shadow in pink at 45%, eyes open |
| Needs you | the same in amber | the same in amber, shadow in amber at 45% |
| Idle | flat slate-blue flower, ink outline, eyes shut | flat slate flower, eyes shut |
| Asleep | small pale dot with an ink outline | small slate dot |

- Needs you differs from working by the host's badge, pop and bob, as in the glow and orb styles; the flower itself changes only colour. The badge, centred on the frame's top right corner, overlaps the upper right petal by about a point, less than it overlaps an orb, and clears both eyes. Working, idle and asleep differ by shape with one colour.
- The whole drawing, shadow included, stays inside `s x s`: at 15pt the offset is 1pt and the body is 14pt across.
- **No animation.** It never reads `phase`. Lively motion acts on the host's pop and bob only.
- **Cost.** One `Canvas`, three fills of seven discs, two rounded rects. No timeline.
- **Rendered check.** At 12 to 34pt the outline, shadow and eyes hold. At 6pt it is an outlined dot.

### 6.4 Backdrop: halftone

A static dot screen, densest under the right ear and gone by the far corner, in one `Canvas`, drawn once.

- **Colour**: the opaque `mix(ground, well, 0.7)` = #EBF5FF, 1.14:1 over the ground. Lighter than the ground, so every dark ink gains contrast over a dot.
- **Grid**: 14pt pitch, rows `14 x 0.866` apart, odd rows shifted by half a pitch. First row at `y = 7`, first column at `x = 7` (even rows) or `x = 14` (odd rows).
- **Radius** at `(x, y)`: `5.2 x max(0, 1 - hypot(W - x, y) / (0.85 x W)) ^ 1.1`, where `W` is the backdrop's width. Drawn when 0.5 or more. Largest at the top right corner (5.2pt); the last dot falls about `0.75 x W` from that corner, so the left quarter of the panel is plain page.

| | |
|---|---|
| Clock | none. `ctx.animates` is not read |
| Reduce Motion, Still | unchanged |
| Increase Contrast | no backdrop |
| Strongest pixel | #EBF5FF, 1.14:1 over the ground |
| Worst ink over it | `inkDimText` over the bare ground: 5.71 real, 6.01 through the test as built. Floor 4.5 |

### 6.5 Increase Contrast

Palette: well #C1C2CE (1.41 against ground), `inkSecondary` #2C2249 (11.73 on ground, 8.31 on the lifted well), `inkDimText` #3A3059 (9.59, 6.79), avatar ring #1A1033. Status inks on the lifted well: alive 4.79, needs-you 4.77, fault 4.83. The backdrop is gone. The flower does not change: it already has its outline.

Expected, and not a defect: the Increase Contrast well is darker than the ground, where the normal well is lighter. `increasedContrast()` moves a well toward the ink, and the test wants more separation (1.20 becomes 1.41). The label-white material gives way to contrast.

### 6.6 Rules bent, and what polices them

- **"The only lift is light."** A lifted sticker throws a hard offset shadow, which is elevation by a flat shape. Daylight's needs-you lift, with its ink shadow on the baseline, is the precedent. The shadow is a second flat fill inside the creature frame, which §2.3 allows by name. Held by `ThemeCreatureTests` (nothing outside `size x size`, the band black around it) and by the lane guard (no `.shadow(`, no `.blur(`).
- **"Don't draw glow as a halo ring or outline."** The ink outline is a body outline in a pack whose glow is off, as Daylight's and Linen's ink rings are. No glow is drawn at all.
- **Wells lighter than the ground.** Surfaces still separate by tone, in the other direction. Held by the contract loop (inks on ground and well) and `testLightPackInksHoldOnTheirOwnWash`.
- **"Serif for headlines."** `headlineFollowsPack` puts headlines in rounded.
- **The panel is not die-cut.** Rows, wells and buttons get no outlines or hard shadows: that needs the refused surface hook. The world is carried by the creature, the label-white wells, the page colour and the dot screen.

Owner rules, all kept: the alive fill is 50.2° from Claude orange, the nearest provider hue, 68.7° from amber and 32.7° from its fault; fault is red; the band is #000000 with Night's inks; no ink is white or grey.

### 6.7 DESIGN.md text

Signature Moments bullet:

> - **Sticker:** die-cut (a flower sticker with an ink outline is peeled up on a hard offset shadow while it works or needs you, and lies flat with its eyes shut at rest; asleep it is a small blank dot); halftone (a static screen of label-white dots fading out from the top right corner; off under Increase Contrast).

Pack subsection:

> ### Sticker
> A sticker sheet on a sky-blue page, after Refero's Slush style: sky ground (#D3E8FF), label-white wells that are lighter than the ground (#F6FAFF), ink #1A1033, hot pink for alive (#FF3DAE, 325.1°) with the deeper #8C107B for alive text, needs-you text #6E4400 and fault #98151A, each 4.5:1 on the Increase Contrast well. The band keeps Night's inks. System rounded in headlines too, round corners, lively motion, no glow. Its creature is the Flower, a pack creature: the hard offset shadow under a lifted sticker is its exception to "the only lift is light", inside the creature's own frame. Under Increase Contrast the well turns darker than the ground. No twin.

Append to the Provider Hue Rule sentence: "Sticker uses pink, 325.1°, 17.2° from orchid and told from it by saturation."

### 6.8 Acceptance

| Render | The reviewer should see |
|---|---|
| Card | On the black band, three flowers at 14pt, no glow: hot pink with open eyes and a dim pink shadow at the lower right; amber the same, with the "!" badge touching its upper right petal; slate with shut eyes and no shadow. Below, rounded type on sky blue, round corners, "Die-cut · halftone" untruncated. Beside Linen's card the pink must read as a different colour from orchid, not a stronger orchid |
| Ink sheet `sticker.png` | Six inks on a near-white well that is lighter than the page; a blue bubble chip with pale ink; contrast list matching the ground column of section 6.2 to the sheet's one decimal; alive and fault inks told apart as magenta and red |
| `sticker-ic.png` | The well is now a grey-lilac darker than the page; text darker. No dots |
| `sticker-notch.png` | Flat slate flowers with shut eyes on pure black, no outline, no shadow |
| `sticker-ground.png` | Rows 0 to 35 pure black. Below: sky blue with pale dots, largest at the top right and shrinking away from that corner. In this 320 x 200 frame the last dots are about a quarter of the width in from the left along the top and near mid-width along the bottom; the lower left is plain |
| Twice-rendered | `same` exits 0 |

Tests that must pass: the list in section 4.8, plus `ThemeTests.testLightPackInksHoldOnTheirOwnWash`, `ChartPaletteTests.testLightPacksKeepEveryChartShadeAtThreeToOne` and `ThemePackRegistryTests.testLightPacksDeclareTheLightScheme`, with `ThemePackStickerTests` as the new file.

## 7. Reference code

This compiles against stubs with plug-spec's §2.2 and §2.3 signatures and produced every render and measurement above. Each builder copies its own part into its pack file and marks the declarations `private`.

### 7.1 Phosphor

```swift
private enum PhosphorSprite {
    static let walkA = [".#...#.", ".#####.", "#######", "##.#.##", "#######", ".#####.", ".#...#."]
    static let walkB = [".#...#.", ".#####.", "#######", "##.#.##", "#######", ".#####.", "#.....#"]
    static let armsUp = ["#.....#", "#.###.#", "#######", "##.#.##", "#######", ".#####.", ".#...#."]
    static let hollow = [".......", ".......", ".#####.", "#.....#", "#.....#", "#.....#", ".#####."]
    static let cursor = [".......", ".......", ".......", ".......", ".......", ".......", ".#####."]

    static func rows(mood: PetMood, phase: Double) -> [String] {
        switch mood {
        case .working: Int(phase / 0.5) % 2 == 0 ? walkA : walkB
        case .needsYou: armsUp
        case .idle: hollow
        case .asleep: cursor
        }
    }
}

private extension ThemeCreature {
    /// A 7 x 7 pixel sprite on half-point cells: it walks while working, raises its arms when it needs you,
    /// is a hollow block at rest and an underscore cursor asleep.
    static let phosphorSprite = ThemeCreature(id: "phosphor-sprite", label: String(localized: "Sprite")) { ctx in
        Canvas { context, _ in
            // Half-point cells land on whole pixels at 2x. Below 10.5pt (the 6pt Planner dot) the grid just scales.
            let cell = ctx.size >= 10.5 ? (ctx.size / 7 * 2).rounded(.down) / 2 : ctx.size / 7
            let origin = ((ctx.size - cell * 7) / 2 * 2).rounded(.down) / 2
            var lit = Path()
            for (y, row) in PhosphorSprite.rows(mood: ctx.mood, phase: ctx.phase).enumerated() {
                for (x, mark) in row.enumerated() where mark == "#" {
                    lit.addRect(CGRect(x: origin + CGFloat(x) * cell, y: origin + CGFloat(y) * cell, width: cell, height: cell))
                }
            }
            context.fill(lit, with: .color(ctx.color))
        }
        .frame(width: ctx.size, height: ctx.size)
    }
}

private extension ThemeEffect {
    /// A tube: raster lines of the alive colour, corners falling off to the band's black, and one slow refresh bar.
    static let phosphorRaster = ThemeEffect(id: "phosphor-raster") { ctx in
        let p = ctx.theme.palette
        let line = ThemePalette.mix(p.ground, p.aliveFill, 0.07)
        ZStack(alignment: .top) {
            Canvas { context, size in
                var lines = Path()
                for y in stride(from: 0, to: size.height, by: 3) {
                    lines.addRect(CGRect(x: 0, y: y, width: size.width, height: 1))
                }
                context.fill(lines, with: .color(line))
            }
            GeometryReader { geo in
                let reach = max(geo.size.width, geo.size.height)
                RadialGradient(colors: [.clear, p.bandBlack.opacity(0.5)], center: .center, startRadius: reach * 0.3, endRadius: reach * 0.72)
            }
            TimelineView(.animation(minimumInterval: 1.0 / 12, paused: !ctx.animates)) { timeline in
                GeometryReader { geo in
                    let bar: CGFloat = 64
                    let t = ctx.animates ? timeline.date.timeIntervalSinceReferenceDate : 0
                    let y = ctx.animates
                        ? CGFloat(t.truncatingRemainder(dividingBy: 9) / 9) * (geo.size.height + bar) - bar
                        : geo.size.height * 0.3 - bar / 2
                    LinearGradient(colors: [.clear, p.aliveFill.opacity(0.03), .clear], startPoint: .top, endPoint: .bottom)
                        .frame(height: bar)
                        .offset(y: y)
                }
            }
        }
    }
}
```

### 7.2 Constellation

```swift
private enum ConstellationField {
    /// u, v: resting place as a share of the backdrop. r: circumradius in points. level: share of the alive colour.
    /// turn: resting rotation in degrees. period: seconds per drift loop. spin: seconds per full turn.
    struct Star {
        let u, v, r, level, turn, period, spin: Double
    }

    static let stars: [Star] = [
        Star(u: 0.08, v: 0.14, r: 9, level: 0.12, turn: 12, period: 52, spin: 140),
        Star(u: 0.24, v: 0.34, r: 5, level: 0.16, turn: 40, period: 61, spin: -110),
        Star(u: 0.40, v: 0.10, r: 4, level: 0.16, turn: 75, period: 47, spin: 95),
        Star(u: 0.56, v: 0.30, r: 13, level: 0.10, turn: 8, period: 73, spin: -180),
        Star(u: 0.74, v: 0.12, r: 6, level: 0.145, turn: 55, period: 58, spin: 120),
        Star(u: 0.92, v: 0.28, r: 4, level: 0.16, turn: 20, period: 44, spin: -90),
        Star(u: 0.14, v: 0.62, r: 6, level: 0.145, turn: 33, period: 66, spin: 130),
        Star(u: 0.34, v: 0.80, r: 11, level: 0.10, turn: 64, period: 70, spin: -160),
        Star(u: 0.52, v: 0.62, r: 4, level: 0.16, turn: 5, period: 49, spin: 100),
        Star(u: 0.70, v: 0.78, r: 5, level: 0.16, turn: 48, period: 55, spin: -120),
        Star(u: 0.86, v: 0.58, r: 9, level: 0.12, turn: 27, period: 63, spin: 150),
        Star(u: 0.95, v: 0.90, r: 4, level: 0.145, turn: 70, period: 46, spin: -100),
        Star(u: 0.05, v: 0.90, r: 4, level: 0.145, turn: 15, period: 51, spin: 115),
        Star(u: 0.64, v: 0.50, r: 3, level: 0.16, turn: 58, period: 43, spin: -85),
    ]

    /// Hairlines between neighbours: two short chains, as on a star chart.
    static let links: [(Int, Int)] = [(0, 1), (1, 2), (2, 3), (3, 4), (4, 5), (6, 7), (7, 8), (8, 9), (9, 10)]

    static func place(_ star: Star, at t: Double, in size: CGSize) -> CGPoint {
        let a = 2 * Double.pi * (t / star.period + star.turn / 360)
        return CGPoint(x: star.u * size.width + 6 * sin(a), y: star.v * size.height + 4 * cos(a / 1.3))
    }

    static func triangle(_ star: Star, at centre: CGPoint, t: Double) -> Path {
        var path = Path()
        for corner in 0..<3 {
            let a = (star.turn + 360 * t / star.spin + Double(corner) * 120 - 90) * .pi / 180
            let point = CGPoint(x: centre.x + star.r * cos(a), y: centre.y + star.r * sin(a))
            if corner == 0 { path.move(to: point) } else { path.addLine(to: point) }
        }
        path.closeSubpath()
        return path
    }
}

private extension ThemeCreature {
    /// A triangle drawn in line: a lit core while working, line only at rest, smaller asleep.
    /// The one filled shape in the pack is the agent that needs you.
    static let constellationTriangle = ThemeCreature(id: "constellation-triangle", label: String(localized: "Triangle")) { ctx in
        Canvas { context, _ in
            let s = ctx.size
            let scale: CGFloat = ctx.mood == .asleep ? 0.6 : 1
            let r = 0.46 * s * scale
            let centre = CGPoint(x: s / 2, y: 0.86 * s - r / 2)
            let line = max(1.25, 0.085 * s) * (ctx.outline == nil ? 1 : 1.25)
            func triangle(_ radius: CGFloat) -> Path {
                var path = Path()
                for corner in 0..<3 {
                    let a = (Double(corner) * 120 - 90) * .pi / 180
                    let point = CGPoint(x: centre.x + radius * cos(a), y: centre.y + radius * sin(a))
                    if corner == 0 { path.move(to: point) } else { path.addLine(to: point) }
                }
                path.closeSubpath()
                return path
            }
            if ctx.mood == .needsYou {
                context.fill(triangle(r), with: .color(ctx.color))
            } else {
                context.stroke(triangle(r - line), with: .color(ctx.color), style: StrokeStyle(lineWidth: line, lineJoin: .round))
            }
            if ctx.mood == .working {
                let core = (0.085 + 0.025 * sin(2 * .pi * ctx.phase / 2.4)) * s
                context.fill(Path(ellipseIn: CGRect(x: centre.x - core, y: centre.y - core, width: core * 2, height: core * 2)), with: .color(ctx.color))
            }
        }
        .frame(width: ctx.size, height: ctx.size)
    }
}

private extension ThemeEffect {
    /// Line triangles adrift, joined by hairlines. Every colour is opaque, so a crossing is never brighter than its brightest line.
    static let constellationDrift = ThemeEffect(id: "constellation-drift") { ctx in
        let p = ctx.theme.palette
        TimelineView(.animation(minimumInterval: 1.0 / 8, paused: !ctx.animates)) { timeline in
            Canvas { context, size in
                let t = ctx.animates ? timeline.date.timeIntervalSinceReferenceDate : 0
                let stars = ConstellationField.stars
                let places = stars.map { ConstellationField.place($0, at: t, in: size) }
                var chain = Path()
                for (a, b) in ConstellationField.links {
                    chain.move(to: places[a])
                    chain.addLine(to: places[b])
                }
                context.stroke(chain, with: .color(ThemePalette.mix(p.ground, p.aliveFill, 0.07)), lineWidth: 1)
                for (star, place) in zip(stars, places) {
                    context.stroke(
                        ConstellationField.triangle(star, at: place, t: t),
                        with: .color(ThemePalette.mix(p.ground, p.aliveFill, star.level)),
                        style: StrokeStyle(lineWidth: 1, lineJoin: .round)
                    )
                }
            }
        }
    }
}
```

### 7.3 Sticker

```swift
private extension ThemeCreature {
    /// A die-cut flower with a face. Working and needs-you are lifted off the sheet on a hard offset shadow;
    /// at rest it lies flat with its eyes shut; asleep it is a small blank dot.
    static let stickerFlower = ThemeCreature(id: "sticker-flower", label: String(localized: "Flower")) { ctx in
        Canvas { context, _ in
            let s = ctx.size
            let reach = max(1, (0.09 * s).rounded())                     // the shadow's offset when lifted
            let lifted = ctx.mood == .working || ctx.mood == .needsYou
            let drop: CGFloat = lifted ? reach : 0
            let edge: CGFloat = ctx.outline == nil ? 0 : (s < 20 ? 1 : 1.5)
            let outer = (s - reach) / 2                                   // the sticker's radius, outline included
            let centre = CGPoint(x: (s - drop) / 2, y: (s - drop) / 2)
            /// The flower's silhouette, grown by `grow`, moved by `shift`.
            func shape(grow: CGFloat, shift: CGFloat) -> Path {
                var path = Path()
                let c = CGPoint(x: centre.x + shift, y: centre.y + shift)
                func disc(_ at: CGPoint, _ radius: CGFloat) {
                    path.addEllipse(in: CGRect(x: at.x - radius, y: at.y - radius, width: radius * 2, height: radius * 2))
                }
                if ctx.mood == .asleep {
                    disc(c, outer * 0.6 - edge + grow)
                } else {
                    let petal = (outer - edge) / 2
                    disc(c, petal + grow)
                    for k in 0..<6 {
                        let a = (Double(k) * 60 - 90) * .pi / 180
                        disc(CGPoint(x: c.x + petal * cos(a), y: c.y + petal * sin(a)), petal + grow)
                    }
                }
                return path
            }
            if lifted {
                context.fill(shape(grow: edge, shift: drop), with: .color(ctx.outline ?? ctx.color.opacity(0.45)))
            }
            if let outline = ctx.outline {
                context.fill(shape(grow: edge, shift: 0), with: .color(outline))
            }
            context.fill(shape(grow: 0, shift: 0), with: .color(ctx.color))
            if ctx.mood != .asleep {
                let open = lifted
                let w = 0.2 * outer, h = open ? 0.38 * outer : max(1, 0.09 * outer)
                for side in [-1.0, 1.0] {
                    let eye = CGRect(x: centre.x + side * 0.3 * outer - w / 2, y: centre.y - 0.02 * outer - h / 2, width: w, height: h)
                    context.fill(Path(roundedRect: eye, cornerRadius: min(w, h) / 2), with: .color(ctx.ink))
                }
            }
        }
        .frame(width: ctx.size, height: ctx.size)
    }
}

private extension ThemeEffect {
    /// Halftone dots in the label white, densest under the right ear and gone by the far corner. Drawn once.
    static let stickerHalftone = ThemeEffect(id: "sticker-halftone") { ctx in
        let p = ctx.theme.palette
        let dot = ThemePalette.mix(p.ground, p.well, 0.7)
        Canvas { context, size in
            let pitch: CGFloat = 14
            var dots = Path()
            var row = 0
            var y = pitch / 2
            while y < size.height + pitch {
                var x = row % 2 == 0 ? pitch / 2 : pitch
                while x < size.width + pitch {
                    let far = hypot(size.width - x, y) / (size.width * 0.85)
                    let radius = 5.2 * pow(max(0, 1 - far), 1.1)
                    if radius >= 0.5 {
                        dots.addEllipse(in: CGRect(x: x - radius, y: y - radius, width: radius * 2, height: radius * 2))
                    }
                    x += pitch
                }
                y += pitch * 0.866
                row += 1
            }
            context.fill(dots, with: .color(dot))
        }
    }
}
```

### 7.4 The pack value

The same shape for all three; fields from the pack's section. `creature` goes wherever plug's S1 commit declares it in `ThemePack`.

```swift
import SwiftUI

extension ThemePack {
    /// Phosphor: a green-phosphor terminal tube. Green-black ground, every ink a tint of the one green, a pixel sprite, raster lines.
    static let phosphor: ThemePack = {
        func hex(_ r: Double, _ g: Double, _ b: Double) -> Color { Color(red: r / 255.0, green: g / 255.0, blue: b / 255.0) }
        var palette = ThemePalette.dark(/* section 4.2 */)
        palette.planMode = palette.inkSecondary
        palette.gitBranch = palette.inkSecondary
        palette.pullRequest = palette.inkSecondary
        palette.promptBubbleFill = palette.well

        return ThemePack(
            id: "phosphor",
            displayName: "Phosphor",
            accentLabel: String(localized: "Green"),
            momentsLabel: String(localized: "Raster · warm-up"),
            palette: palette,
            typography: ThemeTypography(design: .monospaced, customFamily: nil, headlineFollowsPack: true),
            avatar: .dot,
            corners: .round,
            motion: .calm,
            glow: .bright,
            colorScheme: nil,
            moments: [.glowReveal],
            backdrop: .phosphorRaster,
            creature: .phosphorSprite
        )
    }()
}
```

## 8. For the reviewer

Judge on the four renders per pack and on `all-cards.png`. Three things no test covers:

1. **Distinct alive colours.** In `all-cards.png`: Phosphor's green against Fern's sage and a Mint-accented Night; Constellation's violet against Velvet's orchid; Sticker's pink against Linen's orchid. Section 1.3 has the measured gaps and the one honest shortfall.
2. **Distinct worlds.** Phosphor against Lab (section 4). Sticker against Daylight: both are light with ringed creatures, but Daylight is lime orbs on near-white with serif headlines.
3. **Backdrops stay backdrops.** In each `-ground.png` the texture must be found on a second look, not the first. The levels are at their tested ceiling for the two dark packs; the reviewer may ask for less, not more.

What a render cannot show: animated frames (the walking feet, the breathing core, the refresh bar, the drift), the glow reveal and the wake glow. The still frames are the resting frames named in sections 4 to 6.

Levers, if the reviewer wants a change. Each is one value, with the range already verified:

| Lever | Now | Safe range | Effect |
|---|---|---|---|
| Phosphor line level | 0.07 | 0.04 to 0.07 | fainter raster |
| Phosphor bar opacity | 3% | 0 to 3% | 0 removes the only moving part |
| Constellation star levels | 0.10 to 0.16 | scale all down together | fainter chart |
| Sticker dot mix | 0.7 | 0.4 to 1.0 (1.0 is the well colour, 1.20:1) | fainter or stronger dots; always safe, the dots are lighter than the ground |
| Any moments label | section 3.4 | 22 characters for Phosphor | card text |
