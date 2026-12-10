# Research: what makes GTA VI's world feel alive, and what we're missing (2026-12-09)

GTA VI is the quality bar here, not a template. Everything we build stays our own: our characters, our story, our art, the real Lower Mainland.

This doc is about one question: why does Leonida feel lived in, and what is the cheapest way to get some of that feeling into Vancouver Vice on the 8 GB iMac (Radeon Pro 570, Godot 4.7 Mobile renderer)? It doesn't repeat the system and visual gap tables in `research-gameplay.md`, `research-visuals.md` and `research-aaa.md`. Where an item is already queued, it says so and adds only what GTA VI teaches us about it.

## What GTA VI actually does

From Rockstar's trailers, launch reviews (the game came out 19 November 2026) and Digital Foundry:

- **Lots of people, all doing something.** Kotaku counted over 100 people at one tram station, "all unique and all moving". Rockstar says the crowds are built to the same standard as Jason and Lucia, with close to 1,000 sets of ambient animation and new hair and cloth tech (Creative Bloq). Reviewers mention a mix of ages, builds and personalities (GFinity) and say they spent time just people-watching and listening in on conversations.
- **People react.** Pedestrians pull out their phones and film you (GamingBolt). Ambient chatter responds to what just happened (Dotesports). People get angry when you run through their backyard (Kotaku).
- **The world runs without you.** Buses and trains keep schedules and carry passengers. People watch TV, chat and drive around. A barbershop at 3 a.m. has only its staff. Your friends text and have their own lives (Kotaku).
- **Things happen on their own.** Kotaku's examples: an escaped polar bear from a zoo truck that later turns up in the news and on social media, a viral stunt clip, a crypto scam with news coverage and angry customers, a store robbery with a body left behind.
- **Media that follows you.** A phone with an Instagram-style app, a car scanner, texts and calls. Characters post about things that happened in the world. Radio news recaps what the player did. Ads run in the world and on social media. A true crime podcast and animated TV satire (Kotaku). The first trailer was cut like a social feed of viral clips.
- **Nature and weather.** Wind moves every tree and plant. Storms roll in with lightning, and a strike can start a small fire. The swamp is full of animals, big and small. Water pools on concrete, hair gets wet, sweat shows on backs (Kotaku).
- **Distance.** Planes at several heights. Vice City visible from a coastal town, and its lights look like "thousands of twinkling lights" from a hilltop at night (Kotaku).
- **Rendering.** Ray-traced global illumination for all lighting, excellent hair and glass, very high environment detail and long draw distances (Digital Foundry on Trailer 2). It runs at about 1440p and 30 fps on PS5 and PS5 Pro, held back by the CPU, which is mostly simulation (Digital Foundry tech review).
- **Where it falls short.** Frame drops on packed Vice City streets and in big police fights. 24-hour stores feel "video gamey" next to everything else (Kotaku).

The lesson for us: most of what makes Leonida feel alive is simulation and writing, not rendering. People doing believable things, reacting to you, and the world talking about you. That part is within reach on our hardware. The ray-traced light is not, and we shouldn't chase it.

## Where we stand (2.16.0)

Up to 32 walkers from 2 base bodies, recoloured, with umbrellas (22% of walkers, rain or not), bags and coffees. They walk a sidewalk, bump, stagger, and everyone nearby panics and runs at gunfire. 14 traffic cars on rails. Fixed daytime, a rain sound with no rain to see, trees that sway by a fixed amount. 12 music-only radio stations. Gulls, planes, floatplanes and a helicopter. Two walk-in landmarks. No phone, no animals on the ground, no transit vehicles, no world events.

## (a) The gaps, ranked by player impact per effort

Effort: **S** is a few days, **M** is one to three weeks, **L** is a month or more, for one developer working with Claude.

### 1. People who react to what they see (S)
- **GTA VI:** People film you on their phones, run, comment on what just happened, and get angry when you cross their yard.
- **Us:** Everyone within range panics and runs at gunfire. Bumped walkers stagger and look at you.
- **Build:** Give the walker loop in `action.gd` a few reaction states picked by distance and a dice roll when something happens (gunshot, crash, explosion, a car on the sidewalk): `flee`, `cower` (crouch, hands on head), `film` (face the event, raise a small phone mesh with a lit screen on the hand bone), `call` (phone to ear, 4 s, then it reports you), `watch` (stop and turn). Roughly 40% flee, 25% film, 15% call, 20% watch. Add a one-line text bubble from a short list ("Did he just...", "I'm calling it in"). The `call` state is the hook for roadmap item 3 (witnesses): stars only land when a call finishes or a cop sees you. Cheap because the walkers, panic and bump code already exist; this is mostly a state switch and two poses.

