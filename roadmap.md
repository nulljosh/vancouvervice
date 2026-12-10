# Vancouver Vice roadmap

The goal: a GTA-style game in the real Vancouver and the Lower Mainland, good enough that friends play it for real. Measured honestly against GTA 3 through GTA VI. The native game is Godot 4.7 (Mac, Windows, Linux); the browser game and the Unreal build for strong Macs are side tracks (see `UNREAL.md`).

## Where we are (2.14.0, 2026-12-09)
Three heroes on Tab (Joshua, Dad, Ben), each in their own town. Walk, run, shoot, steal and drive cars that dent, burn and blow up. Traffic on the road graph, parked cars, pedestrians that bump and panic. Wanted stars, cruisers that scale with stars, roadblocks, cops that shoot. Three story missions on one step runner. An original score that builds with the stars. The whole Lower Mainland: 20 towns joined by a half-scale Highway 1 map, each town loading as you drive in.

Honest grade: GTA 3 B, Vice City C+, GTA 4 C-, GTA V D, GTA VI F.

## Releases to 10.0
One theme per major version. A major ships when a player would notice the leap in the first ten minutes. Minor versions ship along the way.

| Version | Theme | Done when |
|---|---|---|
| 3.0 | A living city | 10+ walker looks, buildings with roofs, balconies and awnings, scenery along the highway, day and night, rain, traffic lights that cars obey |
| 4.0 | Money and shops | Gun store, clothes, car upgrades and a respray, gas stations and corner stores you can rob, safehouses to save at |
| 5.0 | The story | 15+ missions across the Lower Mainland for all three heroes, mission givers on a phone, short cutscenes, voiced one-liners |
| 6.0 | Fights and chases | Weapon wheel, melee, cover, ragdolls, a police helicopter at 4 stars, cops on foot that flank |
| 7.0 | Ways to get around | Motorbikes, boats in the harbour and the Fraser, a helicopter, SkyTrain and SeaBus rides, many more car models |
| 8.0 | Heists | Plan, pick a crew, all three heroes in one job, a big score at the end |
| 9.0 | Online | Co-op free roam and races with a friend |
| 10.0 | Ship it | Steam page, controller support, accessibility, a performance pass, a trailer |

## Next, in order (the loop takes the top item)
1. Building detail: roof clutter (AC units, water tanks, penthouses), balconies on residential towers, awnings and lit signs on shopfronts.
2. More walker models (8 or more, free CC0 rigged characters retargeted to the hero rig, or Higgsfield if credits allow).
3. Scenery on the Highway 1 map: trees, farm fields, barns and strip malls so it isn't bare grass.
4. Day and night with lit windows and pooled street lights; rain with wet roads.
5. Traffic lights at junctions that traffic stops for.
6. The trailer: re-record with marks (fixed in 2.13.0), cut with `tools/make_trailer.py`, put it on the site.
7. Shops: gun store, clothes, car upgrades (4.0 starts here).
8. Gas station and corner store robberies.
9. Missions outside downtown (Brookswood and Langley first).
10. Godot QA in CI on Linux, and a smoke launch of the Windows and Linux builds.

## Known issues
- Joshua's Genius Bar chase is flaky in the scripted demo (the target sometimes gets away).
- One police QA check is flaky on random spawn spots (about 1 in 4 runs).
- The scripted driver rear-ends traffic and sometimes wedges on corners (it unsticks itself).
- Arriving on the Highway 1 map can snap you a few hundred metres to the nearest big road.

## Still open from earlier lists
- A one-word name, then rename everywhere.
- Menu design, a tutorial and onboarding.
- Parody brand names on towers and shops before selling (`money.md`).
- Signing for Windows, Mac notarisation and Android so the apps install without warnings (`apps/README.md`).
- Victoria: the Tsawwassen ferry, Alexandre's missions, the Legislature.
- Funny Vancouver chaos: bike lane rage, seagulls stealing hot dogs at English Bay, rent jokes (never punching down).

## How to pick this up
See `docs/LOOP-HANDOFF.md` for the restart prompt and how to test. Every change proves itself with headless QA (`--qa`, `--demo`), ships with a CHANGELOG entry, and updates this file.
