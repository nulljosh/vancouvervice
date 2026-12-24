"""Export OSM buildings, roads, parks, POIs and coastal water in local metres.

Run: python3 tools/osm.py --area downtown|kits|hastings|eastvan|kerrisdale|pointgrey|northburnaby|southburnaby|richmond|eastrichmond|victoria|langley|harrison|brookswood|fortlangley|walnutgrove|surrey|cloverdale|whiterock|metrotown|newwest|steveston|lonsdale|ambleside|portmoody|coquitlam|portcoquitlam|ladner|mapleridge|abbotsford|mission|chilliwack. +x east, +y south.
Downtown also writes vancouver.json for the existing city page.
"""
import argparse, json, math, urllib.request, urllib.parse, pathlib

WIDTH = {"motorway": 18, "trunk": 16, "primary": 14, "secondary": 12, "tertiary": 10, "residential": 8, "unclassified": 8, "living_street": 6, "service": 5, "pedestrian": 6, "footway": 2.5}

AREAS = {
    "downtown": ((49.2833, -123.1187), (49.2550, -123.1650, 49.3150, -123.0750)),  # downtown, Stanley Park, the West End, Fairview, Mount Pleasant and Strathcona to Commercial Drive
    "kits": ((49.2690, -123.1575), (49.2620, -123.1750, 49.2760, -123.1400)),
    # the rest of the City of Vancouver, edge to edge with downtown (tests/osm.py checks there is no gap)
    "hastings": ((49.2810, -123.0450), (49.2550, -123.0750, 49.2950, -123.0230)),  # Hastings-Sunrise, the PNE and Renfrew, Commercial Drive to Boundary Road
    "eastvan": ((49.2260, -123.0660), (49.1980, -123.1050, 49.2550, -123.0230)),  # Victoria-Fraserview, Sunset, Killarney and Joyce, Main Street to Boundary Road
    "kerrisdale": ((49.2340, -123.1560), (49.1980, -123.2250, 49.2550, -123.1050)),  # Kerrisdale, Dunbar, Oakridge and Marpole, down to the Fraser
    "pointgrey": ((49.2640, -123.2100), (49.2350, -123.2650, 49.2830, -123.1650)),  # West Point Grey, Pacific Spirit Park and UBC
    # Burnaby and Richmond, edge to edge with the City of Vancouver (tests/osm.py checks this too)
    "northburnaby": ((49.2665, -123.0010), (49.2450, -123.0230, 49.2970, -122.8920)),  # Brentwood, the Heights, Burnaby Mountain and Lougheed, Boundary Road to North Road
    "southburnaby": ((49.2122, -122.9592), (49.1800, -123.0230, 49.2450, -122.8920)),  # Metrotown, Edmonds and Big Bend, down to the Fraser
    "richmond": ((49.1700, -123.1370), (49.0970, -123.2250, 49.1980, -123.0700)),  # Richmond Centre, Steveston and the airport
    "eastrichmond": ((49.1700, -123.0460), (49.0970, -123.0700, 49.1980, -122.9450)),  # the farms and Hamilton, east to Queensborough
    "victoria": ((48.4250, -123.3650),(48.4150, -123.3800, 48.4350, -123.3500)),
    "langley": ((49.1044, -122.6604), (49.0950, -122.6750, 49.1120, -122.6450)),
    "harrison": ((49.2972, -121.7850), (49.2935, -121.7990, 49.3085, -121.7690)),
    "brookswood": ((49.0757, -122.6688), (49.0580, -122.6870, 49.0920, -122.6400)),  # 200 St and 40 Ave; all of Brookswood, 32 to 48 Ave, 196 to 208 St
    "fortlangley": ((49.1680, -122.5790), (49.1600, -122.5960, 49.1760, -122.5640)),  # Glover Road at Mavis Avenue, the village and the fort
    "walnutgrove": ((49.1640, -122.6400), (49.1560, -122.6560, 49.1720, -122.6240)),  # 88 Avenue at 208 Street, Walnut Grove
    "surrey": ((49.1890, -122.8490), (49.1810, -122.8630, 49.1970, -122.8350)),  # King George Boulevard at Central City, Surrey City Centre
    "cloverdale": ((49.1060, -122.7330), (49.0980, -122.7470, 49.1140, -122.7190)),  # 176 Street at 57 Avenue, old Cloverdale
    "whiterock": ((49.0200, -122.8020), (49.0120, -122.8160, 49.0280, -122.7880)),  # Marine Drive above the pier, White Rock
    "metrotown": ((49.2260, -123.0030), (49.2180, -123.0170, 49.2340, -122.9890)),  # Kingsborough at Metrotown station, Burnaby
    "newwest": ((49.2010, -122.9120), (49.1930, -122.9260, 49.2090, -122.8980)),  # Columbia Street at 8th Street, New Westminster, on the Fraser
    "steveston": ((49.1255, -123.1840), (49.1175, -123.1980, 49.1335, -123.1700)),  # Moncton Street and the wharf, Steveston, Richmond
    "lonsdale": ((49.3140, -123.0800), (49.3060, -123.0940, 49.3220, -123.0660)),  # Lonsdale Avenue above the Quay, North Vancouver
    "ambleside": ((49.3290, -123.1560), (49.3210, -123.1700, 49.3370, -123.1420)),  # Marine Drive at 14th Street, Ambleside, West Vancouver
    "portmoody": ((49.2790, -122.8450), (49.2710, -122.8590, 49.2870, -122.8310)),  # Murray Street at Rocky Point, Port Moody
    "coquitlam": ((49.2780, -122.8000), (49.2700, -122.8140, 49.2860, -122.7860)),  # Coquitlam Centre and Lafarge Lake
    "portcoquitlam": ((49.2620, -122.7810), (49.2540, -122.7950, 49.2700, -122.7670)),  # Shaughnessy Street, downtown Port Coquitlam
    "ladner": ((49.0890, -123.0820), (49.0810, -123.0960, 49.0970, -123.0680)),  # Delta Street, Ladner village, Delta
    "mapleridge": ((49.2190, -122.6010), (49.2110, -122.6150, 49.2270, -122.5870)),  # 224 Street, Maple Ridge town centre
    "abbotsford": ((49.0500, -122.3040), (49.0420, -122.3180, 49.0580, -122.2900)),  # Essendene Avenue, historic downtown Abbotsford
    "mission": ((49.1330, -122.3090), (49.1250, -122.3230, 49.1410, -122.2950)),  # First Avenue, Mission on the Fraser
    "chilliwack": ((49.1580, -121.9510), (49.1500, -121.9650, 49.1660, -121.9370)),  # Wellington Avenue, downtown Chilliwack
    "blaine": ((48.9990, -122.7520), (48.9890, -122.7680, 49.0040, -122.7360)),  # Peace Arch and the border crossing, down into Blaine, Washington
    "horseshoebay": ((49.3755, -123.2730), (49.3675, -123.2870, 49.3835, -123.2590)),  # the ferry terminal and the village, West Vancouver
    "squamish": ((49.7016, -123.1558), (49.6936, -123.1698, 49.7096, -123.1418)),  # Cleveland Avenue, downtown Squamish, under the Chief
    "whistler": ((50.1163, -122.9574), (50.1083, -122.9714, 50.1243, -122.9434)),  # Whistler Village
}


