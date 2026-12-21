# D4. Shortcuts, Siri and Spotlight actions (App Intents)

Tier: Gemini 4 Hydrogen high. Worktree `.claude/worktrees/gem-d4`, branch `gem/d4`.

## Behaviour
App Intents, all `@MainActor`, `openAppWhenRun = false` unless stated:
1. `AddTaskIntent` ("Add task to NotchDeck", parameter `title: String`): calls `PlannerStore.shared.addTask(title:)` (another workstream makes it parse dates). If Reminders access isn't granted, throw an error whose message says to open NotchDeck → Day and allow Reminders.
2. `StartFocusIntent` (parameter `minutes: Int?`, default the user's focus length or 25; clamp 1...180) and `EndFocusIntent` (resets the timer). Use `FocusTimer` public API only.
3. `TodaySummaryIntent` ("What's on today"): returns `ReturnsValue<String>` & `ProvidesDialog` with the next 3 events (time + title) and the count of open tasks due today.
4. `AgentsNeedingYouIntent` ("Which agents need me"): returns the count and titles of sessions whose task is `.waiting`, e.g. "2 agents need you: lazynotch, api". Zero → "No agent needs you."
5. `OpenNotchDeckIntent`: expands the panel (`NotchPanelManager.shared.expand()`), `openAppWhenRun = false`.
6. `NotchDeckShortcuts: AppShortcutsProvider` with one phrase each, every phrase containing `\(.applicationName)`.
No intent may read or act on a session under a "Never touch" profile (sessions from those profiles are never created, so just use `SessionStore`).

## Design
New `lazynotch/lazynotch/Intents/NotchDeckIntents.swift` (all intents + provider) and a pure, tested `IntentText` enum with `todaySummary(events:openTaskCount:now:)` and `agentsNeedingYou(titles:)` string builders. Do not add a new target or Info.plist keys; App Intents in the main app target are extracted at build time automatically. If the build reports a metadata-extraction problem, record it in the report rather than changing build settings.

## Owned files
New `Intents/NotchDeckIntents.swift`, new `Intents/IntentText.swift`. Nothing else unless strictly needed (list it).

## Acceptance
- `IntentTextTests`: summary with 0/1/3+ events and 0/N tasks; agents phrase for 0/1/2/4 (singular/plural).
- Build passes; full suite passes.

## Planner corrections (binding: these override anything above that conflicts)
Read `docs/plans/round3/review-fable.md`: the section "Rules for all five plans" (G1 to G4) and the block "Planner corrections (D4)". Every numbered correction there is binding. Also honour the merge-order table at the end of that file.
