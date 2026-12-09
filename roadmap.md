# Vancouver Vice roadmap

> Priority tier 5 (2026-10-17): exploratory, this year. Order: live blockers, ship pushes, active features, portfolio, exploratory. See ~/Documents/Code/LOOP-HANDOFF.md.

The goal: a GTA-style game set in the real Vancouver, good enough that friends play it for real. Measured honestly against GTA 3 through GTA 6.

## Godot build: where we are (2026-12-09, v2.7.0)

The native game runs on Godot 4.7 everywhere (Mac, Windows, Linux) and opens the Unreal build on Apple Silicon Macs with 16 GB or more; phones get the browser game. Downtown, Kits and the West End are built from the map data: 17,659 buildings, 19,483 streets, parks, water, trees and lamps, and Harbour Centre, Canada Place, BC Place, Science World and the North Shore mountains.

Done: two playable heroes (Joshua, Dad) on Tab; walk, run, jump, shoot; steal and drive cars; wanted stars and VPD cruisers that chase; pedestrians made for the game; Dad's Hard Drive mission; real shop signs; radar minimap that turns with the camera; full-screen map (M or pause) with zoom and drag; settings for mouse speed, invert look, field of view, camera distance, minimap, view distance, shadows, volume and full screen; over-the-shoulder aim on right-click, look back on C, speed-based field of view, gamepad look, and a driving camera that lets you look around. Rounder trees with varied greens, drifting clouds, gulls, 22 pedestrians, and a two-handed shooting stance over the walk. Headless QA plus a scripted mission demo run on every change. Loop state: docs/LOOP-HANDOFF.md.

Honest grade: GTA 3 B-, GTA 4 C-, GTA 5 D, GTA 6 F.

### Timeline (set 2026-12-09, nightly loops)
| Level | What it means | Target |
|---|---|---|
| GTA 3 | Missions, cash, health, arrests, traffic, guns, radio, one city | Spring 2027 |
| Vice City / San Andreas | 15 to 20 missions, day and night, weather, shops, side jobs, bigger map | End of 2027 |
| GTA 4 | Detailed city, reactive people, physics, phone, story cutscenes | 2 to 3 years, needs art help |
| GTA 5 | Three heroes, heists, the whole Lower Mainland, online | 5+ years, needs a small team |
| GTA 6 | Photoreal crowds, motion capture, a $2B budget | Not a solo goal |

