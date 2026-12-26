#!/bin/bash
# lazyNotch Hook - tells lazyNotch what Cursor's agent is doing. It only watches: nothing here blocks or approves.

# Cursor reads this reply, so it goes out before anything can fail. The event comes as the argument because
# the payload may be unreadable.
if [ "$1" = "beforeSubmitPrompt" ]; then
    echo '{"continue": true}'
else
    echo '{}'
fi
exec >/dev/null 2>&1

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

def text_or_none(value):
    return value if isinstance(value, str) and value else None

hook_event = input_data.get('hook_event_name', '')
session_id = text_or_none(input_data.get('conversation_id')) or text_or_none(input_data.get('session_id'))
if not session_id:
    sys.exit(0)

roots = input_data.get('workspace_roots')
cwd = text_or_none(input_data.get('cwd'))
if not cwd and isinstance(roots, list) and roots:
    cwd = text_or_none(roots[0])

if hook_event == 'stop' and input_data.get('status') == 'error':
    hook_event = 'stopFailure'

# Built field by field: the input and the environment both carry the user's email, which never leaves this script.
output = {
    'provider': 'cursor',
    'session_id': session_id,
    'cwd': cwd or '',
    'event': hook_event,
}

if hook_event == 'beforeSubmitPrompt':
    prompt = text_or_none(input_data.get('prompt'))
    if prompt:
        output['user_prompt'] = prompt
    attachments = input_data.get('attachments')
    if isinstance(attachments, list):
        output['has_attachments'] = any(isinstance(item, dict) and item.get('type') == 'file' for item in attachments)

tool = text_or_none(input_data.get('tool_name'))
if tool:
    output['tool'] = tool

tool_id = text_or_none(input_data.get('tool_use_id'))
if tool_id:
    output['tool_use_id'] = tool_id

# Bulky tool input (file contents, diffs) is cut; lazynotch only shows short fields, and reads command in full.
MAX_TOOL_INPUT_TEXT = 2000
UNTRIMMED_TOOL_INPUT_KEYS = ('command',)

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

tool_input = input_data.get('tool_input')
if isinstance(tool_input, dict) and tool_input:
    output['tool_input'] = trimmed_tool_input(tool_input)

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
