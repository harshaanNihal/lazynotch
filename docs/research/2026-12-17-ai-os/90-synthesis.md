# 90. Synthesis: what Notchfly should take from the "AI OS" round (2026-12-17)

Inputs: `PRODUCT.md`, `DESIGN.md`, `BRIEF.md`, `00-inventory.md`, reports 10 to 50, and
`docs/audits/2026-12-16-interrogate-verdict.md` in the `lazynotch-shots-island` worktree.
Code claims were checked in `../lazynotch-shots-island/lazynotch/lazynotch` (branch `polish/shots-island`, v0.20.1).
Paths below are relative to that folder unless they start with `scripts/` or `lazynotch/Tests/`. Nothing was run or edited.

Short answer: build nothing that looks like an AI OS. None of the five reports read the code, and most of their top
items are already shipped. What is left is a small set that makes the closed notch more truthful: a finished agent you have
not looked at, an agent that has gone quiet, and an honest line about what each provider can and cannot do in the notch.

How to read the source column: R10 #2 means report 10, ranked candidate 2. "n/5" is how many of the five reports raise the
idea. Report 40's own counts ("about 20 sources") are its count of web pages, and it found no HN or Reddit threads, so treat
those as direction, not volume.

## 1. Merged candidate list

Status: **shipped**, **partly** (file given), **missing**.

### A. Attention and state

| ID | Candidate | Sources | User problem | Status in code |
|---|---|---|---|---|
| A1 | Needs-you stays on the closed notch until answered | R40 #1 #8 (its strongest theme), R10 #7. 2/5 | Banners vanish; a missed prompt is a stalled agent | Shipped. `Models/EarModel.swift` forces a waiting creature into an ear; `Views/Island/ClosedNotchMode.swift` puts needs-you first; `Services/SessionReducer.swift:89` keeps `.waiting` after the hook times out |
| A2 | Finished-but-unseen state, separate from idle | R30 #1 (Herdr's done vs idle), R20 #1 (Unread vs Action), R40 (issue #30766), R10 #7. 4/5 | You come back and cannot tell which agents finished since you last looked | Partly. `Models/PetMood.swift` has four moods and none for this; `Models/SessionLifecycle.swift:33` has `lastTurnEndedAt` but no seen time; the done readout lasts 4 s (`Services/EarReadout.swift:20`); Herdr's `done` falls through to idle (`Services/HerdrService.swift:16-19`) |
| A3 | Quiet-agent watchdog: working, but silent for N minutes | R40 #2 (Claude issues #33313, #20138; Codex #8189), R10 complaint 6 ("silent no-op is the worst failure"). 2/5 | An agent blocked in a way hooks do not report looks busy forever | Missing, and today's behaviour misleads. After 300 s with no hook event the reducer sets `.sleeping` (`Services/SessionReducer.swift:79-81`); `isProcessing` is untouched, and a mid-turn session is drawn as working whatever its task (`Models/PetMood.swift:7-10`), so a silently blocked agent glows lime until something else happens. `Services/WaitReminder.swift` covers confirmed waits only. Codex waits are detected only for `require_escalated` calls (`Services/ConversationParser.swift:427,465`); Devin has no transcript parser |
| A4 | Do not alert for the session you are looking at | R10 #1, R20 #9, R30 #9. 3/5 | Alert noise | Shipped. `stayQuietInPane` (default on), `Services/FocusedPane.swift`, `terminalFocused` in `Services/AttentionPolicy.swift` |
| A5 | Quiet hours, macOS Focus-aware routing | R10 #11, R20 #9, R30 #9. 3/5 | Only "blocked" should ring in a meeting | Partly. `Services/QuietFocus.swift` holds finishes during a Notchfly Focus run. No clock schedule, no macOS Focus awareness |
| A6 | Per-event sounds, sound packs | R10 #10, R20 #9, R30 #9, R40 #1. 4/5 | Tell "needs you" from "finished" without looking | Partly. One sound for every event (`Services/SoundService.swift:21`, `Services/AttentionPolicy.swift:189`); custom import exists |
| A7 | Typed attention inbox (Asks / Approvals / Done / Finds as a list) | R20 #1 #8, R30 (four counters). 2/5 | Transient alerts get lost | Partly. The flock strip with needs-you first is the queue (`Views/Fleet/FlockRoster.swift:166`). The missing type is "Done", which is A2. No list of cards |
| A8 | "While you were away" recap, agent-done summary, fleet digest | R20 #3, R30 #3, R40 theme 7 (weak), R50 #8. 4/5 | Returning to five agents with no idea what each did | Partly. Last assistant message, touched files and diff peek are in the feed (`Views/Fleet/SessionFeedView.swift`, `Models/DiffPeek.swift`); Focus-held finishes pill (`Services/QuietFocus.swift`). No "since you last looked" line |

