---
title: "5-minute start"
description: "Do it once, from nothing to answering your agent from the notch."
---

## You need {#need}

- macOS 15 or later on a Mac with Apple silicon
- Apple's Command Line Tools: a free download from Apple, much smaller than Xcode. lazyNotch uses the `python3` in them. The install command tells you if they are missing.
- Claude Code, Codex or Devin, or [another agent](/lazynotch/docs/guides/opencode-gemini-copilot.html). You can answer Claude Code, OpenCode and Copilot CLI from the notch. The others only show what they are doing.

A notch is not required: [No notch, or several screens](/lazynotch/docs/guides/no-notch-or-several-screens.html).

## Install {#install}

Open Terminal and run this command. You see **Downloading lazyNotch** with a version number, then **Installed lazyNotch**. The app opens by itself.

```sh title="Terminal"
curl -fsSL https://harshaannihal.github.io/lazynotch/install.sh | bash
```

If it says the Command Line Tools are missing, run `xcode-select --install`, wait for it to finish, and run the command again.

Apple has not checked this app. [What that means](/lazynotch/docs/install.html#limit), and how to [read the script first](/lazynotch/docs/install.html#read-script).

lazyNotch has no Dock icon. To open its window, click the notch, or the small black bar at the top centre of a screen without one. To remove it one day, use [its own uninstaller](/lazynotch/docs/update-uninstall.html#remove-all) before you move it to the Trash, so that nothing stays in your agents' settings.

## Connect {#connect}

1. About two seconds after lazyNotch opens, its panel, the window below the notch, shows **Watch your agents from the notch**. Each agent it found has a switch. Is your agent missing? Click **Continue**, and see [Agents and hooks](/lazynotch/docs/troubleshooting.html#connection).
2. Click **Connect**. lazyNotch adds a hook to each agent's config: a small script that tells the app what the agent is doing. [Which files it changes](/lazynotch/docs/concepts/hooks.html#added).
3. You see a creature for each connected agent, asleep until its first event. lazyNotch tests the connection by itself. A line that starts with **Event received** means it works. If it does not come, see [Agents and hooks](/lazynotch/docs/troubleshooting.html#connection).
4. Click **Done** to close Setup, or **Check my setup** to see each part.

<details class="more">
<summary>Codex needs one more step</summary>

Do this before you click **Done**. The automatic test does not cover Codex.

1. Under **Approve Codex hooks**, click **Open in Terminal**.
2. In the Codex command-line tool, run `/hooks`. Approve the lazyNotch hook under **SessionStart**, **UserPromptSubmit** and **Stop**.
3. Click **Check again**, then send a message in a new Codex chat. Chats that were already open may need to be reopened.

</details>

## See it work {#check}

1. Start your first session. In a terminal, go to a test project and start Claude Code. If you use Codex or Devin, start that instead.

   ```sh title="Terminal"
   cd ~/my-project
   claude
   ```

2. A creature, a small glowing character, appears in the left side of the notch. It stands for this session. It comes with your first prompt at the latest.
3. Type a prompt that needs a command, such as `Run the tests`. The creature becomes lively: the agent is **working**.
4. Click the notch. The panel opens on **Fleet**, its first tab, with your session in the list. Click the notch again to close it.

Nothing there? Open **Settings › Providers** and click [Check my setup](/lazynotch/docs/troubleshooting.html#check-my-setup).

<span id="what-happened" data-at="wire">What ran just now:</span> [How it works](/lazynotch/docs/concepts/how-it-works.html).

## Answer it {#answer}

This part uses Claude Code. [OpenCode and Copilot CLI](/lazynotch/docs/guides/opencode-gemini-copilot.html) can be answered here too. You answer Codex and Devin where they run.

1. Claude Code asks before some commands. Which ones depends on its permission mode and your rules.
2. The creature turns amber. The agent **needs you**.
3. Click the notch. A card shows the command, with **Yes** and **No**.
4. Read the command, then click **Yes**, or press <span class="keys"><kbd>Cmd</kbd>+<kbd>Return</kbd></span>. The card goes, and the agent carries on. If you click **No**, the agent is told that you refused.
5. If the card says **Danger**, one click is not enough. Hold **Yes** until it fills. lazyNotch does this for risky commands, such as one that runs `sudo`.

Your terminal still works as before. You can always answer there.

## You answered an agent from the notch {#next}

Next: [How it works](/lazynotch/docs/concepts/how-it-works.html).

When you want more: [Make it quiet](/lazynotch/docs/guides/quiet-setup.html) or [Extensions overview](/lazynotch/docs/extensions/index.html).
