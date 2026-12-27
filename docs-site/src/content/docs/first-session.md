---
title: "Your first session"
description: "Follow one Claude Code session from the first prompt to done, and answer a permission request from the notch."
---

You follow one real session and learn what the notch tells you at each point. You need lazyNotch connected to Claude Code: [5-minute start](/lazynotch/docs/start.html). Codex and Devin show activity too, but only Claude Code requests can be answered from the notch.

## 1. A creature appears {#appear}

1. In a terminal, go to a test project and start Claude Code. A creature, a small glowing character, appears in the left side of the notch. It stands for this session. It appears with your first prompt at the latest.

   ```sh title="Terminal"
   cd ~/my-project
   claude
   ```

2. Click the notch. The panel opens on **Fleet** and you see your session. Click the notch again to close it.

## 2. The agent works {#working}

1. Type a prompt that needs a command, for example `Run the tests`. The creature becomes lively. This is **working**.
2. Click the notch. The feed shows your message, the agent's replies, and one line for each tool call.

## 3. The agent needs you {#needs-you}

Claude Code asks before some tool calls. Which ones depends on its permission mode and your rules.

1. When it asks, the creature shows that it **needs you**. By default you hear no sound while your terminal is in front.
2. Click the notch. You see a card with the command and two choices, **Yes** and **No**.
3. Read the command. Then click **Yes**, or press <span class="keys"><kbd>Cmd</kbd>+<kbd>Return</kbd></span>. The card goes, and the agent continues.
4. If you choose **No**, the agent is told that you refused.

<figure>
<img loading="lazy" src="/lazynotch/docs/img/permission.png" width="808" height="880" alt="The Fleet tab with a permission request card showing the command and the Yes and No choices.">
<figcaption>A permission request. Sample data.</figcaption>
</figure>

A request marked **Danger** needs more than one quick click: hold **Yes** until it fills. lazyNotch marks a request this way when it is risky, for example when it deletes files recursively or runs `sudo`. See [How to answer](/lazynotch/docs/fleet.html#answering).

The notch can answer for 285 seconds. After that, answer in the terminal.

## 4. Done {#done}

1. When the turn ends, the notch widens for a few seconds with the project name and **done**. A turn that fails shows **failed**.
2. If the terminal was not in front, a small tick stays under the creature until you look.
3. The creature then rests. After 5 quiet minutes it falls asleep. It wakes on the next event.

## What you learned {#learned}

- One creature is one session.
- **Needs you** is the only state that waits for your answer.
- Your terminal still works as before. You can always answer there.

Next: [Agents and sessions](/lazynotch/docs/concepts/agents-and-sessions.html) explains the states, and [The notch](/lazynotch/docs/notch.html) lists everything the closed notch can show.
