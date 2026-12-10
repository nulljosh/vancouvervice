# Research: AAA open-world priorities (2026-12-09)

Ranked by impact against effort. Summary of a subagent pass over the code and data.

## Data findings
- 32% of downtown buildings, 65% in Surrey and 70% in Lonsdale use osm.py's 9 m fallback height.
- downtown.json has no `lanes`, `layer` or `ref`; the corridor has them. Downtown bridges and lane paint run on old data.
- The corridor has no parks and exactly 25,000 buildings (a cap).
- Bridges (`layer > 0`) get parapets and piers but stay at ground level.
- One engine loop, pitched by speed.
- Mobile renderer: no SSAO, SSIL, SSR, TAA or volumetric fog; has SMAA, DoF, height fog, LightmapGI. Stay on Mobile (iOS, web parity, Radeon Pro 570).

## Top 12
1. Land-use ground: fetch landuse/natural/leisure polygons, bake a mask per map, ground shader reads it (forest, farm, grass, urban). Fill gaps from ESA WorldCover (CC BY 4.0).
2. Freeway basics: lane dashes from `lanes`, shoulder line, jersey barrier on the median edge, light poles every 60 m.
3. Forests and farms: scatter in wood polygons (MultiMesh per cell), far canopy shells, Quaternius Stylized Nature (CC0).
4. Render polish: AgX tonemapper, height fog, fade paint lines past 150 m, SMAA, shader baker.
5. Re-export downtown with the new tags; fill heights from Overture or Vancouver LiDAR; QA line per town for fallback-height share.
6. Engine audio layers: rpm model, crossfaded loops, tyre squeal from slip, wind, shift blip; pool AI engines.
7. Landmark pack via Blender scripts: Canada Place, Science World, BC Place, Harbour Centre, Waterfront Station, Lions Gate Bridge.
8. Overpass and ramp elevation: road y = layer x 6.5 m, eased over 80 m, deck slab with collision.
9. Sign gantries from `motorway_junction` refs and `destination` tags; noise walls from `wall=noise_barrier`.
10. Ambience by zone (water, park, highway, towers) plus tunnel and under-bridge reverb; in-car low-pass.
11. Mountain heightmesh from NRCan CDEM at 60 m for the North Shore and Burnaby Mountain, away from roads.
12. First walk-in interior: hand-built Waterfront Station hall in world space, shown near its door; Science World next.

Sources: Godot 4.7 renderer table, Terrain3D mobile/web notes, AudioEffectReverb docs, poly haven, ambientCG, Kenney, Quaternius.
