# A4. Stuck-loop, burn-pace and prompt-cache guardrails

Tier: Gemini 4 Hydrogen low. Worktree: `.claude/worktrees/gem-a4`, branch `gem/a4-guardrails`.

## Why
Agents silently loop on a failing command and burn quota; users miss the prompt-cache window and pay more to resume.

## Behaviour
1. **Loop detection**: when a session's last 3 completed tool events are the same tool with the same input summary and all 3 failed (`SessionEvent` status `.error`), mark the session `isLooping` with a reason like "Bash failed 3× in a row". Clear it on the next successful tool event or a new user prompt.
   - Flock strip (`notchi/notchi/Views/GlowPetView.swift`, `FlockStrip`): the creature's caption shows "looping" in `TerminalColors.red` instead of the mood label, and the session header in the feed shows the reason.
   - Play the alert sound once when a session starts looping (`SoundService.shared.playAlertSound()` exists).
   - Per-session snooze: a small "Ignore" button next to the reason hides it until the loop clears.
2. **Burn pace**: in the usage bar (`notchi/notchi/Views/UsageBarView.swift`), when the 5-hour usage percentage is known and rising, show "~Xh Ym left at this pace" computed from the last 15 minutes of samples (linear rate). Hide when the rate is zero/negative, when fewer than 3 samples exist, or when the projection is beyond the reset time (then show nothing new).
3. **Prompt-cache countdown**: for a Claude session whose agent stopped (task idle, not processing), show a small "cache warm 4:12" countdown in the session header for 5 minutes after the last activity (`SessionData.lastActivity`), then hide it. Use `TerminalColors.secondaryText`; under 60 s left, use `NightPalette.glow`. No sound.

## Design
- Pure, unit-tested helpers in a new `notchi/notchi/Services/Guardrails.swift`:
  - `static func loopReason(recent: [(tool: String, inputSummary: String, failed: Bool)]) -> String?`
  - `static func minutesLeft(samples: [(date: Date, percent: Double)], now: Date) -> Double?`
  - `static func cacheSecondsLeft(lastActivity: Date, now: Date, window: TimeInterval = 300) -> Int?`
- Store `isLooping`, `loopReason`, `loopSnoozed` on `SessionData` (owned by this workstream: add properties and one update method only).
- Call the loop check where tool events are recorded in `SessionStore` (find `recordPreToolUse` / post-tool handling) — one minimal insertion.
- Usage samples: keep a small in-memory ring buffer (last 30 samples) in the usage bar's state owner; do not persist.

## Owned files
New `Guardrails.swift`, `SessionData.swift` (additive only), `UsageBarView.swift`, `GlowPetView.swift` (`FlockStrip` caption only), minimal insertions in `SessionStore.swift` and the session header view.

## Acceptance
- `GuardrailsTests`: loop needs 3 identical failures (2 → nil, 3 → reason, mixed success → nil, different inputs → nil); pace math (rising, flat, falling, too few samples); cache countdown (inside window, expired → nil).
- Build passes; full suite no new failures.
