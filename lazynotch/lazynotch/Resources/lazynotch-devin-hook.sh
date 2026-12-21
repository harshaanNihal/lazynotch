#!/bin/bash

SOCKET_PATH="$HOME/Library/Application Support/lazyNotch/lazynotch.sock"

[ -S "$SOCKET_PATH" ] && [ -O "$SOCKET_PATH" ] || exit 0
export LAZYNOTCH_SOCKET_PATH="$SOCKET_PATH"

/usr/bin/python3 -I -c "
import json
import os
import socket
import sys

try:
    input_data = json.load(sys.stdin)
except:
    sys.exit(0)

hook_event = input_data.get('hook_event_name', '')

cwd = os.environ.get('DEVIN_PROJECT_DIR') or input_data.get('cwd') or os.getcwd()

output = {
    'provider': 'devin',
    'session_id': input_data.get('session_id', ''),
    'cwd': cwd,
    'event': hook_event,
}

# Only these events read the process table; every other event skips ps and the subprocess import.
PROCESS_CONTEXT_EVENTS = ('SessionStart', 'UserPromptSubmit')
PRINT_MODE_FLAGS = ('-p', '--print')
# Print-mode detection depends on this read, so allow a loaded machine time to answer; a timeout
# would count a headless agent as interactive.
PROCESS_TABLE_TIMEOUT_SECONDS = 3
# Bulky tool input (file contents, diffs) is cut; lazynotch only shows short fields, and reads command in full.
MAX_TOOL_INPUT_TEXT = 2000
UNTRIMMED_TOOL_INPUT_KEYS = ('command',)
WHOLE_TOOL_INPUT_TOOLS = ('AskUserQuestion',)

def process_table():
    import subprocess
    try:
        ps_output = subprocess.check_output(
            ['/bin/ps', '-axo', 'pid=,ppid=,command='],
            text=True,
            timeout=PROCESS_TABLE_TIMEOUT_SECONDS,
        )
    except Exception:
        return {}

    table = {}
    for line in ps_output.splitlines():
        parts = line.strip().split(None, 2)
        if len(parts) < 3 or not parts[0].isdigit() or not parts[1].isdigit():
            continue

        tokens = parts[2].split()
        argv0 = os.path.basename(tokens[0]).lower() if tokens else ''
        table[int(parts[0])] = {
            'ppid': int(parts[1]),
            'argv0': argv0,
            'tokens': tokens,
        }

    return table

def is_interactive(processes):
    # The hook shell's parent and grandparent: the agent, or a shell it wrapped the hook in.
    hook_shell = processes.get(os.getppid())
    pid = hook_shell['ppid'] if hook_shell else None
    for _ in range(2):
        info = processes.get(pid)
        if info is None:
            break
        if any(token in PRINT_MODE_FLAGS for token in info['tokens']):
            return False
        pid = info['ppid']
    return True

def devin_process_id(processes):
    pid = os.getppid()
    visited = set()

    for _ in range(8):
        if pid in visited:
            break

        visited.add(pid)
        info = processes.get(pid)
        if info is None:
            break

        if info['argv0'] == 'devin':
            return pid

        if info['ppid'] <= 1 or info['ppid'] == pid:
            break

        pid = info['ppid']

    return None

if hook_event in PROCESS_CONTEXT_EVENTS:
    processes = process_table()
    output['interactive'] = is_interactive(processes)
    process_id = devin_process_id(processes)
    if process_id:
        output['devin_process_id'] = process_id

# The Herdr pane this agent runs in, so a click in the notch can focus that exact pane.
herdr_pane_id = os.environ.get('HERDR_PANE_ID')
if herdr_pane_id:
    output['herdr_pane_id'] = herdr_pane_id

terminal = {
    key: value
    for key, value in (
        (name, os.environ.get(name))
        for name in (
            'TERM_PROGRAM',
            'TMUX',
            'TMUX_PANE',
            'ITERM_SESSION_ID',
            'KITTY_WINDOW_ID',
            'KITTY_LISTEN_ON',
            'WEZTERM_PANE',
            'WEZTERM_UNIX_SOCKET',
        )
    )
    if value
}
if terminal.get('TERM_PROGRAM') == 'Apple_Terminal':
    # Terminal.app has no per-tab env id, so record the tty of the shell that launched this hook.
    try:
        import subprocess
        tty_name = subprocess.check_output(
            ['ps', '-o', 'tty=', '-p', str(os.getppid())], text=True, timeout=1
        ).strip()
        if tty_name.startswith('ttys'):
            terminal['NOTCHDECK_TTY'] = '/dev/' + tty_name
    except Exception:
        pass
if terminal:
    output['terminal'] = terminal

if hook_event == 'UserPromptSubmit':
    prompt = input_data.get('prompt', '')
    if prompt:
        output['user_prompt'] = prompt

if hook_event == 'Stop':
    reply = input_data.get('last_assistant_message', '')
    if isinstance(reply, str) and reply:
        output['last_assistant_message'] = reply

tool = input_data.get('tool_name', '')
if tool:
    output['tool'] = tool

tool_id = input_data.get('tool_use_id', '')
if tool_id:
    output['tool_use_id'] = tool_id

def trimmed_tool_input(value):
    if isinstance(value, str):
        return value[:MAX_TOOL_INPUT_TEXT]
    if isinstance(value, list):
        return [trimmed_tool_input(item) for item in value]
    if isinstance(value, dict):
        return {
            key: item if key in UNTRIMMED_TOOL_INPUT_KEYS else trimmed_tool_input(item)
            for key, item in value.items()
        }
    return value

tool_input = input_data.get('tool_input', {})
if tool_input:
    # Question cards are parsed from the input, so those stay whole.
    if tool not in WHOLE_TOOL_INPUT_TOOLS:
        tool_input = trimmed_tool_input(tool_input)
    output['tool_input'] = tool_input

# The result only names the helper in text, like: Background subagent started with agent_id=5dd889ff.
if hook_event == 'PostToolUse' and tool == 'run_subagent':
    import re
    tool_response = input_data.get('tool_response')
    result = tool_response.get('output') if isinstance(tool_response, dict) else None
    started = re.search('agent_id=([0-9A-Za-z-]+)', result) if isinstance(result, str) else None
    if started:
        output['spawned_agent_id'] = started.group(1)

try:
    sock = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
    sock.settimeout(1)
    sock.connect(os.environ['LAZYNOTCH_SOCKET_PATH'])
    sock.sendall(json.dumps(output).encode())
    sock.close()
except:
    pass
"

exit 0
