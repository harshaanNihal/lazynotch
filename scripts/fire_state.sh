#!/bin/zsh
# fire_state.sh <state> [sessions=1] [first=1]
# Sends fake hook events to the running app's socket so a mascot state can be seen and captured.
# States: idle working compacting waiting question done error end
# Uses fake session ids (design-fake-1..N) and a fake cwd; "end" removes them again.
set -eu
state=${1:?usage: fire_state.sh <state> [sessions]}
count=${2:-1}
first=${3:-1}
sock=${NOTCHDECK_SOCKET:-"$HOME/Library/Application Support/Notchi/notchi.sock"}
[ -S "$sock" ] || { echo "socket not found: $sock (is the app running?)" >&2; exit 1; }

send() { # send <session-n> <event> <status> [tool] [tool_input_json]
  /usr/bin/python3 -I - "$sock" "$@" <<'PY'
import json, socket, sys
sock, n, event, status = sys.argv[1:5]
tool = sys.argv[5] if len(sys.argv) > 5 else None
tool_input = json.loads(sys.argv[6]) if len(sys.argv) > 6 else None
projects = ["notchi", "sample-frames", "project-a", "sample-agents", "handshake"]
payload = {
    "provider": "claude",
    "session_id": f"design-fake-{n}",
    "cwd": f"/Users/you/workspace/{projects[(int(n) - 1) % len(projects)]}",
    "event": event,
    "status": status,
    # Not interactive, so a fake PermissionRequest never holds a hook open waiting for an answer.
    "interactive": False,
}
if event == "UserPromptSubmit":
    payload["user_prompt"] = "tighten the notch edge and re-run the snapshot tests"
if tool:
    payload["tool"] = tool
    payload["tool_use_id"] = f"toolu_design_{n}_{event}"
if tool_input is not None:
    payload["tool_input"] = tool_input
s = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
s.connect(sock)
s.sendall(json.dumps(payload).encode())
s.shutdown(socket.SHUT_WR)
s.close()
PY
}

for n in $(seq $first $((first + count - 1))); do
  case $state in
    # A session that only started is not drawn; one that finished a turn rests as the idle creature (after its "done" readout).
    idle)       send $n SessionStart waiting_for_input
                send $n UserPromptSubmit processing
                send $n Stop waiting_for_input ;;
    working)    send $n UserPromptSubmit processing
                send $n PreToolUse running Edit '{"file_path":"/Users/you/workspace/notchi/notchi/notchi/NotchShape.swift"}' ;;
    compacting) send $n UserPromptSubmit processing; send $n PreCompact compacting ;;
    waiting)    send $n UserPromptSubmit processing
                send $n PermissionRequest waiting_for_input Bash '{"command":"xcodebuild test -scheme notchi"}' ;;
    question)   send $n UserPromptSubmit processing
                send $n PreToolUse running AskUserQuestion '{"questions":[{"question":"Ship the lattice ring or the tell-tale lamp?","header":"Mascot","options":[{"label":"Lattice"},{"label":"Lamp"}]}]}' ;;
    done)       send $n UserPromptSubmit processing
                send $n PreToolUse running Read '{"file_path":"/Users/you/workspace/notchi/DESIGN.md"}'
                send $n PostToolUse success Read
                sleep 0.3; send $n Stop waiting_for_input ;;
    error)      send $n UserPromptSubmit processing
                send $n PreToolUse running Bash '{"command":"xcodebuild -scheme notchi build"}'
                send $n PostToolUse error Bash
                send $n Stop waiting_for_input ;;  # error shows once the turn ends on the failure
    end)        send $n SessionEnd ended ;;
    *) echo "unknown state: $state" >&2; exit 2 ;;
  esac
done
