# Mapping the real Vancouver in Godot: options and ranking (2026-12-09)

Verified by web search: the 3D Tiles plugin, Google tile terms, Vancouver LiDAR licence. Everything else (Overture, OSM2World, Godot streaming, float precision) is from background knowledge and marked "unverified" where it matters. I did not open the repo tools; docs/research-visuals.md was only skimmed.

## Short answer
Keep the OSM-to-JSON approach. It is the right base for an 8 GB iMac, a Pi, web and iOS. Improve the data going in (terrain, roof shapes, Overture heights, lane data), bake meshes offline into chunk files, and replace the scene reload with chunk streaming. Do not build the game on Google 3D Tiles.

## 1. Google / Cesium 3D Tiles: ranked last
- A plugin exists: "3D Tiles for Godot" by Battle Road, open source, built on Cesium Native, funded by a Cesium Ecosystem Grant (Cesium blog, May 2025). It is on the Godot Asset Library. Forum reports say Google tiles failed on v1.0.0 and work on v1.0.1 with Godot 4.4.1. I did not confirm it works on Godot 4.7 or on the Mobile renderer. Google's own list of supported renderers (CesiumJS, Unreal, Unity, deck.gl) does not include Godot.
- The terms are the blocker. Google's Map Tiles API policies prohibit pre-fetching, caching, storage, extraction and offline use beyond what the service terms allow. You may overlay your own 3D objects, but they must not be traced or derived from the tiles. So you cannot bake the tiles into the game, cannot ship them offline, and cannot use them for collision or road logic. Online only, with attribution, billed per request.
- Cost on this hardware: streamed photogrammetry is heavy (hundreds of MB of meshes and textures per session), needs a constant connection, and is a poor fit for 8 GB and a Pi. Photogrammetry also melts at street level (smeared cars, no real sidewalks), which is exactly where a GTA-style game lives.
- Cesium ion's own terrain and OSM buildings are the same story: a paid online service, not shippable data.
- Verdict: fine for a one-off menu fly-over or trailer shot if Google approves it. Not for gameplay. Effort to try: 1 to 2 days. Effort to make it shippable: not possible without a Google agreement.

## 2. Better OSM pipeline: rank 1 (biggest payoff)
Terrain first. The ground is a flat plane today. Vancouver is not flat (Burrard, Queen Elizabeth, Grouse, Lions Gate approach, Second Narrows).
- Elevation sources: City of Vancouver LiDAR 2022 (bare-earth and top-surface layers, Open Government Licence - Vancouver, so it is shippable with attribution). For the wider Lower Mainland use NRCan HRDEM 1 m or CDEM (about 20 m; Open Government Licence - Canada, unverified file sizes). SRTM 30 m is the fallback and is too coarse for streets.
- Practical plan: sample once offline to a 5 m grid per town (a 4 km town is 800 x 800 = 640k heights, about 1.3 MB as 16-bit PNG, a few hundred KB compressed). Store as a heightmap in the town JSON or a sidecar PNG. Build a terrain mesh at 10 m grid with road surfaces draped (roads follow the terrain, with bridges and tunnels flagged by OSM bridge=yes and layer). Drape buildings at the terrain height under their footprint (minimum, not centre).
- Buildings: use building:levels, height, min_height, roof:shape, roof:height, building:part (the Vancouver downtown towers are mostly parts), and roof:colour/building:colour where present. Simple roof meshes (gabled, hipped, skillion, pyramidal, dome, flat with parapet) cover most visible variety. Roof shapes are sparse in Vancouver OSM, so default by building type and footprint (houses get gabled or hipped along the longest axis, towers flat with mechanical clutter).
- Tools: OSM2World (Java, exports OBJ/glTF, handles roof shapes and building:part) and Blosm (Blender, paid add-on) exist. Neither beats your own tools/osm.py for control over the output format, and both add a Java or Blender step. Use OSM2World's roof code as a reference only. Unverified: I did not check current OSM2World licence or release status.
- Bake offline, not at runtime. Runtime extrusion costs load time on the iMac and the Pi, and the web build has no threads by default. Bake per 250 m chunk to a binary format: either GLB with merged meshes, or a flat packed array file (vertices, normals, UV2 for facade parameters as one PackedByteArray) that GDScript loads into ArrayMesh in one call. The packed array route avoids glTF parsing and is the fastest to load. Expect roughly 30 to 60 percent less load time than extruding in GDScript (my estimate, not measured).
- LOD: no real impostors needed at your draw distance. Add a cheap far LOD: for chunks beyond 400 m, merge to roofs plus simplified walls without windows (the shader already fades detail). Use visibility_range on the MeshInstance3D (Godot 4 has HLOD-style fade built in) rather than building your own.

## 3. Overture and City of Vancouver data: rank 2 (cheap gap-fillers)
- Overture buildings: use for footprints and heights where OSM has none (OSM in Vancouver is good downtown and patchy in the suburbs). Overture is CC BY / ODbL mixed by source, so keep attribution. You already have tools/overture.py. Merge rule: OSM wins on tags, Overture fills missing footprints (skip any that overlap an OSM building by more than 50 percent) and missing heights. Unverified: current release schema.
- Overture transportation (segments with lane and class info) is mostly derived from OSM, so it adds little. Not worth a second road pipeline.
- Vancouver open data worth pulling (all Open Government Licence - Vancouver, confirm per dataset page): street trees (species and diameter, so you can place real trees, not random), street lighting poles, public art, parks and park polygons, curb and bike lanes, building footprints with heights from LiDAR-derived data. I did not find a published 3D massing dataset in search, so assume you derive heights from LiDAR top-surface minus bare earth. That is a one-off offline raster job (rasterio) and gives per-footprint height with no extra download beyond tiles.
- Effort: terrain from LiDAR 2 to 3 days; trees and lamps from city data 0.5 day; Overture merge already started.

