---
title: "Build a plugin"
description: "Make a small tool for the notch in JavaScript, and see what it can and can’t do."
---

Make a small tool for the notch in JavaScript, and see what it can and can’t do.

<dl class="glance">
<div><dt>What you write</dt><dd>One <code>plugin.json</code> and one <code>main.js</code>.</dd></div>
<div><dt>Rebuild</dt><dd>Not needed. lazyNotch draws what your code returns, in every theme.</dd></div>
<div><dt>What you need</dt><dd>lazyNotch, and its command from <strong>Settings › General</strong>.</dd></div>
<div><dt>Easy to miss</dt><dd>A plugin runs for a moment and then ends. What it must remember goes in <code>state</code>.</dd></div>
</dl>

## The path {#path}

```sh title="Terminal"
lazynotch plugin new my-tool
lazynotch plugin check my-tool
lazynotch plugin add ./my-tool
```

1. `new` writes both files in a new folder.
2. `check` reads them, runs `main.js` once and prints what it shows.
3. `add` lists what the plugin may do and asks you first. Its card is then on the **Tools** page.
4. After a change, run `add ./my-tool` again. A plugin whose files changed stays off until you do.

You can also browse the store, add a folder, switch a plugin off or remove it in **Settings › Extensions**.

## plugin.json {#manifest}

| Field | What it is |
| --- | --- |
| `format` | `1` |
| `id` | Small letters, digits and dashes. Up to 40. |
| `name`, `about` | Shown to people. Up to 30 and 120 characters. |
| `version`, `author`, `licence` | All needed. |
| `symbol` | The name of an SF Symbol. Optional. |
| `sites` | The websites it may read, by exact name, such as `api.example.com`. Up to 5. |
| `reminders` | `true` lets it show a short line beside the notch and run while the panel is closed. |

## main.js {#code}

Write one function, `update(event)`. It returns an object:

| Key | What it does |
| --- | --- |
| `show` | A list of things to draw, up to 30. |
| `state` | An object to remember, up to 64 KB. You get it back as `event.state`. |
| `again` | Minutes until it wants to run again. Without `reminders`, that happens the next time the Tools page opens. |
| `say` | Up to 40 characters beside the notch. Needs `reminders`. |

Things to draw:

| Item | Looks like |
| --- | --- |
| `{ text: "7° Clear", style: "big" }` | A line of text. `style` is `big`, `note` or left out. |
| `{ row: "Friday", value: "4° to 8°", symbol: "cloud" }` | A name on the left, a value on the right. |
| `{ button: "Clear", id: "clear" }` | Runs `update` with `event.kind` `press` and that `id`. |
| `{ field: "Your town", id: "town" }` | Runs `update` with `event.kind` `enter`, that `id` and the text in `event.value`. |

`event.kind` is `open` when the page opens and `timer` in the background. `event.now` is the time in milliseconds, `event.locale` the language, and `event.metric` is true where people use kilometres.

`get("https://api.example.com/…")` returns a page’s text at once, or throws an error. Only the names in `sites` work, over https.

## What it can’t do {#limits}

- Each run is a process of its own, inside macOS’s sandbox. It can’t open your files, reach the network itself or start programs.
- lazyNotch fetches pages for it: 8 in one run, 1 MB each, without cookies.
- A run ends after 20 seconds, 3 seconds of processor time or 200 MB of memory. The notch keeps working.
- What someone types into a plugin can be sent to its `sites`. That is why lazyNotch names them before you add it.

## Share it {#share}

Plugins live in the [store](https://github.com/harshaanNihal/lazynotch-store), as themes do. Copy your folder into its `plugins/` and open a pull request. The folder has the plugin’s `id` as its name and holds `plugin.json`, `main.js` and, if you like, a `README.md`.

A person reads the code of every pull request. A change needs a higher `version`, written like `1.0.1`.

Once it is merged, anyone can add it:

```sh title="Terminal"
lazynotch plugin search
lazynotch plugin add weather
lazynotch plugin update
```

lazyNotch checks each file’s fingerprint against the reviewed one. An update that wants another site, or reminders, asks again first.
