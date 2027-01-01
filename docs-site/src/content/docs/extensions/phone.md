---
title: "Phone"
description: "Hear in Telegram that an agent needs you, and allow, deny or answer from there."
---

Hear in Telegram that an agent needs you, and allow, deny or answer from there.

<dl class="glance">
<div><dt>What it is</dt><dd>Messages from your own Telegram bot when an agent waits for you.</dd></div>
<div><dt>Turn it on</dt><dd>Settings › Extensions › Phone</dd></div>
<div><dt>Defaults</dt><dd>Off. Once connected, it sends only which agent needs you.</dd></div>
<div><dt>Needs</dt><dd>Telegram, and a bot you make there for free. The Mac must be awake with lazyNotch open.</dd></div>
</dl>

## Connect it {#connect}

1. In **Settings › Extensions**, switch on **Phone** and click its gear.
2. Click **Open BotFather**. In Telegram, send it `/newbot` and answer its questions. It gives you a key.
3. Paste the key in lazyNotch and press <kbd>Return</kbd>. A code of six digits shows.
4. Open your new bot in Telegram, press **Start**, and send it the code.

lazyNotch says **Connected**, in Settings and in Telegram.

:::caution[Keep the key to yourself]
Anyone with the key can read what your bot sends and receives. Use this bot for lazyNotch only. To replace a key that got out, send `/revoke` to BotFather.
:::

<figure>
<img loading="lazy" src="/lazynotch/docs/img/phone.png" width="1160" height="876" alt="The Phone settings once connected: Send a test, Disconnect, what it sends, and how long it waits before sending.">
<figcaption>Phone settings once it is connected. Sample data.</figcaption>
</figure>

## Choose what it sends {#what-it-sends}

| Choice | What Telegram gets | What you can do there |
| --- | --- | --- |
| **Only which agent** (default) | The name of the agent’s folder and that it needs you | Nothing. Answer on the Mac. |
| **The full request** | The command, or everything else the tool was given, or the question and its options | Answer it |

Commands and file contents can hold private things. A chat with a bot is not end-to-end encrypted, so Telegram can read it.

A message waits 30 seconds first, so that nothing is sent when you answer on the Mac. Choose at once or 2 minutes under **Wait before sending**.

## Answer {#answer}

- **A permission request** has two buttons, **Yes** and **No**. Yes allows it once.
- **A question** has a button for each option. To use your own words, reply to the message.

When a request ends, its message says how and its buttons go.

## What can only be answered on the Mac {#only-on-the-mac}

- **Always allow**. The phone can only allow once.
- A request that lazyNotch marks as **Danger**, such as one that deletes files or touches a key. The message says why, but not what.
- A request too long to show in full.
- Several questions at once.

## Give a finished agent more work {#more-work}

Switch on **Also when an agent finishes**. Reply to that message, and your words are typed into the agent’s terminal and sent. Each message takes one reply, and none once the agent has worked again.

This works for Claude Code in Herdr, tmux and WezTerm, and only while the agent sits at its input box. If it can’t be done, the bot says why.

## How it stays yours {#safety}

- lazyNotch answers one chat: the first to send the code. Everybody else is ignored and gets no reply.
- A code works once, for 10 minutes. After five wrong ones it is gone, and you need a new one from the Mac.
- A button works once, and only for the request in its message.
- Words count only as a reply to one of the bot’s messages. A reply that arrives more than 10 minutes late does nothing.
- The key and your chat are kept in the Mac’s Keychain.
- [Approvals](/lazynotch/docs/fleet.html#answering) on the Mac lists what you allowed **from your phone**.

Someone who holds your unlocked phone can answer as you. Telegram has a passcode lock of its own.

## When it’s off {#when-its-off}

lazyNotch stops asking Telegram for messages at once. The key and the chat are kept for next time. **Disconnect** forgets both; the bot itself stays yours, and BotFather can delete it.

## If nothing arrives {#problems}

| What you see | What to do |
| --- | --- |
| **Telegram doesn’t accept this key** | Copy the key from BotFather again. |
| **Another program is using this bot** | Make a bot for lazyNotch alone. |
| **Telegram can’t be reached right now** | Check the Mac’s connection. lazyNotch keeps trying. |
| No message, and no error | The Mac may be asleep, or you answered within the waiting time. |

## Related {#related}

- [What lazyNotch reads and sends](/lazynotch/docs/privacy.html)
- [Answering on the Mac](/lazynotch/docs/fleet.html#answering)
