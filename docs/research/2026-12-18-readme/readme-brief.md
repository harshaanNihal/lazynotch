# README brief for Notchfly (2026-12-18)

Author: adviser. For: writer, the stage 5 checker, and the lead. Base: branch `planner` at `a1da0b3` (0.21.0).

This folder is untracked, so it is not in the writer's worktree. Read this file and the scout's report by absolute path:

- `docs/research/2026-12-18-readme/readme-brief.md`
- `docs/research/2026-12-18-readme/readme-research.md`

File and line references below are what I read on `planner`. They are leads. The checker opens each one again. A line number can be off by a few, so search for the symbol.

## 0. Slots and blockers

Read this table first. An OPEN slot stays out of the README until the lead answers. Never leave placeholder text in the draft.

| Slot | Status | What the writer does |
|---|---|---|
| S1 Launch step | **OPEN, blocks the quick start.** `scripts/build-local.sh` line 37 launches the app with `CLAUDE_CONFIG_DIR="$HOME/.claude-personal"`, a folder only the owner has. Line 35 deletes `/Applications/lazyNotch.app` and `/Applications/NotchDeck.app`. | Do not edit the script. Trace what Setup shows when that folder is missing (fact F8) and report it. Write the Install section against the script as the lead says it will be at merge. If the lead has not answered, draft this default: keep the three commands with `--install`, write First run from the Setup code only, write no sentence about which Claude profile the launched app uses, and list the gap in your report. |
| S2 Sponsor | Answered: no Support section and no sponsor link. | Delete the Support section. A link goes in later, when the owner has a Sponsors listing. |
| S3 Hero | Answered: offscreen theme gallery cards replace the upstream video. A real video comes later. | See section 4. Remove the `user-attachments` video URL. |
| S4 Signing | Answered: state only what the code shows. | Expected result: no signed or notarized Notchfly release exists (F11), and the app does not update itself (F10). |
| S5 Ports, original website, Antigravity | Decided here. | Remove "Community Ports". Remove the Readout and original website credit line. Keep the fork credit. Antigravity wording is in section 2.6. |
| S6 Where bugs go | OPEN, does not block. `CONTRIBUTING.md` line 9 sends bug reports to `sk-ruban/notchi` issues. | Link `CONTRIBUTING.md` as it is. Do not write an issues URL in the README until the lead gives one. |
| S7 Who runs stage 5 | OPEN, for the lead. The skill needs a checker that is not the writer. | See section 1. |
| S8 Stale upstream images | OPEN, for the lead. `assets/codex-setup.png` shows the name lazyNotch. `assets/usage-dashboard.png` shows real spend figures and was committed by the upstream author. | Stop referencing both. Delete them with `git rm` in the README commit only if the lead agrees. |
| S9 Theme merge | For the lead, at merge. | Mark the two places that change (hero image with alt text, theme sentence) with `<!-- theme-merge -->`. Write no theme count anywhere. |

## 1. Decision

Where this brief and a loaded skill disagree, this brief wins. In particular: no sub-agent per stage, and no stage 6 push or pull request.

Use **awesome-readme** as the process, as a full run with `--offline`, and load **pstack technical-writing** and **pstack unslop** as drafting rules before the first sentence is written. awesome-readme is the only candidate that checks each sentence against the code with a second agent, and the current README shows why that matters: it says an alert signal "shows in amber", and `SignalStore.swift` draws it in the fault red. The two pstack skills supply the sentence rules that awesome-readme lacks. Skip my-writing-style (it is an email voice), the third-party generators (no per-claim checks) and the standard-readme lint (library conventions). From the guides, borrow three things only: a description under 120 characters, Install before anything that needs the app, and License last. The skeleton already orders the rest broad to narrow.

### Where I differ from the scout

1. **Do not pass `--no-images`.** That flag skips stage 2. The skill has its own path for a project with no web demo: run the project's own tool and keep the images it saves. Here that tool is `scripts/theme-previews.sh`. Steps 5 to 7 of stage 2 still apply (open every image, fictional data only, alt text).
2. **Prose rules come before the fact-check, not after.** The scout checks facts at step 4 and edits prose at step 5, so the last text nobody checked. The writer drafts under both style skills and ends with an unslop scan. Then the checker checks that text. After stage 5 nobody rewords a sentence except to apply a correction.
3. **Skip the `--check` run on the old README.** The text is being replaced. The scout's gap list and section 3 below already do that job.
4. **No badges.** The requirements line and the License section already say what a macOS badge and a licence badge would say. A badge is a remote image from shields.io, and an `--offline` run cannot check it.
5. **Images go in `assets/`, not `docs/images/`.** `assets/` is where this repo already keeps README images. `docs/` holds upstream's GitHub Pages leftovers (`CNAME`, `appcast.xml`).
6. **Do not reuse the two existing `assets/*.png`.** The scout listed them as a fallback. Both are upstream's (slot S8).
7. **"Antigravity comes through Herdr" is half the story.** See section 2.6.
8. **No Support section and no separate Project status section.** The status is one sentence at the top of Install.

### Run order

