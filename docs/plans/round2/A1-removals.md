# A1. Remove sentiment analysis, leftover island settings, and the dual name

Tier: Gemini 4 Hydrogen medium. Worktree: `.claude/worktrees/gem-a1`, branch `gem/a1-removals`.

## Why
- Sentiment analysis sends every user prompt to OpenAI or Anthropic with a user-supplied API key, only to pick a mascot emotion. The mascots are retired. It is a privacy cost with no remaining benefit.
- The grass island is retired (`showGrassIsland` is hard-coded `false` in `NotchContentView.swift`, `ExpandedPanelView.swift`, `UsageDetailView.swift`), but Settings still shows island background options.
- The README calls the app both "lazyNotch" and "NotchDeck".

## Scope
### 1. Delete sentiment analysis entirely
Delete these files and every reference to them:
- `lazynotch/lazynotch/Services/EmotionAnalyzer.swift`
- `lazynotch/lazynotch/Services/EmotionAnalysisCredentials.swift`
- `lazynotch/lazynotch/Views/EmotionAnalysisSettingsView.swift`
- `lazynotch/lazynotch/Models/EmotionAnalysisModel.swift`
- `lazynotch/lazynotch/Models/EmotionAnalysisProvider.swift`
- `lazynotch/lazynotch/Services/ModelCatalogService.swift` only if its sole users are the emotion feature (grep first; keep it if anything else uses it).
- Tests that only cover the deleted code: `EmotionAnalyzerTests`, `EmotionAnalysisCredentialsTests`, `EmotionAnalysisSettingsViewTests`, `EmotionAnalysisBaseURLTests`, `OpenAIResponseHandlingTests`, `CustomEndpointScopingTests`, `ModelCatalogTests`, `APIErrorMessageTests` (check each: delete only if it tests deleted code; otherwise remove just the affected test methods).
- In `LazyNotchStateMachine.swift`, `SessionData.swift`, `AppSettings.swift`, `SettingsScreen.swift`, `PanelSettingsView.swift`: remove the calls into the analyzer, the settings keys (`emotionAnalysis*`), the settings screen case and its row.
- Keep the `LazyNotchEmotion` type and `LazyNotchState.emotion` if removing them would cascade into the sprite engine; emotion simply stays `.neutral`. Do not delete the sprite engine (`SessionSpriteView`, `SpriteSheetView`, sprite assets) in this workstream.
- Also remove `supportsPromptEmotionAnalysis` (and its uses) from `Models/AgentProvider.swift`, and update `LazyNotchStateMachineTests`, `AgentProviderAdapterTests`, `SettingsScreenTests` for the removed code.
- The Keychain service/account names for the emotion API keys are in `lazynotch/lazynotch/Services/KeychainManager.swift` (around lines 16-18). Remove those constants and their read/write functions. Add a one-time cleanup on launch that deletes the previously stored emotion API key items from the Keychain and removes the old `emotionAnalysis*` UserDefaults keys. Put the cleanup in a small `LegacyCleanup` enum with a `static func run()` called from `AppDelegate.applicationDidFinishLaunching` after the tests guard, guarded by a UserDefaults flag so it runs once. `LegacyCleanup.run(defaults:deleteKeychainItem:)` takes the defaults and a delete closure as parameters (defaulting to the real ones) so the test injects both and never touches the real Keychain.

### 2. Remove leftover island settings UI
- Remove the island background picker (`IslandBackgroundSettingsView` and its row in `SettingsAppearanceView.swift`) and the "Show Sprite When Idle" row if it only affects the retired island (check `showSpriteWhenIdleKey` usages; if it also gates the closed-notch ear creature, keep it and rename its title to "Show Agent When Idle").
- Do not delete `IslandBackground.swift` or `GrassIslandView.swift` if other code still compiles against them; just remove the settings UI. List what you left and why.

### 3. One name
- README: replace the title and the product name in prose with **NotchDeck**. Directly under the title add: "NotchDeck is a fork of [Notchi](https://github.com/sk-ruban/notchi) by sk-ruban (GPL-3.0)."
- Replace the whole "## Install" section (and remove the download badge/link line(s) that point at upstream's DMG or releases, e.g. the `[![Download for macOS]...][dmg]` line and the `[dmg]:` reference) with:
  ```
  ## Install
  NotchDeck has no signed release yet. Build it from source:

      scripts/build-local.sh --install
  ```
- Remove the sentiment-analysis step and its screenshot, the "Analyzes prompt sentiment" and "Auto-updates via Sparkle" bullets, and the keychain-popup step with its screenshot. Do not add any sentence about Keychain behaviour.
- Do not touch `LICENSE`. Do not rename the bundle ID, the Swift module (`lazynotch`), the socket path, or file names.

## Owned files
Everything listed above, plus `README.md`, `KeychainManager.swift`, `Models/AgentProvider.swift`, the three test files named above, `AppDelegate.swift` (one call, placed as the FIRST line after the `isRunningTests` guard), new `lazynotch/lazynotch/Services/LegacyCleanup.swift`. When removing the Emotion row/case from `PanelSettingsView.swift` and `Models/SettingsScreen.swift`, delete only those lines; don't reorder anything else.
Never edit `Localizable.xcstrings`, even if the acceptance grep finds emotion strings there (leave them; report them).

## Acceptance
- `grep -ri "emotionanaly\|openai" lazynotch/lazynotch` returns nothing (except unrelated provider names, e.g. Codex being OpenAI's; list any remaining hits and why).
- No network request in the app sends user prompt text anywhere.
- Settings no longer shows Emotion or island background options.
- Build passes; full test suite has no new failures; a `LegacyCleanupTests` class checks the run-once flag logic with an injected `UserDefaults` suite.
