// lazyNotch's plugin for OpenCode: shows its sessions in the notch and passes your answers back.
// lazyNotch writes this file when you switch OpenCode on, and removes it when you switch it off.
import { execFileSync } from "node:child_process"
import { statSync } from "node:fs"
import { connect } from "node:net"
import { basename } from "node:path"

const SOCKET_PATH="$HOME/Library/Application Support/lazyNotch/lazynotch.sock"
const socketPath = SOCKET_PATH.replace("$HOME", process.env.HOME ?? "")

const TOOLS = {
  bash: "Bash", read: "Read", write: "Write", edit: "Edit", patch: "Edit", apply_patch: "Edit", grep: "Grep", glob: "Glob",
  webfetch: "WebFetch", websearch: "WebSearch", task: "Task", todowrite: "TodoWrite", question: "AskUserQuestion",
}
const TERMINAL_KEYS = [
  "TERM_PROGRAM", "TMUX", "TMUX_PANE", "ITERM_SESSION_ID", "KITTY_WINDOW_ID", "KITTY_LISTEN_ON", "WEZTERM_PANE", "WEZTERM_UNIX_SOCKET",
]
// What lazyNotch sends for a plain No. Only a reason the user typed goes to OpenCode, where a message lets the agent carry on.
const PLAIN_DENIAL = "User denied this action."
const MAX_TEXT = 2000

const psField = (field, pid) => {
  try {
    return execFileSync("/bin/ps", ["-o", `${field}=`, "-p", String(pid)], { encoding: "utf8", timeout: 1000 }).trim()
  } catch {
    return ""
  }
}
const isOpenCode = (command) => command.split(/\s+/).slice(0, 2).some((word) => basename(word) === "opencode")

/** A restarted lazyNotch makes a new socket file, with a new number. */
const socketNumber = () => {
  try {
    return statSync(socketPath).ino
  } catch {}
}

/** Sends one event. `done` gets lazyNotch's answer, or "" when there is none. */
const send = (event, done) => {
  let answer = ""
  let socket
  try {
    if (statSync(socketPath).uid !== process.getuid()) return done("")
    socket = connect(socketPath)
  } catch {
    return done("") // lazyNotch isn't running
  }
  socket.setEncoding("utf8")
  socket.on("data", (chunk) => (answer += chunk))
  socket.on("error", () => {})
  socket.on("close", () => done(answer))
  socket.end(JSON.stringify(event))
  return socket
}

/** Sends events one after another: a tool call that overtook its own request would take the request's card down. */
let told = Promise.resolve()
const tell = (event) => {
  told = told.then(
    () =>
      new Promise((done) => {
        const socket = send(event, done)
        socket?.setTimeout(1000, () => socket.destroy())
        socket?.unref?.()
      }),
  )
}

/** OpenCode's `filePath` as `file_path`, with long text cut. A command stays whole, because it is what you approve. */
const input = (args) =>
  Object.fromEntries(
    Object.entries(args ?? {}).map(([key, value]) => [
      key.replace(/[A-Z]/g, (letter) => `_${letter.toLowerCase()}`),
      typeof value === "string" && key !== "command" ? value.slice(0, MAX_TEXT) : value,
    ]),
  )

