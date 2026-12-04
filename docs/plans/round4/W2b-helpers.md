# W2b: helpers (subagents) inside a hooked session

Worktree `.claude/worktrees/gem-w2b`, branch `gem/w2b`. Read `docs/plans/round4/00-rules.md` first. Starts after W1 is merged and can run in parallel with W2a.

## Facts
- Claude Code (2.1.335) has `SubagentStart` and `SubagentStop` hook events.
- NotchDeck registers `SubagentStop` only (`notchi/notchi/Services/HookInstaller.swift` ~L176).
- **Bug:** `SessionStore.process` (`notchi/notchi/Services/SessionStore.swift` ~L300) handles `.stop, .subagentStop` together, so a helper finishing marks the *parent* session idle while it is still working.

## Owned files
- `notchi/notchi/Services/HookInstaller.swift`: add `("SubagentStart", withoutMatcher)` next to SubagentStop.
- `notchi/notchi/Resources/notchi-hook.sh`: add `'SubagentStart': 'processing'` to `status_map`, and forward `agent_id` and `agent_type` from the hook input when present. Read the script to see how fields are copied into `output`.
- `notchi/notchi/Models/HookEvent.swift`: add `case subagentStarted = "SubagentStart"`, decode the optional `agent_id` / `agent_type`, and map them in the provider normalisation (follow how `SubagentStop` flows through `ClaudeProviderAdapter`).
- `notchi/notchi/Models/SessionData.swift`: `private(set) var runningHelpers: Set<String>`, plus insert, remove and clear methods.
- `notchi/notchi/Services/SessionStore.swift`: the event handling.
- `notchi/notchi/Views/GlowPetView.swift`: FlockStrip caption only; W1 will have changed this file, so rebase on it.
- `notchi/notchi/Views/ExpandedPanelView.swift`: the session header line only.
- `notchi/notchi/Services/NotchiStateMachine.swift`: only if new cases must be handled there.
- new `notchi/Tests/SubagentHelpersTests.swift`

## Changes
1. **SubagentStart:** insert `agent_id` into `runningHelpers`, falling back to `tool_use_id` or a UUID when the id is missing. Don't change the parent's task.
2. **SubagentStop:** remove that id. **Do not** set the parent idle: split `.subagentStop` out of the `.stop` case. Keep any other bookkeeping `.stop` does only if it's correct for subagents. Read the code; when in doubt, leave the parent untouched.
3. **Stop and SessionEnd:** clear `runningHelpers`.
4. **Display:** when `runningHelpers.count > 0`, the flock caption appends `" · +N helpers"` and the session's activity header shows "N helpers running". Localize with plural inflection (`^[\(n) helper](inflect: true)` or the pattern the codebase uses), translated per rule 7.
5. **Hooks:** existing installs get the new hook the next time hooks are installed or repaired. Follow how the installer adds events today; don't force a rewrite of user settings beyond what the installer already does. Excluded ("Never touch") profiles are never written.

## Acceptance
- Tests:
  - start, start, stop gives 1;
  - Stop clears;
  - a SubagentStop no longer idles a working parent;
  - a missing `agent_id` still counts and clears;
  - the hook installer includes SubagentStart (follow the existing installer tests' pattern).
- The build succeeds and the full suite has no new failures.
