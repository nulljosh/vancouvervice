# Vancouver Vice roadmap

The goal: a GTA-style game in the real Vancouver and the Lower Mainland, good enough that friends play it for real. Measured honestly against GTA 3 through GTA VI. The native game is Godot 4.7 and ships from one branch to every screen: Mac, Windows, Linux, iPhone and iPad, and the browser on desktop and phones. The three.js browser game and the Unreal build for strong Macs are side tracks (see `docs/tech/unreal.md`).

## Where we are (main, 2026-12-12)
Tagged release: 6.0.0 (2026-12-25), which adds Sarah as the fourth hero with three missions and The Favour, streets and shopfronts with detail, an instant start in the browser, stores you walk into, real rain and playing online. Before it, 5.0.0 (2026-12-12) carried 4.0 (gun store, armour, respray and upgrades, gas stations and corner stores to rob, safehouses, clothes) and 5.0 (15 story missions for Joshua, Brian and Ben, mission givers on the phone, letterboxed intros, one-liners, foot chases, boats, the SkyTrain race, Rainy Day's passenger-seat ride and an epilogue). Every mission is played start to finish by the demo bot in CI on each push to main, and the web build fails on any QA fail or engine error.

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
| Map | Leonida, hand built, dense interiors | The real Lower Mainland, 24 towns, two walk-in landmarks, five kinds of walk-in store | C- scale, F detail | 10 interiors downtown, building heights from LiDAR, a skyline you see from everywhere |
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

## Timeline
Every version, shipped and planned, with a date. Dates after today (2026-12-12) assume the loop keeps its pace: 5.0 went from 3 missions to 15 in four days. One theme per major, and a major ships when a player would notice the leap in the first ten minutes. Point releases (5.1, 5.2) ship whenever a batch of fixes is green. Every release is in the [changelog](CHANGELOG.md).

### Shipped
| Version | Shipped | What it added |
|---|---|---|
| 0.1 to 0.4 | 2026 | A top-down Vancouver in one Swift file, then first person, third person, guns and Victoria |
| 1.0 to 1.9 | 2026 | Weapons, car damage, radio, saves, first story missions, weather, three heroes, Kits Beach |
| 1.10 to 1.19 | 2026 | Real downtown streets from OpenStreetMap, 2,609 real places to walk into, traffic and cop chases |
| 1.20 to 1.24 | 2026 | A mixed crowd, hero switching, native apps on every platform, renamed Vancouver Vice |
| 1.25 to 1.26 | Sep 22, 2026 | SkyTrain on the real map, the Langley map, the Stanley Park geese |
| 2.0 | Nov 2, 2026 | The Godot game: free roam across the Lower Mainland, six guns, Dad playable, the Apple Store heist |
| 2.1 to 2.11 | Dec 9, 2026 | Cash, health, clouds, trees, crashes that crumple, bullet holes, a run of fixes |
| 2.12 | Dec 9, 2026 | Original score that builds with the stars, a death screen, the zoomable map |
| 2.13 | Dec 9, 2026 | The whole Lower Mainland: 20 towns joined by Highway 1 |
| 2.14 | Dec 9, 2026 | Each hero stays in their own town; the camera flies between them |
| 2.15 to 2.16 | Dec 9, 2026 | Guns on the street, food, stamina, car radio, engine damage, save slots, tutorial, Blaine to Whistler |
| 2.17 | Dec 10, 2026 | Solid cars on foot, no freeze on mission pickups, Play now in the browser |
| 3.0 | Dec 10, 2026 | A living city: day and night, rain, traffic lights, 8 walker looks, highway lights and signs |
| 4.0 | Folded into 5.0 | Money and shops: gun store, armour, respray, robberies, clothes, safehouses |
| 5.0 | Dec 12, 2026 | The story: 15 missions for three heroes, foot chases, boats, the SkyTrain race, Dad drives the finale; a signed, notarized Mac DMG |

### Planned to 10.0
| Version | ETA | Theme | What ships |
|---|---|---|---|
| 5.1 | Dec 2026 | Getting around | GPS to any town (T on the big map), bumpers and bonnets that fly off, brass from every shot, smooth driving at any frame rate |
| 5.2 | Dec 2026 | Faster | City building in C++ (vvcore) for quicker loads, a lighter download, a map of the whole region |
| 6.0 | Jan 2027 | A city that notices | Walkers who film you and call it in, street events, talk radio about you, a phone with texts, a camera and a social feed that posts your crashes, voiced lines |
| 7.0 | Feb 2027 | Night and rain | Wet streets that reflect, storms, wind in the trees, faces that blink and talk on calls, hair |
| 8.0 | Mar 2027 | Fights and chases | Melee (bat, fists, takedowns), cover, a weapon wheel, helicopters and SWAT, reload animations per gun, cars that die with their engine |
| 9.0 | Apr 2027 | Crowds and cars | 60+ walkers with idle scenes, a dog that follows you, animals in the parks, a club with dancers, 8+ car models, tuning (paint, wheels, neon) |
| 10.0 | May 2027 | Heists, then ship it | A bank heist with guards, a vault and a getaway; story to C; Steam page; controllers; the A+ trailer |

### 11 to 20: every screen, done right (2027)
| Version | ETA | What ships |
|---|---|---|
| 11 | Jun 2027 | iPhone and iPad on the App Store |
| 12 | Jul 2027 | Android on Google Play |
| 13 | Aug 2027 | The full game in any browser, not a lighter web build |
| 14 | Aug 2027 | Controllers everywhere, with rebinding |
| 15 | Sep 2027 | Cloud saves that follow you between phone and computer |
| 16 | Oct 2027 | Steam Deck verified |
| 17 | Oct 2027 | Apple TV |
| 18 | Nov 2027 | Accessibility: subtitles, colour-blind modes, one-hand controls |
| 19 | Nov 2027 | 60 fps on a five-year-old phone |
| 20 | Dec 2027 | The GTA VI test passes in downtown Vancouver on desktop |

### 21 to 100
One version about every five weeks, ten a year. Each era starts once the one before it is solid, and its first items join "Next" only when the current era is two versions from done.

| Versions | ETA, version by version | Era | What it means |
|---|---|---|---|
| 21 to 30 | 21 Jan, 22 Feb, 23 Mar, 24 Apr, 25 Jun, 26 Jul, 27 Aug, 28 Sep, 29 Nov, 30 Dec 2028 | All of BC | Vancouver Island (Victoria, Nanaimo, Tofino), the Sea-to-Sky and Whistler in full, the Fraser Valley, the Okanagan, BC Ferries you ride, real terrain everywhere |
| 31 to 40 | 31 Jan, 32 Feb, 33 Mar, 34 Apr, 35 Jun, 36 Jul, 37 Aug, 38 Sep, 39 Nov, 40 Dec 2029 | A city that lives | Walkers with homes, jobs and schedules, a full week cycle, seasons with snow on the mountains, Canucks game nights, the PNE, fireworks at English Bay |
| 41 to 50 | 41 Jan, 42 Feb, 43 Mar, 44 Apr, 45 Jun, 46 Jul, 47 Aug, 48 Sep, 49 Nov, 50 Dec 2030 | A life in the city | Rent and property, businesses you own and run, side careers (cab, delivery, landscaping), a phone with apps, friends and rivals who remember you |
| 51 to 60 | 51 Jan, 52 Feb, 53 Mar, 54 Apr, 55 Jun, 56 Jul, 57 Aug, 58 Sep, 59 Nov, 60 Dec 2031 | The online city | A persistent shared Lower Mainland, crews, player businesses, live events, moderation that works |
| 61 to 70 | 61 Jan, 62 Feb, 63 Mar, 64 Apr, 65 Jun, 66 Jul, 67 Aug, 68 Sep, 69 Nov, 70 Dec 2032 | Make your own | Mission editor, mods, photo mode and a replay editor, community missions in the game |
| 71 to 80 | 71 Jan, 72 Feb, 73 Mar, 74 Apr, 75 Jun, 76 Jul, 77 Aug, 78 Sep, 79 Nov, 80 Dec 2033 | Any city on Earth | The map pipeline works for any place: pick a city and the game builds its streets, buildings, landmarks and radio from open data |
| 81 to 90 | 81 Jan, 82 Feb, 83 Mar, 84 Apr, 85 Jun, 86 Jul, 87 Aug, 88 Sep, 89 Nov, 90 Dec 2034 | Looks real | Real lighting where the hardware allows, scanned characters, crowds in the thousands, weather you can feel |
| 91 to 100 | 91 Feb, 92 May, 93 Jul, 94 Oct, 95 Dec 2035; 96 Mar, 97 May, 98 Aug, 99 Oct, 100 Dec 2036 | The long run | Seasons of new story, ports to new hardware, ten years of updates |

## Milestone: vertical slice (the first five minutes), then package it
The Unreal build (`docs/tech/unreal.md`). Build in the editor without Play; QA on the packaged app at each milestone.
- Build the first five minutes in the editor, with the editor open only for building. Don't use Play for QA.
- Package with `sh unreal/package.sh` with the editor closed. Done when it prints `packaged:` and the `.app` exists.
- QA the packaged `.app` with `sh unreal/qa_app.sh`, which launches it with `-autoplay`. Done when `Saved/Autoplay/result.txt` has a `PASS` line with a timestamp. It can't pass yet: `unreal/autoplay.dsl` is still a draft and must be applied to `BP_ThirdPersonCharacter` in the editor first (see `docs/tech/unreal.md`).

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
- The rest of the City of Vancouver on the downtown map: run `tools/osm.py` for `hastings`, `eastvan`, `kerrisdale` and `pointgrey` (their boxes are set), then list each one in `JOINED` in `main.gd` and in `tools/godot_data.py`.
- Online play, next steps: other players are only something you see (`godot/scripts/net.gd`). Then bumping into them, and races.
- A one-word name, then rename everywhere.
- Parody brand names on towers and shops before selling (`docs/money.md`).
- Signing for Windows, Mac notarisation and Android so the apps install without warnings (`apps/README.md`).
- Victoria: the Tsawwassen ferry, Alexandre's missions, the Legislature.
- Funny Vancouver chaos: bike lane rage, seagulls stealing hot dogs at English Bay, rent jokes (never punching down).

## How to pick this up
See `docs/LOOP-HANDOFF.md` for the restart prompt and how to test. Every change proves itself with headless QA (`--qa`, `--demo`), ships with a CHANGELOG entry, and updates this file.

## Ingested 2026-12-13
- [ ] (Note "Vancouver vice") "Play in browser doesn't work at all lol. I asked to qa it a hundred times." Checked 2026-12-13 from the Web proof artifacts (run 49080635957): desktop Chrome and Playwright's WebKit both reach a playable frame, but Mobile Safari on the iPhone simulator never does. Every frame from the first to the last says "This device ran out of graphics memory", then "WebGL context lost". The run was still green, because the `ios-safari` job only takes screenshots and `WEB_ENGINE=webkit` is not a phone's memory limit. So: make that job fail on a lost context, then fix the load (pre-built towns, below), then prove it on a real iPhone. Also seen on the phone build: the tutorial says "press E", which a phone does not have.
- [ ] (Note "Vancouver vice", screenshot of a session reply, `notes/attachments/2026-12-13/24085-1.png`) Architecture audit: the game builds each whole town from raw map data on the main thread at every load, which is why loading freezes and the iPhone gets stuck. Fixes, in order: (1) pre-build towns at export time, loads 5 to 10x faster, smaller web download, the likely iPhone fix; (2) share vertices between triangles in generated meshes, roughly 10 to 20% more fps; (3) merge the road layers, about 200 fewer draw calls; (4) split street furniture and trees into proper distance chunks. The session said both reports were going into docs/; check they did.
- [ ] (Note) "Game glitches and keeps falling through floor."
- [ ] (Note) Wheels don't turn. They need a turning animation.
- [x] (Note) Ben's hat is still wrong: it sits over his eyes. New cap model and fit, 2026-12-24; check any change with `tools/hat_check.py`.
- [x] (Note) You can drive on water. You shouldn't be able to. The shore stops your car now (`city.open_water`, checked by `_qa_shore`).
- [ ] (Note) Flying through the windshield happens too easily. Only above about 50 mph.
- [ ] (Note) M opens the map and it still doesn't show the Lower Mainland. The whole Lower Mainland should be mapped and drivable, out to Brookswood and beyond.
- [ ] (Note) A little more traffic on the road.
- [ ] (Note) Car models need more detail and real glass: see through the windshield to the player and the cabin.
- [ ] (Note) Add race cars.
- [ ] (Note) Add Alex and Jayda as characters.

## Open after the 2026-12-13 night session (not fixed yet)
- [ ] Driving hitch, part 2. Walkers and cars now spawn one at a time across the second, with their models kept loaded (aimed at the once-a-second 100 to 360 ms hitch on the 2017 iMac; not measured there yet). Left: a QA driving benchmark that budgets the worst physics tick and frame (not the mean; Godot's TIME_PROCESS and TIME_PHYSICS_PROCESS report each second's worst frame), and pooled walkers and cars instead of instancing a GLB per spawn.
- [ ] Merge `feat/big-menu-fullscreen`: the desktop UI scales from 1280x720 (the menu was specks on a 5K iMac), poster-sized title type, true full screen by default, and mouse look on screen pixels.
- [ ] Title and menu redesign beyond type size. Take the clean big-type calm of Firewatch's menus and GTA VI's sunset-pink poster energy, in our own art.
- [ ] Watch mode: one session where the bot plays every mission in story order (today it is one app launch per mission via `--qa --demo`). Then put the full-story playthrough cutter (the scratchpad `playthrough.py`) in `tools/`.
- [ ] Repo takes 28 minutes for $900. Shorten the route or move the parkade. Rainy Day runs about 20 minutes.
- [ ] The bot wedges at packed downtown corners (24 snap-backs in one Rainy Day run). Fewer wedges means shorter films and missions that read better on video.
- [ ] Reel films fast-forward long drives (time_scale while no beat is on screen), so a full film takes less than 2 hours of CI.
- [ ] Empty land between towns on the drive to Brookswood. Pitched roofs only cover houses; shops and low blocks are still boxes.
- [ ] TestFlight: needs Joshua's OK for the IOS_* repo secrets and the App Store Connect 2FA app record.
- [ ] Seen live 2026-12-13 (Burrard Bridge, "Lose the cops", 2 stars): the bot sits in traffic instead of evading, no cruiser ever shows up, so the stars just wait to fade, and traffic cars spin in place round the stopped hero (the blocked U-turn in traffic.gd `_step` flips back and forth). Wanted cops should spawn and chase into view; the bot should drive away from the last cruiser it saw; a blocked car turns round once, smoothly.
- [ ] CI/CD speed pass (the `ci` skill): audit the last 150 runs, cut macOS slot use, film reels faster, budget each job. Asked 2026-12-13, deferred to the usage reset.
- [ ] Landing page refresh in the style of joshuatree, keyrate and plank. Asked 2026-12-13, deferred to the usage reset.

## Ingested 2026-12-17
- [ ] (Note "Vancouver vice") "Can we get this quality": https://x.com/threejs/status/2132517980106113184
- [ ] (Note "Vancouver vice") Reference, no comment given: https://x.com/xikhar/status/2131710174582960467

## Ingested 2026-12-25
- [ ] (Note "Vancouver vice") Play in your browser doesn't work at all, at least on mobile.
- [ ] (Note "Vancouver vice") New character with a story, script and model. Details are in the wiki, `vancouvervice.md`; waits on a profile from Joshua.
