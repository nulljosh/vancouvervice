# Vancouver Vice, Godot build

Godot 4.7, Mobile renderer, GL fallback. `main.tscn` is one Node3D running `main.gd`; every other node is built in code at runtime.
Deeper reference: `docs/tech/godot-architecture.md`. Look and feel: `docs/design/style.md`. Missions to build: `docs/design/story.md`.

## Scripts (godot/scripts)
- `main.gd`: root. Flow states (`boot`, `intro`, `title`, `play`, `pause`, `map`), sky, sun and fog, the `HEROES` table, input actions, saves and settings, the title fly-over camera, and the QA harness (`_qa`, `_demo`).
- `city.gd`: turns an area's map (`data/<area>.json`) into ground, water, parks, lots, roads with sidewalks and paint, and chunked building meshes with collision. Answers `blocked(p)`, `street(p)`, `open_spot(p)`, `road_points_near(p, r)`.
- `city.stream(eye, hero)`: building meshes and collision exist only within the view distance, in 250 m chunks, called every frame by `main._process`. `blocked()` and the other look-ups always cover the whole map. Code that puts the hero down somewhere far and needs walls in the same frame calls `city.near(p)` first.
- `building.gdshader`: procedural facades (windows, shopfronts, cornices) from world position. No textures. Reads the global `night` (project.godot `[shader_globals]`) to light windows after dark.
- `city._dressing()`: awnings over shop bays and balconies under windows, placed on building.gdshader's grid (its hash ported as `_h1`), street-facing walls only, MultiMeshes per chunk culled at 280 to 300 m.
- Day, night and weather live in `main.gd`: `clock` (24 real minutes a day), `DAY_KEYS` and `_daylight()` set sky, sun or moon, fog and ambient every 4 s; `rain` and `_weather()` grey it down and draw `rain.gdshader` streaks on two cylinders round the camera. Both ride along in saves and handoffs. QA keeps 1 pm and dry unless `--hour 21` or `--rain`.
- Headless QA never compiles shaders. The Web build workflow compiles them under xvfb with GL and fails on `SHADER ERROR`, before anything deploys.
- `props.gd`: MultiMesh trees and lamps, landmarks (Harbour Centre, Canada Place, BC Place, Science World), North Shore mountains, real shop signs from `pois`, clouds and gulls. `props.at(lat, lon)` converts to map metres.
- `action.gd`: everything on the street. Pedestrians, parked cars, driving, pistol, wanted stars, VPD cruisers, and the missions: a `MISSIONS` data table and one step runner (`run_mission`, `_mission`, `_enter`). The `auto` dict fakes input for the demo.
- `damage.gd`: car damage (per-car hp, mesh dents, smoke, fire, explosions, knocked cars sliding) and bullet impacts. `action.shot_ray()` finds what a round hits: ped, car or world (physics ray).
- Walking into a pedestrian bumps them (`action._bump`): you can't pass through, running knocks them back. Getting in and out of a car is animated (`_get_in`, the exit in `use()`), and Tab switching flies the camera up, across and down (`main.switch_to`). All three skip their waits in headless QA.
- `shops.gd` (4.0, town maps only): Hollow Point Arms gun store (door ring on the sidewalk at the real gun/pawn/shop POI nearest the middle of town; 1 to 6 buy `GOODS` while it is open), the respray bay on a street 120 to 450 m off (`respray(car)`: fixes hp, engine, smoke and dents via damage.gd's `orig` mesh meta, repaints sedans, clears stars, $100, refused with a cruiser within 60 m), and cash drops from `action.kill()`. `main.armour` soaks `action.hurt()` first. Corner stores: up to 10 per town at grocery/pharmacy POIs, `try_rob()` on E (shops gets `use` before action.gd), 8 s hold-up, 600 game-second cooldown. Counter rows are Buttons; touch.gd hands taps to `shops.tap()`. Safehouses: `homes` (downtown at each hero's `HEROES.at`, else one per town), `home_save()` on the door (no stars: save, heal, keep the car on the GARAGE pad in `main.garage`, which rides saves and handoffs; `_garage_out()` puts it back, meta `keep` stops action.gd culling it). Respray upgrades while `bay_open`: `UPGRADES` metas `engine_lvl` (action._drive top speed and pickup) and `plate` (damage.hit halves). Gas stations: `gas` (up to 3 per town, built by `_gas()` on a clear lot behind a `city.big_kerb` point on primary, secondary or trunk roads); the kiosk is a `stores` entry with `gas: true` (bigger take, 3 stars); pumps are StaticBodies that `shot()` (action.shoot on a world hit), `blast()` (action._blast) or a car above 6 m/s blow up, chaining to the other pump, back after `PUMP_BACK`. Clothes: `threads` (up to 4 per town at clothes POIs), `dress(i)` from `HATS` sets `main.outfits[who]` (saved, carried) and `player.set_hat()`; 1 or 2 stars with no cruiser in 60 m clear. Walk-in stores: `go_in()` on E in the ring of the gun store, a THREADS or one of `parlours` (barbers, cafes, a pawn shop) builds that kind's room (`_furnish()`) at `ROOM_Y` right above its door, so 2D checks (`action.here()`) still work inside; anything comparing 3D distance to the hero must allow for that height. `leave()` on the mat, `inside` and `door` say where he is, saves use `door`. `serve(i)` sells `CUTS` (`main.hair[who]`, `player.set_hair()`, saved and carried), `CAFE` and pawns guns. Minimap G, R, H, C, B, F, P and $ icons (yellow $ for gas). QA: `_qa_shops`, `_qa_stores`; reel `--demo --shops` (`_shops_demo`).
- `loot.gd`: pickups on the sidewalks, one spot per 180 m square from `city.kerb_pts`: food (+40 health, only when hurt) and guns (`action.give_weapon`). Nodes stream in within 260 m; taken spots come back after 90 s (food) or 180 s (guns). Guns are the `action.WEAPONS` table (`pick_weapon`, `next_weapon`, `_blast` for the launcher). Stamina lives on `player.gd` (`stamina_tick`).
- `ped.gdshader`: walker clothes. Recolours ped_f's yellow jacket, ped_m's grey hoodie or ped_b's olive bomber per walker (`action.PED_TOP`); the other walkers keep their own clothes. `action._dress()` sets it. New walkers: docs/tech/assets.md.
- `player.gd`: the hero CharacterBody3D. Camera rig (SpringArm), `wear()` a GLB, foot grounding, arm fix, pistol on the hand bone. Static helpers `curb()` and `face_open()`.
- `touch.gd`: phone and tablet controls (floating stick, drag to look, FIRE/JUMP/AIM/CAR/RUN/SWAP/MAP/pause buttons). Only on mobile, phone browsers or `--touch`; sets `Engine` meta `touch`, which stands in for mouse capture in the shoot and aim gates.
- `aim.gd`: SkeletonModifier3D that lays a two-handed pistol stance over any clip.
- `minimap.gd`: radar and full map (M). Map rasterised once in a SubViewport, shown through a shader; metres per pixel grow on big maps (the corridor) to stay under 8192 px.
- `ui.gd`: CanvasLayer for loading card, opening, title, pause, settings and HUD labels. Holds the COMIC ink shader.
- `audio.gd`: Master, Music and SFX buses, title theme, rain bed, footsteps, gulls, UI clicks, and the score (`_score`): cruise in cars, mission loop, chase stems by stars. Music comes from `tools/make_music.py` (see `docs/design/music.md`).
- `engine_pick.gd`: autoload. Hands off to the Unreal app on Apple Silicon with 16 GB if it is installed. Skipped with `-- --engine=godot` or `--qa`.

