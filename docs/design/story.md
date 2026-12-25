# Vancouver Vice: Story and Missions

Two heroes, one hard drive, ten missions. This replaces the Unreal-era four-hero draft (still in git at `067144b`).
Coordinates are game metres from `site/data/downtown.json` (origin 49.2833, -123.1187; +x east, +z south),
from `x = (lon + 123.1187) * 72614`, `z = -(lat - 49.2833) * 111200`. "POI" means the name exists in `downtown.json` pois.

## Premise

Joshua is an indie dev in a downtown shoebox whose rent went up again while his app is still "almost done".
His dad Brian runs a garage door business out of a garage on Yew Street in Kitsilano and has opinions about all of it.
His MacBook dies a week before launch, so it goes to the Genius Bar at the Apple Store on Robson, and someone else
picks it up first: Pierce Kowalchuk, founder of FastFollow, a Gastown app studio that ships a copy of your app
before you do. Joshua gets the laptop back, but every backup he has made since he was fifteen lives on an old hard
drive in Dad's garage, and Pierce's guys rob the garage the same night. Condo king Harlan Vance is FastFollow's
biggest investor, with his presale buyers' deposits. Father and sons spend the rain, the traffic, the parking and
the seagulls getting the drive back, again and again. The drive's password is the garage door code. It's always
the garage door code.

**Cast.** Joshua (hero, downtown, fast talker). Brian "Dad" (hero, Kits, dry, practical, owns the garage door
opener and the high ground). Ben (hero, Joshua's brother, Yaletown, grey hoodie and a backwards Dodger-blue cap; fixes garage
doors for Dad and takes the work van home). Pierce Kowalchuk (FastFollow founder, Patagonia vest, Gastown loft by
the Steam Clock).
Harlan Vance (presale developer, Coal Harbour yacht). Christine, Mom (phone only: she calls during missions).
Pierce's "community": guys in vests. The targets are always tech bros, developers and hired muscle; never the
people the city is hardest on (CLAUDE.md rule).

