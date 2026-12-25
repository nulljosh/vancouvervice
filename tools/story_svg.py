"""Writes docs/story.svg, the story map, from action.gd's MISSIONS table (each hero's chain unlocks in table order).
Run: python3 tools/story_svg.py. Same look as docs/architecture.svg."""
import re, pathlib, html
root = pathlib.Path(__file__).resolve().parent.parent
src = (root / "godot/scripts/action.gd").read_text()
body = src[src.index("const MISSIONS := {"):]; body = body[: body.index("\n}\n")]
b = re.split(r'\n\t"([a-z_]+)": \{', body)[1:]
LANES = [("Joshua", "Joshua", "Get his MacBook back from Pierce and FastFollow"),
         ("Ben", "Ben", "Keep the garage door business alive"),
         ("Sarah", "Sarah", "Hack the people who took it all"),
         ("Brian", "Dad", "Save the family business; ends on the finale")]
chains = {k: [] for k, _, _ in LANES}
for i in range(0, len(b), 2):
    t = b[i + 1]
    if '"steps"' not in t: continue
    h = re.search(r'"hero": "([A-Za-z]+)"', t); ti = re.search(r'"title": "([^"]*)"', t); r = re.search(r'"reward": (\d+)', t)
    if h and h.group(1) in chains: chains[h.group(1)].append((ti.group(1).title().replace("'S", "'s"), int(r.group(1)) if r else 0, b[i]))
W, top, bh, gap = 1310, 150, 54, 26
rows = max(len(c) for c in chains.values())
H = top + rows * (bh + gap) + 90
o = [f'<svg xmlns="http://www.w3.org/2000/svg" width="{W}" height="{H}" viewBox="0 0 {W} {H}" font-family="-apple-system, Helvetica, Arial, sans-serif">',
     f'<rect width="{W}" height="{H}" fill="#ffffff"/>',
     f'<text x="{W//2}" y="38" font-size="20" font-weight="700" fill="#111" text-anchor="middle">Vancouver Vice: the story ({sum(len(c) for c in chains.values())} missions, {len(LANES)} heroes)</text>',
     f'<text x="{W//2}" y="62" font-size="13" fill="#5d7489" text-anchor="middle">Each hero\'s missions unlock in order. Tab switches hero any time; play the chains in any mix.</text>']
cw = 290
for li, (k, name, arc) in enumerate(LANES):
    x = 30 + li * (cw + 20); cx = x + cw // 2
    o.append(f'<rect x="{x}" y="84" width="{cw}" height="48" rx="12" fill="#1a0b3d"/>')
    o.append(f'<text x="{cx}" y="104" font-size="16" font-weight="700" fill="#fff" text-anchor="middle">{name}</text>')
    o.append(f'<text x="{cx}" y="123" font-size="11.5" fill="#c9c2e8" text-anchor="middle">{html.escape(arc)}</text>')
    total = 0
    for j, (ti, pay, mid) in enumerate(chains[k]):
        y = top + j * (bh + gap); total += pay
        fin = mid == "rainy_day"
        fill, stroke = ("#fdeef4", "#c2186b") if fin else ("#eef2f6", "#5d7489")
        if j: o.append(f'<path d="M{cx} {y - gap} L{cx} {y}" stroke="#b9c0c8" stroke-width="2"/>')
        o.append(f'<rect x="{x + 15}" y="{y}" width="{cw - 30}" height="{bh}" rx="10" fill="{fill}" stroke="{stroke}" stroke-width="1.5"/>')
        o.append(f'<text x="{x + 30}" y="{y + 22}" font-size="11" fill="#5d7489">{li * 0 + j + 1}</text>')
        o.append(f'<text x="{cx}" y="{y + 24}" font-size="14.5" font-weight="600" fill="#111" text-anchor="middle">{html.escape(ti)}</text>')
        o.append(f'<text x="{cx}" y="{y + 42}" font-size="12" fill="#3f8a3a" text-anchor="middle">${pay:,}{"  ·  finale" if fin else ""}</text>')
    yb = top + len(chains[k]) * (bh + gap)
    o.append(f'<text x="{cx}" y="{yb + 8}" font-size="12.5" fill="#111" text-anchor="middle">Chain pays ${total:,}</text>')
o.append(f'<text x="{W//2}" y="{H - 22}" font-size="12" fill="#5d7489" text-anchor="middle">Built from the mission table by tools/story_svg.py. Walkthrough: docs/guide.md</text>')
o.append("</svg>")
(root / "docs/story.svg").write_text("\n".join(o) + "\n")
print("docs/story.svg", {k: len(v) for k, v in chains.items()})