### B. Approvals

| ID | Candidate | Sources | User problem | Status in code |
|---|---|---|---|---|
| B1 | Keyboard approve and deny, option keys, batch-approve safe, guard on destructive commands | R10 #2, R30 #2 #13, R40 #3. 3/5 | Requests stack up; a stray key approves `rm -rf` | Shipped. `UI/QuestionPromptView.swift`, `Services/PermissionPolicy.swift` (armed second press, approve-all-safe covers read-only only). Touch ID is the only missing variant |
| B2 | Plan, diff and command preview; answer questions in the notch | R10 #3, R20 #2, R30 #5, R40 #10. 4/5 | Approving blind | Shipped, Claude only |
| B3 | Deny with a reason the agent reads | R20 #2 (handup), R30 (Vibe Island plan feedback). 2/5 | After a deny you still switch to the terminal to say why | Missing. The reply is the fixed text "User denied this action." (`Services/HookInteraction.swift:224`) |
| B4 | Always-allow an exact command; rule suggestions from history | R20 #4, R30 #2, R40 #3 (Anthropic: users accept 93% of prompts). 3/5 | Approval fatigue | Partly. Allow-and-remember writes Claude's own `permission_suggestions` with scope (`Services/SessionStore+Approvals.swift`); history is in `approvals.jsonl` (`Views/ApprovalsSettingsView.swift`). Nothing mines the history |
| B5 | Codex and Devin approvals in the notch | R10 complaint 6, R30 (table stakes; Coucou does it for Codex). 2/5 | A Codex approval needs the terminal | Missing. `permissionPrompts` is true only for Claude (`Services/ClaudeIntegration.swift:16`); Codex installs three hook events |
| B6 | Honest per-provider capability line | R10 #4. 1/5 | Users assume approvals are covered when they are not | Partly. The card says "Answer in Codex" (`UI/QuestionPromptView.swift:103`), but `ProviderCapabilities` (`Services/ProviderIntegration.swift:12`) is not shown in Settings or Setup |
| B7 | Hooks fail open; hook health; delivery self-test | R10 #5, R40 #2. 2/5 | A closed notch app must never block an agent | Shipped. `Resources/lazynotch-hook.sh:7`, `Services/HookHealthService.swift`, `Views/Settings/SetupHookTest.swift` |

### C. Reach

| ID | Candidate | Sources | User problem | Status in code |
|---|---|---|---|---|
| C1 | Jump to the exact pane | R10 #6, R20, R30 #7, R40 #9. 4/5 | Finding the blocked pane | Shipped. `Services/TerminalBackends.swift`, `Services/TerminalJumpService.swift`. Reply works on Herdr, tmux and WezTerm only |
| C2 | Phone notify or approve | R10 #13, R20 (rejected as a default), R30 #8, R40 #4. 4/5 | Agents block while you are away from the desk | Missing |
| C3 | SSH or remote session monitoring | R10 #14, R20 #10, R30 (Orca). 3/5 | Agents on another machine are invisible | Missing |
| C4 | Notch-less display bar, hover delay, fullscreen behaviour | R10 #9. 1/5 | Accidental opens, covered video | Shipped as options: `usePillOnNotchlessScreens`, `expandOnHover` (off), `hideInFullscreen` (`Services/DisplayPolicy.swift`). No hover delay slider |

### D. Cost, limits, repo state

