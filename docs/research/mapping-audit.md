# Mapping audit: how well the game maps the Lower Mainland (2026-12-09)

Read-only audit of `site/data/*.json` (and `godot/data/areas.json` for the handoff boxes), taken while a footprint restore was running, so building counts may shift a little once it lands. Reference coordinates came from Overpass (OSM) on 2026-12-09. Projection used for every check is the game's own `main.from_latlon()`: `x = (lon - lon0) * cos(lat0) * 111320 * scale`, `z = -(lat - lat0) * 110540 * scale`, with each file's own origin and scale. Scripts are in the session scratchpad (`audit.py`, `a2.py` to `a4.py`), not in the repo.

## Top 5 fixes

1. **Overture footprints and heights for every town, not just two.** Only Brookswood and Ambleside have `"footprints":"overture"`. Every other town has 43 to 99 percent of its buildings on the 9 m fallback, and most suburbs are thin on houses.
2. **Fill the biggest coverage holes**: Richmond Centre, Burnaby (Brentwood and Lougheed), Coquitlam Centre, South Surrey (Morgan Crossing and Grandview), Tsawwassen, Lynn Valley and Deep Cove. The last four have no corridor road within 1.5 km, so the player sees nothing at all there.
3. **Keep OSM multipolygon buildings.** `tools/osm.py` only turns relations into water, so big relation-mapped buildings are dropped. Metropolis at Metrotown, the region's biggest mall, has no footprint in the Metrotown map.
4. **Terrain.** Every map is flat. The North Shore slopes, Burnaby Mountain, Queen Elizabeth Park and the Fraser valley walls are missing. This is the largest visual gap (see docs/research/mapping.md, rank 1).
5. **Schools, named parks and Fernridge in Brookswood (and every town).** School grounds are not exported at all, park rings carry no names, and the Brookswood box stops at 32 Ave, so Fernridge is cut off.

## 1. Coverage

### Places and which map holds them

"Corridor gap" is the distance in real metres from the place to the nearest corridor road. Over about 500 m means the player cannot see the place at all, only empty ground.

| Place | Municipality | Town map | Corridor gap |
|---|---|---|---|
| Downtown, West End, Mount Pleasant | Vancouver | downtown | 10 m |
| Kitsilano | Vancouver | kits (inside downtown) | 562 m |
| Commercial Drive | Vancouver | downtown (east edge) | 295 m |
| Kerrisdale, Marpole | Vancouver | none | 16 to 59 m |
| UBC | UBC / Electoral Area A | none | 258 m |
| Metrotown | Burnaby | metrotown | 343 m |
| Brentwood | Burnaby | none | 5 m |
| Lougheed | Burnaby | none | 41 m |
| New Westminster | New Westminster | newwest | 346 m |
| Coquitlam Centre | Coquitlam | none | 104 m |
| Port Coquitlam | Port Coquitlam | none | 642 m |
| Port Moody | Port Moody | portmoody | 258 m |
| Pitt Meadows | Pitt Meadows | none | 973 m |
| Haney town centre | Maple Ridge | mapleridge | 225 m |
| Richmond Centre | Richmond | none | 28 m |
| YVR | Richmond (Sea Island) | none | 59 m |
| Steveston | Richmond | steveston | 103 m |
| North Delta | Delta | none | 192 m |
| Ladner | Delta | ladner | 67 m |
| Tsawwassen town | Delta | none | 1740 m |
| Tsawwassen ferry | Delta | none | 131 m |
| Lower Lonsdale | City of North Vancouver | lonsdale | 250 m |
| Lynn Valley | District of North Vancouver | none | 1633 m |
| Deep Cove | District of North Vancouver | none | 1510 m |
| Ambleside, Park Royal, Dundarave | West Vancouver | ambleside | 58 to 140 m |
| Horseshoe Bay | West Vancouver | horseshoebay | 128 m |
| Surrey City Centre | Surrey | surrey | 255 m |
| Guildford | Surrey | none | 158 m |
| Fleetwood | Surrey | none | 736 m |
| Newton | Surrey | none | 110 m |
| Cloverdale | Surrey | cloverdale | 203 m |
| Morgan Crossing, South Surrey | Surrey | none | 2238 m |
| Grandview Heights | Surrey | none | 389 m |
| White Rock | White Rock | whiterock | 26 m |
| Downtown Langley | Langley City | langley | 607 m |
| Willoughby | Langley Township | none | 123 m |
| Murrayville | Langley Township | none | 462 m |
| Brookswood | Langley Township | brookswood | 47 m |
| Fernridge | Langley Township | brookswood only north of 32 Ave | 332 m |
| Walnut Grove | Langley Township | walnutgrove | 752 m |
| Fort Langley | Langley Township | fortlangley | 2186 m |
| Aldergrove | Langley Township | none | 116 m |
| Abbotsford, Mission, Chilliwack, Harrison | Fraser Valley | each has a map | 34 to 1055 m |
| Blaine | Whatcom County, WA | blaine | 83 m |
| Squamish, Whistler | Squamish-Lillooet | each has a map | 119 to 764 m |

