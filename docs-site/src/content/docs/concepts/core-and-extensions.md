---
title: "Core and extensions"
description: "Why lazyNotch starts small, what is always on, and what an extension is."
---

You learn what you get on a new install, and why everything else waits for your switch.

## The core {#core}

The core is always on:

- **Fleet**, the notch and the panel
- hooks, permission cards and questions
- six themes, the theme store, and the mascots

This is enough to see every session and answer Claude Code from the notch.

## Extensions {#extensions}

An extension is one feature with one switch in **Settings › Extensions**. There are eighteen, such as **Day**, **Music** and **Spend**. All are off on a new install.

<figure class="not-content">
<svg role="img" viewBox="0 0 320 300" width="320" style="max-width:100%;height:auto;display:block;margin:0 auto" font-family="inherit">
<title>Core and extensions</title>
<rect x="10" y="4" width="300" height="86" rx="6" fill="var(--sl-color-gray-6)" stroke="var(--sl-color-gray-3)"/>
<text x="160.0" y="25" font-size="14" text-anchor="middle" fill="currentColor" font-weight="600">Core: always on</text>
<text x="160.0" y="44" font-size="13" text-anchor="middle" fill="currentColor">Fleet and the notch</text>
<text x="160.0" y="62" font-size="13" text-anchor="middle" fill="currentColor">hooks and approvals</text>
<text x="160.0" y="80" font-size="13" text-anchor="middle" fill="currentColor">themes and mascots</text>
<line x1="160" y1="92" x2="160" y2="116" stroke="currentColor" stroke-width="1.5"/>
<path d="M156 115L160 122L164 115Z" fill="currentColor"/>
<rect x="10" y="124" width="300" height="50" rx="6" fill="var(--sl-color-gray-6)" stroke="var(--sl-color-gray-3)"/>
<text x="160.0" y="145" font-size="14" text-anchor="middle" fill="currentColor" font-weight="600">Extension host</text>
<text x="160.0" y="164" font-size="13" text-anchor="middle" fill="currentColor">one switch per extension</text>
<line x1="160" y1="176" x2="160" y2="200" stroke="currentColor" stroke-width="1.5"/>
<path d="M156 199L160 206L164 199Z" fill="currentColor"/>
<rect x="10" y="208" width="300" height="86" rx="6" fill="var(--sl-color-gray-6)" stroke="var(--sl-color-gray-3)" stroke-dasharray="4 3"/>
<text x="160.0" y="229" font-size="14" text-anchor="middle" fill="currentColor" font-weight="600">18 extensions</text>
<text x="160.0" y="248" font-size="13" text-anchor="middle" fill="currentColor">Day, Music, Screens, Shelf, Rewrite,</text>
<text x="160.0" y="266" font-size="13" text-anchor="middle" fill="currentColor">Dispatch, Spend, Local services, Phone,</text>
<text x="160.0" y="284" font-size="13" text-anchor="middle" fill="currentColor">Agent tools, Edge glow, Voice, six tools</text>
</svg>
<figcaption>Solid boxes are always on. Dashed boxes are off on a new install.</figcaption>
</figure>

## Why it works this way {#why}

An extension that is off costs nothing. It starts no timers, watchers or helper processes, holds nothing in memory, makes no requests and asks macOS for no permission. So a feature you do not use cannot slow you down or read anything.

Extensions are built into the app. You do not download them. Outside code runs only when you add a [plugin](/lazynotch/docs/extensions/index.html#plugins), in a locked process of its own.

## Where to go next {#next}

- [Extensions overview](/lazynotch/docs/extensions/index.html): every extension, presets and what stops when one is off.
- [Themes](/lazynotch/docs/themes.html): the looks.
- [How lazyNotch is put together](/lazynotch/docs/develop/index.html): the code behind this.