export const LazyNotch = async ({ client, directory }) => {
  const command = psField("command", process.pid)
  // Started through npm, OpenCode is a child of a launcher with the same name; the list knows the launcher.
  const pid = isOpenCode(psField("command", process.ppid)) ? process.ppid : process.pid
  // `opencode run` has nobody at the prompt and turns requests down by itself.
  const interactive = !command.split(/\s+/).slice(1, 3).includes("run")
  const terminal = Object.fromEntries(TERMINAL_KEYS.filter((key) => process.env[key]).map((key) => [key, process.env[key]]))
  if (terminal.TERM_PROGRAM === "Apple_Terminal") {
    const tty = psField("tty", process.pid)
    if (tty.startsWith("ttys")) terminal.NOTCHDECK_TTY = `/dev/${tty}`
  }

  const parents = new Map() // a helper's session -> the session that started it
  const calls = new Map() // running tool calls, by id
  // A session's requests, oldest first. The notch shows one card a session, so only the first is asked, and tool events
  // are kept back meanwhile: tools run side by side here, and lazyNotch reads one as a sign that the request is over.
  const waiting = new Map()
  const failed = new Set()

  const rootOf = (sessionID) => {
    while (parents.has(sessionID)) sessionID = parents.get(sessionID)
    return sessionID
  }

  const event = (name, sessionID, fields = {}) => {
    const root = rootOf(sessionID)
    return {
      provider: "opencode",
      session_id: root,
      cwd: directory,
      event: name,
      process_id: pid,
      interactive,
      ...(process.env.HERDR_PANE_ID && { herdr_pane_id: process.env.HERDR_PANE_ID }),
      ...(Object.keys(terminal).length && { terminal }),
      ...(root !== sessionID && { agent_id: sessionID }),
      ...fields,
    }
  }

  const post = (url, requestID, body) =>
    client._client
      .post({ url, path: { requestID }, body, headers: { "Content-Type": "application/json" } })
      .catch(() => {}) // already answered in OpenCode

  /** Asks in the notch while OpenCode shows its own prompt. The first answer wins. */
  const ask = (request, fields, reply) => {
    if (!interactive) return
    const root = rootOf(request.sessionID)
    if (!waiting.has(root)) waiting.set(root, Object.assign([], { held: [] }))
    const queue = waiting.get(root)
    queue.push({ id: request.id, fields, reply, sessionID: request.sessionID })
    // The first one isn't being asked if lazyNotch was away or stopped waiting, so this is its second chance.
    if (!queue[0].isAsked) askNext(queue)
  }

  const askNext = (queue) => {
    const entry = queue[0]
    if (!entry) return queue.held.splice(0).forEach(tell)
    entry.isAsked = true
    entry.askedAt = socketNumber()
    told.then(() => {
      if (queue[0] !== entry) return
      entry.socket = send(event("PermissionRequest", entry.sessionID, entry.fields), (answer) => {
        entry.isAsked = false
        if (queue[0] !== entry) return // answered in OpenCode
        if (!answer) return askAfterRestart(queue, entry) // lazyNotch stopped waiting, or quit
        queue.shift()
        try {
          entry.reply(JSON.parse(answer).hookSpecificOutput.decision)
        } catch {}
        askNext(queue)
      })
    })
  }

  /** Asks once more when lazyNotch comes back, so that a request survives its restart. */
  const askAfterRestart = (queue, entry) => {
    clearTimeout(entry.timer) // a later request can ask this one again and start a second wait
    entry.timer = setTimeout(() => {
      if (queue[0] !== entry || entry.isAsked) return
      const number = socketNumber()
      number && number !== entry.askedAt ? askNext(queue) : askAfterRestart(queue, entry)
    }, 3000)
    entry.timer.unref?.()
  }

  const tellTool = (toolEvent) => {
    const queue = waiting.get(toolEvent.session_id)
    queue?.length ? queue.held.push(toolEvent) : tell(toolEvent)
  }

  const askPermission = (request) => {
    const { permission, patterns = [], metadata = {}, always = [] } = request
    const call = calls.get(request.tool?.callID)
    let tool = TOOLS[permission] ?? permission
    let toolInput = { description: patterns.join(", ") }
    if (permission === "bash") {
      toolInput = { command: metadata.command ?? call?.input.command ?? patterns.join(" && ") }
    } else if (permission === "edit") {
      tool = call?.tool ?? tool
      // Every file is named, so nothing is approved unseen.
      const path = patterns.length > 1 ? patterns.join(", ") : (call?.input.file_path ?? metadata.filepath ?? patterns[0])
      toolInput = { ...call?.input, file_path: path }
    } else if (permission === "external_directory") {
      tool = "Folder access"
    } else if (call && TOOLS[permission] === call.tool) {
      toolInput = call.input
    }
    const rules = always.map((pattern) => ({ toolName: tool, ruleContent: pattern }))
    ask(
      request,
      {
        tool,
        tool_input: toolInput,
        ...(rules.length && { permission_suggestions: [{ type: "addRules", behavior: "allow", rules, destination: "session" }] }),
      },
      ({ behavior, message, updatedPermissions }) => {
        const url = "/permission/{requestID}/reply"
        if (behavior === "allow") return post(url, request.id, { reply: updatedPermissions ? "always" : "once" })
        if (behavior === "deny") {
          return post(url, request.id, { reply: "reject", ...(message && message !== PLAIN_DENIAL && { message }) })
        }
      },
    )
  }

  const askQuestions = (request) =>
    ask(request, { tool: "AskUserQuestion", tool_input: { questions: request.questions } }, ({ behavior, updatedInput }) => {
      if (behavior !== "allow") return post("/question/{requestID}/reject", request.id)
      const answers = request.questions.map(({ question }) => [updatedInput.answers[question]].filter(Boolean))
      return post("/question/{requestID}/reply", request.id, { answers })
    })

  /** Answered in OpenCode, so the card in the notch goes away. */
  const settle = ({ sessionID, requestID }) => {
    const queue = waiting.get(rootOf(sessionID)) ?? []
    const index = queue.findIndex((entry) => entry.id === requestID)
    if (index < 0) return
    const [entry] = queue.splice(index, 1)
    if (index > 0) return // never shown
    entry.socket?.destroy()
    tell(event("Answered", sessionID))
    askNext(queue)
  }

  /** A session that stopped or was deleted asks nothing any more. */
  const settleAll = (sessionID) =>
    (waiting.get(rootOf(sessionID)) ?? [])
      .filter((entry) => entry.sessionID === sessionID)
      .forEach((entry) => settle({ sessionID, requestID: entry.id }))

  const lastReply = async (sessionID) => {
    try {
      const { data } = await client.session.messages({ path: { id: sessionID } })
      const reply = data.findLast((message) => message.info.role === "assistant")
      return reply.parts.filter((part) => part.type === "text").map((part) => part.text).join("\n").slice(0, MAX_TEXT)
    } catch {
      return ""
    }
  }

  return {
    "chat.message": async ({ sessionID }, { parts }) => {
      if (parents.has(sessionID)) return
      const text = parts.filter((part) => part.type === "text" && !part.synthetic).map((part) => part.text).join("\n")
      tell(event("UserPromptSubmit", sessionID, { user_prompt: text, has_attachments: parts.some((part) => part.type === "file") }))
    },
    "tool.execute.before": async ({ tool, sessionID, callID }, { args }) => {
      const call = { tool: TOOLS[tool] ?? tool, input: input(args) }
      calls.set(callID, call)
      if (tool !== "question") tellTool(event("PreToolUse", sessionID, { tool: call.tool, tool_use_id: callID, tool_input: call.input }))
    },
    "tool.execute.after": async ({ tool, sessionID, callID }) => {
      const call = calls.get(callID)
      calls.delete(callID)
      tellTool(event("PostToolUse", sessionID, { tool: TOOLS[tool] ?? tool, tool_use_id: callID, tool_input: call?.input }))
    },
    event: async ({ event: { type, properties } }) => {
      switch (type) {
        case "session.created":
        case "session.updated":
          if (properties.info.parentID) parents.set(properties.info.id, properties.info.parentID)
          break
        case "permission.asked":
          askPermission(properties)
          break
        case "question.asked":
          askQuestions(properties)
          break
        case "permission.replied":
        case "question.replied":
        case "question.rejected":
          settle(properties)
          break
        case "session.error":
          // Stopping a turn yourself is not a failure.
          if (properties.error?.name !== "MessageAbortedError") failed.add(properties.sessionID)
          break
        case "session.idle": {
          const { sessionID } = properties
          settleAll(sessionID)
          if (parents.has(sessionID)) {
            tell(event("SubagentStop", sessionID))
            break
          }
          const name = failed.delete(sessionID) ? "StopFailure" : "Stop"
          tell(event(name, sessionID, { last_assistant_message: await lastReply(sessionID) }))
          break
        }
        case "session.deleted":
          settleAll(properties.info.id)
          tell(event(parents.has(properties.info.id) ? "SubagentStop" : "SessionEnd", properties.info.id))
          break
      }
    },
  }
}
