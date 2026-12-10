#!/bin/sh
# Run one Godot (or any command) with a RAM, GPU and time guard, for the shared 8 GB iMac.
# Usage: sh tools/vv_guard.sh [--render] [--max SECONDS] -- <command...>
# - One guarded run at a time (a mkdir lock); others wait their turn.
# - Kills the run if free RAM drops under 20%, swap passes 1 GB, the run passes 3 GB RSS,
#   WindowServer passes 2.5 GB, or it runs past --max (default 900 s).
# - --render: when the GPU is over 85% busy, pauses the run (SIGSTOP) for 300 ms so WindowServer
#   always gets GPU time. Movie mode (--write-movie) renders on a fixed clock, so pauses never show in the video.
R=0; MAX=900
while [ $# -gt 0 ]; do case "$1" in --render) R=1; shift;; --max) MAX=$2; shift 2;; --) shift; break;; *) break;; esac; done
if [ $R = 1 ] && [ "$(sysctl -n hw.memsize)" -le 8589934592 ] && [ -z "$VV_ALLOW_RENDER" ]; then
  echo "vv_guard: no renders on an 8 GB Mac (a guarded render still glitched the iMac on 2026-12-10). Record in CI."; exit 2; fi
L=/tmp/vv-godot.lock
until mkdir "$L" 2>/dev/null; do
  o=$(cat "$L/pid" 2>/dev/null); if [ -n "$o" ] && ! kill -0 "$o" 2>/dev/null; then rm -rf "${L:?}"; continue; fi
  sleep 3; done
echo $$ > "$L/pid"; trap 'rm -rf "${L:?}"' EXIT INT TERM
nice -n 10 "$@" & P=$!
why=""; t=0
while kill -0 $P 2>/dev/null; do
  free=$(sysctl -n kern.memorystatus_level)
  swap=$(sysctl -n vm.swapusage | sed -n 's/.*used = \([0-9.]*\)M.*/\1/p' | cut -d. -f1)
  rss=$(( $(ps -o rss= -p $P 2>/dev/null || echo 0) + $(pgrep -P $P | xargs -I{} ps -o rss= -p {} 2>/dev/null | awk '{s+=$1} END{print s+0}') ))
  ws=$(ps -o rss= -p "$(pgrep -x WindowServer | head -1)" 2>/dev/null || echo 0)
  [ "$free" -lt 20 ] && why="free RAM ${free}%"
  [ "${swap:-0}" -gt 1024 ] && why="swap ${swap} MB"
  [ "$rss" -gt 3145728 ] && why="run at $((rss / 1024)) MB"
  [ "$ws" -gt 2621440 ] && why="WindowServer at $((ws / 1024)) MB"
  [ "$t" -gt "$MAX" ] && why="over ${MAX} s"
  if [ -n "$why" ]; then echo "GUARD KILL: $why"; pkill -9 -P $P; kill -9 $P; wait $P 2>/dev/null; exit 3; fi
  if [ $R = 1 ]; then
    gpu=$(ioreg -r -d 1 -w 0 -c IOAccelerator | sed -n 's/.*"Device Utilization %"=\([0-9]*\).*/\1/p' | sort -n | tail -1)
    if [ "${gpu:-0}" -gt 85 ]; then kill -STOP $P; pkill -STOP -P $P; sleep 0.3; pkill -CONT -P $P; kill -CONT $P; fi
  fi
  sleep 1; t=$((t + 1))
done
wait $P
