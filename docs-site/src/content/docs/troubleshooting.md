---
title: "Troubleshooting"
description: "Find the symptom, see the cause, apply the fix."
---

Find the symptom, see the cause, apply the fix.

<dl class="glance">
<div><dt>What it is</dt><dd>Symptoms, causes and fixes, grouped by area</dd></div>
<div><dt>Start here</dt><dd>Settings › Providers: check the provider row, then <strong>Reconnect</strong>, or <strong>Check my setup</strong></dd></div>
<div><dt>Report a bug</dt><dd><strong>Copy diagnostics</strong> in Settings › Providers</dd></div>
</dl>

## Check my setup {#check-my-setup}

One screen that shows what works and what needs you.

1. Open **Settings › Providers** and click **Check my setup**. You see a count (such as **3 of 4 work. 1 needs you.**), then one line per check under **Agents**, **This Mac** and **Permissions**.
2. Click **Fix** on a line that needs you. It reconnects the hook, opens the Codex steps or Setup, or opens the right page in System Settings. **Open docs** opens this page.
3. Click **Check again**.

**Copy report** copies diagnostics that you can share. Opening the screen never makes macOS ask for a permission. Permissions show only for features that are on. macOS does not let lazyNotch read Automation access, so those lines report only a refusal.

## Agents and hooks {#connection}

### “lazyNotch isn't listening”

**Cause.** This copy of lazyNotch does not receive what your [hooks](/lazynotch/docs/concepts/hooks.html) (scripts agents run on each event) send. Often a second copy is open and receives it instead.

**Fix.** Quit every copy of lazyNotch, then open one. **Quit lazyNotch** is at the bottom of Settings. A copy you cannot see is listed in Activity Monitor.

### “Python for the hooks is missing”

**Cause.** Apple's Command Line Tools are not installed, and the hooks need their `python3`.

**Fix.** Run `xcode-select --install` in Terminal, wait for it to finish, then click **Check again**.

### No creature appears for my agent

**Cause.** lazyNotch installs hooks only when you click **Connect** in Setup, and only for the agents you chose. **Not now** turns every hook off. The provider may also be switched off, or its CLI not found.

**Fix.** Open **Settings › Providers** and look at the provider row. A **Not found** badge means the agent’s command-line tool is missing or, for Cursor, that there is no <code>~/.cursor</code> folder. Otherwise switch the row on, or click **Run setup again**. Then start a new agent session, because a creature waits asleep until its first real hook event.

### A provider health row is red, or says “No events yet”

**Cause.** The hook did not reach lazyNotch. The row shows a reason when it is broken.

**Fix.** Click **Reconnect** on the health row. If it says to run `xcode-select --install`, Python is missing: run that in Terminal to install the Command Line Tools, then choose **Reconnect**. **Copy diagnostics** copies a report you can share.

### Setup says “No event from &lt;Provider&gt; within 5 seconds”

**Cause.** The hook script did not run or could not reach the app.

**Fix.** Follow the reason shown. Reconnect the provider in **Settings › Providers**, then click **Send again**. If Setup is closed, open **Settings › Providers** and click **Run setup again**. The test needs Claude Code, Devin, Cursor, Gemini CLI or Copilot CLI connected, because it cannot test Codex or OpenCode.

### Codex agents never show up

**Cause.** Codex ignores lazyNotch's hooks until you approve them. Codex may also report them disabled, or only some of the three hooks may be installed.

