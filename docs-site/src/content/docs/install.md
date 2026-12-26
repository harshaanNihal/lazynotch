---
title: "Install and first run"
description: "Build lazyNotch from source, connect your agents, and choose which extensions to switch on."
---

Build lazyNotch from source, connect your agents, and choose which extensions to switch on.

<dl class="glance">
<div><dt>What it is</dt><dd>A source build. There is no signed or notarized release and no auto-update.</dd></div>
<div><dt>Needs</dt><dd>macOS 26.6 or later, Xcode 27.3 or later, git, and one of Claude Code, Codex or Devin</dd></div>
<div><dt>Defaults</dt><dd>No hooks installed and every extension off until you finish Setup</dd></div>
<div><dt>Settings</dt><dd>Settings › Providers to reconnect, Settings › Extensions to add features</dd></div>
</dl>

## Quick start {#quick-start}

1. **Build and install.** Run `scripts/build-local.sh --install` ([details](#build)).
2. **Open.** Setup opens by itself about two seconds after launch.
3. **Pick agents and a preset.** Leave the agent switches on, then choose **Minimal** or **Everything** ([presets](#presets)). First-run Setup offers both. **Minimal** keeps Fleet with the Night and Daylight themes. **Everything** turns on every feature extension and every theme extension, and may ask for Music and Desktop folder access.
4. **Connect.** Click **Connect**, then send a prompt in an agent. A creature appears in the notch.

## Requirements {#requirements}

- macOS 26.6 or later to build it, because Xcode 27.3 needs that. The built app runs on macOS 15 or later.
- Xcode 27.3 or later, and git. Xcode 26.3 cannot compile it. The build script reads the commit count from git, so a ZIP download does not build.
- At least one of Claude Code, Codex or Devin.
- Optional: Herdr or tmux, only for [Dispatch](/lazynotch/docs/extensions/dispatch.html).

A notch is not required. On a screen without one, lazyNotch draws a notch-shaped band, or a pill if you choose **Pill** under **On screens without a notch** in **Settings › Appearance**.

## Build and install {#build}

```sh title="Terminal"
git clone https://github.com/harshaanNihal/lazynotch.git
cd lazynotch
scripts/build-local.sh --install
```

With `--install`, the script quits the running app, replaces `/Applications/lazyNotch.app`, and launches the new app. Without it, the script only builds a Release app into `build/Build/Products/Release/lazynotch.app`.

<details class="more">
<summary>Details: logs, environment and build number</summary>

The log goes to `build.log`. If the build fails, the script prints up to 20 `error:` lines. With `--install`, the script waits until the running app exits before replacing it.

If the `CLAUDE_CONFIG_DIR` environment variable is set, the script passes it to the launched app. Otherwise the app finds your Claude folder itself. The build number is the git commit count.

</details>

## Signing and permissions {#signing}

The script signs with a self-signed certificate named **Notchfly Local Dev** when your login keychain has one. A stable identity lets macOS recognise each rebuild as the same app, so the Calendar, Reminders and Keychain permissions you granted survive a rebuild.

Without one of those certificates, the script signs ad hoc. macOS then asks again for Calendar, Reminders and Keychain access after each rebuild. The hardened runtime is off in both cases.

:::note[Note]
lazyNotch has no Dock icon. Click the notch to open the panel, or open lazyNotch again from Spotlight or Finder. You can also turn on **Show in the menu bar** in **Settings › General**.
:::

## First run {#first-run}

Setup opens by itself about two seconds after launch on a new install. It does not take keyboard focus. lazyNotch installs no hooks until you finish Setup. On an existing install, Setup is marked complete and does not show.

<figure>
<img src="/lazynotch/docs/img/setup.png" width="808" height="880" alt="The first-run Setup panel with a list of detected agents, extension switches and a Connect button.">
<figcaption>First-run Setup. The step list scrolls, and step 2 (Approve Codex hooks) sits below. <strong>Connect</strong> stays pinned at the bottom. Each agent row has a switch, and <strong>Show changes</strong> previews the edit. Sample data.</figcaption>
</figure>

1. Read **Connect your agents**. Setup lists Claude Code, Codex and Devin when it finds them. Claude Code gets one row per Claude config folder, titled **Claude Code · &lt;account name&gt;** for a non-default account.
2. Choose the agents to watch with each row's switch. On a first run the default Claude account, Codex and Devin start on. Click **Show changes** to preview the files and the JSON that lazyNotch will write. A Claude profile marked **Never touch** shows only its title and path and cannot be selected.
3. Under **Extensions**, switch on what you want in the panel: **Day**, **Music**, **Screens**, **Rewrite**, and **Dispatch** (shown only when Herdr or tmux is installed). All start off. Or use a [preset](#presets).
4. Click **Connect**. lazyNotch adds its hooks for the agents you chose, and only then. If Setup finds no supported agent, the button reads **Continue**, and you connect later in **Settings › Providers**. After Connect, a dim line reads “No keyboard shortcut is set. You can set one in Settings › General.” while no shortcut is set.
5. <span class="tag">Codex only</span> Step **Approve Codex hooks** appears. In Codex run `/hooks` and approve `lazynotch-codex-hook.sh` under **SessionStart**, **UserPromptSubmit** and **Stop**, then send a message in a new Codex chat. Codex ignores the hooks until you do. The buttons **Open in Terminal**, **Copy command** and **Check again** help.
6. Under **Check the connection**, click **Send a test**. The button reads **Testing…** while it waits for up to five seconds. A pass shows a line that starts with **Event received**, which means the provider's hook reached lazyNotch, and leaves no card in Fleet. The test runs one hook, the first connected one that is not Codex. Codex cannot be tested from here, and its creature wakes on its first real event.
7. Click **Done**. While the test has not passed, the button reads **Skip test**. Start an agent session and send a prompt. A creature for that session appears in the notch.

The second button is **Skip for now** on a first run. It turns every hook off, marks Setup complete, and Setup does not return by itself. To run it again, open **Settings › Providers** and click **Run setup again**. On a re-run each agent starts from what is connected now, and the second button reads **Close**.

## Minimal and Everything presets {#presets}

Setup and the top of **Settings › Extensions** both show two actions. Pick one, then adjust single switches.

<dl class="glance">
<div><dt>Minimal</dt><dd>Turns every extension off. You keep Fleet with the Night and Daylight themes.</dd></div>
<div><dt>Everything</dt><dd>Turns on every feature extension and every theme extension. <strong>Dispatch</strong> turns on only when Herdr or tmux is installed.</dd></div>
</dl>

A preset only flips extension switches. It never changes an opt-in such as **Show lyrics** or **Claude live quota**. The hint under the buttons says that **Everything** may ask for Music and Desktop folder access, because turning on **Music** and **Screens** can lead macOS to ask. See [What lazyNotch reads and sends](/lazynotch/docs/privacy.html).

## Add features later {#extend}

Open **Settings › Extensions**. Each feature has one switch, and a **&lt;Name&gt; settings** link appears under it while it is on. Theme extensions are under the **Themes** heading. Switching an extension off stops everything it runs. See [Extensions overview](/lazynotch/docs/extensions/index.html).

## Update {#update}

There is no update feed. Pull the repository, then run `scripts/build-local.sh --install` again. The Settings footer shows the installed version.

A new install starts with Fleet, Night and Daylight only. An install from before version 0.26 keeps every feature it had on and gets every theme switched on. A theme or extension added in a later version starts off, and you switch it on in **Settings › Extensions**.

## Uninstall {#uninstall}

1. Open **Settings › What lazyNotch touches** and scroll to the bottom.
2. Click **Uninstall lazyNotch…**. A card lists what goes: lazyNotch's hooks in your Claude, Codex and Devin configs (never your profiles or Claude Code logins), lazyNotch's own Keychain entries, its Application Support folders, `~/Library/Caches/CostUsage/`, and the app preferences (older folders are covered under [Older names and edge cases](#legacy)).
3. Click **Uninstall everything**, or **Cancel**. The result screen reads **lazyNotch data removed**, or **Uninstall finished with errors** with the errors listed.
4. Click **Quit**, then drag lazyNotch to the Trash. Uninstall does not delete the app itself.

If you turned on **Agent tools**, run the remove command from the Agent tools settings in a terminal as well, because uninstall does not remove it. To remove only the hooks, use **Remove all hooks** on the same screen. Agents then stop reporting until you add the hooks again.

<details class="more" id="legacy">
<summary>Older names and edge cases</summary>

- The signing script also accepts the older certificate name **NotchDeck Local Dev**.
- Uninstall also removes `~/.lazynotch/` and `~/.notchdeck/` if present.

</details>
