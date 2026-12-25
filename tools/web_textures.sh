#!/bin/sh
# Web export only (CI runs this on its own checkout, before the import): caps texture sizes so a phone browser can hold the game.
# Twelve 2048 px hero and car textures took about 260 MB of graphics memory, and iPhone Safari closed the page when a game started.
set -e
cd "$(dirname "$0")/../godot/assets"
cap() { n=$1; shift; for f in "$@"; do [ -f "$f" ] || { echo "missing $f"; exit 1; }; sed -i.bak "s|^process/size_limit=.*|process/size_limit=$n|" "$f"; rm -f "$f.bak"; grep -q "^process/size_limit=$n$" "$f"; done; }
# Pictures kept without loss for the desktop game: 1.3 MB each here, 0.1 MB the way the characters' textures already are.
lossy() { for f in "$@"; do [ -f "$f" ] || { echo "missing $f"; exit 1; }; sed -i.bak -e "s|^compress/mode=0|compress/mode=1|" -e "s|^compress/lossy_quality=.*|compress/lossy_quality=0.85|" "$f"; rm -f "$f.bak"; grep -q "^compress/mode=1$" "$f"; done; }
lossy art/*.import sedan_*.jpg.import
cap 1024 sarah_body.jpg.import joshua_Image_0.webp.import dad_Image_0.jpg.import ben_Image_0.jpg.import
cap 512 joshua_normal.webp.import joshua_Image_1.webp.import sarah_face.jpg.import dad_normal.png.import dad_Image_1.png.import cars/*.jpg.import sedan_*.jpg.import peds/*.jpg.import
cap 1024 art/key-art.png.import art/panel*.jpg.import art/heist.jpg.import art/getaway.jpg.import
echo "web textures capped"
