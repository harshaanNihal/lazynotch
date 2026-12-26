---
title: "Several Claude accounts"
description: "Watch more than one Claude config folder, tell them apart, and keep lazyNotch away from the ones you choose."
---

You watch each Claude account that you choose, tell them apart at a glance, and keep lazyNotch out of the others.

## How accounts are found {#found}

Claude Code keeps each account in its own config folder. lazyNotch looks in your home folder for folders whose name starts with `.claude` and that hold Claude data, such as `~/.claude` and `~/.claude-work`. It lists each as an account in **Settings › Providers**.

## Switch them on {#switch-on}

1. Open **Settings › Providers**.
2. Switch on each Claude account you want to watch. lazyNotch adds hooks to that folder's `settings.json` only.
3. Start a new session with that account. For a second folder:

   ```sh title="Terminal"
   CLAUDE_CONFIG_DIR="$HOME/.claude-work" claude
   ```

In first-run Setup, only the default account starts on. Click **Customize** to see the others.

## Tell them apart {#tell-apart}

1. Click the arrow on a Claude row in **Settings › Providers**.
2. Set **Name** and **Colour**.

With two or more accounts on, each session row carries a badge in the account's colour.

## Never touch {#never-touch}

Use this for an account that lazyNotch must leave alone.

1. Open the account from its row in **Settings › Providers**.
2. Switch on **Never touch**.

lazyNotch then adds no hooks to that account and runs no Rewrite with it. [Dispatch](/lazynotch/docs/extensions/dispatch.html) does not offer it. If the account had lazyNotch's hooks, they are removed. **Remove all hooks** and **Uninstall lazyNotch…** skip it.

## If the default folder is not ~/.claude {#default-folder}

lazyNotch asks your login shell for `CLAUDE_CONFIG_DIR`. A value that you type before one command does not last. Set it in your shell's startup file.

1. Add this line to `~/.zshrc`, with your folder:

   ```sh title="~/.zshrc"
   export CLAUDE_CONFIG_DIR="$HOME/.claude-work"
   ```

2. Quit lazyNotch and open it again. The account for that folder is now the default one.
