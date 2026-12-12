# Vancouver Vice roadmap

The goal: a GTA-style game in the real Vancouver and the Lower Mainland, good enough that friends play it for real. Measured honestly against GTA 3 through GTA VI. The native game is Godot 4.7 and ships from one branch to every screen: Mac, Windows, Linux, iPhone and iPad, and the browser on desktop and phones. The three.js browser game and the Unreal build for strong Macs are side tracks (see `docs/tech/unreal.md`).

## Where we are (3.0.0, 2026-12-10)
Three heroes on Tab (Joshua, Dad, Ben), each in their own town. Walk, sprint, shoot six kinds of gun, eat to heal, steal and drive cars whose engine and body wear out, with a twelve-station original radio. Hard crashes throw you through the windshield. Traffic, parked cars, walkers that bump and fly. Wanted stars, cops, roadblocks. Three story missions. Three save slots, a first-run tutorial and a five-tab Settings screen. The whole Lower Mainland and up to Whistler and Blaine: 24 towns joined by a half-scale highway map, now with grass, fields, fir forests and freeways with lane lines and barriers. The QA autopilot drives across it with a speed and safety score. 3.0 made it a living city: day and night, rain, traffic lights that cars stop at, eight kinds of walkers, awnings and balconies downtown, and light standards and town signs along Highway 1.

Honest grade: GTA 3 B, Vice City C+, GTA 4 C-, GTA V D, GTA VI F.

## Releases to 10.0
One theme per major version. Targets assume the loop runs most days at the pace of 2026-12-09 (sixteen minor versions in two days); 1.0 shipped 2026-09-21 and 2.0 on 2026-11-02. A major ships when a player would notice the leap in the first ten minutes. Minor versions ship along the way.

| Version | Target | Theme | Done when |
|---|---|---|---|
| 3.0 | Shipped Dec 10, 2026 | A living city | 10+ walker looks, buildings with roofs, balconies and awnings, scenery along the highway, day and night, rain, traffic lights that cars obey |
| 4.0 | Dec 24, 2026 | Money and shops | Gun store, clothes, car upgrades and a respray, gas stations and corner stores you can rob, safehouses to save at |
| 5.0 | Jan 2027 | The story | 15+ missions across the Lower Mainland for all three heroes, mission givers on a phone, short cutscenes, voiced one-liners |
| 6.0 | Feb 2027 | Fights and chases | Weapon wheel, melee, cover, ragdolls, a police helicopter at 4 stars, cops on foot that flank |
| 7.0 | Feb 2027 | Ways to get around | Motorbikes, boats in the harbour and the Fraser, a helicopter, SkyTrain and SeaBus rides, many more car models |
| 8.0 | Mar 2027 | Heists | Plan, pick a crew, all three heroes in one job, a big score at the end |
| 9.0 | Apr 2027 | Online | Co-op free roam and races with a friend |
| 10.0 | May 2027 | Ship it | Steam page, controller support, accessibility, a performance pass, a trailer |

## 11 to 100
Ten versions per era. Each era starts once the one before it is solid, and the next era's first items join "Next" only when the current era is two versions from done.

| Versions | Target | Era | What it means |
|---|---|---|---|
| 11 to 20 | 2027 | Every screen, done right | App Store and Google Play releases, the full game in any browser, controllers, cloud saves that follow you between phone and computer, Steam Deck and Apple TV |
| 21 to 30 | 2028 | All of BC | Vancouver Island (Victoria, Nanaimo, Tofino), the Sea-to-Sky and Whistler in full, the Fraser Valley, the Okanagan, BC Ferries you ride, real terrain everywhere |
| 31 to 40 | 2029 | A city that lives | Walkers with homes, jobs and schedules, a full week cycle, seasons with snow on the mountains, Canucks game nights, the PNE, fireworks at English Bay |
| 41 to 50 | 2030 | A life in the city | Rent and property, businesses you own and run, side careers (cab, delivery, landscaping), a phone with apps, friends and rivals who remember you |
| 51 to 60 | 2031 | The online city | A persistent shared Lower Mainland, crews, player businesses, live events, moderation that works |
| 61 to 70 | 2032 | Make your own | Mission editor, mods, photo mode and a replay editor, community missions in the game |
| 71 to 80 | 2033 | Any city on Earth | The map pipeline works for any place: pick a city and the game builds its streets, buildings, landmarks and radio from open data |
| 81 to 90 | 2034 | Looks real | Real lighting where the hardware allows, scanned characters, crowds in the thousands, weather you can feel |
| 91 to 100 | 2035 to 2036 | The long run | Seasons of new story, ports to new hardware, ten years of updates |

