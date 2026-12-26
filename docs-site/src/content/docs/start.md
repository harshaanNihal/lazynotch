---
title: "5-minute start"
description: "Install lazyNotch with one command, connect an agent, and see it in the notch."
---

In about five minutes lazyNotch shows your first agent session. It lives in the notch, the black cut-out at the top of the screen. Each session gets a creature, a small glowing character. Click the notch to open the panel, the window below it. There is no Dock icon.

## What you need {#need}

- macOS 15 or later, on a Mac with Apple silicon. Intel Macs are not supported.
- Apple's Command Line Tools. The hooks use their `python3`.
- Claude Code, Codex or Devin.

A notch is not required. See [No notch, or several screens](/lazynotch/docs/guides/no-notch-or-several-screens.html).

## Install {#install}

The command downloads the app, checks its checksum and signature, and puts it in `/Applications`. Apple has not checked this app, so you can [read the script first](/lazynotch/docs/install.html#read-script).

1. Open Terminal and run this command. You see **Downloading lazyNotch** with a version number, then **Installed lazyNotch**.

   ```sh title="Terminal"
   curl -fsSL https://harshaannihal.github.io/lazynotch/install.sh | bash
   ```

2. If it stops and says the Command Line Tools are missing, run `xcode-select --install`, wait for it to finish, and run step 1 again.

## Connect your agent {#connect}

1. lazyNotch opens, and about two seconds later the panel shows **Watch your agents from the notch**, with a switch for each agent it found.
2. Click **Connect**. It adds hooks, small scripts that report to the app, to your agents' config files: [which files](/lazynotch/docs/concepts/hooks.html#added). You see a creature for each connected agent, and lazyNotch tests the connection by itself. A line that starts with **Event received** means the test passed.
3. <span class="tag">Codex only</span> Under **Approve Codex hooks**, click **Open in Terminal**. In the Codex command-line tool, run `/hooks` and approve the lazyNotch hook under **SessionStart**, **UserPromptSubmit** and **Stop**. Click **Check again**, then send a message in a new Codex chat. Chats that were already open may need to be reopened. The automatic test does not cover Codex.
4. Click **Done**. Setup closes. To open Settings later, click the notch, then the gear.

## Check it worked {#check}

1. Start a new agent session in a terminal, for example in `~/my-project`.
2. Send a prompt, such as `List the files here`. A creature appears in the left side of the notch and moves while the agent works.
3. Click the notch. The panel opens on **Fleet**, its first tab, and lists your session with your prompt.

If nothing appears, open **Settings › Providers** and click **Check my setup**. See [Check my setup](/lazynotch/docs/troubleshooting.html#check-my-setup).

## What just happened {#what-happened}

Your agent ran a small script that lazyNotch added to its config, called a hook. The script told the app over a local connection on your Mac. [How it works](/lazynotch/docs/concepts/how-it-works.html) shows the whole path.

## Next steps {#next}

- [Your first session](/lazynotch/docs/first-session.html): answer a permission request from the notch.
- [Make it quiet](/lazynotch/docs/guides/quiet-setup.html): sounds and alerts.
- [Extensions overview](/lazynotch/docs/extensions/index.html): Day, Music and more, all off until you switch them on.
