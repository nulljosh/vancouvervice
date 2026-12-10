# Vancouver Vice loop handoff (2026-12-09, evening)

## What the loop is
The native game is Godot 4.7 (`godot/`). It runs on Mac, Windows and Linux, and opens the Unreal build on Apple Silicon Macs with 16 GB or more (`godot/scripts/engine_pick.gd`). It ships from one branch to every screen: touch controls (`touch.gd`) for phones and tablets, an iOS app (`ios.yml` builds and tests it in the cloud, since the iMac's Xcode 15 can't), and the browser build at `/native/`. The three.js game (`site/play.html`) stays as the light fallback. Each pass closes one gap between the Godot game and GTA V, proves it headless, records a video, and ships a release.

## Where things stand (2.16.0 in progress, 2026-12-09 evening)
- Shipped today: 2.13 the Lower Mainland (20 towns plus the half-scale Highway 1 corridor), 2.14 heroes keep their own town, 2.15 guns on the street (6 kinds), food pickups, stamina, smaller radar.
- In the working tree, not yet released (2.16.0): settings in five tabs (Graphics with quality presets and FSR render scale for the 5K iMac, Controls, Sound, Game, Saves), three save slots with Save and Load in Settings and the pause menu, a six-card first-run tutorial (`main.TUTORIAL`, `tutorial_start`), car radio with twelve original stations (`tools/make_radio.py`, `audio.RADIO`, `,` and `.`), engine health apart from the body (`damage.engine`, stalls at 0, the second HUD bar in a car), a smaller HUD (money only on the map, key hints off by default), aim assist, guns no longer auto-swap on pickup.
- Map work in flight: Blaine (through the Peace Arch crossing), Horseshoe Bay, Squamish and Whistler (`tools/osm.py` AREAS, `tools/corridor_links.py` LINKS and the Sea-to-Sky TRUNK box). Run `python3 tools/godot_data.py` after.
- Release CI now also builds a Mac DMG, Linux ARM64 (for Joshua Tree on the Pi) and a Web export (`VancouverVice-web.zip`). The web build still has to go on the site (watch the 25 MiB Workers asset limit; R2 if the wasm or pck is bigger).
- Landing page: house layout (lp- classes), trailer, facts, play in page, FAQ, Keyrate-style footer with a glyph band (`site/footer-band.js`). Graded A-: needs a trailer cut from new footage, and download links for DMG, ARM64 and the web build.
- Known: Joshua's Genius Bar demo bot sometimes circles in the chase and gets booked (bot steering, not the mission).
- Order after 2.16: web build on the site, then iOS (touch controls shared with web), robberies (corner stores, pharmacies, banks from `pois`), autopilot hotkey, then the 3.0 items in roadmap.md (witnesses, traffic lights, walker states, day and night).
- Recording: `--write-movie` runs minimize their window (main.gd `_ready`), so nothing pops up. Record at `--fixed-fps 8` and play back at 40 fps for 5x drives.

## Earlier (v2.7.0)
- Two heroes on Tab: Joshua (downtown) and Dad (Brian, Kitsilano). Walk, run, jump, shoot, steal and drive cars, wanted stars, VPD cruisers that chase.
- Missions are data in `action.MISSIONS` run by one step runner: Genius Bar (Joshua, Apple Store), Dad's Hard Drive (Dad) and No Pay, No Door (Ben, the work van). No crypto anywhere: Joshua asked for it gone. Story for the rest is in `docs/design/story.md`.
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
- v2.11.0: police scale 2/3/4 cruisers, roadblocks at 4 stars (`_roadblocks`), cops shoot at 3+, stars fade only out of sight; body-count stars (`heat`); thieves shoot back (`fire_at_hero`); `chase` mission step (traffic.flee car, rubber-bands past 80 m, lost at 320 m); props.furniture() signals + hydrants; ped.gdshader clothes; camera lean, slow-mo, mission-pass orbit; parked flank = scrape. Demo car is undamageable (`D.own_scale = 0`) because the autopilot crashes constantly.
- v2.10.0: damage.gd: crashes dent both cars (mesh vertices), knock the other one loose, smoke under 55 hp, fire under 25, boom 5 s later, charred wrecks; rounds hit walls (physics ray), cars (box test) and peds; recoil, 12-round magazine, R reloads. `--demo --crash` records the reel. Tuning: crash dmg (v-6)*2.2.
- v2.9.1: engine was a pure tone that wailed like a siren with speed; tools/make_car_audio.py makes a rumble engine and a real wail siren. Cap logo is an interlocked LA (Joshua wants the real Dodgers cap; MLB trademark risk if sold, swap before a store launch).
- v2.9.0: Genius Bar replaces Seed Round (Apple Store start and finish, FastFollow app-cloner villain); Ben's first job No Pay, No Door (van body for mission cars, demo prefers the mission car); Dodger-blue cap with a white VV logo; STORY de-crypto'd. Site deploy works from here when Joshua asks.
- v2.8.1: Blender installed (~/Applications, 4.5 LTS Intel); tools/snapback.py builds the cap; Ben wears it backwards (hat_back); BEN_ROAM demo for Ben (Yaletown to English Bay, about 3.5 min, passes 2 of 2).
- v2.8.0: Ben, third hero (Meshy rigged GLB from his face scan, 44 credits, about 57 left), blue snapback built in code, Tab cycles three heroes, QA close-up shot s_8.
- v2.7.1: taxi and van traffic bodies (Higgsfield image to Meshy GLB, 38 credits each), fitted at load by `action.car_body()`; about 100 credits left.
- v2.7.0: cloud sky shader, leafy trees with cherry blossom and branches, tonemap for Mobile, corner AO, piers and window margins (UV2 per wall). No frame cost (6.6 ms vs 6.7 ms with vsync off).

