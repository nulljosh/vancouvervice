"""Freckles for Joshua's fair skin, as a see-through PNG to lay over the skin texture in Unreal.
Run: python3 unreal/freckles.py   (standard library only, no Blender or Unreal needed)
Writes unreal/assets/freckles.png: a square sheet, clear except for rust-coloured freckle dots.
The seed is fixed, so the same freckles come out every run.
"""
import math, os, random, struct, zlib

REPO = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
DST = os.path.join(REPO, "unreal/assets/freckles.png")
SIZE = 1024                 # px square
SEED = 7                    # fixed, so the layout repeats
COUNT = 420                 # freckles across the sheet
RADIUS = (2.0, 5.0)         # px radius range at SIZE
STRENGTH = (70, 150)        # alpha range per freckle, 0 to 255
MARGIN = 0.08               # keep freckles this far in from the edges (fraction of SIZE)
COLOR = (150, 62, 38)       # warm rust, a shade deeper than the ginger hair

def chunk(kind, data):
    body = kind + data
    return struct.pack(">I", len(data)) + body + struct.pack(">I", zlib.crc32(body) & 0xFFFFFFFF)

def main():
    rng = random.Random(SEED)
    alpha = bytearray(SIZE * SIZE)
    lo, hi = MARGIN * SIZE, (1 - MARGIN) * SIZE
    for _ in range(COUNT):
        cx, cy = rng.uniform(lo, hi), rng.uniform(lo, hi)
        r, a = rng.uniform(*RADIUS), rng.uniform(*STRENGTH)
        for y in range(max(0, int(cy - r)), min(SIZE, int(cy + r) + 1)):
            row = y * SIZE
            for x in range(max(0, int(cx - r)), min(SIZE, int(cx + r) + 1)):
                d = math.hypot(x + 0.5 - cx, y + 0.5 - cy)
                if d < r:
                    v = int(a * (1 - d / r))      # soft edge, strongest in the middle
                    if v > alpha[row + x]: alpha[row + x] = v
    rgb = bytes(COLOR)
    raw = bytearray()
    for y in range(SIZE):
        raw.append(0)                             # PNG filter type 0 (none)
        for a in alpha[y * SIZE:(y + 1) * SIZE]:
            raw += rgb + bytes((a,))
    png = (b"\x89PNG\r\n\x1a\n"
           + chunk(b"IHDR", struct.pack(">IIBBBBB", SIZE, SIZE, 8, 6, 0, 0, 0))
           + chunk(b"IDAT", zlib.compress(bytes(raw), 9))
           + chunk(b"IEND", b""))
    with open(DST, "wb") as f:
        f.write(png)
    print("wrote", DST, COUNT, "freckles")

if __name__ == "__main__":
    main()
