# D3. Day: natural-language tasks, wrap up, note line to task, meeting Join

Tier: Gemini 4 Hydrogen medium. Worktree `.claude/worktrees/gem-d3`, branch `gem/d3`.

## Behaviour
1. **Natural-language task entry**: "call mom tomorrow at 5pm" becomes a reminder titled "call mom" due tomorrow 17:00 with an alarm at the due time. Use `NSDataDetector(types: NSTextCheckingResult.CheckingType.date.rawValue)`; take the last date match; remove the matched range (and a dangling "at"/"on"/"by" before it) from the title; if the match has no time component (detect via the matched text containing no digit followed by am/pm/: and no "noon"/"midnight"; keep it simple and tested), make it a date-only reminder. No match → today's behaviour (no due date). Pure `TaskPhrase.parse(_ text: String, now: Date, calendar: Calendar) -> TaskPhrase` with `title`, `due: DateComponents?`, `hasTime`. Use it inside `PlannerStore.addTask(title:)` so every caller (including future Shortcuts) benefits. While typing, show a small secondary-text hint under the field with the parsed due ("Tomorrow 5:00 PM") when there is one.
2. **Wrap up**: in the Today section, when at least one incomplete task is due today or overdue, show a text button "Move unfinished to tomorrow" (secondary text, SF Symbol `arrow.turn.down.right`). It sets each such reminder's due date to tomorrow, keeping its time of day if it had one, and shows "Moved N to tomorrow" with an Undo button for 5 s (undo restores the previous due components). Pure helper `PlannerStore.rolledToTomorrow(_ components: DateComponents?, now:, calendar:) -> DateComponents`.
3. **Note line to task**: in the Notes section, Command-Return turns the line under the caret into a task (through `addTask`, so dates parse) and prefixes that line with "→ " so it's visibly done. Use SwiftUI `.onKeyPress(.return, phases: .down)` checking `.command` in modifiers (macOS 15 target). B4's panel shortcut handler already ignores keys while a text view is first responder; verify that and don't break it.
4. **Meeting Join**: add `joinURL: URL?` to `PlannerEvent`, found from `event.url`, then the first match in `location`, then `notes`, for hosts `zoom.us`, `*.zoom.us`, `meet.google.com`, `teams.microsoft.com`, `teams.live.com`, `*.webex.com`, `whereby.com`, `around.co` (https only). Pure `PlannerStore.joinURL(url:location:notes:) -> URL?`. In Day's event row, a "Join" pill (SF Symbol `video.fill`) for events with a join URL that start within 10 minutes or are in progress. In the closed notch, the agenda ear's meeting state is unchanged (no button there).

## Owned files
`Planner/PlannerStore.swift`, `Planner/PlannerView.swift` (Today and Notes sections only, NOT the focus section, which D2 owns), `Planner/PlannerNotes.swift` if needed, new `Planner/TaskPhrase.swift`.

## Acceptance
- `TaskPhraseTests`: "call mom tomorrow at 5pm" → title "call mom", tomorrow 17:00, hasTime; "pay rent on friday" → date-only; "buy milk" → no due; "meet at 3" style ambiguity documented by a test of whatever NSDataDetector returns.
- `PlannerStoreTests` (extend): `rolledToTomorrow` keeps time, date-only stays date-only, overdue from last week lands tomorrow; `joinURL` precedence and host allow-list (rejects http and unknown hosts).
- Build passes; full suite passes.

## Planner corrections (binding: these override anything above that conflicts)
Read `docs/plans/round3/review-fable.md`: the section "Rules for all five plans" (G1 to G4) and the block "Planner corrections (D3)". Every numbered correction there is binding. Also honour the merge-order table at the end of that file.
