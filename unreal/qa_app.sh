#!/bin/sh
# Milestone QA on the packaged app, never the editor's Play. Run after `sh unreal/package.sh`, editor closed.
# Launches the .app with -autoplay and waits for the self-test (unreal/autoplay.dsl) to write its result.
#   sh unreal/qa_app.sh [seconds]      default 240 (load time plus the 60 s walk)
# Passes only on a PASS line with a timestamp. A crash, an early quit or no result is a FAIL.
set -eu
HERE=$(cd "$(dirname "$0")" && pwd); . "$HERE/drive.sh"; SECS=${1:-240}
APP=$VV/VancouverVice/Binaries/Mac/VancouverVice.app
BIN=$APP/Contents/MacOS/VancouverVice

if pgrep -x UnrealEditor >/dev/null; then
  echo "refusing to test: UnrealEditor is running. Close it first (the app needs the RAM)." >&2
  exit 1
fi
if [ ! -x "$BIN" ]; then
  echo "no packaged app at $APP. Run sh unreal/package.sh first." >&2
  exit 1
fi

# A new folder per run, so an old PASS can never count. -userdir puts the app's Saved/ in it.
OUT="$VV/Builds/qa-$(date +%Y-%m-%d-%H%M%S)"
RESULT="$OUT/Saved/Autoplay/result.txt"
LOG="$OUT/app.log"
mkdir -p "$OUT"
echo "testing $APP"
echo "output: $OUT"

"$BIN" -autoplay -userdir="$OUT" -abslog="$LOG" >/dev/null 2>&1 &
PID=$!
trap 'kill -9 "$PID" 2>/dev/null || true' EXIT
trap 'exit 1' INT TERM

i=0
while [ "$i" -lt "$SECS" ] && [ ! -s "$RESULT" ] && kill -0 "$PID" 2>/dev/null; do sleep 1; i=$((i + 1)); done

if [ ! -s "$RESULT" ]; then
  if kill -0 "$PID" 2>/dev/null; then
    echo "FAIL: no result after ${SECS}s. Is unreal/autoplay.dsl applied in this build? Log: $LOG" >&2
  else
    echo "FAIL: the app quit after ${i}s with no result. Log: $LOG" >&2
  fi
  exit 1
fi

# The app takes its screenshot and quits by itself after writing the result; give it a moment.
i=0
while [ "$i" -lt 10 ] && kill -0 "$PID" 2>/dev/null; do sleep 1; i=$((i + 1)); done
cat "$RESULT"; echo
grep -Eq '^PASS .*[0-9]' "$RESULT"
