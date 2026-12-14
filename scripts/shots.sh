#!/bin/zsh
# shots.sh [--only <word>]... [--out <dir>] — capture the themed screenshot library from the Debug build.
# Usage: scripts/shots.sh                 all captures into <main checkout>/design/shots
#        scripts/shots.sh --only night    only captures whose theme/surface name contains "night"
#        scripts/shots.sh --out <dir>     write to another root (e.g. per-branch "after" sets)
# It takes over the screen, backs up the user's defaults, and restores them and the installed app on exit.
[ -z "${SHOTS_CAFFEINATED:-}" ] && SHOTS_CAFFEINATED=1 exec caffeinate -d "${0:A}" "$@"

ONLY=()
OUT=""
while (( $# )); do
  case $1 in
    --only) ONLY+=("${2:?--only needs a word}"); shift 2 ;;
    --out) OUT=${2:?--out needs a directory}; OUT=${OUT:a}; shift 2 ;;
    -h|--help) sed -n 2,5p "${0:A}"; exit 0 ;;
    *) echo "unknown argument: $1" >&2; exit 2 ;;
  esac
done
cd "$(dirname "${0:A}")/.."
ROOT=$PWD
# Captures run against a private capture socket (the app gets NOTCHDECK_CAPTURE=1), so the owner's agents never show up.
export NOTCHDECK_SOCKET="$HOME/Library/Application Support/Notchi/capture.sock"
APP=$ROOT/build/Build/Products/Debug/notchi.app
# Default root is the main checkout, so captures survive deleting a worktree.
[[ -n $OUT ]] || OUT=$(cd "$(git rev-parse --git-common-dir)/.." && pwd)/design/shots
[[ -d $APP ]] || { echo "missing $APP (build the Debug app first)" >&2; exit 1; }
WINDOW_ID=$ROOT/build/tools/window-id
if [[ ! -x $WINDOW_ID || $ROOT/scripts/window-id.swift -nt $WINDOW_ID ]]; then
  mkdir -p "${WINDOW_ID:h}" && swiftc -O "$ROOT/scripts/window-id.swift" -o "$WINDOW_ID" || exit 1
fi

# Regions in points: the notch with its ears and glow, and the open panel down to its footer.
COLLAPSED=-R356,0,800,110
PANEL=-R456,0,600,600

# A locked or sleeping screen captures nothing: stop before touching the app or the library.
screencapture -x -R0,0,1,1 "$(mktemp -t notchfly-shots-probe).png" 2>/dev/null \
  || { echo "screen is locked or asleep; unlock it and run again" >&2; exit 1; }

# One capture at a time across sessions: the screen and the app are shared.
LOCK=/private/tmp/notchfly-capture.lock
while ! mkdir "$LOCK" 2>/dev/null; do echo "waiting for capture lock held by: $(cat "$LOCK/owner" 2>/dev/null)" >&2; sleep 10; done
echo "shots.sh pid $$" > "$LOCK/owner"

BACKUP=$(mktemp -t notchdeck-shots-defaults)
LIST=$(mktemp -t notchdeck-shots-list)
defaults export com.ruban.notchi "$BACKUP"

cleanup() {
  trap - EXIT INT TERM
  pkill -f "$APP/Contents/MacOS"; sleep 1
  if [[ -s $BACKUP ]]; then defaults import com.ruban.notchi "$BACKUP"; fi
  # The Debug app saves fake and demo sessions into the same files the installed app restores from.
  local f; for f in $STATE_FILES; do
    if [[ -e $STATE_BACKUP/$f ]]; then cp -p "$STATE_BACKUP/$f" "$STATE_DIR/$f"
    elif [[ -e $STATE_DIR/$f ]]; then mv "$STATE_DIR/$f" "$STATE_BACKUP/$f.debug"; fi
  done
  rm -f "$BACKUP"
  finish_manifest
  rm -f "$LIST"
  open --env CLAUDE_CONFIG_DIR="$HOME/.claude-personal" -a /Applications/Notchfly.app
  rm -rf "$LOCK"
}
trap cleanup EXIT
trap 'exit 130' INT
trap 'exit 143' TERM

pkill -f "Notchfly.app/Contents/MacOS"; sleep 2
# Back up after the installed app quits, so its own last save is what comes back.
STATE_DIR="$HOME/Library/Application Support/Notchi"; STATE_FILES=(sessions.json approvals.jsonl)
STATE_BACKUP=$(mktemp -d -t notchfly-shots-state)
for f in $STATE_FILES; do [[ -e $STATE_DIR/$f ]] && cp -p "$STATE_DIR/$f" "$STATE_BACKUP/$f"; done
# Start from no saved sessions, so the library shows only the sample agents, not the user's own.
[[ -e $STATE_DIR/sessions.json ]] && mv "$STATE_DIR/sessions.json" "$STATE_BACKUP/sessions.live.json"

