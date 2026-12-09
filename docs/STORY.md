# Vancouver Vice: Story and Missions

Two heroes, one hard drive, ten missions. This replaces the Unreal-era four-hero draft (still in git at `067144b`).
Coordinates are game metres from `site/data/downtown.json` (origin 49.2833, -123.1187; +x east, +z south),
from `x = (lon + 123.1187) * 72614`, `z = -(lat - 49.2833) * 111200`. "POI" means the name exists in `downtown.json` pois.

## Premise

Joshua is an indie dev in a downtown shoebox whose rent went up again while his app is still "almost done".
His dad Brian runs a garage door business out of a garage on Yew Street in Kitsilano and has opinions about all of it.
To cover rent, Joshua takes one job from Pierce Kowalchuk, founder of RainCoin (a token that pays out every day it
rains, so it has never gone down) and brags about the Bitcoin he mined at fifteen on an old hard drive in Dad's garage.
Pierce's guys rob the garage the same night. RainCoin is about to meet its first dry spell in years, and Pierce
needs that wallet before condo king Harlan Vance finds out his presale deposits are parked in RainCoin. Father and
son spend the rain, the traffic, the parking and the seagulls getting the drive back, again and again. The drive's
password is the garage door code. It's always the garage door code.

**Cast.** Joshua (hero, downtown, fast talker). Brian "Dad" (hero, Kits, dry, practical, owns the garage door
opener and the high ground). Ben (hero, Joshua's brother, Yaletown, grey hoodie and a blue snapback; his missions are
still to write). Pierce Kowalchuk (RainCoin founder, Patagonia vest, Gastown loft by the Steam Clock).
Harlan Vance (presale developer, Coal Harbour yacht). Christine, Mom (phone only: she calls during missions).
Pierce's "community": guys in vests. The targets are always crypto bros, developers and hired muscle; never the
people the city is hardest on (CLAUDE.md rule).

**Fail states (all missions, new).** WASHED OUT: the hero goes down. BOOKED: busted at 4+ stars, or stopped next to
a cruiser for 3 s. Retry puts you back at the mission's yellow marker.

## Step vocabulary

Every step below is one of these. Types 1 to 9 run on the step runner in `action.gd` (`MISSIONS`); 10 to 12 are new and costed in the feature table.

| # | Step | Done when | Today |
|---|---|---|---|
| 1 | `steal` | hero is in a car (optionally *the* mission car) | yes |
| 2 | `drive_to(at, r)` | in a car within r of `at` (slow, for parking) | yes |
| 3 | `kill(n, at)` | n red-tagged peds spawned near `at` are dead | yes, idle targets |
| 4 | `pickup(at)` | on foot within 2.2 m of a spinning prop | yes |
| 5 | `walk_to(at, r)` | on foot within r of `at` | yes |
| 6 | `stars(n)` | wanted is set to n (cops spawn at 2+) | yes (`crime`) |
| 7 | `lose_stars` | wanted back to 0 | yes |
| 8 | `timer(s)` | wraps a step; fail at 0 | yes (`time` on any step) |
| 9 | `hold(at, s)` | stay inside the marker for s seconds | yes |
| 10 | `chase(target)` | reach a fleeing car / runner / gull | new |
| 11 | `tail(target, min, max)` | stay between min and max metres until it parks | new |
| 12 | `switch(hero)` | control passes to the other hero mid-mission | new |

## Act one: Rent Is Due

**1. Seed Round** (Joshua) *built, `seed_round` in `action.MISSIONS`*
Pierce pays half of Joshua's rent to collect a hardware wallet from a rival bro's hotel suite.
Where: Apple Store POI (8, 16) start; Steam Clock (715, -129), Pierce's loft; Fairmont Pacific Rim POI (116, -546).
Steps: steal; drive_to Steam Clock; walk_to the loft door (briefing banner); steal; drive_to Fairmont Pacific Rim;
kill 2 (the rival's security); pickup the wallet; steal; drive_to Steam Clock.
Fail: WASHED OUT, BOOKED. Reward: $1,200 (half of one month in a Yaletown one-bedroom).
> PIERCE: "We're not a currency, Josh. We're a weather-backed community."
> Objective: *Bring Pierce the wallet. Try not to mention your dad's hard drive.* (He mentions it.)

**2. Dad's Hard Drive** (Brian) *built, in `action.gd`*
Pierce's guys rob the garage, can't get past the password, and pawn the drive for forty bucks.
Where: Dad's garage on Yew St (-2668, 1636; next to the Arc'teryx POI); "Granville Pawn" (fictional), auto-placed down
the street (W 4th Ave). Steps: steal; drive_to pawn; kill 2; pickup drive; steal; drive_to garage.
Fail: none yet (WASHED OUT once fail states land). Reward: $500.
> DAD: "Forty dollars. I paid two hundred for that drive in 2011."
> Objective: *Someone pawned Dad's hard drive. Get it back.*

