# Vancouver Vice gap matrix

What players expect from the genre, ranked by what they touch in the first ten minutes, then by depth systems.
Updated 2026-12-09 with a Godot column (have / partial / missing) read from `godot/scripts/*.gd`.
The "Web" column is the old status for the three.js and Unreal builds.

| Rank | System | What players expect | Which games do it well | Size | Web | Godot |
|---|---|---|---|---|---|---|
| 1 | Walking, running and jumping feel | Movement should feel quick and weighted, with clean turns, sharp stops and easy steps over low things. | GTA V, Sleeping Dogs | S | have | have (walk, run, jump, planted feet) |
| 2 | Camera | The camera should sit behind the player on foot and in cars, swing on its own and never snap or fight the player. | GTA V, Watch Dogs | S | have | have (over-shoulder aim, look back, speed FOV, gamepad) |
| 3 | Driving feel | Cars should steer with weight, brake hard and slide a little without feeling like toys or bricks. | Sleeping Dogs, GTA V, Mafia DE | M | have | partial (arcade steer, wall bounce, no slide or handbrake) |
| 4 | HUD | Health, cash, wanted stars and the current job sit on screen, small and easy to read. | GTA V, Sleeping Dogs | S | missing | partial (stars, objective, banner; no health or cash) |
| 5 | Health, death and respawn | Dying shows a clear screen, costs a little money or time, and drops the player at a hospital or the mission start. | GTA V, Sleeping Dogs | S | web only | missing (STORY.md calls it WASHED OUT) |
| 6 | Arrest | Cops close in, a few seconds pinned means busted, cash and guns are lost, respawn at the station. | GTA V, GTA IV | S | not tracked | missing (STORY.md calls it BOOKED) |
| 7 | Traffic that drives and reacts | Cars drive the lanes, stop at lights, brake, swerve, honk and pile up when the player crashes into them. | GTA V, Watch Dogs, Mafia DE | M | missing | missing (6 parked sedans only) |
| 8 | Pedestrians and city life | People walk with purpose, react to guns and crashes, film, call the cops, and change with rain (umbrellas) and hour. | Sleeping Dogs, GTA V, GTA VI previews | M | missing | partial (22 peds, 2 models, panic and die) |
| 9 | Tutorial and control prompts | A short opening teaches moves, driving and the first job without a wall of text. | GTA V, Sleeping Dogs | S | missing | partial (key hint line, loading tips, no guided opening) |
| 10 | Minimap and waypoints | A minimap shows roads, nearby blips and a GPS route to the next job or a set waypoint. | Sleeping Dogs, GTA V | M | missing | partial (radar and full map; no waypoints or GPS line) |
| 11 | Wanted level and police response | Crimes seen by people raise heat, cops respond, and breaking line of sight cools it down. | GTA V, GTA VI previews (witnesses, memory), Mafia DE (traffic laws) | L | web only | partial (stars 1-5, cruisers chase; no witnesses, no search zone) |
| 12 | Police AI tiers | Heat escalates from patrol cars to cops on foot who shoot, roadblocks, a helicopter and a tactical unit. | GTA V, Watch Dogs, Cyberpunk 2077 (2.0) | L | web only | missing (cruisers never shoot, block or leave the car) |
| 13 | Gunplay with aim, ammo and reloads | Guns feel punchy, aim is clear, magazines run out and reloading takes a real beat. | GTA V, Watch Dogs, Mafia DE | L | web only | partial (pistol, tracer, flash, stance; no ammo or reload) |
| 14 | Weapons roster and pickups | Several guns found or bought, switched from a wheel, each with its own sound. | GTA V, Saints Row | M | web only | missing (pistol only) |
| 15 | Melee punch and brawls | A punch lands with feedback, knocks people down and works as a no-gun option. | Sleeping Dogs, Saints Row | S | web only | missing |
| 16 | Story missions and variety | Missions change shape: chases, tails, timers, stealth, set pieces; no checklist repeats. | Mafia DE, GTA V, Shakedown Hawaii (warning: repetition) | M | have | partial (one mission, hard-coded steps) |
| 17 | City look and facades | Buildings read as real places: windows, storefronts, roofs, awnings, street furniture. | Sleeping Dogs, Mafia DE, Cyberpunk 2077 | L | have (photo facades) | partial (procedural window, shopfront and cornice shader in building.gdshader; no night lights, awnings or furniture) |
| 18 | Day and night cycle | Time passes, lights come on at night, traffic and people change with the hour. | GTA V, Sleeping Dogs | M | missing | missing (dusk on the title only) |
| 19 | Weather | Rain wets the roads, changes driving, puts umbrellas up and changes how the city looks. | Sleeping Dogs, GTA IV, GTA V | M | missing | partial (rain sound only) |
| 20 | Radio stations | Driving brings several stations, songs and DJ or talk breaks with local jokes. | GTA V, Mafia DE (period music), Saints Row | M | missing | missing |
| 21 | Vehicle roster | A mix of cars, vans, bikes and trucks, each driving a little differently. | GTA V, Sleeping Dogs | M | missing | missing (one sedan model) |
| 22 | Vehicle damage | Crashes dent, smoke, break glass and stop engines, so a wreck looks and drives like one. | GTA IV, GTA V | M | missing | missing |
| 23 | Destructible street props | Poles, hydrants, benches and fences break or fly when hit, so driving into stuff is fun, not a wall stop. | Shakedown Hawaii, Retro City Rampage, GTA V | M | not tracked | missing |
| 24 | Money, shops and walk-in buildings | Cash comes in and goes out, with shops, a gun store and buildings the player can walk into. | GTA V, Sleeping Dogs | L | web only | missing (no cash at all) |
| 25 | Phone | Texts, contacts, job alerts, calls from Mom, a way to call a car or a friend. | GTA V, Watch Dogs, Cyberpunk 2077 | M | missing | missing |
| 26 | Side activities and free-roam jobs | Small jobs (taxi, races, repo, deliveries) show on the map and pay out. | Sleeping Dogs, GTA V, Saints Row | M | web only | missing |
| 27 | Ambient street events | Crimes, crashes and fights happen without a job, and the player can stop them or join in. | GTA V, Watch Dogs, Streets of Rogue | M | missing | missing |
| 28 | Full map and fast travel | The full map shows the whole region, sets waypoints and jumps to visited places. | GTA V, Sleeping Dogs | M | missing | partial (zoom and drag map; no waypoint or travel) |
| 29 | Saving | Save at a safehouse or anywhere and come back to the same place after quitting. | GTA V, Cyberpunk 2077 | S | missing | partial (hero and spots only; missions, stars and cash not saved) |
| 30 | Character switching | Swap between heroes in place, each with their own life going on. | GTA V | M | not tracked | have (Joshua and Dad on Tab) |
| 31 | Settings and accessibility | Key rebinding, subtitles, colourblind-safe markers, aim assist, hold-to-toggle, difficulty. | The Last of Us Part II (bar), Cyberpunk 2077, GTA V | S | not tracked | partial (mouse, invert, FOV, audio, view; no rebinding or subtitles) |
| 32 | Performance and LOD | Steady frame rate on modest machines: impostors far away, culling, presets. | GTA V, Sleeping Dogs | M | not tracked | partial (MultiMesh props, view distance, shadows toggle) |
| 33 | City sound | Layered ambience: traffic, voices, sirens far away, rain on cars, music from shops. | GTA V, Cyberpunk 2077 | S | not tracked | partial (rain bed, gulls, steps, gun, engine, siren) |
| 34 | Character customisation | Clothes, haircuts and tattoos matter and are bought at shops. | GTA V, Saints Row | M | missing | missing |
| 35 | Safehouses and property | A home base to save, stash and change clothes; buying businesses for income. | GTA V, Shakedown Hawaii (empire), Saints Row | M | missing | missing (Dad's garage is only a marker) |
| 36 | Systemic toys | Tools that bend the city: hacking lights and cameras, distractions, items with many uses. | Watch Dogs 2, Streets of Rogue | L | not tracked | missing |
| 37 | Collectibles | Hidden things worth finding (Vancouver crows, lost Canucks pucks) that teach the map. | Sleeping Dogs, GTA V | S | not tracked | missing |
| 38 | Photo mode | Pause, free camera, filters, save a shot. Free marketing for a real-city game. | Cyberpunk 2077, GTA V (Snapmatic) | S | not tracked | missing |
| 39 | Heists and multi-stage jobs | Planned jobs with a setup, a sequence, a getaway and a clear fail state. | GTA V, Payday | L | web only | missing |
| 40 | Sea, boats and water | Water has boats, swimming and a feel that matches the land. | GTA V | M | web only | missing (water is a flat plane) |
| 41 | Online play | Friends join, race and cause trouble together. | GTA Online | L | web only | missing |

## What the research says (2026-12-09)
- A city feels alive through reactions, not size. Sleeping Dogs' small Hong Kong is still praised for density and peds who open umbrellas in rain or react to weapons. Vancouver rain makes that cheap and on brand.
- GTA VI previews push witnesses and memory: bystanders watch, flee or call the police, and police act on what they were told. Stars should come from being seen, not from the act alone.
- Mafia DE shows a cheap win: police who care about speeding and red lights, and period radio that sets the mood. Reviewers knocked its empty city and traffic that never jams.
- Shakedown Hawaii and Retro City Rampage are praised for breakable everything and choice in how to do a job, and knocked for repetitive checklist missions. Each mission here should add a new step type.
- Watch Dogs 2 and Streets of Rogue get praise for systems that combine in ways the designer did not script.

## Sources
- [NME: Sleeping Dogs is still the gold standard for virtual cities](https://www.nme.com/features/gaming-features/sleeping-dogs-is-still-the-gold-standard-for-virtual-cities-3033681)
- [Screen Rant: Sleeping Dogs improved the GTA formula](https://screenrant.com/sleeping-dogs-improved-gta-clone-gameplay-story-better/)
- [Insider Gaming: GTA 6 reactive NPCs, criminal profiles and police](https://insider-gaming.com/gta-6-reactive-npcs-criminal-profiles-police/)
- [Sportskeeda: GTA 6 wanted system](https://www.sportskeeda.com/gta/5-reasons-gta-6-wanted-system-very-advanced)
- [PC Gamer: Mafia Definitive Edition review](https://pcgamer.com/mafia-definitive-edition-review)
- [GameSpot: Mafia Definitive Edition review](https://gamespot.com/reviews/mafia-definitive-edition-review-an-offer-you-could-probably-refuse/1900-6417570/)
- [Destructoid: Shakedown Hawaii review](https://www.destructoid.com/reviews/review-shakedown-hawaii/)
- [Nintendo Life: Shakedown Hawaii review](https://www.nintendolife.com/reviews/switch-eshop/shakedown_hawaii)
- [Game Informer: Shakedown Hawaii review](https://www.gameinformer.com/review/shakedown-hawaii/a-delightfully-hostile-takeover)
