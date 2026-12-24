# Godot build: how it works

The native game in `godot/`. Godot 4.7, Mobile renderer, falls back to OpenGL 3 on old GPUs. Short version and rules: `godot/CLAUDE.md`.

## Scene tree

`main.tscn` holds one node. Everything else is made in code by `main.gd` `_ready()`, in this order:

```
Main (Node3D, main.gd)
├─ WorldEnvironment            procedural sky, ACES tonemap, fog, neutral ambient fill
├─ DirectionalLight3D (sun)    2 shadow splits, 120 m shadow distance
├─ UI (CanvasLayer 10, ui.gd)  loading, intro, title, pause, settings, HUD labels
│  └─ Minimap (Control, minimap.gd)  first child, so menus draw over it
│     ├─ SubViewport           the whole map, rendered once
│     └─ ColorRect (disc)      shader window onto the map texture
├─ Audio (Node, audio.gd)
├─ City (Node3D, city.gd)      ground, flats, roads, building chunks, StaticBody3D collision
├─ Props (Node3D, props.gd)    MultiMesh trees and lamps, landmarks, mountains, sign pool, clouds, gulls
├─ Action (Node3D, action.gd)  peds, cars, cops, tracers, mission markers (all added as children at runtime)
├─ Camera3D (drone)            fly-over for intro and title
└─ Player (CharacterBody3D, player.gd)   made on the first New game or Continue
   ├─ CollisionShape3D (capsule 0.35 x 1.8)
   ├─ cam_pivot (top_level) / SpringArm3D (sphere probe) / Camera3D
   └─ model (the hero GLB) / Skeleton3D / aim.gd modifier, ArmFix, BoneAttachment3D pistol
```

`engine_pick.gd` is the only autoload. It runs before Main and may hand off to the Unreal app and quit.

### Flow
`main.state` drives everything: `boot` (loading card while the city builds on the main thread), `intro` (about nine seconds of panels, any key skips), `title`, `play`, `pause`, `map`.
- `show_title()`, `new_game()`, `continue_game()`, `_start()`, `pause_game()`, `resume()`, `open_map()`, `close_map()`, `to_title()`, `quit_game()` are the only transitions.
- `_freeze(on)` stops player physics, input and animation for pause and map.
- `_dusk(true)` gives the intro and title a pink dusk sky. `_dusk(false)` is the clear day in game.
- `_become(name)` swaps the hero model in place (Tab). It saves the old hero's spot, wears the new GLB, and starts Dad's mission the first time Brian appears.

## From downtown.json to meshes

`main.gd` loads `res://data/downtown.json` (falls back to `../site/data/downtown.json`). The file is about 6.8 MB: 17,659 buildings, 19,483 roads, 11,397 water rings, 499 parks, 1,078 lots, 4,146 POIs, 74 rail lines, 14 stations. `tools/osm.py` makes it from OpenStreetMap (footprints from Overture).

`city.build(d)` runs in this order:
1. `_ground()`: a 20 km grey plane plus a `WorldBoundaryShape3D` floor.
2. `_flats()` for water, parks and lots. Each polygon is cleaned by `_poly()` (drops duplicate points), triangulated by `_tris()` (falls back to the convex hull if the ear-clipper fails), and merged into 1 km chunks with vertex colours.
3. `_roads()`. First it finds junctions (points shared by two or more drivable roads). Then for each road:
   - asphalt quad strips at `Y_ROAD`, sidewalks 2.4 m wider at `Y_WALK`, wedge fans on the outside of bends;
   - centre and edge paint on roads 10 m and wider, stopping short of junctions (`_paint`);
   - `kerb_pts` every 16 m just behind the kerb, clear of junctions (for trees and lamps);
   - `_drive`: drivable centreline segments in a 50 m grid (`GRID`);
   - `_streets`: named segments in the same grid, for `street(p)`;
   - `_road_pts`: midpoints of named primary to residential roads longer than 20 m, for spawns.
   Road layers are merged into 500 m chunks so the camera can cull them.
