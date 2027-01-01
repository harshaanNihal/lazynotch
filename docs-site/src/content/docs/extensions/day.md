---
title: "Day"
description: "Day puts your calendar, reminders, a focus timer and a notes pad in one panel tab."
---

Day puts your calendar, reminders, a focus timer and a notes pad in one panel tab.

<dl class="glance">
<div><dt>What it is</dt><dd>A Day tab with today’s events and reminders, a Focus timer and a notes pad.</dd></div>
<div><dt>Turn it on</dt><dd>Settings › Extensions › Day</dd></div>
<div><dt>Defaults</dt><dd>Off. Once on, Focus in the notch and Hold finished-agent sounds are on. Focus runs 25 minutes.</dd></div>
<div><dt>Needs</dt><dd>Calendar and Reminders permission, each only when you press Allow. No network.</dd></div>
</dl>

## What it does {#what-it-does}

Day adds a tab with three sections: **Today** shows your calendar events and reminders, **Focus** runs a timer, and **Notes** is a plain text pad. Calendar events are read only. While a Focus session runs, its timer also sits in the closed notch and can hold back finished-agent sounds.

<figure>
<img loading="lazy" src="/lazynotch/docs/img/day.png" width="1160" height="876" alt="The Day tab on Today: a headline for the next event, a line that places the events on the day, a list of events, and a Tasks card beside it.">
<figcaption>The Day tab on Today. Notice the headline that names what is next, and your tasks in their own card. Sample data.</figcaption>
</figure>

## Turn it on {#turn-it-on}

1. Open **Settings › Extensions**.
2. Switch on **Day**. Its hint reads “Calendar, reminders, notes and a focus timer.”
3. Open the panel. A **Day** tab is next to **Fleet**.

Day is off on a new install. First-run Setup also offers it as **Day · calendar &amp; focus**. If you upgraded from a build that had no extensions, Day stays on unless you had turned it off.

Turning Day on does not raise a permission prompt. macOS is asked only when you press an **Allow** button on the Today page.

## What you see {#what-you-see}

The Day tab has three sections, switched by a small three-way control at the right end of the top row. lazyNotch remembers the section you used last, and the default is **Today**. The kicker in the top row changes with the section: **Today** shows the date and refreshes each minute, **Focus** shows the session tally, and **Notes** shows a word count. Opening Day reloads events and reminders.

### Today

The headline is one of these:

| Headline | What it means |
| --- | --- |
| &lt;title&gt; is on now | An event is running. |
| &lt;title&gt; in N min | The next event starts within 60 minutes. If nothing is left today, a tomorrow event within 60 minutes reads the same way across midnight. |
| &lt;title&gt; at &lt;time&gt; | The next timed event is later today. |
| Nothing scheduled | There are no timed events today. |
| Nothing more today | All of today’s timed events are over. |
| Connect your calendar to see what’s next | Calendar access has not been allowed. |

Below the headline:

- An up-right arrow, **Open Reminders**, opens the Reminders app. It shows only when Reminders is allowed.
- An **All day** line lists all-day events as links separated by ·. It scrolls sideways, and a click opens the event in Calendar. An event that runs from 00:00 to 24:00 counts as all-day even if Calendar does not flag it.
- A timeline strip, with an hour axis at 06, 12, 18 and 24, event bars, reminder ticks and a now marker. It shows when calendar or reminders access is allowed and there is at least one timed item. Hover an event bar to see its title.
- **Month** opens a calendar of the month, with a dot on each day that has an event. Click a day to see its events, and use the arrows for other months. **Hide month** closes it. lazyNotch remembers your choice.
- One chronological list: past items, a now divider, then upcoming items. Reminders with no due time, or with a date only, sit under the **Anytime** kicker.
- A **Tomorrow** section with tomorrow’s all-day line and timed events. It is hidden when tomorrow is empty or calendar access is missing.

Each event shows its calendar’s colour dot and its start time, or **All day**. The event that is on now, or that starts within 60 minutes, is highlighted. If the same event is on several calendars, it shows once. Reminders you tick during a visit stay on screen, struck through, until the next refresh. An empty list says **Nothing due**, unless the headline already says nothing is scheduled.

<details class="more">
<summary>Details: what is fetched and when</summary>

- Events are fetched for today and tomorrow only. They refresh when the calendar changes, when you open Day, and every 5 minutes while the **Focus &amp; next meeting** slot is on screen.
- The reminders list holds at most 50 incomplete reminders due before tomorrow or with no due date.

</details>

### Focus

The headline states the run: “N minutes, ready” or “5 minute break, ready” when idle, “Focusing until &lt;time&gt;”, “On a break until &lt;time&gt;”, or “Paused with MM:SS left”. The kicker reads **No sessions yet today** or “N focus session(s) today”.