| Step | Who | What |
|---|---|---|
| 1 | writer | Read `SKILL.md`, `references/readme-skeleton.md`, `references/fact-check-checklist.md` under `~/.claude-personal/skills/awesome-readme/`, then `technical-writing/SKILL.md` and `unslop/SKILL.md` under `~/.claude-personal/plugins/marketplaces/open-pstack/plugins/pstack/skills/`. `references/readme-patterns.md` is the research. Do not refresh it. |
| 2 | writer | Stage 2 through the harness (section 4). |
| 3 | writer | Stage 3: draft to the outline in section 2, each claim against the file named in section 3. End with the unslop scan and the self-check in section 6. Deliver the "Claims I could not confirm" list in its two parts. |
| 4 | writer | Stage 4 with `--offline`. Helper packages go in a scratch folder outside the repo. The `npm i` there is the one network step and carries no project data. If Chrome or the packages are missing, skip stage 4, say so, and rely on section 6. |
| 5 | checker (S7) | Stage 5 with the checklist, section 3 and the writer's list. Rerun stage 4 after corrections. |
| 6 | adviser | Review against section 5. I return a corrections table in the skill's `--check` format. The writer applies it. I edit nothing. |
| 7 | writer, then lead | One local commit on `docs/readme` with the README and the image, staged by explicit path. No push and no pull request from the writer. The lead delivers. |

For S7 I recommend the scout if it can be resumed, because it already knows the gaps, or a fresh Sonnet. If there is no second agent, the writer does the skill's fallback: a separate pass that rebuilds the statement list from the rendered preview.

### Things nobody in the swarm runs

- `scripts/build-local.sh --install`. It replaces and relaunches the owner's installed app. Confirm it by reading. Building without the flag is allowed.
- `scripts/shots.sh`, or any screen capture or recording.
- The signal one-liner against the live socket. It puts a pill in the owner's notch and plays a sound.
- The built app from the worktree. It shares the bundle ID and socket with the installed one.
- Any `gh` call, push, or URL fetch. This is an `--offline` run. List README URLs as unchecked.

For the fresh-clone test, the checklist's "copy `git ls-files`" method fails here, because the script reads the commit count from git. Use `git clone <worktree> <scratch>/clone` (a local clone, no network) and build there without `--install`. If nobody runs it, mark the quick start "confirmed by reading only".

### Where the skills disagree

| Conflict | Rule for this README |
|---|---|
| technical-writing says indent code with tabs | Not in README shell blocks. Use fenced blocks. |
| awesome-readme says use two to four callouts | One `[!WARNING]` is required (section 2.3). Add a second callout only if it prevents a real mistake. Do not add callouts to reach a number. |
| The skeleton has a logo, badges, a project layout tree and a reading order | None of these. The layout tree is contributor reference and belongs in `CONTRIBUTING.md`, which this task does not edit. |
| The skeleton bolds lead-ins, unslop limits bold | Bold is for UI labels the reader clicks and for a lead-in that ends in a period and is followed by new detail. Nothing else. |
| unslop bans dashes and parentheses as separators, technical-writing bans semicolons | No em dash, no en dash, no semicolon in prose. Use a period or a comma. A parenthesis must be a full grammatical unit. Write "Settings, then Privacy" or the label the app shows, and use one form for every settings path. |

## 2. The target README

### 2.1 Length and shape

- 150 to 190 source lines. Hard ceiling 220. No table of contents at this size.
- At most 25 source lines before the first `##`.
- Every code line under 95 characters.
- Sentence-case headings. One `#`. No emoji.
- The heading `## Install` keeps that exact text. `site/index.html` links to `#install` twice.
- A section with nothing true to say is deleted.

### 2.2 Outline

| # | Section | Purpose | Lines |
|---|---|---|---|
| 1 | Hero: centered `<h1>`, tagline, jump-link row | Name it | 6 |
| 2 | Opening paragraph, three to five sentences | What goes in, what you see, what it runs on, and that you build it from source | 5 |
| 3 | Theme gallery image with caption | Show something real | 7 |
| 4 | `## Use it when, and when not to` | Let the wrong reader leave early | 12 |
| 5 | `## Install`, with `### First run` | Prerequisites, the warning, three commands, then Setup to the first success | 40 |
| 6 | `## What is in the panel` | One table: section, what it shows, on or off after a new install | 14 |
| 7 | `## Which agents it sees` | One table, three levels (section 2.6) | 10 |
| 8 | `## How it works` | One Mermaid diagram from the code path, then two or three bullets | 22 |
| 9 | `## Send a signal from your own script` | The socket example and its rules. One short paragraph on the MCP tools | 20 |
| 10 | `## What Notchfly reads and sends`, ending with how to uninstall | The trust section | 24 |
| 11 | `## Development` | Build and test commands, the link to `CONTRIBUTING.md`, the naming note | 10 |
| 12 | `## Credits` | Attribution, kept accurate | 10 |
| 13 | `## License` | One sentence and the link | 3 |

The jump row links only to sections that exist, in page order. The paragraph sits above the image, because the image is about 690 pixels tall at the width shown and would push the paragraph off the first screen.

### 2.3 The pitch

Use the sentence the app already ships on its Setup screen (`Views/SetupView.swift` lines 111 and 114): "Watch your agents from the notch" and "Notchfly sits in your notch, shows what your coding agents are doing, and tells you when one needs you." The tagline is that second sentence with "MacBook notch" in it, under 120 characters.

The opening paragraph then says, in this order:

1. Which agents it watches through hooks, by name.
2. What the closed notch shows: one small glowing face per agent session beside the notch, and the colour it takes when an agent needs you (verify the colour, F24).
3. What a click opens: the panel and its tabs.
4. That everything it shows comes from this Mac, with a pointer to the privacy section. Do not write "nothing leaves your machine". It is false (section 2.5).
5. That there is no download and no self-update, so you build it from source (F10, F11).

