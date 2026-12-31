#!/bin/bash
# lazyNotch Hook - tells lazyNotch what Gemini CLI or Copilot CLI is doing. Run as: <agent> <event>
# Copilot CLI takes a yes or no from here. Gemini CLI doesn't let a hook allow anything, so its waits are only shown.
# It always exits 0: Copilot CLI can read a failing hook as a no.

# Gemini CLI reads the reply as JSON, so it goes out before anything can fail.
[ "$1" = "gemini" ] && echo '{}'

SOCKET_PATH="$HOME/Library/Application Support/lazyNotch/lazynotch.sock"

[ -S "$SOCKET_PATH" ] && [ -O "$SOCKET_PATH" ] || exit 0
export LAZYNOTCH_SOCKET_PATH="$SOCKET_PATH"

/usr/bin/python3 -I -c "
import fcntl
import json
import os
import socket
import subprocess
import sys
import time

agent, hook_event = sys.argv[1], sys.argv[2]

try:
    input_data = json.load(sys.stdin)
except:
    sys.exit(0)

def first(*keys):
    # Copilot CLI names the same field in two ways, depending on the event.
    for key in keys:
        if input_data.get(key):
            return input_data[key]
    return None

session_id = first('session_id', 'sessionId')
if not isinstance(session_id, str):
    sys.exit(0)

EVENTS = {
    'BeforeAgent': 'UserPromptSubmit',
    'AfterAgent': 'Stop',
    'BeforeTool': 'PreToolUse',
    'AfterTool': 'PostToolUse',
    'Notification': 'Waiting',
}
event = EVENTS.get(hook_event, hook_event)

TOOLS = {
    'run_shell_command': 'Bash', 'read_file': 'Read', 'read_many_files': 'Read', 'write_file': 'Write', 'replace': 'Edit',
    'grep_search': 'Grep', 'search_file_content': 'Grep', 'google_web_search': 'WebSearch', 'ask_user': 'AskUserQuestion',
    'bash': 'Bash', 'view': 'Read', 'create': 'Write', 'edit': 'Edit', 'apply_patch': 'Edit', 'grep': 'Grep', 'glob': 'Glob',
    'web_fetch': 'WebFetch', 'web_search': 'WebSearch', 'task': 'Task',
}
INPUT_KEYS = {'path': 'file_path', 'old_str': 'old_string', 'new_str': 'new_string', 'file_text': 'content'}
FILE_TOOLS = ('Read', 'Write', 'Edit')
MAX_TEXT = 2000

tool = first('tool_name', 'toolName')
tool = TOOLS.get(tool, tool)
tool_input = first('tool_input', 'toolInput')
tool_input = dict(tool_input) if isinstance(tool_input, dict) else {}

if event == 'Waiting':
    # The agent has opened its own prompt. A question already came with its tool, and other notices are no waits.
    details = input_data.get('details')
    details = details if isinstance(details, dict) else {}
    kind = first('notification_type')
    if kind not in ('ToolPermission', 'permission_prompt') or details.get('type') == 'ask_user':
        sys.exit(0)
    if details.get('type') == 'exec' and isinstance(details.get('command'), str):
        tool, tool_input = 'Bash', {'command': details['command']}
    elif details.get('type') == 'edit' and isinstance(details.get('filePath'), str):
        tool, tool_input = 'Edit', {'file_path': details['filePath']}
    else:
        tool, tool_input = None, {'justification': str(details.get('title') or first('message') or '')}

def trimmed(key, value):
    # The command is what the user approves, so it is never cut.
    return value[:MAX_TEXT] if isinstance(value, str) and key != 'command' else value

if tool in FILE_TOOLS:
    tool_input = {INPUT_KEYS.get(key, key): value for key, value in tool_input.items()}

diff = tool_input.pop('diff', None)
if tool == 'Edit' and isinstance(diff, str):
    # Copilot CLI asks with a diff; the card shows its removed and added lines.
    body = [line for line in diff.splitlines() if not line.startswith(('---', '+++'))]
    tool_input['old_string'] = '\n'.join(line[1:] for line in body if line.startswith('-'))
    tool_input['new_string'] = '\n'.join(line[1:] for line in body if line.startswith('+'))

# Copilot CLI's question is a form: its message, and the choices when it has a single field.
if tool == 'AskUserQuestion' and isinstance(tool_input.get('message'), str):
    fields = (tool_input.get('requestedSchema') or {}).get('properties') or {}
    choices = next(iter(fields.values())).get('enum') if len(fields) == 1 else None
    tool_input = {'questions': [{
        'question': tool_input['message'],
        'options': [{'label': str(choice)} for choice in choices or []],
    }]}

output = {
    'provider': agent,
    'session_id': session_id,
    'cwd': first('cwd') or '',
    'event': event,
}
if tool:
    output['tool'] = tool
if tool_input:
    output['tool_input'] = {key: trimmed(key, value) for key, value in tool_input.items()}
if first('tool_use_id'):
    output['tool_use_id'] = first('tool_use_id')
if event == 'UserPromptSubmit' and isinstance(first('prompt'), str):
    output['user_prompt'] = first('prompt')
if event == 'Stop' and isinstance(first('prompt_response'), str):
    output['last_assistant_message'] = first('prompt_response')[:MAX_TEXT]