A creature sits inside a dial of dots, with a large `MM:SS` clock. The creature’s glow drains over the run, and its eyes close in the last minute. Two switches choose the kind, **Focus** or **Break · 5m**, which you can change only while idle, and the length, **15m**, **25m**, **45m** or **60m**, shown only when idle with Focus picked.

A session strip for today sits below, with a legend of the form “N focus · N break · N finished”. Focus segments are lime, and breaks have their own segments. Agents whose finish sounds are held appear as small creatures above the track.

<details class="more">
<summary>Details: session strip range</summary>

The session strip covers 09:00 to 18:00 and widens for sessions outside those hours.

</details>

### Notes

Notes is a text card headed **Notes**. Empty, it reads “Jot something down.” The footer shows the shortcuts that apply, joined by ·: **⌘↩ makes a task** when Reminders is allowed, and **⇧⌘↩ sends to an agent** when Dispatch is on and Claude Code is installed.

### In the closed notch

With **Show Focus in the notch** on, a running or paused Focus session replaces the ears of the closed notch. The creature is in the left ear and the remaining time, `M:SS`, in the right, with a line along the band that drains as the run goes. A paused session dims the clock and puts the creature to sleep. A click on these ears opens the full panel.

The closed notch shows one thing at a time, in this order: an agent that needs you, a done or failed readout (which shows the normal ears), Focus, music, then your configured slots. Focus therefore yields to a waiting agent.

The **Focus &amp; next meeting** ear slot shows, in order: the running Focus clock, a meeting that starts within 15 minutes, the paused clock, or a **Focus session complete** tick for 60 seconds.

### Held finished agents

While a Focus run is held, finished agents show on the **Fleet** tab as a pill under the flock: **Focus**, up to three small creatures and “N finished”. When the run completes, is reset or is cancelled, one chime plays and the pill reads “N finished while you focused” until you click it.

## How to use it {#how-to-use-it}

Press <span class="keys"><kbd>Cmd</kbd>+<kbd>1</kbd></span>, <span class="keys"><kbd>Cmd</kbd>+<kbd>2</kbd></span> or <span class="keys"><kbd>Cmd</kbd>+<kbd>3</kbd></span> to switch to Today, Focus or Notes from anywhere on Day. <span class="keys"><kbd>Ctrl</kbd>+<kbd>2</kbd></span> opens the Day tab itself, and it is skipped while Day is off.

### Today

- Click a checkbox to complete or un-complete a reminder. It is saved to Reminders. If it cannot be saved, the box snaps back and the panel shows “Couldn’t update that task. Check Reminders and try again.” for 4 seconds.
- Click an event to open it in Calendar. If that fails, lazyNotch opens the Calendar app.
- Type in the **Add a task** field under the list and press <kbd>Return</kbd>. The field shows only when Reminders is allowed. Tasks go to the default list for new reminders in the Reminders app. If saving fails, a red hint reads “Couldn’t save the task. Check Reminders and try again.” until you type again.
- Put a date in the text and the phrase becomes the due date: “buy milk tomorrow 3pm” saves “buy milk” due tomorrow. A leading “at”, “on” or “by” before the date is dropped. A time also sets a reminder alarm at that time. While you type, a hint shows the parsed due date (**Today**, **Tomorrow**, or the day, plus the time). After you save a task due on another day, **Added for &lt;date&gt;** shows for 3 seconds.
- Choose **Move unfinished to tomorrow** to push open, dated reminders to tomorrow at the same time. It shows only when there are such reminders. Repeating reminders are never moved. Alarms shift by the same number of days. **Moved N to tomorrow** appears with **Undo** for 5 seconds, or **Moved N to tomorrow. Repeating ones stay.** when a dated repeating reminder was left where it is, and Undo restores the old dates. If the move fails, you see “Couldn’t move your tasks to tomorrow. Try again.”
- A **Join** button appears on an event that has a video-call link, from 10 minutes before it starts until it ends. lazyNotch takes the link from the event’s URL, then its location, then its notes.

<details class="more">
<summary>Details: Join links, timings and add-task parsing</summary>

- Join recognises only https links on zoom.us (and subdomains), meet.google.com, teams.microsoft.com, teams.live.com, whereby.com, around.co and webex.com (and subdomains).
- The task-failed message shows for 4 seconds, **Added for &lt;date&gt;** for 3 seconds and **Moved N to tomorrow** with **Undo** for 5 seconds.

</details>

### Focus

- **Start** begins a run. While one is going the button reads **Pause**, then **Resume**. <kbd>Space</kbd> is the shortcut for this button. While a session exists, **+ 5m** adds five minutes to the current run, running or paused, and **Reset** ends it.
- Reset shows **Focus reset** with **Undo** for 5 seconds. Undo restores the run if it has not ended.
- The defaults are a 25 minute focus and a 5 minute break. The length you pick is remembered.
- When a run ends, the Glass system sound plays, the next kind switches (focus to break, break to focus), and a finished focus run adds to today’s count.
- When the Mac goes to sleep, a running session pauses.

