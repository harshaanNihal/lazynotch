# Plug spec: a theme is one file and one registry line

Swarm themes2-d696, author: architect. Base: `planner` at `a1da0b3` (0.21.0). Implementer: `plug`.
Paths are relative to `../lazynotch`. App sources are `lazynotch/lazynotch/`, tests are `lazynotch/Tests/`.
Both folders are Xcode synchronized groups, so a new `.swift` file needs no project edit.

Build settings that shape the types below (`project.pbxproj`): `SWIFT_VERSION = 5.0`, `SWIFT_DEFAULT_ACTOR_ISOLATION = MainActor`, `SWIFT_APPROACHABLE_CONCURRENCY = YES`. The types in section 1 were typechecked standalone under those flags with Swift 6.4.

What was verified and what was not:

| Claim | Status |
|---|---|
| `ThemeMoments`, `ThemeEffect`, `PanelGround`, `.paperGrain` and the template's effects compile under the project's isolation settings | Typechecked in scratch files with stub palettes, not in the app target |
| `pack_ids` in M7 prints ids in registry order | Run with macOS bash 3.2 against a simulated multi-line registry and three pack files |
| Cause of the non-deterministic previews (section 4, M0a) | Read from the code, not reproduced. 18 of the lead's 19 differing files are explained, one is not |
| `.dark(...)` and `.light(...)` rebuild Velvet, Fern, Neo Mirai and Linen | Read role by role. The M5 proof tests decide |
| Fern and Linen grain pass the new backdrop legibility test | Hand arithmetic (worst case Linen dim text, about 4.95:1). The M4 test decides |
| The 0.03 saturation floor for text inks passes six legacy packs | Hand arithmetic (lowest is #F2E8F3 at 0.045). The M6 test decides |

---

## 1. Target shape

### 1.1 What one pack file declares

`lazynotch/lazynotch/Theme/Packs/ThemePack+<Name>.swift` holds `extension ThemePack { static let <name>: ThemePack }` and nothing shared.

| Field | Type | Today it lives in |
|---|---|---|
| `id` | `String` | pack literal |
| `aliases` | `[String]` | the `switch` in `ThemePack.pack(id:)` |
| `displayName` | `String` (a proper noun, not localized, as today) | pack literal |
| `accentLabel` | `String` | `switch id` in `ThemeLabels.swift` |
| `momentsLabel` | `String` | `switch id` in `ThemeLabels.swift` |
| `palette` | `ThemePalette` | pack literal |
| `typography`, `avatar`, `corners`, `motion`, `glow`, `colorScheme` | unchanged | pack literal |
| `twinId` | `String?` | `ThemeTwins.pairs` |
| `moments` | `ThemeMoments` | id checks in `CreatureSignature`, `NotchNeedsYouLeak`, `FlockMoments`, `NeoRail` |
| `backdrop` | `ThemeEffect?` | id check in `FernPaperGrain` |

Not a pack field, on purpose: the provider-hue exemption. It stays a frozen list in `ThemeContractTests` (section 6). A flag in the pack file would let a new pack exempt itself, and the list is closed to new packs anyway. This deviates from the lead's field list.

### 1.2 Types

`Theme/ThemePacks.swift` (after the six packs move out it holds only this, the registry and `ResolvedTheme`):

```swift
struct ThemePack: Identifiable, Equatable, Sendable {
    let id: String
    /// Other ids `pack(id:)` accepts: old stored ids and `NOTCHDECK_THEME` shorthands. Lowercase.
    var aliases: [String] = []
    let displayName: String
    /// What the pack's own alive colour is called, for the Accent row's "Default (...)".
    let accentLabel: String
    /// The moments the pack's world plays, in one line for its gallery card.
    let momentsLabel: String
    let palette: ThemePalette
    let typography: ThemeTypography
    let avatar: AvatarStyle
    let corners: CornerStyle
    let motion: MotionStyle
    let glow: GlowStyle
    let colorScheme: ColorScheme?
    /// The pack "Match system appearance" swaps this one with. Both halves name each other.
    var twinId: String? = nil
    var moments: ThemeMoments = []
    var backdrop: ThemeEffect? = nil
}
```

The defaulted fields are `var` so the memberwise init keeps them optional. `twinId` is a string because `daylight` already reads `ThemePack.night.palette`; a pack reference back would be a static-init cycle.

`Theme/ThemeTypes.swift`:

```swift
/// Built-in signature moments a pack turns on. Shared views read these; nothing switches on a pack id.
struct ThemeMoments: OptionSet, Sendable {
    let rawValue: Int
    /// The panel opens dark and uncovers the glows, needs-you first (Night, Velvet).
    static let glowReveal = ThemeMoments(rawValue: 1 << 0)
    /// Closed notch: a new needs-you leaks amber under the band (Night only).
    static let needsYouLeak = ThemeMoments(rawValue: 1 << 1)
    /// Flock strip: amber arcs spread once under a new needs-you (Fern only).
    static let rakedArcs = ThemeMoments(rawValue: 1 << 2)
    /// Flock strip: a needs-you creature leaves a soft shadow on the baseline (Daylight only).
    static let liftShadow = ThemeMoments(rawValue: 1 << 3)
    /// Feed rows hang on one spine with ring markers (Neo Mirai only).
    static let feedRail = ThemeMoments(rawValue: 1 << 4)
}
```

`ResolvedTheme` gains two defaulted fields, so `ResolvedTheme(packId: "t", ...)` in `ThemeTests` still compiles:

```swift
    var moments: ThemeMoments = []
    var backdrop: ThemeEffect? = nil
```

and `resolve(pack:overrides:increaseContrast:)` passes `moments: pack.moments, backdrop: increaseContrast ? nil : pack.backdrop`. That line is the one place Increase Contrast removes textures, for every pack.

### 1.3 Registry

In `Theme/ThemePacks.swift`, one pack per line (section 3 explains why):

```swift
extension ThemePack {
    /// The registry, in gallery order. Night stays first: it is the fallback pack.
    static let allPacks: [ThemePack] = [
        .night,
        .daylight,
        .minimalMono,
        .neoMirai,
        .lab,
        .fern,
        .velvet,
        .linen,
    ]

    static func pack(id: String) -> ThemePack? {
        let key = id.lowercased()
        return allPacks.first { $0.id == key || $0.aliases.contains(key) }
    }
}
```

`Theme/ThemeTwins.swift` keeps its two functions, so no call site changes, and loses `pairs`:

```swift
enum ThemeTwins {
    static func twin(of pack: ThemePack) -> ThemePack? { pack.twinId.flatMap(ThemePack.pack(id:)) }
    static func isLight(_ pack: ThemePack) -> Bool { pack.colorScheme == .light }
}
```

### 1.4 Signature views read pack fields

| Today | After |
|---|---|
| `CreatureSignature.revealsGlow(packId:glow:motion:)` | `static func revealsGlow(_ theme: ResolvedTheme) -> Bool { theme.moments.contains(.glowReveal) && theme.glow != .off && theme.motion != .still }`. Caller: `ExpandedPanelView.revealsFlockGlow` |
| `NotchNeedsYouLeak.isEnabled(_:)` | same signature, body `theme.moments.contains(.needsYouLeak) && theme.glow != .off` |
| `FlockMoment.rakes(from:to:packId:)` | `rakes(from:to:moments:)`, body `moments.contains(.rakedArcs) && old != .needsYou && new == .needsYou`. Caller: `FlockStrip.moodsChanged` passes `resolved.moments` |
| `FlockMoment.liftsShadow(packId:)` | deleted. `FlockStrip` reads `resolved.moments.contains(.liftShadow)` |
| `NeoRail.isEnabled` | same signature, body `ThemeStore.shared.resolved.moments.contains(.feedRail)` |
| `FernPaperGrain.isEnabled(_:)` and `FernPaperGrainView` | deleted. The grain is `ThemeEffect.paperGrain`, hosted by `PanelGround` (section 2) |
| `accentLabel`, `momentsLabel` in `ThemeLabels.swift` | deleted. They are stored fields |

Creature drifts and beats are gated by avatar style, not by pack, and stay as they are.

### 1.5 The eight packs after migration

| Pack file | `aliases` | `accentLabel` | `momentsLabel` | `twinId` | `moments` | `backdrop` |
|---|---|---|---|---|---|---|
| `ThemePack+Night` | | Lime | Relit · light under the door | `daylight` | `[.glowReveal, .needsYouLeak]` | |
| `ThemePack+Daylight` | | Lime | Lift and shadow | `night` | `[.liftShadow]` | |
| `ThemePack+MinimalMono` | `minimalmono`, `mono` | Lime | No signature moments | | | |
| `ThemePack+NeoMirai` | `neomirai` | Gold | Horizon · sunrise · agenda rail | | `[.feedRail]` | |
| `ThemePack+Lab` | `research-lab` | Sky | Split-flap · scan line | | | |
| `ThemePack+Fern` | `garden`, `paperman` | Sage | Leaf light · raked arcs | | `[.rakedArcs]` | `.paperGrain` |
| `ThemePack+Velvet` | | Orchid | Relit · slow reveal | `linen` | `[.glowReveal]` | |
| `ThemePack+Linen` | | Orchid | Leaf light · linen grain | `velvet` | | `.paperGrain` |

Labels are written `String(localized: "Lime")` in the pack file, with the exact strings above, which are the existing catalog keys.

---

## 2. Extension points for overdriven themes

### 2.1 What a pack can set with data alone

| Wanted | Field | Options |
|---|---|---|
| Colour world | `palette` | every `ThemePalette` role. New packs use the seeds in 2.4 |
| Type | `typography` | a system design, or a bundled family plus an optional data family and `headlineFollowsPack` |
| Creature | `avatar` | the five `AvatarStyle` cases, each with its own drift and beat |
| Shape, motion, glow | `corners`, `motion`, `glow` | three each |
| Built-in moments | `moments` | `.glowReveal` is shareable. The other four are exclusive to their pack (`decision.md` A1), and a test holds that |
| Light and dark pair | `twinId` | another pack's id |
| Texture and ambient motion in the panel | `backdrop` | a pack-supplied view, 2.2 |

Two of the Refero asks need nothing new:
- Ask 4 (alive is fill-only): `aliveFill` and `aliveInk` are already separate roles. The contract holds `aliveInk` to 4.5:1 and lets a pale fill be carried by `avatarRing`, as Daylight's lime is. `.light(...)` sets the ring.
- Ask 5 (monochrome secondary tones): the mode and git roles are per-pack `var`s. Mono and Lab already set them to `inkSecondary`. A pack sets shades after the seed call; `testSecondaryTonesAreReadableAndClearOfAmberInEveryPack` holds each to 4.5:1. Whether mode badges carry a glyph as well as a colour was not checked here.

### 2.2 Built now: the panel backdrop

The paper grain is the first user, so the slot is not speculative. New file `Views/Signatures/PanelGround.swift`:

```swift
/// What a pack effect is told. `animates` is false under Reduce Motion, the Still motion style, a hidden panel
/// and offscreen previews: draw the resting frame, with no clock.
struct ThemeEffectContext {
    let theme: ResolvedTheme
    let animates: Bool
}

/// A pack's own drawing in a slot a shared view hosts. Two effects are the same effect when their ids match.
struct ThemeEffect: Equatable, Sendable {
    let id: String
    let body: @MainActor @Sendable (ThemeEffectContext) -> AnyView

    init<V: View>(id: String, @ViewBuilder body: @escaping @MainActor @Sendable (ThemeEffectContext) -> V) {
        self.id = id
        self.body = { AnyView(body($0)) }
    }

    static func == (a: ThemeEffect, b: ThemeEffect) -> Bool { a.id == b.id }
}

/// The expanded panel's ground: the pack's field, then the pack's backdrop below the band.
struct PanelGround: View {
    let theme: ResolvedTheme
    let bandHeight: CGFloat
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.isAnimationPaused) private var isAnimationPaused

    var body: some View {
        ZStack(alignment: .top) {
            GeometryReader { proxy in
                theme.palette.panelBackground(bandHeight: bandHeight, panelHeight: proxy.size.height)
            }
            if let backdrop = theme.backdrop {
                let animates = !Motion.holds(theme.motion, reduceMotion: reduceMotion, isAnimationPaused: isAnimationPaused)
                backdrop.body(ThemeEffectContext(theme: theme, animates: animates))
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .clipped()                      // clip first, then pad: nothing reaches the band
                    .padding(.top, bandHeight)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
        }
    }
}
```

If the compiler objects to the hand-written `==` under MainActor default isolation in the app target, mark it `nonisolated`.

`NotchContentView`'s expanded background replaces its `GeometryReader { NightPalette.panelBackground(...) }` and the `FernPaperGrain` branch with `PanelGround(theme: ThemeStore.shared.resolved, bandHeight: expandedBandHeight)`. The `bandBlack` layer under it stays.

In `Views/Signatures/FernPaperGrain.swift`, `tile` and `makeTile` stay (`NotchSignatureTests` uses them) and the view becomes:

```swift
extension ThemeEffect {
    /// Fern and Linen: a faint paper-fibre grain. One tile, generated once; nothing runs per frame.
    static let paperGrain = ThemeEffect(id: "paper-grain") { _ in
        if let tile = FernPaperGrain.tile {
            Image(decorative: tile, scale: 1).resizable(resizingMode: .tile)
        }
    }
}
```

Limits of a backdrop, and what holds each one:

| Limit | Held by |
|---|---|
| Never draws on the band | `PanelGround` clips then pads; `testBackdropsLeaveTheBandAloneAndTheInksReadable` compares the band rows with and without the backdrop |
| Never costs text its contrast | the same test: every text ink keeps 4.5:1 over every backdrop pixel. On a dark ground that caps how far a pixel may lift above the ground (about 1.3:1 for a pack whose dim text sits near 6:1), far under the 3:1 a shape needs, so a backdrop cannot read as an amber, fault or provider signal. A pack buys more texture with stronger dim ink |
| Off under Increase Contrast | `ResolvedTheme.resolve` drops it |
| Reduce Motion, Still, hidden panel | the host computes `animates`; the only clock a pack file may use is `TimelineView(..., paused: !ctx.animates)`, and the phase is 0 when `animates` is false. The source guard bans `repeatForever` and `Timer` |
| Cheap | panel only (`PanelGround` exists only while expanded). The source guard bans `.blur(` and `.shadow(`; soft light is a `RadialGradient`. Animated backdrops run at 20 fps or less, the creature-drift ceiling |
| Colours come from the pack | the effect reads `ctx.theme.palette` ground, well, ink and alive roles. The source guard bans `ThemeStore.`, `NightPalette.` and `TerminalColors.` in pack files. Hard-coded colour literals in effect code are caught by review and the envelope above, not by a test |
| Animated frames | only the resting frame is tested. Animation may move or dim what the resting frame shows, never add brightness. Review holds this |

The gallery card does not draw the backdrop (it does not draw Fern's grain today). Showing it would change two existing cards, so it is an owner decision. Reviewers see backdrops in the harness's `<id>-ground.png`.

### 2.3 Designed, built on demand: the pack creature (slot S1)

Asks 1 and 2 (outline, die-cut chip, pixel grid, stroke glyph) are all "the creature looks different", including on the closed notch. Nothing built in the migration reaches the closed notch, so this slot carries the closed-notch limits.

**Owner and trigger:** `plug`, as one follow-up commit on `theme/plug`, only if `themes-spec.md` lists `creature` under slots needed. It must land before t1..t3 start, because builders may not edit `GlowPetView`. Lead: phase C waits on it.

Types (new file `Views/Signatures/PackCreature.swift`):

```swift
/// What a pack creature is told to draw. Colours arrive resolved: the renderer never chooses amber, fault or a band role.
struct ThemeCreatureContext {
    let mood: PetMood
    let size: CGFloat      // draw inside size x size
    let color: Color       // the mood's colour here; amber when it needs you
    let ink: Color         // marks on the body
    let outline: Color?    // the palette's avatar ring in the panel, nil on the band
    let surface: Color     // behind the creature: #000000 on the band, the ground in the panel
    let label: String?
    let phase: Double      // seconds; 0 while held still
}

struct ThemeCreature: Equatable, Sendable {
    let id: String
    /// Customize: "Default (<label>)".
    let label: String
    let body: @MainActor @Sendable (ThemeCreatureContext) -> AnyView
    // init and == as ThemeEffect
}
```

Shared edits, all in that one commit:

| Where | Edit |
|---|---|
| `ThemePack`, `ResolvedTheme` | `var creature: ThemeCreature? = nil` |
| `ResolvedTheme.resolve` | `creature: overrides.avatar == nil ? pack.creature : nil` |
| `ResolvedTheme.withAvatar` | also sets `creature = nil` |
| `GlowPet.pet(...)` | one branch after the mascot branch: `else if let creature = theme.creature { packCreature(creature, theme, at: t) }`. `packCreature` mirrors `mascotFace`: build the context from `mood.color(in:)` or `mood.bandColor(in:)`, then `.frame(width: size, height: size).clipped()` and the same glow `.shadow` |
| `ThemeOverrides.normalized(for:)` | `if pack.creature == nil, o.avatar == pack.avatar { o.avatar = nil }` |
| `ThemeCustomizeSection` | `defaultName: pack.creature?.label ?? pack.avatar.label`; offer every `AvatarStyle` when the pack has a creature |

A pack with a creature names `avatar: .dot`. The dot has no drift, no beat and no live eyes, so `GlowPet.animates` runs the timeline only for a glow or a needs-you bob: idle and asleep creatures with glow off run no timeline. The needs-you badge, bob and glow stay the host's.

Limits, and what holds each one (`ThemeCreatureTests`, looping `allPacks where creature != nil`, so every creature pack gets them free):

| Limit | Held by |
|---|---|
| Draws only inside the creature frame; the band stays #000000 around it | host `.clipped()`; test renders `GlowPet(onBand: true)` with glow off on black for working, idle and asleep and asserts every pixel outside the centred `size x size` square is #000000 |
| Cannot recolour amber or fault | the context carries the resolved `color`, not the palette |
| Mood reads by shape, not only colour | test calls `body` for working, idle and asleep with one identical `color` and asserts the three bitmaps differ |
| No clock of its own | the renderer is a function of the context. `phase` is 0 when still, so two renders match. Frame rate is `GlowPet.frameInterval`, unchanged (15 fps on the band at most) |
| Cheap on the closed notch | flat shapes and strokes only. `.blur(` and `.shadow(` are banned in pack files; a hard offset shadow is a second flat shape |
| The user's Avatar pick wins | `resolve` drops the creature when `overrides.avatar` is set; a mascot still replaces it |

### 2.4 Palette seeds for new packs

New file `Theme/ThemePalette+Seeds.swift`. Amber, the black band and the provider tones are not parameters, and the provider roles are `let`, so a pack built from a seed cannot change them.

```swift
extension ThemePalette {
    /// Needs-you amber, #FFB454. Not a seed: no pack chooses it.
    static let needsYouAmber = Color(red: 1.0, green: 0.706, blue: 0.329)

    static func dark(
        ground: Color, well: Color,
        inkPrimary: Color, inkSecondary: Color, inkDim: Color, inkDimText: Color, slateDeep: Color,
        alive: Color, fault: Color
    ) -> ThemePalette

    /// `band` is the dark palette whose band roles this light pack borrows: its dark twin's, or Night's.
    static func light(
        ground: Color, well: Color,
        inkPrimary: Color, inkSecondary: Color, inkDim: Color, inkDimText: Color, slateDeep: Color,
        alive: Color, aliveInk: Color, needsYouInk: Color, fault: Color,
        band: ThemePalette
    ) -> ThemePalette
}
```

- `dark` body: the `ThemePalette(...).tunedSecondaryTones(tint: inkPrimary, share: 0.14)` expression from `ThemePack+Velvet.swift`, with `orchid` replaced by `alive` and `amber` by `needsYouAmber`.
- `light` body: the expression from `ThemePack+Linen.swift`, with `orchid` replaced by `alive`, `amber` by `needsYouAmber`, and the literal band roles replaced by `band.bandInk`, `band.bandInkSecondary`, `band.bandWell`, `band.bandSlate`, `band.bandSlateDeep`, `band.bandOnAccent`, `band.bandFault`. `onBubble` and `promptBubbleInk` are `band.bandInk`. `bandAlive` is `alive`. The Daylight-raw secondary tone literals stay in the function.

The eight existing packs keep their own full `ThemePalette(...)` calls, moved verbatim. The seeds are proven against them, not applied to them.

### 2.5 Refused this round

The director should know these before picking:

| Idea | Why not |
|---|---|
| A band-wide overlay on the closed notch (Phosphor's scanlines over the notch wings) | The band stays #000000. Scanlines can live inside the creature frame (S1) and in the panel backdrop |
| An overlay above panel content (CRT lines or a vignette over text) | Text contrast under an overlay cannot be tested. The backdrop sits under content only |
| Outlined wells, hard offset shadows on cards, press animations (Sticker Sheet's panel) | Surfaces are drawn inline (`NightPalette` alone has 128 references) with no shared surface view. That is a separate shared change with its own before and after shots on all eight packs |
| A custom row layout or star map (Constellation) | Shared layout. Ship the research's reduced version |
| Per-pack font weights, tracking, uppercase kickers, a block cursor on the active row, bloom behind ring numerals, a segmented usage ring | They live inside shared views |
| New `AvatarStyle` cases | S1 replaces the need, without touching Customize's option list |

---

## 3. Registration

`ThemePack.allPacks` is the registry: one line per pack. The line stays manual; the guard makes forgetting it a test failure.

Three parallel builders will each append a line at the same place, so their merges conflict there. The resolution is always "keep every line". The lead can avoid it by adding the three lines at merge time.

New file `lazynotch/Tests/ThemePackRegistryTests.swift` (`@MainActor final class ThemePackRegistryTests: XCTestCase`). It reads the repo's own sources through `#filePath`, as `LocalizationCoverageTests` does:

```swift
private static let appDir = URL(fileURLWithPath: #filePath)
    .deletingLastPathComponent().deletingLastPathComponent().appendingPathComponent("lazynotch")
private static let packsDir = appDir.appendingPathComponent("Theme/Packs")
```

| Test | Asserts |
|---|---|
| `testEveryPackFileIsRegisteredAndNamedForItsPack` | Each `ThemePack+*.swift` matches `static let (\w+): ThemePack\b` exactly once and `ThemePack\(\s*id: "([^"]+)"` exactly once. The file name equals `ThemePack+<that static name>.swift`, compared case-insensitively (`ThemePack+NeoMirai.swift` defines `neoMirai`). The ids found, sorted, equal `ThemePack.allPacks.map(\.id).sorted()`. This fails for a pack file that is not registered and for a registered pack defined outside `Theme/Packs/` |
| `testIdsAndAliasesAreUniqueLowercaseAndResolve` | Every id and alias is lowercase, claimed once, and `ThemePack.pack(id:)` returns its pack. `allPacks.first?.id == "night"` |
| `testTwinsNameEachOtherWithOppositeLightness` | For every pack with a `twinId`: the twin exists, its `twinId` is this pack's id, and `ThemeTwins.isLight` differs. Replaces the `ThemeTwins.pairs` loop in `ThemeFollowSystemTests` |
| `testLightPacksDeclareTheLightScheme` | `colorScheme == .light` exactly when the ground contrasts more with black than with white |
| `testPackFilesKeepToTheirLane` | No pack file contains `ThemeStore.`, `NightPalette.`, `TerminalColors.`, `repeatForever`, `Timer`, `.blur(` or `.shadow(`. Every line containing `TimelineView(` also contains `paused:` |
| `testPackStringsAreInTheCatalog` | Every `String\(localized: "([^"]+)"\)` key in a pack file is a key under `strings` in `lazynotch/lazynotch/Localizable.xcstrings` (parse with `JSONSerialization`). `LocalizationCoverageTests` then requires its five translations |

---

## 4. Migration plan

One commit per step. After every step from M1 to M6: the full suite passes (`scripts/test.sh all`) and the previews match the baseline (4.1).

### 4.1 How to compare renders

```bash
P=docs/research/2026-12-18-themes-2
render() { rm -rf "$P/previews/$1"; scripts/theme-previews.sh "$1" "$P/previews/$1"; }   # pass the dir: the script's default is last swarm's folder
same()   { diff <(ls "$P/previews/$1") <(ls "$P/previews/$2") && swift "$P/pxdiff.swift" "$P/previews/$1" "$P/previews/$2"; }
```

- `same A B` passes only when the two folders hold the same file names and `pxdiff` exits 0. `pxdiff` decodes each PNG and fails on any differing byte, so the tolerance is 0. The `ls` diff is needed because `pxdiff` only walks the first folder.
- Check that `theme-previews.sh` printed `TEST SUCCEEDED`. A failed run can leave a partial folder.
- The folder holds 33 files for eight packs: `<id>.png`, `<id>-ic.png`, `<id>-notch.png`, `<id>-ground.png` and `all-cards.png`.
- Render the baseline and every after-run on the same Mac with the same display attached. `ClosedNotchPreview` takes its geometry from `NotchPanelManager.shared`. If only `*-notch.png` files differ and the diff does not explain it, re-render the baseline from a worktree at the M0a commit before blaming the refactor.
- Delete the lead's existing `previews/baseline`. It came from the unpinned harness.

What `pxdiff` cannot see: the needs-you leak, the glow reveal, the raked arcs, the lift shadow and the feed rail. None of those views is rendered offscreen. Their acceptance is the frozen table in M0b, which is green before and after.

### M0a. Pin the preview harness, then render the baseline

Commit: `test(theme): make the preview renders deterministic`.

Likely cause, read from the code: the harness sets `isAnimationPaused` at the root, but two views overwrite it instead of adding to it. `ThemePackCard` (`ThemesSettingsView.swift:280`) sets it false for a selected card, and `ClosedNotchPreview` (`ClosedNotchPreview.swift:103`) sets it from `AnimationVisibility.shared`. `GlowPet` then runs on the wall clock (`GlowPetView.swift:138`), which moves the needs-you bob, the blink, the drifts and the glow breath. That accounts for 16 sheets and the Night and Velvet notch strips. The lead saw 19 files differ, so one cause is still unknown.

1. First move, two production views, one line each plus the environment property. Use the form `PlannerFocusView` and `IslandEars` already use:
   - `ThemePackCard`: `.environment(\.isAnimationPaused, isAnimationPaused || (!isSelected && !isHovered) || ThemeStore.shared.resolved.motion == .still)`
   - `ClosedNotchPreview`: `.environment(\.isAnimationPaused, isAnimationPaused || AnimationVisibility.shared.isPaused)`
   
   In the live app the inherited value comes only from `NotchContentView.swift:577`, which is false while the panel is visible, so nothing visible changes. Cards in a hidden panel now hold still.
2. In `ThemePreviewRenderTests.render`, pin the closed-notch strip's settings so this Mac's preferences, music and Focus state cannot reach it:
   ```swift
   private static let pinnedDefaults: UserDefaults = {
       let suite = "notchdeck-tests-theme-previews"
       let d = UserDefaults(suiteName: suite)!
       d.removePersistentDomain(forName: suite)
       d.set(false, forKey: AppSettings.showNowPlayingInNotchKey)
       d.set(false, forKey: AppSettings.showFocusInNotchKey)
       return d
   }()
   // in render(): view.environment(\.isAnimationPaused, true).defaultAppStorage(Self.pinnedDefaults)
   ```
3. Add `<id>-ground.png` to the non-IC pass, beside the notch strip. `PanelGround` does not exist yet, so compose it from today's API exactly as `NotchContentView` does:
   ```swift
   private struct Ground: View {
       let theme: ResolvedTheme
       var body: some View {
           ZStack(alignment: .top) {
               theme.palette.bandBlack
               theme.palette.panelBackground(bandHeight: 36, panelHeight: 200)
               if FernPaperGrain.isEnabled(theme) { FernPaperGrainView(bandHeight: 36) }
           }
           .frame(width: 320, height: 200)
       }
   }
   ```
   Prove the file can fail: comment out the grain line once and confirm `pxdiff` reports `fern-ground.png` and `linen-ground.png`. If it does not, `ImageRenderer` is not drawing the tile and the ground file checks nothing; say so in the hand-off.
4. Acceptance: `render baseline && render baseline-2 && same baseline baseline-2`. If files still differ, chase them in this order and pin each through the paused path, not with a test-only clock: `MascotSettings.shared` and `NowPlayingService.shared.current` and `FocusTimer.shared.phase` inside `ClosedNotchPreview`; the `LazyVGrid` in `AllCards` (swap for a plain `Grid`); `Date()` at `GlowPetView.swift:469` (reached only with `waitingSince`).
5. `previews/baseline` from this commit is the reference for every later step.

### M0b. Freeze the eight legacy packs

Commit: `test(theme): freeze the legacy packs`. New file `lazynotch/Tests/ThemeLegacyPacksTests.swift`, written against today's API so it is green before the refactor. It holds two things.

**A signature table.** One literal table, one row per legacy pack, asserting section 1.5. It loops its own eight rows, looked up with `ThemePack.pack(id:)`, never `allPacks`, so a ninth pack does not touch it:

| Column | Today's accessor | Accessor after M3 and M4 |
|---|---|---|
| aliases | `ThemePack.pack(id: alias)?.id` | same |
| labels | `pack.accentLabel`, `pack.momentsLabel` | same |
| twin | `ThemeTwins.twin(of: pack)?.id` | same |
| glow reveal | `CreatureSignature.revealsGlow(packId: pack.id, glow: pack.glow, motion: pack.motion)` | `pack.moments.contains(.glowReveal)` |
| leak | `NotchNeedsYouLeak.isEnabled(.resolve(pack: pack, overrides: ThemeOverrides()))` | `pack.moments.contains(.needsYouLeak)` |
| raked arcs | `FlockMoment.rakes(from: .working, to: .needsYou, packId: pack.id)` | `pack.moments.contains(.rakedArcs)` |
| lift shadow | `FlockMoment.liftsShadow(packId: pack.id)` | `pack.moments.contains(.liftShadow)` |
| feed rail | `pack.id == "neo-mirai"` (the store-driven check stays in `NeoRailTests`) | `pack.moments.contains(.feedRail)` |
| grain | `FernPaperGrain.isEnabled(.resolve(pack: pack, overrides: ThemeOverrides()))` | `pack.backdrop?.id == "paper-grain"`, and nil when resolved with `increaseContrast: true` |

Expected values never change, only the accessor column. After M3 the same file also asserts that `.needsYouLeak`, `.rakedArcs`, `.liftShadow` and `.feedRail` are each held by exactly one pack in `allPacks` (Night, Fern, Daylight, Neo Mirai), so a new pack cannot borrow a named signature. That one assertion does loop `allPacks`.

**A digest of every role.** The preview renders draw about a third of the palette: chips, mode tones, provider and chart shades and the bubble link never reach a PNG, yet M1 to M4 edit every pack closure. So freeze all of it. Put the helper here, internal to the test target, because M5 reuses it:

```swift
extension ThemePalette {
    /// Every role by field name, colours at 8-bit hex.
    var rolesByName: [String: String] {
        var out: [String: String] = [:]
        for child in Mirror(reflecting: self).children {
            guard let name = child.label else { continue }
            if let c = child.value as? Color { out[name] = c.hexString }
            else if let cs = child.value as? [Color] { out[name] = cs.map(\.hexString).joined(separator: " ") }
            else { out[name] = String(describing: child.value) }   // nil avatarRing, panelTopLocation
        }
        return out
    }
}

/// A pack's palette and style as one SHA-256 (CryptoKit), so a changed digit anywhere fails.
private func digest(_ pack: ThemePack) -> String {
    let t = pack.typography
    let style = "\(pack.displayName) \(pack.avatar) \(pack.corners) \(pack.motion) \(pack.glow) \(String(describing: pack.colorScheme)) "
        + "\(String(describing: t.design)) \(t.customFamily ?? "-") \(t.dataFamily ?? "-") \(t.headlineFollowsPack)"
    let roles = pack.palette.rolesByName.sorted { $0.key < $1.key }.map { "\($0.key)=\($0.value)" }.joined(separator: "\n")
    return SHA256.hash(data: Data((style + "\n" + roles).utf8)).map { String(format: "%02x", $0) }.joined()
}
```

Print the eight digests once from the unrefactored code, paste them into the table as literals, and assert them. They must not change in any later step. If `String(describing:)` of `Font.Design` or `ColorScheme` turns out not to be stable between runs, map those two to your own strings.

### M1. One file per pack

Commit: `refactor(theme): one file per pack`. Move the six `static let` closures out of `ThemePacks.swift` into `Theme/Packs/ThemePack+Night.swift`, `+Daylight`, `+MinimalMono`, `+NeoMirai`, `+Lab`, `+Fern`. Cut and paste only: no edits inside the closures. No test changes.

### M2. Packs declare labels, aliases and twins

Commit: `refactor(theme): packs declare their labels, aliases and twin`.
- Add `aliases`, `accentLabel`, `momentsLabel`, `twinId` to `ThemePack` and fill all eight pack files from section 1.5.
- Registry and `pack(id:)` as in 1.3. `ThemeTwins` as in 1.3.
- Delete the `accentLabel` and `momentsLabel` extension from `ThemeLabels.swift`.
- Tests: `ThemeFollowSystemTests.testTwinTableResolvesBothWaysWithOppositeLightness` loses its `pairs` loop and keeps its last assertion. Nothing else changes: the property names are the same.

### M3. Signature views read pack moments

Commit: `refactor(theme): signature views read the pack's moments`.
- Add `ThemeMoments`, `ThemePack.moments`, `ResolvedTheme.moments`; fill the eight packs; apply the table in 1.4 except the grain row.
- Tests:
  - `CreatureSignatureTests`: the seven `revealsGlow(packId:...)` lines become `revealsGlow(.resolve(pack: .night, overrides: ThemeOverrides(glow: .off)))` and so on. The three `rakes(...packId:)` lines pass `moments: ThemePack.fern.moments` or `ThemePack.night.moments`.
  - `ThemePackVelvetTests.testResolvesWithGlowRevealGate`: `revealsGlow(.resolve(pack: pack, overrides: ThemeOverrides()))`.
  - `NeoRailTests.testGatingOnlyEnablesForNeoMiraiPack`: compare with `pack.moments.contains(.feedRail)`.
  - `ThemeLegacyPacksTests`: switch the accessor column, add the exclusivity assertion.

### M4. The grain becomes a backdrop

Commit: `refactor(theme): paper grain is a pack backdrop`.
- Add `PanelGround.swift` (2.2), `ThemePack.backdrop`, `ResolvedTheme.backdrop`, the `resolve` line, `ThemeEffect.paperGrain`; set it on Fern and Linen; swap `NotchContentView`; delete `FernPaperGrain.isEnabled` and `FernPaperGrainView`.
- Confirm the `.background` that hosts `PanelGround` sits inside the `isAnimationPaused` environment set at `NotchContentView.swift:577`. No legacy pack animates a backdrop, so this only matters for new ones.
- Harness: `Ground` becomes `theme.palette.bandBlack` under `PanelGround(theme: theme, bandHeight: 36)`. This commit must itself pass `same baseline after`.
- Tests:
  - `ThemePackLinenTests` lines 108 to 110: assert `resolve(pack: .linen, ...).backdrop?.id == "paper-grain"`, nil with `increaseContrast: true`, and nil for a pack without one.
  - `ThemeLegacyPacksTests`: grain accessor.
  - New in `ThemeContractTests`, `testBackdropsLeaveTheBandAloneAndTheInksReadable`: for every pack with a backdrop, render `PanelGround(theme:bandHeight: 36)` at 320 x 200, scale 1, with `isAnimationPaused` true, once as resolved and once with `backdrop = nil`. Rows 0 to 34 must be identical in the two renders. For every pixel from row 37 down, `ThemePalette.contrastRatio(ink, pixel) >= 4.5` for `inkPrimary`, `inkSecondary`, `inkDimText`, `aliveInk`, `needsYouInk` and `fault`. Track the worst ratio and assert once per pack.

### M5. Palette seeds

Commit: `feat(theme): palette seeds for new packs`. Add `ThemePalette+Seeds.swift` (2.4). No existing pack changes.

Proof, new file `lazynotch/Tests/ThemePaletteSeedsTests.swift`: `.dark(...)` with Velvet's nine values equals `ThemePack.velvet.palette`; the same for Fern and Neo Mirai; `.light(...)` with Linen's eleven values and `band: ThemePack.velvet.palette` equals `ThemePack.linen.palette`. Compare `rolesByName` (M0b), role by role at 8-bit hex, because Linen writes amber as `180/255` and the seed as `0.706`.

If a proof fails, fix the seed, never the pack.

### M6. Registry and contract guards

Commit: `test(theme): registry and contract guards for new packs`. Add `ThemePackRegistryTests` (section 3) and the two contract additions in section 6. If `testPackStringsAreInTheCatalog` finds a legacy key missing from the catalog, add the catalog entry; do not change the string.

### M7. Shots read the registry

Commit: `chore(shots): read pack ids from the registry`. In `scripts/shots.sh`:

```bash
# Pack ids in gallery order, read from the registry and the pack files, so a new pack needs no edit here.
pack_ids() {
  local theme="$ROOT/lazynotch/lazynotch/Theme" name file
  for name in $(sed -n '/static let allPacks/,/\]/p' "$theme/ThemePacks.swift" | grep -oE '^[[:space:]]*\.[A-Za-z0-9]+' | tr -d '. \t'); do
    file=$(ls "$theme/Packs" | grep -ix "ThemePack+$name\.swift") || { echo "no pack file for .$name" >&2; return 1; }
    grep -A1 -E 'ThemePack\($' "$theme/Packs/$file" | grep -m1 -oE 'id: "[^"]+"' | cut -d'"' -f2
  done
}
```

- Replace the seven `subset <id> <id> ""` lines with `for id in $(pack_ids); do [[ $id == night ]] || subset "$id" "$id" ""; done`. The three `mix-*` lines stay.
- Pass the ids to the manifest script as extra arguments and build `order = sys.argv[5:] + ["mix-1", "mix-2", "mix-3"]`.
- It relies on the file-name rule that `testEveryPackFileIsRegisteredAndNamedForItsPack` enforces, and on the registry being one pack per line.
- Check without capturing anything: source the function and confirm it prints `night daylight minimal-mono neo-mirai lab fern velvet linen`, one per line. Do not run the captures.

### M8. Optional, last: drop the dead `packId` parameters

`CreatureDrift.init`, `CreatureBeat.init`, `GlowPet.animates` and `GlowPet.beat` carry a `packId` their own comments call dead. Removing it touches `GlowPetView`, `FlockStrip` and about twenty lines of `CreatureSignatureTests`. Skip it if time is short. The same goes for the `pack.id != ThemePack.neoMirai.id` branch in `ThemeTests.testAllPacksMeetWCAGContrastRequirements`, which looks dead now that Neo Mirai's needs-you ink is amber: remove it only if the test stays green.

### Final acceptance

1. `scripts/test.sh all` passes.
2. `render after && same baseline after` passes, 33 files.
3. `grep -rnE '"(night|daylight|minimal-mono|neo-mirai|lab|fern|velvet|linen)"' lazynotch/lazynotch --include='*.swift'` finds ids only inside `Theme/Packs/`.
4. `grep -rnE 'packId ==|pack\.id ==|\.id == ThemePack\.' lazynotch/lazynotch/Views/Signatures lazynotch/lazynotch/Theme/ThemeLabels.swift lazynotch/lazynotch/Theme/ThemeTwins.swift` finds nothing.

---

## 5. Adding a theme

| # | Touch point | Needed | Note |
|---|---|---|---|
| 1 | `Theme/Packs/ThemePack+<Name>.swift` | always | the template below |
| 2 | one line in `ThemePack.allPacks` | always | the registry guard fails without it |
| 3 | `Tests/ThemePack<Name>Tests.swift` | optional | exact hexes and style, as `ThemePackVelvetTests`. The contract is already covered (section 6) |
| 4 | `Localizable.xcstrings`: the `momentsLabel` key, and the `accentLabel` key if the colour name is new, in five locales (ja, zh-Hans, zh-Hant, ko, vi) | always | data, not code. The builder of the pack adds its own one or two entries, because `testPackStringsAreInTheCatalog` and `LocalizationCoverageTests` keep its branch red until they exist. This widens t1..t3 beyond `swarm.yaml`'s "pack file, registry line, test" by one file, and takes the l10n keys away from `docs` |
| 5 | `Resources/Fonts/*.ttf` plus its licence | only with a bundled family | `registerBundledFonts` picks up every `.ttf`; no code |
| 6 | the twin's `twinId` | only when pairing | both halves name each other; the guard checks symmetry |
| 7 | `DESIGN.md`: a pack subsection and a Signature Moments line | always | prose, for the docs agent |

Removed by this work: `pack(id:)`, `ThemeLabels`, `ThemeTwins`, the signature views, `shots.sh`, and edits to `ThemeTests`, `CreatureSignatureTests`, `ThemeCustomizeTests`, `ThemeFollowSystemTests`, `ThemesGalleryTests`, `NeoRailTests`.

Check a new pack with `scripts/test.sh all`, then render the previews twice and run `same` on the two folders: an effect that reads the clock while `animates` is false shows up there.

### Template

```swift
import SwiftUI

extension ThemePack {
    /// Example: one sentence naming the world. Alive hue 152°; the nearest reserved hue is Antigravity teal, 36° away.
    static let example: ThemePack = {
        func hex(_ r: Double, _ g: Double, _ b: Double) -> Color { Color(red: r / 255.0, green: g / 255.0, blue: b / 255.0) }
        let palette = ThemePalette.dark(
            ground: hex(3, 11, 7),              // #030B07
            well: hex(10, 25, 18),              // #0A1912
            inkPrimary: hex(201, 247, 220),     // #C9F7DC
            inkSecondary: hex(134, 196, 162),   // #86C4A2
            inkDim: hex(94, 156, 121),          // #5E9C79, shapes, 3:1 on ground
            inkDimText: hex(110, 172, 137),     // small text, 4.5:1 on ground and well
            slateDeep: hex(31, 58, 44),         // #1F3A2C
            alive: hex(61, 245, 160),           // #3DF5A0
            fault: hex(255, 107, 107)           // #FF6B6B, red, 25° or more from amber
        )
        // A light pack calls ThemePalette.light(..., band: <its dark twin's palette, or ThemePack.night.palette>)
        // and sets colorScheme: .light.

        return ThemePack(
            id: "example",
            displayName: "Example",
            accentLabel: String(localized: "Phosphor"),
            momentsLabel: String(localized: "Scan lines · slow reveal"),
            palette: palette,
            typography: ThemeTypography(design: .monospaced, customFamily: nil, headlineFollowsPack: true),
            avatar: .monogram,
            corners: .square,
            motion: .calm,
            glow: .bright,
            colorScheme: nil,
            moments: [.glowReveal],
            backdrop: .exampleScan
        )
    }()
}

private extension ThemeEffect {
    /// Faint scan lines of the alive colour. Static, so `ctx.animates` is not read.
    static let exampleScan = ThemeEffect(id: "example-scan") { ctx in
        let line = ctx.theme.palette.aliveFill.opacity(0.05)
        Canvas { context, size in
            for y in stride(from: 0, to: size.height, by: 3) {
                context.fill(Path(CGRect(x: 0, y: y, width: size.width, height: 1)), with: .color(line))
            }
        }
    }
}
```

An animated backdrop wraps its drawing in `TimelineView(.animation(minimumInterval: 1.0 / 12, paused: !ctx.animates))` and uses `ctx.animates ? context.date.timeIntervalSinceReferenceDate : 0` as its phase. The file is `ThemePack+Example.swift`; the name, strings and hex values are placeholders, not a reviewed palette.

---

## 6. Contract checks every pack gets for free

All of these loop `ThemePack.allPacks`, so the registry line is what enrols a pack.

| Rule | Test |
|---|---|
| Pack x Accent (none plus five) x every curated preset x Increase Contrast: band is #000000; band inks 4.5:1 and band shapes 3:1 on black; header icon 3:1; `aliveInk` 4.5:1 on ground and (without IC) well; needs-you fill is #FFB454 | `ThemeContractTests.testEveryPackAccentAndPresetHoldsTheContract` |
| Alive fill, ink and band colour sit 25° or more from amber, Claude orange, Codex blue, Devin yellow, Antigravity teal and the pack's fault | `ThemeContractTests.testPacksKeepTheirAliveHueClearOfAmberProvidersAndFault`. The five owner-kept packs stay in `exemptPackIds` in that file; `testExemptPacksStillBreakThePackRule` lets the list only shrink. A new pack cannot join it without editing a shared test |
| No curated preset warns; Resting and Asleep rows never offer a fault-like or alive-like colour; no status row is empty | `ThemeContractTests`, two tests |
| Text inks, status inks and avatar fills meet 4.5:1 and 3:1; dark packs keep `aliveInk == aliveFill` | `ThemeTests.testAllPacksMeetWCAGContrastRequirements`, `testAwakeAvatarFillsClearGroundInEveryPack`, `testDimSlateKeepsAsleepRingPageDotsAndCapsuleAboveThreeToOne` |
| Light packs: inks hold on their own wash; chart shades 3:1 | `ThemeTests.testLightPackInksHoldOnTheirOwnWash`, `ChartPaletteTests.testLightPacksKeepEveryChartShadeAtThreeToOne` |
| Increase Contrast lifts wells and text | `ThemeTests.testIncreasedContrastLiftsWellsAndTextInEveryPack` |
| Provider and chart tones are Night's | `ThemeTests.testAllPacksKeepBrandChartTonesByDefault`, `ChartPaletteTests.testDefaultIsBrandAndMatchesEveryPack`. For seeded packs the types hold it too |
| Amber means needs-you only: no accent, chip tint, preset or edge glow sits near it; fault is 25° or more from it | `ThemeTests.testNoAccentFillOrFileChipTintIsNearNeedsYouHue`, `testSecondaryTonesAreReadableAndClearOfAmberInEveryPack`, `ThemeCustomizeTests.testPresetsAreNamedUniqueAndNeverOfferAmberToStatusRoles`, `EdgeGlowTests.testAmberOnlyEverMeansNeedsYou` |
| Registration, ids, aliases, twins, light scheme, pack-file lane, catalog keys | `ThemePackRegistryTests` (section 3) |
| Named signatures stay with their pack | `ThemeLegacyPacksTests` exclusivity assertion |
| Backdrop leaves the band alone and keeps every ink readable | `ThemeContractTests.testBackdropsLeaveTheBandAloneAndTheInksReadable` (M4) |
| Renders are not blank | `ThemePreviewRenderTests`, when run through `scripts/theme-previews.sh` |

Two additions in M6, both in `ThemeContractTests`, for owner rules that have no test today:

**Fault is red.** For every pack, `fault` and `bandFault` are within 25° of pure red: `ThemePalette.hueDistance(c, Color(red: 1, green: 0, blue: 0)) < 25`. All eight pass by hand count (the furthest is Neo Mirai's rose at 16.9°), so there is no exempt list. With the existing 25° gap from amber this leaves hues 335° to 8°.

**No pure-white or neutral-grey text.** For `inkPrimary`, `inkSecondary`, `inkDimText`, `bandInk`, `bandInkSecondary`, `onBubble` and `promptBubbleInk`, sRGB saturation (`NSColor.saturationComponent`, the measure `hueDistance` uses) is at least 0.03. Checked on the pack's own palette only, because a Customize bubble pick sets white or black ink by design. Daylight (white bubble ink) and Minimal Mono (grey inks) are owner-kept:

```swift
/// Owner-kept packs with a pure-white or neutral-grey text ink. The list can only shrink.
private static let neutralInkPackIds: Set<String> = ["daylight", "minimal-mono"]
```

with the same pair of tests as the hue rule: every other pack passes, and each listed pack still fails. If one of the six other legacy packs fails at 0.03, add it to the list and report it; do not lower the floor.

Not covered by any test, so the reviewer must look: hard-coded colours inside effect code, animated frames of a backdrop, and whether a new pack's alive colour reads as distinct from the other packs'.