Do not use PRODUCT.md's internal words: "command surface", "agent-first", "fleet" as a common noun, "glanceable", "companion", "real-time". **Fleet** is a tab label and appears only as that.

**Use it when, and when not to.** Each bullet is one checkable sentence tied to a fact row. Candidates, to keep or drop after the check:

- Use it when you run several agent sessions and want to see which one is waiting for you without opening its terminal (F24, F35).
- Use it when you want to answer a permission request from the notch, for the agents that send one (F24).
- Use it when you keep your day in Calendar and Reminders and want it beside your agents (F25).
- Not when you want a signed download or automatic updates (F10, F11).
- Not when you want to keep upstream lazyNotch installed (F8, F51).
- Not when your Mac runs a macOS older than 15 (F1).
- Not when you need live activity from an agent other than the three hooked ones (F35, F36).

One name per thing, fixed for the whole file:

| Thing | Name | Note |
|---|---|---|
| The app | Notchfly | Never lazyNotch or NotchDeck, except in the naming note and credits |
| The face for one agent session | creature | Define it once at first use |
| The dropped-down window | the panel | |
| Fleet, Day, Music, Screens, Rewrite, Dispatch | sections | Bold as UI labels |
| The script an agent runs on each event | hook | |
| Claude Code, Codex, Devin, Herdr, tmux, Antigravity | as written here | |

### 2.4 First-run path

**Prerequisites**, one short list above the commands. Each is a fact to verify:

- macOS 15 or later (F1).
- A MacBook with a notch, worded from what the code does on a screen without one (F2).
- Xcode, with the version worded from the project file (F3).
- git, because the script reads the commit count (F8).
- At least one of Claude Code, Codex or Devin.
- Optional: Herdr or tmux, needed only for **Dispatch** (F29).

**Status sentence**, first line of Install: there is no signed or notarized release, so you build Notchfly from source, and it does not update itself (F10, F11).

**Warning callout**, above the commands. `--install` deletes `/Applications/lazyNotch.app` and `/Applications/NotchDeck.app`, and Notchfly shares the bundle ID `com.lazynotch.app` and the Application Support folder with upstream lazyNotch, so the two cannot be kept side by side (F8, F51).

**Commands**, three, each with a comment that says what it does:

```sh
git clone https://github.com/harshaanNihal/lazynotch.git
cd lazynotch
scripts/build-local.sh --install
```

The comment on the third line names what the script does in order: builds a Release app into `build/`, writes `build.log`, replaces `/Applications/Notchfly.app`, launches it. Its launch behaviour depends on S1.

**Signing note**, one or two sentences after the commands. The script signs with a self-signed certificate named "Notchfly Local Dev" when the login keychain has one. Otherwise it signs ad hoc, and macOS then asks again for the Calendar, Reminders and Keychain permissions after each rebuild (F9). Do not write steps for creating the certificate unless you can verify them.

**First run**, a numbered list. The wording follows the Setup screen (F13 to F21):

1. Setup opens. Pick the agents to watch and the sections to show. Name **Show changes** (the preview of each config edit) and **Never touch** (a Claude profile Notchfly leaves alone).
2. Click **Connect**. Say here that Notchfly adds hooks only after this step. The old "registers hooks on launch" is wrong for a new install (F15).
3. Codex only: in Codex, run `/hooks` and approve the Notchfly hooks. Write no hook count.
4. **Check the connection**: click **Send a test**. This is the first success check. Say what the reader sees when the event arrives (F19).
5. Start an agent session and send a prompt. Say what appears beside the notch, only as far as you traced it (F20).

End with one line on how to reopen the app: it has no Dock icon (F21).

### 2.5 Privacy statement

Heading: `## What Notchfly reads and sends`. No adjectives. No "private", "secure", "local-only" or "nothing leaves". The section is a table the checker can trace row by row, then three short statements.

Build the table from the code, not from the in-app ledger alone: the five `URLSession` call sites and the helper programs the app runs (F45 to F48). Columns: what, when it happens (always, on by default, or only after you turn it on), and where it goes.

Rows to expect. The checker confirms each one and its default:

- Agent hook events, to the local socket only.
- Calendar and Reminders, for **Day**.
- The track that is playing, for **Music**. This includes the Spotify artwork download in `AppleScriptBackend.swift` line 187, which I did not see in the in-app ledger.
- The list of running agent processes, names and folders, for agents without hooks.
- The clipboard, only with **Rewrite** on. The text you rewrite goes to Anthropic through your own Claude CLI.
- The screenshot folder, only with **Screens** on.
- Claude live quota: reads the Claude Code login from the Keychain and calls `api.anthropic.com`.
- Codex live quota: calls `chatgpt.com`.
- The model price list from `models.dev`.
- Pull request status through your `gh` CLI. Its setting defaults to on (`AppSettings.swift` line 256).
- Local service checks against URLs you configure.

Then:

1. One sentence that names what a new install contacts before you change any setting. Write it only after F47 is traced. If it cannot be traced, leave the sentence out and list it as unconfirmed.
2. One sentence that points to the Privacy pane in Settings, which lists each read and each host with the time of last contact (F49).
3. How to uninstall: the action's label, what it removes, and that it also removes upstream lazyNotch's settings because they share a bundle ID (F51).