### 2. Day and night (M)
- **GTA VI:** A full day. City lights to the horizon at night, empty shops at 3 a.m., schedules.
- **Us:** Fixed noon (dusk on the title screen only).
- **Build:** Already roadmap item 6. What GTA VI adds: night has to change *who is out*, not just the sky. Drive one global `hour` value into the sun, sky and fog colours, a `night` uniform that lights windows in `building.gdshader` (it already chooses lit windows), lamp heads and shop signs. Then use the same hour to scale walker and traffic counts per area: Granville Street busy at 1 a.m., the business core empty, the seawall busy on a sunny afternoon. Only the player's car gets real SpotLight headlights; every other light is emissive, to stay under the Mobile renderer's 8 lights per mesh.

### 3. Rain you can see, and wet streets (M)
- **GTA VI:** Storms roll in, water pools and foams on concrete, hair and clothes get wet.
- **Us:** A rain sound under a sunny sky, and umbrellas that ignore the weather.
- **Build:** Already roadmap item 6, and the most Vancouver thing on this list. One `wet` value (0 to 1) that the weather lerps over a minute or two. It darkens the road and sidewalk, lowers their roughness so the sky shows in them, and turns on puddles from world-space noise. One GPUParticles3D box of rain streaks that follows the camera (2,000 to 4,000 streaks is fine on the 570). Drops on screen in the car camera as a small overlay shader. Umbrellas open when `wet` rises, walkers without one speed up or wait under awnings and bus shelters, and heroes' clothes darken a little. The Mobile renderer has no screen-space reflections, so fake the classic wet-street look with the trick in detail 6 below.

### 4. People doing things, and more kinds of people (M)
- **GTA VI:** 100+ unique people at a station, about 1,000 ambient animation sets, all ages and builds.
- **Us:** 2 bodies, recoloured. Everyone walks.
- **Build:** Already roadmap item 5. GTA VI's lesson is that variety per person matters as much as count. Three cheap multipliers on top of new bodies (Quaternius CC0, Rocketbox MIT): random height and build (scale the skeleton 0.92 to 1.08 tall, 0.9 to 1.15 wide), random hair or hat meshes on a head BoneAttachment3D, and three clothing colour masks instead of one. Then scenario spots built once from map data: benches and bus stops (sit, wait, check phone), park lawns (lie down, picnic in pairs), shop doors (smoke, lean), plazas (two people facing each other, talking with hand gestures). Animate only walkers within 40 m; past that, a MultiMesh crowd with baked animation, as `research-visuals.md` describes.

### 5. Things that happen on their own (M)
- **GTA VI:** Escaped animals, scams with angry crowds, robberies, viral stunts, all without the player.
- **Us:** Nothing happens unless you start it.
- **Build:** A small "street director" in `action.gd`: every 2 to 4 minutes, pick one scene from a table and stage it 80 to 250 m ahead of the player, out of view. Each scene reuses walkers and traffic with one or two new states. Starting list: a fender bender with two drivers arguing in the road; a cop car pulling someone over; a busker with a ring of watchers; a purse snatch where the thief runs past you; a delivery cyclist and a driver yelling at each other in a bike lane; an e-scooter rider wiping out; a small rent protest outside City Hall; a coyote loose in Stanley Park with people filming it. Each scene posts to the phone feed (gap 9) and the radio news (gap 6) afterwards, so the city remembers it.

### 6. Radio that talks about you (S)
- **GTA VI:** Radio news recaps what the player did, ads on air and in the world, podcasts.
- **Us:** 12 stations, all music.
- **Build:** A talk layer on top of the existing stations. Generate the voice at build time with macOS `say` into the assets (no local AI models on this Mac), band-pass it to sound like radio, and lay it over a short jingle. Three kinds of clip: 20 to 30 satirical ads (presale condos, a crypto app, a coding bootcamp, a wellness drink), traffic reports that name real roads ("the Massey Tunnel is a parking lot again"), and news stories built from fragments so they can mention you: "Police are looking for" + "a stolen taxi" + "after a crash" + "in Gastown". Keep a log of the player's last few big events (car blown up, cop killed, mission passed) with the area name, and pick a news fragment from it at the top of the hour. Never punch down: tech bros, developers and the rent only.

