---
title: "Cursor"
description: "See what Cursor’s agent is doing in the notch. Off until you connect it."
---

You see the sessions of the agents in the Cursor app in the notch. lazyNotch only watches. You answer Cursor in Cursor.

Cursor support has not yet been tried with a real Cursor chat, or with every Cursor version. If nothing appears, or something looks wrong, [report it](https://github.com/harshaanNihal/lazynotch/issues/new/choose).

## Connect {#connect}

Cursor is off until you switch it on.

1. Open **Settings › Providers** and switch on the **Cursor** row. The badge reads **Installed**.
2. Send a prompt to Cursor’s agent. A [creature](/lazynotch/docs/glossary.html), the small character for that session, appears in the notch.

A **Not found** badge means there is no <code>~/.cursor</code> folder on this Mac. When the folder exists, first-run Setup lists Cursor too, switched off.

The [hook](/lazynotch/docs/glossary.html), the script that reports to lazyNotch, needs Apple’s Command Line Tools, for <code>python3</code>.

## What you see {#shows}

- Your prompt, and the creature working.
- Tool calls, each only after it has finished. Cursor’s <code>Shell</code> shows as <code>Bash</code>.
- The end of a turn, marked **failed** when Cursor reports an error. A turn you stop yourself looks like an ordinary finish.

The agent’s replies, helpers, context size, cost and quota are not shown. The usage ring has no Cursor choice.

The <code>cursor-agent</code> command-line tool is different. These hooks come from the Cursor app, so <code>cursor-agent</code> shows as an [agent without hooks](/lazynotch/docs/concepts/agents-and-sessions.html#agents).

## Limits {#limits}

- **It cannot show Cursor waiting for approval.** No amber creature tells you that Cursor wants a yes. Check Cursor.
- **It never blocks or approves anything.** The hook only reports.
- You cannot jump to Cursor, reply to it, give it a file or speak to it from the notch.

## What it writes {#writes}

| File | What it is |
| --- | --- |
| <code>~/.cursor/hooks.json</code> | lazyNotch adds its entries. Your own hooks stay, but the file is written again, so key order and spacing change. |
| <code>~/.cursor/hooks/lazynotch-cursor-hook.sh</code> | The hook script. |
| <code>~/.cursor/hooks.json.lazynotch-bak</code> | A copy of your own <code>hooks.json</code>, made before lazyNotch first writes over it. There is none if you had no file. |

If lazyNotch cannot safely read <code>hooks.json</code>, it leaves the file as it is. See [Hooks](/lazynotch/docs/concepts/hooks.html#added).

## Privacy {#privacy}

Events go to a local socket on your Mac. Cursor sends your email address with each event. The script does not pass it on. It passes only the fields listed in [What an event contains](/lazynotch/docs/concepts/hooks.html#event).

## Disconnect {#disconnect}

Open **Settings › Providers** and switch off the **Cursor** row. lazyNotch removes its entries and its script. If you had no <code>hooks.json</code> before, and nothing else has been added to it since, the file is removed too. A backup copy stays.

**Remove all hooks** does the same for every agent. **Uninstall lazyNotch…** also deletes the backup copy, if <code>hooks.json</code> is there and can be read.
