#!/bin/sh
# Exports the Godot game for the web into site/native/ (gitignored). The engine (.wasm) and data (.pck) are over
# Cloudflare's 25 MB per-file cap, so they're split into 20 MB parts; worker.js stitches them back on request.
set -e
cd "$(dirname "$0")/../godot"
G="${GODOT:-$HOME/Applications/Godot.app/Contents/MacOS/Godot}"
mkdir -p export/web && "$G" --headless --path . --export-release "Web" export/web/index.html
cp ../tools/web_boot.js export/web/boot.js
OUT=../site/native; rm -rf "${OUT:?}"; mkdir -p "$OUT"
"$G" --headless --path . -s ../tools/web_packs.gd -- export/web; "$G" --headless --path . -s ../tools/web_maps.gd -- export/web/maps
cp -R export/web/. "$OUT"/; rm -f "$OUT"/*.import "$OUT"/index.wasm "$OUT"/index.pck
for f in index.wasm index.pck; do split -b 20m -a 1 "export/web/$f" "$OUT/$f.part" ; done
for f in "$OUT"/*.part?; do n="${f##*.part}"; i=$(printf '%d' "'$n"); mv "$f" "${f%.part?}.part$((i - 97))"; done
ls -la "$OUT"
