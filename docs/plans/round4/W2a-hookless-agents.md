# W2a: agents without hooks show real state (opt-in)

Worktree `.claude/worktrees/gem-w2a`, branch `gem/w2a`. Read `docs/plans/round4/00-rules.md` first. Starts after W1 is merged.

## Goal
Claude processes the process scan finds without hooks, and Herdr panes, should show what they are doing:
- last prompt, last reply, model, context tokens, uptime;
- a real busy/idle/needs-you state.

All of it comes from their own files, and only when the user opts in. Today the flock shows a folder name, "claude" and a CPU-guessed mood.

## Owned files
- `lazynotch/lazynotch/Services/ProcessDiscoveryService.swift`
- new `lazynotch/lazynotch/Services/HooklessAgentActivity.swift`, holding the session-file reader and the tail reader
- `lazynotch/lazynotch/Services/HerdrService.swift`
- `lazynotch/lazynotch/Core/AppSettings.swift`, for one new key
- `lazynotch/lazynotch/Views/PrivacySettingsView.swift`, for one new row
- `lazynotch/lazynotch/Views/ExpandedPanelView.swift`: the flock member build (~L537–571), the click handler (~L579–596), and a new small detail view in a new file `lazynotch/lazynotch/Views/HooklessAgentDetailView.swift`
- new tests: `lazynotch/Tests/HooklessAgentActivityTests.swift`, using fixture JSON and JSONL written to a temp dir inside the test

## A0. Privacy opt-in (do this first)
- **Setting:** new key `AppSettings.readHooklessAgentActivityKey`, default **false**, registered in `registerDefaults`.
- **Privacy row:** add it to `PrivacySettingsView` right under the "Lists running agent processes…" row, with the same row style. Copy: "Shows what agents without hooks are doing (reads their last prompt and reply from their session files on this Mac)".
- **Off:** behaviour is exactly as today.
- **On:** the readers below run, but never for an account in `ClaudeAccountStore.excludedKeys()`. Reuse the existing `shouldSkipClaude` check the scan already does.
- **Files read:** only `sessions/<pid>.json` and the transcript `.jsonl`. **Never** read `sessions/*.key` files.
- **Strings:** new strings need 5-locale translations (rule 7).

## A1. Unhooked Claude
1. **Config dir:** in `parseProcArgs2` / the scan, keep the process's `CLAUDE_CONFIG_DIR` on `DiscoveredAgent` (new optional `configDir`). Unset means `~/.claude`; don't use `ClaudeConfigDirectoryResolver`.
2. **`ClaudeProcessSessionReader.read(pid:configDir:processStart:)`** parses `<configDir>/sessions/<pid>.json`.
   - **Fields:** all optional: `sessionId`, `cwd`, `name`, `startedAt` (ms epoch), `status`, `statusUpdatedAt`, `procStart`.
   - **Stale-pid check:** reject the file unless `procStart` matches the process's real start within ±2 s. `procStart` is a UTC ctime string like `"Mon Nov 30 06:06:43 2026"` (two spaces before a single-digit day). Get the real start from `proc_pidinfo` `PROC_PIDTBSDINFO` `pbi_start_tvsec`.
   - **Status:** `busy` → working; `idle` → idle; `waiting`, `needs_user`, `blocked` or anything containing "need" → needsYou; unknown → the existing CPU mood.
3. **Transcript:** find `<configDir>/projects/*/<sessionId>.jsonl`, by session id with one directory listing, never a mangled cwd.
4. **`TranscriptTail.read(path:maxBytes: 256_000)`:** stateless; reads only the last 256 KB. It returns:
   - the last user prompt text (skip tool results, meta and `<command-` messages);
   - the last assistant text (first ~300 chars);
   - `message.model` of the last assistant entry;
   - the last `usage`, from which context tokens = input + cache_creation + cache_read.
   - Cache by `(path, size, mtime)` inside the scan so unchanged files aren't re-read.
5. **Where it runs:** in the existing detached scan (every 10 s). Attach the result to `DiscoveredAgent` as `activity: HooklessActivity?`.

## A3. Herdr agents
- Herdr-only members get `isUnhooked: true`.
- They respect `showHooklessAgentsKey` the same way discovered agents do: hide when it's off.
- Stop dropping claude and codex kinds from `HerdrService.unhookedAgents` when no hooked session has that pane (today `hookedKinds` drops them unconditionally). Keep excluding panes that a hooked session already owns, as `flockMembers` does via `hookedPanes`.

## A5. Detail view
- **Click:** when the opt-in is on and a member has activity, clicking an unhooked or Herdr member shows `HooklessAgentDetailView` in the panel. Use the same slot and back behaviour as `showingSessionActivity`, with a Back affordance like the existing page.
- **Content:**
  - folder name and agent kind;
  - state;
  - uptime (from `startedAt`);
  - model;
  - context tokens (the existing `ContextUsageBar` if suitable);
  - last prompt (style like `UserPromptBubbleView` or a plain row);
  - last reply.
- **Buttons:**
  - **Jump:** today's `TerminalJumpService.jump(toProcess:)` or `HerdrService.focus`.
  - **Reply:** Herdr only, via `HerdrService.prompt` / `AgentReplyField`.
  - **Copy path.**
- **Opt-in off:** clicking keeps today's behaviour (jump).
- **Flock caption:** with activity it reads `"<model short name> · <mood label>"`; the `startedAt` feeds `FlockMember.startedAt` for the time capsule.

## Acceptance
- With the opt-in off, nothing reads session files or transcripts. Test with a reader double, or assert the scan path is gated.
- Tests cover:
  - session-file parsing with missing fields;
  - a stale `procStart` rejected;
  - the status mapping;
  - the tail reader getting the last prompt, reply, model and context from a fixture JSONL, including when the file is larger than `maxBytes`.
- Excluded accounts are never read (test).
- The build succeeds and the full suite has no new failures.