# Neither agent runs a hook when the user cancels, but both write it to their session file. The app takes a finished
# turn's reply from the event only when no file is named, so Stop leaves it out.
transcript = first('transcript_path') if agent == 'gemini' else os.path.expanduser(f'~/.copilot/session-state/{session_id}/events.jsonl')
if event != 'Stop' and isinstance(transcript, str) and os.path.isfile(transcript):
    output['transcript_path'] = transcript

if os.environ.get('HERDR_PANE_ID'):
    output['herdr_pane_id'] = os.environ['HERDR_PANE_ID']
terminal = {
    name: os.environ[name]
    for name in (
        'TERM_PROGRAM', 'TMUX', 'TMUX_PANE', 'ITERM_SESSION_ID', 'KITTY_WINDOW_ID', 'KITTY_LISTEN_ON',
        'WEZTERM_PANE', 'WEZTERM_UNIX_SOCKET',
    )
    if os.environ.get(name)
}

def agent_processes():
    # The agent's own process and any launcher above it with the same name, nearest first.
    try:
        listing = subprocess.check_output(['/bin/ps', '-axo', 'pid=,ppid=,tty=,command='], text=True, errors='replace', timeout=3)
    except Exception:
        return []
    table = {}
    for line in listing.splitlines():
        parts = line.split(None, 3)
        if len(parts) == 4 and parts[0].isdigit() and parts[1].isdigit():
            table[int(parts[0])] = (int(parts[1]), parts[2], parts[3].split())
    found = []
    pid = os.getppid()
    for _ in range(10):
        if pid not in table:
            break
        parent, tty, words = table[pid]
        # The program, or node and the program. Never the words after it: they may be a prompt.
        if any(os.path.basename(word) in (agent, agent + '.js') for word in [word for word in words if word[0] != '-'][:2]):
            found.append((pid, tty, words))
        elif found:
            break
        pid = parent
    return found

held = False
if event in ('SessionStart', 'UserPromptSubmit', 'PermissionRequest'):
    processes = agent_processes()
    words = [word for _, _, words in processes for word in words]
    headless = any(word in ('-p', '--prompt') or word.startswith('--prompt=') for word in words)
    output['interactive'] = not headless
    if processes:
        output['process_id'] = processes[-1][0]
        if terminal.get('TERM_PROGRAM') == 'Apple_Terminal' and processes[-1][1].startswith('ttys'):
            terminal['NOTCHDECK_TTY'] = '/dev/' + processes[-1][1]
    if event == 'PermissionRequest':
        # Copilot CLI runs this hook even when it would not have asked.
        allows_all = any(word in ('--allow-all', '--allow-all-tools', '--yolo', '--autopilot') for word in words) \
            or os.environ.get('COPILOT_ALLOW_ALL', '').strip().lower() in ('true', '1', 'yes', 'on', 'y')
        # Without the process a run with nobody there can't be ruled out, and holding it would stall it.
        held = agent == 'copilot' and bool(processes) and not headless and not allows_all
        # Its PreToolUse already told lazyNotch about the tool.
        if not held:
            sys.exit(0)
if terminal:
    output['terminal'] = terminal

def take_turn(alone, until):
    # Copilot CLI asks about several tools at once, and lazyNotch shows one card a session. So requests take turns, and a
    # tool event is dropped while one is open, because it would take the card down. The lock is on the session's own
    # folder: it leaves no file behind and ends with this process.
    try:
        folder = os.open(os.path.dirname(output['transcript_path']), os.O_RDONLY)
    except Exception:
        return True
    while True:
        try:
            fcntl.flock(folder, (fcntl.LOCK_EX if alone else fcntl.LOCK_SH) | fcntl.LOCK_NB)
            return True
        except OSError:
            if time.monotonic() > until:
                return False
            time.sleep(0.05)

def say_where():
    # Copilot CLI shows no prompt of its own until this hook ends, so its terminal says where the question is.
    print(json.dumps({'type': 'progress', 'message': 'Answer in lazyNotch, or wait to answer here.', 'temporary': True}), flush=True)

# Longer than lazyNotch holds a request (HookInteractionRequest), shorter than the hook's own limit.
HOLD = 125
started = time.monotonic()
if held:
    if not take_turn(True, started):
        say_where()
        if not take_turn(True, started + HOLD - 10):
            sys.exit(0)
elif agent == 'copilot' and event in ('PreToolUse', 'PostToolUse') and not take_turn(False, started):
    sys.exit(0)

try:
    sock = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
    sock.settimeout(1)
    sock.connect(os.environ['LAZYNOTCH_SOCKET_PATH'])
    sock.sendall(json.dumps(output).encode())
    if held:
        sock.shutdown(socket.SHUT_WR)
        say_where()
        sock.settimeout(started + HOLD - time.monotonic())
        answer = b''
        while True:
            chunk = sock.recv(4096)
            if not chunk:
                break
            answer += chunk
        if answer:
            decision = json.loads(answer)['hookSpecificOutput']['decision']
            print(json.dumps({key: decision[key] for key in ('behavior', 'message') if key in decision}), flush=True)
    sock.close()
except:
    pass
" "$1" "$2"

exit 0
