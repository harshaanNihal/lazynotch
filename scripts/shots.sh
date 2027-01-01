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
export NOTCHDECK_SOCKET="$HOME/Library/Application Support/lazyNotch/capture.sock"
APP=$ROOT/build/Build/Products/Debug/lazynotch.app
# Default root is the main checkout, so captures survive deleting a worktree.
[[ -n $OUT ]] || OUT=$(cd "$(git rev-parse --git-common-dir)/.." && pwd)/design/shots
[[ -d $APP ]] || { echo "missing $APP (build the Debug app first)" >&2; exit 1; }
# A Debug build older than the last commit captures an old app; refuse rather than shoot stale screens.
(( $(stat -f %m "$APP/Contents/MacOS/lazynotch") >= $(git log -1 --format=%ct) )) || {
  echo "Debug build is older than HEAD; rebuild it (Debug, -derivedDataPath build, ENABLE_DEBUG_DYLIB=NO) first" >&2; exit 1; }
APP_SHOT=$ROOT/build/tools/app-shot
if [[ ! -x $APP_SHOT || $ROOT/scripts/app-shot.swift -nt $APP_SHOT ]]; then
  mkdir -p "${APP_SHOT:h}" && swiftc -O "$ROOT/scripts/app-shot.swift" -o "$APP_SHOT" || exit 1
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

# The owner's preferences are backed up under the main checkout (git-excluded), not only in /tmp, so a crash
# can't lose them. A backup left there means an earlier run died before restoring: restore it by hand first.
MAIN=$(cd "$(git rev-parse --git-common-dir)/.." && pwd)
mkdir -p "$MAIN/design/shots-state"
BACKUP=$MAIN/design/shots-state/defaults-backup.plist
if [[ -e $BACKUP ]]; then
  echo "found $BACKUP from an earlier run that did not finish." >&2
  echo "restore it with: defaults import com.lazynotch.app $BACKUP && mv $BACKUP $BACKUP.restored" >&2
  rm -f "$LOCK/owner"; rmdir "$LOCK" 2>/dev/null
  exit 1
fi
LIST=$(mktemp -t notchdeck-shots-list)
STATE_FILE=$(mktemp -u -t notchfly-shots-presentation)

cleanup() {
  trap - EXIT INT TERM
  pkill -f "$APP/Contents/MacOS"; sleep 1
  # Captures ran from default preferences; the owner's come back from the durable backup.
  # Import only adds and overwrites, so what the captures wrote has to go first.
  if [[ -s $BACKUP ]]; then defaults delete com.lazynotch.app 2>/dev/null; defaults import com.lazynotch.app "$BACKUP"; fi
  # Restore the backed-up state files; a file that appeared during the run (not from the backup) is set aside.
  local f; for f in $STATE_FILES; do
    if [[ -e $STATE_BACKUP/$f ]]; then cp -p "$STATE_BACKUP/$f" "$STATE_DIR/$f"
    elif [[ -e $STATE_DIR/$f ]]; then mv "$STATE_DIR/$f" "$STATE_BACKUP/$f.debug"; fi
  done
  mv -f "$BACKUP" "$BACKUP.restored" 2>/dev/null
  rm -f "$STATE_FILE"
  finish_manifest
  rm -f "$LIST"
  open --env CLAUDE_CONFIG_DIR="${CLAUDE_CONFIG_DIR:-$HOME/.claude}" -a /Applications/lazyNotch.app
  rm -rf "$LOCK"
}
trap cleanup EXIT
trap 'exit 130' INT
trap 'exit 143' TERM

pkill -f "lazyNotch.app/Contents/MacOS"; sleep 2
# Back up the preferences after the installed app quits (its last save is what comes back), then start from none.
defaults export com.lazynotch.app "$BACKUP" && defaults delete com.lazynotch.app 2>/dev/null
# Back up after the installed app quits, so its own last save is what comes back. The live files stay in place: capture mode
# never restores or saves sessions (AppDelegate.swift: restoreSessions and startPersisting are skipped when CaptureMode.isOn).
STATE_DIR="$HOME/Library/Application Support/lazyNotch"; STATE_FILES=(sessions.json approvals.jsonl)
STATE_BACKUP=$(mktemp -d -t notchfly-shots-state)
for f in $STATE_FILES; do [[ -e $STATE_DIR/$f ]] && cp -p "$STATE_DIR/$f" "$STATE_BACKUP/$f"; done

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
  "$APP_SHOT" --park
  local -a envs=(--env "CLAUDE_CONFIG_DIR=${CLAUDE_CONFIG_DIR:-$HOME/.claude}" --env NOTCHDECK_CAPTURE=1 --env "NOTCHDECK_STATE_FILE=$STATE_FILE")
  : > "$STATE_FILE"
  local kv
  for kv in "$@"; do envs+=(--env "$kv"); done
  open -n "${envs[@]}" -a "$APP"
  sleep "${SETTLE:-5}"
  # Never capture the user's screen in place of the app (e.g. a Debug build that can't load its debug dylib).
  pgrep -qf "$APP/Contents/MacOS" || { echo "Debug app did not stay running; build with ENABLE_DEBUG_DYLIB=NO" >&2; exit 1; }
}

