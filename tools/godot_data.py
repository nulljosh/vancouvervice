#!/usr/bin/env python3
"""Copy the map areas the Godot game uses from site/data into godot/data, and write godot/data/areas.json.

areas.json lists each area's origin, scale and bounds (map metres, from its roads), so the game can tell which map a
latitude and longitude falls in when you drive off the edge of one (see area handoff in godot/scripts/main.gd).
The towns are real scale; the corridor that links them is the big roads at half scale.
"""
import json, os, shutil

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC = os.path.join(ROOT, "site/data"); DST = os.path.join(ROOT, "godot/data")
NAMES = {"downtown": "Downtown Vancouver", "corridor": "Highway 1", "brookswood": "Brookswood", "langley": "Langley City",
         "fortlangley": "Fort Langley", "walnutgrove": "Walnut Grove", "surrey": "Surrey City Centre", "cloverdale": "Cloverdale",
         "whiterock": "White Rock", "metrotown": "Metrotown", "newwest": "New Westminster", "steveston": "Steveston",
         "lonsdale": "Lonsdale", "ambleside": "Ambleside", "portmoody": "Port Moody", "ladner": "Ladner",
         "mapleridge": "Maple Ridge", "abbotsford": "Abbotsford", "mission": "Mission", "chilliwack": "Chilliwack",
         "harrison": "Harrison Hot Springs",
         "blaine": "Blaine, Washington", "horseshoebay": "Horseshoe Bay", "squamish": "Squamish", "whistler": "Whistler"}
AREAS = list(NAMES)  # every town you can drive to (Kitsilano loads as part of downtown, see JOINED in main.gd; Victoria is over the water)

os.makedirs(DST, exist_ok=True)
index = {}
for a in AREAS:
    d = json.load(open(os.path.join(SRC, a + ".json")))
    # the town's edge is where its buildings end, not where its roads do: Overpass returns whole ways, so road ends poke
    # a kilometre past the box and the corridor would hand you into an empty field (the corridor keeps its road extent)
    bpts = [p for b in d.get("buildings", []) for p in b["p"]]
    pts = bpts if a != "corridor" and len(bpts) > 200 else [p for r in d.get("roads", []) for p in r["p"]]
    xs = [p[0] for p in pts]; zs = [p[1] for p in pts]
    index[a] = {"origin": d.get("origin", [49.2833, -123.1187]), "scale": d.get("scale", 1.0),
                "bounds": [min(xs), min(zs), max(xs), max(zs)], "name": NAMES[a]}
    shutil.copyfile(os.path.join(SRC, a + ".json"), os.path.join(DST, a + ".json"))
for a in ["kits"]:  # joined to downtown at load, not a town of its own: the same maps as JOINED in main.gd
    shutil.copyfile(os.path.join(SRC, a + ".json"), os.path.join(DST, a + ".json"))
json.dump(index, open(os.path.join(DST,"areas.json"), "w"), indent=1)
json.dump(index, open(os.path.join(SRC, "areas.json"), "w"), indent=1)  # the browser build fetches its maps from the site
print("godot/data:", ", ".join(f"{a} {index[a]['bounds'][2] - index[a]['bounds'][0]:.0f}x{index[a]['bounds'][3] - index[a]['bounds'][1]:.0f} m" for a in AREAS))
