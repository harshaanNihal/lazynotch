# Review of README draft f1fca73 (branch docs/readme)

Reviewer: adviser. Inputs: `README.md` at `f1fca73` in `../lazynotch-readme`, the brief's 26 criteria, and `fact-check.md`. I edited nothing. Code paths are relative to `lazynotch/lazynotch/` unless they start with `scripts/` or name a root file.

## Verdict

**Pass with corrections.** The structure, length (177 lines), first screen, image, warning and scope all meet the brief. Every fix below is a text swap. None needs a section moved. Apply the 34 rows, rerun the self-check and the stage 4 offline render, and amend the commit.

Six rows fix a sentence that is false as written: 1, 3, 16, 18, 23 and 26. The rest fix a sentence that is overstated, unclear, or awkward.

## Corrections

Match on the current text, not the line number. Line numbers shift as rows are applied.

| # | Line | Current text | Replacement text | Reason |
|---|---|---|---|---|
| 1 | 7 | Each agent session is a creature, a small glowing character that the closed notch shows. | Each agent session gets a creature, a small glowing character. With the panel closed, the left side of the notch shows the latest agent's creature, and the panel shows one for each session. | False. The closed notch has one slot per side. The left defaults to Latest agent and the right to the usage ring (`Models/NotchSlotContent.swift` 3 to 24, `Core/AppSettings.swift` 166 to 180, `Views/Ears/CollapsedEarsRow.swift` 163 and 179). The fact-check's row 4 cited `FlockStrip`, which is the panel. |
| 2 | 7 | A creature that needs you takes the needs-you colour, which is amber in the default Night theme. | A creature turns amber when its agent needs you. | The sentence is circular and implies other themes differ. The fill is the reserved amber `#FFB454` in every pack (`Theme/ThemePacks.swift` 376 and 549, `Theme/Packs/ThemePack+Velvet.swift` 15, `ThemePack+Linen.swift` 16), and all eight cards in the image show it. |
| 3 | 7 | Click the notch to open the panel, which has tabs for **Fleet**, **Day**, **Music**, **Screens** and **Rewrite**. | Click the notch to open the panel. After a new install it has tabs for **Fleet**, **Day** and **Music**, and you can turn on **Screens**, **Rewrite** and **Dispatch**. | False for a new install. Screens and Rewrite are off, so their tabs are hidden (`Services/SetupState.swift` 84 to 88, `Core/AppSettings.swift` 254 to 270). |
| 4 | 7 | Most of what it shows is read on this Mac | Most of what Notchfly shows is read on this Mac | After row 3, "it" points at the panel. |
| 5 | 19 to 25 | The seven bullets that each start "Use it when" or "Do not use it when". | Two lists. First the sentence "Use it in these cases:" and three bullets: "You run several agent sessions and want to see which one is waiting for you without opening its terminal." "You want to answer a Claude Code permission request from the notch." "You keep your day in Calendar and Reminders and want it next to your agents." Then the sentence "Do not use it in these cases:" and four bullets: "You want a signed download or automatic updates." "You want to keep upstream lazyNotch installed. The two share a bundle ID." "Your Mac runs a macOS older than 15." "You need live activity from an agent other than Claude Code, Codex or Devin. Other agents show as present, or by pane state through Herdr." | Seven lines in a row open with the same words. The facts stay as they are. |
| 6 | 34 | Xcode, and git. | Xcode and git. | Stray comma. |
| 7 | 50 | It launches the app with your `CLAUDE_CONFIG_DIR` when that variable is set, and otherwise lets the app find your Claude folder itself. | With `--install`, it launches the app with your `CLAUDE_CONFIG_DIR` when that variable is set. When the variable is not set, the app finds your Claude folder itself. | "It launches" right after "the script only builds" reads as a contradiction (`scripts/build-local.sh` 29, 36 to 41). |
| 8 | 52 | The script signs with a certificate named | The script signs with a self-signed certificate named | The script's own header says self-signed (`scripts/build-local.sh` 2 to 4). It tells the reader what kind of certificate to make. |
| 9 | 56 | It lists each agent it finds on this Mac. | It lists Claude Code, Codex and Devin when it finds their config folders. | Setup tests folder existence only (`Services/HookInstaller.swift` 283 to 296, `CodexHookInstaller.swift` 292, `DevinHookInstaller.swift` 95). This tells a reader why an agent can be missing. |
| 10 | 57 | Notchfly adds its hooks only after this step. | Notchfly adds its hooks when you click, and not before. | "After this step" can mean step 3. The install runs in `applyConnect` (`Views/SetupView.swift` 525 to 542). |
| 11 | 59 | the step shows "Event received". The test covers Claude Code and Devin. A Codex creature wakes on its first real event. | the step shows a line that starts with "Event received". The test runs one hook, Claude Code's or Devin's. Codex cannot be tested this way, and its creature wakes on its first real event. | The visible line is longer (`Views/Settings/SetupHookTest.swift` 62 to 64). The test runs the first connected agent that is not Codex, so it covers one agent, not two (same file, 16 to 19). |
| 12 | 68 | Claude Code permission requests can be answered here. | You answer Claude Code permission requests here. | Passive. |
| 13 | 70 | The track playing in Music or Spotify, with playback controls. | The track playing in any app that reports to macOS Now Playing, with playback controls. If that source is silent, Notchfly asks Music and Spotify directly. | Fact-check C8. The MediaRemote backend comes first and the AppleScript one starts only when it is unavailable or silent (`Services/NowPlaying/NowPlayingService.swift` 5, 6 and 41). |
| 14 | 71 | Click one to copy it, or drag it onto an agent's creature to type its path into that agent's prompt. | Click one to copy it. Drag one onto a creature to type its path into that agent's prompt. The drag works for an agent in a terminal Notchfly can type into or in a Herdr pane, and not while that agent needs you. | Fact-check C3, with the README's own name "needs you" (`Clips/ScreenHandoff.swift` 4 to 10). |
| 15 | 73 | It shares the Rewrite tab's place. | It uses the same tab as Rewrite. | Plainer. |
| 16 | 75 | Setup lets you change all of these, and Settings, then Sections, changes them later. | Fleet is always on. Setup lets you turn the others on or off, and it offers Dispatch only when Herdr or tmux is available. Settings, then **Sections**, changes them later. | "All of these" is wrong. Fleet has no switch, and Setup shows the Dispatch switch only when `DispatchBackend.current` is not nil (`Views/SetupView.swift` 308 to 314). |
| 17 | 78 | Settings, then Appearance, then Theme picks the look. The same screens have **Match system appearance** and **Save as theme**. | Pick a theme in Settings, then **Appearance**, then **Theme**. That screen also has **Match system appearance**, and **Save as theme** once you customise a pack. | A settings path cannot pick anything. **Save as theme** shows only while the Customize picks are not empty (`Views/ThemeCustomizeSection.swift` 20 to 26). |
| 18 | 88 | The whole Antigravity paragraph. | Antigravity has no hooks. An Antigravity agent appears when Herdr reports it. Its usage numbers appear only after you turn on its link, which Settings, then **Providers**, shows when the folder `~/.gemini/antigravity-cli` exists. Turning the link on copies `settings.json` to a backup, changes the `statusLine` command in `~/.gemini/antigravity-cli/settings.json`, and writes a relay script to `~/.notchdeck/`. Turning it off restores the old value. | Fact-check C2, accepted as written. "Installs nothing for it" is false once the link is on (`Services/Antigravity/AntigravityStatusline.swift` 50, 51 and 62). That phrase came from my brief. |
| 19 | 95 | `flowchart LR` | `flowchart TD` | A chain of nine nodes with long labels, laid left to right, is scaled down to fit GitHub's column. Open the `mermaid-1` shot in the stage 4 rerun. Keep `LR` only if its text is readable there. |
| 20 | 109 | For a Claude Code permission request, the hook waits while you answer in the notch. | For a Claude Code permission request in an interactive session, the hook waits up to 290 seconds while you answer in the notch. | Fact-check C7, accepted as written (`Resources/lazynotch-hook.sh` 211 to 223). |
| 21 | 114 | Signals are accepted only with **Agent tools** on, under Settings, then What Notchfly touches. It is off after a new install. With it off, the socket refuses signals. | Notchfly accepts signals only while **Agent tools** is on, under Settings, then **What Notchfly touches**. The setting is off after a new install. While it is on, any program that runs as your user can send signals and call the tools below. | The first and last sentences said the same thing. The app's own hint carries the warning a reader needs: "Any program running as you can use this" (`Views/PrivacySettingsView.swift` 281). |
| 22 | 126 | Notchfly keeps the latest 4 signals for 30 minutes and plays the alert sound for each. | Notchfly keeps at most 4 signals, drops one that is older than 30 minutes when the next arrives, and plays the alert sound for each unless sounds are muted or the sound is set to None. | `playAlertSound` returns early when muted or set to None (`Services/SoundService.swift` 49 to 53). The 30 minute filter runs only inside `receive` (`Services/SignalStore.swift` 54 to 56, the one use of `lifetime`), so no timer removes a lone signal. |
| 23 | 128 | Settings, then Providers, then Account shows the `claude mcp add` command that connects them. | Settings, then **Providers**, then your Claude account, shows the `claude mcp add` command under **Claude Code tools**. | Fact-check C4, accepted. No screen is titled Account (`Views/ClaudeAccountSettingsView.swift` 86 to 110, `Views/PanelSettingsView.swift` 142). |
| 24 | 135 | Stays on this Mac | Stays on this Mac. With **Agent tools** on, any program that runs as your user can read today's agenda and add reminders. | The row has an exception the app states itself: "Lets agents add reminders and read today's agenda" (`Views/PrivacySettingsView.swift` 281, `MCP/MCPTools.swift` 50 and 66). |
| 25 | 136 | Stays on this Mac, except Spotify artwork, which downloads from the image address Spotify reports | Stays on this Mac. When Notchfly asks Spotify directly, it downloads the artwork from the image address Spotify reports. | The download is in the AppleScript backend only (`Services/NowPlaying/AppleScriptBackend.swift` 179 to 190), which starts only when the first source is unavailable or silent (see row 13). |
| 26 | 139 | The row "Clipboard text, **Rewrite** on, Anthropic, through your own `claude` CLI". | Two rows. "Clipboard text, **Rewrite** on, Read every second into memory on this Mac". Then "Text you rewrite, When you run a rewrite, Anthropic, through your own `claude` CLI". | Fact-check C5, accepted. False as one row: the clipboard is read every second (`Ask/ClipboardHistory.swift` 37), and only a rewrite sends text (`Ask/ClaudeAskRunner.swift` 62, 63). |
| 27 | 141 | **Live Claude quota** on | **Claude live quota** on, which is off by default | Use the label of the screen the section points to (`Views/PrivacySettingsView.swift` 227). Every other row states its default (`Core/AppSettings.swift` 122 to 124). |
| 28 | 142 | Codex live quota on, which is off after a new install | **Codex live quota** on, which is off after a new install | It is a UI label (`Views/PrivacySettingsView.swift` 238). |
| 29 | after 142 | No row for the account lookup. | Add the row "Claude account name, **Show Claude account** on, which is off by default, `api.anthropic.com`". | Fact-check C9, the first half. It is a network call (`Services/ClaudeProfile.swift` 50, `Views/PrivacySettingsView.swift` 231). |
| 30 | 143 | At launch, for cost figures … `models.dev`, a plain request | At launch, and again when a session uses a model with no known price … `models.dev`, a GET of one fixed address | The refresh repeats for unpriced models (`Services/Cost/CostHistoryStore.swift` 220 to 226). "Plain" says nothing (`Services/Cost/PricingCatalog.swift` 154 to 156). |
| 31 | 147 | and downloads Spotify artwork while Spotify plays | and can download Spotify artwork while Spotify plays | Follows row 25. |
| 32 | 149 | Settings, then What Notchfly touches, lists each read and each host, with the time of the last contact. | Settings, then **What Notchfly touches**, lists what Notchfly reads and the hosts it contacts. Beside each host it shows the time of the last contact since launch. It does not list the Spotify artwork download. | Fact-check C6, reworded. "Most" is vague. The time is kept per host and only since launch (`Services/NetworkReceipts.swift` 4 to 12). |
| 33 | 155 | `scripts/test.sh          # run the tests` | Two lines: `scripts/test.sh          # run the focused suites, the default preset` and `scripts/test.sh all      # run every suite` | The default preset is `focused` (`scripts/test.sh` 17 to 21). |
| 34 | 160 | so some names are older than the app | so older names remain in a few places | The names are older than the current name, not than the app. |