fire() { "$ROOT/scripts/fire_state.sh" "$@"; }

# route_name <route>: the app's own name for a shots route (CaptureMode.recordPresentation writes it to $STATE_FILE).
route_name() {
  case $1 in
    day-*) echo planner ;;
    rewrite|dispatch) echo ask ;;
    settings-services) echo settings-localServices ;;
    settings-themes) echo settings-appearance-themes ;;
    settings-ext-*) echo "settings-extensions-${1#settings-}" ;;
    fleet-core) echo fleet ;;
    *) echo "$1" ;;   # fleet usage session media clips settings settings-general settings-appearance settings-alerts settings-approvals settings-privacy
  esac
}

# wait_open <route> [timeout-seconds]: until the panel is open on that page and has not changed for 1.2 s, so a shot
# never catches the collapsed notch or a page mid-transition. Fails on timeout.
zmodload zsh/datetime
wait_open() {
  local want=$(route_name "$1") i st route ms
  for (( i = 0; i < ${2:-20} * 5; i++ )); do
    read -r st route ms < "$STATE_FILE" 2>/dev/null
    if [[ $st == expanded && $route == $want ]] && (( EPOCHREALTIME * 1000 - ms > 1200 )); then return 0; fi
    sleep 0.2
  done
  return 1
}

# open_route <route> [KEY=VALUE...]: launch with those env settings and wait for the panel to open on <route>;
# if it never does, relaunch once. With AGENTS=1 it seeds three sample agents (working, waiting, done) after each launch.
open_route() {
  local route=$1 attempt; shift
  for attempt in 1 2; do
    launch "$@"
    # The busy count in the page tabs rolls to its new number; let it land before the shot.
    if [[ ${AGENTS:-} == 1 ]]; then fire working 1 1; fire waiting 1 2; fire done 1 3; sleep 1.5; fi
    wait_open "$route" && return 0
    echo "panel did not open on $route (attempt $attempt)" >&2
  done
  return 1
}

# theme_args <pack> <overrides-json>: sets TA to the env for a themed launch.
theme_args() {
  TA=(NOTCHDECK_THEME=$1)
  [[ -n $2 ]] && TA+=(NOTCHDECK_THEME_OVERRIDES=$2)
}

# shot <relpath> [-Rx,y,w,h]: captures only the app's windows (notch and glow) over a plain dark backdrop,
# the region in points or the whole screen, then records the entry. Never the screen itself: whatever the
# user has open stays out of the library. A failed capture keeps the last good shot.
shot() {
  local rel=$1 region=${2#-R}
  local out=$OUT/$rel
  local tmp=${out:r}.tmp.png
  mkdir -p "${out:h}"
  local pid=$(pgrep -f "$APP/Contents/MacOS" | head -1)
  # ScreenCaptureKit now and then fails to start its stream; one retry clears it.
  # A blank frame (exit 3: only the backdrop) means the app hadn't drawn yet; the retry waits a little longer for it.
  # ScreenCaptureKit's stream failures come in short streaks, so three tries, spaced out.
  "$APP_SHOT" "$pid" "$tmp" $region || { sleep 2; "$APP_SHOT" "$pid" "$tmp" $region; } \
    || { sleep 4; "$APP_SHOT" "$pid" "$tmp" $region; } || { echo "capture failed for $rel" >&2; return 1; }
  mv -f "$tmp" "$out"
  printf '%s\t%s\t%s\n' "$rel" "${rel:h}" "${rel:t:r}" >> "$LIST"
}

# [CS_ENV="KEY=VALUE ..."] collapsed_shots <dir> <pack> <overrides> <state:n>...
collapsed_shots() {
  local dir=$1 pack=$2 ov=$3; shift 3
  local -a todo=()
  local spec st n attempt name
  for spec in "$@"; do want "$dir" "collapsed-${spec%%:*}-${spec##*:}" && todo+=("$spec"); done
  (( ${#todo[@]} )) || return 0
  theme_args "$pack" "$ov"
  launch "${TA[@]}" ${=CS_ENV:-}
  for spec in "${todo[@]}"; do
    st=${spec%%:*} n=${spec##*:}
    name=collapsed-$st-$n; [[ $st == empty ]] && name=collapsed-empty; [[ $st == leak ]] && name=collapsed-waiting-leak
    for attempt in 1 2; do
      # The other agents first, so the shown state arrives last and every count is shot the same time after it.
      if (( n > 1 )); then fire working $((n - 1)) 2; fi
      case $st in empty) ;; leak) fire waiting 1 ;; *) fire "$st" 1 ;; esac
      # A finished turn shows its "done" readout for 4 s before the creature rests, and a new needs-you swells its
      # amber leak for 3 s (0.6 in, 1.2 hold, 1.2 out), so both are shot at rest; anything else waits for the ears' spring.
      case $st in
        idle) sleep 5.5 ;;
        waiting|question) sleep 3.8 ;;
        leak) sleep 1.2 ;;   # mid-hold: the swell at full strength
        *) sleep 2.5 ;;
      esac
      # The panel must still be closed (a stray click or key opens it): otherwise relaunch and stage it again.
      if [[ $(cut -d' ' -f1 "$STATE_FILE" 2>/dev/null) != expanded ]]; then
        shot "$dir/$name.png" $COLLAPSED
        break
      fi
      echo "panel opened during $dir/$name (attempt $attempt)" >&2
      launch "${TA[@]}" ${=CS_ENV:-}
    done
    fire end 5; sleep 0.8
  done
}

