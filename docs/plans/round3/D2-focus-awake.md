# D2. Focus timer upgrades and keep-awake while agents work

Tier: Gemini 4 Hydrogen medium. Worktree `.claude/worktrees/gem-d2`, branch `gem/d2`.

## Behaviour
1. **Focus lengths**: when the Focus kind is selected and the timer is idle, show length chips 15 / 25 / 45 / 60 min (default 25, remembered in `UserDefaults` key `focusLengthMinutes`). Rest stays 5 min. Use the existing `customDuration` path in `FocusTimer` rather than adding a second mechanism.
2. **+5 min**: while running or paused, a "+5" pill adds 5 minutes (`FocusTimer.extend(by:)`).
3. **Pause on sleep**: on `NSWorkspace.willSleepNotification` (from `NSWorkspace.shared.notificationCenter`) a running timer pauses; it does not auto-resume on wake.
4. **Ear shows paused/done**: `AgendaEarContent` gains `.focusPaused(remaining:)` (label "‖ 12:00"-style but with the SF Symbol `pause.fill` at 8 pt before the time, colour `TerminalColors.secondaryText`) and `.focusDone` shown for 60 s after a focus run completes (SF Symbol `checkmark`, lime). Running stays as today. Update `resolve` and its tests.
5. **Keep Mac awake while agents work**: setting in Settings → General, "Keep Mac awake while agents work" (key `keepAwakeWhileAgentsWork`, default `false`). When on and at least one session `isProcessing` (or a task is `.working`), hold an `IOPMAssertionCreateWithName(kIOPMAssertionTypePreventUserIdleSystemSleep, kIOPMAssertionLevelOn, "NotchDeck: agents are working", &id)`; release it 2 minutes after the last agent stops (so short gaps don't flap) and immediately when the setting is turned off or the app quits. Display sleep is still allowed. Pure, tested decision function `KeepAwake.shouldHold(enabled:anyWorking:lastWorkingAt:now:) -> Bool`.

## Owned files
`Planner/FocusTimer.swift`, `Planner/PlannerView.swift` (focus section only), `Views/AgendaEar.swift`, new `Services/KeepAwake.swift`, `Views/SettingsGeneralView.swift` (one row), `Core/AppSettings.swift` (one key after `showDispatchSectionKey` area, its default), `AppDelegate.swift` (start KeepAwake, one line).

## Acceptance
- `FocusTimerTests` (extend existing if present): extend adds time when running and paused; length chips set the next run's duration; sleep pauses.
- `AgendaEarContentTests`: paused and done states, done expires after 60 s.
- `KeepAwakeTests`: decision table incl. the 2-minute tail.
- Build passes; full suite passes.

## Planner corrections (binding: these override anything above that conflicts)
Read `docs/plans/round3/review-fable.md`: the section "Rules for all five plans" (G1 to G4) and the block "Planner corrections (D2)". Every numbered correction there is binding. Also honour the merge-order table at the end of that file.