4. `_buildings()`. Footprints under 4 m² are dropped. Low buildings (under 40 m) with more than 12 m of drivable road inside them are dropped too (canopies and bridges mis-tagged as buildings). Each one is extruded to its height `h` (minimum 3 m) with a flat roof. Colour comes from `HOUSE` (under 12 m), `PALETTE` (12 to 40 m) or `TOWER` (over 40 m), picked by a seeded RNG (seed 604) so the city looks the same every run. UV carries `(seed, height)` for the facade shader. Geometry is merged per 250 m chunk (`CHUNK`) into one ArrayMesh with `building.gdshader`, plus one `ConcavePolygonShape3D` per chunk for collision. `_buildings()` only files the footprints; `stream()` makes each chunk as it comes into view and frees it once it is well past.

### Spatial queries
All are 2D on `Vector2(x, z)`:
- `blocked(p)`: point in any building footprint. Footprints are indexed in the 50 m grid by bounding circle, so it is a handful of point-in-polygon tests. Used for walking peds, cars, cops, spawns, the camera and QA.
- `street(p)`: name of the nearest named road within 40 m (searches the 3 x 3 cells around p).
- `open_spot(p)`: nearest `_road_pts` entry that is not inside a building.
- `road_points_near(p, r)`: all clear road points within r.
- `player.gd` `curb(city, p)`: steps a road midpoint sideways onto the sidewalk, just off the building line.
- `player.gd` `face_open(city)`: turns the hero to the longest clear line of sight.

The player and the camera collide with the real building chunks (physics). Peds, cars and cops use `blocked()` only, with a look-ahead at the bumper or toes.

## Street action (action.gd)

- **Peds**: up to 22 (`MAX_PEDS`), spawned every second on the curb near road points 15 to 70 m away, freed past 110 m. Two models in `assets/peds/` share Joshua's 24-bone rig and borrow his animation library. They walk along `street_dir()`, turn around at walls, panic and run within 25 m of a killing.
- **Cars**: up to 6 parked sedans (`MAX_CARS`) 3.2 m off the lane centre, freed past 160 m. E enters the nearest within 4.5 m (one star), E again exits on the kerb side. `_drive()` is a simple arcade model: speed toward throttle times top speed (19, or 26 with Shift), steering scaled by speed, a bounce off walls, run-over kills above 4 m/s.
- **Gun**: click or F, 0.28 s cooldown. A ray from the camera picks the nearest ped within 0.65 m of the line. Muzzle flash light, tracer box, gunshot sound. A miss with zero stars still gives one star.
- **Wanted**: `crime(n)` adds stars up to 5. One star fades every 25 s, but any `crime()` restarts the timer, including wall bumps above 2 m/s while driving.
- **Cops**: none under 2 stars, 1 cruiser at 2 to 3, 2 at 4 to 5. They spawn 60 to 110 m away, steer at you, slow for sharp turns, and flash red and blue lights with a looping siren.

## Missions

### The step runner
Missions are data: `action.MISSIONS` maps an id to `{title, sub, places, car, reward, passed, fail, steps}`. `start_mission(id)` (default `dads_drive`) or `run_mission(def)` resolves the named places once, parks the mission car if `car: [from, to]` is set, and enters step 0. `_mission(dt)` checks the current step every physics frame; `_complete()` does the step's after-work, `_enter()` sets up the next one: marker on the next step that has an `at`, targets, prop, timer, and the step's `say` banner. Past the last step: MISSION PASSED, `reward` added to cash.

`action.mission` holds `def`, `step`, `at` (place name to Vector2), `markers`, `thieves`, `car`, `prop`, `left` (timer), `held` (hold), `fails`, `passed`. The radar reads `markers` and `thieves`. `step()` gives the current step dict, `goal()` its place, `objective()` its text plus any countdown.

Places: `"here"` (open spot where the hero stands), `"down_street"` (straight down that street to the first building, 60 m or more, else 120 m), or `[x, z]` map metres. `kill` sets `"drop"` where the last target fell.

