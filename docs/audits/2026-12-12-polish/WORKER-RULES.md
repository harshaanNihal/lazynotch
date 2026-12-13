# Worker rules: polish round, 2026-12-12

## Read before you start
In `docs/audits/2026-12-12-polish/`:
- `decisions.md` (the owner's answers; these are binding)
- `critique.md`
- `polish-backlog.md`
- `gaps.md`

Also read `DESIGN.md` at the repo root.

## Branch and commits
- Work in your own git worktree on a new branch off `planner`, named `polish/<unit>`. If your worktree is not on current `planner`, run `git checkout -b polish/<unit> planner`.
- Commit each backlog or gap item separately, with a message that names the item, for example "fix(notch): focus slot fades under the open panel (backlog #1)".
- End every commit with your own model's trailer, for example `Co-Authored-By: Claude Sonnet 5.5 <noreply@anthropic.com>`.
- Never run a bare `git stash`: the stash is shared with other worktrees.
- Don't merge into planner, and don't push.

## UI changes
- For UI items, first invoke the `impeccable` skill through the Skill tool, in polish mode, and follow its craft guidance.
- This is native SwiftUI, so skip its web detector.
- Polish only, not redesign.
- **No colour changes.** Claude orange and the provider colours are off-limits.
- Keep every feature.
- Make the UI general-audience.
- Mascot code stays in `Mascots/`, plus the one GlowPet hook.

## Shared files
- **No screen captures.** Several workers run at once, and a capture takes over the owner's screen. The orchestrator captures after-shots after merging. In your report, name the surface and state to capture for each item.
- **Don't commit `Localizable.xcstrings` or `InfoPlist.xcstrings`.** If a build changes them, revert that file before you commit. List every new user-facing string in your report; a final localization unit adds them. Write new strings so they are localizable: `Text("…")`, `String(localized:)` or `LocalizedStringResource`.
- **Stay inside the files your brief lists.** If you truly need another file, keep the edit minimal and say so in your report.

## Testing
- Behaviour changes get a behaviour-level test.
- Tests never touch real user state: `UserDefaults.standard`, `~/.claude`, the keychain, the network, or real screen or process scans.
- Run the focused suites first, then the full `CI=1 ./scripts/test.sh all`. It must be green.
- If you build Debug by hand, pass `ENABLE_DEBUG_DYLIB=NO`.

## Report
Keep it under 350 words, and include:
- branch, worktree and commits
- pass and fail counts
- per item: done, skipped or changed, and why
- the files touched outside your list
- the new strings
- the states to capture