An absence claim such as "no telemetry" or "no update check" needs a search of the whole tree for every network client (F50). Without that search, leave it out.

### 2.6 Which agents it sees

Three levels in one table. The word "supports" does not appear.

| Level | Agents | How | What you get |
|---|---|---|---|
| Hooks | Claude Code, Codex, Devin | Notchfly adds a hook to the agent's config | Live activity. Say which agents send permission requests (F24, F35) |
| No hooks | The process names in `ProcessDiscoveryService.swift` lines 48 to 54 | Reads the process list, names and folders only. On by default | Presence. Activity only with **Agent activity** on, and only for Claude (F36) |
| Herdr | Any agent Herdr reports in a pane | `herdr agent list`, only when Herdr is installed | The pane's state (F37) |

**Antigravity.** Say exactly this much, after tracing F38: Antigravity has no hooks, and Notchfly installs nothing for it. An Antigravity agent appears when Herdr reports it. Its usage numbers appear only after you turn on the statusline link, which changes one key in Antigravity's settings file after a backup. Never list Antigravity in the same list as the hooked agents. If the place where a user turns the link on cannot be found, keep the Herdr sentence and drop the usage sentence.

### 2.7 Signals from your own scripts

The section moves from after License to position 9, after "How it works", because the diagram introduces the socket. Heading: `## Send a signal from your own script`. It stays in the README: it is short, and it is the one thing a reader can script.

Content, each point from F40 to F43:

- The gate first: signals are accepted only with **Agent tools** on, which is off after a new install.
- The `printf | nc -U` example, split so no line passes 95 characters.
- Fields: `title` (required), `detail`, `url` (http or https only), `level` (`info` or `alert`).
- **Correct the colour.** The current README says an alert "shows in amber". The code uses the fault red and keeps amber for an agent that needs you.
- Limits: read `maxKept` and `lifetime` from the code and say they are limits.
- The socket's folder and file permissions, as the code sets them.

Then one paragraph on the MCP tools (F44): the same setting lets a Claude Code session call Notchfly's tools, and the command that connects them is shown in Settings. Name the tools only as far as `MCPTools.swift` lists them. Do not copy the command, because it contains the installed path.

### 2.8 What does not go in the README

| Content | Where it goes |
|---|---|
| "Formerly NotchDeck (renamed 2026-12-10)" at the top | One naming note in Development: the old names that a reader still meets (`lazyNotch` in the socket folder, `com.lazynotch.app`, the MCP server name `notchdeck`, the `lazynotch/` source folder) and why |
| Support and sponsor ask | Removed (S2) |
| Community Ports | Removed. They port upstream lazyNotch, and upstream's README lists them |
| The Readout and original website credit | Removed. It credits upstream's website, and no file in this tree comes from it (`git ls-files` shows no `website/`). No original website link anywhere |
| The upstream video and `assets/codex-setup.png` | Removed (S3, S8) |
| Theme rules, the theme contract, pack details | Link `DESIGN.md` |
| Per-mascot credits | Link `lazynotch/lazynotch/Mascots/CREDITS.md`, as now |
| Project layout, code style, hook safety | `CONTRIBUTING.md`, linked from Development |
| A changelog or "what's new" | Nowhere. `docs/release-notes/` is upstream's 1.0.0 to 1.3.2 and must not be linked as Notchfly's |
| Version number, theme count, mascot count, hook count, language count | Nowhere. Name the things or point to the file |

No new page under `docs/` this round. Skipped: a `docs/agent-tools.md` reference page. Add it when the signals and MCP text passes about 25 README lines.

Credits keep every attribution for something that is in this repo: the fork credit to Notchi by sk-ruban (GPL-3.0), Claude Island, Aseprite, the gopher and Ferris licences, the mascots from lazyNotch, Neo Mirai. Add one line that links `THIRD_PARTY.md` for the bundled mediaremote-adapter (BSD 3-Clause), which the current README omits. List each line you dropped in your report so the owner sees it.

## 3. Fact list

Every row is a claim the README will make. "Pre-read" is what I saw, so the writer starts ahead. It does not replace the check. Rows marked **risk** are where the current README, PRODUCT.md or a comment disagrees with the code. Paths are relative to the repo root. `app/` stands for `lazynotch/lazynotch/`.

### Identity and requirements

| # | Claim | Where to check | Pre-read |
|---|---|---|---|
| F1 | Minimum macOS version | `lazynotch/lazynotch.xcodeproj/project.pbxproj`, `MACOSX_DEPLOYMENT_TARGET` | 15.0 on every target |
| F2 | What happens on a screen with no notch. **risk** | `app/NSScreen+Notch.swift` 18 to 51, `app/Core/AppSettings.swift` 32 and 263, `app/Views/SettingsAppearanceView.swift` 41 to 53, `app/AppDelegate.swift` 295 | A setting `usePillOnNotchlessScreens` exists and defaults to off. "MacBook with notch" as a hard requirement may be wrong. Write what the code does with the setting off and on |
| F3 | Xcode requirement | `project.pbxproj`: `objectVersion`, `LastUpgradeCheck`, `CreatedOnToolsVersion` | 77, 2720, 26.0. State no minimum you cannot show |
| F4 | Languages, and "follows your system language" | `app/Localizable.xcstrings`, `knownRegions` in `project.pbxproj` | en, ja, ko, vi, zh-Hans, zh-Hant. Name them, write no count |
| F5 | Licence | `LICENSE` | Current README says GPL-3.0-only |
| F6 | Clone URL and default branch | `git remote -v`, `git branch -a` | Remote `mine` is `harshaanNihal/lazynotch`, and its HEAD points at `planner` |

