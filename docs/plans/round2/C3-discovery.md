# C3. Local hookless agent discovery

Tier: Gemini 4 Hydrogen medium. Worktree `.claude/worktrees/gem-c3`, branch `gem/c3`.

## Why
Hooks need setup and some agents have none. Agents already running on this Mac should appear without any setup, read-only: busy/idle presence and jump-to-terminal, no approvals.

## Behaviour
1. **Scan** every 10 s (and once at launch), off the main thread: list this user's processes with `sysctl` (`KERN_PROC_UID`) or `/bin/ps -axo pid=,ppid=,comm=` via `runProcessWithTimeout` (2 s). Match the executable name (basename of `comm`, and for node-based CLIs the script path in the args) against a fixed list: `claude`, `codex`, `gemini`, `opencode`, `aider`, `cursor-agent`, `amp`, `goose`, `qwen`.
2. **Skip** a process when any of these is true:
   - it (or an ancestor up to 6 levels) is the host process of a hooked session (`SessionData.hostProcessId` / `claudeProcessId`), or its pid is already known;
   - Herdr lists an agent in the same terminal (match by cwd + kind against `HerdrService.shared.unhookedAgents`), to avoid duplicates;
   - it is `claude` and its environment's `CLAUDE_CONFIG_DIR` (read with `sysctl` `KERN_PROCARGS2`, same-user only) resolves to an excluded ("Never touch") account, or is unset/empty while the default `~/.claude` account is excluded. If the environment can't be read, skip it (fail closed);
   - it's a child helper (its parent is the same agent binary).
3. **Working directory** of each process: `proc_pidinfo(pid, PROC_PIDVNODEPATHINFO, ...)` → `pvi_cdir.vip_path`.
4. **Mood**: CPU time delta between scans (`proc_pidinfo` `PROC_PIDTASKINFO`, `pti_total_user + pti_total_system`); more than 2% of the interval → `.working`, else `.idle`.
5. **Show** them in the Fleet flock after Herdr agents: title `<cwd last component> · <name>`, caption mood label plus "(no hooks)". Clicking jumps to the hosting terminal app using the existing process-ancestry lookup in `TerminalJumpService` (make `terminalProcessID(hosting:)` internal, or add a small `jump(toProcess:)` wrapper).
6. Setting "Show agents without hooks" (Settings → General, default on); off stops the scanner.

## Design
- New `Services/ProcessDiscoveryService.swift` (`@MainActor @Observable`, `static let shared`, `private(set) var agents: [DiscoveredAgent]`, `start()`, `stop()`), with pure, unit-tested helpers: `isAgentExecutable(_ comm: String, args: [String]) -> String?`, `mood(cpuDelta: Double, interval: Double) -> PetMood`, `shouldSkipClaude(configDir: String?, excludedKeys: Set<String>, defaultKey: String) -> Bool`, `parseProcArgs2(_ data: Data) -> (args: [String], env: [String: String])`.
- `ExpandedPanelView.flockMembers`: append discovered agents (ids prefixed `proc:`), and route their selection to the jump wrapper; extend `selectFlockMember`.
- Start the service from `AppDelegate` after `HerdrService.shared.startPolling()`.

## Owned files
New `ProcessDiscoveryService.swift`, `TerminalJumpService.swift` (visibility of the ancestry helper / wrapper only), `ExpandedPanelView.swift` (`flockMembers` and `selectFlockMember` only), `AppDelegate.swift` (one line), `SettingsGeneralView.swift` (one row), `AppSettings.swift` (one key, after `showDispatchSectionKey`).

## Acceptance
- `ProcessDiscoveryTests`: executable matching (incl. node script path), mood threshold, Never-touch skip table (excluded explicit dir; unset env with default excluded; unreadable env → skip), `KERN_PROCARGS2` parsing on a synthetic buffer.
- Build passes; full suite no new failures.

## Planner corrections (binding: these override anything above that conflicts)
1. **Listing**: use `/bin/ps -axo pid=,ppid=,tty=,comm=` (the kernel name for Claude is its version number, so `sysctl` names never match). Match the case-sensitive basename of `comm` against the list. Require a real tty (skip `??`), which drops daemons such as Codex app-server. Skip our own process and all descendants of our pid (Rewrite's `claude -p` children).
2. **CPU time**: `PROC_PIDTASKINFO` times are Mach absolute-time ticks on Apple silicon; convert with `mach_timebase_info` (numer/denom) before comparing to the interval.
3. **Never touch, fail closed**: read the target's environment with `KERN_PROCARGS2` and return ONLY the `CLAUDE_CONFIG_DIR` value as a tri-state: `.set(path)`, `.unset`, `.unreadable`. Never return or store any other environment variable. Skip when `.unreadable`; when `.set`, resolve relative paths against the process cwd and compare `ClaudeAccountStore.key(for:)` with the excluded keys; when `.unset`, the profile is plain `~/.claude` (NOT the app's "default" account) — skip if that key is excluded. Also skip any process whose ancestor is a skipped claude.
4. **Duplicates**: also dedupe against hooked sessions by (cwd, provider) where provider maps claude→.claude, codex→.codex, devin→.devin, since `hostProcessId` arrives only on SessionStart/UserPromptSubmit.
5. **Consent**: start scanning only when `AppSettings` setup is completed (`setupCompleted`, from B1) and the setting is on; register the setting default (on) in `registerDefaults`. Add a row to the Privacy page ("Lists running agent processes on this Mac (names and folders only): on/off") in `Views/PrivacySettingsView.swift` (from B2) — one row, owned for that only.
6. Pure helpers are `nonisolated`.
