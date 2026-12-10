#!/usr/bin/env python3
"""Add the roads that link the corridor to the towns its big roads miss: White Rock, Richmond and Steveston, Abbotsford,
Harrison Hot Springs. corridor.py keeps only motorway, trunk and primary roads, and none of those reach these towns, so
the drive would end in a field. This fetches the primary, secondary and tertiary roads in a box from each town out to
the highway and appends them to site/data/corridor.json, at the corridor's half scale. Safe to run again: it replaces
the links it added last time (marked "link": 1).

Run: python3 tools/corridor_links.py, then python3 tools/godot_data.py.
"""
import json, math, pathlib, sys
sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
import time
from corridor import fetch as _fetch, width, ORIGIN, SCALE

def fetch(q):  # Overpass sheds load with an HTML error page now and then: wait and try again
    for i in range(4):
        try: return _fetch(q)
        except Exception as e:
            if i == 3: raise
            print("  overpass busy, retrying:", type(e).__name__); time.sleep(20)

LINKS = {  # south, west, north, east: from the town out to the nearest corridor road
    "whiterock": (49.010, -122.830, 49.070, -122.740),
    "steveston": (49.100, -123.210, 49.200, -123.060),
    "abbotsford": (49.020, -122.360, 49.080, -122.240),
    "harrison": (49.160, -121.840, 49.310, -121.700),
}

path = pathlib.Path(__file__).resolve().parent.parent / "site/data/corridor.json"
d = json.loads(path.read_text())
d["roads"] = [r for r in d["roads"] if not r.get("link")]
lat0, lon0 = ORIGIN
kx = math.cos(math.radians(lat0)) * 111320
def xz(p): return [round((p["lon"] - lon0) * kx * SCALE, 1), round(-(p["lat"] - lat0) * 110540 * SCALE, 1)]
for town, b in LINKS.items():
    box = ",".join(map(str, b))
    res = fetch(f'[out:json][timeout:120];way["highway"~"^(primary|secondary|tertiary|primary_link|secondary_link)$"]({box});out geom;')
    n = 0
    for el in res["elements"]:
        t, g = el.get("tags", {}), el.get("geometry") or []
        if len(g) < 2: continue
        w, ow, lanes = width(t)
        pts = [xz(p) for p in g]
        if t.get("oneway") == "-1": pts.reverse()
        r = {"p": pts, "w": w, "n": t.get("name") or t.get("ref", ""), "k": t["highway"], "lanes": lanes, "link": 1}
        if ow: r["ow"] = 1
        d["roads"].append(r); n += 1
    print(town, n, "roads")
path.write_text(json.dumps(d, separators=(",", ":")))
print("corridor", len(d["roads"]), "roads,", path.stat().st_size // 1024, "KB")