### Install

| # | Claim | Where to check | Pre-read |
|---|---|---|---|
| F7 | What `scripts/build-local.sh` does without a flag | the script, 21 to 27 | Release build into `build/`, log to `build.log`, `codesign --verify`. Needs git (line 15, under `set -euo pipefail`), so a ZIP download fails |
| F8 | What `--install` does. **risk, S1** | the script, 29 to 38. Then `app/Services/ClaudeConfigDirectoryResolver.swift`, `app/Services/HookInstaller.swift` 283 to 296, `app/Services/ClaudeAccountStore.swift` | Quits the app with ID `com.lazynotch.app`, replaces `/Applications/Notchfly.app`, deletes `lazyNotch.app` and `NotchDeck.app`, launches with `CLAUDE_CONFIG_DIR="$HOME/.claude-personal"`. Trace what Setup lists for Claude Code when that folder does not exist |
| F9 | Signing identity and the ad hoc fallback | the script, 2 to 6 and 16 to 19 | "Notchfly Local Dev", then "NotchDeck Local Dev", else ad hoc, which resets permissions each build |
| F10 | No Sparkle, no auto-update. **risk** | Search `lazynotch/` for "Sparkle" and for a `Package.resolved` | No match in Swift, pbxproj, plist or entitlements. The script's comment on line 5 still says "embedded Sparkle framework". Report it as a code problem |
| F11 | No signed or notarized Notchfly release (S4) | `scripts/create-release.sh` 11 to 21, `docs/appcast.xml`, `docs/CNAME`, `docs/release-notes/` | All four are upstream lazyNotch's: team ID and app name in the script, `sk-ruban` download URLs in the feed, notes for 1.0.0 to 1.3.2. Whether the fork has GitHub Releases needs a network call, so list it as unchecked |
| F12 | Nothing else to install for hooks | `app/Resources/lazynotch-hook.sh` 11, the Codex and Devin hook scripts, `AntigravityStatusline.swift` (`needsCommandLineTools`) | Hooks run `/usr/bin/python3 -I`, which needs Apple's developer tools. Xcode covers it. Do not write "no other dependencies" unless all three scripts are read |

### First run

| # | Claim | Where to check | Pre-read |
|---|---|---|---|
| F13 | Setup opens on a new install | `app/Services/SetupState.swift` 72 to 94, `app/AppDelegate.swift` 28 to 34 | Yes, when the preferences domain is empty |
| F14 | Setup's steps and labels | `app/Views/SetupView.swift` 111 to 176, 303 to 313, 345 to 376, 400 to 459 | "Connect your agents", "Approve Codex hooks", "Check the connection", **Connect**, **Show changes**, **Never touch**, "Send a test" |
| F15 | Hooks are added only after Setup. **risk** | `SetupState.swift` 103 to 109, `AppDelegate.swift` 156 | Launch installs hooks only when `setupCompleted` is true. README and `CONTRIBUTING.md` both say "on launch" |
| F16 | Which files each hook install changes | `HookInstaller.swift` 9, 10, 28 to 33, 190 to 199. `CodexHookInstaller.swift` 11 to 19, 91 to 95, 115. `DevinHookInstaller.swift` 11 to 28 | Claude: `settings.json` in each chosen config folder plus one shared script. Codex: `~/.codex/hooks.json` and `hooks = true` in `~/.codex/config.toml`. Devin: `~/.config/devin/config.json` |
| F17 | The Codex approval step | `app/Views/CodexHookSetupView.swift`, `app/Services/CodexHookStatusService.swift` | Codex gets three events. Write no count |
| F18 | "Never touch" profiles get no hooks, Rewrite or Dispatch | `SetupView.swift` 206, `ClaudeAccountStore.swift` (excluded keys), `HerdrService.swift` 148 | Stated in PRODUCT.md. Trace each of the three |
| F19 | What "Send a test" does and shows | `app/Views/Settings/SetupHookTest.swift`, `SetupState.noteArrival` | Sends a test event through the hook. The step shows "Event received" |
| F20 | What appears on the first real event | `app/Services/LazyNotchStateMachine.swift`, `SessionStore.swift` | Not traced. Find which event creates a creature |
| F21 | No Dock icon, and how to reopen | `AppDelegate.swift` 42, `SetupView.swift` 459, `AppSettings.swift` 265 | Accessory app. Menu bar item off by default. Setup says "Click the notch any time, or open Notchfly again from Spotlight" |

### Panel and features

