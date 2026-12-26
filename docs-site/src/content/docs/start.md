---
title: "5-minute start"
description: "Install lazyNotch with one command, connect an agent, and see it in the notch."
---

In about five minutes you have lazyNotch in your notch, showing your first agent session. This is the shortest path. Each step links to the longer page.

## What you need {#need}

- macOS 15 or later, on a Mac with Apple silicon. Intel Macs are not supported.
- Apple's Command Line Tools. The hooks use their `python3`.
- Claude Code, Codex or Devin.

A notch is not required. See [No notch, or several screens](/lazynotch/docs/guides/no-notch-or-several-screens.html).

## Install {#install}

1. Open Terminal and run this command. You see **Downloading lazyNotch** with a version number, then **Installed lazyNotch**.

   ```sh title="Terminal"
   curl -fsSL https://harshaannihal.github.io/lazynotch/install.sh | bash
   ```

2. If it stops and says the Command Line Tools are missing, run `xcode-select --install`, wait for it to finish, and run step 1 again.

Apple has not checked this app. [Install and first run](/lazynotch/docs/install.html#command) says what the command checks and how to read the script first.

## Connect your agent {#connect}

1. lazyNotch opens, and about two seconds later the panel shows **Watch your agents from the notch**, with a switch for each agent it found.
2. Click **Connect**. You see a creature for each connected agent, and lazyNotch tests the connection by itself. A line that starts with **Event received** means the test passed.
3. <span class="tag">Codex only</span> In Codex, run `/hooks` and approve the lazyNotch hook. The panel shows the steps under **Approve Codex hooks**. [Codex guide](/lazynotch/docs/guides/codex.html).
4. Click **Done**. The panel shows Fleet.

## Check it worked {#check}

1. Start a new agent session in a terminal, for example in `~/my-project`.
2. Send a prompt, such as `List the files here`. A creature appears in the left side of the notch and moves while the agent works.
3. Click the notch. The panel lists your session with your prompt.

If nothing appears, open **Settings › Providers** and click **Check my setup**. See [Check my setup](/lazynotch/docs/troubleshooting.html#check-my-setup).

## What just happened {#what-happened}

Your agent ran a small script that lazyNotch added to its config, called a hook. The script told the app over a local connection on your Mac. [How it works](/lazynotch/docs/concepts/how-it-works.html) shows the whole path.

## Next steps {#next}

- [Your first session](/lazynotch/docs/first-session.html): answer a permission request from the notch.
- [Make it quiet](/lazynotch/docs/guides/quiet-setup.html): sounds and alerts.
- [Extensions overview](/lazynotch/docs/extensions/index.html): Day, Music and more, all off until you switch them on.
