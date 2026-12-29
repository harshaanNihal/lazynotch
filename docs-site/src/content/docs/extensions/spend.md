---
title: "Spend"
description: "Spend estimates what your agents cost by day, provider, and model from local session logs, and charts when agents were active."
---

Spend estimates what your agents cost by day, provider, and model from local session logs, and charts when agents were active.

<dl class="glance">
<div><dt>What it is</dt><dd>Daily cost dashboard and 7-day Agent hours heatmap in Usage detail.</dd></div>
<div><dt>Turn it on</dt><dd>Settings › Extensions › Spend</dd></div>
<div><dt>Defaults</dt><dd>Off; <strong>30d</strong> range selected; no settings screen</dd></div>
<div><dt>Needs</dt><dd>No macOS permissions; fetches <code>models.dev</code> pricing when Spend starts, and again for a model with no known price</dd></div>
</dl>

## What it does {#what-it-does}

Spend adds the cost dashboard, multi-provider and multi-account breakdowns, and the 7-day **Agent hours** heatmap to Usage detail. Open Usage detail from the panel footer usage bar or the closed-notch usage ring.

<figure>
<img loading="lazy" src="/lazynotch/docs/img/usage.png" width="808" height="880" alt="The Usage detail view with Claude, Codex, and Combined tabs, All and account dots, a 30d stacked bar chart of daily estimated spend, and summary columns for Today, Last 30d, and Top model.">
<figcaption>The Usage detail view with Spend on. Sample data.</figcaption>
</figure>

## Turn it on {#turn-it-on}

1. Open **Settings › Extensions** and switch on **Spend**.
2. Click the usage bar in the panel footer or the closed-notch usage ring to open Usage detail.

<details class="more">
<summary>Details: install defaults and hint text</summary>

Spend is off on a new install; upgrades from builds before extensions keep it on. Its Extensions hint reads “What your agents cost, by day and by model.”

</details>

## What you see {#what-you-see}

### Provider and account tabs

Tabs appear for **Claude**, **Codex**, **Devin**, **Antigravity** (when connected or with history), and **Combined** (when 2 or more providers have spend or tokens). On **Claude** with 2 or more accounts, **All** and colored dots switch between individual accounts and a stacked chart.

### Cost dashboard

- **Ranges.** **7d**, **30d** (default), **Month** (with `<` and `>` steppers), and **All time** (monthly bars).
- **Summary stats.** Three columns showing the selected day or period, range total, and **Top model**.
- **Stacked bar chart.** Gives every model its own segment and shade (or every account or provider, on **All** and **Combined**), with a dashed **Today so far** cap on today’s filling bar.
- **Legend and notes.** Sorted share legend, hover/tap tooltips that list the day’s biggest first, API-price estimate note, and last-updated timestamp.

### Agent hours

A 7-day × 24-hour dot grid below the cost chart shows local active hours, the peak hour and active agent count, and hovered or pinned totals.

### Empty and loading states

| Message | Where it appears |
| --- | --- |
| Scanning usage… | Initial scan in the cost dashboard and Agent hours. |
| No usage in the last 7 days / No usage in the last 30 days / No usage in &lt;Period&gt; / No usage yet | Cost dashboard when the selected range has no recorded usage. |
| No history yet | Agent hours when earlier days in the week have ledger history but no transcripts. |
| No activity | Agent hours when no activity is recorded in the last 7 days. |

<details class="more">
<summary>Details: chart labels, tooltips, and grid formatting</summary>

- **Lead figure:** On card layouts the page leads with the total for the range you pick. **Today** (or the hovered day), your session and weekly limits, and **Top model** stand beside it. At the **Normal** size there is room for three of them, and the notes and full limit rows are in the card below.
- **Summary columns (Classic layout):** **7d** and **30d** show **Today** (or hovered/pinned date), **Last 7d** / **Last 30d** (`≈ $X.XX` and `<N> tokens`), and **Top model**. For token-based Antigravity, token count leads with `≈ $X.XX at API prices` underneath. **Month** and **All time** show **&lt;Period&gt;** (or **All time · since &lt;date&gt;**), **Tokens**, and **Top model** (Antigravity omits dollars).
- **Legend &amp; footnotes:** Legend shows up to 4 items plus `+<N>`; tooltips show up to 4 rows plus `+<N> more`. Notes show “Costs are estimates at API prices.” (or on **Combined** with Antigravity spend, “Antigravity is a plan, so its bars here are an estimate at Gemini API prices.”), “Some models lack pricing, so cost is partial” when any model lacks pricing, and “Costs updated &lt;relative time&gt;”.
- **Agent hours grid:** Local weekday labels on the left and hour labels (`00`, `06`, `12`, `18`, `23`) along the bottom. Header reads **Agent hours · last 7 days** (or fewer days if history started more recently) with `peak <Day> <HH>:00 · <N> agent(s)` (or `<Day> <HH>:00 · <X.X> h` when hovered or pinned). Lit dots twinkle for 10 seconds after each scan.

