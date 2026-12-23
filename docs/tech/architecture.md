# How Vancouver Vice works

Three versions of one game, sharing the same rules and map data.

## The pieces
| Part | Where | What it does |
|---|---|---|
| Main game | `site/play.html` | Simplified Vancouver and Victoria with all the gameplay: missions, cops, heroes, weapons, weather, saves. three.js, runs anywhere. |
| Real streets | `site/city.html` | Downtown, Kits, Victoria, Langley and Harrison Hot Springs (`?area=harrison`, with the lake) built from OpenStreetMap. Real buildings, signs, shops you walk into, traffic, cops, SkyTrain, online play. |
| Real Vancouver beta | `site/real.html` | Google photorealistic 3D tiles streamed through Cesium. |
| Unreal version | `unreal/`, `docs/tech/unreal.md` | The high-end build, set up through Unreal's MCP. In progress. |
| Online world | `worker.js` | One Cloudflare Durable Object relays player positions. |
| Map exporter | `tools/osm.py` | Pulls buildings, roads, parks, water, shops, SkyTrain lines and stations from OpenStreetMap. |
| Apps | `apps/` | Native shells: Windows C#, Linux C, Mac and iOS SwiftUI, Android Java. Each opens the live game. |
| Models | `site/models/` | Hero and 12 people (Rocketbox, MIT), converted with Blender. |
| Key art | `tools/key_art.py` | Generates six-panel Unreal cover grid: Harbour Centre at sunset, cop chase, seagull, Gastown clock, SkyTrain, drawn in code and rasterized. |
| Key art render | `tools/key_art.mjs` | Browser render of the key art panels for the landing page and its preview. |
| RAM watchdog | `unreal/guard.sh` | Monitors editor memory, restarts if footprint exceeds safe limits or free RAM drops below 15 percent. |
| MetaHuman API notes | `docs/tech/metahuman-api.md` | Everything learned driving the MetaHuman plugin from Python: build params, body DNA conform, groom crashes, what renders in Play. |
| Avatar pipeline | `unreal/avatar.sh` | One command: fresh editor, body build, Blender clothes and hair, reimport, scene, photo. |
| Hair shell | `unreal/hair_shell.py` | Curly strawberry-blond hair cut from the scalp in Blender, skinned to the face skeleton. |
| Scene setup | `unreal/scene_setup.py` | Apple Store spawn, catch pad, PhotoCam, Cesium caps; saves each World Partition actor package. |
| Photo | `unreal/photo.sh` | Play, view through PhotoCam, screenshot the editor window, stop. |
| Hair install | `unreal/hair_install.py` | Applies Hair_S_Messy groom to the Mesh head socket with strawberry blonde settings (hairMelanin 0.22, hairRedness 1.0). |
| Pants carve | `unreal/pants.py` | Carves pants from the body mesh in Blender: height band waist 100 to ankle -5, offset 3 cm. |
| Pants import | `unreal/pants_install.py` | Imports carved pants with Interchange FBX onto the polo skeleton. |
| Hoodie | `unreal/polo.py -- hoodie`, `unreal/hoodie_install.py` | Grey hoodie cut and skinned like the polo, with the Gastown Polo bear logo (`unreal/logo_png.mjs`) on the chest. Starts hidden, so the polo stays on. Not yet run in Blender or Unreal. |
| Mission dialogue | `unreal/employees.dsl` | DSL draft for mission one characters and dialogue with Apple Store employees. |
| Mission one | `unreal/mission1.dsl` | Mission one script: rob Apple Store, two chasing employees, gun tutorial. |

## How the city is built
`tools/osm.py` turns OpenStreetMap into local metres around a centre point. `city.html` extrudes every building footprint to its real height, lays roads as ribbons, and indexes footprints in a 25 metre grid so collision is one point-in-polygon test. Places from OpenStreetMap map to the building they sit in, which is how walking into a building knows it's a 7-Eleven.

## How the game stays smooth
Buildings are merged into a handful of meshes. Traffic, lamps and trees are instanced. People are only animated near you. Post effects are desktop only.

## Shipping
`npx wrangler deploy` publishes `site/` and the online worker. Tagging `v*` makes GitHub Actions build every app and attach it to a release. Apps are signed when signing secrets exist, unsigned otherwise.
## Benchmarks

Headless, Playwright on swiftshader, 1280x720, Mac Mini M4. Real GPUs run far faster; these are the numbers the tests hold the line on. `node tests/bench.mjs` regenerates them.

| Scene | Boot | Island build | Frames per 10 s |
|---|---|---|---|
| Downtown, OpenStreetMap extrusions only | 8.1 s | | 5 |
| Downtown plus the Granville and Georgia island | 2.5 s | 10.9 s | 5 |

The island is 10 buildings, 84 frontages and 69 tenant signs drawn at start-up from one spec, with no binary assets. The same spec exports an 8.7 MB glTF for Unreal in one headless Blender run.

## Native build (Godot)

An engine light enough for an 8 GB iMac. It loads the real downtown from the same data as the web build: 17,659 buildings and 19,483 streets. It opens on a fly-over, then Continue, New game, Settings and Quit. Run `~/Applications/Godot.app/Contents/MacOS/Godot --path godot`, build the app with `sh tools/godot_app.sh`, and test with no window with `Godot --headless --path godot -- --qa /tmp/qa` (opening, title, walking, street names, switching characters, pause, save and continue).

| iMac 2017, i5, 8 GB, Radeon Pro 570 | |
|---|---|
| City build | 1.8 s |
| Frame (process) | 4.9 ms, 60 fps capped |
| Memory | 155 MB |
| City geometry | 546 meshes, 629k triangles |

The Unreal build on Google's photoreal 3D Vancouver will be rebuilt from `tools/` and `unreal/` on the Mac Mini.
