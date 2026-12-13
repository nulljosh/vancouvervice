# Vancouver Vice roadmap

The goal: a GTA-style game in the real Vancouver and the Lower Mainland, good enough that friends play it for real. Measured honestly against GTA 3 through GTA VI. The native game is Godot 4.7 and ships from one branch to every screen: Mac, Windows, Linux, iPhone and iPad, and the browser on desktop and phones. The three.js browser game and the Unreal build for strong Macs are side tracks (see `docs/tech/unreal.md`).

## Where we are (main, 2026-12-12)
Tagged release: 5.0.0 (2026-12-12), which carries 4.0 (gun store, armour, respray and upgrades, gas stations and corner stores to rob, safehouses, clothes) and 5.0 (15 story missions for Joshua, Brian and Ben, mission givers on the phone, letterboxed intros, one-liners, foot chases, boats, the SkyTrain race, Rainy Day's passenger-seat ride and an epilogue). Every mission is played start to finish by the demo bot in CI on each push to main, and the web build fails on any QA fail or engine error.

Honest grade: GTA 3 B+, Vice City B-, GTA IV C-, GTA V D, GTA VI F.

## The gap to GTA VI (2026-12-12)
GTA VI (out 19 November 2026) is the bar, not a template. It took a studio of thousands about ten years. We won't match its crowd counts, its ray-traced light, its thousand animation sets or its voice cast on Godot's Mobile renderer and an 8 GB Mac. What we can match is most of what makes Leonida feel alive: people who react, a world that runs without you and talks about you, tight missions, and streets that look great at night in the rain. `docs/research/gta6.md` has the detail.

So "GTA VI level" here means: **ten minutes in downtown Vancouver stands up next to ten minutes in Vice City in every row below, apart from raw rendering.** Each row's "done" line is the test, judged on a CI video.

| Area | GTA VI | Us now | Grade | Done when |
|---|---|---|---|---|
| Crowds | 100+ unique people at a tram station, about 1,000 ambient animations, mixed ages and builds | Up to 32 walkers, 10 looks, walk, bump, panic at gunfire | F | 60+ walkers in a busy block, 20+ looks with random build and hair, 8 idle scenes (sit, phone, smoke, talk, bus stop, busk) |
| People react | They film you, call it in, chat about what just happened | Panic and run | F | Flee, cower, film and call states; stars only land when a call finishes or a cop sees you |
| A world that runs itself | Street events, schedules, transit with riders | Nothing happens unless you start it | F | A street director stages a scene every 2 to 4 minutes (fender bender, pull-over, purse snatch, bike-lane fight, busker) |
| Media | Phone with a social feed, texts, radio news about you, ads | Phone calls from mission givers only | F | Talk radio with ads and news that names what you did; a phone feed that posts about it |
| Characters | Scanned faces, facial animation, hair and cloth | Three hero models, borrowed clips, no faces | F | Blinks and mouth flaps on calls, hair cards, a run and turn set of our own |
| Light and weather | Ray-traced light, storms, wet streets, wind in every tree | Day and night, rain streaks, lit windows, wind sway | F | Wet roads that mirror the city at night, headlight beams, lightning, rain on the screen |
| Driving | Hundreds of cars, weighty handling, deep damage | Sedan, van, taxi, boat, dents, smoke, fire, smooth at any frame rate (physics interpolation), faster cars are harder to hit | D+ | 8+ car models, body roll, handbrake slides, skid marks, tire smoke |
| Combat and police | Cover, a weapon wheel, ragdolls, flanking SWAT, helicopters | 6 guns, armour, stars, roadblocks | D- | Cover, a weapon wheel, ragdolls, cops on foot that flank, a helicopter at 4 stars |
| Story | A long voiced story, cutscenes, two leads | 15 missions, 3 heroes, phone calls, intros, an epilogue | D+ | Animated cutscenes at key beats, text-to-speech one-liners, a heist that uses all three |
| Map | Leonida, hand built, dense interiors | The real Lower Mainland, 24 towns, two walk-in landmarks | C- scale, F detail | 10 interiors downtown, building heights from LiDAR, a skyline you see from everywhere |
| Stability | Ships at 30 fps on PS5 with some drops | 7 ms frames headless, every mission played in CI, zero engine errors gated, signed and notarized Mac build, C++ hot paths started (vvcore) | B+ | No stuck spots in a full demo run, a frame budget gate on a real GPU in CI |

### Gaps from a peer build (Enigma, "Claude Fable 5.2: I Forced AI to Build GTA 6", Dec 12)
His Unreal build has things we don't. Patched the same day: panels that fly off in a crash, brass from every shot.
Still missing, slotted into the majors below:
- 6.0: a phone with texts, a camera with selfies, and a social feed that posts your crashes and chases.
- 6.0: voiced heroes and walkers (now on-screen lines only).
- 8.0: melee (bat, fists, takedowns from behind), a car that stops driving once the engine is gone, reload and hold animations per gun.
- 9.0: a dog that follows you, animals in parks, idle scenes (workers on a break, people chatting), a club with dancers inside.
- 9.0: car tuning at the respray (paint, wheels, neon), not just colour and armour.
- 10.0: a bank heist with guards, a cashier, a vault and a getaway.

### Timeline
Dates assume the loop keeps its current pace (5.0 went from 3 missions to 15 in four days). One theme per major. A major ships when a player would notice the leap in the first ten minutes.

| Version | Target | Theme | Closes these rows |
|---|---|---|---|
| 5.0 | Shipped Dec 12, 2026 | The story | Story to D+ |
| 6.0 | Jan 2027 | A city that notices | People react, a world that runs itself, media (talk radio and phone feed) |
| 7.0 | Feb 2027 | Night and rain | Light and weather, characters (faces on calls, hair) |
| 8.0 | Mar 2027 | Fights and chases | Combat and police, driving feel |
| 9.0 | Apr 2027 | Crowds and cars | Crowds to 60+ with idle scenes, 8+ car models |
| 10.0 | May 2027 | Heists, then ship it | Story to C, Steam page, controller, the A+ trailer |
| 11 to 20 | 2027 | Every screen, done right | The GTA VI test passes in downtown Vancouver on desktop |

## Releases to 10.0
3.0 shipped Dec 10, 2026 (a living city). 4.0 (money and shops) and 5.0 (the story) are on main; see the timeline above for 6.0 to 10.0, reordered on 2026-12-12 around the GTA VI gaps.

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
Now (2026-12-12): a trailer at A+ from fresh CI takes; the stability pass (stuck spots the demo bot snaps out of, the last headless engine error). Then 6.0, in this order: walker reaction states (flee, cower, film, call), witnesses (stars land on a finished call or a cop's sight), the street director, talk radio with news about you, a phone feed. The older list below stays for reference; items it shares with the GTA VI table move up with it.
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