SHOP_KIND = {"supermarket": "grocery", "convenience": "grocery", "grocery": "grocery", "clothes": "clothes", "fashion": "clothes", "boutique": "clothes", "shoes": "clothes", "jewelry": "clothes", "bag": "clothes",
             "hairdresser": "barber", "barber": "barber", "beauty": "barber", "weapons": "guns", "hunting": "guns", "pawnbroker": "pawn", "second_hand": "pawn", "electronics": "electronics", "mobile_phone": "electronics", "computer": "electronics"}  # each kind gets its own storefront in city.html


def rings(ways):
    """Join a multipolygon's outer ways end to end into closed rings (OSM splits big lakes into many ways)."""
    ways, out = [list(w) for w in ways if len(w) > 1], []
    while ways:
        ring = ways.pop()
        while ring[0] != ring[-1]:
            nxt = next((w for w in ways if w[0] == ring[-1] or w[-1] == ring[-1]), None)
            if nxt is None: break  # ponytail: an open ring (member outside the download) is dropped below
            ways.remove(nxt)
            ring += (nxt if nxt[0] == ring[-1] else nxt[::-1])[1:]
        if ring[0] == ring[-1] and len(ring) >= 4: out.append(ring[:-1])
    return out


def clip(poly, bounds):
    """Sutherland-Hodgman: cut a polygon to the export rectangle, so a 60 km lake becomes the bit on screen."""
    xmin, ymin, xmax, ymax = bounds
    for inside, cut in ((lambda p: p[0] >= xmin, lambda a, b: [xmin, a[1] + (xmin - a[0]) * (b[1] - a[1]) / (b[0] - a[0])]),
                        (lambda p: p[0] <= xmax, lambda a, b: [xmax, a[1] + (xmax - a[0]) * (b[1] - a[1]) / (b[0] - a[0])]),
                        (lambda p: p[1] >= ymin, lambda a, b: [a[0] + (ymin - a[1]) * (b[0] - a[0]) / (b[1] - a[1]), ymin]),
                        (lambda p: p[1] <= ymax, lambda a, b: [a[0] + (ymax - a[1]) * (b[0] - a[0]) / (b[1] - a[1]), ymax])):
        pts, poly = poly, []
        for i, b in enumerate(pts):
            a = pts[i - 1]
            if inside(b):
                if not inside(a): poly.append(cut(a, b))
                poly.append(b)
            elif inside(a): poly.append(cut(a, b))
        if not poly: return []
    return [[round(x, 1), round(y, 1)] for x, y in poly]