| step | done when |
|---|---|
| `steal` | in a car (`"this": true`: the mission car) |
| `drive_to` | within `r` of `at`, under `slow` m/s if given |
| `walk_to` | on foot within `r` of `at` |
| `kill` | `n` red-tagged targets at `at` are down (they spawn within 30 m, or on entering the step) |
| `pickup` | on foot within 2.2 m of the prop at `at` (usually `"drop"`) |
| `stars` | wanted reaches `n` (raised on entry) |
| `lose_stars` | wanted is 0 |
| `hold` | `s` seconds in a row within `r` of `at` |

Any step can take `time` (seconds; at zero MISSION FAILED and the mission restarts from step 0 with the same places), `say` ([title, sub] on entry) and `text`. A mission's `fail` list (`"WASHED OUT"`, `"BOOKED"`) fails it on those respawns. `end_mission()` clears markers, prop and live targets.

### Adding a mission
1. Write it as steps from the table above (STORY.md has the plan per mission).
2. Add it to `MISSIONS`. Places at real coordinates: convert lat/lon with `props.at()`, or take `[x, z]` from `downtown.json` `pois`; they are snapped to the street with `city.open_spot()`.
3. Start it from `_become()` or a marker the player walks into.
4. Satire rule: targets are tech bros, developers and hired muscle, never vulnerable people.
5. `_demo()` plays steps by type (`steal`, `drive_to`, `kill`, `pickup`), so a mission made of those needs no new autopilot; new types need a branch there.
6. Add an autopilot to `main.gd` `_demo()` (or a sibling) that plays it through `action.auto` and ends with `check.call(m.step == last, "MISSION PASSED: ...")`.
7. Satire rule: targets are tech bros, developers and hired muscle, never vulnerable people.

## QA harness (main.gd)

`-- --qa <prefix>` sets `main.qa`. It switches saves to `user://qa_save.json` (deleted at start), stops `_grab()` from capturing the mouse, mutes audio unless `--write-movie` is on, and stops `engine_pick.gd` handing off. Every frame `_process` calls `_qa(dt)`, or `_demo(dt)` with `--demo`.

- `at.call(s)`: true on the one frame where the QA clock crosses s seconds.
- `check.call(ok, "what")`: prints `PASS what` or `FAIL what` and marks the run failed.
- `shot.call("_n.png")`: saves the viewport to `<prefix>_n.png` (skipped headless) and prints fps and memory.
- The run ends with a `BENCH` line (city meshes, triangles, memory, process time), then `QA ALL PASS` or `QA FAILED`, and quits with 0 or 1. CI greps for `QA ALL PASS`.

`_qa` timeline: 0 s loading shot (`_0`); 2 s intro plays; 6 s title shows; 8 s new game as Joshua, both heroes spawn at least 3 m off the road centre; 9.5 s no T-pose and soles on the ground (`_qa_body`); 10 s jump of 0.4 m or more; 11 s walked 3 m, street name in the HUD, Tab to Dad; 12 s Dad's body, then he is walked at the nearest wall; 13 s he stopped outside it, camera outside buildings, pause, save; 14 s pause froze him, continue restores the save, radar texture over 1000 px, M opens the map, FOV setting applies; 15 s map closes, BENCH, end.

`_demo` (`--demo`, optional `--as Joshua`): waits 4 s, starts a new game as Brian (or the `--as` hero) and his mission, then plays it by script. It runs and shoots the nearest ped, then for each mission step runs to the car, `steer_to()` the pawn shop (brakes early, slows for turns, reverses when stuck), shoots the thieves, picks up the drive, drives home. It ends with checks for MISSION PASSED (120 s limit), at least 4 peds, and arriving back within 40 m of the start.

Fake input lives in `action.auto`: `throttle`, `steer` (floats), `shoot` (bool), `aim` (Vector3), `use` (one-shot). `player.qa_forward` and `player.qa_jump` walk and jump the hero without key presses.

`tools/qa_capture.sh` runs the headless pass, then the windowed pass off-screen at `--position 20000,20000` with `--fixed-fps 30 --write-movie`, converts to `qa.mp4`, and fails if the audio track is silent. For hands-off video use the hidden `~/Library/Caches/GodotQA.app` (LSUIElement, no Dock icon).

## HUD and minimap

