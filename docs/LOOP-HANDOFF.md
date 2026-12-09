# Vancouver Vice loop handoff (2026-12-09)

## What the loop is
The native game is Godot 4.7 (`godot/`). It runs on Mac, Windows and Linux, and opens the Unreal build on Apple Silicon Macs with 16 GB or more (`godot/scripts/engine_pick.gd`). Phones get the three.js browser game (`site/play.html`). Each pass closes one gap between the Godot game and GTA V, proves it headless, records a video, and ships a release.

## Where things stand (v2.4.0 released, step runner on main)
- Two heroes on Tab: Joshua (downtown) and Dad (Brian, Kitsilano, Higgsfield/Meshy model). Walk, run, jump, shoot, steal and drive cars, wanted stars, VPD cruisers that chase.
- One mission, Dad's Hard Drive, as data in `action.MISSIONS` run by a generic step runner. The story for ten more is in `docs/STORY.md`.
- The city is built from `site/data/downtown.json`: buildings in heritage house colours and tower glass, roads, parks, water, MultiMesh trees and lamps (`props.gd`), Harbour Centre, Canada Place, BC Place, Science World, North Shore mountains, real shop signs, clouds and gulls.
- HUD: radar minimap and full-screen map on M (`minimap.gd`), objective, banners, stars, crosshair. Settings cover mouse, invert, FOV, camera distance, minimap, view distance, shadows, audio and full screen.
- Camera: over-the-shoulder aim on right-click, look back on C, speed FOV, gamepad look. Shooting uses `aim.gd`, a SkeletonModifier3D that raises both arms down the aim line over the walk or idle.
- Pedestrians: two models made for the game (`godot/assets/peds/`), 22 at a time.
- Godot MCP (`@coding-solo/godot-mcp`) is in the user config; restart Claude Code to load it.

## How to test (never pop a window or take the cursor)
- Logic: `perl -e 'alarm 150; exec @ARGV' ~/Applications/Godot.app/Contents/MacOS/Godot --headless --path godot -- --qa /tmp/x` prints PASS/FAIL and `QA ALL PASS`. Add `--demo` for the scripted mission, `--as Joshua` to play it as Joshua.
- Video: the hidden copy `~/Library/Caches/GodotQA.app` with `--position 20000,20000 --resolution 1280x720 --fixed-fps 30 --write-movie out.avi -- --qa out/s --demo`, then ffmpeg to mp4. The `/gameqa` skill wraps this.
- New assets need `Godot --headless --path godot --import` first. One Godot at a time.

## Grade (2026-12-09, v2.5.0)
GTA 3 B-, GTA 4 C-, GTA 5 D. Video grades: driving/autopilot A-, missions B+, HUD B, city layout B, buildings C-, trees and sky D+, street life D (no traffic), combat C (guards stand still).

## Round log
- v2.5.0 (shipped, tagged): Seed Round for Joshua, missions per hero saved on pass, GPS skips roads under buildings and starts from a drivable point, demo autopilot follows the road route.
- Next round (uncommitted until its video passes): camera no longer whips through walls in the demo (rate-limited turns), hero hides when a wall pulls the camera into his head, trees dither out near the camera, gull look_at error spam fixed, spawn lookups on the 50 m grid (QA frame 393 ms to 13 ms, lookups 0.08 ms).

## Tips
- `--fixed-fps 60` on a headless `--demo` runs about 10x faster than real time (Seed Round 154 s of play in ~20 s).
- A demo log line every 5 s prints step, position, speed and heading; a stuck car shows as the same position over and over.
- Every video sent to Joshua comes with a list of what improved since the last one.

## Next, in order
1. Commit and push the round above once its video passes; send the video with the improvement list.
2. Traffic (roadmap 7): 12 to 20 cars driving the GPS road graph with the demo's pure-pursuit follower, slowing for the car ahead and the hero.
3. Police tiers (8), guns and fists (9).
4. Looks: sky panorama, better trees and facades, using Higgsfield sparingly.
5. Burrard Bridge, Rush Hour and Repo missions.

## Restart prompt
```
/loop to A+: Vancouver Vice Godot loop. Read docs/LOOP-HANDOFF.md and roadmap.md, do the top item in godot/, prove it with headless QA (--qa, --demo, --fixed-fps 60), record a GodotQA video, send it with a list of what improved, then commit, push and tag a release. Focus on efficiency, reliability and bugs as well as features. Higgsfield sparingly. Never pop windows or take the cursor. Stop at 85% five-hour usage.
```