**Fix.** Approve them: [Connect Codex](/lazynotch/docs/guides/codex.html#connect). The approval helper is also in **Settings › Providers**. If Codex says its hooks are disabled and your organization manages them, your administrator may need to enable them. If it cannot find all three hooks, turn the Codex switch off and on to reinstall them.

### A card says it can’t be answered here anymore

**Cause.** The request waited too long, or lazyNotch was restarted while it was open. See [When the card can no longer answer](/lazynotch/docs/fleet.html#when-the-card-can-no-longer-answer).

**Fix.** Choose **Open terminal** on the card, or press <span class="keys"><kbd>Cmd</kbd>+<kbd>J</kbd></span>, and answer there.

### A Cursor chat no longer shows as a Claude agent

**Cause.** Cursor also runs hooks made for Claude Code, so a Cursor chat could appear as a Claude agent. lazyNotch now ignores those.

**Fix.** Switch on Cursor in **Settings › Providers**. See [Cursor](/lazynotch/docs/guides/cursor.html).

### Cursor wants approval and the notch does not say so

**Cause.** lazyNotch cannot see Cursor waiting for approval.

**Fix.** Check Cursor. See [Cursor](/lazynotch/docs/guides/cursor.html#limits).

### I can't answer a Codex or Devin request from the notch

**Cause.** lazyNotch can answer Claude Code and OpenCode, and can approve for Copilot CLI. Gemini CLI shows that it waits, Codex shows activity and some waits, and Devin shows activity only.

**Fix.** Answer in Codex itself. Devin waits are not seen.

### An agent shows as present but with no activity

**Cause.** It runs without hooks, so lazyNotch found the process but is not connected to it.

**Fix.** Connect it in **Settings › Providers**. To see what it is doing without hooks, turn on **Agent activity** in **What lazyNotch touches**. To hide such agents, turn off **Show agents without hooks**.

### A Claude account is missing or untouched

**Cause.** The account is marked **Never touch**, or its folder was not found.

**Fix.** Open the account in **Settings › Providers** and turn off **Never touch**. If the screen reads “This account is no longer on this Mac.”, the folder is gone.

### A working agent shows “quiet 5m”

**Cause.** The agent has sent no events for the time set in **Mark a working agent quiet after**. It is a hint, with no sound.

**Fix.** Check the terminal. Change the time, or choose **Off**, in **Settings › Alerts**.

### A session I finished is gone

**Cause.** **Retire sleeping sessions** removes a sleeping agent after 5 hours by default.

**Fix.** Choose a longer time or **Off** in **Settings › General**. A retired session returns when it sends its next event.

## Notch and panel {#panel}

### Names are gone and there is no sound

**Cause.** [Quiet](/lazynotch/docs/guides/quiet-setup.html#calls) is on. A listed call app or a browser is using the microphone, or **Quiet now** is on.

**Fix.** Click the notch, then **Show**, **Not in a call** or **Turn off Quiet now**. To stop it for calls, switch off **Quiet during calls** in **Settings › Alerts**.

### I can't find lazyNotch, there is no Dock icon

**Cause.** lazyNotch runs without a Dock icon.

**Fix.** Click the notch, or open lazyNotch again from Spotlight. Turn on **Show in the menu bar** in **Settings › General** for a menu-bar item, or record a **Toggle panel** shortcut there.

### The usage ring is missing, or shows only one provider

**Cause.** **Usage ring** is set to one provider. If that provider is off, signed out or has no figure, the ring is hidden.

**Fix.** Choose **Automatic**, or another provider, in **Settings › Appearance › Usage ring**. The line under the preview says why nothing shows.

### Float panel is partly hidden behind the camera

**Cause.** The **Float panel** button (which detaches a pinned panel from the notch so you can drag it) sits just left of the camera housing. At a display resolution scaled for more space, the housing can cover part of it.

**Fix.** Click the part you can see, or use the default display resolution.

### The notch disappears in a fullscreen app

**Cause.** **Hide in fullscreen apps** is on. It hides the closed notch and hover while a fullscreen window is on the notch screen.

**Fix.** Leave fullscreen, then turn it off in **Settings › Appearance**. To hide the notch only for video, use **Hide while a video plays in fullscreen** instead.

### My screen has no notch and I see a band

**Cause.** On a screen without a notch lazyNotch draws a notch-shaped band.

**Fix.** Choose **Pill** under **On screens without a notch** in **Settings › Appearance** for a pill.

### The notch is on the wrong display

**Cause.** **Screen** is on **Automatic**, which uses the built-in or main display.

**Fix.** Choose **Follow active display** or a named display under **Screen** in **Settings › General**.

### A shortcut does nothing, or is refused

**Cause.** All global shortcuts are off until you record one. A shortcut needs <kbd>Cmd</kbd>, <kbd>Opt</kbd> or <kbd>Ctrl</kbd>, and one already used by another action is refused with a beep.

**Fix.** Record it again in **Settings › General**. The Rewrite shortcut also needs the Rewrite extension on.

### Double-tap does not open the panel

**Cause.** **Open with a double-tap** opens the panel when you tap Ctrl or Opt twice. It needs Accessibility access.

**Fix.** Turn it on, then allow lazyNotch in **System Settings › Privacy &amp; Security › Accessibility**. The row reads **Accessibility is on.** once macOS trusts the app. lazyNotch checks again each time it becomes active.

### I can't type in the panel

**Cause.** **Keyboard focus when the panel opens** may be on **Never**, or the panel opened by hover or automatically. Those opens do not take your typing.

**Fix.** Click a text field, or set the option to **When I open it** or **Always** in **Settings › General**.

### No sound when an agent finishes

**Cause.** The sound is muted, **Quiet while a terminal is in front** is on, you are already in that agent's pane, or a Focus session holds the sound.

**Fix.** Click the bell in the panel header to unmute. Turn off **Quiet while a terminal is in front** to hear every finished reply, or check **Hold finished-agent sounds during Focus** under Day settings.

### The panel text is small or large

**Cause.** **Zoom** is on **Automatic**, which picks Large only at 1100 points of visible screen height or more.

**Fix.** Choose **Standard** or **Large** beside **Zoom** in **Settings › Appearance**.

## Permissions {#permissions}

### macOS asks for Calendar, Reminders or Keychain access after every rebuild

**Cause.** You built without a lasting signature, so macOS sees each build as a different app.

**Fix.** Create the certificate described in [Signing and permissions](/lazynotch/docs/install.html#signing), then rebuild.

### Music says “Music needs permission”

**Cause.** macOS refused lazyNotch Automation access to Music and Spotify.

**Fix.** Allow lazyNotch under **System Settings › Privacy &amp; Security › Automation**, then play something. The **Open System Settings** button on that screen goes there. Browser audio needs no permission.

### Jumping to a terminal tab does not pick the exact tab

**Cause.** macOS refused Automation for your terminal, so **Terminal tabs** cannot control iTerm2 or Terminal.

**Fix.** Allow it under **Privacy &amp; Security › Automation**. **What lazyNotch touches** has an **Open System Settings** button for this.

### Day says to turn on Calendar or Reminders access

**Cause.** Access was denied. Calendar and Reminders are asked for separately, and Day works with either.

**Fix.** Use the **Open System Settings** action on the Day page, or allow lazyNotch under **Privacy &amp; Security** for Calendars or Reminders.

### Screens says it can't read the screenshot folder

**Cause.** The folder is in Desktop, Documents or Downloads and you refused access.

**Fix.** Allow it under **System Settings › Privacy &amp; Security › Files &amp; Folders**. If the folder does not exist, pick another in the Screenshot app's Options.

## Extensions {#extensions}

### A tab I expected is missing

**Cause.** Its extension is off. Every feature starts off on a new install.

**Fix.** Turn it on in **Settings › Extensions**, or use the **Everything** preset. See [Extensions overview](/lazynotch/docs/extensions/index.html).

### Dispatch is greyed out

**Cause.** The row reads **Needs Claude Code** because lazyNotch found no `claude` command. **Everything** skips it for the same reason.

**Fix.** Install Claude Code, reopen lazyNotch, then switch Dispatch on.

### Lyrics do not show

**Cause.** **Show lyrics** is off by default. Lyrics also come only for Music and Spotify tracks, never browser tracks, and only synced lyrics.

**Fix.** Turn on **Show lyrics** in **Settings › Extensions › Music**. It sends the title, artist and album to `lrclib.net`. See [What lazyNotch reads and sends](/lazynotch/docs/privacy.html).

### Screens still shows the old folder after I changed the screenshot location

**Cause.** lazyNotch reads the folder when Screens is turned on, at launch, and when you open the Screens page. It does not watch for the change.

**Fix.** Open the Screens page.

### Agent tools shows “Move lazyNotch to Applications first”

**Cause.** macOS runs the app from a temporary copy ("translocation"), so it cannot give a stable command.

**Fix.** Move lazyNotch to `/Applications` and open it from there.

### lazyNotch stopped using my music or Focus slots on the notch

**Cause.** While music plays or a Focus session runs, the closed notch shows it instead of your left and right slots (what you chose for each side of the notch).

**Fix.** They return when it stops.

### Right Command does nothing, or is refused

**Cause.** **Talk to agents** is off, or the notch says why: the agent is busy, the card can't be answered by voice, or names are hidden for a call.

**Fix.** Read the line under the notch. See [Talk to agents](/lazynotch/docs/extensions/voice.html#talk-to-agents) and [Answer by voice](/lazynotch/docs/extensions/voice.html#answer-by-voice).

### The Shelf offers no agent

**Cause.** Only resting agents can take a file. An agent that is working, has a helper running, waits on you, or has not been heard from since lazyNotch started is left out.

**Fix.** Wait for it to finish, or type to it in its terminal once. See [Shelf](/lazynotch/docs/extensions/shelf.html#drop).

### The Shelf says it couldn’t read all of the saved list

**Cause.** <code>shelf.json</code> is damaged.

**Fix.** The files themselves are untouched. Add the missing ones again. The old list is kept as <code>shelf.json.damaged</code> once the Shelf saves. See [Shelf](/lazynotch/docs/extensions/shelf.html#remembers).

### A Shelf file says “File is gone”

**Cause.** It was deleted, it is in the Trash, or its disk is not connected.

**Fix.** Click **Remove** on the file, or bring the file back. See [Shelf](/lazynotch/docs/extensions/shelf.html#remembers).

## Build and install {#build}

### The build fails, or fails on the commit count

**Cause.** In a clone, the script reads the commit count from git, so git must work. A ZIP download has no history and builds with build number 0.

**Fix.** Use `git clone https://github.com/harshaanNihal/lazynotch.git`. If it says git is missing, run `xcode-select --install`. On failure the script prints up to 20 `error:` lines and writes `build.log`.

### lazyNotch can't find my Claude folder

**Cause.** The app asks your login shell for `CLAUDE_CONFIG_DIR`, and uses `~/.claude` without one. A value given for one launch, such as to the build script, is gone the next time lazyNotch opens.

**Fix.** Add `export CLAUDE_CONFIG_DIR="$HOME/<your folder>"` to your shell's startup file, such as `~/.zshrc`. Then quit lazyNotch and open it again. See [Several Claude accounts](/lazynotch/docs/guides/several-claude-accounts.html#default-folder).

## Still stuck {#more}

Open **Settings › Providers** and click **Copy diagnostics**, then report the problem in the [issue tracker](https://github.com/harshaanNihal/lazynotch/issues/new/choose).
