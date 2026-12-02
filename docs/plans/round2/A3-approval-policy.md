# A3. Risk-tiered permission cards, approve-all-read-only, audit log

Tier: Gemini 4 Hydrogen high (security-sensitive). Worktree: `.claude/worktrees/gem-a3`, branch `gem/a3-policy`.

## Why
Permission fatigue pushes developers to `--dangerously-skip-permissions`. Users want low-risk requests handled and dangerous ones flagged. Every decision must be auditable.

## How permission requests flow today (verified)
`IntegrationCoordinator.start` (Services/IntegrationCoordinator.swift ~line 94) normalizes each envelope to a `HookEvent`; when `event.interactionRequestId` is set it registers the request with `HookInteractionResponseBroker`, enqueues the event for the UI, and blocks on `waitForResponse` (up to `HookInteractionRequest.responseWaitTimeout`). The user's answer goes through `SessionStore.answerPermissionRequest`, which builds JSON with `HookInteractionResponse.makePermissionRequestResponse(decision:hookEventName:toolInput:permissionSuggestions:)` and submits it to the broker. `HookEvent` carries `tool`, `toolInput`, `permissionMode`, `permissionSuggestions`, `cwd`.

## Behaviour (this pass: NO automatic approvals; every decision is a user click)
1. **Classifier** (pure, deterministic, no network, all types `nonisolated`): `PermissionRisk.classify(tool: String?, toolInput: [String: Any]?, cwd: String, home: String) -> (risk: PermissionRisk, reason: String)` with `.safe`, `.review`, `.danger`. Evaluate in this order and stop at the first match:
   1. **Danger first, for every tool.** Any string value in `toolInput` (command, file_path, path, pattern, url) that references `.env`, `.ssh`, `id_rsa`, `id_ed25519`, `.aws`, `.gnupg`, `Keychains`, `.netrc`, or `.git/config` → `.danger`. For Bash, these substrings anywhere in the command → `.danger`: `rm -r`, `rm -f`, `rm -rf`, `rm -fr`, `sudo`, `| sh`, `| bash`, `|sh`, `|bash`, `chmod -R`, `chown -R`, `git push --force`, `git push -f`, `git reset --hard`, `git clean -f`, `git clean -fd`, ` dd `, `mkfs`, `diskutil erase`, `launchctl`, `> /dev/`. Write/Edit/MultiEdit/NotebookEdit whose target path resolves outside `cwd` → `.danger`.
   2. **Read-only file tools.** `Read`, `Glob`, `Grep`, `LS`, `NotebookRead` are `.safe` only if every path argument (resolve `~` with `home`, make relative paths absolute against `cwd`, standardize, resolve `..`) is inside `cwd`. Otherwise `.review`.
   3. **Bash.** `.safe` only if ALL of these hold, else `.review`:
      - The command uses only characters from `[A-Za-z0-9 _./:=@,+-]` (so any quote, backslash, `$`, `;`, `&`, `|`, `<`, `>`, backtick, `*`, `?`, `~`, newline, tab, parentheses or braces → `.review`).
      - The first word is not an assignment (`X=y cmd` → `.review`).
      - It matches exactly one of these shapes, with no other words or flags: `pwd`; `ls` with optional flags from `{-l,-a,-la,-al,-1,-R}` and optional paths; `git status` (optional `-s`/`--short`/`-sb`); `git diff` (optional `--stat`, `--name-only`, `--cached`, paths; NO flag starting with `--output`, `--ext-diff`, `--textconv`); `git log` (optional `--oneline`, `-n <digits>`, `-<digits>`; nothing else); `git show` (optional `--stat`, one revision-like token of `[A-Za-z0-9._^~/-]`); `git branch` with no arguments or only `--list`/`-a`/`-v`; `cat`/`head`/`tail`/`wc` with optional `-n <digits>`/`-l`/`-c` and paths. Every path argument must resolve inside `cwd` as in step 2.
      - Explicitly NOT safe: any test runner (`npm`, `pnpm`, `yarn`, `pytest`, `go`, `cargo`, `swift`, `xcodebuild`, `make`), `find`, `rg`, `grep` (flags like `--pre`, `-exec`, `-delete` make them executors). They are `.review`.
   4. **Everything else** (other tools, MCP tools, WebFetch, WebSearch, Write/Edit inside `cwd`) → `.review`.
