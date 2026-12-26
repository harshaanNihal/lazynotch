---
title: "Make it quiet"
description: "Keep the states you need and turn off the sounds, pop-outs and buzzes you do not."
---

You keep seeing what your agents do, with fewer interruptions. Every switch here is optional.

## Already quiet by default {#default}

- [**Quiet during calls**](#calls) is on: names and messages are hidden while you are in a call.
- **Quiet while a terminal is in front** is on: no sound while you are in a terminal.
- **Stay quiet when you're already in that agent's pane** is on: no sound and no glow for the pane you look at.
- **Edge glow**, **Expand on hover** and the wait reminder are off.

## Quiet during calls {#calls}

While a call is on, lazyNotch hides names and messages and turns its sounds off, for when you share your screen. It is on by default. The switch is **Quiet during calls** in **Settings › Alerts**.

### What counts as a call

A call means that one of these apps is using the microphone:

- Zoom, Microsoft Teams, FaceTime, Slack, Discord, Webex and Tuple
- WhatsApp, Telegram, Signal, WeChat, Tencent Meeting, DingTalk, Lark or Feishu, LINE, KakaoTalk and Zalo
- Safari, Chrome, Chromium, Edge, Firefox, Arc, Dia, Brave, Opera, Vivaldi, ChatGPT Atlas, Comet, Zen and Orion, with the usual beta and preview versions of the big ones

It counts whether or not it is really a call. A voice search in a browser counts too. Dictation apps do not count, and neither does lazyNotch’s own voice typing.

lazyNotch never listens. It only reads which apps are using the microphone. It opens no audio device and records nothing.

### What is hidden

- **Closed notch.** One creature on the left, and on the right the number of agents that need you. No names, words, usage ring, song or countdown.
- **Panel.** A cover with a creature for each session (up to six, then a number) and how many need you.
- **Sounds.** Alert sounds and the chime at the end of a Focus session are off. They are not played later.
- **Readouts.** Short words beside the notch, such as **done**, do not appear.
- **VoiceOver** says only how many agents need you.
- **Keys.** The panel’s approve, deny, jump and reply keys do nothing.

The [edge glow](/lazynotch/docs/extensions/edge-glow.html), if you switched it on, still lights. Settings screens that hold no names still open. The others stay covered. Voice typing and Control the Mac still work, and they show your words. A spoken message or answer to an agent that is still waiting when quiet starts is not sent: it is copied to the clipboard.

Shortcuts and Siri give counts only, with no project names or meeting titles.

### See it or end it

Click the notch. The covered panel has these buttons:

- **Show** uncovers the panel until you close it.
- **Not in a call** ends quiet for the apps using the microphone at that moment. A call that starts in another app is quiet again, even while they still use it. An app you set aside counts again once no call app has used the microphone for 10 seconds.

**Quiet now**, in **Settings › Alerts**, hides the same things until you turn it off or quit lazyNotch. Use it when there is no call to detect. The covered panel then has a **Turn off Quiet now** button.

While the panel is covered, [talking to agents](/lazynotch/docs/extensions/voice.html#talk-to-agents) with right Command is refused until you click **Show**. A file dragged to the notch is offered to [Keep and AirDrop](/lazynotch/docs/extensions/shelf.html#drop) only, with no agents. If quiet starts while the places are showing agents, they close.

### Limits

- **Screen sharing without a call is not detected.** Use **Quiet now**.
- **A call app that is not on the list is missed.**
- **It can take about 5 seconds** to notice a call.
- **It ends 10 to 15 seconds** after the microphone stops. A call app that lets go of the microphone when you mute can end quiet in the middle of a call.

## Turn sounds off {#sounds}

1. To mute now, click the bell in the panel header. Click it again to unmute.
2. To choose per event, open **Settings › Alerts**. Set **Notification sound** to **None** for needs-you.
3. Set **When an agent finishes** to **None**, or keep a soft sound for it only.

## Fewer pop-outs {#readouts}

In **Settings › Alerts**:

- Switch off **Live ears**. The notch no longer widens to say **done** or **waiting**.
- Keep **Remind me once if an agent is still waiting** off.
- Set **Mark a working agent quiet after** to **Off**.

The creature still shows **needs you**, whatever you switch off here.

## Less motion and touch {#motion}

- Switch off **Haptic feedback** in **Settings › General**.
- Set **Motion** to **Still** in **Settings › Appearance › Theme**.
- Switch on **Hide in fullscreen apps** in **Settings › Appearance** for calls and slides.

## While you focus {#focus}

With the [Day](/lazynotch/docs/extensions/day.html) extension, **Hold finished-agent sounds during Focus** keeps finished sounds back until your focus session ends.

Every default is in [Alerts](/lazynotch/docs/settings.html#alerts).
