# lazyNotch, from the first-time user's side

## What a new user runs into today

**Discovery.** lazyNotch now has a lot of close competitors. Vibe Notch (formerly Claude Island), AgentPeek, CrewTower, Open Island, Code Island, Coder Island, NotchPal, AgentBar and Nudgy all do roughly the same thing: hooks, a Unix socket, and approvals from the notch or menu bar ([Vibe Notch cask](https://formulae.brew.sh/cask/vibe-notch), [AgentPeek](https://www.producthunt.com/p/agentpeek/agentpeek-2), [CrewTower](https://www.producthunt.com/p/crew-tower/crewtower), [Open Island](https://raw.githubusercontent.com/Octane0411/open-vibe-island/main/README.md), [Code Island](https://rifqiakrm.github.io/code-island/), [Nudgy](https://github.com/Hamma111/nudgy)). Claude Code itself now ships an agent view that notifies you when a background session needs input ([docs](https://code.claude.com/docs/en/agent-view)). A new user will pick whichever one they trust and can set up fastest, so the mascot alone won't win them.

**Install and first launch.** There is no onboarding. The grep for onboarding or welcome code finds only a test. As soon as the app opens, `AppDelegate.startProviderServices()` calls `installHooksIfNeeded()` and quietly adds 9 hook events to `~/.claude/settings.json`. It also edits Codex and Devin configs and any other `~/.claude*` account that already has the hook. The user is never asked. Next comes a keychain popup for `"Claude Code-credentials"` (`KeychainManager.swift:14`), and the README tells people to click **Always Allow** on it. Codex adds another step: open a terminal, type `/hooks`, approve three hooks, then start a new chat.

**Trust.** The app also:
- reads the clipboard every second, from launch (`ClipboardHistory.start()` in `AppDelegate`), even if the user never opens Rewrite;
- runs `ps -axo` from inside the hooks;
- can send every prompt to Anthropic or OpenAI for "sentiment" if the user adds an API key.

On top of that, the app and its README call it both "lazyNotch" and "NotchDeck" (README line 89, `NOTCHDECK_OPEN`).

**First week.** Two kinds of quiet failure push people to uninstall:
- **Hooks that stop firing.** See [#141 "Agent hooks not working"](https://github.com/sk-ruban/notchi/issues). Claude Code has also been reported to strip the `hooks` key when it rewrites `settings.json` ([report](https://claudeissues.com/issue/59870-settings-json-top-level-hooks-key-dropped-when-granting-a-permission), [440 rewrites logged](https://claudeissues.com/issue/78392-settings-json-rewritten-with-only-env-statusline-model-drops-hooks-key-440-captu)).
- **Repeated credential prompts.** See [#104 "Endless prompts for login credential"](https://github.com/sk-ruban/notchi/issues). Users of other notch apps complain about this too ([NotchNook reviews](https://setapp.com/apps/notchnook/customer-reviews), [Yahoo review](https://tech.yahoo.com/computing/articles/app-just-fixed-macbook-notch-213529927.html)).

---

## Ranked ideas

### 1. Consent-first "Connect your agents" setup in the notch, ending with a live test (M)
- **What it is:** On first launch the notch opens into a card listing each agent it found (Claude, Codex, Devin, Herdr) with a **Connect** button. Each button can show the exact lines it will add to the agent's config file. After connecting, the user clicks **Send test**. A creature wakes up, goes through working and then "needs you", and the user approves a fake permission request. For Codex, the `/hooks` approval step happens inside the card, which watches for the approval to land.
- **Evidence:** Silent changes to config files are the top trust worry with these tools. Nudgy removes its hooks when you quit, and Open Island stresses that its hooks "fail open". A clear opt-in is what users now expect. [#67](https://github.com/sk-ruban/notchi/issues) asked for a way to disable hooks.
- **Fit:**
  - Move the `installHooksIfNeeded()` call in `AppDelegate` behind a stored "setup done" flag in `AppSettings`.
  - Reuse `HookInstaller.upsertHookSettings` to generate the preview without writing anything.
  - Fold `CodexHookSetupView` and `CodexHookStatusService` into the new card.
  - For the test, send a made-up `HookEvent` into `LazyNotchStateMachine.shared.handleEvent`.
  - Existing users who already have the hooks skip the card.
- **Risk:** One more step before the first "wow" moment. Keep it to one screen.

### 2. Connection Doctor (M)
- **What it is:** Each agent row in Settings shows a status light: hook present in `settings.json`, hook script runnable, socket accepting connections, and how long since the last event. When a hook goes missing (for example because Claude Code rewrote the file), the notch shows a small amber dot and a "Reconnect Claude" button. A **Copy diagnostics** button produces a sanitized report ready to paste into a GitHub issue.
- **Evidence:** [#141](https://github.com/sk-ruban/notchi/issues), [#89 "no codex session"](https://github.com/sk-ruban/notchi/issues), the `settings.json` stripping reports above, and a tracker listing [392 macOS hook issues](https://claudeissues.com/platform/macos-hooks).
- **Fit:** Build it on these existing pieces:
  - `HookInstaller.isInstalled()`, `CodexHookStatusService` and `DevinHookInstaller`.
  - `SocketServer`, which can record a last-event timestamp per provider.
  - `HookConfigJSON.containsManagedHook`.
  - A `DispatchSource` file watcher on each config file to catch removals as they happen.
- **Risk:** If it re-adds hooks automatically, it could fight Claude Code's own writes in a loop. Ask the user before re-adding.

### 3. Remove the hooks' dependency on `/usr/bin/python3` (M)
- **What it is:** Replace the inline Python in all three hook scripts with a small signed Swift helper inside the app bundle, or with plain `/bin/sh` plus `nc -U`. The user-visible change: no surprise "install command line developer tools?" dialog, and no hooks that silently do nothing on a Mac without those tools.
- **Evidence:** `/usr/bin/python3` is a stub tied to Xcode's command line tools ([Python docs](https://docs.python.org/3.16/using/mac.html)), and users report the install prompt coming back over and over ([Apple forums](https://origin-devforums.apple.com/forums/profile/Under_Sky/replies)). This is an inference: Claude Code's native installer does not need Xcode tools, so some users will hit this. A broken first event on an affected Mac would plausibly lose the user immediately.
- **Fit:**
  - Scripts: `Resources/lazynotch-hook.sh`, `lazynotch-codex-hook.sh` and `lazynotch-devin-hook.sh`, installed through `HookFile.installBundledScript`.
  - The 290-second blocking read used for permission answers moves into the helper.
  - Keep the `[ -x "$f" ] || exit 0` guard so hooks still fail open.
- **Risk:** Wrapping a helper binary inside a shell script can raise Gatekeeper and notarization problems. Test on a clean macOS install.

### 4. "What lazyNotch touches" page plus a complete uninstall (S, quick win)
- **What it is:** A Settings page in plain language, with one row per item and a toggle where it makes sense. Rows include:
  - "Edits `~/.claude/settings.json` (9 hooks)";
  - "Reads the Claude Code login from your keychain";
  - "Watches the clipboard (memory only, skips password-manager items)";
  - "Runs `ps` during hooks";
  - "Sends prompts to OpenAI (off)";
  - "Polls herdr / localhost ports".

  An **Uninstall lazyNotch completely** button removes the hooks from every account, the scripts, the socket folder and lazyNotch's own keychain items, then shows what it removed.
- **Evidence:** [#67](https://github.com/sk-ruban/notchi/issues); [guides on whether Dynamic Island apps are safe](https://androxus.com/blogs/are-dynamic-island-apps-safe); NotchNook reviewers put off by the number of permission prompts.
- **Fit:**
  - `HookInstaller.uninstall()`, `CodexHookInstaller` and `DevinHookInstaller` already exist; they just aren't exposed as one action.
  - Add the page as a new `SettingsScreen` case.
  - Start `ClipboardHistory.start()` only when Rewrite is turned on.
- **Risk:** Almost none. Keep the page accurate as features change.

### 5. Ask for keychain access only when needed, and explain why first (S, quick win)
- **What it is:** Don't touch `Claude Code-credentials` at launch. The usage bar starts with "Show my Claude quota → needs one keychain approval", followed by a short explanation. That explanation says which item, read-only, and that the token is never sent anywhere except Anthropic's usage endpoint. It also offers an option to rely only on local log files for cost. Remove "click Always Allow" from the README.
- **Evidence:** [#104 endless credential prompts](https://github.com/sk-ruban/notchi/issues). Users notice when they're told to grant permanent access to their OAuth token.
- **Fit:** In `KeychainManager.readClaudeCodeKeychain`, keep `allowInteraction: false` until the user opts in. Gate polling in `ClaudeUsageService.startPolling()` the same way. `CostHistoryStore` already works from local logs.
- **Risk:** Fewer people will see quota bars by default.

### 6. Start lean: Fleet only, other sections offered later (S, quick win)
- **What it is:** New installs show only the agents view. Day, Rewrite, Dispatch, Signals and Lights stay hidden until the user adds them from an "Add a section" row, or from a single suggestion after a few days of use (for example, "you copy a lot of text, want Rewrite?"). Show one product name everywhere.
- **Evidence:** In `AppSettings.registerDefaults` every section defaults to `true` (lines 120–122). Reviewers of NotchNook-style apps complain about clutter and permission prompts; Day brings Calendar and Reminders prompts. The fastest way to explain the app is "it watches your agents".
- **Fit:** Change the defaults to `false` for `showDaySectionKey`, `showRewriteSectionKey` and `showDispatchSectionKey`, add a picker in `PanelPageTabs`, and clean up the README naming.
- **Risk:** Some features become harder to find. Measure with a local-only counter of how often each section is opened.

### 7. Attention cues that don't rely on sight (M)
- **What it is:**
  - VoiceOver says "Claude in api-server needs approval: run `npm test`" when an agent starts waiting on the user.
  - A global shortcut, plus ⏎ / ⎋, approves or denies the oldest pending request without using the pointer.
  - Each state gets a distinct shape or badge, not just a glow colour.
  - A "flash screen edge" option for people who keep sound off.
- **Evidence:** Waiting-on-you states get missed even in Claude Code's own UI ([agent view miscounts](https://claudeissues.com/issue/59342-agent-view-approval-prompts-dont-increment-the-awaiting-input-count), [one of six agents idle for 58 minutes](https://claudeissues.com/issue/56764-permission-prompt-for-mcp-tool-not-surfaced-to-user-25-minute-silent-block)). The code uses `accessibilityLabel` and reduce-motion in places, but nothing posts an announcement.
- **Fit:**
  - In `LazyNotchStateMachine`, post `NSAccessibility.post(element:notification: .announcementRequested)` when a session enters waiting.
  - Extend `GlobalShortcutService`.
  - Add badges in `GlowPetView` and `SessionSpriteView`.
- **Risk:** Announcements become noise when many agents are running. Group them and rate-limit them.

### 8. Ambitious bet: "Away mode" approvals on your phone (L)
- **What it is:** When the Mac is locked, the lid is closed on an external display, or the user has been idle for N minutes, pending requests go to the user's phone. That could be an iOS Live Activity through a small companion app, or an ntfy-style push. Each push carries approve, deny or "remind me at my desk", and it passes through end-to-end encrypted so the relay can't read it. Pair the phone with a QR code shown in the notch.
- **Evidence:** "[Claude Code stuck on permission prompt while AFK](https://crystl.dev/blog/claude-code-stuck-on-permission-prompt-afk/)"; reports of background agents blocking forever on unanswered prompts ([1](https://claudeissues.com/issue/78487-bug-workflow-background-spawned-agents-block-indefinitely-on-unanswered-permissi), [2](https://claudeissues.com/issue/20138-bug-background-agents-get-stuck-on-permission-denied-instead-of-exiting-cleanly)). A notch app does nothing when the user isn't looking at the notch, and that is the week-two reason people stop using it.
- **Fit:**
  - The 290-second blocking read in the hook already holds the request open.
  - `SocketServer` would forward it to a relay; idle detection uses `CGEventSource.secondsSinceLastEventType`.
  - Approvals return on the same path as answers given in the notch.
- **Risk:** Approving actions remotely is a security surface. It must be opt-in, use device-bound keys, and probably never allow remote "Always allow". It also needs a server the open-source project would have to run.

---

## My #1 pick: Consent-first setup with a live test (#1)
The current first minute is a silent edit to the user's agent config, a keychain popup, and a manual Codex step, so the user's first impression is "what did this just change?" A one-screen opt-in that previews the edits and ends with a test approval turns that into "I can see it works." It also gives Connection Doctor (#2) somewhere to live. It is the cheapest way to win against a dozen near-identical competitors.

## Stop doing: prompt sentiment analysis
Sending every prompt the user types to a third-party model so a sprite can look sad is a serious privacy cost for a cute effect. It is the first thing a careful developer will notice in the README, and it needs an API key and setup that has nothing to do with watching agents. Remove `EmotionAnalyzer`, its settings and its credentials. If moods are wanted, derive them locally from events: errors, denials, long waits and completions.