## Next, in order (the loop takes the top item)
0. Every screen (2.17), in progress 2026-12-10: touch controls are in (`godot/scripts/touch.gd`). Left: the iPhone app past its loading screen (2026-12-10: the CI simulator, on Apple's software renderer, still shows LOADING at 4 min while headless boot reaches the intro in 5.4 s; `boot <step> ms` prints now show where it stalls) (the cloud simulator run in `.github/workflows/ios.yml` pulls the Godot log), then on a real iPhone through TestFlight; the native game in the browser at `/native/` (`tools/web_native.sh`, Worker stitching) tested on desktop and phone; the landing page offers it. QA each platform with video until it grades A+.
From the two gap reports of 2026-12-09 (`docs/research/gameplay.md`, `docs/research/visuals.md`), merged with what was already queued.
1. Autopilot benchmark at A+ over a full Vancouver to Brookswood run, then a player autopilot hotkey with a speed setting.
2. Enterable landmarks: Waterfront Station hall, then a walkable Science World (see `docs/research/aaa.md`, item 12).
2b. From the AAA research: land-use ground mask, light poles and sign gantries on freeways, raised overpasses, building heights from Overture or LiDAR, engine audio layers and zone ambience, a North Shore elevation mesh.
3. Witnesses and police sight cones: stars land only when someone calls it in or a cop sees it; cones on the radar. 3.0 starts here.
4. Traffic lights that cars obey, and traffic that panics at gunfire.
5. Walker states and scenario spots (sit, phone, smoke, wait at the bus stop), plus 8 or more walker models (Quaternius CC0, Rocketbox MIT).
6. Day and night (the facade shader already picks lit windows), rain with wet roads and lower grip.
7. Road surface shader with crosswalks and kerbs; pitched house roofs, rooftop clutter, balconies and shop signs.
8. Handling v2: slide, handbrake, body roll, spinning wheels, skid marks.
9. Mission checkpoints and new steps (tail, escort, defend, switch); missions outside downtown.
10. Shops (gun store, respray) and corner store and gas station robberies. 4.0 starts here.
11. Scenery on the Highway 1 map, a regional skyline mesh so downtown shows from everywhere, a real elevation mesh for the mountains.
12. The real trailer (marks work), and Godot QA in CI on Linux.
13. The story (5.0), in progress 2026-12-11: the ten missions in `docs/design/story.md`, in order per hero. Built: Genius Bar, Burrard Bridge, Launch Party (Joshua), Dad's Hard Drive, Repo, Seagull Season (Brian), No Pay, No Door, Sliding Doors (Ben). Rainy Day (the finale, with the switch step), Expo Line (the SkyTrain and the race step), False Creek (boats), Demo Day, Spring Tension, Smart Garage, Door Hangers (Ben's fourth: 15 missions). Mom calls in every mission; every job opens on a letterboxed intro with its giver on the phone. Hold steps can raise a parkade door (Sliding Doors); a rain mission holds its rain; heroes have one-liners (taking a car, stars, losing the cops); a pass shows a results line (time, retries, story count); the finale ends on an epilogue; foot chases (Expo Line, Door Hangers); Rainy Day's passenger-seat ride (an AI driver on the GPS route). Next: the 5.0.0 release.
Proposed order of majors from the research: 3.0 a city that notices, 4.0 money, 5.0 fights and chases, 6.0 story, 7.0 getting around, 8.0 heists, 9.0 online, 10.0 ship it.

## Known issues
- Joshua's Genius Bar demo bot sometimes circles in the chase until it reaches 4 stars and gets booked (the mission itself is fine by hand). Fix the bot's chase steering.
- Joshua's Genius Bar chase is flaky in the scripted demo (the target sometimes gets away).
- One police QA check is flaky on random spawn spots (about 1 in 4 runs).
- The scripted driver still snaps back onto the road a few times per 10 km (down from hundreds of crashes per run before 2.16).
- Arriving on the Highway 1 map can snap you a few hundred metres to the nearest big road.

## Still open from earlier lists
- A one-word name, then rename everywhere.
- Parody brand names on towers and shops before selling (`docs/money.md`).
- Signing for Windows, Mac notarisation and Android so the apps install without warnings (`apps/README.md`).
- Victoria: the Tsawwassen ferry, Alexandre's missions, the Legislature.
- Funny Vancouver chaos: bike lane rage, seagulls stealing hot dogs at English Bay, rent jokes (never punching down).

## How to pick this up
See `docs/LOOP-HANDOFF.md` for the restart prompt and how to test. Every change proves itself with headless QA (`--qa`, `--demo`), ships with a CHANGELOG entry, and updates this file.
