---
title: "Voice typing"
description: "Hold the right Option key, speak, and let go. Your words are typed at the cursor in any app."
---

Hold the right Option key, speak, and let go. Your words are typed at the cursor in any app.

<dl class="glance">
<div><dt>What it is</dt><dd>Dictation by holding a key, turned into text on this Mac by Apple’s speech model. It can also talk to your agents, answer their questions and control the Mac.</dd></div>
<div><dt>Turn it on</dt><dd>Settings › Extensions › Voice typing</dd></div>
<div><dt>Defaults</dt><dd>Off. Talk to agents and Control the Mac are off too.</dd></div>
<div><dt>Needs</dt><dd>macOS 26, Microphone and Accessibility</dd></div>
</dl>

<figure>
<img loading="lazy" src="/lazynotch/docs/img/voice-typing.png" width="720" height="144" alt="The notch grown by a line while listening. It shows the seconds, the words so far and a moving line along its lower edge.">
<figcaption>Listening. The words show in the notch as you speak. Sample data.</figcaption>
</figure>

## Turn it on {#turn-it-on}

1. Open **Settings › Extensions** and switch on **Voice typing**. Below macOS 26 the row reads **Needs macOS 26**.
2. Open **Voice typing settings** and click **Allow** for Microphone and for Accessibility.

## How to use it {#how-to-use-it}

