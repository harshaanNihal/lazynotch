# A3. Risk-tiered permission cards, safe auto-allow rules, audit log

Tier: Gemini 4 Hydrogen high (security-sensitive). Worktree: `.claude/worktrees/gem-a3`, branch `gem/a3-policy`.

## Why
Permission fatigue pushes developers to `--dangerously-skip-permissions`. Users want low-risk requests handled and dangerous ones flagged. Every decision must be auditable.

## How permission requests flow today (verified)
`IntegrationCoordinator.start` (Services/IntegrationCoordinator.swift ~line 94) normalizes each envelope to a `HookEvent`; when `event.interactionRequestId` is set it registers the request with `HookInteractionResponseBroker`, enqueues the event for the UI, and blocks on `waitForResponse` (up to `HookInteractionRequest.responseWaitTimeout`). The user's answer goes through `SessionStore.answerPermissionRequest`, which builds JSON with `HookInteractionResponse.makePermissionRequestResponse(decision:hookEventName:toolInput:permissionSuggestions:)` and submits it to the broker. `HookEvent` carries `tool`, `toolInput`, `permissionMode`, `permissionSuggestions`, `cwd`.

## Behaviour
1. **Classifier** (pure, deterministic, no network): `PermissionRisk.classify(tool: String?, toolInput: [String: Any]?, cwd: String) -> PermissionRisk` with `.safe`, `.review`, `.danger` and a short human reason.
   - `.safe`: tools `Read`, `Glob`, `Grep`, `LS`, `NotebookRead`, `WebSearch`; `Bash` only when the whole command is a single allow-listed read-only invocation: `git status|diff|log|show|branch` (no other args that write, e.g. no `-D`, no `--delete`), `ls`, `pwd`, `cat`, `head`, `tail`, `wc`, `rg`, `grep`, `find` without `-delete`/`-exec`, `swift test`, `xcodebuild test`, `npm test`, `pnpm test`, `yarn test`, `pytest`, `go test`, `cargo test`.
   - Any shell metacharacter makes a Bash command at least `.review`: `;`, `&&`, `||`, `|`, `` ` ``, `$(`, `>`, `<`, `&` (background), newline.
   - `.danger`: `rm -rf`/`rm -fr`, `sudo`, `curl … | sh`/`bash`, `chmod -R`, `git push --force`/`-f`, `git reset --hard`, `git clean -f`, `dd`, `mkfs`, writing outside `cwd`, any path touching `.env`, `.ssh`, `id_rsa`, `.aws`, `.gnupg`, `Keychains`.
   - Everything else (writes inside `cwd`, other tools, MCP tools) is `.review`.
2. **Cards**: in the existing permission prompt UI (`notchi/notchi/UI/QuestionPromptView.swift` and the Fleet permission row), show a tint and reason: safe = lime chip "Read-only", review = no tint, danger = red chip with the reason ("Deletes files recursively"). Never colour danger amber (amber means "needs you", which every request already does).
3. **Auto-allow rule** (opt-in, OFF by default): Settings → "Approvals" screen with a toggle "Automatically allow read-only requests". When on, a `.safe` request is answered immediately in `IntegrationCoordinator.start` before the event reaches the UI: build `makePermissionRequestResponse(decision: .allowOnce, …)` and return it, and do NOT block. The event is still recorded in the audit log and the session's activity feed shows "Auto-allowed: <tool> (read-only)". `.review` and `.danger` always go to the user. Never auto-deny. Never auto-allow for an excluded account's session (sessions carry `claudeConfigDir`).
4. **Approve all safe (N)**: when more than one session is waiting and at least one pending request is `.safe`, the Fleet view shows a button that allows every pending `.safe` request (and only those) in one click.
5. **Audit log**: append one JSON line per decision (auto or manual) to `~/Library/Application Support/Notchi/approvals.jsonl` (create the folder if missing; same folder as `planner-notes.md`): `{time, provider, sessionId, cwd, tool, risk, decision: allow|deny|allow_remember, by: auto|user, summary}` where `summary` is the tool name plus at most the first 120 characters of the command or file path, never full file contents. Rotate when the file exceeds 5 MB (rename to `.1`, keep one). Settings → Approvals shows the last 50 entries (newest first) and a "Reveal log in Finder" button.

## Design
- New `notchi/notchi/Services/PermissionPolicy.swift`: `enum PermissionRisk`, the classifier, `struct ApprovalRecord: Codable`, `final class ApprovalLog` (append/rotate/read last N, file URL injectable for tests).
- New `notchi/notchi/Views/ApprovalsSettingsView.swift` + a `SettingsScreen` case and a row in `PanelSettingsView.swift`.
- Setting key `autoAllowReadOnlyKey` in `AppSettings.swift`, default false.
- Minimal insertions: `IntegrationCoordinator.start` (auto-allow short-circuit), `SessionStore.answerPermissionRequest` (log manual decisions), `QuestionPromptView.swift` (risk chip), Fleet "Approve all safe" button in `ExpandedPanelView.swift` (smallest possible insertion, near the existing permission prompt).

## Acceptance
- `PermissionPolicyTests` with at least 25 table cases: every metacharacter forces review; every danger pattern; `git status` safe, `git push` review, `git push --force` danger; `find . -delete` danger; `cat ~/.ssh/id_rsa` danger; `Read` safe; `Write` inside cwd review; `Write` outside cwd danger.
- `ApprovalLogTests`: append, read last N newest-first, rotation at the size limit (use a tiny limit in the test).
- With the toggle off, behaviour is identical to today.
- Build passes; full suite no new failures.