| ID | Candidate | Sources | User problem | Status in code |
|---|---|---|---|---|
| D1 | Warn before the limit wall | R40 #6, R30 #6, R10 #7, R20. 4/5 | Limits hit without warning | Partly. The ear ring has a pace tick (`Views/Components/UsageRingView.swift:87`) and turns red at 90%; pace text is in the panel only (`Views/UsageBarView.swift:228`); the ring label is always a percentage (`NotchContentView+CollapsedRing.swift:13`) |
| D2 | Daily dollar budget or spend cap | R30 #6, R40 #7. 2/5 | Cost surprise | Missing |
| D3 | Per-session cost | R10 #15, R40 #7. 2/5 | Which agent is burning money | Missing. Cost is per day, model and account (`Services/Cost/*`). Per-session context bar is shipped |
| D4 | PR and CI state per agent branch | R30 #4 ("unique among notch apps"). 1/5 | Is this branch mergeable, without opening GitHub | Partly. PR chip from `gh pr view --json number,url,state` (`Services/GitPullRequestResolver.swift:219`, `Views/Components/GitPullRequestLabel.swift`). No checks or review state |
| D5 | Low idle CPU and battery as a promise | R10 #8 and complaint 1. 1/5, plus the verdict's performance review | Always-on notch apps drain battery | Partly. Frame Budget Rule and `isAnimationPaused` (`Views/GlowPetView.swift:77-127`); the verdict measured about 87 idle wake-ups a minute, 60 of them from `Services/NowPlaying/AppleScriptBackend.swift:116` |

### E. Integration surface

| ID | Candidate | Sources | User problem | Status in code |
|---|---|---|---|---|
| E1 | Read-only fleet status for other tools | R50 #5, R20 (MCP as surface). 2/5, plus inventory gap 10 | An agent or script cannot ask "is anything blocked?" | Partly. MCP bridge with four tools, none about the fleet (`MCP/MCPTools.swift`); `AgentsNeedingYouIntent` exists (`Intents/NotchDeckIntents.swift:89`) |
| E2 | More App Intents (dispatch preset, approve) | R20 #6, R50 #4. 2/5 | Voice and Shortcuts access | Partly. Five intents (`Intents/NotchDeckIntents.swift`) |
| E3 | Agent-to-human protocol (`ask_question`, `request_approval` tools) | R20 #7. 1/5 | An agent needs a decision, not a permission | Partly. `notify` only (`MCP/MCPTools.swift:19`) |
| E4 | Scheduled-agent results row | R20 #5, R30 #10. 2/5 | Cloud runs fail unseen | Missing |

### F. Dispatch and context

| ID | Candidate | Sources | User problem | Status in code |
|---|---|---|---|---|
| F1 | Fan-out dispatch and compare | R30 #11. 1/5 | Try Claude and Codex, pick the better | Missing |
| F2 | Hand off to another agent | R30 #12. 1/5 | One agent hits a quota | Missing. Dispatch starts Claude only (`Services/HerdrService.swift`) |
| F3 | Drop any file on an agent; context packet with app and selection | R10 #12, R50 #3. 2/5 | Give an agent what you are looking at | Partly. `Clips/ScreenHandoff.swift:65` accepts URL drops for screenshots |

### G. Ambient AI and general notch features

| ID | Candidate | Sources | User problem | Status in code |
|---|---|---|---|---|
| G1 | Dictation into an agent prompt | R50 #1 for; R30 against ("not a notch job"). 1/5 | Typing prompts to several agents | Missing |
| G2 | Summon key with one prompt line | R50 #2. 1/5 | Reach an agent without switching apps | Shipped as opt-in: three global shortcuts, all unset until recorded (`Services/GlobalShortcutService.swift`); reply field in Fleet (`Views/AgentReplyField.swift`) |
| G3 | Meeting brief in Day; voice edit in Rewrite | R50 #6 #7. 1/5 | Who am I meeting; speak an edit | Missing |
| G4 | Screen and audio memory | R20, R50 #10 (both reject it). 2/5 | Searchable history of the screen | Missing |
| G5 | Chat panel, service pills, general launcher, browser agent | R10, R20, R50 (all reject). 3/5 | One box for everything | Missing |
| G6 | HUD replacement, mirror, weather, battery HUD, terminal tab, lock-screen widgets, AirDrop shelf | R10 (rejects). 1/5 | General notch utility | Missing |
| G7 | Kanban board, session replay viewer, shared memory store, Watch or Android app | R30 (rejects). 1/5 | Review and replay of agent work | Missing |
| G8 | "Finds" parking lot by LLM extraction; prompt sentiment sent to a provider | R20 #8, R10. 2/5 | Side notes from agents scroll away | Missing. Mascot emotion is derived locally (`Mascots/`) |
| G9 | Being the scheduler; auto-yes; cloud-account approvals | R20, R30, R10 (all reject). 3/5 | Run agents unattended | Missing |
| H1 | Signed, notarised build with updates | R10 complaints 5 and 8. 1/5 | Gatekeeper friction, stale apps | Missing (PRODUCT.md shipping gap) |