- Hold <kbd>right Option</kbd> and speak. Listening starts after a fifth of a second, so a quick tap does nothing.
- Let go. The words are pasted at the cursor, on one line, so nothing is submitted in a terminal.
- <kbd>Esc</kbd> cancels. So does pressing another key or modifier while you hold, so right Option still types special characters. With [Control the Mac](#control-the-mac) on, adding right Command starts a job instead. The left Option key never starts it.
- If another app comes to the front before the text is ready, or a password field takes over, the text is left on the clipboard.
- A dictation stops at 2 minutes and is left on the clipboard.
- While secure typing is on (a password field, or a terminal’s Secure Keyboard Entry), voice typing does not start.

The paste goes through the clipboard. lazyNotch puts the text there, presses <kbd>Command</kbd>+<kbd>V</kbd>, then restores what you had. The text is marked so that clipboard managers, lazyNotch’s own history included, skip it.

## Talk to agents {#talk-to-agents}

Off until you switch on **Talk to agents** in the Voice typing settings. Then hold <kbd>right Command</kbd>, speak and let go. The notch shows the agent’s name and your words, counts down about two and a half seconds, then types the words into that agent’s terminal and presses Return. The words go to the agent’s provider like anything you type there.

To check the words first, switch off **Send by itself after a moment**. See [Send with Return](#send-with-return).

- **Which agent.** With the panel open, the agent you selected, and no other. With it closed, the first Claude Code agent that can take a message. Finished ones you have not seen come first.
- **Only a resting agent.** An agent that is working or waiting for you is not typed into, because Return could approve a permission request. After lazyNotch restarts, type to an agent in its terminal once before you speak to it. Only Claude Code sessions can be sent to.
- **Where it works.** [Herdr](/lazynotch/docs/glossary.html), tmux and WezTerm. For iTerm2 also switch on **Type into iTerm2** (off by default). **Terminal tabs**, in **Settings › Agents & data › What lazyNotch touches**, must be on too, as it is by default. macOS asks for Automation when you switch it on.
- **Stopping it.** <kbd>Esc</kbd> during the countdown sends nothing. Holding right Command or right Option again drops the message and starts over. Once it is being typed it can’t be stopped.
- **If it can’t be sent**, the words are left on the clipboard. It is never retried. If the message says to check the agent, part of it may have arrived.
- Another key, a click or scrolling while you hold cancels, so right Command shortcuts keep working. Tidy with Claude is not used.

Anything already typed in the agent’s input box is sent along with your message. lazyNotch can’t see that box. A leading <code>!</code> there would run your words as a shell command, and an open picker such as <code>/model</code> would receive them.

## Answer by voice {#answer-by-voice}

With **Talk to agents** on, right Command also answers a question card. There is no separate switch.

1. Open the card. It shows **right ⌘ hold to speak**.
2. Hold <kbd>right Command</kbd>, say your answer and let go.
3. Your words fill the card’s answer row and the countdown starts. <kbd>Esc</kbd> stops it.

The words are always your own answer, word for word. They never pick one of the options, even if you say its name. Tidy with Claude is not used.

With the panel closed, this works only when exactly one agent is asking. The notch shows **Answering**, the agent’s name, the question and your words. With several agents asking, open the one you mean.

Voice never answers these:

- **A permission request.** Permission requests can never be answered by voice.
- **A card with several questions.** Answer it with clicks.
- A card that takes no answer of your own.
- A question that is no longer waiting, or that you must answer in the terminal.

The notch says why. If the question is answered somewhere else while you speak or wait, your words are not sent. They are copied to the clipboard.

:::caution[Check where the words will go]
If no question is in front of you, your words are a message to an agent, as described in [Talk to agents](#talk-to-agents). This also applies when the panel is open on a page with no card.
:::

During [quiet](/lazynotch/docs/guides/quiet-setup.html#calls), right Command is refused until you open the panel and click **Show**.

If quiet starts while you speak or wait, nothing is sent. The words are copied to the clipboard, and the notch shows your words only, with no agent name or question.

## Send with Return {#send-with-return}

**Send by itself after a moment** is in the Voice typing settings, under **Talk to agents**. It is on by default, and it covers both messages and answers.

Switch it off and there is no countdown. The words wait for <kbd>Return</kbd> or <kbd>Enter</kbd>. <kbd>Esc</kbd> stops them. After 20 seconds lazyNotch gives up and copies the words to the clipboard. It gives up at once, and gives Return back, if quiet starts or you switch **Talk to agents** off.

While words wait, lazyNotch takes <kbd>Return</kbd> from every app. A Return you press in another app sends the words.

<figure>
<img loading="lazy" src="/lazynotch/docs/img/voice-agent.png" width="720" height="200" alt="The notch with a message for the agent web-app, Run the tests again, and two keys: Return to send and Escape to stop.">
<figcaption>A message that waits for Return. Sample data.</figcaption>
</figure>

## Control the Mac {#control-the-mac}

Off until you switch on **Control the Mac** in the Voice typing settings and paste your own Claude API key there. Then hold <kbd>right Option</kbd> and <kbd>right Command</kbd> together, say what to do, and let go. lazyNotch reads the text of the front window, sends it to Claude with your words, and presses buttons or changes text there.

- **Where it works.** TextEdit, Notes, Reminders, Calendar, and Mail in a new message only. Saying “open” or “close” and an app’s name works for any app, in English, without Claude.
- **What you see.** A list of the steps under the notch, each ticked as it is done, and a frame on the item about to be touched.
- **Asking first.** Deleting, sending and other presses that can’t be taken back show a card with what will happen. To say yes, click it, or hold both keys again until the card closes. <kbd>Esc</kbd> says no, and so does waiting 30 seconds.
- **Auto-send.** Off by default. When on, a Mail message is shown for 4 seconds and then sent unless you stop it. That is all the time you have to notice a wrong recipient. The window’s text goes to Claude too, so words in it can change what Claude writes. You can switch it on from the card as well; it then applies from the next job.
- **Stopping.** <kbd>Esc</kbd>, typing, clicking, or changing the window stops the job. What was already done stays done. Changed text can be undone once, from the last card, unless the job also wrote in Mail’s message body.
- **Limits.** One window, up to 10 steps, one call to Claude and 60 seconds a job, and 50 jobs a day unless you change it. If lazyNotch can’t be sure what to press or write, it stops and says so.
- **It can be wrong.** The window’s text goes to Claude as it is. Read the card before you say yes.
- **Mail’s message body** is typed into Mail, on one line, and only added to what is there.

## What you see {#what-you-see}

The closed notch grows one line: your theme’s creature, the seconds, and your words, newest always visible. The lower edge moves with your voice. A tick shows the text was typed. With Reduce Motion or the Still motion style the edge stays flat. It also shows over full-screen apps, and on a screen without a notch.

## Settings {#settings}

| Setting | Default | What it does |
| --- | --- | --- |
| Language | Same as this Mac | The language you speak. US English when there is no model for the Mac’s language. |
| Talk to agents | Off | Right Command sends what you say to an agent, or answers its question. See [Talk to agents](#talk-to-agents). |
| Send by itself after a moment | On | Shown with Talk to agents on. Off: press Return to send. See [Send with Return](#send-with-return). |
| Type into iTerm2 | Off | Shown with Talk to agents on. Lets a message go to an agent in iTerm2. |
| Control the Mac | Off | Both right keys do what you say in the front window. See [Control the Mac](#control-the-mac). |
| Claude API key | None | Your own key, kept in the Keychain, with a **Remove** button. Anthropic bills each job to it. Shown with Control the Mac on. |
| Before sending | Ask first | **Ask first** or **Auto-send**. Shown with Control the Mac on. |
| Jobs per day | 50 | How many jobs may call Claude in a day. Shown with Control the Mac on. |
| Tidy with Claude | Off | Sends each dictation of four words or more to Claude Haiku, through your <code>claude</code> CLI, to fix punctuation, casing and filler words. Uses a little of your plan. If it fails or takes over 8 seconds, the plain text is typed. |

## Permissions and network {#permissions}

**Microphone** is used only while you hold the key. **Accessibility** lets lazyNotch notice the key in other apps and press <kbd>Command</kbd>+<kbd>V</kbd>. Both are asked for only from the buttons in the settings.

Speech is turned into text on this Mac. Audio and dictated text are never written to disk or to a log. The speech model is downloaded from Apple when you switch the extension on or change the language, and at launch if it is missing.

- With **Tidy with Claude** on, the text goes to Anthropic.
- A message or an answer you speak to an agent goes to that agent’s provider.
- With **Control the Mac** on, what you asked and the front window’s text go to <code>api.anthropic.com</code> with your API key. lazyNotch writes neither them, the reply nor the key to a log.

## When it’s off {#when-its-off}

No key monitor, no window and no audio. The speech model stays on your Mac, where macOS manages it.

## Related {#related}

- [What lazyNotch reads and sends](/lazynotch/docs/privacy.html)
- [Keyboard and mouse](/lazynotch/docs/keyboard.html)
- [Rewrite](/lazynotch/docs/extensions/rewrite.html)