Langley City vs Township: the `langley` map is Langley City (Fraser Hwy and 204 St, Willowbrook). Langley Township is split across brookswood, walnutgrove and fortlangley, with Willoughby, Murrayville and Aldergrove corridor-only.

### How the corridor reaches each town

Count of corridor road points inside each town's handoff box (road bounds, 150 m inset). One road only means one way in.

| Town | Corridor roads that enter the box | Note |
|---|---|---|
| fortlangley | Lougheed Highway only | Hwy 7 is on the north bank. No Glover Road or 232 St link from Hwy 1, so the village is only reached from across the river. |
| walnutgrove | Trans-Canada Highway only (26 points) | Box is clipped by Hwy 1; no 208 St or 88 Ave link. |
| chilliwack | Trans-Canada Highway only | No Young Road or Yale Road into downtown. |
| brookswood | 200 Street only | Fine, but no 208 St or 16 Ave route. |
| portmoody | St Johns Street only | Barnet Hwy and Ioco Road missing. |
| All others | Several real roads | OK |

### Gaps between neighbouring town boxes (corridor-only ground)

| Pair | Gap | What the player crosses |
|---|---|---|
| brookswood and langley | overlap | none |
| downtown, kits, lonsdale, ambleside | overlap | none (boxes overlap across the inlet) |
| whiterock and blaine | 1.45 km | 8 Ave and the Peace Arch approach |
| brookswood and cloverdale | 1.6 km | 196 St to 184 St farmland |
| fortlangley and walnutgrove | 1.8 km | Glover Road, Hwy 1 interchange |
| surrey and newwest | 2.1 km | Pattullo Bridge, Whalley |
| fortlangley and mapleridge | 2.2 km | Fraser River, Golden Ears Bridge area |
| langley and cloverdale | 2.4 km | Fraser Hwy through Langley Township |
| downtown and metrotown | 2.5 km | East Van, Joyce, Kingsway |
| lonsdale and ambleside | 2.9 km | Capilano, Marine Drive |
| walnutgrove and mapleridge | 3.5 km | Golden Ears Bridge |
| metrotown and newwest | 4.0 km | Edmonds, Highgate |
| langley and walnutgrove | 4.4 km | Willoughby (Hwy 1 to 200 St) |
| steveston and ladner | 5.2 km | George Massey Tunnel |
| walnutgrove and cloverdale | 5.5 km | Hwy 15, Clayton |
| newwest and portmoody | 5.7 km | Coquitlam, Lougheed |
| ambleside and horseshoebay | 5.8 km | Upper Levels, Caulfeild |

## 2. Placement

Real lat/lon from OSM, projected with each file's own origin. "Match" is the distance to the nearest road, POI or building with the same name.

