# Round 3 audit: what NotchDeck no longer needs

Read-only task. Do not change any source file. Write exactly one file: `docs/plans/round3/audit-gemini.md` in your worktree.

## Context
NotchDeck is a fork of lazyNotch (a notch app with pixel-art mascots, a "grass island" scene, sentiment-driven emotions and a launch glow). The fork replaced the mascots with the `GlowPet` night creatures (`Views/GlowPetView.swift`), removed sentiment analysis, and reorganised the panel into Fleet / Day / Rewrite / Dispatch pages. Read `PRODUCT.md`, `DESIGN.md` and `README.md` first. Much of the upstream code may now be unreachable or only half-used.

## Find
1. **Dead code**: types, files, functions, settings keys and assets that nothing reachable uses any more (check every reference with `rg`; a symbol referenced only by its own file or by tests is dead). Pay special attention to: `GrassIslandView`, `IslandBackground*`, `IslandBackgroundRotation`, `EmotionState`, `SpinnerVerbs`, `SessionSpriteView`, `SpriteHandoffVisuals`, `LaunchIridescentGlow`, `HapticService`, sprite image sets in `Assets.xcassets`, `SoundPickerView` sounds, legacy settings keys, and the `SessionListView` / `SessionRowView` pair. Verify each; don't assume.
2. **Upstream leftovers** that contradict DESIGN.md (old visuals still drawn, the "lazyNotch" name in user-visible strings, near-amber colours outside "needs you").
3. **Duplicated logic**: two implementations of the same thing (e.g. process-ancestry walks, path normalisation, `ps` parsing, JSON helpers). Name both and say which should stay.
4. **Settings nobody needs**: options whose only effect is on removed visuals.

## Output format (`audit-gemini.md`)
A table per category: `item | files | evidence (the rg command and what it showed) | action: delete / merge / keep | risk`. Then a short "do not delete" list of things that look dead but are reached dynamically (string-keyed assets, `UserDefaults` keys read by migration code, `@objc` selectors, test-only seams that guard real behaviour). Be concrete: every claim cites a file and line.

Commands: only `ls`, `cat`, `head`, `tail`, `grep`, `rg`, `find`, `wc`, `sed -n`, `git log`, `git status`. No builds needed.