## 2. Verdicts

Tests applied to every BUILD NOW item: does it make "does anything need me?" more truthful at the closed notch; can it be
built from data already arriving, with no new permission and no LLM; do the competitors lack it.

### BUILD NOW

| ID | Verdict in one line | Form that fits 185 pt |
|---|---|---|
| A3 | Top demand theme and no competitor found in this round ships it; today a silently blocked agent keeps reading "working" | A status word in the ear and the flock capsule ("quiet 12m", or the running tool's name and time). No amber, no sound by default |
| A2 + A8 | Finishing is when the user returns; today it is a 4 s word, then the creature looks like any idle one | A finished creature stays awake until you look at it. One line in the session header: time, files, failures. No list, no cards, no new colour |
| B6 | Cheapest trust win; competitors bury this in READMEs | One line per provider in Settings and Setup |
| B3 | Removes a terminal trip that every deny causes today | The existing answer field on the existing card |
| D5 | Battery is the category's top complaint; a number we can publish | Nothing visible |
| D4 | Report 30 found no notch app doing it, and it rides the `gh` call we already make | A tick, cross or dot on the existing PR chip |
| D1 | Data is there, the ring is there; the wall still surprises people | The ring's label reads time left instead of percent when you are on pace to run out |
| A6 | Four reports; the minimum that lets the ear tell "finished" from "needs you" | One extra sound picker. No packs |
| E1 | The one "AI OS" idea with no UI cost: let the tools that want to be the OS read the fleet | None. Behind the existing Agent tools switch, off by default |

### BUILD LATER

| ID | Reason |
|---|---|
| B5 | Needs a spike on Codex's approval hooks first. Open Island notes file edits can bypass them, and a half-working approve button is worse than "Answer in Codex". B6 and A3 cover the gap honestly until then |
| B4 | Allow-and-remember already handles the moment of approval. Mining `approvals.jsonl` for rule suggestions is a settings feature; do it after the log has more history |
| C2 | Strong demand, but it is the first feature where data leaves the Mac. The only acceptable shape is a user-owned script run on needs-you, project name only. Owner's call (Q3) |
| C3 | Real for this user, large, and brings credentials and remote hooks. Revisit when someone asks twice |
| A5 | Focus hold already covers "not now". Clock schedules add settings for little gain |
| D2, D3 | Local cost is an estimate and most users are on plans. A budget alert on an estimate invites distrust. Per-session cost first, if either |
| E2, E3 | Wait for Apple's App Intents changes to be confirmed (R20's source is secondary). `ask_question` only after A2 exists |
| E4 | No documented local API for cloud schedules. Show results only once there is one |
| F2, F3 | Hand-off needs Dispatch for Codex first. Any-file drop is small but nobody asked |
| C1 (reply on kitty, iTerm2) | Jump is shipped. Extending reply is a per-terminal slog; do it on request |
| H1 | Not a feature, but unsigned builds and stale updates are named complaints. Needs the owner's bundle id decision |

### DON'T BUILD