One more change applies across the file and has no row of its own: in every settings path, bold the screen name, as rows 16, 17, 18, 21, 23 and 32 already do. The remaining places are line 38 (**Appearance**) and line 57 (**Providers**). "Settings, then What Notchfly touches, lists" parses badly without it.

## Where I differ from the fact-check

| Item | Decision | Why |
|---|---|---|
| C1, private repository | No row | The lead keeps the links and raises it with the owner. Gate for the lead: the repository must be public before merge. |
| C3 | Accepted, reworded | "Waits on a question" becomes "needs you", the README's one name for that state. |
| C6 | Accepted, reworded | "Lists most reads and hosts" is vague. Row 32 says what the screen lists and what the time covers. |
| C8, optional sentence on macOS 15.4 | Overruled | The figure comes from `THIRD_PARTY.md`. I found no version check in `MediaRemoteBackend.swift` (line 98 tests bundled resources and a failure timer). |
| C9, Terminal tabs row | Overruled | The table lists reads and sends. Tab control does neither, and it is off by default. |
| Rows 104, 105, 107, three credits marked unverifiable | Keep all three | They are carried attribution. Dropping a credit is worse than keeping one the code cannot prove. |
| Row 4, closed notch, marked confirmed | Wrong | See row 1. |
| Row 6, panel tabs, marked confirmed | Wrong for a new install | See row 3. |
| Row 38, test covers Claude Code and Devin, marked confirmed | Overstated | See row 11. |
| Row 52, Setup changes all sections, marked confirmed | Overstated | See row 16. |
| Row 78, keeps signals 30 minutes and plays a sound, marked confirmed | Overstated | See row 22. |
| Rows 84 and 94, Spotify artwork, marked confirmed | Overstated | See rows 25 and 31. |