### 7. Animals (S)
- **GTA VI:** A swamp full of creatures, alligators, an escaped bear that becomes news.
- **Us:** Gulls in the air, nothing on the ground.
- **Build:** Vancouver has its own cast. Crows, pigeons and Canada geese on lawns and sidewalks as a MultiMesh flock with three states (peck, hop, burst into the air when you come within 6 m or a car passes fast). Herons standing at the water's edge. Seal heads bobbing in False Creek and the harbour. Raccoons and coyotes at night once day and night exists. Low-poly shapes built in code or from Quaternius animal packs (CC0). Flocks cost almost nothing and they react to you, which is the whole point.

### 8. Transit you can see (M)
- **GTA VI:** Buses and trains on schedules, with passengers.
- **Us:** Cars only. The `rail` and `stations` data are already in the map files.
- **Build:** A SkyTrain-style train (our own design and name) as two or three boxes with lit windows, running on the `rail` lines at a fixed speed, stopping at `stations` for 20 s, raised on pillars where the real line is elevated. Then buses on two or three fixed routes along the traffic graph, stopping at bus stop POIs, with walkers waiting at the stop and getting on. A train crossing overhead every few minutes makes a street feel like a city more than almost anything else.

### 9. A phone with a social feed (M)
- **GTA VI:** An Instagram-style app where people post about what happened, texts from friends, a car scanner.
- **Us:** No phone.
- **Build:** Roadmap puts the phone at 5.0 for missions. Pull a small slice forward: a feed only. Posts are short text from parody handles, triggered by the event log (yours and the street director's), with a picture grabbed from the viewport at that moment. "guy just drove a taxi into the seawall lol #kits", "my landlord raised it again, 4th time this year". A toast in the corner when a post is about you. The full phone (contacts, texts, missions, camera) comes later.

### 10. Ads and signs that belong to one world (S)
- **GTA VI:** Ads in the street and on social, all from the same fake brands.
- **Us:** 36 floating shop name labels, procedural facades, no billboards.
- **Build:** Make 8 to 12 parody brands once, as a small table (name, colours, slogan). Draw their posters into one texture atlas at start-up with `Image` drawing, and use them on rooftop billboards along arterials and the highway, on bus shelters, on construction hoardings, in radio ads and in the feed. The same joke turning up in three places is what makes a fake world feel real. This also covers the "parody brand names" item in `roadmap.md`.

### 11. Shops you can see into, and one you can walk into (M)
- **GTA VI:** 600+ stores, gyms, bars, a barbershop with staff at 3 a.m.
- **Us:** Shopfronts drawn by the facade shader, two walk-in landmarks.
- **Build:** First the cheap half: in `building.gdshader`, give ground floor shopfronts a fake room behind the glass (shelves as stripes, a warm light, a dark silhouette that slides past now and then) and let them go dark after closing time. Then one convenience store interior built in code: shelves as MultiMesh boxes in random product colours, a lit fridge wall, a clerk walker behind the counter, a door bell. Reuse it for every corner store POI by moving the player into one shared room off the map, the same trick GTA uses. It is also the stage for the store robberies already in the roadmap.

### 12. Wind that ties everything together (S)
- **GTA VI:** Wind moves every tree and plant, and storms push it harder.
- **Us:** Trees sway by a fixed small amount (`foliage.gdshader`), grass has its own motion.
- **Build:** One global `wind` value set by the weather. Feed it to the foliage and grass shaders, tilt umbrellas, flap flags and awnings, and blow a few leaves and paper cups along the gutter in a GPUParticles3D near the camera. A gust before a rainstorm tells the player the weather is changing before the rain starts.

### 13. Surfaces that remember (S)
- **GTA VI:** Wet hair, sweat, foam on concrete, mud.
- **Us:** Car damage is strong. Nothing else gets dirty or wet.
- **Build:** A `dirt` value per car that rises with distance driven on grass and gravel and washes off in rain, shown as darker grime low on the body in the car shader. A `wet` darkening on hero and walker clothes when it rains. Tyre tracks on grass as a few fading quads. Small, but players notice when the world keeps a mark of what they did.

### 14. The city at a distance (L)
- **GTA VI:** The skyline visible from far away, thousands of lights at night.
- **Us:** Each town loads alone; downtown landmarks only build downtown.
- **Build:** Already roadmap item 11 (a regional skyline mesh). What GTA VI adds: at night the far city should be points of light, not dark boxes. Give the skyline mesh the same lit-window shader at low detail, plus a MultiMesh of tiny glowing dots along far arterials. From the North Shore or Burnaby Mountain at night, that view alone sells the city.

### 15. Light quality (L, and only partly closable)
- **GTA VI:** Ray-traced global illumination everywhere.
- **Us:** Sun, sky light, faked corner shading in the facade shader. The Mobile renderer has no SSAO, SSR or GI.
- **Build:** Don't chase it. Fake the two things the eye misses most: dark contact shading where buildings, cars and people meet the ground (a soft dark blob under each car and walker, and a baked darkening band around building footprints), and cloud shadows sliding across the city. The Unreal build is the place for real GI.

## (b) Ten small details that cost little and add life

1. **The Steam Clock whistles on the quarter hour** in Gastown, with a puff of steam, and walkers nearby stop to film it. Once there is a clock, the Nine O'Clock Gun goes off in Stanley Park at 9 p.m.
2. **The crow commute.** At dusk, a river of a few hundred crows streams east across the sky toward Burnaby, like the real nightly flight to the Still Creek roost. One MultiMesh of dark specks on a curve.
3. **Presale hoardings on empty lots.** Wrap the `lots` polygons in plywood hoarding with "Luxury living from $1.2M" posters, and put a tower crane on one in five. Rent satire built straight from map data.
4. **Dog walkers.** One walker in ten has a dog on a leash, a small four-legged mesh 1.5 m behind them that stops when they stop and barks at you if you run past.
5. **Rain changes behaviour.** When the rain starts, umbrellas pop open, people without one jog or wait under awnings and bus shelters, and car wipers start (a quad sweeping across the windscreen in the car camera).
6. **Fake wet-road light streaks.** Under every car's headlights and taillights, and under neon signs, lay a thin additive quad on the road stretched toward the camera, faded by the `wet` value. It is the classic wet city look without any reflection tech.
7. **People talk back.** Bumping someone gets a line ("Watch it!"), blocking traffic gets a horn and a shouted line from the driver, and two walkers who pass each other sometimes stop for a quick chat with hand gestures. Text bubbles first, short voice lines later.
8. **Sirens that aren't about you.** Every few minutes an ambulance or fire truck races past with lights on, heading to a scene from the street director. Now a siren doesn't always mean you're in trouble.
9. **The phone buzzes.** Short texts from the crew when nothing is going on (Dad: "Did you take the van?"), and a feed toast when someone posts about your last crash.
10. **Cyclists and delivery bikes in the bike lanes,** with a bell when they pass you and a rude word when you drive in their lane.

## (c) Do these three first

1. **People who react (gap 1, S).** The biggest jump in "this city notices me" for the least work, and it is the base for witnesses and police sight in 3.0.
2. **Day and night (gap 2, M).** The biggest visual change, and it unlocks lit windows, night crowds, night animals, the skyline lights and the Nine O'Clock Gun.
3. **Rain you can see (gap 3, M).** The sound, the umbrellas and the Vancouver reputation are already there; the sky just doesn't match. Do it together with wind (gap 12) and the fake light streaks (detail 6).

If a day is left over, the crows, geese and pigeons from gap 7 are the cheapest life per hour on the list.

## Sources
- Kotaku review: https://kotaku.com/grand-theft-auto-6-the-kotaku-review-2000757842
- Creative Bloq, NPCs built to the leads' standard: https://creativebloq.com/news/gta-6s-npcs-are-built-to-the-same-visual-standard-as-jason-and-lucia
- GamingBolt, NPCs filming the player: https://gamingbolt.com/?p=647345
- Dotesports, ambient dialogue: https://dotesports.com/?p=1638640
- Wccftech review: https://wccftech.com/review/grand-theft-auto-vi-review/
- GFinity review: https://www.gfinityesports.com/article/gta-6-review-worth-every-second-of-the-13-year-wait
- Digital Foundry on Trailer 2 (summary): https://libertycity.net/news/gta-6/8997-digital-foundry-analyzes-gta-6s-second.html
- Digital Foundry Trailer 2 reaction: https://rockstarintel.com/digital-foundry-reacts-to-gta-6-trailer-astonishing-detail-but-60fps-mode-unlikely
- Digital Foundry launch tech review (summary): https://pushsquare.com/news/2026/11/gta-6-base-ps5-performance-suffers-minor-and-sustained-frame-rate-drops-but-its-unwavering-on-ps5-pro
- Digital Foundry Trailer 1 breakdown (summary): https://purexbox.com/news/2023/12/digital-foundry-breaks-down-grand-theft-auto-6-trailer-1