| ID | Reason |
|---|---|
| A1, A4, B1, B2, B7, C1 (jump), C4, G2 | Already shipped. The reports did not read the code |
| A7 as a list | A typed inbox of cards is a redesign and DESIGN.md bans cards. The flock is the inbox; A2 adds its missing type |
| Touch ID on approvals | The armed second press already guards destructive commands; Touch ID adds friction and a framework |
| Global approve hotkeys | Hotkeys are off by decision. "Next agent waiting" exists as an opt-in shortcut |
| Sound packs, hover delay slider | Setting sprawl. One finished sound (A6) is the whole need; hover-open is off by default |
| G1 dictation | System dictation and third-party tools already type into the reply field. A microphone permission buys nothing |
| G3 | Meeting briefs need notes data Notchfly does not have; voice edit drifts Rewrite into a writing tool, and Rewrite is off by default |
| G4 | Screen Recording, battery, storage, and Rewind's shutdown. Off-product |
| G5 | This is the chatbot and launcher line. Coucou crossed it. The `>` line stays scoped to rewrite and dispatch |
| G6 | General notch features. They are where the category's battery and permission complaints come from |
| G7 | Window-sized products other tools do better. Link out |
| G8 | Needs an LLM reading transcripts. Cost, privacy, fabricated summaries |
| G9, F1 | Scheduler, orchestrator, auto-approver and cloud relay are each a different product. Herdr, Orca and cron own them |

## 3. Differentiation

The field (Vibe Island, CodeIsland, Coucou, Open Island, ClaudeNotch, Pushary Isle, Agent Island, notchcontrol and more)
has commoditised one loop: hooks, session list, approve, jump, quota, sounds. Notchfly already has that loop. It will not
win on agent count (Vibe Island and CodeIsland list 30), phone and watch apps, SSH, or sound packs, and should not try.

Win on four things:

1. **A closed notch that never lies.** It says "needs you" when blocked (shipped), "finished, not yet seen" (A2), "gone
   quiet" (A3), and it states per provider what it can see and answer (B6). Competitors document their blind spots in a
   README; no stall detection was found in this round (the reports admit gaps, so treat this as "not found"). Serves Principle 1.
2. **The quietest and lightest in the category.** Battery is the top complaint about notch apps (R10). Wave 0's three fixes
   and D5 turn that into a number. Quiet-in-pane, Focus hold and off-by-default glow are already ahead of the field; A3 and
   D1 add information without adding a sound. Serves Principle 4.
3. **Closing the loop without the terminal.** Deny with a reason (B3), merge readiness on the chip (D4), the wall before you
   hit it (D1). PRODUCT.md's success test is "rarely has to switch to a terminal".
4. **Agents inside your day, on your machine.** Day, Focus hold, Screens hand-off and Dispatch are things only notchcontrol
   comes close to, and the privacy ledger, approval log and no-account design are the opposite of Pushary and Coucou's cloud
   tier. E1 keeps it that way: Notchfly is the local source of fleet state that other tools read, not a hub that grows a
   chat box.

## 4. Wave plan

Rules for every wave:
- **Base branch.** Wave 0 lands on `polish/shots-island`, because the verdict's line numbers, the fullscreen fix and the
  Rewrite default exist only there. That branch merges to `planner` with the owner's approval. Waves 1 to 4 branch from
  `planner` after that.
- **Shared files.** New Swift files need no project edit (the project uses synchronized folder groups). The collision file
  is `Localizable.xcstrings`: workers add English keys only, and one Haiku unit per wave adds ja, ko, vi, zh-Hans and
  zh-Hant, as commit `a27ec20` did. The version bump happens once at merge, not in workers.
- **No colour changes.** Marks reuse the feed's existing tick, cross and dot. Nothing new uses amber.
- Each unit is one branch and one owner approval.

### Wave 0. Must-fix and the top three performance fixes (before any feature)

Verdict items 1 to 3 and performance fixes 1 to 3 were re-checked against the code and are still live. Items 4 and 5 were
read, not reproduced.