| Town | Landmark | Real lat, lon | Local x, z | Match | Result |
|---|---|---|---|---|---|
| brookswood | 200 St and 40 Ave | 49.07471, -122.66957 | -56, 109 | 0.3 m (40 Avenue, 200 Street) | OK |
| brookswood | Brookswood Mall | 49.07502, -122.66820 | 44, 75 | 4.4 m (building) | OK |
| langley | Fraser Hwy and 204 St | 49.10467, -122.65630 | 299, -30 | 0.2 m | OK |
| metrotown | Metrotown station | 49.22583, -123.00389 | -65, 19 | 0.5 m | OK |
| metrotown | Metropolis at Metrotown | 49.22643, -122.99925 | 273, -48 | no building at the point; nearest name 183 m (Cineplex) | **Footprint missing** (relation building dropped) |
| newwest | Columbia St and 8th St | 49.20124, -122.91150 | 36, -27 | 0.3 m | OK |
| newwest | New Westminster station | 49.20137, -122.91274 | -54, -41 | 0.1 m | OK |
| whiterock | White Rock Pier | 49.01885, -122.80570 | -270, 127 | 0.7 m | OK |
| lonsdale | Lonsdale Quay SeaBus terminal | 49.30954, -123.08392 | -284, 493 | road 0.2 m; nearest name "Lonsdale Quay Market" 157 m | Ground is right; the terminal is not a POI (`ferry_terminal` is not in the osm.py amenity list) |
| surrey | Surrey Central station | 49.18951, -122.84788 | 81, -56 | 0.6 m | OK |
| portmoody | Moody Centre station | 49.27795, -122.84549 | -36, 116 | 0.3 m | OK |
| fortlangley | Glover Rd and Mavis Ave | 49.17027, -122.57790 | 80, -251 | 0.3 m | OK |
| ladner | Delta St and 48 Ave | 49.09015, -123.08502 | -220, -127 | 0.2 m | OK |
| mapleridge | 224 St and Lougheed Hwy | 49.21692, -122.60153 | -39, 230 | 0.1 m | OK |
| downtown | Harbour Centre | 49.28468, -123.11190 | 494, -153 | 11.4 m (building centroid) | OK |

Projection is consistent everywhere: no landmark is misplaced by more than 20 m. Two latent issues:

| Issue | Size | Where |
|---|---|---|
| `props.gd` `at()` uses 111200 m per degree of latitude; the maps use 110540 | 0.6 percent of north-south distance: Canada Place 3.6 m, Science World 6.5 m, Commercial-Broadway 13.7 m, Lions Gate north end 24 m | godot/scripts/props.gd line 19 |
| Brookswood origin is labelled "200 St and 40 Ave" in osm.py, but sits 124 m north-east of it, at the post office in Brookswood Mall | Not a data error. Brian's spot is `Vector2.ZERO`, so he starts at the mall, not the crossing | tools/osm.py line 16 comment |

## 3. Building realism

Fallback means `h == 9` exactly (osm.py line 187 and overture.py line 55 both default to 9). No file has missing heights.