</details>

## How to use it {#how-to-use-it}

- **Inspect bars and hours.** Hover any bar or dot to preview; click to pin until you click again or press <kbd>Esc</kbd>.
- **Expand Claude accounts.** On **Combined** with 2 or more Claude accounts, click the **Claude** row to expand or collapse per-account rows.
- **Keep your range.** Your **7d**, **30d**, **Month**, or **All time** choice is saved across sessions.

### Keyboard navigation

| Key | What it does |
| --- | --- |
| <kbd>Left</kbd> / <kbd>Right</kbd> (cost chart focused) | Steps day by day and pins the selected bar. |
| <kbd>Left</kbd> / <kbd>Right</kbd> (Agent hours focused) | Steps hour by hour across the grid. |
| <kbd>Up</kbd> / <kbd>Down</kbd> (Agent hours focused) | Steps day by day across the grid. |
| <kbd>Esc</kbd> | Unpins the selected bar or Agent hours cell. |

VoiceOver adjustable actions step day by day on the cost chart and move between active (lit) cells on Agent hours.

<details class="more">
<summary>Details: scan sources, pricing rules, and Agent hours math</summary>

- **Sources &amp; cadence:** Polls every 90 seconds (15-second tolerance) across up to 366 days of history: Claude transcripts in `~/.claude/projects` and each enabled Claude account’s `projects/` folder, Codex `.jsonl` transcripts in `~/.codex/sessions` and `~/.codex/archived_sessions`, Devin’s `~/.local/share/devin/cli/sessions.db` plus Devin Cloud session spend, and, when Antigravity is connected, the token counts in its transcripts under `~/.gemini/antigravity-cli/brain/`, background runs included.
- **Pricing rules:** Fast-mode Claude entries multiply cost by 2.0, 1-hour cache writes use 2.0× input price when missing from the catalog, and tiered context pricing switches above the model’s threshold. Devin Cloud records a newly seen session’s cumulative cost on its creation day and attributes later increases to the day observed.
- **Agent hours:** Timestamps within 5 minutes group into one interval, single-timestamp turns count as at least 60 seconds, overlapping runs inside the same session deduplicate, and the approval log (last 2,000 records) is fallback for sessions without transcripts.
- **Time zones:** A local time-zone change clears the scan cache and rebuilds daily buckets from transcripts.

</details>

## Settings {#settings}

Spend has no settings screen; its switch lives in **Settings › Extensions**.

| Setting | Default | What it does |
| --- | --- | --- |
| Spend | Off | Enables local usage scanning and shows cost charts and Agent hours in Usage detail. |

Change bar colors (**Brand**, **Moon &amp; teal**, or **Custom**) under **Settings › Appearance › Theme › Chart colours**.

## Permissions and network {#permissions}

Spend requires no macOS permissions and never displays prompt text from your transcripts.

:::tip[Privacy]
lazyNotch reads local transcript and database files on disk, writes completed daily cost ledgers to `~/Library/Application Support/NotchDeck/CostLedger/`, and fetches `https://models.dev/api.json` for Claude and Codex pricing when Spend starts, and again when a session uses a model with no known price. Devin uses bundled pricing without network requests.
:::

<details class="more">
<summary>Details: cache paths and pricing retry timings</summary>

Daily ledgers are written strictly for days before today so history survives transcript deletion. Scan caches and pricing snapshots live in `~/Library/Caches/CostUsage/`. Pricing refreshes retry after 1 hour if a newly unpriced model appears, or 24 hours if known unpriced models remain.

</details>

## When it’s off {#when-its-off}

- All usage polling timers across Claude, Codex, Devin, and Antigravity stop.
- Cost charts, breakdowns, **Combined** / **All** tabs, and **Agent hours** leave Usage detail (live quota bars stay if enabled).
- Saved ledgers under `~/Library/Application Support/NotchDeck/CostLedger/` and caches stay on disk.

## Related {#related}

- [The notch](/lazynotch/docs/notch.html), where the usage ring and footer bar open Usage detail
- [Themes](/lazynotch/docs/themes.html), for chart series colors
- [What lazyNotch reads and sends](/lazynotch/docs/privacy.html)