| Unit | What | Files | Effort | Model | Tests | Visible acceptance check |
|---|---|---|---|---|---|---|
| 0A | Capture mode reads real Day notes (verdict 1); uninstall from a capture build edits real configs and deletes App Support (verdict 2); capture MCP command shows the real `CLAUDE_CONFIG_DIR` (verdict 4, not in the brief's list but in the same files, so included) | `Planner/PlannerNotes.swift:10,36`; the three installers' `uninstall()` (`Services/CodexHookInstaller.swift:69`, `DevinHookInstaller.swift:78`, `HookInstaller.swift`), since `Uninstaller.swift:62,68` and `IntegrationCoordinator.swift:73` both route there, plus the `Uninstaller.uninstall()` entry at `:142`; `Views/ClaudeAccountSettingsView.swift:78-83`; `Services/ClaudeAccountStore.swift:146-158` | S | Sonnet | `PlannerNotesTests`: capture mode never opens `defaultFileURL`. `UninstallerTests`: in capture mode no closure runs and the report says so | Put a marker line in the real notes file, run `scripts/shots.sh --only day-notes`: the marker is not in the shot. Press Uninstall in a capture build: `~/.codex/hooks.json` modified time is unchanged |
| 0B | `shots.sh` moves `sessions.json` into a temp folder | `scripts/shots.sh:84-88` and cleanup `:65-68` | S | Haiku, after one check: the script comment at `:64` says the Debug app writes sessions, the verdict says capture mode never does. Confirm, then delete the `mv` at `:88` | None (shell) | `shasum` the live file, start the script, `kill -9` it mid-run: the file is still there with the same hash |
| 0C | Fullscreen rule rests on one fixture | `lazynotch/Tests/DisplayPolicyTests.swift`; `Services/DisplayPolicy.swift:73-83` only if a fixture fails | S to M | Sonnet, with someone at the Mac to capture three real window lists. Not a code-only task | Three fixtures: zoomed Chrome, true fullscreen with the menu bar auto-hidden, fullscreen with the menu bar set to always show | With hide-in-fullscreen on: the notch hides in fullscreen video under both menu bar settings and stays for zoomed Chrome. If the always-show case fails, stop and take the rule to Opus |
| 0D | Perf 1: hook health re-reads every settings file on every hook event. Perf 2: `sessions.json` rewritten about once a second | `Services/HookHealthService.swift:182-187`; `Views/HookHealthRow.swift:62`, the one reader of `item.lastEventAt`, moves to `lastEventAtByProvider` as `Views/PanelSettingsView.swift:343,367,518` already do; `Services/SessionPersistence.swift:12,37` | S | Sonnet | `HookHealthTests`: 100 events on a healthy provider cause no refresh; a broken row still refreshes; the health row's "last event" still advances. `SessionPersistenceTests`: records that differ by seconds compare equal | `sudo fs_usage -w -f filesys` during one agent turn: no `settings.json` reads per hook event (was one per account per event); at most one `sessions.json` write a minute (was about 60) |
| 0E | Perf 3: Herdr list every 5 s, `ps` every 10 s, tmux every 30 s, for ever | `Services/HerdrService.swift:85`; `Services/ProcessDiscoveryService.swift:104`; `Services/TerminalBackends.swift:589` | M | Sonnet. Back-off only; replace `ps` with `proc_listallpids` only if back-off misses the target | Interval policy as a pure function in `HerdrTests` and `ProcessDiscoveryTests`; a hook event resets the back-off | No agents running: process spawns fall from about 22 a minute (12 Herdr, 6 `ps`, 4 tmux) to 4 or fewer. A newly started hooked agent still appears at once; a hookless one within 30 s |

0A to 0E touch disjoint files and can run in parallel.

### Wave 1. Blocked means blocked (highest value, low to medium risk)

| Unit | What | Files | Effort | Model | Tests | Visible acceptance check |
|---|---|---|---|---|---|---|
| 1A | A3 quiet-agent watchdog. A mid-turn session with no hook event and no transcript growth for N minutes (5, 10 or 15; default 10; can be off) gets a status word with the time since its last event. If a tool is in flight the word is the tool's name; otherwise "quiet". The optional chime goes through the existing wait reminder only. Worker note: the 300 s sleep timer cannot be the clock. Only hook events re-arm it (`Services/LazyNotchStateMachine.swift:119`), transcript observations do not (`:201`), so a long Codex turn would read quiet; and `updateTask(.sleeping)` overwrites `lastActivity` (`Models/SessionLifecycle.swift:95`). Stamp every hook and transcript observation instead | New `Services/QuietWatch.swift` shaped like `WaitReminderBook`; one line beside `WaitReminder.shared.sync` in `onApplied` (`Services/LazyNotchStateMachine.swift:64-67`); the stamp in `Models/SessionLifecycle.swift`, set in `Services/SessionReducer.swift`; new moment in `Services/AttentionPolicy.swift`; word in `Services/EarReadout.swift`; label in `Views/Fleet/FlockStrip.swift`; `Core/AppSettings.swift`; `Views/SettingsAlertsView.swift` | M | Sonnet | `QuietWatchTests`: fires once per quiet stretch; any hook or transcript observation resets it; a Codex turn whose transcript keeps growing is never quiet; never for a finished or waiting session; respects off. `AttentionPolicyTests`: no sound by default | Set the threshold to 5 minutes. Start a Claude turn, then `kill -STOP` the agent process: five minutes later its capsule reads "quiet 5m" and, with Live ears on, the ear says so. `kill -CONT` clears it at the next event. A Bash call running `sleep 400` with its timeout raised reads "Bash 5m". Nothing turns amber |
| 1B | B6 capability line | `Services/ProviderIntegration.swift` (text derived from `ProviderCapabilities`); provider rows in `Views/PanelSettingsView.swift`; `Views/SetupView.swift` | S | Haiku | One table test: four providers to four lines | Settings > Providers reads: Claude "Approve and answer here", Codex "Activity and some waits. Answer in Codex", Devin "Activity only. Waits are not seen" (its six hook events carry no permission event, `Models/HookEvent.swift:44-60`), Antigravity "Usage only" |
| 1C | B3 deny with a reason | `Services/HookInteraction.swift:224`; `Services/SessionStore+Approvals.swift`; `UI/QuestionPromptView.swift`, reusing `UI/InlineAnswerTextField.swift` | S | Sonnet | The response JSON carries the typed reason, trimmed and capped; an empty reason keeps today's text; `approvals.jsonl` logs the decision, not the reason | Deny a Bash request and type "use pnpm": Claude's next message in the feed acts on it, with no terminal visit |
| 1D | D5 idle power, round two (verdict perf 4, 5, 7) | `Services/NowPlaying/AppleScriptBackend.swift:116,126`; `Views/GlowPetView.swift:97`; `NotchContentView.swift` (pause while hidden for fullscreen) | M | Sonnet | Poll interval policy (no player: 5 to 10 s); creature frame-interval table | Nothing playing, no agents, five minutes: Notchfly's idle wake-ups in Activity Monitor are under 15 a minute (the verdict measured about 87 before Wave 0). A waiting creature still bobs |

1A to 1D touch disjoint Swift files. 1A and 2A both edit `SessionReducer.swift` and `SessionLifecycle.swift`, which is one reason 2A is a later wave.

### Wave 2. Finished means finished (high value, needs Q1 answered first)

| Unit | What | Files | Effort | Model | Tests | Visible acceptance check |
|---|---|---|---|---|---|---|
| 2A | A2 + A8. A turn end marks the session finished-unseen. Selecting it in the panel, jumping to its terminal, focusing its pane or sending a new prompt marks it seen. Until then the creature stays awake instead of falling asleep after 300 s, sorts after needs-you, and the session header keeps one line: finished time, files touched, failed tools. Herdr's `done` maps to the same state. Non-interactive (`-p`) runs are never unseen, and "retire sleeping sessions after N" still counts from the turn end, so an unseen creature cannot stay for ever | `Models/SessionLifecycle.swift`; `Services/SessionReducer.swift`; `Services/SessionStore.swift:130`; `Services/TerminalJumpService.swift`; sleep timer in `Services/LazyNotchStateMachine.swift`; `Services/HerdrService.swift:16-19`; `Models/EarModel.swift`; `Views/Signatures/RollCallDots.swift`; header in `Views/Fleet/SessionFeedView.swift`; `Services/SessionPersistence.swift` | M to L | Sonnet. Opus writes the one-page "what counts as seen" rule first; this is the only tricky state in the plan | `SessionReducerTests`: turn end sets it; each of the four actions clears it; a non-interactive run never sets it; retirement still happens. `EarModelTests`: order is needs-you, unseen, working, idle. `HerdrTests`: `done` maps to unseen. `SessionPersistenceTests` | Two agents finish with the panel closed. Ten minutes later both creatures are still awake. Open one: only that one goes to rest, and its header reads "Finished 14:02 · 6 files". No new colour appears |
| 2B | A6 a separate sound for finished | `Models/NotificationSound.swift`; `Services/SoundService.swift:21`; `Core/AppSettings.swift`; `Views/SettingsAlertsView.swift`, reusing `Views/Components/SoundPickerView.swift` | S | Haiku | Finished uses its own selection; unset falls back to the main one; mute and Focus hold unchanged | Settings > Alerts has a second picker, "When an agent finishes", default "Same sound". Set it differently and a finish sounds different from a permission request |

### Wave 3. Before the wall, before the merge (medium value, low risk)

| Unit | What | Files | Effort | Model | Tests | Visible acceptance check |
|---|---|---|---|---|---|---|
| 3A | D4 checks and review state on the PR chip. Add `statusCheckRollup,reviewDecision` to the existing `gh pr view` call; no second process | `Services/GitPullRequestResolver.swift:219` and the `GitPullRequest` struct; `Views/Components/GitPullRequestLabel.swift` | S to M | Sonnet | `GitPullRequestResolverTests` with four `gh` fixtures: passing, failing, pending, no checks | A session on a branch with failing checks shows "#123" with the feed's red cross; passing and approved shows the slate tick; the click still opens the PR |
| 3B | D1 time left on the ring. When the projection says the window runs out before it resets, the ring label reads minutes left instead of percent | `NotchContentView+CollapsedRing.swift:12-21` (a third `CollapsedRingContent` case); the label beside the ring in `Views/Ears/CollapsedEarsRow.swift:229-235`; `Views/Components/UsageRingView.swift`; reads `Services/Guardrails.swift:99` | S | Haiku | Pure function from percent, minutes left and minutes to reset to the label; returns to percent after reset | With live quota on, burn fast: the ear's ring reads "25m" where it read "62%". It goes back when the pace eases. With quota off nothing changes |

### Wave 4. Readable by other tools (lowest urgency, low risk)

| Unit | What | Files | Effort | Model | Tests | Visible acceptance check |
|---|---|---|---|---|---|---|
| 4A | E1 `fleet_status`, a fifth MCP tool, read-only: per session the project, provider, state and minutes waiting. No prompt, command or path text | `MCP/MCPTools.swift`; `MCP/MCPRequestHandler.swift`; reuse `Intents/IntentText.swift` | S | Haiku | `MCPRequestHandlerTests`: refused while Agent tools is off; payload has no prompt text; sessions from "Never touch" profiles are absent; hookless agents appear only when "show hookless agents" is on | With Agent tools on, ask a Claude session "is any other agent blocked?" and it answers from the tool. Turn the switch off and the call is refused |

Order logic: Wave 0 is safety and cost. Wave 1 is the strongest demand (blocked agents going unnoticed) at the lowest design
risk, since nothing in it needs a new look. Wave 2 is equal in value but waits on one design answer. Waves 3 and 4 are
additive and can slip without hurting the story in section 3.

## 5. Open questions for the owner

1. **Look of finished-unseen (blocks Wave 2).** My default: the finished creature simply stays awake until you look at it,
   and falls asleep after. No mark, no new colour, nothing added to DESIGN.md's vocabulary. Accept that, or do you want a
   visible mark, which would be a design addition?
2. **Quiet watchdog defaults (blocks 1A).** On by default at 10 minutes, word only, no sound, never amber? Under my default amber stays for confirmed waits, so a suspected stall is information, not an alarm.
3. **Phone reach.** Allow an opt-in "run my script when an agent needs me" (your transport, project name only), or keep
   everything on the Mac for now? This is the one way to meet the phone demand without a relay or an account.
4. **Codex approvals in the notch.** Spend a spike on it now, or ship the capability line and watchdog and revisit? I
   recommend the second: a partly reliable approve button is the failure the reports warn about.
5. **Wave 0 scope.** Confirm it lands on `polish/shots-island` before that branch merges, and that verdict item 4 is in.
   Also from the verdict: Rewrite going off by default removes the tab for upgraders who never touched it. Release note
   only, or keep it on for existing installs?
6. **Shipping track.** Unsigned builds and stale updates are named complaints about this category, and section 3's "lightest
   and most trustworthy" claim is hard to make from an unsigned build. When do the bundle id, signing and update feed get
   decided?

Noted while checking, not planned: socket `signal` messages bypass the Agent tools switch (`Services/SocketServer.swift:366`),
the MCP server is still registered as `notchdeck`, PRODUCT.md still says Rewrite is Opt-Cmd-R though no default shortcut
exists, and README.md predates most sections.