# failed_shots <dir> <pack> <overrides> <n>...: the "failed" readout. Hook PostToolUse is always a success and real failures
# come from transcripts, so the app's debug ear offer (NOTCHDECK_EAR=failed, from 1 s after launch, every 3 s) draws it.
failed_shots() {
  local dir=$1 pack=$2 ov=$3; shift 3
  local n
  for n in "$@"; do
    want "$dir" "collapsed-failed-$n" || continue
    theme_args "$pack" "$ov"
    launch "${TA[@]}" NOTCHDECK_EAR=failed
    fire working $n
    sleep 1
    shot "$dir/collapsed-failed-$n.png" $COLLAPSED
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
    usage) extra+=(NOTCHDECK_USAGE_TAB=claude) ;;   # one tab, so usage shots compare
  esac
  # Capture mode turns every extension on unless NOTCHDECK_EXTENSIONS lists them. Shoot today's default tab row;
  # Rewrite, Screens, Shelf and Local services are off by default, so only their own shots turn them on.
  local exts=day,music,dispatch,spend,mascots
  case $route in
    rewrite) exts+=,rewrite ;;
    clips) exts+=,screens ;;
    shelf) exts+=,shelf ;;
    tools) exts+=,search,controls,timers,clipboard,system,quickTools ;;
    settings-ext-voice) exts+=,voice ;;
    settings-ext-phone) exts+=,phone ;;
    settings-services) exts+=,localServices ;;
    fleet-core) exts=none ;;   # a new install: Fleet with nothing turned on
  esac
  extra+=(NOTCHDECK_EXTENSIONS=$exts)
  if AGENTS=1 open_route "$route" "${TA[@]}" NOTCHDECK_OPEN=${route/fleet-core/fleet} "${extra[@]}"; then
    shot "$dir/panel-$route.png" $PANEL
  else
    echo "skipped $dir/panel-$route.png: the panel never opened" >&2
  fi
  fire end 5
}

# subset <dir> <pack> <overrides>: the shared subset every theme gets.
subset() {
  collapsed_shots "$1" "$2" "$3" idle:1 working:3 waiting:1
  for r in fleet usage day-today media settings-themes; do panel_shot "$1" "$2" "$3" "$r"; done
}

# Night gets everything.
collapsed_shots night night "" empty:0 idle:1 idle:3 idle:5 working:1 working:3 working:5 \
  compacting:1 compacting:3 compacting:5 waiting:1 waiting:3 waiting:5 \
  question:1 question:3 question:5 leak:1
# The "done" readout is a live ear (off by default); only these shots turn live ears on, so the others stay as shipped.
CS_ENV=NOTCHDECK_LIVE_EARS=1 collapsed_shots night night "" done:1 done:3 done:5
for r in fleet-core settings-extensions; do panel_shot daylight-core daylight "" "$r"; done
failed_shots night night "" 1   # the forced readout draws one creature whatever the count
for r in fleet usage session day-today day-focus day-notes rewrite dispatch media clips shelf tools settings-ext-voice settings-ext-phone \
  fleet-core settings settings-general settings-extensions settings-ext-day settings-appearance settings-alerts \
  settings-themes \
  settings-services settings-approvals settings-privacy; do
  panel_shot night night "" "$r"