| Town | Buildings | Fallback 9 m | Median h | Overture | Plausible? |
|---|---|---|---|---|---|
| downtown | 16359 | 60% | 9 | no | No: West End and Mount Pleasant towers flattened to 9 m |
| kits | 3864 | 78% | 9 | no | No: houses too tall, too few |
| langley | 1231 | 81% | 9 | no | No: very thin for Langley City |
| brookswood | 6714 | 15% | 4.6 | yes | Yes, slightly low (2 storey houses are about 7 m) |
| fortlangley | 1693 | 95% | 9 | no | No |
| walnutgrove | 2472 | 89% | 9 | no | No: suburb should be about 6 m |
| surrey | 1950 | 90% | 9 | no | No |
| cloverdale | 1698 | 97% | 9 | no | No |
| whiterock | 1976 | 96% | 9 | no | No: hillside houses and Marine Dr towers both 9 m |
| metrotown | 2154 | 67% | 9 | no | No: Metropolis missing, many towers at 9 m |
| newwest | 1023 | 43% | 9 | no | Partly: towers tagged, houses thin |
| steveston | 2312 | 99% | 9 | no | No |
| lonsdale | 1940 | 68% | 9 | no | No |
| ambleside | 2028 | 17% | 5.2 | yes | Yes |
| portmoody | 871 | 82% | 9 | no | No: very thin |
| ladner | 2861 | 92% | 9 | no | No |
| mapleridge | 1854 | 95% | 9 | no | No |
| abbotsford | 1396 | 72% | 9 | no | No |
| mission | 1600 | 97% | 9 | no | No |
| chilliwack | 1648 | 98% | 9 | no | No |
| harrison | 239 | 81% | 9 | no | No: very thin |
| blaine | 895 | 96% | 9 | no | No |
| horseshoebay | 368 | 96% | 9 | no | No |
| squamish | 676 | 71% | 9 | no | No |
| whistler | 831 | 96% | 9 | no | No: village lodges are 3 to 5 storeys |
| corridor | 25000 (cap) | 1% | 6.0 | Overture rows | Yes |

## 4. Terrain and water

Water was measured by sampling a 12 by 12 grid of points inside a small box over each feature and counting how many fall inside the map's water rings.

| Feature | Map | Water share in test box | Shape |
|---|---|---|---|
| North Shore slopes | all | none | **Missing.** No terrain anywhere; no height or elevation layer in any JSON or in godot/scripts. |
| False Creek | downtown | 37% | Right (the creek is about a third of a box that includes both shores) |
| False Creek | corridor | 36% | Right |
| English Bay | downtown | 50% | Right |
| Burrard Inlet | downtown 66%, corridor 95%, lonsdale 62%, ambleside 72% | | Right |
| Port Moody Arm | portmoody | 78% | Right |
| Fraser at New West | newwest | 66% | Right |
| Fraser at Port Mann | corridor | 21% | Right (narrow river in a wide box) |
| Fraser at Annacis | corridor | 89% | Right |
| Fraser at Fort Langley | fortlangley | 50% | Right |
| Fraser at Mission | mission 34%, corridor 48% | | Right |
| Steveston Channel | steveston | 100% | Right |
| Ladner channels | ladner | 11% | Thin, but Ladner Harbour is narrow; check visually |
| Boundary Bay | corridor | 40% | Present (box includes the Beach Grove shore) |
| Semiahmoo Bay | whiterock 100%, corridor 97% | | Right |
| Pitt River mouth | corridor | 25% | Right |

Water comes from OSM coastline plus `natural=water` ways and relations, and it holds up well. Terrain is the real gap.

## 5. Brookswood

| Item | Real (OSM) | In brookswood.json | Result |
|---|---|---|---|
| Street grid | 196 to 208 St, 32 to 48 Ave | 194 St to 210 St and 31A to 49A Ave, all named, 1743 roads | Complete |
| 200 St and 40 Ave | 49.07471, -122.66957 | road crossing at (-56, 109) | Within 0.3 m |
| Brookswood Mall | NE corner of 200 St and 40 Ave, 49.07502, -122.66820 | building named "Brookswood Mall" | Within 4.4 m |
| Belmont Centre | 40 Ave east of 200 St, 49.07517, -122.66649 | building named "Belmont Centre" | Present |
| Buy-Low Foods plaza | NW corner, 49.07708, -122.67052 | POI "Buy-Low Foods" | Present; the plaza itself has no name in OSM |
| Library, post office, RCMP | around the mall | Library POI only | Post office and RCMP missing (not in the POI amenity list) |
| Brookswood Park | 49.07504, -122.67078 | inside a park ring | Present, unnamed |
| Hi-Knoll, Bell, Linda Carlson Parks | | inside park rings | Present, unnamed |
| Noel Booth Community Park | 49.0632, -122.6639 | not at its centre point | Check: may be an L-shaped ring |
| East Brookswood Park | 49.0765, -122.6350 | outside the OSM bbox (east edge -122.640) | Missing |
| Fernridge (neighbourhood, south of 32 Ave) | 49.0475, -122.6660 | outside the OSM bbox (south edge 49.058) | **Missing**. There is no OSM park called "Fernridge Park"; "Fernridge Park" in OSM is the residential neighbourhood. Fernridge Community Hall (49.0455) is also outside. |
| Brookswood Secondary | 49.07017, -122.64462 | no school ground, no name | Missing |
| Noel Booth, Belmont, Uplands Elementary, HD Stafford Middle | | no school grounds or names | Missing |
| Alice Brown Elementary, Simonds U-Connect, St. Catherine's | | named buildings | Present (as buildings only) |
| George Preston Rec Centre, Langley Curling Centre | 42 Ave | named building | Present |
| POIs | | 23 | Thin: no schools, churches, police, post office, gas stations |

