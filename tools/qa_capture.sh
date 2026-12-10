#!/bin/sh
# Hands-off QA of the Godot build: runs the scripted --qa pass with an off-screen window (real GPU render, nothing pops up),
# saves screenshots s_0..s_6.png, records the whole run with sound to qa.mp4 (audio checked not silent), prints PASS/FAIL + bench. Usage: sh tools/qa_capture.sh [outdir]
set -e; cd "$(dirname "$0")/../godot"
# The shared 8 GB iMac kernel-panicked twice on 2026-12-10 (WindowServer watchdog) while this off-screen GPU render
# ran beside Chrome. Renders and movies run in CI or on the M4 only; headless logic QA is fine everywhere.
if [ "$(sysctl -n hw.memsize)" -le 8589934592 ] && [ -z "$VV_ALLOW_RENDER" ]; then
  echo "qa_capture: no GPU render on an 8 GB Mac (panics WindowServer). Headless only: Godot --headless --path godot -- --qa <dir>"; exit 2; fi
G=${GODOT:-$HOME/Applications/Godot.app/Contents/MacOS/Godot}
OUT=${1:-${TMPDIR:-/tmp}/vvqa-$(date +%Y%m%d-%H%M%S)}; mkdir -p "$OUT"
while pgrep -qf "Godot.*--qa"; do sleep 2; done   # one Godot at a time on the 8 GB Mac
"$G" --headless --path . -- --qa "$OUT/h" 2>&1 | grep -E "PASS|FAIL|QA |BENCH|ERROR|SCRIPT" | sed 's/^/[headless] /'
"$G" --path . --position 20000,20000 --resolution 1280x720 --fixed-fps 30 --write-movie "$OUT/qa.avi" -- --qa "$OUT/s" 2>&1 \
  | grep -E "PASS|FAIL|QA |BENCH|ERROR|SCRIPT" | sed 's/^/[render] /'
ffmpeg -loglevel error -y -i "$OUT/qa.avi" -c:v libx264 -pix_fmt yuv420p -crf 23 -c:a aac -b:a 160k -movflags +faststart "$OUT/qa.mp4" && rm -f "$OUT/qa.avi"
# Movie mode mixes audio into the file only (nothing plays out loud). Fail if the track is missing or silent.
VOL=$(ffmpeg -hide_banner -i "$OUT/qa.mp4" -map 0:a:0 -af volumedetect -f null - 2>&1 | sed -n 's/.*mean_volume: \(-*[0-9.]*\) dB.*/\1/p')
if [ -z "$VOL" ]; then echo "FAIL audio: no audio track in qa.mp4"; exit 1; fi
if awk "BEGIN{exit !($VOL < -60)}"; then echo "FAIL audio: silent (mean $VOL dB)"; exit 1; fi
echo "PASS audio: mean $VOL dB"
ls -1 "$OUT"; echo "out: $OUT"
