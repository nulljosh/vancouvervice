#!/bin/sh
# Copies the whole LaCie drive onto the new SSD, then checks every file against the original by checksum.
# The LaCie is only read. Nothing is deleted on either drive.
#   sh unreal/copy_drive.sh /Volumes/<new drive>          copy, then check
#   sh unreal/copy_drive.sh /Volumes/<new drive> check    check only, without copying again
# Run with the editor closed. The source is /Volumes/LaCie unless SRC is set.
set -eu
SRC="${SRC:-/Volumes/LaCie}"
DST="${1:-}"
MODE="${2:-copy}"
[ -n "$DST" ] || { echo "usage: sh unreal/copy_drive.sh /Volumes/<new drive> [check]" >&2; exit 1; }
[ -d "$SRC" ] || { echo "LaCie not found at $SRC. Plug it in." >&2; exit 1; }
[ -d "$DST" ] || { echo "new drive not found at $DST. Plug it in and check its name in Finder." >&2; exit 1; }
[ "$(cd "$SRC" && pwd -P)" != "$(cd "$DST" && pwd -P)" ] || { echo "the new drive and the LaCie are the same drive." >&2; exit 1; }
if pgrep -x UnrealEditor >/dev/null; then echo "refusing: UnrealEditor is running. Save and close it first." >&2; exit 1; fi
# macOS housekeeping folders are skipped; everything else on the drive is copied as it is.
SKIP="--exclude=.Trashes --exclude=.fseventsd --exclude=.Spotlight-V100 --exclude=.DocumentRevisions-V100 --exclude=.TemporaryItems"

if [ "$MODE" = copy ]; then
  # The LaCie's used space must fit in the new drive's free space.
  need=$(df -Pk "$SRC" | awk 'NR==2 {print $3}')
  free=$(df -Pk "$DST" | awk 'NR==2 {print $4}')
  if [ "$free" -lt "$need" ]; then
    echo "not enough room on $DST: the LaCie uses $((need / 1048576)) GB, $((free / 1048576)) GB is free. Nothing copied." >&2; exit 1
  fi
  echo "copying $SRC to $DST (about $((need / 1048576)) GB). This takes a long time on a spinning disk."
  # -a keeps times, permissions and links. No --delete, so a file that only exists on the new drive is never removed.
  rsync -a --partial $SKIP "$SRC/" "$DST/" || { echo "copy failed. Run it again; --partial picks up where it stopped." >&2; exit 1; }
  echo "copy finished. Checking every file by checksum."
elif [ "$MODE" != check ]; then
  echo "unknown mode: $MODE (use nothing, or check)" >&2; exit 1
fi

# Dry run with checksums: lists every file that differs or is missing on the new drive. Reads both drives in full.
out=$(rsync -acn --itemize-changes $SKIP "$SRC/" "$DST/") || { echo "check could not run: rsync failed." >&2; exit 1; }
diffs=$(printf '%s\n' "$out" | grep -E '^[<>.ch*]' || true)
if [ -n "$diffs" ]; then
  echo "check FAILED. These differ or are missing on $DST (first 20 shown):" >&2
  printf '%s\n' "$diffs" | head -20 >&2
  echo "Run the copy again to fill them in." >&2
  exit 1
fi
echo "check passed: every file on the LaCie matches $DST by checksum."

# Symlinks on this Mac that still point at the LaCie (Ollama, Movies, Music). Repoint these before the LaCie goes back.
links=$(find "$HOME" -maxdepth 4 -type l -lname "$SRC/*" -not -path "$HOME/Library/*" 2>/dev/null || true)
if [ -n "$links" ]; then
  echo "symlinks on this Mac that point at the LaCie. Repoint them to $DST:"
  printf '%s\n' "$links"
else
  echo "no symlinks on this Mac point at the LaCie."
fi
echo "next: export VV_DRIVE=\"$DST\" (see docs/tech/hardware.md), then sh unreal/open.sh."
