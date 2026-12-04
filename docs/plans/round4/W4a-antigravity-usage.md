# W4a: Gemini / Antigravity on the usage screen (quota + tokens)

Starts after W3 is merged. Implementer: a Claude Sonnet agent, because the Gemini quota is low. Read `docs/plans/round4/00-rules.md` first.

## What exists
- The Antigravity CLI (`agy`, Gemini) pipes a JSON status payload to a **statusline command** on every refresh. It's configured in `~/.gemini/antigravity-cli/settings.json` as `"statusLine": {"type": "command", "command": "<path>", "enabled": true, "stack_with_default": true}`.
- Payload fields used (example in `~/.gemini/antigravity-cli/statusline-last.json`, written by the owner's own script; **don't depend on that file**):
  - `session_id`, `model.display_name`;
  - `context_window.total_input_tokens` and `total_output_tokens` (cumulative per session), plus `current_usage`;
  - `quota` as a map of window name → `{remaining_fraction, reset_time, reset_in_seconds}` (e.g. `gemini-5h`, `gemini-weekly`);
  - `plan_tier`, `product`, `agent_state`.
- There is no dollar cost: Gemini usage here is plan quota, so Antigravity is **tokens-only**.

## Design
1. **A "Connect Antigravity" opt-in** in Settings → Providers, next to the Claude/Codex/Devin hook rows, shown only if `~/.gemini/antigravity-cli` exists.
   - **Turning it on:**
     - installs a small relay script into NotchDeck's Application Support (e.g. `…/NotchDeck/agy-statusline.sh`, chmod 755);
     - **saves the user's existing `statusLine` object** (if any) into NotchDeck's defaults **and** into a sidecar `…/NotchDeck/agy-statusline-previous.json`;
     - sets `statusLine.command` to the relay, keeping `enabled` and `stack_with_default` as they were;
     - writes atomically after a backup `settings.json.notchdeck-backup`.
   - **Turning it off** restores the saved `statusLine` exactly, or removes the key if there was none.
   - **Never** write anything else in that file, and touch nothing in it unless the user opts in.
2. **The relay script** (bash or `/usr/bin/python3 -I`):
   - reads stdin once;
   - writes the raw payload atomically to `…/NotchDeck/antigravity/last-status.json`;
   - appends a compact line `{t, session_id, model, in, out, quota}` to `…/NotchDeck/antigravity/samples.jsonl`, capped (rotate at ~5 MB);
   - then, if a previous command exists, pipes the same payload into it and prints **its** output (so the user's own statusline keeps working);
   - otherwise prints nothing.
   - It must never fail loudly: on any error, exit 0 and print nothing.
3. **`AntigravityUsageStore`** (`@Observable @MainActor`):
   - watches or polls `last-status.json` every ~10 s while the usage page is visible, and on launch;
   - **quota:** for each quota window, used% = `(1 - remaining_fraction) * 100` and reset = `reset_time`;
   - **tokens:** per `session_id`, daily token deltas from `samples.jsonl`. Totals are cumulative per session, so each day gets `max - previous max` per session, attributed to the sample's local date, by model display name;
   - feeds a `DayModelBuckets`-shaped structure, with cost 0 and tokens set, into the existing ledger mechanism (`CostLedger`, provider stem `antigravity`), so history survives and the ranges (7D/30D/90D/Month/Year/All) work unchanged.
4. **UI** (`Views/UsageDetailView.swift`, `Views/Cost/CostDashboardView.swift`):
   - **Tabs:** add an **Antigravity** provider tab next to Claude / Codex (shown only when connected or when data exists).
   - **Chart:** the same chart and ranges, **token-based**: bar height = tokens; stats show tokens (Today tokens, range tokens, top model), with no dollar figures and no "$" anywhere for this provider.
   - **Quota rows:** below the chart, styled like Claude's Session/Weekly rows: e.g. "5-hour · resets in 3h 28m · 77% used", "Weekly · resets Mon 14:24 · 92% used". Keep the existing usage colour thresholds.
   - **Plan:** the plan tier ("Google AI Pro · Trial") as a small caption.
   - **All tab:** add Antigravity tokens to the combined **token** totals. Costs stay a Claude/Codex/Devin sum, and the copy makes clear Antigravity has no cost.
   - **Colour:** the Antigravity series uses Google blue-violet `#8AB4F8`. Not amber; that's reserved.
5. **Tokens everywhere** (owner request): every provider's stats row already pairs cost with tokens. Make sure the All tab shows **total tokens** for the range too, and that the hover tooltip shows tokens per segment.

## Privacy and safety
- Opt-in only.
- Only `~/.gemini/antigravity-cli/settings.json` (the statusLine key) is written, after a backup, and it is fully restorable.
- The relay never logs prompts. It only sees what agy gives a statusline, which contains no prompt text, but don't store unknown fields beyond the samples line.

## Tests
- Installer: install with no previous statusLine, install chaining to a previous one, uninstall restores exactly, and idempotent re-install (use temp dirs, never the real home).
- The relay as a script test: it chains output, survives bad JSON, and writes atomically.
- Token deltas across samples, multiple sessions, midnight rollover, and a session restart (totals drop, so treat it as a new baseline).
- Quota mapping from `remaining_fraction`.
- No "$" in Antigravity stats.