## 4. Procedural detail on top: rank 3
- Roof clutter: AC units, vents, water tanks, stair boxes, per roof area, via MultiMesh per chunk. Cheap and visible from the elevated roads.
- Road paint from OSM: lanes, turn:lanes, oneway, cycleway tags give lane count, arrows, bike lanes (Vancouver has many) and stop lines at junctions. Crosswalks from highway=crossing nodes. Traffic signals from node tags. Sidewalks only where sidewalk=* or road class says so.
- Facade variation: drive the shader from a per-building hash plus building:material, building:colour and the amenity or shop tag of the POI inside the footprint. Already partly done per research-visuals.md; do not repeat.
- Street furniture density from road class (arterial vs lane). Parked cars along curb lanes where parking:lane is tagged.

## 5. Streaming and world structure: rank 2 tied with data
Today each town is a scene reload. That gives a hitch at every handoff and a hard edge at map borders.
- Precision: float32 is fine to about 8 to 10 km from the origin for rendering; physics and jitter get visible past roughly 10 to 20 km. The Lower Mainland corridor at 40+ km needs either a floating origin or per-region local origins. Godot's double-precision build exists (precision=double) but needs custom export templates, and I would not rely on it for web or iOS. Use origin shifting instead.
- Plan: one world root. Hold all positions in double-precision in a GDScript autoload (lat/lon or metres from a fixed datum). When the player is more than about 2 km from the current local origin, shift the world root and every dynamic node by the offset, in one frame, behind a short fade or between frames. Keep the shift to a multiple of the chunk size so chunk meshes never need re-baking.
- Chunks: every 250 m chunk is a baked file with a name like town/x_y.chunk. A streamer node keeps a ring of loaded chunks around the player (for example radius 600 m near, 1.2 km roads and big buildings only), loads with ResourceLoader.load_threaded_request for .res/.tres/.glb, or a worker Thread parsing the packed array file and handing the finished ArrayMesh back on the main thread (add the node on the main thread only). Free chunks past the outer ring. Budget for 8 GB: keep chunk memory under about 400 MB and the ring to roughly 50 to 80 chunks.
- Web: threads are off in default Godot web exports and need cross-origin isolation headers; plan for time-sliced loading (one chunk per frame) as the fallback. iOS and Pi are fine with threads.
- Handoff between towns: with one coordinate datum there is no handoff. Towns become a naming layer over chunk folders, and the corridor map becomes lower-detail chunks (roads only, far LOD buildings). This removes the scene reload, the lat/lon handoff code and the hard map edges. Traffic and pedestrians despawn and respawn by chunk, which the current system probably does by town.
- Godot has no world partition; ignore any promise of one in 4.7. You are building the streamer yourself: about 400 to 600 lines of GDScript plus the bake tool.
- Save games and missions must store world coordinates in the datum, not in local-origin coordinates. Easy to forget.

## Ranked recommendation
1. Terrain and road draping from LiDAR/CDEM (largest visible and gameplay change; unlocks bridges, hills, view over water).
2. Bake chunks offline to packed binary files (needed for 3 and for the Pi and web loads).
3. Chunk streamer with origin shifting, one world datum, removing scene reloads.
4. Data fill: Overture heights and footprints, city trees and lights, OSM roof shapes and building:part.
5. Procedural detail: roof clutter, lane markings and crosswalks from tags.
6. Google/Cesium tiles: only as an optional online menu flyover, never gameplay, and only after reading the Google terms for your case.

## Effort and memory (estimates, not measured)
- Terrain: 3 days. Bake tool: 2 days. Streamer plus origin shift: 3 to 4 days, plus a week of fixing things that assumed a town-local origin (AI, traffic, missions, minimap). Data fill: 2 days. Detail: 3 days.
- Memory: baked chunks at current density are about 629k triangles in view, which fits in 8 GB easily. The risk is not memory, it is load-time hitches on the HDD-style iMac storage, which is why threaded loading and small chunks matter.

## What would change the plan
- If Google gives written permission for offline or cached use in a game, tiles become a far-LOD backdrop (distant skyline), still not street level.
- If the iMac frame time is GPU-bound at 5K (see the Retina finding in docs/research-visuals.md), fix render scale first; nothing here helps until that is done.
- If the web export is a hard requirement, drop the threaded loader and design for time-sliced chunk loads from the start.
- If terrain draping makes road meshes unacceptable (steep streets, intersections), cap slope in the bake and smooth heights along road centrelines.
- If OSM building coverage in a target town is poor, Overture plus LiDAR-derived footprints matter more than any roof work.

Sources: Cesium blog "Introducing 3D Tiles for Godot" (cesium.com/blog/2025/05/01); Cesium community threads on Godot and Google tiles; Google Map Tiles API Policies (developers.google.com/maps/documentation/tile/policies); City of Vancouver open data user group post on LiDAR 2022 and Open Government Licence - Vancouver.