# want <theme> <surface>: true with no --only, or when "theme/surface" contains one of the words.
want() {
  (( ${#ONLY[@]} == 0 )) && return 0
  local hay="$1/$2" w
  for w in "${ONLY[@]}"; do [[ $hay == *$w* ]] && return 0; done
  return 1
}

# launch [KEY=VALUE...]: quit any Debug copy, open a fresh one with that env, let it settle (SETTLE, default 5 s).
launch() {
  pkill -f "$APP/Contents/MacOS"; sleep 1.5
  local -a envs=(--env "CLAUDE_CONFIG_DIR=$HOME/.claude-personal" --env NOTCHDECK_CAPTURE=1)
  local kv
  for kv in "$@"; do envs+=(--env "$kv"); done
  open -n "${envs[@]}" -a "$APP"
  sleep "${SETTLE:-5}"
  # Never capture the user's screen in place of the app (e.g. a Debug build that can't load its debug dylib).
  pgrep -qf "$APP/Contents/MacOS" || { echo "Debug app did not stay running; build with ENABLE_DEBUG_DYLIB=NO" >&2; exit 1; }
}

fire() { "$ROOT/scripts/fire_state.sh" "$@"; }

# theme_args <pack> <overrides-json>: sets TA to the env for a themed launch.
theme_args() {
  TA=(NOTCHDECK_THEME=$1)
  [[ -n $2 ]] && TA+=(NOTCHDECK_THEME_OVERRIDES=$2)
}

# shot <relpath> [-Rx,y,w,h]: captures only the app's own window (transparent around it), crops to the
# region in points, then records the entry. Never the screen: whatever the user has open behind the
# notch stays out of the library. A failed capture keeps the last good shot.
shot() {
  local rel=$1 region=${2#-R}
  local out=$OUT/$rel
  local tmp=${out:r}.tmp.png
  mkdir -p "${out:h}"
  local -a win=($("$WINDOW_ID" "$(pgrep -f "$APP/Contents/MacOS" | head -1)" $([[ -z $region ]] && echo largest)))
  (( ${#win} == 2 )) || { echo "no app window for $rel" >&2; return 1; }
  screencapture -x -o -l"$win[1]" "$tmp" || { echo "capture failed for $rel" >&2; return 1; }
  # No region: the whole window (the edge glow is a window of its own, the size of the screen).
  [[ -z $region ]] && { mv -f "$tmp" "$out"; printf '%s\t%s\t%s\n' "$rel" "${rel:h}" "${rel:t:r}" >> "$LIST"; return 0; }
  local -a r=(${(s:,:)region})
  local scale=$(( $(sips -g pixelWidth "$tmp" | awk '/pixelWidth/{print $2}') / win[2] ))
  local maxh=$(sips -g pixelHeight "$tmp" | awk '/pixelHeight/{print $2}')
  local h=$(( r[4] * scale )); (( h > maxh - r[2] * scale )) && h=$(( maxh - r[2] * scale ))
  sips --cropOffset $(( r[2] * scale )) $(( r[1] * scale )) -c $h $(( r[3] * scale )) "$tmp" >/dev/null
  mv -f "$tmp" "$out"
  printf '%s\t%s\t%s\n' "$rel" "${rel:h}" "${rel:t:r}" >> "$LIST"
}

# collapsed_shots <dir> <pack> <overrides> <state:n>...
collapsed_shots() {
  local dir=$1 pack=$2 ov=$3; shift 3
  local -a todo=()
  local spec
  for spec in "$@"; do want "$dir" "collapsed-${spec%%:*}-${spec##*:}" && todo+=("$spec"); done
  (( ${#todo[@]} )) || return 0
  theme_args "$pack" "$ov"
  launch "${TA[@]}"
  for spec in "${todo[@]}"; do
    local st=${spec%%:*} n=${spec##*:}
    fire "$st" 1
    if (( n > 1 )); then fire working $((n - 1)) 2; fi
    sleep 1.2
    shot "$dir/collapsed-$st-$n.png" $COLLAPSED
    fire end 5; sleep 0.8
  done
}

# panel_shot <dir> <pack> <overrides> <route>
panel_shot() {
  local dir=$1 pack=$2 ov=$3 route=$4
  want "$dir" "panel-$route" || return 0
  theme_args "$pack" "$ov"
  local -a extra=(NOTCHDECK_MEDIA_SAMPLE=1)
  case $route in
    day-focus) extra+=(NOTCHDECK_FOCUS_SAMPLE=running) ;;
    session) extra+=(NOTCHDECK_DEMO=permissions NOTCHDECK_DEMO_SELECT=db-tools) ;;
  esac
  launch "${TA[@]}" NOTCHDECK_OPEN=$route "${extra[@]}"
  fire working 1 1; fire waiting 1 2; fire done 1 3
  sleep 3
  shot "$dir/panel-$route.png" $PANEL
  fire end 5
}

# subset <dir> <pack> <overrides>: the shared subset every theme gets.
subset() {
  collapsed_shots "$1" "$2" "$3" idle:1 working:3 waiting:1
  for r in fleet usage day-today media settings-themes; do panel_shot "$1" "$2" "$3" "$r"; done
}

# Night gets everything.
collapsed_shots night night "" idle:1 idle:3 idle:5 working:1 working:3 working:5 \
  compacting:1 compacting:3 compacting:5 waiting:1 waiting:3 waiting:5 \
  question:1 question:3 question:5 done:1 done:3 done:5 error:1 error:3 error:5
for r in fleet usage session day-today day-focus day-notes rewrite dispatch media clips \
  settings settings-general settings-appearance settings-alerts settings-themes \
  settings-services settings-approvals settings-privacy; do
  panel_shot night night "" "$r"
done
if want night setup; then
  theme_args night ""
  SETTLE=7 launch "${TA[@]}" NOTCHDECK_SETUP=1 NOTCHDECK_OPEN=fleet
  shot night/setup.png $PANEL
fi
if want night island; then
  theme_args night ""
  launch "${TA[@]}" NOTCHDECK_ISLAND=1 NOTCHDECK_MEDIA_SAMPLE=1
  shot night/island.png -R356,0,800,220
fi
if want night glow-needsyou; then
  theme_args night ""
  SETTLE=4.5 launch "${TA[@]}" NOTCHDECK_GLOW=needsYou
  shot night/glow-needsyou.png
  [[ -f $OUT/night/glow-needsyou.png ]] && sips -Z 1600 "$OUT/night/glow-needsyou.png" >/dev/null
fi

# Other themes and mix-and-match samples, same subset.
subset daylight daylight ""
subset minimal-mono minimal-mono ""
subset neo-mirai neo-mirai ""
subset lab lab ""
subset fern fern ""
subset mix-1 neo-mirai '{"glow":"bright","fontDesign":"rounded"}'
subset mix-2 daylight '{"avatar":"orb","corners":"square"}'
subset mix-3 minimal-mono '{"accent":"lilac","motion":"calm"}'

# finish_manifest: merge this run's captures into manifest.json, then regenerate index.html.
finish_manifest() {
  [[ -s $LIST ]] || return 0
  /usr/bin/python3 -I - "$OUT" "$(git -C "$ROOT" rev-parse --short HEAD)" "$(date -u +%Y-%m-%dT%H:%M:%SZ)" "$LIST" <<'PY'
import html, json, os, sys
out, commit, stamp, listfile = sys.argv[1:5]
path = os.path.join(out, "manifest.json")
data = {}
if os.path.exists(path):
    with open(path) as f:
        data = json.load(f)
with open(listfile) as f:
    for line in f:
        rel, theme, surface = line.rstrip("\n").split("\t")
        data[rel] = {"commit": commit, "captured": stamp, "theme": theme, "surface": surface}
with open(path, "w") as f:
    json.dump(data, f, indent=2, sort_keys=True)
    f.write("\n")

order = ["night", "daylight", "minimal-mono", "neo-mirai", "lab", "fern", "mix-1", "mix-2", "mix-3"]
by_surface = {}
for rel, meta in data.items():
    if os.path.exists(os.path.join(out, rel)):
        by_surface.setdefault(meta["surface"], {})[meta["theme"]] = (rel, meta)
rows = []
for surface in sorted(by_surface):
    cells = []
    themes = sorted(by_surface[surface], key=lambda t: (order.index(t) if t in order else len(order), t))
    for theme in themes:
        rel, meta = by_surface[surface][theme]
        cells.append(
            f'<figure><img src="{html.escape(rel)}" alt="">'
            f'<figcaption>{html.escape(theme)} · {html.escape(meta["captured"])} · {html.escape(meta["commit"])}</figcaption></figure>'
        )
    rows.append(f"<section><h2>{html.escape(surface)}</h2><div class=\"row\">{''.join(cells)}</div></section>")
page = """<!DOCTYPE html>
<html><head><meta charset="utf-8"><title>Notchfly shots</title>
<style>
body { background: #0d0d0f; color: #ddd; font: 13px -apple-system, sans-serif; margin: 24px; }
h2 { font-size: 14px; margin: 24px 0 8px; color: #aaa; }
.row { display: flex; gap: 16px; overflow-x: auto; align-items: flex-start; }
figure { margin: 0; flex: 0 0 auto; }
img { max-width: 560px; border: 1px solid #222; display: block; }
figcaption { color: #888; font-size: 11px; margin-top: 4px; }
</style></head><body><h1>Notchfly screenshot library</h1>
""" + "\n".join(rows) + "\n</body></html>\n"
with open(os.path.join(out, "index.html"), "w") as f:
    f.write(page)
PY
}