done
if want night setup; then
  theme_args night ""
  if SETTLE=7 open_route fleet "${TA[@]}" NOTCHDECK_SETUP=1 NOTCHDECK_OPEN=fleet; then shot night/setup.png $PANEL
  else echo "skipped night/setup.png: the panel never opened" >&2; fi
fi
if want night island; then
  theme_args night ""
  launch "${TA[@]}" NOTCHDECK_ISLAND=1 NOTCHDECK_MEDIA_SAMPLE=1
  shot night/island.png -R356,0,800,220
fi
for state in typing agent answer; do   # the voice band, with sample words
  want night "voice-$state" || continue
  theme_args night ""
  launch "${TA[@]}" NOTCHDECK_VOICE=$state NOTCHDECK_EXTENSIONS=day,music,dispatch,spend,mascots,voice
  shot "night/voice-$state.png" -R356,0,800,220
done
if want night floating; then
  theme_args night ""
  SETTLE=6 launch "${TA[@]}" NOTCHDECK_FLOAT=1
  fire working 1 1; fire waiting 1 2; fire done 1 3; sleep 2
  shot night/floating.png -R156,0,1000,620
fi
if want night glow-needsyou; then
  theme_args night ""
  SETTLE=4.5 launch "${TA[@]}" NOTCHDECK_GLOW=needsYou
  shot night/glow-needsyou.png
  [[ -f $OUT/night/glow-needsyou.png ]] && sips -Z 1600 "$OUT/night/glow-needsyou.png" >/dev/null
fi

# Pack ids in gallery order, read from the registry and the pack files, so a new pack needs no edit here.
# Relies on the registry being one pack per line and on pack files being named ThemePack+<registry name>.swift.
pack_ids() {
  local theme="$ROOT/lazynotch/lazynotch/Theme" name file dir
  for name in $(sed -n '/static let allPacks/,/\]/p' "$theme/ThemePacks.swift" | grep -oE '^[[:space:]]*\.[A-Za-z0-9]+' | tr -d '. \t'); do
    # Night and Daylight are core; every other pack lives with its theme extension.
    dir="$theme/Packs"; [[ -n $(ls "$dir" | grep -ix "ThemePack+$name\.swift") ]] || dir="$ROOT/lazynotch/lazynotch/Extensions/Themes"
    file=$(ls "$dir" | grep -ix "ThemePack+$name\.swift") || { echo "no pack file for .$name" >&2; return 1; }
    tr '\n' ' ' < "$dir/$file" | grep -oE 'ThemePack\( *id: "[^"]+"' | head -1 | cut -d'"' -f2
  done
}

# Other themes and mix-and-match samples, same subset.
for id in $(pack_ids); do [[ $id == night ]] || subset "$id" "$id" ""; done
subset mix-1 neo-mirai '{"glow":"bright","fontDesign":"rounded"}'
subset mix-2 daylight '{"avatar":"orb","corners":"square"}'
subset mix-3 minimal-mono '{"accent":"lilac","motion":"calm"}'

# finish_manifest: merge this run's captures into manifest.json, then regenerate index.html.
finish_manifest() {
  [[ -s $LIST ]] || return 0
  /usr/bin/python3 -I - "$OUT" "$(git -C "$ROOT" rev-parse --short HEAD)" "$(date -u +%Y-%m-%dT%H:%M:%SZ)" "$LIST" $(pack_ids) <<'PY'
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

order = sys.argv[5:] + ["mix-1", "mix-2", "mix-3"]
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
<html><head><meta charset="utf-8"><title>lazyNotch shots</title>
<style>
body { background: #0d0d0f; color: #ddd; font: 13px -apple-system, sans-serif; margin: 24px; }
h2 { font-size: 14px; margin: 24px 0 8px; color: #aaa; }
.row { display: flex; gap: 16px; overflow-x: auto; align-items: flex-start; }
figure { margin: 0; flex: 0 0 auto; }
img { max-width: 560px; border: 1px solid #222; display: block; }
figcaption { color: #888; font-size: 11px; margin-top: 4px; }
</style></head><body><h1>lazyNotch screenshot library</h1>
""" + "\n".join(rows) + "\n</body></html>\n"
with open(os.path.join(out, "index.html"), "w") as f:
    f.write(page)
PY
}