## The Lower Mainland (areas and handoff)
- Every town is its own map in `data/` (`python3 tools/godot_data.py` copies them from `site/data/` and writes `data/areas.json`: origin, scale and road bounds of each). `corridor` is Highway 1 and the big roads from the North Shore to Chilliwack at half scale; `tools/corridor_links.py` adds the roads into White Rock, Richmond, Abbotsford and Harrison.
- `main.JOINED` lists maps that load as part of a neighbour: `kits` adds Kitsilano west of 123.165 W to downtown (`_join()` moves it into downtown's metres and matches the road ends so the GPS crosses the seam). It has no entry in `areas.json`. A host can list several maps, on any side; each adds only what the ones before it don't cover.
- `main._edge()`: drive past a town's road bounds and `_handoff()` writes `user://handoff.json` (area, lat, lon, heading, speed, car kind, hero, cash, stars) and reloads the scene; the corridor hands you into any town whose box (150 m inset) you drive into. `_from_handoff()` puts you back in the same car on the nearest road. A mission keeps you in town. The save remembers the area. Story missions run downtown only for now.
- Downtown landmarks (Harbour Centre, Canada Place...) only build when the origin is downtown's.
- Each hero has a town (`main.hero_areas`, saved as `areas`); `spots` are in that town's coordinates. Tab to a hero in another town reloads into it (`_reload_to` with `switch`, the drone drops onto him in `_from_handoff`). `_carry`/`_uncarry` move the crew's spots and towns across every reload; `x_*` metas carry QA state. QA: `--demo --as Joshua --cross`.
- Each map's coordinates are local to its own `origin` (and `scale`); convert between maps with `main.to_latlon()` and `main.from_latlon()`, never the downtown formula below.

## Conventions
- Map coords (downtown): metres, +x east, +z south, origin 49.2833, -123.1187. `x = (lon + 123.1187) * 72614`, `z = -(lat - 49.2833) * 111200`. 2D positions are `Vector2(x, z)`.
- Yaw: 0 faces north (-z). Forward is `Vector2(-sin(yaw), -cos(yaw))`. To face direction `d`: `yaw = atan2(-d.x, -d.y)`. Same for `player.yaw`, `action.car_h` and cop headings. Hero GLBs face +z, so `model.rotation.y = yaw + PI + turn`. The sedan's nose points down -X (`CAR_TURN = -PI/2`).
- `data/downtown.json` (copied from `site/data/`, gitignored): `origin [lat, lon]`; `buildings [{p, h, n}]`; `roads [{p, w, n, k}]` (`k` is the OSM highway kind); `parks`, `water`, `lots` as lists of rings `[[x, z], ...]`; `pois [x, z, kind, name]`; `rail [{p, n}]`; `stations [x, z, name]`.
- Flat layers sit a few cm apart (`Y_WATER` to `Y_PAINT` in city.gd) so they never z-fight.

## Test (headless, no window)
- Logic: `perl -e 'alarm 150; exec @ARGV' ~/Applications/Godot.app/Contents/MacOS/Godot --headless --path godot -- --qa /tmp/x`. Prints `PASS`/`FAIL` lines, `BENCH`, then `QA ALL PASS`. Exit code 1 on any fail.
- Add `--demo` after the qa path to play the hero's next mission by script (Dad's Hard Drive by default, `--as Joshua` for Genius Bar, `--as Ben` for No Pay, No Door, or `--mission <id>`; add `--crash` for the 30 s crash and gunfire reel). Add `--fixed-fps 60` before `--path` to run it about 10x faster than real time.
- Traffic lights: `traffic.gd` `sig_state`/`red_ahead` (24 s cycle per junction cell, cars stop 9 m short; fleeing cars run them) and `signal.gdshader` on the props lamps read the same `action.clock` (global `sig_clock`). QA: `_qa_signals`.
- `traffic.gd`: rail cars on the GPS graph (`map.astar`), so they never touch buildings. `_qa_traffic` checks they move, never overlap and can be carjacked.
- Video off-screen: `~/Library/Caches/GodotQA.app/Contents/MacOS/Godot --path godot --position 20000,20000 --resolution 1280x720 --fixed-fps 30 --write-movie out.avi -- --qa out/s --demo`, then ffmpeg to mp4. GodotQA.app is `LSUIElement`, so no Dock icon and no focus. Without `--demo` it also writes `out/s_0.png` to `s_7.png`.
- Full pass with shots, video and an audio check: `sh tools/qa_capture.sh` (or the `/gameqa` skill).
- New or changed assets: `~/Applications/Godot.app/Contents/MacOS/Godot --headless --path godot --import` first.
- The long drive: `--demo --as Joshua --drive-to brookswood` (any area id) starts in a car downtown and follows the GPS across maps, through every handoff, until it arrives; about 30 minutes headless. Cops and damage are off in this run: it tests the route.
- Every new feature gets a `check.call(ok, "what")` in `_qa()` or `_demo()`.

