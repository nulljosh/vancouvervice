#!/bin/sh
# Web export only (CI runs this on its own checkout, before the import): caps texture sizes so a phone browser can hold the game.
# Twelve 2048 px hero and car textures took about 260 MB of graphics memory, and iPhone Safari closed the page when a game started.
set -e
cd "$(dirname "$0")/../godot/assets"
cap() { n=$1; shift; for f in "$@"; do [ -f "$f" ] || { echo "missing $f"; exit 1; }; sed -i.bak "s|^process/size_limit=.*|process/size_limit=$n|" "$f"; rm -f "$f.bak"; grep -q "^process/size_limit=$n$" "$f"; done; }
cap 1024 sarah_body.jpg.import joshua_Image_0.webp.import dad_Image_0.jpg.import ben_Image_0.jpg.import
cap 512 joshua_normal.webp.import joshua_Image_1.webp.import sarah_face.jpg.import dad_normal.png.import dad_Image_1.png.import cars/*.jpg.import sedan_*.jpg.import peds/*.jpg.import
cap 1024 art/key-art.png.import art/panel*.jpg.import art/heist.jpg.import art/getaway.jpg.import
echo "web textures capped"