2. **Cards**: in the permission prompt (`notchi/notchi/UI/QuestionPromptView.swift`) show a chip: safe = lime "Read-only", danger = red chip with the reason (e.g. "Deletes files recursively", "Touches ~/.ssh"), review = no chip. Never amber.
3. **Approve all safe (N)**: when two or more sessions have a pending permission request and at least one is `.safe`, the Fleet view shows a button "Approve N read-only". On click, re-classify each pending request at that moment (not the cached value) and answer only those still `.safe` via the same path as a manual "Yes" (`SessionStore.answerPermissionRequest` / the code the prompt's Yes button uses). Never touch sessions of excluded ("Never touch") accounts: resolve with `SessionData.claudeConfigDirectory` and `ClaudeAccountStore.key(for:)`; if it can't be resolved, skip that session (fail closed).
4. **No automatic approvals in this pass.** Do NOT add an auto-allow setting and do NOT change `IntegrationCoordinator`. (Deferred until the classifier has been reviewed in use.)
5. **Audit log**: one JSON line per decision the user makes (allow, allow & remember, deny, and the deny that happens when a pending request is cancelled because the panel collapsed: `SessionStore.cancelPendingQuestion`). Write only after `HookInteractionResponseBroker.submitResponse` returns true. File: `~/Library/Application Support/Notchi/approvals.jsonl`. Record `{time, provider, sessionId, cwd, tool, risk, decision: allow|allow_remember|deny, by: user|approve_all|collapsed, summary}`; `summary` = tool name plus at most the first 120 characters of the command or path, never file contents. Rotate at 5 MB (rename to `.1`, keep one). Settings → Approvals screen lists the last 50 entries newest-first with a "Reveal in Finder" button.
   - `ApprovalLog` takes its file URL in `init`; `ApprovalLog.shared` uses the real path but is a no-op when running under XCTest (`NSClassFromString("XCTestCase") != nil`), so `SessionStoreTests` never writes to `~/Library`.

## Design
- New `notchi/notchi/Services/PermissionPolicy.swift`: `PermissionRisk`, the classifier, `ApprovalRecord: Codable`, `ApprovalLog` (all `nonisolated`).
- Plumbing: add `tool: String?`, `toolInput: [String: AnyCodable]?` (already there? check) and `cwd: String` to `PendingQuestionResponseContext` (`notchi/notchi/Models/SessionData.swift`, struct near line 567) where it is built in `SessionStore` for permission requests. Additive change only.
- New `notchi/notchi/Views/ApprovalsSettingsView.swift`; add a `case approvals` to `Models/SettingsScreen.swift` at the END of the enum; add its row in `PanelSettingsView.swift` immediately after the last existing row in the main list (append, don't reorder).
- Minimal insertions: `QuestionPromptView.swift` (chip), `SessionStore.answerPermissionRequest` and `cancelPendingQuestion` (log), `ExpandedPanelView.swift` (the approve-all button, placed directly above the existing permission prompt block).

## Acceptance
- `PermissionPolicyTests` with at least 35 table cases, including: each forbidden character forces review; each danger pattern; `git status` safe; `git push` review; `git push --force` danger; `git diff --output=x` review; `git branch -D x` review; `rg --pre sh x` review; `find . -delete` danger-or-review (never safe); `npm test` review; `X=1 ls` review; `cat ~/.ssh/id_rsa` danger; `Read` of `<cwd>/a.swift` safe; `Read` of `/etc/hosts` review; `Read` of `~/.ssh/id_rsa` danger; `Write` inside cwd review; `Write` outside cwd danger; `ls ../..` review.
- `ApprovalLogTests`: append, read last N newest-first, rotation at the size limit (use a tiny limit in the test).
- No code path answers a request without a user click.
- Approve-all-safe skips excluded-account sessions and re-classifies at click time (unit-test the selection function).
- Build passes; full suite no new failures.
