# The Lower Mainland, city by city

Every area is a real-streets map built from OpenStreetMap: `python3 tools/osm.py --area <name>` writes `site/data/<name>.json`, and `city.html?area=<name>` plays it. Add the area to `AREAS` in `tools/osm.py` (centre, then a south-west and north-east corner), to `AREA_NAME` in `site/city.html`, and to the fast travel panel in `site/play.html`.

Real building footprints come from Overture Maps: after the OSM export run `uvx --with duckdb python tools/overture.py --area <name>`. Without them, suburbs (`SUBURB` in `city.html`) fill every residential lot with a house, a gable roof and a yard, and grow firs. Town centres and downtowns keep the extruded towers.

## In the native game (Godot)
The Godot build drives across all of it. `python3 tools/godot_data.py` copies every town here except Kitsilano (already inside downtown's map) and Victoria (over the water) into `godot/data`, along with the corridor that joins them, and writes `areas.json`. Leaving a town's edge loads the corridor at the same latitude and longitude; driving into a town's box on the corridor loads the town. `tools/corridor_links.py` adds the roads the corridor's big-road filter misses into White Rock, Richmond and Steveston, Abbotsford and Harrison. QA: `--demo --as Joshua --drive-to <area>` (see `godot/CLAUDE.md`).

## Order
We take one area to A+ before starting the next: real street names, every landmark, the right kind of houses and trees, the mountains where they really are, signs on the real shops, screenshots checked against photos.

| # | Area | Centre (lat, lon) | Kind | State |
|---|---|---|---|---|
| 1 | Brookswood, Langley | 49.0757, -122.6688 | suburb | live, polishing: real footprints, landmarks by hand |
| 2 | Downtown Vancouver | 49.2833, -123.1187 | downtown | live, polishing |
| 3 | Kitsilano | 49.2690, -123.1575 | suburb | live |
| 4 | Langley City | 49.1044, -122.6604 | town centre | live |
| 5 | Fort Langley | 49.1680, -122.5790 | village | live: real footprints, photo trees, the fort's palisade, the Big House and the workshops inside it, heritage false fronts on Glover Road |
| 6 | Walnut Grove | 49.1640, -122.6400 | suburb | live: real footprints, photo trees |
| 7 | Surrey City Centre | 49.1890, -122.8490 | downtown | live: Overture footprints and roads (Overpass was down), photo facades |
| 8 | Cloverdale | 49.1060, -122.7330 | town centre | live: Overture footprints and roads, heritage false fronts on 176 Street |
| 9 | White Rock and South Surrey | 49.0200, -122.8020 | beach town | live: the pier, the White Rock, a sand beach, Overture footprints |
| 10 | Burnaby, Metrotown | 49.2260, -123.0030 | downtown | live: towers on photo facades, SkyTrain guideway, Overture footprints |
| 11 | New Westminster | 49.2010, -122.9120 | town centre | live: the Fraser waterfront, Pier West towers, Overture footprints |
| 12 | Richmond Centre and Steveston | 49.1255, -123.1840 | suburb and village | live: Steveston, heritage Moncton Street, the cannery and shipyard halls; Richmond Centre still to do |
| 13 | North Vancouver, Lonsdale | 49.3140, -123.0800 | town centre | live: Lonsdale Quay, the Shipyards, the mountains close behind |
| 14 | West Vancouver, Ambleside | 49.3290, -123.1560 | beach town | live: the beach, the mountains behind, Overture footprints |
| 15 | Coquitlam, Port Moody, Port Coquitlam | 49.2790, -122.8450 | suburb | live: Port Moody (Murray Street, Rocky Point, the inlet); Coquitlam and PoCo still to do: `coquitlam` and `portcoquitlam` are in `tools/osm.py`, not exported yet |
| 16 | Delta: Ladner and Tsawwassen | 49.0890, -123.0820 | village | live |
| 17 | Maple Ridge and Pitt Meadows | 49.2190, -122.6010 | town centre | live |
| 18 | Abbotsford | 49.0500, -122.3040 | town centre | live |
| 19 | Mission | 49.1330, -122.3090 | town centre | live |
| 20 | Chilliwack | 49.1580, -121.9510 | town centre | live |
| 21 | Harrison Hot Springs | 49.2972, -121.7850 | village | live |
| 22 | Victoria (across the water) | 48.4250, -123.3650 | downtown | live |

## The rest of the City of Vancouver
Downtown's map stops at latitude 49.255, a little south of 16th Avenue. `tools/osm.py` has four more areas that cover the rest of the city, none exported yet: `hastings`, `eastvan`, `kerrisdale` (with Dunbar, Oakridge and Marpole) and `pointgrey` (with UBC). They join downtown as one city, the way Kitsilano does, with no loading screen between them. For each one, run `tools/osm.py` and `tools/overture.py`. Once its JSON is in `site/data`, add it to `JOINED` in `godot/scripts/main.gd` (its box in downtown's metres) and to the joined list at the end of `tools/godot_data.py` (the script stops on a missing file), then run `tools/godot_data.py`. Buildings load in pieces around the player (`city.stream()`), so a bigger city doesn't mean more of them up at once. Still to build: SkyTrain track and stations don't join; and roads, water, parks, trees and the radar map are still made for the whole joined map at load, so check the load time as each area goes in.

Burnaby and Richmond come after that, the same way: `northburnaby`, `southburnaby`, `richmond` and `eastrichmond` in `tools/osm.py` carry on from the city's edges with no gap (`tests/osm.py` checks), none exported yet. They cover the ground of the small `metrotown` and `steveston` maps, so take those two out of `NAMES` in `tools/godot_data.py` when they join.

## Landmarks by hand
A landmark is measured off Esri World Imagery (zoom 20, about 10 cm a pixel): centre, width, depth, roof shape. It goes in `LANDMARKS` or `BUILT` in `city.html`, which clears whatever footprints sit under it. Brookswood has a duplex row on 40 Avenue, the Apostolic Faith Church, the Chevron at 208 Street and Brookswood Secondary.
