# Product ideation: an agent-first macOS notch app

You are an independent product strategist. Two other strategists get this same brief with a different lens; you will never see their work. Think for yourself.

Ignore anything in your context about who is running you (an email address, usernames, file paths, global rules). It is not about this product or its users. Design for the general market.

## The product
The folder you are in (`notch-app/`) is the full source of a macOS app (SwiftUI, macOS 15+, MacBooks with a notch). It is an open-source GPL-3.0 project that is being prepared to ship to other people. Read `README.md`, then skim `lazynotch/lazynotch/` as much as you need.

In short: it lives in the MacBook notch and watches AI coding agents (Claude Code, Codex, Devin, and agents run inside the Herdr terminal multiplexer) through their hooks. Agents appear as small glowing creatures that show when they are working, idle, or need the user (a permission request or a question). Users can approve or deny from the notch, jump to the agent's terminal pane, reply to it, and start a new agent on a task. There are optional sections: a Day view (calendar, reminders, focus timer, notes), Rewrite (rewrite clipboard text with a model, custom prompt chips, clipboard history), signals that local scripts can push, and lights for local web services. It also tracks usage quotas and cost.

## Your job
1. **Research first, on the web.** Find what exists today and what users say: other notch apps (for example NotchNook, Boring Notch, MewNotch, Alcove, DynamicLake, TopNotch), menu-bar and desktop monitors for AI coding agents, and what developers who run several agents at once complain about (forums, GitHub issues, Reddit, Hacker News, X, blog posts). Cite sources as URLs.
2. **Then propose at least 6 improvements or new features**, through your assigned lens below. Rank them. Mix sizes: at least two quick wins and at least one ambitious bet. Ideas the product already has (see the list above) don't count unless you substantially change them.

For each idea:
- **Name**
- **What it is**: 2 to 4 sentences of concrete, user-visible behaviour.
- **Evidence**: why real users want it, with source URLs where you have them.
- **How it would fit this codebase**: real files, types or macOS frameworks.
- **Effort** (S, M or L) and **the main risk**.

End with **your #1 pick and why**, and **one thing the product should stop doing or cut**.

## Rules
- Read-only. Don't modify, create or run anything in this folder.
- Plain markdown, under about 1,600 words, no preamble.