**3. Burrard Bridge, Rush Hour** (Joshua)
Pierce reports Joshua's car stolen (it is) and his vests come hunting; Joshua runs for Dad's across the bridge.
Where: Steam Clock (715, -129) start; Burrard Street Bridge midspan (-1336, 901; road "Burrard Street Bridge");
Dad's garage (-2668, 1636). Steps: steal; stars(2); lose_stars; drive_to bridge midspan; drive_to garage;
walk_to the garage door.
Fail: WASHED OUT, BOOKED. Reward: Dad's garage becomes Joshua's save point too; Mom calls for the first time.
> DAD: "You mined *what* on my drive?"
> Objective: *Lose the cops, then get to Dad's. The bridge is backed up. It's always backed up.*

## Act two: Bull Market

**4. Repo** (Brian)
Pierce seizes Dad's work van as "collateral". Dad repossesses it from Pierce's condo parkade.
Where: garage start; Olympic Village parkade (777, 1479; Olympic Village station (218, 1850) nearby).
Steps: drive_to the parkade; kill 3 (vests guarding the van); steal the mission van; stars(2); lose_stars; drive_to garage.
Fail: WASHED OUT, BOOKED, van left behind. Reward: the work van (slow, heavy, rams cruisers off the road).
> DAD: "Forty-two dollars a day to park down here. They can keep it. No. I want the van."
> Objective: *Take back the van. Leave the parking ticket.*

**5. Launch Party** (Joshua)
Crash RainCoin's token launch on Granville, take Pierce's laptop, and learn Harlan Vance is in it.
Where: Levels Nightclub POI (288, 4), Granville St; Coal Harbour marina (-457, -801).
Steps: drive_to the club; kill 2 bouncers; Pierce's driver grabs the laptop and runs; steal; stars(3); chase
the driver's car toward the marina; kill 1 (the driver); pickup the laptop; lose_stars.
Fail: WASHED OUT, BOOKED, driver reaches the marina before you. Reward: $2,000; reveals the forecast plot.
> SCREEN ON STAGE: "RAINCOIN: The only Vancouver asset that goes up."
> Objective: *The forecast says nine dry days. Pierce needs your Bitcoin by Friday.*

**6. Seagull Season** (Brian)
Dad keeps the wallet's backup USB in his fish-and-chips hand at Kits Beach. A seagull takes both.
Where: garage start; Kits Beach (-2593, 979); Paradiso Italian Gelato POI (-2621, 1228), where the gull drops it.
Steps: drive_to Kits Beach; chase the gull on foot (moving marker, 3 perches along the beach);
pickup USB at the gelato shop; drive_to garage. No guns: shooting near the beach is a 3-star crime and the gull
has done nothing legally wrong.
Fail: WASHED OUT, gull leaves the map edge, timer(150). Reward: Dad's "Seagull Whisperer" stat (beach peds ignore you).
> DAD: "Fourteen years in Kits. First time I've chased one."
> Objective: *Follow that gull. Guard your fries.*

**7. False Creek** (Joshua)
Pierce's vests corner Joshua at the Granville Island market; the only way out is a charter boat.
Where: Granville Island Public Market (-1184, 1179; JJ Bean POI); Blue Pacific Yacht Charters POI (-1321, 1338);
Olympic Village waterfront (777, 1479).
Steps: walk_to the market; kill 3; walk_to the charter dock; steal the boat; stars(2); drive_to Olympic Village
under the Cambie Bridge; lose_stars.
Fail: WASHED OUT, BOOKED (harbour patrol), boat sinks. Reward: boats unlocked; the dock becomes a fast-travel spot.
> JOSHUA: "I don't know how to drive a boat." DAD (phone): "It's a car that's wet. Go."
> Objective: *Get off the island. It's not really an island.*

## Act three: Rainy Day Fund

**8. Sliding Doors** (Brian)
Dad clones the parkade gate remote at Vance's presale centre to grab the ledger: the deposits are in RainCoin.
Where: Vance's presale centre (fictional), Yaletown, by Yaletown–Roundhouse station (-233, 969) and the Yaletown
Brewing Company POI (-168, 868).
Steps: drive_to the parkade; hold(gate, 10) while the remote learns the code; kill 3 guards; pickup ledger;
steal; stars(3); lose_stars; drive_to garage.
Fail: WASHED OUT, BOOKED, leaving the gate zone resets the hold. Reward: $5,000; Vance's yacht berth.
> DAD: "Thirty years of garage doors. Every gate in this city opens on the same four chips."
> Objective: *Stand by the gate. Look like you belong. You're a guy in a fleece in Yaletown. You belong.*

