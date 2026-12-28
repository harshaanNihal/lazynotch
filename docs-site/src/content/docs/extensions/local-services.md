---
title: "Local services"
description: "Local services watches your dev servers every 30 seconds and puts a clickable status light for each on Fleet."
---

Local services watches your dev servers every 30 seconds and puts a clickable status light for each on Fleet.

<dl class="glance">
<div><dt>What it is</dt><dd>Clickable status lights on Fleet for your local dev servers and web URLs.</dd></div>
<div><dt>Turn it on</dt><dd>Settings › Extensions › Local services</dd></div>
<div><dt>Defaults</dt><dd>Off; empty watch list; 30-second checks</dd></div>
</dl>

## What it does {#what-it-does}

Local services checks your configured web URLs every 30 seconds, puts their status lights above the footer on **Fleet**, and plays an alert sound if a running server goes down.

## Turn it on {#turn-it-on}

1. Open **Settings › Extensions** and switch on **Local services**.
2. Click **Local services settings** to pick detected listening ports or add URLs.

<details class="more">
<summary>Details: install defaults and startup</summary>

Local services is off on a new install; upgrades from builds before extensions keep it on only if you already had saved services. Its Extensions hint reads “Lights for the dev servers you run.” Turning it on starts an immediate check and a 30-second poll while you watch at least one service.

</details>

## What you see {#what-you-see}

A horizontally scrollable row of lights sits on **Fleet** above the usage bar footer; hovering shows each service’s full URL.

| What you see | What it means |
| --- | --- |
| Filled dot in alive lime (**Up**) | The server answered with any HTTP response (including 4xx or 5xx). |
| Hollow circle in fault red (**Down**) | The connection failed or timed out after 2 seconds. |
| Three-quarter open arc in slate (**Checking**) | The service has not finished its first check yet. |

In **Local services settings**, you see **Listening on this Mac** chips (`<port> · <command>`), your editable and reorderable service rows, and an **Add** form.

<details class="more">
<summary>Details: settings copy and validation</summary>

The settings intro reads “Watch local web services, such as dev servers. Each is checked every 30 seconds and shows as a light in the Fleet view.” When empty, the list reads “No services yet. Add one below.” The URL placeholder is `http://localhost:3000`, and invalid schemes show “Enter an http or https URL.”

</details>

## How to use it {#how-to-use-it}

- **Add a detected port.** Click any chip under **Listening on this Mac** to watch `http://localhost:<port>` named by its process command.
- **Add a URL manually.** Enter an optional **Name** (defaults to `host:port` or `host`) and an `http` or `https` URL (bare `host:port` gets `http://`), then click **Add** or press <kbd>Return</kbd>.
- **Edit, reorder, or remove.** Click a row’s name to rename inline (<kbd>Return</kbd> or blur saves; empty reverts), use chevrons to reorder, or click `×` to remove.
- **Open from Fleet.** Click any light on **Fleet** to open its URL in your default browser.

<details class="more">
<summary>Details: polling, alerts, and port detection</summary>

- **Probing:** Only `http` and `https` URLs with a non-empty host are accepted. Services are probed sequentially every 30 seconds with a 2-second timeout; lazyNotch cancels the response stream as soon as headers arrive so streaming or SSE endpoints respond quickly.
- **Down alerts:** Plays your alert sound (unless muted) only when a service transitions from **Up** to **Down**, not on initial checks or services that start down.
- **Port scan:** Opening **Local services settings** runs `/usr/sbin/lsof` (3-second timeout), showing up to 6 localhost TCP ports between `1024` and `49151` while filtering out macOS daemons and common desktop apps.

</details>

## Settings {#settings}

Open **Settings › Extensions › Local services settings** while Local services is on.

| Setting | Default | What it does |
| --- | --- | --- |
| Local services | Off | Starts the 30-second checks and shows the light strip on Fleet. |
| Watched services (Local services settings) | Empty | List of `http` or `https` URLs and display names to monitor. |

## Permissions and network {#permissions}

Local services requires no macOS permissions.

:::tip[Privacy]
While enabled with at least one service, lazyNotch sends an HTTP or HTTPS request to each configured URL every 30 seconds (any `http` or `https` URL you add is polled). Opening **Local services settings** runs `/usr/sbin/lsof` locally to list listening TCP ports.
:::

## When it’s off {#when-its-off}

- Stops the 30-second polling timer at once.
- Hides the service lights strip on **Fleet**.
- Keeps your saved list of watched URLs in preferences.

## Related {#related}

- [Fleet and agents](/lazynotch/docs/fleet.html)
- [Settings reference](/lazynotch/docs/settings.html)
- [What lazyNotch reads and sends](/lazynotch/docs/privacy.html)
