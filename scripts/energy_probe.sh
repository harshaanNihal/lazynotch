#!/bin/zsh
# energy_probe.sh <app> <label> [outdir]
# Launches <app> in place of the installed lazyNotch, measures launch CPU/RSS and steady CPU/POWER in four
# collapsed states driven by fire_state.sh, samples the main thread, then restores the installed app.
# Real sessions on the machine add noise: compare runs taken back to back. Writes <outdir>/<label>.tsv.
set -u
cd "$(dirname "$0")/.."
APP=${1:?usage: energy_probe.sh <app> <label> [outdir]}
LABEL=${2:?label}
OUT=${3:-/tmp/notchfly-energy}
mkdir -p $OUT
TSV=$OUT/$LABEL.tsv

app_pid() { pgrep -f "$APP/Contents/MacOS/lazynotch" | head -1 }
stop_all() {
  pkill -f "lazyNotch.app/Contents/MacOS"; pkill -f "lazynotch.app/Contents/MacOS"
  while pgrep -f "(lazyNotch|lazynotch).app/Contents/MacOS" >/dev/null; do sleep 0.5; done
}
# top's first sample has no delta, so it is dropped; prints "cpu power" medians.
median_cpu_power() {
  /usr/bin/top -l $(($2 + 1)) -s 5 -pid $1 -stats pid,cpu,power 2>/dev/null \
    | awk -v pid=$1 '$1==pid {n++; if (n>1) {c[n-1]=$2; p[n-1]=$3}}
      END {m=n-1; for(i=1;i<=m;i++) for(j=i+1;j<=m;j++) {if(c[j]<c[i]){t=c[i];c[i]=c[j];c[j]=t} if(p[j]<p[i]){t=p[i];p[i]=p[j];p[j]=t}}
           print c[int((m+1)/2)], p[int((m+1)/2)]}'
}
rss_mb() { ps -o rss= -p $1 | awk '{printf "%.0f", $1/1024}' }

stop_all
open -n --env CLAUDE_CONFIG_DIR="${CLAUDE_CONFIG_DIR:-$HOME/.claude}" -a "$APP"
for i in {1..40}; do PID=$(app_pid); [ -n "$PID" ] && break; sleep 0.25; done
[ -n "${PID:-}" ] || { echo "app did not start" >&2; exit 1; }

print "metric\tvalue" > $TSV
peak=0
for i in {1..15}; do r=$(rss_mb $PID); (( r > peak )) && peak=$r; sleep 1; done
print "launch_peak_rss_mb\t$peak" >> $TSV
print "launch_cpu_seconds_15s\t$(ps -o time= -p $PID | awk -F'[:.]' '{print $1*60+$2"."$3}')" >> $TSV
sleep 15

scripts/fire_state.sh end 5 >/dev/null 2>&1
for state in idle1 working3 waiting1; do
  case $state in
    idle1) scripts/fire_state.sh done 1 ;;  # a finished turn stays visible; a bare SessionStart is hidden
    working3) scripts/fire_state.sh working 3 ;;
    waiting1) scripts/fire_state.sh waiting 1 ;;
  esac
  sleep 5
  screencapture -x -R0,0,1800,420 $OUT/$LABEL.$state.png
  read cpu power <<< "$(median_cpu_power $PID 6)"
  print "steady_cpu_$state\t$cpu" >> $TSV
  print "steady_power_$state\t$power" >> $TSV
  if [ $state = working3 ]; then
    sample $PID 10 -file $OUT/$LABEL.working3.sample.txt >/dev/null 2>&1
    # Samples spent in AppKit window layout on the main thread (first, outermost frame).
    layout=$(grep -m1 'NSWindow(NSConstraintBasedLayoutInternal) layoutIfNeeded' $OUT/$LABEL.working3.sample.txt | grep -oE '[0-9]+ -\[' | grep -oE '[0-9]+')
    print "layout_samples_working3_10s\t${layout:-0}" >> $TSV
  fi
  scripts/fire_state.sh end 5 >/dev/null 2>&1
  sleep 2
done
print "rss_after_mb\t$(rss_mb $PID)" >> $TSV

stop_all
open -n --env CLAUDE_CONFIG_DIR="${CLAUDE_CONFIG_DIR:-$HOME/.claude}" --env NOTCHDECK_OPEN=fleet -a "$APP"
sleep 6; scripts/fire_state.sh working 1 1; scripts/fire_state.sh waiting 1 2; sleep 3
screencapture -x -R0,0,1800,700 $OUT/$LABEL.expanded.png
scripts/fire_state.sh end 5 >/dev/null 2>&1
stop_all
open --env CLAUDE_CONFIG_DIR="${CLAUDE_CONFIG_DIR:-$HOME/.claude}" -a /Applications/lazyNotch.app
cat $TSV
