---
title: "Settings reference"
description: "Every screen in Settings, with each row and its default."
---

Every screen in Settings, with each row and its default.

<dl class="glance">
<div><dt>What it is</dt><dd>One reference for every Settings screen, with each row and its default</dd></div>
<div><dt>Where it lives</dt><dd>The gear in the panel header, or <span class="keys"><kbd>Cmd</kbd>+<kbd>,</kbd></span></dd></div>
<div><dt>Defaults</dt><dd>Hooks and extensions off until Setup; sounds and key hints on</dd></div>
<div><dt>Needs</dt><dd>Accessibility for the double-tap, Keychain for live quota</dd></div>
</dl>

## Open Settings {#open}

Click the gear in the panel header, press <span class="keys"><kbd>Cmd</kbd>+<kbd>,</kbd></span> in the panel, or choose **Settings…** from the menu-bar item. <span class="keys"><kbd>Cmd</kbd>+<kbd>\[</kbd></span> goes back one screen, and at the root it leaves Settings. <span class="keys"><kbd>Cmd</kbd>+<kbd>W</kbd></span> closes the panel. <kbd>Esc</kbd> goes back one level, then closes it.

The root list has three groups.

- **App**: **General**, **Appearance**, **Alerts**, **Extensions**.
- **Connections**: **Providers** and **Live Claude quota**.
- **Agents &amp; data**: **Approval history** and **What lazyNotch touches**.

The footer shows **lazyNotch &lt;version&gt;** and a quiet **Quit lazyNotch** button. Screens slide in from the right unless Reduce Motion is on or the theme motion is Still, in which case they crossfade or do not animate.

<figure>
<img loading="lazy" src="/lazynotch/docs/img/settings-general.png" width="808" height="880" alt="The General settings screen with keyboard shortcut, panel and system rows.">
<figcaption>Settings › General. Sample data.</figcaption>
</figure>

## General {#general}

Shortcuts, how the panel opens and behaves, and system options.

There is no language setting here. The interface follows your system language, and it ships in English, Japanese, Korean, Vietnamese, and Simplified and Traditional Chinese.

### Keyboard shortcuts

| Setting | Default | What it does |
| --- | --- | --- |
| Toggle panel | Not set | Opens or closes the panel from anywhere. |
| Next agent waiting | Not set | Opens the next agent that needs you. |

Every global shortcut is off until you record one. Click the button, then press the keys. <kbd>Esc</kbd> cancels, and a bare <kbd>Delete</kbd> clears the shortcut. A shortcut needs at least one of <kbd>Cmd</kbd>, <kbd>Opt</kbd> or <kbd>Ctrl</kbd>. <kbd>Shift</kbd> alone is not enough, and a modifier key alone is rejected. A key already used by another action beeps and shows **That shortcut is already used by another action.** A third shortcut, **Rewrite**, lives with the [Rewrite extension](/lazynotch/docs/extensions/rewrite.html).

### Panel

| Setting | Default | What it does |
| --- | --- | --- |
| After answering, go to the next waiting agent | On | Moves to the next waiting agent after you answer. Only when **Next agent waiting** or the double-tap opened the panel. |
| Show key hints on permission requests | On | Shows the key caps, such as <span class="keys"><kbd>Cmd</kbd>+<kbd>Return</kbd></span>, on request cards. |
| Haptic feedback | On | A light tap on the trackpad when you toggle, select or press things in the panel. |
| Open with a double-tap | Off | Double-tap a modifier key to open the next waiting agent, or the panel. A chooser sets <kbd>Ctrl</kbd> (default) or <kbd>Opt</kbd>. Turning it on asks macOS for Accessibility access. The row then reads **Accessibility is on.**, or offers **Needs Accessibility — Open System Settings**. |
| Keyboard focus when the panel opens | When I open it | **When I open it**: a click, shortcut or double-tap open takes your typing, a hover open does not. **Never**: the panel never takes your typing on its own, so click a text field to type. **Always**: takes your typing whenever the panel opens, even on hover. A panel opened automatically, such as by first-run Setup, never takes focus. |
| Screen | Automatic | Which display holds the notch. **Automatic** picks the built-in or main display. **Follow active display** uses the display under the pointer. Each connected display is also listed. |
| Expand on hover | Off | Resting the pointer on the middle of the notch for 300 ms opens the panel. Leaving the open panel closes it after 500 ms, unless it is pinned. While music plays, hovering the closed band opens the compact player instead. Hover does nothing while the notch is hidden for a fullscreen app. |
| Show agents without hooks | On | Lists agents lazyNotch finds running that it is not connected to. |

### System

| Setting | Default | What it does |
| --- | --- | --- |
| Launch at login | Off | Registers lazyNotch as a macOS login item. If macOS refuses, the error shows under the row. |
| Show in the menu bar | Off | Adds a bolt item with **Open lazyNotch**, **Settings…** and **Quit lazyNotch**. |
| Keep Mac awake while agents work | Off | Stops the Mac from sleeping while an agent is working. |
| Tell me about new versions | Off | Asks GitHub once a day for the latest release. When a newer one exists, shows **Version … is available.** and **Copy update command**. Nothing is downloaded or installed. |
| Retire sleeping sessions | 5h | Removes a sleeping agent from the flock after 30m, 1h, 2h, 5h, 12h or 24h. **Off** keeps them forever. A retired session returns when it sends its next event. |
| Panel keys | Collapsed | An expandable list of the panel shortcuts. See [Panel keys](#panel-keys). |

## Appearance {#appearance}

Theme, panel size and what the closed notch shows.

| Setting | Default | What it does |
| --- | --- | --- |
| Theme | Night | Shows the current pack and opens the [Theme](#theme) screen. |
| Panel size | Automatic | **Standard**, **Large** or **Automatic**. Large is 1.25 times the panel and 1.125 times the text. Automatic picks Large when the visible screen height is at least 1100 points. |
| Main usage bar | Session | **Session** or **Weekly**, for the usage bar at the foot of the panel. For Devin, Session shows as **Daily**. |
| Show Git branch &amp; PR | On | Shows the branch and pull request for a session. The pull request lookup uses GitHub through your `gh` CLI. |
| Hide in fullscreen apps | Off | Hides the closed notch and hover while a fullscreen window is on the notch screen and lazyNotch is not frontmost. It stays hidden when an agent needs you; sounds and the edge glow still tell you. |
| Notch left | Latest agent | What the left ear shows. Options: Latest agent, Usage ring, Usage line, Focus &amp; next meeting (listed only while Day is on), Claude, Codex, Devin, Nothing. |
| Notch right | Usage ring | What the right ear shows. Same options. Picking one the other side uses offers **Swap**, and the two sides trade places. Picking one that conflicts, such as two agent creatures, offers **Replace**, and the other side falls back to Usage ring. |
| Usage ring | Automatic | Whose limit the closed-notch ring shows. Opens the [Usage ring](#usage-ring) screen. |
| On screens without a notch | Notch | **Notch** draws a notch-shaped band. **Pill** draws a pill. |
| Show ears when no agent is running | On | Keeps the ears visible when nothing runs. |

A live preview of the closed notch sits above **Notch left** and **Notch right**. While music plays or a Focus session runs, the notch shows that instead, and the preview says so. The slots return when it stops.

### Usage ring {#usage-ring}

Reached from **Appearance › Usage ring**. A preview of the closed notch shows the ring as it reads now, and a line under it says what you are looking at, for example **Claude weekly, 62%**. Choose one row under **Show**.

| Setting | Default | What it does |
| --- | --- | --- |
| Automatic | Selected | **The fullest limit of every provider**. |
| Claude, Codex, Devin, Antigravity | Not selected | That provider’s fullest limit only. |

The line under the preview can also read:

- **Claude extra usage, 40%**: a spent session is running on extra usage.
- A provider and percentage ending in **(out of date)**: the last reading, held over.
- **Devin has no limit**: the plan has no usage limit.
- **Nothing to show for Codex right now, so the ring is hidden.** On **Automatic** the line does not name a provider.
- **The ring is off. Turn it on with Notch left or Notch right.** Neither side shows the ring or the usage line.

## Theme {#theme}

Reached from **Appearance › Theme**. A gallery of cards shows the packs you have, then your saved themes. Night and Daylight are always there. Other packs appear while their theme extension is on, and **More themes in Extensions** opens that screen. [Themes](/lazynotch/docs/themes.html) describes each pack.

| Setting | Default | What it does |
| --- | --- | --- |
| Match system appearance | Off | Uses the dark pack in dark mode and the light pack in light mode. A pack with no twin stays as it is. |
| Avatar | Pack default | Glow, Orb, Monogram, Dot or Sun disc. Dimmed while mascots are on. |
| Accent | Pack default | Lime, Mint, Glacier, Lilac or Orchid. |
| Font | Pack default | Rounded, System, Serif or Mono. |
| Corners | Pack default | Round, Soft or Square. |
| Motion | Pack default | Lively, Calm or Still. Reduce Motion in System Settings always holds everything still. |
| Glow | Pack default | Off, Soft or Bright. |
| Colours | Pack colours | Per-role colour pickers behind **Show colours**, with **Reset all colours**. The amber of **Needs you** is reserved and cannot be set. The screen warns about low contrast and colours that are close together. |
| Series colours | Brand | Chart colours: **Brand**, **Moon &amp; teal** or **Custom**, with **Reset chart colours**. Charts only. |

Once you change anything, **Save as theme** and **Reset to &lt;Pack&gt; defaults** appear. Picking a pack that clears your changes shows **Customizations reset** with **Undo**. Deleting a saved theme shows **Theme deleted** with **Undo**. Hovering an option previews it without saving.

## Alerts {#alerts}

Sounds, reminders and the live readout beside the notch.

| Setting | Default | What it does |
| --- | --- | --- |
| Notification sound | Purr | Pick a built-in sound, or **None** to mute. **Add** imports your own audio file. Custom sounds can be renamed, and deleting one asks twice. |
| When an agent finishes | Same sound | Plays a different sound when a turn finishes. |
| Quiet while a terminal is in front | On | Skips the sound while a terminal app is in front. Turn off to hear every finished reply. |
| Stay quiet when you're already in that agent's pane | On | Skips the glow and sound when its terminal pane is in front. |
| Remind me once if an agent is still waiting | Off | Reminds you once. **Remind after** then appears: 3 min, 5 min (default) or 10 min. |
| Mark a working agent quiet after | 5 min | Off, 5, 10 or 15 min. Shows a word like “quiet 5m” in the ears and flock. No sound. |
| Live ears | On | Shows agent name and status beside the notch. |
| Preview ears | — | A **Preview** button that plays a sample readout. |

The bell button in the panel header mutes and unmutes sounds. With Day on, **Hold finished-agent sounds during Focus** also holds them.

### Quiet {#quiet}

| Setting | Default | What it does |
| --- | --- | --- |
| Quiet during calls | On | Hides names and messages and turns sounds off while a call app or browser uses the microphone. See [Quiet during calls](/lazynotch/docs/guides/quiet-setup.html#calls). |
| Quiet now | Off | The same, until you turn it off or quit lazyNotch. |

## Extensions {#extensions}

The screen opens with the **Minimal** and **Everything** presets (see [Install options](/lazynotch/docs/install.html#presets)), then a **Features** list and a **Themes** list. Every switch starts off on a new install. Each feature's settings are on its own page.

| Setting | Default | What it does |
| --- | --- | --- |
| Day | Off | Calendar, reminders, notes and a focus timer. See [Day](/lazynotch/docs/extensions/day.html). |
| Music | Off | Now playing in the panel and the closed notch. See [Music](/lazynotch/docs/extensions/music.html). |
| Screens | Off | Your latest screenshots, one tap away. See [Screens](/lazynotch/docs/extensions/screens.html). |
| Shelf | Off | Keep files at the notch, to AirDrop or give to an agent. See [Shelf](/lazynotch/docs/extensions/shelf.html). |
| Rewrite | Off | Rewrite what you copied, with a shortcut. See [Rewrite](/lazynotch/docs/extensions/rewrite.html). |
| Dispatch | Off | Start an agent in Herdr or tmux from the panel. With both installed, Dispatch settings chooses which. The row is disabled and reads **Needs Herdr or tmux** when neither is installed. See [Dispatch](/lazynotch/docs/extensions/dispatch.html). |
| Spend | Off | What your agents cost, by day and by model. See [Spend](/lazynotch/docs/extensions/spend.html). |
| Mascots | Off | Give each agent its own character. See [Mascots](/lazynotch/docs/extensions/mascots.html). |
| Voice typing | Off | Hold right Option, speak, and your words are typed at the cursor. Needs macOS 26. See [Voice typing](/lazynotch/docs/extensions/voice.html). |
| Edge glow | Off | A soft glow at the screen edge when an agent needs you. See [Edge glow](/lazynotch/docs/extensions/edge-glow.html). |
| Agent tools | Off | Let agents add reminders and show you a note. See [Agent tools](/lazynotch/docs/extensions/agent-tools.html). |
| Local services | Off | Lights for the dev servers you run. See [Local services](/lazynotch/docs/extensions/local-services.html). |
| Theme extensions | Off | Eleven switches: Minimal Mono, Neo Mirai, Lab, Fern, Velvet &amp; Linen, Phosphor, Constellation, Sticker, Volt Brutal &amp; Volt Paper, Swiss Signal &amp; Swiss Carbon, Prism &amp; Quartz. See [Themes](/lazynotch/docs/themes.html). Switching off the theme in use moves you to Night, or Daylight for a light theme, and keeps your changes as a saved theme. |

## Providers {#providers}

One row per Claude account, then Codex, Devin and Cursor. A **Devin Cloud** row appears too, and an Antigravity row appears only when its statusline is available, which means the folder `~/.gemini/antigravity-cli` exists. Each row has a status badge and a switch, except Devin Cloud, which has a status badge and opens its own screen. On installs the hook in the agent's config, and off removes it. If the install fails, the switch stays off and the badge shows **Error**. A provider whose CLI is missing shows **Not found** and is disabled.

| Provider | What you get |
| --- | --- |
| Claude | Approve and answer here. |
| Codex | Activity and some waits. Answer in Codex. |
| Devin | Activity only. Waits are not seen. |
| Cursor | Activity only. Waits are not seen. Off until you switch it on. See [Cursor](/lazynotch/docs/guides/cursor.html). |
| Antigravity | Usage only. An opt-in that points the Antigravity CLI statusline at lazyNotch. Turning it off restores it. |
| Devin Cloud | Sessions on Devin's servers, with an API key. Paste a personal access token on its screen. lazyNotch keeps it in the Keychain and asks `api.devin.ai`. Buttons: **Get an API key**, and **Disconnect** or **Forget key**. |

A Claude row's chevron opens the account screen with **Name**, **Colour** (Orange, Blue, Green, Purple, Pink or Teal), **Folder** and **Never touch** (default off). With **Never touch** on, lazyNotch adds no hooks to that account and runs no Rewrite with it.

Under each provider, a health row shows **Last event &lt;time&gt;** or **No events yet**, a red reason when broken, and a **Reconnect** button. **Copy diagnostics** copies a report. **Check my setup** shows [what works](/lazynotch/docs/troubleshooting.html#check-my-setup). **Run setup again** reopens Setup. The Codex approval helper appears while Codex hooks are installed but not approved. See [Troubleshooting](/lazynotch/docs/troubleshooting.html).

<details class="more">
<summary>Details: Devin Cloud polling</summary>

lazyNotch asks `api.devin.ai` every 10 to 60 seconds.

</details>

## Live Claude quota {#quota}

This row opens **What lazyNotch touches**. Its badge reads **Connected** when a Claude account is connected, **Not connected** when the switch is on but you are not signed in, and **Set up** when the switch is off. The switch itself is described below.

## Approval history {#approvals}

Lists recent permission decisions: the newest 50, each expandable, with a 24-hour strip and a **Reveal in Finder** button for the log file. An optional **Asked most often** block shows the top five repeated rules. When empty, the screen reads **No permission decisions recorded yet.** Each row is **Allowed**, **Remembered** or **✕ Denied**, with a risk of **Read-only** or **Danger**, and shows who decided: you, **via Approve all read-only**, or **on collapse**.

<details class="more">
<summary>Details: log limits</summary>

The log keeps up to 2,000 records and 5 MB. Only the first 120 characters of a command are recorded.

</details>

## What lazyNotch touches {#touches}

Lists the config files lazyNotch adds hooks to, what it reads, what it runs, what it writes and every host it contacts. See [What lazyNotch reads and sends](/lazynotch/docs/privacy.html) for the full list. The switches on this screen:

| Setting | Default | What it does |
| --- | --- | --- |
| Claude live quota | Off | Reads your Claude Code login from the Keychain and asks Anthropic's usage endpoint. A confirmation card warns that Anthropic restricts third-party use of subscription logins. Cost and token totals from local logs work without it. |
| Show Claude account | Off | Asks Anthropic's profile endpoint who is signed in, only while on. |
| Codex live quota | Off on a new install, on after an upgrade that already had preferences | Reads your Codex login and asks ChatGPT's usage endpoint. |
| Show agents without hooks | On | Lists running agent processes on this Mac (names and folders only), with a count. |
| Agent activity | Off | Shows what agents without hooks are doing, from their last prompt and reply in session files on this Mac. |
| Terminal tabs | On | Controls iTerm2 and Terminal tabs with AppleScript, to jump to the exact tab. Asks for Automation permission once. |

The screen also has **Remove all hooks**, which appears only when hooks are installed, and **Uninstall lazyNotch…**. See [Update and uninstall](/lazynotch/docs/update-uninstall.html#remove-all).

## Panel keys {#panel-keys}

The **Panel keys** row under **General › System** expands to this list.

| Keys | What they do |
| --- | --- |
| <span class="keys"><kbd>Up</kbd> <kbd>Down</kbd></span> | Move between agents |
| <span class="keys"><kbd>Cmd</kbd>+<kbd>Return</kbd></span> | Approve a permission request |
| <span class="keys"><kbd>Cmd</kbd>+<kbd>Delete</kbd></span> | Deny a permission request |
| <span class="keys"><kbd>Shift</kbd>+<kbd>Cmd</kbd>+<kbd>Return</kbd></span> | Approve every read-only request |
| <span class="keys"><kbd>Cmd</kbd>+<kbd>J</kbd></span> | Jump to the agent's terminal |
| <span class="keys"><kbd>Cmd</kbd>+<kbd>R</kbd></span> | Reply to the agent |
| <span class="keys"><kbd>1</kbd> to <kbd>9</kbd></span> | Answer a question with option 1 to 9 |
| <span class="keys"><kbd>Cmd</kbd>+<kbd>1</kbd> to <kbd>9</kbd></span> | Load a clipboard entry in Rewrite |
| <span class="keys"><kbd>Cmd</kbd>+<kbd>1</kbd> to <kbd>3</kbd></span> | Switch between Day sections |
| <span class="keys"><kbd>Ctrl</kbd>+<kbd>1</kbd> to <kbd>5</kbd></span> | Jump to Fleet, Day, Music, Screens or Rewrite |
| <span class="keys"><kbd>Left</kbd> <kbd>Right</kbd></span> | Move along the page tabs while they have focus |
| <span class="keys"><kbd>Shift</kbd>+<kbd>Cmd</kbd>+<kbd>C</kbd></span> | Copy the latest Rewrite reply |
| <span class="keys"><kbd>Cmd</kbd>+<kbd>Return</kbd></span> in Notes | Turn the current line into a task |
| <kbd>Space</kbd> | Play or pause on Music; start or pause on Focus |
| <span class="keys"><kbd>Cmd</kbd>+<kbd>\[</kbd></span> | Go back one screen |
| <span class="keys"><kbd>Cmd</kbd>+<kbd>,</kbd></span> | Open Settings |
| <kbd>Return</kbd> | Open Fleet from the compact player |
| <kbd>Esc</kbd> | Go back a level in Settings or usage, otherwise close the panel |
| <span class="keys"><kbd>Cmd</kbd>+<kbd>W</kbd></span> | Close the panel |

See [Keyboard and mouse](/lazynotch/docs/keyboard.html) for how these fit together.
