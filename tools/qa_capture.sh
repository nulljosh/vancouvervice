#!/bin/sh
# Hands-off QA of the Godot build: runs the scripted --qa pass with an off-screen window (real GPU render, nothing pops up),
# saves screenshots s_1..s_6.png, records the whole run to qa.mp4, prints PASS/FAIL + bench. Usage: sh tools/qa_capture.sh [outdir]
set -e; cd "$(dirname "$0")/../godot"
G=${GODOT:-$HOME/Applications/Godot.app/Contents/MacOS/Godot}
OUT=${1:-${TMPDIR:-/tmp}/vvqa-$(date +%Y%m%d-%H%M%S)}; mkdir -p "$OUT"
while pgrep -qf "Godot.*--qa"; do sleep 2; done   # one Godot at a time on the 8 GB Mac
"$G" --headless --path . -- --qa "$OUT/h" 2>&1 | grep -E "PASS|FAIL|QA |BENCH|ERROR|SCRIPT" | sed 's/^/[headless] /'
"$G" --path . --position 20000,20000 --resolution 1280x720 --fixed-fps 30 --write-movie "$OUT/qa.avi" -- --qa "$OUT/s" 2>&1 \
  | grep -E "PASS|FAIL|QA |BENCH|ERROR|SCRIPT" | sed 's/^/[render] /'
ffmpeg -loglevel error -y -i "$OUT/qa.avi" -c:v libx264 -pix_fmt yuv420p -crf 23 -movflags +faststart "$OUT/qa.mp4" && rm -f "$OUT/qa.avi"
ls -1 "$OUT"; echo "out: $OUT"
