---
title: "Install options"
description: "Every detail of the install and of Setup, for people who want to check or change it."
---

<span id="quick-start">New here?</span> The [5-minute start](/lazynotch/docs/start.html) walks you through it.

## What the command does {#command}

The [install command](/lazynotch/docs/start.html#install) works through these steps, and stops with a message if a check fails:

1. <span id="requirements">Checks</span> that your Mac has [what it needs](/lazynotch/docs/start.html#need), and that you can write to `/Applications`.
2. Looks at the copy in `/Applications`.
   - A current copy signed by lazyNotch: it says **is already up to date** and stops.
   - A newer copy: it stops, and nothing changes.
   - A copy not signed by the release certificate: it says **Replacing a copy of lazyNotch from another source** and goes on.
   - A second run at the same time stops with **another install is running**.
3. Downloads one zip from this project's GitHub releases.
4. Checks that the zip matches the SHA-256 (a file checksum) written in the script, and that the app carries lazyNotch's signature and the expected version.
5. Quits lazyNotch if it is running, puts the new app in `/Applications`, and opens it. If the swap fails, your old app comes back.

The script sends nothing about you.

## Read the script first {#read-script}

This saves the script, shows it to you, and then runs it.

```sh title="Terminal"
curl -fsSL https://harshaannihal.github.io/lazynotch/install.sh -o lazynotch-install.sh
less lazynotch-install.sh
bash lazynotch-install.sh
```

## What this does not protect you from {#limit}

lazyNotch has no paid Apple developer account, so the app is signed but not notarized: Apple has not checked it. A zip that you download in a browser is **blocked** by macOS, not only warned about. The script's download is not quarantined (marked by macOS as a browser download), so macOS opens it without that check.

The script and its checks come from this project's GitHub. Someone who controlled that account could replace both. If that is not enough for you, [build from source](#build). [SECURITY.md](https://github.com/harshaanNihal/lazynotch/blob/planner/SECURITY.md) has the details.

## Setup, choice by choice {#first-run}

Setup opens by itself about two seconds after launch on a new install. It does not take keyboard focus. On an existing install it is marked complete and does not show. No hook is installed until you click **Connect**.

| Choice | What it does |
| --- | --- |
| Agent switches | Each agent that lazyNotch found has a switch, with the files that **Connect** will change below its name. The default Claude account, Codex and Devin start on. [Cursor](/lazynotch/docs/guides/cursor.html) is listed if it is on this Mac, and starts off. |
| **Customize** <span class="tag">Optional</span> | Shows every Claude account, the [presets](#presets), and switches for **Day**, **Music**, **Screens**, **Shelf**, **Rewrite** and **Dispatch** (only with Herdr or tmux). They start off, and there are no theme switches. |
| **Show changes** | In **Customize**. Previews the edit to each file before anything is written. |
| **Never touch** | A Claude account marked this way cannot be selected in **Customize**. lazyNotch stays out of it. |
| **Connect** | Adds hooks for the agents you chose, and only then. If Setup finds no supported agent, the button reads **Continue**, and you connect later in **Settings › Providers**. |
| The test | **Check the connection** runs by itself, with one connected agent that is not Codex, because Codex cannot be tested from here. It waits for up to five seconds. If it fails, fix what the line says and click **Send again**. |
| **Not now** | Turns every hook off and marks Setup complete. Setup does not return by itself. |
| Run it again | Open **Settings › Providers** and click **Run setup again**. Each agent starts from what is connected now. Switch one off and click **Connect**, and its hooks are removed. The last button reads **Close**. |

## Minimal and Everything presets {#presets}

Two presets set every [extension](/lazynotch/docs/concepts/core-and-extensions.html) switch at once. Find them in **Settings › Extensions** and in **Customize** in Setup. Pick one, then adjust single switches.

| Preset | What it does |
| --- | --- |
| Minimal | Turns every extension off. You keep Fleet with the Night and Daylight themes. |
| Everything | Turns on every feature extension and every theme extension. **Dispatch** turns on only when Herdr or tmux is installed, and **Voice typing** only on macOS 26 or later. The hint says it also turns on 11 theme extensions, and that it may ask for Music and Desktop folder access: turning on **Music** and **Screens** can lead macOS to ask. See [What lazyNotch reads and sends](/lazynotch/docs/privacy.html). |

A preset only flips extension switches. It never changes a setting inside an extension, or an opt-in, such as **Show lyrics** or **Claude live quota**.

<span id="extend">To switch on one feature later:</span> [Extensions overview](/lazynotch/docs/extensions/index.html#turn-one-on-or-off).

A new install starts with Fleet, Night and Daylight only. An install from before version 0.26 keeps every feature it had on and gets every theme switched on. A theme or extension added in a later version starts off.

## Build from source {#build}

Building needs more than running: macOS 26.6 or later, and Xcode 27.3 or later. A clone also needs git. Xcode 26.3 cannot compile it. A ZIP download builds too, with build number 0. The built app runs on macOS 15 or later.

```sh title="Terminal"
git clone https://github.com/harshaanNihal/lazynotch.git
cd lazynotch
scripts/build-local.sh --install
```

With `--install`, the script quits the running app, waits until it exits, replaces `/Applications/lazyNotch.app`, and launches the new app. Without it, the script only builds a Release app into `build/Build/Products/Release/lazynotch.app`.

<details class="more">
<summary>Details: logs, environment and build number</summary>

The log goes to `build.log`. If the build fails, the script prints up to 20 `error:` lines.

If the `CLAUDE_CONFIG_DIR` environment variable is set, the script passes it to the app for that launch only. See [a custom Claude folder](/lazynotch/docs/troubleshooting.html#build). The build number is the git commit count.

</details>

## Signing and permissions {#signing}

This applies to a source build. The script signs with a self-signed certificate named **lazyNotch** when your login keychain has one. A stable identity lets macOS recognise each rebuild as the same app, so the Calendar, Reminders and Keychain permissions you granted survive a rebuild. The older certificate names **Notchfly Local Dev** and **NotchDeck Local Dev** work too.

Without one of those certificates, the script signs ad hoc, which means without a lasting identity. macOS then asks again for Calendar, Reminders and Keychain access after each rebuild. The hardened runtime, a macOS protection, is off in both cases.

## Update and uninstall {#update}

- **Update.** Run the install command again, or rebuild a source build: [Update](/lazynotch/docs/update-uninstall.html#update).
- <span id="uninstall"></span><span id="legacy"></span>**Uninstall.** The app removes what it added: [Remove everything](/lazynotch/docs/update-uninstall.html#remove-all).