def coast_water(lines, bounds):
    """Slice directed OSM coasts into water trapezoids; +y points south.

    OSM water is right of each way, hence positive cross product here.
    Horizontal strips preserve islands without holes in the game's ring format.
    """
    xmin, ymin, xmax, ymax = bounds
    segments = [(a, b) for line in lines for a, b in zip(line, line[1:]) if a != b]
    if not segments:
        return []
    levels = sorted({ymin, ymax, *(p[1] for line in lines for p in line if ymin < p[1] < ymax)})
    # Include rectangle intersections so clamping never bends a shoreline.
    crossings = [a[1] + (x-a[0]) * (b[1]-a[1]) / (b[0]-a[0])
                 for a, b in segments if a[0] != b[0] for x in (xmin, xmax)
                 if min(a[0], b[0]) < x < max(a[0], b[0])]
    levels = sorted({*levels, *(y for y in crossings if ymin < y < ymax)})
    water = []
    def at(seg, y):
        a, b = seg
        return a[0] + (y - a[1]) * (b[0] - a[0]) / (b[1] - a[1])
    # ponytail: O(vertices * segments); spatial indexing if regional exports grow.
    for low, high in zip(levels, levels[1:]):
        mid = (low + high) / 2
        cuts = sorted((s for s in segments if min(s[0][1], s[1][1]) < mid < max(s[0][1], s[1][1])), key=lambda s: at(s, mid))
        if not cuts:
            # Outside a closed island's latitude range, choose the nearest shore.
            def distance(s):
                a, b = s
                dx, dy = b[0]-a[0], b[1]-a[1]
                t = max(0, min(1, (((xmin+xmax)/2-a[0])*dx+(mid-a[1])*dy)/(dx*dx+dy*dy)))
                return ((xmin+xmax)/2-a[0]-t*dx)**2+(mid-a[1]-t*dy)**2
            a, b = min(segments, key=distance)
            wet = (b[0]-a[0])*(mid-a[1])-(b[1]-a[1])*((xmin+xmax)/2-a[0]) > 0
        else:
            wet = cuts[0][1][1] > cuts[0][0][1]
        left = None
        for right in [*cuts, None]:
            if wet:
                lx = [max(xmin, min(xmax, at(left, y))) if left else xmin for y in (low, high)]
                rx = [max(xmin, min(xmax, at(right, y))) if right else xmax for y in (low, high)]
                if sum(rx) - sum(lx) > 1e-8:
                    water.append([[lx[0], low], [rx[0], low], [rx[1], high], [lx[1], high]])
            if right:
                wet = right[1][1] < right[0][1]
            left = right
    return water


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--area", choices=AREAS, default="downtown")
    args = parser.parse_args()
    (lat0, lon0), bbox = AREAS[args.area]
    kx = math.cos(math.radians(lat0)) * 111320
    def xz(p): return [round((p["lon"] - lon0) * kx, 1), round(-(p["lat"] - lat0) * 110540, 1)]
    query = f"""[out:json][timeout:360];
(way["building"]({bbox[0]},{bbox[1]},{bbox[2]},{bbox[3]});
 way["highway"~"^(motorway|motorway_link|trunk|trunk_link|primary|primary_link|secondary|secondary_link|tertiary|tertiary_link|residential|unclassified|living_street|service|pedestrian|footway)$"]({bbox[0]},{bbox[1]},{bbox[2]},{bbox[3]});
 way["amenity"="parking"]({bbox[0]},{bbox[1]},{bbox[2]},{bbox[3]});
 way["leisure"~"^(park|garden|pitch)$"]({bbox[0]},{bbox[1]},{bbox[2]},{bbox[3]});
 way["landuse"~"^(forest|farmland|meadow|grass|orchard|vineyard|cemetery|recreation_ground|village_green)$"]({bbox[0]},{bbox[1]},{bbox[2]},{bbox[3]});
 way["natural"~"^(wood|scrub|wetland|grassland|heath)$"]({bbox[0]},{bbox[1]},{bbox[2]},{bbox[3]});
 way["leisure"~"^(golf_course|nature_reserve)$"]({bbox[0]},{bbox[1]},{bbox[2]},{bbox[3]});
 way["natural"="coastline"]({bbox[0]},{bbox[1]},{bbox[2]},{bbox[3]});
 way["natural"="water"]({bbox[0]},{bbox[1]},{bbox[2]},{bbox[3]});
 relation["natural"="water"]({bbox[0]},{bbox[1]},{bbox[2]},{bbox[3]});
 node["shop"]["name"]({bbox[0]},{bbox[1]},{bbox[2]},{bbox[3]});
 node["amenity"~"^(cafe|restaurant|bar|pub|fast_food|bank|pharmacy|cinema|nightclub|ice_cream|library)$"]["name"]({bbox[0]},{bbox[1]},{bbox[2]},{bbox[3]});
 node["tourism"~"^(hotel|museum|gallery)$"]["name"]({bbox[0]},{bbox[1]},{bbox[2]},{bbox[3]});
 way["railway"~"^(light_rail|subway)$"]({bbox[0]},{bbox[1]},{bbox[2]},{bbox[3]});
 node["railway"="station"]["name"]({bbox[0]},{bbox[1]},{bbox[2]},{bbox[3]}););
out geom;"""

    MIRRORS = ("https://overpass-api.de/api/interpreter", "https://overpass.kumi.systems/api/interpreter", "https://overpass.private.coffee/api/interpreter")
    for endpoint in MIRRORS:
        req = urllib.request.Request(endpoint, data=urllib.parse.urlencode({"data": query}).encode(), headers={"User-Agent": "vancouvervice-game/1.0"})
        try:
            with urllib.request.urlopen(req, timeout=400) as response:  # the Vancouver box takes minutes
                data = json.load(response)
            if "remark" in data:
                raise RuntimeError(data["remark"])
            break
        except (urllib.error.URLError, TimeoutError, RuntimeError):
            if endpoint == MIRRORS[-1]:
                raise

    out = {"origin": [lat0, lon0], "buildings": [], "roads": [], "parks": [], "water": [], "pois": [], "rail": [], "stations": [], "lots": [], "woods": [], "fields": []}
    northwest = xz({"lat": bbox[2], "lon": bbox[1]})
    southeast = xz({"lat": bbox[0], "lon": bbox[3]})
    coasts = []
    for el in data["elements"]:
        t, g = el.get("tags", {}), el.get("geometry")
        if el["type"] == "node":
            kind = t.get("amenity") or t.get("tourism") or SHOP_KIND.get(t.get("shop"), "shop")
            if t.get("railway") == "station": out["stations"].append([*xz(el), t["name"]]); continue
            out["pois"].append([*xz(el), kind, t["name"]]); continue
        if el["type"] == "relation":
            # big lakes are multipolygons: join the outer ways, keep what falls inside the export
            outer = [[xz(p) for p in m["geometry"]] for m in el.get("members", []) if m.get("role") == "outer" and m.get("geometry")]
            for ring in rings(outer):
                if len(c := clip(ring, (*northwest, *southeast))) >= 3: out["water"].append(c)
            continue
        if not g or len(g) < 2: continue
        pts = [xz(p) for p in g]
        if t.get("railway") in ("light_rail", "subway"):
            out["rail"].append({"p": pts, "n": t.get("name", "SkyTrain")})
        elif t.get("natural") == "coastline":
            coasts.append(pts)
        elif "building" in t and len(pts) >= 4:
            h = t.get("height", "").replace("m", "").strip()
            try: h = float(h)
            except ValueError: h = float(t.get("building:levels", 0) or 0) * 3.3 or (18 if t["building"] in ("commercial", "office", "apartments") else 9)
            out["buildings"].append({"p": pts[:-1], "h": round(max(3, min(h, 330)), 1), "n": t.get("name", "")})
        elif t.get("amenity") == "parking":
            if len(pts) >= 4 and pts[0] == pts[-1]: out["lots"].append(pts[:-1])
        elif "highway" in t:
            k = t["highway"]; base = k.replace("_link", "")
            try: lanes = int(t.get("lanes", "").split(";")[0])
            except ValueError: lanes = 0
            ow = t.get("oneway") in ("yes", "1", "true") or k in ("motorway", "motorway_link")
            try: layer = int(t.get("layer", "0").split(";")[0])
            except ValueError: layer = 0
            if t.get("bridge") not in (None, "no"): layer = max(layer, 1)
            w = round(lanes * 3.6 + (3 if base == "motorway" else 1), 1) if lanes and base in ("motorway", "trunk", "primary", "secondary", "tertiary") else WIDTH.get(base, 6) * (0.6 if k.endswith("_link") else 1)
            r = {"p": pts, "w": w, "n": t.get("name") or t.get("ref", ""), "k": k}
            if lanes: r["lanes"] = lanes
            if ow: r["ow"] = 1
            if layer > 0: r["layer"] = layer
            if t.get("ref"): r["ref"] = t["ref"]
            out["roads"].append(r)
        elif (t.get("landuse") in ("forest",) or t.get("natural") in ("wood", "scrub", "wetland", "heath") or t.get("leisure") == "nature_reserve") and len(pts) >= 4 and pts[0] == pts[-1]:
            out["woods"].append(pts[:-1])
        elif (t.get("landuse") or t.get("natural") == "grassland" or t.get("leisure") == "golf_course") and len(pts) >= 4 and pts[0] == pts[-1]:
            out["fields"].append(pts[:-1])
        elif t.get("leisure") or t.get("natural") == "water":
            if len(pts) >= 4 and pts[0] == pts[-1]:
                out["water" if t.get("natural") == "water" else "parks"].append(pts[:-1])

    out["water"].extend(coast_water(coasts, (*northwest, *southeast)))
    path = pathlib.Path(__file__).resolve().parent.parent / "site/data" / f"{args.area}.json"
    path.parent.mkdir(parents=True, exist_ok=True)
    encoded = json.dumps(out, separators=(",", ":"))
    path.write_text(encoded)
    if args.area == "downtown":
        path.with_name("vancouver.json").write_text(encoded)
    print(args.area, {key: len(out[key]) for key in ("pois", "buildings", "roads", "parks", "water", "rail", "stations", "lots")}, path.stat().st_size // 1024, "KB")


if __name__ == "__main__":
    main()