## Build and release
- Local app: `sh tools/godot_app.sh` makes `godot/export/Vancouver Vice.app` (no export templates needed).
- Release: bump `config/version` in `godot/project.godot`, `application/short_version`, `version`, `file_version` and `product_version` in `godot/export_presets.cfg`, add a `CHANGELOG.md` entry, then push a `v*` tag. `.github/workflows/release.yml` exports Mac, Windows and Linux with Godot 4.7.2, reruns the headless QA and attaches the zips.

## Rules
- Never pop a window, take the cursor or steal focus. Headless or off-screen only. `_grab()` never captures the mouse in QA runs, and audio is muted in QA unless recording a movie.
- One Godot at a time. The target Mac has 8 GB.
- Every Godot run on the 8 GB iMac goes through `sh tools/vv_guard.sh [--render] [--max S] -- <cmd>`: one run at a time, killed under 20% free RAM or on swap, paused when the GPU passes 85% (movie mode never shows it). The two kernel panics of 2026-12-10 were WindowServer hangs with Chrome running, not Godot, but the guard stays.
- Type GDScript vars explicitly when the value comes from an untyped dict or array: `var p: Vector2 = spots[name]`, not `:=`. Inference fails on Variants and breaks the whole script.
- Blender 4.5 LTS (Intel) is in `~/Applications/Blender.app` on the iMac. Props built in code: `Blender -b --factory-startup --python tools/snapback.py -- godot/assets/snapback.glb`.
- Draco-compressed GLBs can't import. Re-export without Draco.
- After editing anything inside an installed .app, re-sign it: `codesign --force --deep -s - "<App>.app"`.
- QA runs save to `user://qa_save.json`, never the player's `user://save.json`.
- Satire targets tech bros, developers and the rent, never vulnerable people. No text in icons.
