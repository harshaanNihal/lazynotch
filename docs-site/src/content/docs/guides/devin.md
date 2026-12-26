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
3. A running cloud session appears with a **cloud** caption. Click it to open it in Devin's Mac app.

lazyNotch keeps the key in your Keychain and asks `api.devin.ai` every 10 to 60 seconds. A key for a service user can see the whole organization, so use a personal token.

To stop, click **Disconnect** on the same screen.

## Usage {#usage}

The usage ring can show Devin's quota. lazyNotch reads it from the Devin app's local data, so it needs no key. See [Usage ring and line](/lazynotch/docs/notch.html#usage).

## Limits {#limits}

- No permission cards. lazyNotch does not see when Devin waits for you.
- Cloud sessions are not saved when lazyNotch restarts. The next check brings the live ones back.
