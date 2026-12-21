# A4. Burn-pace and prompt-cache guardrails

Tier: Gemini 4 Hydrogen low. Worktree: `.claude/worktrees/gem-a4`, branch `gem/a4-guardrails`.

## Why
Agents silently loop on a failing command and burn quota; users miss the prompt-cache window and pay more to resume.

## Behaviour
(Loop detection is cut: Claude and Devin hooks never report tool failures, so it could not fire for them.)
1. **Burn pace**: in the usage bar (`lazynotch/lazynotch/Views/UsageBarView.swift`), when the 5-hour usage percentage for the account shown is rising, show "~Xh Ym left at this pace" computed from the last 15 minutes of samples (linear rate). Hide when the rate is zero/negative, when fewer than 3 samples exist in the window, or when the projected time-to-100% is after the reset time.
   - Samples live in a long-lived store, not the view: new `@MainActor final class UsagePaceStore { static let shared; func record(key: String, percent: Double, at: Date); func minutesLeft(key: String, now: Date, resetsAt: Date?) -> Double? }`, ring buffer of the last 60 samples per key. Key = provider raw value + ":" + account identifier (use whatever identifies the Claude usage account in `ClaudeUsageServices`; for Codex/Devin the provider alone).
   - Record a sample wherever each usage service stores a freshly fetched 5-hour usage value (find the setter of `currentUsage` in `ClaudeUsageService.swift`, `CodexUsageService.swift`, `DevinUsageService.swift`): one line each.
2. **Prompt-cache countdown**: for a Claude session that is idle (task idle and not processing), show "cache warm m:ss" in the session header for 5 minutes after `SessionData.lastActivity`, then hide it. `TerminalColors.secondaryText`; under 60 s, `NightPalette.glow`. No sound. Use a `TimelineView(.periodic(from: .now, by: 1))` only while visible.

## Design
- New `lazynotch/lazynotch/Services/Guardrails.swift` with pure helpers: `static func minutesLeft(samples: [(date: Date, percent: Double)], now: Date, resetsAt: Date?) -> Double?` and `static func cacheSecondsLeft(lastActivity: Date, now: Date, window: TimeInterval = 300) -> Int?`. `UsagePaceStore` in the same file.
- Session header: it is inline in `lazynotch/lazynotch/Views/ExpandedPanelView.swift` (the header block of the activity feed, roughly lines 680-710, where the session title and git branch are shown). Add the countdown as one trailing element in that HStack. This is your only edit to `ExpandedPanelView.swift`.

## Owned files
New `Guardrails.swift`; `UsageBarView.swift`; one-line insertions in the three usage services; the single insertion in `ExpandedPanelView.swift` described above. Do not edit `SessionData.swift`, `SessionStore.swift`, or `GlowPetView.swift`.

## Acceptance
- `GuardrailsTests`: pace math (rising, flat, falling, too few samples, projection past reset → nil, samples older than 15 min ignored); cache countdown (inside window, expired → nil); `UsagePaceStore` keeps at most 60 samples per key and keys don't mix.
- Build passes; full suite no new failures.
