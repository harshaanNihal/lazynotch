---
title: "Your own scripts"
description: "Show a note in Fleet from a shell script, ask which agents need you from Shortcuts, and watch your own servers."
---

Your scripts can talk to lazyNotch: show a note in Fleet when a long job ends, or ask which agents wait for you.

## Show a note when a job ends {#signal}

1. Open **Settings › Extensions** and switch on **Agent tools**.
2. Save this as `notify.sh` in your project. It runs the command you give it, then posts a note:

   ```sh title="notify.sh"
   #!/bin/sh
   "$@"
   status=$?
   if [ "$status" -eq 0 ]; then title="Job finished"; level="info"
   else title="Job failed"; level="alert"
   fi
   printf '{"signal":{"title":"%s","level":"%s"}}' "$title" "$level" \
     | nc -U "$HOME/Library/Application Support/lazyNotch/lazynotch.sock"
   exit "$status"
   ```

3. Run it:

   ```sh title="Terminal"
   sh notify.sh npm test
   ```

4. When the command ends, a note with **Job finished** or **Job failed** appears at the top of Fleet. Close it with the cross.

While Agent tools is on, any program that runs as you can send these. The fields and limits are in [Agent tools](/lazynotch/docs/extensions/agent-tools.html).

## Ask from Shortcuts or Spotlight {#shortcuts}

lazyNotch adds actions to Apple's Shortcuts app.

| Action | What it does | Needs |
| --- | --- | --- |
| **Which agents need me** | Lists the sessions that wait for you | Nothing |
| **What's on today** | Summarizes events and open tasks | Day |
| **Add task to lazyNotch** | Adds a reminder | Day and Reminders access |
| **Start focus in lazyNotch** | Starts the focus timer | Day |
| **End focus in lazyNotch** | Resets the focus timer | Day |

## Watch a local server {#services}

Switch on [Local services](/lazynotch/docs/extensions/local-services.html) and add the URL of your dev server. lazyNotch checks it and shows a light.

## Let Claude Code do it {#mcp}

[Agent tools](/lazynotch/docs/extensions/agent-tools.html#how-to-use-it) also gives Claude Code tools to post a note or add a reminder.
