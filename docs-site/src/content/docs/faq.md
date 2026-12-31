---
title: "Questions and answers"
description: "Short answers to common questions about cost, privacy, macOS warnings and supported agents."
---

Short answers to common questions, each with a link to the full one.

## Is it free? {#free}

Yes. lazyNotch is open source under GPL-3.0. It has no account, and the app has no analytics. This website counts visits without cookies.

## Does my code or my prompts leave my Mac? {#privacy}

Agent events go to a local socket and are not sent over the network. A few features do send data, such as **Rewrite**, which sends the text you rewrite to Anthropic. Each one is listed on [What lazyNotch reads and sends](/lazynotch/docs/privacy.html).

## Why does macOS block a download from my browser? {#blocked}

Because Apple has not checked the app. Use the [install command](/lazynotch/docs/start.html#install), or [build from source](/lazynotch/docs/install.html#build). The details are under [What this does not protect you from](/lazynotch/docs/install.html#limit).

## Does it work on an Intel Mac? {#intel}

No. It needs Apple silicon and macOS 15 or later.

## Do I need a notch? {#notch}

No. See [No notch, or several screens](/lazynotch/docs/guides/no-notch-or-several-screens.html).

## Which agents work? {#agents}

Claude Code, Codex and Devin report activity through hooks. [Cursor](/lazynotch/docs/guides/cursor.html) and [OpenCode, Gemini CLI and Copilot CLI](/lazynotch/docs/guides/opencode-gemini-copilot.html) do too, once you switch them on. Other agents, such as `aider`, show as present. See [Agents lazyNotch sees](/lazynotch/docs/concepts/agents-and-sessions.html#agents).

## Why can't I answer Codex or Devin from the notch? {#answer}

They give lazyNotch no way to answer. You can answer Claude Code, OpenCode and, for permissions, Copilot CLI from the notch. Answer Codex, Devin, Cursor and Gemini CLI in their own window.

## Can I answer by voice? {#voice}

Yes, for a Claude Code question, with [Talk to agents](/lazynotch/docs/extensions/voice.html#answer-by-voice) on. Never for a permission request.

## Does it listen to my calls? {#calls}

No. [Quiet during calls](/lazynotch/docs/guides/quiet-setup.html#calls) only reads which apps are using the microphone.

## Does it slow my agents down? {#slow}

A hook sends one short message and exits. The one time it waits is a Claude Code permission request, while the notch shows the card. When lazyNotch is closed, the hook exits at once.

## Will it change my agent settings? {#settings}

Only to add its hooks, and only for the agents you connect. **Show changes** in Setup shows the edit first. See [Hooks](/lazynotch/docs/concepts/hooks.html).

## Does it update itself? {#update}

No. Run the install command again. You can switch on **Tell me about new versions**. See [Update and uninstall](/lazynotch/docs/update-uninstall.html).

## Which languages does it speak? {#languages}

English, Japanese, Korean, Vietnamese, and Simplified and Traditional Chinese. It follows your system language.

## Is it made by Anthropic or OpenAI? {#affiliation}

No. Claude Code, Codex, Devin and Cursor belong to their owners, and lazyNotch is not affiliated with any of them.

## Where do I report a problem? {#report}

Open an [issue on GitHub](https://github.com/harshaanNihal/lazynotch/issues/new/choose). Report security problems [privately](https://github.com/harshaanNihal/lazynotch/security/advisories/new).
