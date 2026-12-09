# Vancouver Vice loop handoff (2026-12-09)

## What the loop is
The native game is Godot 4.7 (`godot/`). It runs on Mac, Windows and Linux, and opens the Unreal build on Apple Silicon Macs with 16 GB or more (`godot/scripts/engine_pick.gd`). Phones get the three.js browser game (`site/play.html`). Each pass closes one gap between the Godot game and GTA V, proves it headless, records a video, and ships a release.

## Where things stand (v2.3.2 released, all committed)
- Two heroes on Tab: Joshua (downtown) and Dad (Brian, Kitsilano, Higgsfield/Meshy model). Walk, run, jump, shoot, steal and drive cars, wanted stars, VPD cruisers that chase.
- One mission: Dad's Hard Drive (`godot/scripts/action.gd`). The story for ten more is in `docs/STORY.md`.
- The city is built from `site/data/downtown.json`: buildings in heritage house colours and tower glass, roads, parks, water, MultiMesh trees and lamps (`props.gd`), Harbour Centre, Canada Place, BC Place, Science World, North Shore mountains, real shop signs, clouds and gulls.
- HUD: radar minimap and full-screen map on M (`minimap.gd`), objective, banners, stars, crosshair. Settings cover mouse, invert, FOV, camera distance, minimap, view distance, shadows, audio and full screen.
- Camera: over-the-shoulder aim on right-click, look back on C, speed FOV, gamepad look. Shooting uses `aim.gd`, a SkeletonModifier3D that raises both arms down the aim line over the walk or idle.
- Pedestrians: two models made for the game (`godot/assets/peds/`), 22 at a time.
- Godot MCP (`@coding-solo/godot-mcp`) is in the user config; restart Claude Code to load it.

## How to test (never pop a window or take the cursor)
- Logic: `perl -e 'alarm 150; exec @ARGV' ~/Applications/Godot.app/Contents/MacOS/Godot --headless --path godot -- --qa /tmp/x` prints PASS/FAIL and `QA ALL PASS`. Add `--demo` for the scripted mission, `--as Joshua` to play it as Joshua.
- Video: the hidden copy `~/Library/Caches/GodotQA.app` with `--position 20000,20000 --resolution 1280x720 --fixed-fps 30 --write-movie out.avi -- --qa out/s --demo`, then ffmpeg to mp4. The `/gameqa` skill wraps this.
- New assets need `Godot --headless --path godot --import` first. One Godot at a time.

## Grade (2026-12-09)
GTA 3 B-, GTA 4 C-, GTA 5 D, GTA 6 F. Strong: real map, two heroes, a full mission loop, radar and map. Weak: blocky facades, no traffic, no health or fail states, one mission, no interiors.

## Next, in order
Full ranking (13 items) is in roadmap.md "Godot next, in order"; the reasons and the genre research are in `docs/GAP-MATRIX.md`.
1. Cash on the HUD, mission rewards from `docs/STORY.md`, saved with the game.
2. Health and WASHED OUT: health on the HUD, damage, respawn at VGH or the mission marker with a cash fee.
3. BOOKED: at 2+ stars, on foot within 8 m of a stopped cruiser for 3 s, respawn at VPD on Cambie, lose some cash.
4. Waypoints on the big map with a GPS route on the radar; missions reuse it.
5. Mission table and step runner in `action.gd` (Dad's Hard Drive moved onto it unchanged), plus `timer`, `lose_stars`, `hold`.
6. Seed Round, then Burrard Bridge, Rush Hour, then Repo, on the runner.

## Restart prompt
```
/loop Vancouver Vice Godot loop: read docs/LOOP-HANDOFF.md and roadmap.md, fix the top gap against GTA V in godot/, prove it with headless QA (--qa, --demo) and a GodotQA video, send the video, then commit, tag a release and reinstall the Dock app. Never pop windows or take the cursor. Stop at 85% five-hour usage.
```
