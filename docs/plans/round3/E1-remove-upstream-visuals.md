# E1. Remove the upstream mascot, island and launch visuals

Tier: Gemini 4 Hydrogen high. Worktree `.claude/worktrees/gem-e1`, branch `gem/e1`.

Source of truth: `docs/plans/round3/audit-gemini.md` sections 1, 2 (rows `LaunchIridescentGlow`, `startLaunchWave`), 4 (rows `islandBackgroundKey`, `showGrassIslandKey`) and 5 (do-not-delete list). Re-verify every reference with `rg` before deleting; the audit is evidence, not permission.

## Delete
1. `Views/GrassIslandView.swift` and every helper in it; the `shouldRenderGrassIsland` / `shouldShowGrassIsland` blocks and the island chevron overlay in `NotchContentView.swift`.
2. `Models/IslandBackground.swift`, `Models/IslandBackgroundCycle.swift`, `Services/IslandBackgroundRotation.swift`, and `AppSettings` accessors `islandBackground`, `showGrassIslandKey`, `islandBackgroundKey` (keep the literal strings inside `priorInstallMarkerKeys`).
3. `Models/EmotionState.swift`, `LazyNotchEmotion` and the `emotion` field of `LazyNotchState` (keep `LazyNotchTask`, `LazyNotchState.task`, `LazyNotchState.idle`).
4. `Views/SessionSpriteView.swift`, `Views/SpriteHandoffVisuals.swift` and the sprite-handoff plumbing in `NotchContentView` (keep the `hasExpandedPanelSettled` timing behaviour; replace it with the plain delay it reduces to).
5. `Views/Components/SpriteSheetView.swift`, `SpriteMirroring.swift`, `BobAnimation.swift`, and the sprite-sheet / bob / tremble / mirror metadata on `LazyNotchState` and `SessionData` (`spriteXPosition`, `spriteYOffset` and helpers).
6. `SessionStore` island slice (`islandSessionLimit`, `islandSessions`, `hiddenIslandSessionCount`).
7. `ExpandedPanelMode` `.full` / `.islandOnly` and every `private let showGrassIsland = false` branch in `NotchContentView`, `ExpandedPanelView`, `UsageDetailView`: keep only the `.compact` behaviour (then delete `ExpandedPanelMode` entirely if nothing else needs it).
8. Launch effects: `Views/LaunchIridescentGlow.swift`, `startLaunchGlow`, `startLaunchWave`, `launchWave` state, `NotchContentView+LaunchEffects.swift` if it becomes empty, and `LazyNotchTask.waving` if nothing else produces it (check the state machine and hook mapping first; if a hook event maps to `.waving`, map it to `.idle` instead). Keep `AppSettings.lastUsedAgentProvider` (it drives the idle usage ring).
9. Asset sets: every `claude_*`, `codex_*`, `devin_*` sprite image set and `GrassIsland`, `IslandCrater`, `IslandGround`, `IslandWater0`–`7`. KEEP `AppIcon`, `AccentColor`, `FileIcons/*`, `ProvidersBot`. Delete asset folders with your file tools.
10. `KeychainManager.readString` / `saveString` only if truly uncalled; keep `keychainWritesForTesting` and its test.
11. Tests that only test deleted code: delete them; tests that test kept behaviour through deleted code: rewrite minimally.
12. README: remove "grass island" / "sprite family" mentions.

## Do not touch
Everything in the audit's section 5. `SessionListView` / `SessionRowView` stay. Settings UI other than removing dead keys. Hook scripts. Any file in `Planner/`, `Clips/`, `Intents/`, `MCP/`.

## Owned files
Everything listed above plus `NotchContentView.swift`, `ExpandedPanelView.swift` (grass/island/panel-mode branches only), `UsageDetailView.swift` (panel-mode branches only), `Models/LazyNotchState.swift`, `Models/SessionData.swift` (sprite fields only), `Services/SessionStore.swift` (island slice only), `Core/AppSettings.swift` (dead keys only), `Assets.xcassets`, affected tests, `README.md`.

## Acceptance
- `rg -n "GrassIsland|IslandBackground|SpriteSheet|EmotionState|LazyNotchEmotion|LaunchIridescent|launchWave|SpriteHandoff|showGrassIsland" lazynotch` returns nothing (except the `priorInstallMarkerKeys` literals).
- Build passes; full suite passes. Report lines deleted (`git diff --stat`).

## Parallel work (do not touch)
Other implementers are editing `Views/AgendaEar.swift`, `Planner/*`, `Intents/*` right now. Stay out of them.