## Ranked fix plan

Do not run any of these until the footprint restore on `site/data` is finished.

### 1. Overture for every town (high impact, about 1 hour of runs)
```sh
for a in downtown langley fortlangley walnutgrove surrey cloverdale whiterock metrotown newwest steveston lonsdale portmoody ladner mapleridge abbotsford mission chilliwack harrison blaine horseshoebay squamish whistler; do
  uvx --with duckdb python tools/overture.py --area $a || break
done
python3 tools/godot_data.py
```
Then change the fallback so it is not one flat 9 m everywhere. In `tools/overture.py` line 55 replace `or 9` with a class and size default:
```python
area = abs(sum(x0 * z1 - x1 * z0 for (x0, z0), (x1, z1) in zip(p, p[1:] + p[:1]))) / 2
h = height or (floors and floors * 3.1) or (twin and twin["h"]) or \
    {"house": 6.5, "detached": 6.5, "residential": 7, "garage": 3, "shed": 2.5, "apartments": 12, "commercial": 7, "retail": 6, "industrial": 8}.get(cls) or \
    (3 if area < 40 else 6.5 if area < 300 else 9)
```
Apply the same idea in `tools/osm.py` line 187 for the `building` tag (`house`, `detached`, `garage` and so on). Downtown towers will mostly get real heights from Overture's `height`.

### 2. New town maps for the holes (high impact, about 1 day)
Add to `AREAS` in `tools/osm.py` and to `NAMES` in `tools/godot_data.py`, run `osm.py` then `overture.py` for each:
```python
"richmond":   ((49.1700, -123.1370), (49.1620, -123.1510, 49.1780, -123.1230)),  # No. 3 Road at Lansdowne, Richmond Centre
"brentwood":  ((49.2665, -123.0010), (49.2585, -123.0150, 49.2745, -122.9870)),  # Lougheed Hwy at Willingdon, Brentwood, Burnaby
"coquitlam":  ((49.2780, -122.8000), (49.2700, -122.8140, 49.2860, -122.7860)),  # Coquitlam Centre and Lafarge Lake
"southsurrey":((49.0400, -122.7000), (49.0300, -122.7180, 49.0500, -122.6820)),  # Morgan Crossing and Grandview Heights
"tsawwassen": ((49.0160, -123.0830), (49.0040, -123.1000, 49.0280, -123.0660)),  # 56 St at 12 Ave, Tsawwassen
"lynnvalley": ((49.3390, -123.0360), (49.3310, -123.0500, 49.3470, -123.0220)),  # Lynn Valley Centre, North Vancouver
"deepcove":   ((49.3290, -122.9480), (49.3220, -122.9600, 49.3360, -122.9360)),  # Gallant Ave, Deep Cove
"willoughby": ((49.1450, -122.6700), (49.1370, -122.6840, 49.1530, -122.6560)),  # 200 St at 80 Ave, Willoughby
"aldergrove": ((49.0570, -122.4710), (49.0510, -122.4830, 49.0630, -122.4590)),  # Fraser Hwy at 272 St, Aldergrove
```
For Tsawwassen, Lynn Valley, Deep Cove and Morgan Crossing also add link roads in `tools/corridor_links.py` (56 St from Hwy 17, Lynn Valley Road and Mount Seymour Parkway from Hwy 1, 24 Ave from Hwy 99), then rerun `python3 tools/corridor_links.py`.