<details class="more">
<summary>Details: history and restore</summary>

- Sessions of at least 60 seconds are recorded to history when you pause or reset them. Shorter ones are not. History is kept for 90 days.
- If you quit and relaunch, a running or paused session is restored. If its end time passed while the app was closed, it is recorded as completed at its planned length, with no sound.

</details>

With **Hold finished-agent sounds during Focus** on, an interactive agent that finishes during a running focus session is held: no chime, no edge glow and no ear readout. Paused sessions and breaks do not hold new finishes, although a paused session keeps what it already held. Signal chimes are held too. Agents that need you and permission requests are never held. Agent wait reminders are dropped during a running session whatever the setting says. The setting has no effect on non-interactive sessions, which still sound.

### Notes

- Type in the card. Notes autosaves after each change, when you leave the page and when you quit.
- Press <span class="keys"><kbd>Cmd</kbd>+<kbd>Return</kbd></span> on a line to make it a Reminders task. Only the line’s text becomes the title, and the line gets a “→ ” marker at its start. The line shows a tick when that reminder is completed, and clicking the arrow opens the reminder in Reminders. A line that already starts with “→ ” or “⇢ ” is ignored if you capture it again.
- Press <span class="keys"><kbd>Shift</kbd>+<kbd>Cmd</kbd>+<kbd>Return</kbd></span> to send the line as a new Claude task through Dispatch. The line is marked with “⇢ ”. This needs Dispatch on and Claude Code installed.
- Without Reminders access, a task attempt says “Allow Reminders in Day › Today to make tasks.” If saving fails, it says “Couldn’t save the task. Check Reminders and try again.”
- If the notes file exists but cannot be read, the editor becomes read-only and shows “Couldn’t open your notes file. Changes aren’t being saved.” Nothing is overwritten.

<details class="more">
<summary>Details: notes files and autosave</summary>

- Notes autosaves 0.5 seconds after each change.
- The notes are one plain text file, `~/Library/Application Support/lazyNotch/planner-notes.md`. Links from lines to reminders are stored beside it in `planner-notes.links.json`.

</details>

## Settings {#settings}

Open **Settings › Extensions** and choose **Day settings**, which shows while Day is on.

| Setting | Default | What it does |
| --- | --- | --- |
| Show Focus in the notch | On | Shows your Focus timer beside the notch while it runs. |
| Hold finished-agent sounds during Focus | On | Finished agents stay quiet until your focus session ends. Needs Day on. |
| Focus length | 25 min | Chosen on the Focus page, not in Settings. Options are 15, 25, 45 and 60 minutes. |

## Permissions and network {#permissions}

Day asks for access only when you press a button, and it works with either permission alone.

| Permission | Where you grant it | What macOS shows |
| --- | --- | --- |
| Calendar <span class="perm">Requires permission: Calendar</span> | **Allow Calendar** | Full access. macOS shows “lazyNotch shows today’s events in Day. It never changes your calendar.” |
| Reminders <span class="perm">Requires permission: Reminders</span> | **Allow Reminders** under “Show your reminders as today’s tasks.” | Full access. macOS shows “lazyNotch shows, adds and completes your Reminders in Day.” |

If access was denied, Day says “Turn on Calendar access in System Settings → Privacy &amp; Security.” or the same for Reminders, with an **Open System Settings** action. Focus and Notes need no permission.

:::tip[Privacy]
Day makes no network requests. Notes stay in the file above, and focus counts and history stay in the app’s preferences. Calendar and reminders are read from the Mac and held in memory.
:::

## When it’s off {#when-its-off}

- The **Day** tab disappears.
- A running or paused Focus session ends silently: no completion sound and no history entry, as if it never started. While a session exists, the Day row in Extensions warns “A Focus session is running. Turning Day off ends it.”
- The calendar-change listener and any pending reloads stop. Turning Day on again resumes them.
- The Focus timer no longer shows in the notch, and Hold sounds stops holding.
- The **Focus &amp; next meeting** slot shows the usage ring instead, and lazyNotch does not read your calendar or reminders for it.
- Your notes, focus history and settings are kept, and nothing is deleted.

Day builds its calendar and reminder store the first time something needs it, so a Day that has never been on has not read anything.

## Related {#related}

- [Extensions overview](/lazynotch/docs/extensions/index.html)
- [Dispatch](/lazynotch/docs/extensions/dispatch.html), which sends a Notes line to an agent
- [Fleet and agents](/lazynotch/docs/fleet.html), where held finishes show
- [Keyboard and mouse](/lazynotch/docs/keyboard.html)
- [What lazyNotch reads and sends](/lazynotch/docs/privacy.html)
