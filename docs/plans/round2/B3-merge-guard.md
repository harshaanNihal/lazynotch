# B3. Merge Guard: collision warnings, change badge, worktree option

Tier: Gemini 4 Hydrogen high. Worktree `.claude/worktrees/gem-b3`, branch `gem/b3`.

## Why
When several agents work in the same repo, the first thing that breaks is the shared working tree: two agents editing the same file, or one agent's changes trampling another's. No notch monitor detects this.

## Behaviour
1. **Touched files per session**: record file paths from tool events. For `preToolUse` events whose tool is `Edit`, `Write`, `MultiEdit`, `NotebookEdit` (Claude) or the Codex/Devin equivalents present in `toolInput` (`file_path`, `path`, `notebook_path`), store the absolute path (resolve relative paths against the session cwd) with a timestamp on the session. Keep the last 200 per session. Add this as an additive property + one method on `SessionData` (`touchedFiles: [String: Date]`, `noteTouchedFile(_:at:)`) and a one-line call where `SessionStore` records pre-tool-use (`session.recordPreToolUse(...)`).
2. **Collision detection** (pure, unit-tested): `MergeGuard.collisions(sessions: [(id: String, repoRoot: String?, worktreeRoot: String?, touched: [String: Date])], now: Date, window: TimeInterval = 15 * 60) -> [Collision]` where a collision is either
   - **same file**: two live sessions touched the same absolute path within the window → severity "file";
   - **same tree**: two live sessions whose working directories resolve to the same worktree root (not just the same repo) and both touched any file within the window → severity "tree".
   Repo/worktree roots: use `GitBranchReader` (it already resolves `.git` and `commondir` for worktrees); add a small helper if needed that returns the worktree root for a cwd, cached per cwd.
3. **UI**:
   - Flock strip (`Views/GlowPetView.swift`, `FlockStrip`): creatures involved in a collision get a small red link icon (SF Symbol `link`) beside their caption; caption reads "same file" or "same tree". Add an optional `collision: String?` to `FlockMember`.
   - Fleet view: a one-line red banner under the flock strip: "2 agents editing Sources/App.swift" (file) or "2 agents in the same working tree" (tree), with a button "Show both" that jumps to each session's terminal one after another (reuse `TerminalJumpService.shared.jump(to:)`).
   - Per-repo mute: a context menu on the banner "Mute for this repo" stores the repo root in UserDefaults; muted repos produce no banner (badges still show).
4. **Change badge**: when a session's task goes idle after working, compute `git diff --numstat` for its worktree (only files touched by that session if any were recorded, else the whole tree), off the main thread, throttled to once per 30 s per worktree, via `runProcessWithTimeout` (`/usr/bin/git`, 5 s timeout). Show "+142 −38 · 4 files" in the session header (inline header in `ExpandedPanelView.swift`, same HStack where the mode badge is). Clicking it opens the worktree in the user's default diff tool: run `git difftool --dir-diff` only if `git config diff.tool` is set; otherwise open the worktree folder in Finder. Never run git commands that write.
5. **Worktree option in Dispatch** (`Views/DispatchView.swift`): a checkbox "Use a new git worktree" (default off). When on and the chosen folder is inside a git repo: create `<repo>/../<repo-name>-<short-task-slug>` with `git worktree add -b notchdeck/<slug> <path>` (run via `runProcessWithTimeout`, 15 s), then dispatch into that path. Validate: slug is `[a-z0-9-]{1,40}` derived from the task; refuse if the path exists; show the error inline.

## Owned files
New `Services/MergeGuard.swift`, `SessionData.swift` (additive only), one-line call in `SessionStore.swift`, `GlowPetView.swift` (`FlockMember`/`FlockStrip` only), `ExpandedPanelView.swift` (banner directly under the FlockStrip block, and the change badge in the session header HStack), `DispatchView.swift`, `HerdrService.swift` (only if dispatch needs a path parameter change), `GitBranchReader.swift` (additive helper).

## Acceptance
- `MergeGuardTests`: same-file within window → file collision; outside window → none; same worktree root + both active → tree collision; different worktrees of one repo touching different files → none; muted repo filtered at the banner level (test the filter function); slug derivation and validation.
- `numstat` parsing test (pure function over sample output, including binary files `-	-	path`).
- Build passes; full suite no new failures.

## Planner corrections (binding: these override anything above that conflicts)
1. `runProcessWithTimeout` has no cwd and no exit status and drops stderr: always pass `-C <root>` to git; detect `worktree add` success by checking the new path exists afterwards.
2. **The numstat command, exactly:** `/usr/bin/git --no-optional-locks -C <worktreeRoot> diff --numstat --no-ext-diff --no-textconv HEAD -- <paths…>` with environment `GIT_TERMINAL_PROMPT=0`, `GIT_OPTIONAL_LOCKS=0`, `HOME` and `PATH=/usr/bin:/bin`, 5 s timeout. Untracked files are not counted, so the badge reads "+142 −38 · 4 files uncommitted".
3. **Cut `git difftool`.** Clicking the badge opens the worktree folder in Finder (`NSWorkspace.shared.activateFileViewerSelecting`).
4. The only git command that writes is `git worktree add` in Dispatch, only when the user ticked the checkbox; timeout 60 s. Slug fallback when the task has no ASCII letters/digits: `task-<unix-timestamp>`. Trigger the diff on the session's `.stop` event (not `.subagentStop`).
5. Declare `var collision: String? = nil` on `FlockMember` so existing initialisers compile. Codex has no PreToolUse hooks (its events are transcript-parsed): record touched files for Claude and Devin; note Codex as not covered in the report.
6. Your `ExpandedPanelView` edits: the banner immediately after the `FlockStrip(...)` block; the badge immediately after `ModeBadgeView` in the session header HStack.
