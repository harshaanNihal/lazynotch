---
title: "Devin"
description: "See Devin CLI sessions in the notch, and Devin Cloud sessions if you add a key."
---

You see your Devin sessions in the notch: the ones in your terminal, and, if you want, the ones on Devin's servers. lazyNotch shows Devin's activity only. You answer Devin in Devin.

## Connect the CLI {#cli}

1. Open **Settings › Providers** and switch on the **Devin** row. The badge reads **Installed**.
2. Start a new Devin session and send a prompt. A creature appears in the notch and moves while Devin works.

lazyNotch adds its hooks to `~/.config/devin/config.json`. See [Hooks](/lazynotch/docs/concepts/hooks.html#added).

## Add Devin Cloud {#cloud}

This is off until you add a key.

1. Open **Settings › Providers** and click **Devin Cloud**.
2. Click **Get an API key**, make a personal access token, and paste it on the lazyNotch screen. The badge reads **Connected**.
3. A running cloud session appears.

- A cloud session’s creature carries a **cloud** caption.
- Its feed shows the last prompt and Devin’s replies, and its child sessions show as helpers.
- Clicking it opens the session in Devin’s Mac app.
- With [Spend](/lazynotch/docs/extensions/spend.html), what each cloud session spends beyond your plan, as Devin reports it, is added to the Devin cost history by day and agent mode.
- Cloud sessions are not saved across relaunches. The next poll brings back the live ones.

lazyNotch keeps the key in your Keychain. It asks Devin's API (`api.devin.ai`) every 10 seconds while a session works, every 30 while they only wait on you, and every minute otherwise. If Devin limits the rate, it waits five minutes. A key for a service user can see the whole organization, so use a personal token.

To stop, click **Disconnect** on the same screen.

## Helpers {#helpers}

A Devin session's helpers show as rows in its feed. For Devin, while a helper call is in flight, it reads Devin’s local database `~/.local/share/devin/cli/sessions.db` about once a second. With [Spend](/lazynotch/docs/extensions/spend.html) on, it also reads that database for Devin’s tokens and cost. Devin’s quota comes from the Devin app’s own file, `~/Library/Application Support/Devin/User/globalStorage/state.vscdb`.

## Usage {#usage}

The usage ring can show Devin's quota. lazyNotch reads it from the Devin app's local data, so it needs no key. See [Usage ring and line](/lazynotch/docs/notch.html#usage).

## Limits {#limits}

- No permission cards. lazyNotch does not see when Devin waits for you.
