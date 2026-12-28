---
title: "Update and uninstall"
description: "Update lazyNotch with the command you installed it with, and remove every part of it."
---

You learn how to update lazyNotch, and how to remove it completely.

## Update {#update}

The same command installs and updates.

1. Run it in Terminal.

   ```sh title="Terminal"
   curl -fsSL https://harshaannihal.github.io/lazynotch/install.sh | bash
   ```

2. You see one of two results. **is already up to date** means nothing changed. **Installed lazyNotch**, with the new version number, means it was updated. If lazyNotch was running, the script quits it first and opens the new one.

If the update stops with an error, the script keeps your old app in place or puts it back.

## Be told about new versions {#notice}

lazyNotch makes no update check unless you switch it on.

1. Open **Settings › General**.
2. Switch on **Tell me about new versions**. It is off by default.
3. Once a day, lazyNotch asks GitHub for the latest release. When a newer one exists, you see **Version … is available.** under the switch.
4. Click **Copy update command**, then paste it in Terminal.

Nothing is downloaded or installed by this switch.

## If you build from source {#source}

1. In your clone, run `git pull`.
2. Run `scripts/build-local.sh --install`. The new app replaces the one in `/Applications` and opens.

See [Build from source](/lazynotch/docs/install.html#build). The install command replaces a source build with the released app, unless the source build is newer; then it stops and changes nothing.

## Remove only the hooks {#remove-hooks}

1. Open **Settings › What lazyNotch touches**.
2. Click **Remove all hooks** and confirm. lazyNotch removes its hooks from your Claude Code, Codex, Devin and Cursor config. If you connected Antigravity, it also restores its status line and deletes `settings.json.notchdeck-backup`. Your agents stop reporting. Your other settings stay.

## Remove everything {#remove-all}

1. In **Settings › General**, switch off **Launch at login** if it is on.
2. Open **Settings › What lazyNotch touches** and scroll to the bottom.
3. Click **Uninstall lazyNotch…**. A card lists what goes.
4. Click **Uninstall everything**, or **Cancel**. You see **lazyNotch data removed**, or **Uninstall finished with errors** with the list.
5. Click **Quit**, then move `/Applications/lazyNotch.app` to the Trash.

Step 4 removes:

- lazyNotch's hooks and hook scripts for Claude Code, Codex, Devin and Cursor
- the backup of `~/.cursor/hooks.json`, when `hooks.json` can be read
- the Antigravity link, if you connected it: the status line change that lets lazyNotch read Antigravity usage
- `~/Library/Application Support/lazyNotch/` and `~/Library/Application Support/NotchDeck/`
- `~/Library/Caches/CostUsage/` and `~/Library/Caches/Notchfly/`
- `~/.lazynotch/` and `~/.notchdeck/`, if they exist
- lazyNotch's own Keychain entries and its preferences. It never removes your profiles, Claude Code logins or other agents' logins.

Uninstall also turns both live quota switches off.

## What stays, and how to remove it {#left}

| What stays | Where | What to do |
| --- | --- | --- |
| A copy of each config file, made the first time lazyNotch wrote over an existing one. If lazyNotch created the file, the copy is made when the hooks are removed and still lists them | Beside the file, ending in `.lazynotch-bak`, such as `~/.claude/settings.json.lazynotch-bak` | Read it before you restore it. Keep it, or delete it. Check `~/.claude`, other Claude folders, `~/.codex` and `~/.config/devin`. The Cursor copy is different: **Uninstall** deletes it, and **Remove all hooks** keeps it. |
| `hooks = true` for Codex | `~/.codex/config.toml` | It stays, unless lazyNotch added it and no other hooks are left in `hooks.json`. Remove the line if you do not use Codex hooks. |
| The MCP server (Model Context Protocol, how Claude Code calls outside tools), if you added it for Agent tools | Your Claude Code config | Run the **Remove** command from **Settings › Extensions › Agent tools settings** before you uninstall. |
| A working folder, if you used Rewrite | `lazynotch-ask`, in the macOS temporary folder | Nothing. It is a temporary folder. |
| The speech model, if you used Voice typing | Managed by macOS | Nothing. |
| Files you kept on the Shelf | Where you left them | They are yours. Only the list is removed. |
| Reminders you added | The Reminders app | They are yours. Delete them there if you want. |