## Tips
- `--fixed-fps 60` on a headless `--demo` runs about 10x faster than real time (Seed Round 154 s of play in ~20 s).
- A demo log line every 5 s prints step, position, speed and heading; a stuck car shows as the same position over and over.
- Every video sent to Joshua comes with a list of what improved since the last one.
- GPU cost: run the GodotQA render with `--disable-vsync`; the BENCH play line then measures real frame time. Compare against `git stash`.
- Godot tips from the research agent: Mobile has no SSAO (fake it in shaders), 8 lights per mesh (pool real lights), shader prewarm behind loading, physics interpolation for iMac jitter, IDM car following.

## Next
The ordered list lives in roadmap.md now. Older notes:
0. Ben shipped in v2.8.0 (godot/assets/ben.glb, procedural snapback in player._hat on the head bone, fitted from the head_end and headfront bones). Next for Ben: his own missions (ask Joshua what Ben is like), a crew card on the landing page if Joshua wants his likeness there. Build notes: done so far: face stills from his Live Link Face clip (scratchpad only, not in the repo), Higgsfield A-pose render (job e4fe8263-218d-4356-bb46-13c539e91c11), Meshy v7 rigged GLB job 2abe42c9-5b0e-4af6-9df5-0fe18ac5fd59 (44 credits, about 57 left). Next: download to godot/assets/ben.glb, import, add "Ben" to main.HEROES with anims_from joshua.glb like Dad, make Tab cycle Joshua, Dad, Ben, add QA checks, render and send a video. Keep his photos out of the public repo.
1. Burrard Bridge mission (Joshua), then Rush Hour, then Repo (Dad, the F3 van).
2. Day and night: sun cycle, lit windows and street lamps at night (pool a few real lights), wet roads in rain.
3. Traffic lights at big junctions and IDM following; police tiers; guns and fists.
4. Before selling (money.md): parody brand names on towers and shops.

## Restart prompt

/loop Vancouver Vice roadmap loop: read docs/LOOP-HANDOFF.md and roadmap.md, take the top "Next" item (0 is Every screen: iPhone, web /native/, touch), build it, prove it with headless QA and a video per platform (desktop off-screen GodotQA, web in headless Chrome on desktop and iPhone viewports, iOS via the ios.yml cloud simulator), grade it, fix until A+, then update CHANGELOG, roadmap, landing page and this file, commit and push. Check ~/.claude/usage.json every round; wrap up and /save at 90% five-hour usage.

## Gaps from the video review (2026-12-09, 8 videos, 2.5.0 to 2.9.2)
Ranked by how much they make it read as a prototype:
1. Dead streets: few cars, clone peds in yellow, no parked cars at the curbs, no street furniture (lights, signals, bus stops, signs), roads look too wide and blank.
2. Police have no teeth: missions pass at 5 stars, 1 or 2 cruisers trail behind and are rarely on screen, no roadblocks; light bars wash the whole street purple.
3. Camera: same chase cam for 80% of every video, no speed FOV or lag, clips through trees; no mission intro or outro shots.
4. Missions are mostly "drive to the marker" (about 75% of each video is straight driving); villains never appear on screen; chase and tail steps aren't built.
5. Weather mismatch: the rain bed plays under a sunny sky; no rain on screen, no wet roads, always noon.
6. Facades repeat the same window grid; shop names float as Label3D and can fill the screen when you pass close.
7. Audio: no car radio, no tyre or crash sounds, no voices.