**9. Expo Line** (Joshua)
Pierce's runner snatches the drive outside Granville station and jumps the SkyTrain. Race it along the guideway.
Where: Granville station (193, 8); Stadium–Chinatown (682, 431); Main Street–Science World (1326, 1122);
Science World (1082, 1101; White Spot POI).
Steps: chase the runner on foot to the platform; steal; tail the train (stay within 120 m) past Stadium–Chinatown;
drive_to Main Street–Science World before the doors open; kill 1 (the runner) plus 2 vests waiting; pickup drive.
Fail: WASHED OUT, BOOKED, train leaves Main Street with the runner aboard. Reward: $3,000; the SkyTrain is rideable.
> JOSHUA: "That drive has been stolen more times than Dad's bike."
> Objective: *The train has no driver. You do. Beat it to Main Street.*

**10. Rainy Day** (Joshua and Brian)
Pierce and Vance try to sail out of Coal Harbour with the deposits. Dad drives; Joshua shoots; then switch.
Where: Waterfront station (471, -318) pickup; Canada Place (552, -612; FlyOver Canada POI); Coal Harbour marina
(-457, -801); Dad's garage (-2668, 1636).
Steps (as Brian): steal the work van; drive_to Waterfront; (Joshua gets in) switch(Joshua); kill 4 vests from
the passenger seat while the van follows the seawall to the marina (AI driver); switch(Brian); kill 2 on the dock;
pickup the drive from the yacht; stars(4); lose_stars; drive_to garage.
Fail: WASHED OUT (either hero), BOOKED, yacht clears Canada Place. Reward: the wallet opens. After tax and one year
of rent, Joshua can afford a Yaletown parking spot. Pierce and Vance are BOOKED in the closing banner.
> DAD: "Next time, ask before you mine anything in my garage."
> Closing banner: *It starts raining. RainCoin is up 400%. Nobody involved is allowed to own any.*

## New engine work, ranked by cost

S = under a day, M = a few days, L = a week or more. F0 is the shared prerequisite.

| Rank | Feature | Cost | Missions |
|---|---|---|---|
| F0 | Data-driven missions: `MISSIONS` array of step dicts (`{type, at, n, r, text}`), a generic step runner replacing the hard-coded `match` in `_mission()`, objective text from the step, one QA autopilot per mission in `main.gd` | S to M | all |
| F1 | Markers at fixed coordinates or POI names (lookup in `downtown.json` pois), not only "down this street" | S | all but 2 |
| F2 | `stars(n)` / `lose_stars` steps (wanted already decays every 25 s; just check `wanted == 0`) | S | 3, 4, 5, 7, 8, 9, 10 |
| F3 | Named mission vehicle you must steal (the code already keeps `mission.car`) plus a van model | S (logic) + M (asset) | 4, 10 |
| F4 | Fail states WASHED OUT / BOOKED, player health, retry from marker | M | all |
| F5 | Armed targets that shoot back (today they stand idle) | M | 1, 4, 5, 7, 8, 9, 10 |
| F6 | `timer` and `hold` steps with HUD countdown | S | 6, 8 |
| F7 | `chase` / `tail`: an AI fleeing car (cop pursuit logic inverted), runners on foot, distance band | M | 5, 9 |
| F8 | Flying gull: a prop flying a short perch-to-perch path; reuses F7's moving marker | M | 6 |
| F9 | `switch(hero)` mid-mission, AI driver on a path, shooting from a passenger seat | M to L | 10 |
| F10 | Boats on False Creek: water must stop being `blocked`, boat handling, dock spawn | L | 7, 10 |
| F11 | SkyTrain: train on `downtown.json` rail lines, stations, schedule, a train to tail and to board | L | 9 (and free roam) |

## Build these next (cheapest first)

The live order is roadmap.md "Godot next" (cash, health and BOOKED come first now); the missions below keep this order within it.

1. **Seed Round (1).** Needs F0 and F1 only: the same steal / drive / kill / pickup / return loop as Dad's Hard Drive,
   moved onto real POIs. Building it is the refactor every other mission needs, and it gives Joshua his first mission.
2. **Burrard Bridge, Rush Hour (3).** Adds F2, a few lines. No targets, no props; tests long drives across a real
   bridge and the cops end to end. Links Joshua's story to Dad's garage.
3. **Repo (4).** Adds F3's logic (must steal *this* car) and three targets; ship it with the stock sedan painted as
   the van, swap the model later. Gives Brian a second mission and alternates heroes 1, 2, 3, 4 in story order.

F4 (fail states) should follow right after these three, before any mission that needs a timer or a chase.
