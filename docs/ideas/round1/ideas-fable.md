# Ideas from Fable

Paths are relative to `/Users/you/workspace/lazynotch/lazynotch/lazynotch/` unless they start with `scripts/`.

## 1. Herdr pane link

**What.** Clicking a session in the notch focuses its exact Herdr pane. A one-line reply box on each session row sends a prompt to that agent without leaving the notch.

**Why.** You run many agents in Herdr panes. Today `TerminalJumpService.jump` at best activates the host app with `app.activate()`, so you still hunt for the pane.

**How.** A Herdr pane's environment has `HERDR_PANE_ID` (for example `w7:p1`). Add it to the JSON that `Resources/lazynotch-hook.sh` sends, decode it in `AgentHookEnvelope` (`Models/HookEvent.swift`) and store it on `SessionData`. `TerminalJumpService` keeps its app activation and then runs `herdr agent focus <target>`. The reply box runs `herdr agent prompt <target> <text>`. The app is not sandboxed, so running the CLI needs no TCC permission.

**Effort.** M. Risk: I confirmed both commands exist, but not that `<target>` accepts a pane ID. The Codex and Devin hook scripts need the same field.

## 2. Blocked count in the ear

**What.** One ear of the closed notch shows how many sessions wait on a permission or a question, as an amber digit. A global hotkey opens the next blocked session, and repeated presses cycle through them.

**Why.** With many agents running, the closed notch should answer "who is stuck on me?". The default ears show one mascot and a quota ring.

**How.** Add `case blocked` to `NotchSlotContent` and a branch in `slotView` (`NotchContentView.swift:759`). Count sessions whose `SessionData.pendingQuestions` is not empty, which separates "blocked" from "finished". Add a third case to `GlobalShortcutService.Hotkey`. With idea 1, the hotkey lands on the pane.

**Effort.** S. Risk: the digit undercounts. `codexEvent(named:)` maps only SessionStart, UserPromptSubmit and Stop, so a Codex session never has a pending question, and Antigravity has no provider.

## 3. Dispatch (the ambitious bet)

**What.** A Dispatch tab where you type a task, pick a project and a Claude profile, and press Return. The app opens a new Herdr pane in that repo, starts Claude under that profile and submits the prompt.

**Why.** The app watches agents but cannot start one. Starting an agent would be the first command it issues.

**How.** Add `AuxPage.dispatch` and an entry in `PanelPageTabs.tabs`. List projects from the `cwd` values `SessionStore` has seen. List profiles from `ClaudeAccountStore.accounts`, filtered with the same `~/.claude` exclusion that `ClaudeAskRunner.configDirectory` applies. Launch with `herdr pane split`, `herdr pane run` (with `CLAUDE_CONFIG_DIR` set) and `herdr agent prompt`.

**Effort.** L. Risk: I checked that these Herdr commands exist, not their arguments. A launch under the wrong profile would break the `~/.claude` rule, so the exclusion needs a test.

## 4. Service lights

**What.** Two dots in the expanded header show whether Project A (port 4900) and Project B (port 4477) answer. Clicking a dot opens that app in the browser.

**Why.** These are your own tools, and the notch is visible in every app. You would see a dead server before you open a stale tab.

**How.** A small `@Observable` monitor polls each URL with `URLSession` every 30 seconds, and `NSWorkspace.shared.open` handles the click. Project B (`~/workspace/project-b`) defines `/api/watch`, `/api/cases` and `/api/scans`, so a later step could add a badge from those.

**Effort.** S for up or down, M with badges. Risk: I found only `/api/job/events` in Project A, so a badge there needs a new endpoint. Plain HTTP to loopback may need `NSAllowsLocalNetworking` in Info.plist.

## 5. Your own Ask chips

**What.** Ask reads extra chips from a JSON file you edit, each with a title and a system prompt. You add "Commit message", "Explain this error" or "Summarise for a case file" without a rebuild.

**Why.** The six built-in chips rewrite generic prose. Your chips would match the tasks you repeat.

**How.** `AskAction` is a closed enum, and `AskActionChips` in `Ask/AskView.swift` renders `AskAction.allCases`. Keep the enum as the defaults and append entries loaded from `ask-actions.json` next to `planner-notes.md`. Each entry builds a `ClaudeAskRequest`, so `ClaudeAskRunner` and its sandbox flags stay unchanged.

**Effort.** S. Risk: a malformed file must fall back to the defaults, not to an empty chip row.

## 6. Rename and stable signing in one change (quick win)

**What.** Rename the app and move local builds from ad-hoc signing to a self-signed certificate in the same change. Calendar and Reminders access should then survive rebuilds.

**Why.** You asked for the rename, and the Planner tab loses its permissions on each build today. A new bundle ID resets TCC once, so you pay that cost a single time.

**How.** `scripts/build-local.sh` passes `CODE_SIGN_IDENTITY=-`. Point it at a self-signed code-signing identity in the login keychain. The app then has a stable designated requirement, where ad-hoc signing gives a new hash per build. The rename touches `SocketServer.resolvedSocketPath`, `HookFile.bundledSocketAssignment`, `HookInstaller.sharedHookScriptRelativePath`, the hook scripts in `Resources/`, `PlannerNotes.defaultFileURL` and the `com.lazynotch.app` identifiers.

**Effort.** S for signing alone, M with the rename. Risk: I could not build, so the TCC result is untested. A new bundle ID also starts an empty `UserDefaults` domain, which resets shortcuts, slot choices and per-account switches. Each hooked profile's settings still point at the old script path, so migrate the personal profiles in `HookInstaller` and leave `~/.claude` alone.

## #1 pick

Herdr pane link, because exact jump and reply are the actions you would use many times a day, and ideas 2 and 3 both reuse the Herdr link it adds.
