# Vancouver Vice loop handoff (2026-12-09)

## What the loop is
The native game is Godot 4.7 (`godot/`). It runs on Mac, Windows and Linux, and opens the Unreal build on Apple Silicon Macs with 16 GB or more (`godot/scripts/engine_pick.gd`). Phones get the three.js browser game (`site/play.html`). Each pass closes one gap between the Godot game and GTA V, proves it headless, records a video, and ships a release.

## Where things stand (v2.7.0 released)
- Two heroes on Tab: Joshua (downtown) and Dad (Brian, Kitsilano). Walk, run, jump, shoot, steal and drive cars, wanted stars, VPD cruisers that chase.
- Missions are data in `action.MISSIONS` run by one step runner: Seed Round (Joshua) and Dad's Hard Drive (Dad). Story for the rest is in `docs/STORY.md`.
- Traffic (`traffic.gd`): 14 rail cars on the GPS graph near the player, queueing, honking, U-turns when blocked, carjack on E.
- City: buildings with interior-mapped windows, brick, frames, corner shading and tower names; leafy trees (some cherry blossom) from `foliage.gdshader`; cloud sky from `sky.gdshader`; tonemap white 2.0 for the Mobile renderer.
- HUD: radar, full map on M with GPS, objective, banners, stars, cash, health.

## How to test (never pop a window or take the cursor)
- Logic: `perl -e 'alarm 150; exec @ARGV' ~/Applications/Godot.app/Contents/MacOS/Godot --headless --path godot -- --qa /tmp/x` prints PASS/FAIL and `QA ALL PASS`. Add `--demo` for the scripted mission, `--as Joshua` to play it as Joshua.
- Video: the hidden copy `~/Library/Caches/GodotQA.app` with `--position 20000,20000 --resolution 1280x720 --fixed-fps 30 --write-movie out.avi -- --qa out/s --demo`, then ffmpeg to mp4. The `/gameqa` skill wraps this.
- New assets need `Godot --headless --path godot --import` first. One Godot at a time.

## Grade (2026-12-09, v2.7.0)
GTA 3 B, GTA 4 C, GTA 5 D+. Driving/autopilot A-, missions B+, HUD B, city layout B, buildings B-, trees and sky B-, street life C+ (traffic, no lights yet), combat C (guards stand still).

## Round log
- v2.5.0: Seed Round, missions per hero, GPS fixes.
- v2.6.0: traffic, camera and tree fade fixes, grid lookups, interior-mapped windows, brick, frames, tower names, pause banner fix, QA clock clamp.
- v2.7.1: taxi and van traffic bodies (Higgsfield image to Meshy GLB, 38 credits each), fitted at load by `action.car_body()`; about 100 credits left.
- v2.7.0: cloud sky shader, leafy trees with cherry blossom and branches, tonemap for Mobile, corner AO, piers and window margins (UV2 per wall). No frame cost (6.6 ms vs 6.7 ms with vsync off).

## Tips
- `--fixed-fps 60` on a headless `--demo` runs about 10x faster than real time (Seed Round 154 s of play in ~20 s).
- A demo log line every 5 s prints step, position, speed and heading; a stuck car shows as the same position over and over.
- Every video sent to Joshua comes with a list of what improved since the last one.
- GPU cost: run the GodotQA render with `--disable-vsync`; the BENCH play line then measures real frame time. Compare against `git stash`.
- Godot tips from the research agent: Mobile has no SSAO (fake it in shaders), 8 lights per mesh (pool real lights), shader prewarm behind loading, physics interpolation for iMac jitter, IDM car following.

## Next, in order
0. Ben (Joshua's brother) as a third hero: Joshua is dropping a face rotoscope zip in ~/Downloads. Build him like Dad (Higgsfield character, then a rigged Meshy GLB on the same 24-bone rig).
1. Burrard Bridge mission (Joshua), then Rush Hour, then Repo (Dad, the F3 van).
2. Day and night: sun cycle, lit windows and street lamps at night (pool a few real lights), wet roads in rain.
3. Traffic lights at big junctions and IDM following; police tiers; guns and fists.
4. Before selling (money.md): parody brand names on towers and shops.

## Restart prompt
```
/loop to A+: Vancouver Vice Godot loop. Read docs/LOOP-HANDOFF.md and roadmap.md, do the top item in godot/, prove it with headless QA (--qa, --demo, --fixed-fps 60), record a GodotQA video, send it with a list of what improved, then commit, push and tag a release. Focus on efficiency, reliability and bugs as well as features. Higgsfield sparingly. Never pop windows or take the cursor. Stop at 85% five-hour usage.
```