| # | Claim | Where to check | Pre-read |
|---|---|---|---|
| F22 | Tab names and order | `app/Views/PanelPageTabs.swift` (`visibleTabs`) | Fleet, Day, Music, Screens, Rewrite. Rewrite is named Dispatch when only Dispatch is on |
| F23 | Which sections are on after a new install. **risk** | `AppSettings.swift` 254 to 270 and `SetupState.swift` 84 to 88, both | Day on, Music on, Rewrite off, Dispatch off (registered as on, then set off for a new install), Screens off (unregistered). Setup lets the reader change all five |
| F24 | Fleet: creatures, activity, permission requests answered from the notch, the needs-you colour | `app/Views/Fleet/`, `SessionStore+Approvals.swift`, `PermissionPolicy.swift`, `ApprovalsSettingsView.swift`, `DESIGN.md` 201 | Only Claude's hook list has `PermissionRequest`. Say which agents can be approved from the notch. Confirm the colour is amber |
| F25 | Day: calendar is read-only, reminders can be added and completed, focus timer, notes | `lazynotch/Info.plist` 7 to 12, `app/Planner/` | Usage strings say Notchfly "never changes your calendar" and "shows, adds and completes" reminders. Find where notes are stored |
| F26 | Music: which players, which controls, on by default | `app/Services/NowPlaying/`, `THIRD_PARTY.md` | A MediaRemote adapter and an AppleScript backend for Music and Spotify |
| F27 | Screens: click to copy, drag to a creature | `app/Clips/`, especially `ScreenHandoff.swift` | Not traced. Check what the drag needs before claiming it |
| F28 | Rewrite: what it runs and what it reads | `app/Ask/ClaudeAskRunner.swift` 38, 62, 63. `app/Ask/ClipboardHistory.swift`. `SectionServices.swift` 14 | Runs `claude -p --model haiku`. Reads the clipboard only while Rewrite is on |
| F29 | Dispatch needs Herdr or tmux, and starts Claude only | `app/Views/DispatchStore.swift` 19 to 51 | A Herdr tab, or a tmux window when Herdr is not running |
| F30 | Usage and cost ranges, and that live quota is opt-in. **risk** | `app/Models/CostUsageModels.swift` 37 to 49, `AppSettings.swift` 122 to 140, `app/Services/Cost/` | Ranges are 7, 30 and 90 days, month, year, all time. "Last 30 days" is one of several. Claude quota is off until turned on. Codex quota is off on a new install |
| F31 | Sounds are muted when the terminal is focused. **risk** | `app/Services/SoundService.swift`, `TerminalFocusDetector.swift` and its callers, `AttentionPolicy.swift`, `AppSettings+PulseAlerts.swift` 20 | My searches of `SoundService.swift` for "Focused" and "frontmost" found nothing. Trace it or drop the claim |
| F32 | Themes: where to pick one, Match system appearance, Save as theme | `app/Theme/ThemePacks.swift` 14, `ThemeTwins.swift`, `ThemeMix.swift`, `ThemesSettingsView.swift` | Eight packs on `planner`. Write no count (S9) |
| F33 | Keyboard shortcuts | `AppSettings.swift` 355 to 380 | Unset until the user records one. PRODUCT.md's "Opt-Cmd-R" is not a default. Name no default shortcut |
| F34 | Every settings path the README prints. **risk** | `app/Views/PanelSettingsView.swift` and the `Settings*View.swift` files | README, Setup, PRODUCT.md and the Privacy hints name different paths. Read the real tab labels before writing any |

### Agents

| # | Claim | Where to check | Pre-read |
|---|---|---|---|
| F35 | The hooked agents and the events each sends | `app/Models/AgentProvider.swift`, the three installers | Claude has ten events, Codex three, Devin six |
| F36 | Agents without hooks | `app/Services/ProcessDiscoveryService.swift` 48 to 54 and 473, `AppSettings.swift` 261, 262, 346 | Names: claude, codex, gemini, opencode, aider, cursor-agent, amp. On by default. Activity reading is off by default and Claude-only |
| F37 | Herdr | `app/Services/HerdrService.swift` 4 to 92 | Parses `herdr agent list`. Every call does nothing when Herdr is absent |
| F38 | Antigravity | `app/Services/AntigravityIntegration.swift`, `app/Services/Antigravity/AntigravityStatusline.swift` 3 to 5, and the view that turns the link on | No hooks. `isProviderAvailable` returns false. Usage comes from an opt-in statusline link that changes only the `statusLine` key of `~/.gemini/antigravity-cli/settings.json`, after a backup. Not among the process names in F36 |

### How it works

| # | Claim | Where to check | Pre-read |
|---|---|---|---|
| F39 | Each node and arrow of the diagram | `app/Resources/lazynotch-hook.sh` 4 to 8, `app/Services/SocketServer.swift` 20 to 45, `ProviderIntegration.swift` (`normalize`), `LazyNotchStateMachine.swift`, `SessionStore.swift` | Hook script, then the socket at `~/Library/Application Support/lazyNotch/lazynotch.sock`, then the server, then the state machine. The hook exits without output when the socket is missing or not owned by the user. Herdr and process discovery are separate inputs. Keep it to about eight nodes |

### Signals and tools

| # | Claim | Where to check | Pre-read |
|---|---|---|---|
| F40 | Signal fields, limits and colour. **risk** | `app/Services/SignalStore.swift` 5 to 60 | `title` required and cut at 80 characters. `detail` optional, cut at 200. `url` http or https only. `level` info or alert. Alert is red, not amber. `maxKept` 4, `lifetime` 30 minutes. A sound plays |
| F41 | The Agent tools gate, its label, its default, and what it covers | `SocketServer.swift` 70 and 82 and the branch that refuses, `AppSettings.swift` 48 and 342, `app/Views/PrivacySettingsView.swift` (the "Agent tools" row) | The key is unregistered, so it reads as off. I did not find the refusal branch. Find it, and whether it covers signals, MCP, or both |
| F42 | Socket permissions | `SocketServer.swift` 28 and 166 | Folder `0o700`, socket `0o600` |
| F43 | The example command works as written | `SignalStore.swift` 4 and 5, and any signal test under `lazynotch/Tests/` | Confirm by reading. Do not send it to the live socket |
| F44 | MCP tools and how they connect | `app/MCP/MCPTools.swift` 20 to 84, `app/MCP/MCPInstallCommand.swift` 36 to 39, `PrivacySettingsView.swift` 391 | notify, add_task, today, focus_status, fleet_status. The command is `claude mcp add --scope user notchdeck -- <app> --mcp`, shown in Settings |