`ui.gd` HUD labels: `hud` (hero and street, top left), `stars` (top right), `goal` (objective or banner subtitle, bottom), `big` (banner title, middle), `keys` (control hints), `cross` (crosshair while aiming). `main._process` fills them each frame through `ui.street_hud()`.

`minimap.gd`:
1. `build()` finds the map bounds from the roads plus 300 m, at 2.5 m per pixel (`MPP`), capped at 8192 px.
2. A `SubViewport` (2D only, `UPDATE_ONCE`) draws the land colour, one `MeshInstance2D` of triangulated water, parks and buildings, and a `Node2D` whose `draw` callback strokes every road at its real width (15 m and wider in yellow). It renders once, and its texture is the whole map.
3. A `ColorRect` with the map shader samples that texture. Uniforms: `center` (map UV under you), `rot` (minus the camera yaw, so forward is up), `view_m` (metres across the rect), `map_m`, `round_rect`. Outside the texture it shows sea.
4. Radar: 220 px disc bottom left, 260 m across, plus 8 m per m/s of car speed. Full map (M): full screen, north up, wheel zooms 250 to 9000 m, drag pans.
5. `_draw()` overlays mission markers (yellow), live thieves (red), cops (flashing red and blue) and your arrow. On the radar, far points are pinned to the rim.

## Settings and saves

`user://settings.json`, merged over the defaults in `main.settings`:

| key | default | range | applies to |
|---|---|---|---|
| `sens` | 1.0 | 0.3 to 3.0 | mouse and stick look speed |
| `inv` | false | | invert look |
| `fov` | 70.0 | 55 to 100 | base field of view |
| `cam` | 4.2 | 2 to 8 | camera distance on foot (also mouse wheel) |
| `minimap` | true | | radar on or off |
| `view` | 1800.0 | 600 to 3000 | building visibility range, drone far plane, fog density (1.4 / view) |
| `shadows` | true | | sun shadows |
| `master`, `music`, `sfx` | 0.8, 0.7, 0.8 | 0 to 1 | bus volume (linear to dB) |
| `fullscreen` | false | | window mode |

`set_setting(k, v, store)` applies one key and writes the file unless `store` is false.

Save (`user://save.json`), written on Esc to title, Quit, Save game in the pause menu, and every 60 s of play:
```json
{"who": "Brian", "played": 412.5, "time": 1765300000, "street": "West 4th Avenue",
 "spots": {"Joshua": [8.0, 16.0], "Brian": [-2668.0, 1636.0]}}
```
`spots` are `[x, z]` per hero. The title's Continue line is built from it ("Dad on West 4th Avenue, 6 min played"). Missions, stars and money are not saved yet.

## Performance

Target: the 2017 iMac, i5, Radeon Pro 570, 8 GB. Measured there: city build 1.8 s, 4.9 ms process per frame (60 fps cap), 155 MB, 546 city meshes, 629k triangles.

- **Merged geometry.** Buildings are one ArrayMesh per 250 m chunk with one shader. Flats and roads are merged per 500 m or 1 km. No per-building nodes.
- **No textures on buildings.** `building.gdshader` draws windows from world position and fades the grid to its average colour in the distance, so there is no moire and no texture memory.
- **Visibility ranges.** Building chunks end at the `view` setting (1800 m by default). Tree and lamp MultiMeshes end at 420 m. Fog hides the cut.
- **MultiMesh** for trees (trunk plus a five-blob canopy) and lamps (pole plus emissive head), one per 250 m chunk.
- **Pooled signs.** 36 Label3D signs, reassigned to the nearest POIs within 90 m every 0.6 s.
- **Cheap AI.** Peds, cars and cops use `blocked()` look-ups, not physics. Only nearby ones exist (110 m, 160 m).
- **Shadows** only from the sun, 2 splits, 120 m, 2048 px atlas. Flats, mountains and clouds cast none.
- **Mobile renderer** with MSAA 2x and `fallback_to_opengl3` for old GPUs.
- **The map** is rasterised once on the GPU. The radar is one shader quad per frame.
- One Godot at a time on 8 GB. Don't load local ML models on that Mac.
