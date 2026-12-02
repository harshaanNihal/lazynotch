# A1. Remove sentiment analysis, leftover island settings, and the dual name

Tier: Gemini 4 Hydrogen medium. Worktree: `.claude/worktrees/gem-a1`, branch `gem/a1-removals`.

## Why
- Sentiment analysis sends every user prompt to OpenAI or Anthropic with a user-supplied API key, only to pick a mascot emotion. The mascots are retired. It is a privacy cost with no remaining benefit.
- The grass island is retired (`showGrassIsland` is hard-coded `false` in `NotchContentView.swift`, `ExpandedPanelView.swift`, `UsageDetailView.swift`), but Settings still shows island background options.
- The README calls the app both "Notchi" and "NotchDeck".

## Scope
### 1. Delete sentiment analysis entirely
Delete these files and every reference to them:
- `notchi/notchi/Services/EmotionAnalyzer.swift`
- `notchi/notchi/Services/EmotionAnalysisCredentials.swift`
- `notchi/notchi/Views/EmotionAnalysisSettingsView.swift`
- `notchi/notchi/Models/EmotionAnalysisModel.swift`
- `notchi/notchi/Models/EmotionAnalysisProvider.swift`
- `notchi/notchi/Services/ModelCatalogService.swift` only if its sole users are the emotion feature (grep first; keep it if anything else uses it).
- Tests that only cover the deleted code: `EmotionAnalyzerTests`, `EmotionAnalysisCredentialsTests`, `EmotionAnalysisSettingsViewTests`, `EmotionAnalysisBaseURLTests`, `OpenAIResponseHandlingTests`, `CustomEndpointScopingTests`, `ModelCatalogTests`, `APIErrorMessageTests` (check each: delete only if it tests deleted code; otherwise remove just the affected test methods).
- In `NotchiStateMachine.swift`, `SessionData.swift`, `AppSettings.swift`, `SettingsScreen.swift`, `PanelSettingsView.swift`: remove the calls into the analyzer, the settings keys (`emotionAnalysis*`), the settings screen case and its row.
- Keep the `NotchiEmotion` type and `NotchiState.emotion` if removing them would cascade into the sprite engine; emotion simply stays `.neutral`. Do not delete the sprite engine (`SessionSpriteView`, `SpriteSheetView`, sprite assets) in this workstream.
- Remove any Keychain item writes for emotion API keys. Add a one-time cleanup on launch that deletes previously stored emotion API keys from the Keychain and removes the old `emotionAnalysis*` UserDefaults keys (find the service/account names in `EmotionAnalysisCredentials.swift` before deleting it). Put the cleanup in a small `LegacyCleanup` enum with a `static func run()` called from `AppDelegate.applicationDidFinishLaunching` after the tests guard, guarded by a UserDefaults flag so it runs once.

### 2. Remove leftover island settings UI
- Remove the island background picker (`IslandBackgroundSettingsView` and its row in `SettingsAppearanceView.swift`) and the "Show Sprite When Idle" row if it only affects the retired island (check `showSpriteWhenIdleKey` usages; if it also gates the closed-notch ear creature, keep it and rename its title to "Show Agent When Idle").
- Do not delete `IslandBackground.swift` or `GrassIslandView.swift` if other code still compiles against them; just remove the settings UI. List what you left and why.

### 3. One name
- README: the product is **NotchDeck** everywhere a user reads it. Keep one sentence: "NotchDeck is a fork of [Notchi](https://github.com/sk-ruban/notchi) by sk-ruban (GPL-3.0)." Remove the sentiment-analysis install step and screenshot reference, the "Auto-updates via Sparkle" bullet, and the "click Always Allow" keychain instruction (replace with: "NotchDeck asks for Keychain access only if you turn on live Claude quota in Settings."). Do not touch `LICENSE`.
- Do not rename the bundle ID, the Swift module (`notchi`), the socket path, or file names.

## Owned files
Everything listed above, plus `README.md`, `AppDelegate.swift` (one call), new `notchi/notchi/Services/LegacyCleanup.swift`.

## Acceptance
- `grep -ri "emotionanaly\|openai" notchi/notchi` returns nothing (except unrelated provider names, e.g. Codex being OpenAI's; list any remaining hits and why).
- No network request in the app sends user prompt text anywhere.
- Settings no longer shows Emotion or island background options.
- Build passes; full test suite has no new failures; a `LegacyCleanupTests` class checks the run-once flag logic with an injected `UserDefaults` suite.