### 3. Keep relation buildings in osm.py (high impact for malls and towers, 1 hour)
Add `relation["building"]({bbox});` to the query, and in the relation branch, when `t.get("building")`, join the outer members with the existing `rings()` helper and append each ring as a building with the same height rule as ways. Check: Metropolis at Metrotown, Harbour Centre and the downtown `building:part` towers appear. Also add `ferry_terminal|school|police|post_office|fuel|place_of_worship|community_centre` to the node amenity regex and an `nwr` with `out center` for those, so Lonsdale Quay SeaBus, schools and police show as POIs.

### 4. Terrain (largest visual change, 3 days)
New `tools/terrain.py`: sample NRCan CDEM or HRDEM (Open Government Licence - Canada) and City of Vancouver LiDAR for downtown onto a 10 m grid inside each area's bbox, write `"terrain": {"step": 10, "w": W, "h": H, "z0": min, "q": [16-bit values]}` into each town JSON (or a sidecar PNG). In `city.gd`, build a ground mesh from it, drape roads by sampling heights along centrelines (cap slope near intersections), and set each building's base to the minimum height under its footprint. Start with lonsdale, ambleside, horseshoebay, portmoody and whiterock, where the slopes are steepest. The corridor needs the same at half scale.

### 5. Brookswood completeness (medium impact, 1 hour)
- Extend the south edge to take in Fernridge and the east edge to take East Brookswood Park: `"brookswood": ((49.0757, -122.6688), (49.0400, -122.6870, 49.0920, -122.6300))`. Keep the origin so Brian's spot does not move, and fix the comment: the origin is Brookswood Mall, 124 m north-east of 200 St and 40 Ave.
- Export school grounds: add `way["amenity"="school"]` and put the rings in a new `schools` list (or in `fields` with `k: "school"`), with the school name.
- Keep park names: store parks as `{"p": ring, "n": name}` or add a parallel `park_names` list, so the map and HUD can say "Brookswood Park".
- Rerun `python3 tools/osm.py --area brookswood && uvx --with duckdb python tools/overture.py --area brookswood && python3 tools/godot_data.py`.

### 6. Corridor links into one-road towns (medium, half a day)
In `tools/corridor_links.py` add Glover Road and 232 St from Hwy 1 into Fort Langley, 208 St and 88 Ave into Walnut Grove, Young Road and Yale Road into Chilliwack, Ioco Road and Barnet Hwy into Port Moody, 16 Ave and 208 St into Brookswood. Rerun `python3 tools/corridor_links.py && python3 tools/godot_data.py`.

### 7. Fix props.gd latitude constant (small, 5 minutes)
`godot/scripts/props.gd` line 19: use the same projection as the data:
```gdscript
return Vector3((lon + 123.1187) * cos(deg_to_rad(49.2833)) * 111320.0, 0, -(lat - 49.2833) * 110540.0)
```
and update the "Conventions" line in godot/CLAUDE.md (`111200` to `110540`). Today's props move by 4 to 7 m; anything placed near Lions Gate would be off by 24 m.

### 8. More Lower Mainland towns later (low)
Guildford, Newton, Fleetwood, North Delta, Pitt Meadows, Port Coquitlam, Kerrisdale, Marpole and UBC are close to corridor roads, so they show the corridor's half-scale buildings. Give them maps once the bigger holes in fix 2 are done.