### Privacy

| # | Claim | Where to check | Pre-read |
|---|---|---|---|
| F45 | Every network call site | `ClaudeUsageServiceDependencies.swift` 62 with `ClaudeUsageService.swift` 70, 71. `ClaudeProfile.swift` 50. `CodexUsageService.swift` 90 with `CodexUsageAPI.swift` 46. `Cost/PricingCatalog.swift` 154 to 156. `LocalServiceMonitor.swift` 103. `NowPlaying/AppleScriptBackend.swift` 187. Then search for any other client | Five `URLSession` sites plus the profile call |
| F46 | Helper programs that reach the network or read the system | `ClaudeAskRunner.swift`, `GitPullRequestResolver.swift`, `HerdrService.swift`, `TerminalBackends.swift`, `PrivacySettingsView.swift` 124 to 149 | `claude -p`, `gh`, `herdr`, `tmux`, `ps`, `lsof` |
| F47 | What a new install contacts with nothing toggled. **risk** | The triggers for `PricingCatalog` and for the `gh` lookup | `showGitBranchAndPullRequest` defaults to on. The price list trigger is not traced |
| F48 | What live quota reads and sends | `KeychainManager.swift`, `ClaudeUsageService.swift`, the Privacy hints | Reads the Claude Code login from the Keychain. Find what the `/v1/messages` fallback sends |
| F49 | The in-app Privacy pane, and whether it lists every host. **risk** | `PrivacySettingsView.swift` 85 to 160 and 326 to 340, `NetworkReceipts.swift` | It lists the Anthropic, ChatGPT and models.dev hosts, Rewrite, `gh` and Local Services. I did not see the Spotify artwork fetch. If it is missing, the README lists it and the report names the gap |
| F50 | Any absence claim (telemetry, update checks) | A search of the whole tree | Not done. Leave the claim out without it |
| F51 | Uninstall | `PrivacySettingsView.swift` 374 to 450, `app/Services/Uninstaller.swift` | Removes hooks, Notchfly's Keychain entries, the Application Support folders, caches and preferences. Also removes upstream lazyNotch's settings |
| F52 | macOS permissions the app asks for | `lazynotch/Info.plist` 5 to 12, `lazynotch/lazynotch/lazynotch.entitlements`, `ModifierDoubleTap.swift` | Automation, Calendar, Reminders, the Desktop folder. Not sandboxed. Check whether the double-tap setting needs Accessibility |

### Credits

| # | Claim | Where to check | Pre-read |
|---|---|---|---|
| F53 | Each credit and licence | `app/Mascots/CREDITS.md`, `THIRD_PARTY.md`, `docs/third-party-licenses.md`, `app/Resources/Fonts/` | mediaremote-adapter is BSD 3-Clause and missing from the README. Check whether the bundled fonts need a credit |
| F54 | The ports and Readout lines can go | `git grep -i "AptatoX\|Emi-Dz\|readout"`, `git ls-files \| grep -i website` | No match outside `README.md`. No `website/` in the tree |

### Code problems seen while preparing this brief

For the lead. The writer and checker report these and fix none of them.

1. `scripts/build-local.sh` line 37 hard-codes the owner's Claude profile folder in a public script (S1).
2. `scripts/build-local.sh` line 5 mentions an embedded Sparkle framework that the project no longer has.
3. `CONTRIBUTING.md` sends issues to upstream, and says hooks install on launch (S6, F15).
4. `scripts/create-release.sh`, `docs/appcast.xml`, `docs/CNAME` and `docs/release-notes/` are upstream's and describe a release path Notchfly does not have.
5. The in-app Privacy ledger may omit the Spotify artwork download (F49).
6. `assets/usage-dashboard.png` is unreferenced and shows real spend figures (S8).

## 4. Images plan

One image. No GIF, no logo, no badges, no light and dark pair.

**Render.** Run this from the worktree. The second argument must be an absolute scratch path, because without it the script writes into the main checkout's research folder.

```sh
scripts/theme-previews.sh readme "$SCRATCH/theme-previews"
```

It runs one XCTest (`ThemePreviewRenderTests`) that draws SwiftUI views to PNG files with sample data. It captures no screen.

**Choose.** Keep `all-cards.png` only. The per-pack files are contrast test sheets with ratio numbers, and each `-notch.png` is a thin black strip. Neither belongs in a README.

**Place.** Copy it to `assets/theme-gallery.png` in the worktree.

**Open it** before using it, and check that:

- it shows only sample text (the earlier render shows "Refactor auth flow" and "3 tools · 2m"), with no name, path or account,
- every card is whole, with no blank or cut-off card,
- it is under 600 KB.

The earlier render is 736 by 910 pixels and 154 KB. Give the `<img>` a `width` of 560, which keeps the shown height under the skill's 900 pixel limit, so it needs no `<details>`.