## Criteria

All 26 are met except these, which the rows above fix or the lead has waived.

| Criterion | State |
|---|---|
| 5, 6: every claim traced, every risk row resolved | Met after rows 1, 3, 11, 16, 22, 25 and 30. |
| 11: privacy rows name a state and a destination | Met after rows 24 to 31. |
| 19 to 22: prose | Met after rows 5, 12, 15, 17, 21 and 34. No em dash, en dash, semicolon or banned word is in the draft. |
| 20: UI labels bold and matching the app | Met after rows 27, 28 and the settings-path change. |
| 23: stage 4 | The writer reports a clean offline render. Rerun it and the self-check after the edits, and open the Mermaid shot (row 19). |
| 24: diff scope | The diff also holds `scripts/build-local.sh` and `CONTRIBUTING.md`. Waived by the lead's S1 and S6 decisions. I read the script change and it is correct under `set -u`. |
| 26: nothing forbidden was run | The checker ran `gh api` and one `curl` against the brief's offline rule. No README text depends on it. |

Two errors in the draft came from my brief, not from the writer: "one creature per agent session beside the notch" (brief 2.3) and "Notchfly installs nothing for it" (brief 2.6). Rows 1 and 18 correct them.

## Notes for the lead

None of these blocks the README.

1. `CONTRIBUTING.md` still says the app installs Claude Code hooks on launch. README step 2 now says otherwise, and the README is right.
2. After the script change, the profile the owner's own build launches on depends on the calling shell. With `CLAUDE_CONFIG_DIR` unset, the app starts on `~/.claude`.
3. `scripts/build-local.sh` line 5 still mentions an embedded Sparkle framework.
4. The in-app screen **What Notchfly touches** has no line for the Spotify artwork host, and its uninstall text says "Providers → Account", a screen that does not exist under that name.
5. At the theme merge: re-render `assets/theme-gallery.png` and update the alt text at the first `theme-merge` marker. The sentence at the second marker names no themes, so it needs a change only if the settings path moves.
