---
title: "How it works"
description: "The path an event takes from your agent to the notch, and what stays on your Mac."
---

You learn how lazyNotch knows what your agents do, so you can trust what you see and fix it when you see nothing.

## The path of an event {#path}

1. Your agent runs a **hook** on each event, such as a new prompt or a tool call. A hook is a script that the agent starts itself. lazyNotch adds it to the agent's config when you click **Connect**.
2. The script runs on `/usr/bin/python3` and sends one JSON message to a **local socket**, `~/Library/Application Support/lazyNotch/lazynotch.sock`. A socket is a file that two programs on the same Mac use to talk.
3. The app turns the message into one common shape, whatever agent sent it, and updates that session.
4. The notch and the panel draw the session.

<figure class="not-content">
<svg role="img" viewBox="0 0 320 396" width="320" style="max-width:100%;height:auto;display:block;margin:0 auto" font-family="inherit">
<title>How an event reaches the notch</title>
<rect x="10" y="4" width="300" height="50" rx="6" fill="var(--sl-color-gray-6)" stroke="var(--sl-color-gray-3)"/>
<text x="160.0" y="25" font-size="14" text-anchor="middle" fill="currentColor" font-weight="600">Your agent</text>
<text x="160.0" y="44" font-size="13" text-anchor="middle" fill="currentColor">Claude Code, Codex, Devin, Cursor</text>
<line x1="40" y1="56" x2="40" y2="80" stroke="currentColor" stroke-width="1.5"/>
<path d="M36 79L40 86L44 79Z" fill="currentColor"/>
<text x="52" y="75.0" font-size="13" text-anchor="start" fill="currentColor">runs a hook on an event</text>
<rect x="10" y="88" width="300" height="50" rx="6" fill="var(--sl-color-gray-6)" stroke="var(--sl-color-gray-3)"/>
<text x="160.0" y="109" font-size="14" text-anchor="middle" fill="currentColor" font-weight="600">Hook script</text>
<text x="160.0" y="128" font-size="13" text-anchor="middle" fill="currentColor">runs on /usr/bin/python3</text>
<line x1="40" y1="140" x2="40" y2="164" stroke="currentColor" stroke-width="1.5"/>
<path d="M36 163L40 170L44 163Z" fill="currentColor"/>
<text x="52" y="159.0" font-size="13" text-anchor="start" fill="currentColor">sends one JSON message</text>
<rect x="10" y="172" width="300" height="50" rx="6" fill="var(--sl-color-gray-6)" stroke="var(--sl-color-gray-3)"/>
<text x="160.0" y="193" font-size="14" text-anchor="middle" fill="currentColor" font-weight="600">Local socket</text>
<text x="160.0" y="212" font-size="13" text-anchor="middle" fill="currentColor">a file only your user can use</text>
<line x1="40" y1="224" x2="40" y2="248" stroke="currentColor" stroke-width="1.5"/>
<path d="M36 247L40 254L44 247Z" fill="currentColor"/>
<text x="52" y="243.0" font-size="13" text-anchor="start" fill="currentColor">read by the app</text>
<rect x="10" y="256" width="300" height="50" rx="6" fill="var(--sl-color-gray-6)" stroke="var(--sl-color-gray-3)"/>
<text x="160.0" y="277" font-size="14" text-anchor="middle" fill="currentColor" font-weight="600">lazyNotch</text>
<text x="160.0" y="296" font-size="13" text-anchor="middle" fill="currentColor">updates the session</text>
<line x1="40" y1="308" x2="40" y2="332" stroke="currentColor" stroke-width="1.5"/>
<path d="M36 331L40 338L44 331Z" fill="currentColor"/>
<text x="52" y="327.0" font-size="13" text-anchor="start" fill="currentColor">draws it</text>
<rect x="10" y="340" width="300" height="50" rx="6" fill="var(--sl-color-gray-6)" stroke="var(--sl-color-gray-3)"/>
<text x="160.0" y="361" font-size="14" text-anchor="middle" fill="currentColor" font-weight="600">Notch and panel</text>
<text x="160.0" y="380" font-size="13" text-anchor="middle" fill="currentColor">creature, state, cards</text>
</svg>
<figcaption>An event stays on your Mac from start to end.</figcaption>
</figure>

Events do not go over the network. Some features do use the network, and most are off until you switch them on: [What goes over the network](/lazynotch/docs/privacy.html#network).

## The parts {#parts}

The same path as a drawing of the app, in eight parts. Click a part to see what it does and which pages cover it.

<div data-drawing></div>

## Other sources {#other-sources}

Hooks are the main source, not the only one.

| Source | What it adds |
| --- | --- |
| Transcripts and local databases of connected agents | Prompts, replies, helpers and context size |
| The list of running processes | Agents without hooks, shown as present |
| `herdr agent list`, when Herdr is installed | Agents in Herdr panes |

All of these are on your Mac. [What lazyNotch reads](/lazynotch/docs/privacy.html#reads) has the full list.

## Answers go back the same way {#answers}

For a Claude Code permission request, the hook script does not exit at once. It waits on the socket while the notch shows a card. Your **Yes** or **No** travels back through the script to Claude Code. [Hooks](/lazynotch/docs/concepts/hooks.html#permission) shows the timing.

## When the app is closed {#closed}

The script looks for the socket first. With no socket, it exits without output, and your agent carries on as if lazyNotch were not there.

Next: [Agents and sessions](/lazynotch/docs/concepts/agents-and-sessions.html).