**Side jobs (built).** Demo Day (Joshua, convention centre pitch), Spring Tension (Brian, a Kits spring repair), Smart Garage (Ben, the Doorly.AI master remote in Gastown), Door Hangers (Ben, a foot chase after a growth hacker hanging fake flyers on Dad's customers' doors on Harwood Street), The Favour (Joshua drives his sister Sarah to an interview; she's the hacker he needs next, she never fights). 16 missions in all.

**Mission intros (built).** `giver` on a mission def: the job opens on a letterboxed orbit (`ui.letterbox`, `player.cine_t`) and the giver phones the sub line in.

**Phone calls (built).** A step can carry `"call": [who, line]`; `ui.call_card` shows it top left for 6 s. Mom calls once in every story mission.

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
| 13 | `ride(at, n, v)` | an AI driver takes the mission car to `at` while you shoot the n vests on the way | yes |

## Act one: Rent Is Due

**1. Genius Bar** (Joshua) *built, `genius_bar` in `action.MISSIONS`*
Joshua's MacBook is ready at the Genius Bar. A guy in a vest picked it up an hour ago, and he knew Joshua's name.
Where: Apple Store on Robson (8, 16) start and finish; FastFollow's loft by the Steam Clock (715, -129).
Steps: steal; drive_to Steam Clock; kill 2 (Pierce's vests); pickup the MacBook; steal; drive_to the Apple Store;
walk_to the door; hold 8 s inside while the build uploads on the free Wi-Fi.
Fail: WASHED OUT, BOOKED. Reward: $1,200 (first week of sales, half the rent).
> GENIUS: "A guy in a vest picked it up an hour ago. He knew your name."
> Objective: *Uploading to App Review. Stay in the store.*

**2. Dad's Hard Drive** (Brian) *built, in `action.gd`*
Pierce wants Joshua's backups. His guys rob the garage, can't get past the password, and pawn the drive for forty bucks.
Where: Dad's garage on Yew St (-2668, 1636; next to the Arc'teryx POI); "Granville Pawn" (fictional), auto-placed down
the street (W 4th Ave). Steps: steal; drive_to pawn; kill 2; pickup drive; steal; drive_to garage.
Fail: none yet (WASHED OUT once fail states land). Reward: $500.
> DAD: "Forty dollars. I paid two hundred for that drive in 2011."
> Objective: *Someone pawned Dad's hard drive. Get it back.*

**2b. No Pay, No Door** (Ben) *built, `no_pay_no_door` in `action.MISSIONS`*
Harlan Vance's presale showhome on Davie opens at noon and its garage door is off its track. Dad sends Ben.
Where: Ben's place in Yaletown (-203, 978), the work van out front; the showhome at Davie and Burrard (-893, 400).
Steps: steal the van; drive_to the showhome (200 s); walk_to the door; hold 6 s (re-track it); Harlan pays
"net 90", so pickup his remote; steal the van; stars(1) (he calls the cops on his own garage door guy); drive_to home.
Fail: WASHED OUT, BOOKED. Reward: $350.
> HARLAN: "Bill my assistant. Net 90."
> DAD: "Net 90. He gets his remote back in 90 days."

**3. Burrard Bridge, Rush Hour** (Joshua) *built, `burrard_bridge` in `action.MISSIONS` (marker on the Kits half of the deck, -1646, 1022); starts after Genius Bar (each hero's missions run in table order)*
Pierce reports Joshua's car stolen (it is) and his vests come hunting; Joshua runs for Dad's across the bridge.
Where: Steam Clock (715, -129) start; Burrard Street Bridge midspan (-1336, 901; road "Burrard Street Bridge");
Dad's garage (-2668, 1636). Steps: steal; stars(2); lose_stars; drive_to bridge midspan; drive_to garage;
walk_to the garage door.
Fail: WASHED OUT, BOOKED. Reward: Dad's garage becomes Joshua's save point too; Mom calls for the first time.
> DAD: "Your whole app is on *my* drive? Since you were fifteen?"
> Objective: *Lose the cops, then get to Dad's. The bridge is backed up. It's always backed up.*

## Act two: Fast Follow

**4. Repo** (Brian) *built, `repo` in `action.MISSIONS`; two vests (three overwhelmed the bot), the van waits 30 m down the street from the fight*
Pierce seizes Dad's work van as "collateral". Dad repossesses it from Pierce's condo parkade.
Where: garage start; Olympic Village parkade (777, 1479; Olympic Village station (218, 1850) nearby).
Steps: drive_to the parkade; kill 3 (vests guarding the van); steal the mission van; stars(2); lose_stars; drive_to garage.
Fail: WASHED OUT, BOOKED, van left behind. Reward: the work van (slow, heavy, rams cruisers off the road).
> DAD: "Forty-two dollars a day to park down here. They can keep it. No. I want the van."
> Objective: *Take back the van. Leave the parking ticket.*

**5. Launch Party** (Joshua) *built, `launch_party` in `action.MISSIONS`; the chase is the driver's car (the `chase` step), 2 stars to lose, the marina comes back in mission 10*
Crash FastFollow's launch party on Granville, where Pierce is demoing Joshua's app with a new icon. Take his laptop and learn Harlan Vance is in it.
Where: Levels Nightclub POI (288, 4), Granville St; Coal Harbour marina (-457, -801).
Steps: drive_to the club; kill 2 bouncers; Pierce's driver grabs the laptop and runs; steal; stars(3); chase
the driver's car toward the marina; kill 1 (the driver); pickup the laptop; lose_stars.
Fail: WASHED OUT, BOOKED, driver reaches the marina before you. Reward: $2,000; reveals Vance's money in FastFollow.
> SCREEN ON STAGE: "FASTFOLLOW. Ship first. Ask never."
> Objective: *Same app. New icon. Same bugs.*

**6. Seagull Season** (Brian) *built, `seagull_season` in `action.MISSIONS`; the new `gull` step (`action._gull`, `_gull_tick`): 3 perches from the beach to the gelato shop, it hops when you get within 7 m on foot*
Dad keeps the backup USB in his fish-and-chips hand at Kits Beach. A seagull takes both.
Where: garage start; Kits Beach (-2593, 979); Paradiso Italian Gelato POI (-2621, 1228), where the gull drops it.
Steps: drive_to Kits Beach; chase the gull on foot (moving marker, 3 perches along the beach);
pickup USB at the gelato shop; drive_to garage. No guns: shooting near the beach is a 3-star crime and the gull
has done nothing legally wrong.
Fail: WASHED OUT, gull leaves the map edge, timer(150). Reward: Dad's "Seagull Whisperer" stat (beach peds ignore you).
> DAD: "Fourteen years in Kits. First time I've chased one."
> Objective: *Follow that gull. Guard your fries.*

**7. False Creek** (Joshua) *built, `false_creek`: boats are a car `kind` (`action._boat_body`) that only drives on water and lets you off onto dry land; `[x, z, "water"]` places and a `via` list of buoys for the bot. Harbour patrol is one star*
Pierce's vests corner Joshua at the Granville Island market; the only way out is a charter boat.
Where: Granville Island Public Market (-1184, 1179; JJ Bean POI); Blue Pacific Yacht Charters POI (-1321, 1338);
Olympic Village waterfront (777, 1479).
Steps: walk_to the market; kill 3; walk_to the charter dock; steal the boat; stars(2); drive_to Olympic Village
under the Cambie Bridge; lose_stars.
Fail: WASHED OUT, BOOKED (harbour patrol), boat sinks. Reward: boats unlocked; the dock becomes a fast-travel spot.
> JOSHUA: "I don't know how to drive a boat." DAD (phone): "It's a car that's wet. Go."
> Objective: *Get off the island. It's not really an island.*

## Act three: Rainy Day Fund

**8. Sliding Doors** (Ben) *built, `sliding_doors` in `action.MISSIONS`; 2 guards and 2 stars (the bot's limits), the gate hold resets if you step out; a roll-up parkade door on the wall rises with the hold (`"door": true` on any hold step)*
Ben clones the parkade gate remote at Vance's presale centre to grab the ledger: the presale deposits paid for FastFollow.
Where: Vance's presale centre (fictional), Yaletown, by Yaletown–Roundhouse station (-233, 969) and the Yaletown
Brewing Company POI (-168, 868).
Steps: drive_to the parkade; hold(gate, 10) while the remote learns the code; kill 3 guards; pickup ledger;
steal; stars(3); lose_stars; drive_to garage.
Fail: WASHED OUT, BOOKED, leaving the gate zone resets the hold. Reward: $5,000; Vance's yacht berth.
> BEN: "Dad taught me this. Every gate in this city opens on the same four chips."
> Objective: *Stand by the gate. Look like you belong. You're a guy in a work shirt in Yaletown. You belong.*

**9. Expo Line** (Joshua) *built, `expo_line`: the new `race` step runs a SkyTrain (`action._train`) along a guideway from Stadium–Chinatown to Main Street; its arrival is the timer. The on-foot chase is built: the new `foot_chase` step (the runner tires from 5.6 to 3.4 m/s, caught at 1.8 m, gone at 90 m, he drops it at `drop`). The rideable train waits*
Pierce's runner snatches the drive outside Granville station and jumps the SkyTrain. Race it along the guideway.
Where: Granville station (193, 8); Stadium–Chinatown (682, 431); Main Street–Science World (1326, 1122);
Science World (1082, 1101; White Spot POI).
Steps: chase the runner on foot to the platform; steal; tail the train (stay within 120 m) past Stadium–Chinatown;
drive_to Main Street–Science World before the doors open; kill 1 (the runner) plus 2 vests waiting; pickup drive.
Fail: WASHED OUT, BOOKED, train leaves Main Street with the runner aboard. Reward: $3,000; the SkyTrain is rideable.
> JOSHUA: "That drive has been stolen more times than Dad's bike."
> Objective: *The train has no driver. You do. Beat it to Main Street.*

**10. Rainy Day** (Joshua and Brian) *built, `rainy_day` in `action.MISSIONS` (Brian's last job, `crew: ["Joshua"]`); the new `switch` step hands control to Joshua at Waterfront, who rides shotgun to the marina while Dad drives: the new `ride` step (`action._ride`) takes the van down the GPS route in the traffic lane, past 4 vests on the kerb, stopping beside each until it's down; it rains from the first frame to the pass (`"rain": true` pins the weather); the yacht waits*
Pierce and Vance try to sail out of Coal Harbour with the deposits. Dad drives; Joshua shoots; then switch.
Where: Waterfront station (471, -318) pickup; Canada Place (552, -612; FlyOver Canada POI); Coal Harbour marina
(-457, -801); Dad's garage (-2668, 1636).
Steps (as Brian): steal the work van; drive_to Waterfront; (Joshua gets in) switch(Joshua); kill 4 vests from
the passenger seat while the van follows the seawall to the marina (AI driver); switch(Brian); kill 2 on the dock;
pickup the drive from the yacht; stars(4); lose_stars; drive_to garage.
Fail: WASHED OUT (either hero), BOOKED, yacht clears Canada Place. Reward: the drive comes home and the app ships. After tax and one year
of rent, Joshua can afford a Yaletown parking spot. Pierce and Vance are BOOKED in the closing banner.
> DAD: "Next time, back up to the cloud like a normal person."
> Closing banner: *It starts raining. Joshua's app hits number one. FastFollow's copy is still in review.*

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

## Epilogue (built)

A mission def can carry `"epilogue": [[title, line], ...]`. After MISSION PASSED each line takes the screen for 4.5 s, letterboxed, with the camera swinging round the hero. Rainy Day has five: Joshua, Ben, Brian, Mom, then THANKS FOR PLAYING. Films hold on it.

## Results line (built)

MISSION PASSED carries a second line: time on the job (the clock keeps running through a fail), retries, and STORY n / 14. Kept in `mission.stats`.

## One-liners (built)

`action.QUIPS`: each hero has three lines for taking a car (`jack`), the stars arriving (`stars`) and shaking the cops (`lost`). Shown like mission dialogue, at most one every 30 s, never over a line already on screen, taking turns. Add an event by adding a key and a `quip("key")` call.

## Build these next (cheapest first)

The live order is roadmap.md "Godot next" (cash, health and BOOKED come first now); the missions below keep this order within it.

1. **Genius Bar (1).** Needs F0 and F1 only: the same steal / drive / kill / pickup / return loop as Dad's Hard Drive,
   moved onto real POIs. Building it is the refactor every other mission needs, and it gives Joshua his first mission.
2. **Burrard Bridge, Rush Hour (3).** Adds F2, a few lines. No targets, no props; tests long drives across a real
   bridge and the cops end to end. Links Joshua's story to Dad's garage.
3. **Repo (4).** Adds F3's logic (must steal *this* car) and three targets; ship it with the stock sedan painted as
   the van, swap the model later. Gives Brian a second mission and alternates heroes 1, 2, 3, 4 in story order.

F4 (fail states) should follow right after these three, before any mission that needs a timer or a chase.
