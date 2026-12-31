---
title: "OpenCode, Gemini CLI and Copilot CLI"
description: "See these three agents in the notch, and answer the ones that allow it. Off until you connect them."
---

Connect any of the three and its sessions show in the notch. What you can answer from there depends on what each tool allows.

| Agent | Commands and file changes | Questions |
| --- | --- | --- |
| OpenCode | Allow once, allow for the session, or deny | Answer in the notch |
| Copilot CLI | Allow or deny | Shown. Answer in the terminal |
| Gemini CLI | Shown. Answer in the terminal | Shown. Answer in the terminal |

Tried with OpenCode 1.19.6, Copilot CLI 1.0.129 and Gemini CLI 0.74.1. If another version behaves differently, [report it](https://github.com/harshaanNihal/lazynotch/issues/new/choose).

## Connect {#connect}

All three are off until you switch them on.

1. Open **Settings › Providers** and switch on the agent’s row. The badge reads **Installed**. A row appears only when that agent is on this Mac.
2. Start a new session of that agent and send a prompt. A [creature](/lazynotch/docs/glossary.html), the small character for that session, appears in the notch.

Sessions that were already open keep running without lazyNotch until you restart them. First-run Setup lists the three as well, switched off.

Gemini CLI and Copilot CLI use a hook script that needs Apple’s Command Line Tools, for <code>python3</code>. OpenCode does not.

## OpenCode {#opencode}

- The creature turns amber when OpenCode asks for permission or asks a question. Answer in the notch or in OpenCode, whichever you reach first. The other one closes.
- **Yes, and don’t ask again** is OpenCode’s own “always”. It lasts for the current OpenCode session.
- When several requests come at once, you see them one after another.
- Requests from a helper show on the session that started it.
- <code>opencode run</code> is not asked from the notch.

## Copilot CLI {#copilot}

- While a request is in the notch, Copilot CLI shows no prompt of its own. Its terminal says **Answer in lazyNotch, or wait to answer here**.
- When it asks about several things at once, you see them one after another.
- To answer in the terminal instead, click **Open terminal** on the card, or wait two minutes. Copilot CLI then asks there.
- If lazyNotch is not running, Copilot CLI asks in its terminal as usual.
- lazyNotch cannot see the permissions you saved inside Copilot CLI, or an “allow all” you chose during a session. It may ask you about something Copilot CLI would have allowed.
- A session started with <code>-p</code> or with one of the allow-all options is never held.

## Gemini CLI {#gemini}

Gemini CLI’s hooks can block a tool, but they cannot allow one. So the notch turns amber and shows the command, and you answer in the terminal. **Answer in Gemini CLI** on the card takes you there.

Antigravity also keeps files in <code>~/.gemini</code>. It has [its own row](/lazynotch/docs/concepts/agents-and-sessions.html#antigravity).

## Limits {#limits}

- Cost, quota and context size are not shown for these agents, and the usage ring has no choice for them.
- Voice and the phone cannot send them a new message. The [reply field](/lazynotch/docs/fleet.html) works where it does for other agents: in Herdr, tmux and WezTerm.
- The agent’s last reply shows for OpenCode and Gemini CLI, not for Copilot CLI.

## What it writes {#writes}

| Agent | File | What it is |
| --- | --- | --- |
| OpenCode | <code>~/.config/opencode/plugins/lazynotch.js</code> | A plugin of our own. Your <code>opencode.json</code> is not touched. |
| Copilot CLI | <code>~/.copilot/hooks/lazynotch.json</code> and <code>lazynotch-agent-hook.sh</code> beside it | The hooks and their script. Your other hooks are not touched. |
| Gemini CLI | <code>~/.gemini/settings.json</code> | lazyNotch adds its entries. Your settings and hooks stay, but the file is written again, so key order and spacing change. |
| Gemini CLI | <code>~/.gemini/hooks/lazynotch-agent-hook.sh</code> | The hook script. |
| Gemini CLI | <code>~/.gemini/settings.json.lazynotch-bak</code> | A copy of your settings, made before lazyNotch first writes over them. |

If lazyNotch cannot safely read <code>settings.json</code>, for example because it has comments, it leaves the file as it is and the switch stays off.

## Privacy {#privacy}

Events go to a local socket on your Mac, and answers come back the same way. For Gemini CLI and Copilot CLI, lazyNotch also watches the session file on this Mac, only to notice when you cancel.

## Disconnect {#disconnect}

Switch off the agent’s row in **Settings › Providers**. lazyNotch removes what it added. The backup of Gemini CLI’s settings stays until you choose **Uninstall lazyNotch…**.