**Markup.** Centered, under the opening paragraph, with the marker comment above it:

```html
<!-- theme-merge: re-render and update the alt text -->
<p align="center">
  <img src="assets/theme-gallery.png" width="560" alt="...">
  <br>
  <sub>Theme gallery cards, drawn offscreen by <code>scripts/theme-previews.sh</code>
  with sample data. Not a screen capture.</sub>
</p>
```

**Alt text.** Write it after opening the fresh render. One or two sentences: name the packs shown, say that each card has three creatures above a sample session, and say what the marked creature means. No "screenshot of". No count of packs. Verify what the three creatures stand for in the gallery card code before describing them.

Draft, from the `planner` render I opened. Verify it against the fresh render:

> Theme gallery cards for Night, Daylight, Minimal Mono, Neo Mirai, Lab, Fern, Velvet and Linen. Each card shows three creatures above a sample session named Refactor auth flow, and the middle creature carries an alert mark.

**Fallback.** If the harness fails in the worktree, copy `docs/research/2026-12-18-themes/previews/integration-3/all-cards.png`. I opened it: eight cards, sample data only. It predates the last colour changes on `planner`, so say in your report that the image is not from HEAD.

**Limits to state in the report.** The README has no picture of the open panel or the closed notch, because those need a capture the owner has not approved. Do not draw one in text. `site/img/*.png` are not vetted and are not used. The grey background behind the cards comes from the harness. Do not crop or edit the PNG. If the owner wants a different background, that is a change to the test on the theme branch.

**At merge (lead).** Re-render from the merged branch, replace `assets/theme-gallery.png`, and update the alt text and the theme sentence at the two `theme-merge` markers.

## 5. Acceptance criteria for my review

I review the draft at its final path in the worktree, with the writer's report and the checker's table. I return corrections in the `--check` table format. The draft passes when all of these hold.

**Structure**

1. Sections match section 2.2 in order. A missing section is explained in the report.
2. At most 220 lines, and at most 25 before the first `##`.
3. `## Install` exists with that exact heading. Every jump link and anchor resolves.
4. A stranger can answer three questions from the text above the image: what it is, who it is for, and whether there is a download.

**Truth**

5. Every checkable sentence maps to a row in section 3 or to a new row the writer added with a file reference.
6. Every **risk** row is resolved in the report as confirmed, corrected or removed. None is skipped.
7. The report has "Claims I could not confirm" in two parts, and the checker's totals split "confirmed by running" from "confirmed by reading only".
8. No count of themes, mascots, hooks or languages. No version number. No number without a source in the code.
9. No sentence says the app is signed, notarized, sandboxed or self-updating. No sponsor link. No `user-attachments` URL. No Community Ports. No original website link.
10. Antigravity appears only as section 2.6 allows. "Supports" is not used for any agent.
11. The privacy section has no blanket claim. Each row names a setting state and a destination, and the default-on calls are listed.
12. The alert colour in the signals section matches the code.
13. The warning about `--install` deleting `lazyNotch.app` and about the shared bundle ID is above the commands.
14. S1 is resolved by the lead's answer, or the gap is stated in the report. No sentence claims a first-run result that depends on the owner's folder.

**Images**

15. Exactly one image, `assets/theme-gallery.png`, from the harness. The report says the writer opened it. The caption names the script and says it is not a screen capture.
16. The two `theme-merge` markers are present.
17. The old `assets/*.png` are not referenced.

**Prose**

18. No em dash, en dash or semicolon outside code. No emoji. Sentence-case headings.
19. Steps are commands, with the condition first. One instruction per sentence.
20. Each thing has the one name from section 2.3. UI labels are bold and match the app's strings.
21. No sentence could sit unchanged in another project's README. No "simply", "easy", "just", "seamless", "powerful", "real-time".
22. Sentence lengths vary. No run of three or more clipped fragments, and no group of three made to sound complete.

**Process**

23. Stage 4 ran with `--offline` and its result is quoted, or the report says it was skipped and why. No code line passes 95 characters. The Mermaid block parses.
24. The diff holds `README.md` and `assets/theme-gallery.png`, plus the two deletions if the lead approved S8. No code, config, test or other doc changed.
25. One commit on `docs/readme`, staged by explicit path, not pushed.
26. Nothing in "Things nobody in the swarm runs" was run.

## 6. Writer's self-check

Run this from the worktree before handing over. A hit is a prompt to look, not a failure by itself. "Notarized" in "there is no notarized release" is fine.

```sh
f=README.md
wc -l "$f"
awk '/^```/{c=!c; next} !c && /—|–|;/ {print "punct " NR ": " $0}' "$f"
awk '/^```/{c=!c; next}  c && length > 95 {print "wide " NR ": " length}' "$f"
grep -niE 'support(s|ed)? |seamless|powerful|real-time|simply|companion' "$f"
grep -niE 'notariz|sponsor|lazynotch\.app|user-attachments|codex-setup|sk-ruban' "$f"
grep -oE '\]\([^)#:]+\)|src="[^"h][^"]*"' "$f" | sed -E 's/^\]\(|^src="|[)"]$//g' |
  while read -r p; do [ -e "$p" ] || echo "missing: $p"; done
```

Expected: the line count is in budget, no `punct`, `wide` or `missing` lines, and each word hit is one you can defend. `sk-ruban` belongs only in Credits.