### Godot next, in order
Ranked from docs/GAP-MATRIX.md, cheapest high-impact first. Each item is one pass and proves itself with `--qa` (and `--demo` where a mission is involved).
1. [x] Cash: a cash counter on the HUD, mission rewards from docs/STORY.md ($500 for Dad's Hard Drive), saved with the game. QA: the demo ends with cash up by 500 and it survives save and Continue.
2. [x] Health and WASHED OUT: a health bar on the HUD, damage from car hits and falls (gunfire once cops shoot, item 8), a WASHED OUT screen, respawn at VGH (or the mission marker) with a small cash fee. QA: set health to 0, assert the respawn spot and the fee.
3. [x] BOOKED: at 2+ stars, on foot within 8 m of a stopped cruiser for 3 s (cruisers stop at 7 m today), ends in BOOKED; on-foot arrests at 4+ stars come with item 8, respawn at VPD on Cambie, lose some cash and stars. QA: park the hero by a cruiser, assert BOOKED within 4 s.
4. [x] Waypoints and GPS: click the big map to set a waypoint, a road route drawn on the radar, and missions use the same route to their marker. QA: set a waypoint, assert a route of road points that ends within 20 m of it.
5. [x] Mission table and step runner in `action.gd`: move Dad's Hard Drive onto data steps with no change in play, then add `timer`, `lose_stars` and `hold`. QA: the demo still passes step by step.
6. [ ] Genius Bar (Joshua, Apple Store; was Seed Round) and No Pay, No Door (Ben) on the runner (done, v2.9.0), then Burrard Bridge, Rush Hour, then Repo (Brian, the F3 van). QA: a `--demo` per mission reaches its last step.
7. [ ] Traffic: 12 to 20 cars that follow the road lanes, slow for the car ahead and the hero, and honk; E pulls the driver out. Parked cars stay. QA: after 10 s every traffic car has moved and none sits inside a building.
8. [ ] Police tiers: at 3 stars cops leave the car and shoot (low damage, real tracers), at 4 a roadblock on the route ahead, stars only fade out of sight of every cop. QA: health drops at 3 stars; stars hold while a cop can see the hero.
9. [ ] Guns and fists: ammo and R to reload, a shotgun and SMG as spinning pickups, Q to switch, a punch on V that knocks peds down (F stays shoot). QA: empty mag blocks shooting until reload; a punch drops a ped.
10. [ ] Rain and night: a day clock (one game day per 48 min), sun and sky follow it, lamps and windows light up at night, rain that comes and goes with wet-road shine, peds open umbrellas. QA: at 22:00 the sun is down and lamps are lit; rain on makes umbrellas show.
11. [ ] Facades: extend godot/scripts/building.gdshader (windows, shopfronts and cornices already exist) with lit windows at night, awnings and street furniture. QA: screenshot at street level shows window rows; frame time stays under budget at view 1800.
12. [ ] Car radio: three stations of original loops plus short Vancouver talk bits, comma and period to change station in a car (E stays get out, Q stays weapon switch), the station name as a toast. QA: entering a car starts a station; changing it swaps the stream.
13. [ ] Living streets: 4+ ped looks, peds who film or call the cops so stars come from being seen, and hydrants, benches and poles that fly when hit. QA: a crime with no witness adds no star; a car hit knocks a pole over.

## v2: the list (ships as 3.0.0)

Joshua's v1 shipped as 2.0.0 (free roam on foot or by car across the Lower Mainland). v2 is about making it look and play like a real game. Every item gets screenshots or a video before it counts.

- [ ] People: replace the crowd with Higgsfield-rigged people (eight or so looks, men and women, all ages) wearing Joshua's walk, run, jab and fall, like the store staff now.
- [ ] Stores you walk into: a gun store where you buy guns and ammo, a barber that changes Joshua's hair, a clothing store that changes his outfit, a cafe and a pawn shop, each with its own interior.
- [ ] Guns that look like guns: a model per weapon in his hand, muzzle flash, shell casings, a reload, and recoil in the camera.
- [ ] All of Vancouver: join Kits, East Van and the downtown map into one city, then Richmond and Burnaby, with streaming so it stays fast.
- [ ] Open ocean west of the old map edge on the big-road map (Overture has no ocean polygons; use the land polygons and fill the rest as sea).
- [ ] Parked cars against walls you can still steal and drive (snap a stolen car onto the nearest lane).
- [ ] Brookswood landmarks across the whole neighbourhood, not just 40 Avenue.
- [ ] The story on the real streets: missions, heroes, weapons and radio from play.html running on city.html.
- [ ] Polish carried over: the Port Mann overhead, buildings inside the fort and the Big House, music for the trailer, Richmond Centre, Coquitlam and Port Coquitlam.

## Where we are (end of 2026-09-22)

Unreal engine live: real Vancouver streets stream via Google 3D Tiles and MCP. Live at vancouvervice.heyitsmejosh.com, repo nulljosh/vancouvervice (local folder is still `~/Documents/Code/vancouvervice`).

- **Main game** (`site/play.html`): simplified Vancouver and Victoria. Fists, pistol, shotgun, SMG. Cars that smoke, burn and explode. Five-star cops that shoot back. Five story missions then endless side jobs. Three heroes with perks (Joshua in Gastown, Ben in Kits, Alexandre in Victoria), switched with a GTA V style camera flight. XP, levels, ten achievements, saves, live Vancouver weather, radio stations, neighbourhood crowds, strangers who bump, chat or fight.
- **Real streets** (`site/city.html`): downtown built from OpenStreetMap. 3,359 real buildings, 8,378 named streets, signs, traffic lights, streetlights, 140 cars in traffic, cop chases, walk-in interiors for 2,609 real places, 7-Eleven robberies, online play for everyone on the page. Victoria (`?area=victoria`, Tab flies there), Kits and Langley data exist. SkyTrain guideway, stations and one moving train are scaffolded.
- **Real Vancouver beta** (`site/real.html`): Google photorealistic 3D tiles through Cesium.
- **People:** 12 realistic Microsoft Rocketbox people (MIT) plus a Mixamo hero, converted with Blender.
- **Apps:** native shells on every platform. Windows in C# (WPF plus WebView2), Linux in C (GTK plus WebKitGTK), Mac and iOS in SwiftUI, Android in Java. No Electron.
- **Quality:** CI builds every platform and runs a 31-check web suite, a city gameplay test, map data tests and a Mac self-test.

Honest grade today: GTA 1/2 A-, GTA 3 C, GTA 4 D, GTA 5 and 6 F.

## Next up, in order

- [ ] Rebuild the Unreal project on a new NVMe drive from tools/ and unreal/ scripts, committed with Git LFS.

1. ~~**Unreal version.** UE 5.8.2 installed, MCP server running on 18000, real Vancouver from Google 3D Tiles streams live, player placed at Granville & Georgia, three heroes (Joshua, Ben, Alexandre) ready to play.~~
2. **Drivable car** (so players can get around, test vehicle physics, cops follow you). Commit and test it headless.
3. **Funny Vancouver chaos** (Joshua asked for all of these, GTA-style satire, nobody vulnerable as the punchline): bike lane rage cyclist, seagulls steal your hot dog at English Bay, SkyTrain surfing, crypto bro in a Patagonia vest, condo presale campout brawl, rain rage road fights, Lululemon sale stampede in Kits, Tesla bros drag racing in Coal Harbour, film crew blocking the street (steal the prop cop car), weed delivery mission, open house real estate agent chasing you, 2011-style hockey riot, wet coast driver doing 30 in the fast lane.
3. **Detail islands.** Granville and Georgia shipped (docs/worlds/granville-georgia). Next: import the glTF into Unreal over MCP, then Gastown, Robson at Burrard, Waterfront. Atlas the storefront textures before island five.
3. **Move gameplay onto the real streets.** Missions, heroes, weapons, radio and weather from the main game, running on the OpenStreetMap city. Eventually the real streets become the main game.
4. **SkyTrain for real.** Ride it (enter at a station, fast travel between stations), trains on every line, underground sections downtown instead of the elevated scaffold, SkyTrain surfing.
5. **Bigger map.** Join downtown, Kits, Burnaby, Richmond, North Shore, Surrey and Langley into one city with streaming. Bridges and the Sea to Sky.
6. **Real Victoria gameplay.** The ferry from Tsawwassen, Alexandre's missions, the Legislature, the Inner Harbour.

## Gaps against GTA 3

- A story with characters, cutscenes and a reason to care. We have five text missions.
- Voice acting or at least voiced one-liners.
- Real radio stations with DJs and ads (ours are procedural beats).
- More weapons (bat, knife-free melee, rifle, grenades), weapon pickups and ammo shops.
- Hospitals and police stations you respawn at, safehouses you save at.
- Vehicle variety: bikes, boats (the harbour), a helicopter.
- Car damage that shows (dents, lost doors), not just smoke and fire.

## Gaps against GTA 4

- Physics: ragdolls, heavy driving, crashes that feel real.
- Animation: people who stumble, fall, get up, react, not just walk and idle.
- A phone: calls, texts, contacts, mission givers.
- Pedestrians with daily routines, jobs, homes, conversations.
- Interiors that feel lived in (ours are generated rooms).
- Lighting at night: headlights, neon, wet reflections.

## Milestone: vertical slice (the first five minutes), then package it

Converge here first, then fan out. Joshua as himself (real skin, fitted glasses, black polo) bursts out of the Apple Store on Georgia, employees chase him out, he jacks the car at the curb, the cops come, he loses them, he pawns the Mac minis on Granville. Package it as a Mac .app, QA the real app, ship it as 1.27.

- [ ] In-game autoplayer behind a launch flag (-autoplay) so the packaged app tests itself, writes a PASS/FAIL file and a screenshot.
- [ ] Build in the editor without Play; QA on the packaged app at each milestone.

After the slice: fan out across graphics (street-level tile detail, lighting), story (missions 5 to 14), systems (guns, minimap, radio), people (Ben, Alexandre, family scans), audio, more cities.

## Unreal build: gaps against GTA 5, in build order

- [ ] Core Data look: fair freckled skin, curly ginger hair, male body, black crewneck over a white collar.
- [ ] Wardrobe on the male body: black polo (rebuild, straight hem, clean shoulder) and a grey hoodie with a parody "Gastown Polo" bear logo top left (bear in a blue-and-green toque holding a coffee, no real brand marks).
- [ ] Fast travel on Tab between Vancouver, Victoria, Seattle, Toronto, New York (unreal/fasttravel.dsl).
- [ ] Minimap top right: top-down scene capture of the Google tiles, stars beside it.
- [ ] Apple Store opener: two employees chase you out, Mac minis line in the corner.
- [ ] Pawn shop on Granville, cash counter.
- [ ] Ben and Alexandre as switchable MetaHumans (face scans).
- [ ] Brian (Dad), Christine (Mom) and Sarah (sister) as MetaHumans from iPhone face scans (/face-scan), for the garage, dinner and dock scenes.
- [ ] Godot: mission table + step runner, then Seed Round, Burrard Bridge Rush Hour and Repo from docs/STORY.md; fail states after.
- [ ] Mac .app release, splash and loading screen while the city streams in.
- [ ] Windows .exe: package on a Windows PC or a rented cloud Windows GPU box (Unreal only packages Windows on Windows).

## Gaps against GTA 5

- Three full characters with their own stories, not just perks.
- Heists: plan, pick a crew, pull the job.
- A big map with countryside, mountains, water, air.
- Property, businesses, stocks.
- Online modes: races, deathmatch, shared cops and heists.

## Gaps against GTA 6 (previews)

- Photoreal everything: this is the Unreal plus Google tiles path.
- Crowds of hundreds with unique faces (MetaHumans).
- Social media satire inside the game (an in-game Instagram and TikTok).
- Weather and time that change how the city behaves.

## Quick polish list (small, any session)

- Better car models (more than the Ferrari): search MIT or CC0 glTF cars.
- More people models: the rest of the Rocketbox set, plus Mixamo characters.
- Add the vancouvervice domain to the Cesium token so the 3D beta works there.
- Signing keys for Windows, Mac notarisation and Android so apps install without warnings (`apps/README.md`).
- App Store: screenshots, description, privacy answers, $0.99 upfront per GTM.md.

- Move the old technical README notes into `docs/ARCHITECTURE.md`.

## How to pick this up

Open Claude Code in `~/Documents/Code/vancouvervice` and paste:

```
/loop Work through roadmap.md for Vancouver Vice, top to bottom. One item per round: build it, test it headless (node tests/web.mjs, node tests/city.mjs), deploy with npx wrangler deploy, commit, tag a release, update the landing page and README if it's user-facing, and check it off here. Keep usage lean: one Haiku subagent at most. Self-grade honestly against GTA 3 after each round.
```

- [ ] Apple Store heist opener: Apple employees chase the player out the door (AI pawns that run at the player during mission one, no navmesh needed, AddMovementInput toward player), Mac mini props to grab
- [ ] Glasses on Joshua (attach a glasses mesh to the head socket)
- [ ] In-game graphics setting: a Low/Medium/High key that sets the tileset MaximumScreenSpaceError (12/6/3) at runtime, so nearby streets are sharp and far tiles stay cheap on 16 GB

## Queued 2026-11-02 (Joshua, in order)
- [ ] Mission one starts inside the store: grab a few Mac minis, fight the employees to get out, then a getaway car and losing the cops. This is the next build.
- [ ] Guns in the packaged build: pick one up, fire it with muzzle flash and a reload, ammo that runs out.
- [ ] Cops scale with stars: more cops, and tougher ones, as the wanted stars rise.
- [ ] Car damage: dents and lost panels that show on the car, not just smoke and fire.
- [ ] Lag: the packaged build still feels laggy. Profile the frame spikes and cut them before the next art pass.

## Queued 2026-10-01 (Joshua, in order)
- [ ] Body reads as a lean 6 ft man (Masculine/Feminine +2, rebuild running). Photo for the brother.
- [ ] City renders as you walk: splash screen holds until the tiles around the player are loaded, sharp tiles near the player, cheap far away. No sky spawn, no waiting on Cesium.
- [ ] Title screen with New Game, Continue, Settings, Quit.
- [ ] Save and load: position, mission index, cash, stars, to Saved/SaveGames; autosave on mission complete.
- [ ] Settings: graphics (tile detail Low/Medium/High), audio, controls, invert look.
- [ ] Live weather from Open-Meteo for the real Vancouver sky (the web game already does this).
- [ ] Drivable car: mission one ends at the car, the drive test exists; make it hold up, then the chase and drive-by shooting.
- [ ] Walk animation: the leader-pose walk cycle is wired but untested; Joshua slides today.
- [ ] External NVMe SSD for the engine and project; every 30-minute wait today was the LaCie spinning disk (125 MB/s).
  - Plan (2026-10-17): buy a 1 TB Samsung T7 Shield (about $140 to $230 CAD, check Amazon.ca), move the engine, project and the 294 GB on the LaCie over, then sell the LaCie back to Dad for about $200. Until then: avatar and optimization work stays outside the editor.
  - Unreal work is one day a week until the SSD lands. Optimization, README screenshots and the promo video run on the web version (site/city.html, real.html) meanwhile.

## Ingested 2026-10-01

## Ingested 2026-10-02
- [ ] Try VibeUE (https://github.com/kevinpbuckley/VibeUE, branch 5-8, MIT) as a faster interface than our laggy, slow Unreal MCP. Needs Epic's native Unreal MCP + Editor Tools plugins on. Compare latency on one task. Wiki: vancouvervice.md.

## Ingested 2026-10-25
- [ ] Poster-style landing built from our own story renders (original, not a copy of Rockstar's site)
- [ ] Rename to one word. (Probe Apple/store names first, one name everywhere.)

## Ingested 2026-11-13
- [ ] Next: multiple people, and the entire city fully mapped out.
- [ ] Hella QA, testing, no crashing.
- [ ] Probably better menu design, plus tutorial and onboarding.

## Ingested 2026-11-29
- [ ] Refresh promo art in README; simplify README (too wordy)
- [ ] Find a better name: shorter, one word, Vancouver related
- [ ] Higgsfield credits reset; see what we can generate
- [ ] Game QA'd on our machine: lots of little notes, pretty good
