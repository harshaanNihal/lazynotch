#!/bin/zsh
# capture_live.sh — rebuild nothing; run this branch's Debug build, fire fake states, capture, restore the installed app.
# Collapsed: every state with 1/3/5 sessions. Panel: fleet, usage, settings, day with 3 mixed sessions.
set -u
cd "$(dirname "$0")/.."
APP=$PWD/build/Build/Products/Debug/notchi.app
OUT=${1:-/tmp/notchdeck-shots}
mkdir -p $OUT
pkill -f "NotchDeck.app/Contents/MacOS"; sleep 2
launch() {
  pkill -f "Debug/notchi.app/Contents/MacOS"; sleep 1.5
  if [ -n "${1:-}" ]; then open -n --env CLAUDE_CONFIG_DIR="$HOME/.claude-personal" --env NOTCHDECK_OPEN=$1 -a "$APP"
  else open -n --env CLAUDE_CONFIG_DIR="$HOME/.claude-personal" -a "$APP"; fi
  sleep 5
}
launch
for st in idle working compacting waiting question done error; do for n in 1 3 5; do
  scripts/fire_state.sh $st 1; [ $n -gt 1 ] && scripts/fire_state.sh working $((n-1)) 2
  sleep 1.2; screencapture -x -R0,0,1512,420 $OUT/collapsed-$st-$n.png; scripts/fire_state.sh end 5; sleep 0.8
done; done
for page in fleet usage settings day rewrite dispatch; do
  launch $page
  scripts/fire_state.sh working 1 1; scripts/fire_state.sh waiting 1 2; scripts/fire_state.sh done 1 3; sleep 3
  screencapture -x -R456,0,600,520 $OUT/expanded-$page.png
  scripts/fire_state.sh end 5
done
pkill -f "Debug/notchi.app/Contents/MacOS"; sleep 2
open --env CLAUDE_CONFIG_DIR="$HOME/.claude-personal" -a /Applications/NotchDeck.app
