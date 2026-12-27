---
title: "Install and first run"
description: "Install lazyNotch with one command or build it from source, connect your agents, and choose which extensions to switch on."
---

Install lazyNotch with one command or build it from source, connect your agents, and choose which extensions to switch on.

<dl class="glance">
<div><dt>What it is</dt><dd>A signed release that Apple has not notarized, or a source build. No auto-update.</dd></div>
<div><dt>Needs</dt><dd>macOS 15 or later, Apple silicon, Apple's Command Line Tools, and one of Claude Code, Codex or Devin</dd></div>
<div><dt>Defaults</dt><dd>No hooks installed and every extension off until you finish Setup</dd></div>
<div><dt>Settings</dt><dd>Settings › Providers to reconnect, Settings › Extensions to add features</dd></div>
</dl>

## Quick start {#quick-start}

1. **Install.** Run the [command](#command) in Terminal. lazyNotch opens.
2. **Set up.** Setup opens by itself about two seconds after launch.
3. **Connect.** Click **Connect**, then send a prompt in an agent. A creature appears in the notch.

## Install with one command {#command}

```sh title="Terminal"
curl -fsSL https://harshaannihal.github.io/lazynotch/install.sh | bash
```

The command does this, and stops with a message if a check fails:

1. Checks for macOS 15 or later, a Mac with Apple silicon, Apple's Command Line Tools, and that you can write to `/Applications`.
2. If the copy in `/Applications` is current and signed by lazyNotch, it says **is already up to date** and stops.
   - A newer copy there also stops it, and nothing changes.
   - A copy not signed by the release certificate is replaced, after it says **Replacing a copy of lazyNotch from another source**.
   - A second run at the same time stops with **another install is running**.
3. Downloads one zip from this project's GitHub releases.
4. Checks that the zip matches the SHA-256 written in the script, and that the app carries lazyNotch's signature and the expected version.
5. Quits lazyNotch if it is running, puts the new app in `/Applications`, and opens it. If the swap fails, your old app comes back.

You see **Installed lazyNotch**, with the version number. The script sends nothing about you.

### Read the script first {#read-script}

```sh title="Terminal"
curl -fsSL https://harshaannihal.github.io/lazynotch/install.sh -o lazynotch-install.sh
less lazynotch-install.sh
bash lazynotch-install.sh
```

### What this does not protect you from {#limit}

Apple has not checked this app. lazyNotch has no paid Apple developer account, so the app is signed but not notarized. A zip that you download in a browser is **blocked** by macOS, not only warned about. The script's download is not quarantined, so macOS opens it without that check.

The script and its checks come from this project's GitHub. Someone who controlled that account could replace both. If that is not enough for you, [build from source](#build). [SECURITY.md](https://github.com/harshaanNihal/lazynotch/blob/planner/SECURITY.md) has the details.

## Requirements {#requirements}

- macOS 15 or later.
- A Mac with Apple silicon. Intel Macs are not supported.
- Apple's Command Line Tools, for the `python3` that the hooks use. If they are missing, run `xcode-select --install`.
- At least one of Claude Code, Codex or Devin.
- Optional: Herdr or tmux, only for [Dispatch](/lazynotch/docs/extensions/dispatch.html).

A notch is not required. On a screen without one, lazyNotch draws a notch-shaped band, or a pill if you choose **Pill** under **On screens without a notch** in **Settings › Appearance**.

## Build from source {#build}

Building has its own requirements: macOS 26.6 or later, Xcode 27.3 or later. A clone also needs git. Xcode 26.3 cannot compile it. A ZIP download builds too, with build number 0. The built app runs on macOS 15 or later.

```sh title="Terminal"
git clone https://github.com/harshaanNihal/lazynotch.git
cd lazynotch
scripts/build-local.sh --install
```

With `--install`, the script quits the running app, replaces `/Applications/lazyNotch.app`, and launches the new app. Without it, the script only builds a Release app into `build/Build/Products/Release/lazynotch.app`.

<details class="more">
<summary>Details: logs, environment and build number</summary>

The log goes to `build.log`. If the build fails, the script prints up to 20 `error:` lines. With `--install`, the script waits until the running app exits before replacing it.

If the `CLAUDE_CONFIG_DIR` environment variable is set, the script passes it to the app for that launch only. See [a custom Claude folder](/lazynotch/docs/troubleshooting.html#build). The build number is the git commit count.

</details>

## Signing and permissions {#signing}

This applies to a source build. The script signs with a self-signed certificate named **lazyNotch** when your login keychain has one. A stable identity lets macOS recognise each rebuild as the same app, so the Calendar, Reminders and Keychain permissions you granted survive a rebuild.

Without one of those certificates, the script signs ad hoc. macOS then asks again for Calendar, Reminders and Keychain access after each rebuild. The hardened runtime, a macOS protection, is off in both cases.

:::note[Note]
lazyNotch has no Dock icon. Click the notch to open the panel, or open lazyNotch again from Spotlight or Finder. You can also turn on **Show in the menu bar** in **Settings › General**.
:::

## First run {#first-run}

Setup opens by itself about two seconds after launch on a new install. It does not take keyboard focus. lazyNotch installs no hooks until you click **Connect**. On an existing install, Setup is marked complete and does not show.

1. Read **Watch your agents from the notch**. Each agent that lazyNotch found has a switch, with the files that **Connect** will change below its name. The default Claude account, Codex and Devin start on. [Cursor](/lazynotch/docs/guides/cursor.html) is listed if it is on this Mac, and starts off.
2. <span class="tag">Optional</span> Click **Customize**. You see every Claude account, **Show changes** to preview the edit to each file, and switches for **Day**, **Music**, **Screens**, **Shelf**, **Rewrite** and **Dispatch** (only with Herdr or tmux), with the [presets](#presets). The extensions start off. A Claude account marked **Never touch** cannot be selected.
3. Click **Connect**. lazyNotch adds its hooks for the agents you chose, and only then. When you run Setup again, switching a connected agent off and clicking **Connect** removes its hooks. If Setup finds no supported agent, the button reads **Continue**, and you connect later in **Settings › Providers**.
4. <span class="tag">Codex only</span> Follow **Approve Codex hooks**: in Codex run `/hooks` and approve `lazynotch-codex-hook.sh` under **SessionStart**, **UserPromptSubmit** and **Stop**, then send a message in a new Codex chat.
5. Watch **Check the connection**. The test runs by itself and waits for up to five seconds. A pass shows a line that starts with **Event received**. If it fails, fix what the line says and click **Send again**. The test uses one connected agent that is not Codex, because Codex cannot be tested from here.
6. Click **Done**, or **Check my setup** to see [each part](/lazynotch/docs/troubleshooting.html#check-my-setup). Then start an agent session and send a prompt. A creature appears in the notch.

The other button on the first screen is **Not now**. It turns every hook off, marks Setup complete, and Setup does not return by itself. To run it again, open **Settings › Providers** and click **Run setup again**. On a re-run each agent starts from what is connected now, and the button reads **Close**.

## Minimal and Everything presets {#presets}

**Settings › Extensions**, and **Customize** in Setup, show two actions. Pick one, then adjust single switches.

<dl class="glance">
<div><dt>Minimal</dt><dd>Turns every extension off. You keep Fleet with the Night and Daylight themes.</dd></div>
<div><dt>Everything</dt><dd>Turns on every feature extension and every theme extension. <strong>Dispatch</strong> turns on only when Herdr or tmux is installed, and <strong>Voice typing</strong> only on macOS 26 or later.</dd></div>
</dl>

A preset only flips extension switches. It never changes an opt-in such as **Show lyrics** or **Claude live quota**. The hint under the buttons says that **Everything** may ask for Music and Desktop folder access, because turning on **Music** and **Screens** can lead macOS to ask. See [What lazyNotch reads and sends](/lazynotch/docs/privacy.html).

## Add features later {#extend}

Open **Settings › Extensions**. Each feature has one switch, and a **&lt;Name&gt; settings** link appears under it while it is on. Theme extensions are under the **Themes** heading. Switching an extension off stops everything it runs. See [Extensions overview](/lazynotch/docs/extensions/index.html).

## Update {#update}

Run the [install command](#command) again. In a source build, pull the repository and run `scripts/build-local.sh --install`. The Settings footer shows the installed version. lazyNotch makes no update check unless you switch on **Tell me about new versions** in **Settings › General**. See [Update and uninstall](/lazynotch/docs/update-uninstall.html).

A new install starts with Fleet, Night and Daylight only. An install from before version 0.26 keeps every feature it had on and gets every theme switched on. A theme or extension added in a later version starts off, and you switch it on in **Settings › Extensions**.

## Uninstall {#uninstall}

1. Open **Settings › What lazyNotch touches** and scroll to the bottom.
2. Click **Uninstall lazyNotch…**. A card lists what goes: lazyNotch's hooks in your Claude, Codex, Devin and Cursor configs (never your profiles or Claude Code logins), lazyNotch's own Keychain entries, its Application Support folders, `~/Library/Caches/CostUsage/` and `~/Library/Caches/Notchfly/`, and the app preferences (older folders are covered under [Older names and edge cases](#legacy)).
3. Click **Uninstall everything**, or **Cancel**. The result screen reads **lazyNotch data removed**, or **Uninstall finished with errors** with the errors listed.
4. Click **Quit**, then drag lazyNotch to the Trash. Uninstall does not delete the app itself.

If you turned on **Agent tools**, run the remove command from the Agent tools settings in a terminal as well, because uninstall does not remove it. To remove only the hooks, use **Remove all hooks** on the same screen. Agents then stop reporting until you add the hooks again.

<details class="more" id="legacy">
<summary>Older names and edge cases</summary>

- The signing script also accepts the older certificate names **Notchfly Local Dev** and **NotchDeck Local Dev**.
- Uninstall also removes `~/.lazynotch/` and `~/.notchdeck/` if present.

</details>
