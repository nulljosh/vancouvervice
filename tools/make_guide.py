"""Writes docs/guide.md, the walkthrough, straight from action.gd's MISSIONS table (story order = table order).
Run: python3 tools/make_guide.py. The QA bot (main.gd _demo) plays exactly these steps; the guide is what a player reads."""
import re, pathlib
root = pathlib.Path(__file__).resolve().parent.parent
src = (root / "godot/scripts/action.gd").read_text()
body = src[src.index("const MISSIONS := {"):]
body = body[: body.index("\n}\n")]
blocks = re.split(r'\n\t"([a-z_]+)": \{', body)[1:]
HERO = ["Joshua", "Ben", "Sarah", "Brian"]  # each hero's jobs unlock in table order; Dad's chain ends on the Rainy Day finale, so it plays last
pairs = sorted([(blocks[i], blocks[i + 1]) for i in range(0, len(blocks), 2)], key=lambda p: HERO.index(re.search(r'"hero": "([A-Za-z]+)"', p[1]).group(1)) if re.search(r'"hero": "([A-Za-z]+)"', p[1]) else 9)
TYPE = {"steal": "Get in", "drive_to": "Drive", "kill": "Fight", "pickup": "Grab", "ride": "Ride along", "switch": "Switch hero",
        "stars": "Heat", "lose_stars": "Lose the cops", "go_to": "Go", "goto": "Go", "follow": "Follow", "chase": "Chase", "photo": "Photo", "walk_to": "Walk", "hold": "Hold"}
def s(pat, b, d=""):
    m = re.search(pat, b); return m.group(1).replace('\\"', '"') if m else d
out = ["# Crimecouver: the walkthrough", "",
       "Every story mission, hero by hero (Joshua, Ben, Sarah, then Dad, whose chain ends on the finale), who gives it, what it pays, and each step as the game shows it.",
       "The QA bot plays these same steps on every build (see `godot/scripts/main.gd` `_demo`); `python3 tools/make_guide.py` rewrites this page from the mission table.", "",
       "## Controls", "",
       "WASD move or drive, mouse look, E get in or out, left click shoot, right click aim, Shift run, Space jump or handbrake, Tab switch hero, M map, Esc pause. Phones get a stick and buttons. A controller works everywhere: left stick moves, right stick looks, the triggers aim and shoot (brake and gas in a car), Y gets in or out; the full list is in Settings > Controls.", ""]
n = 0
for mid, b in pairs:
    if '"steps"' not in b: continue
    n += 1
    out += [f"## {n}. {s(r'\"title\": \"((?:[^\"\\\\]|\\\\.)*)\"', b, mid.upper())}", "",
            f"**{s(r'\"hero\": \"([A-Za-z]+)\"', b, 'Any hero')}**, from {s(r'\"giver\": \"([A-Z ]+)\"', b, 'the crew').title()}. Pays ${int(s(r'\"reward\": (\d+)', b, '0')):,}.", ""]
    sub = s(r'\"sub\": \"((?:[^\"\\\\]|\\\\.)*)\"', b)
    if sub: out += [sub, ""]
    for k, st in enumerate(re.findall(r'\{"type": "([a-z_]+)"[^\n]*?"text": "((?:[^"\\]|\\.)*)"', b[b.index('"steps"'):]), 1):
        out.append(f"{k}. {TYPE.get(st[0], st[0].replace('_', ' ').title())}: {st[1].replace(chr(92) + chr(34), chr(34))}")
    passed = s(r'\"passed\": \"((?:[^\"\\\\]|\\\\.)*)\"', b)
    out += ["", f"Passed: {passed}" if passed else "", ""]
(root / "docs").mkdir(exist_ok=True)
(root / "docs/guide.md").write_text("\n".join(l for l in out) .replace("\n\n\n", "\n\n"))
print(f"docs/guide.md: {n} missions"); print(" ".join(m for m, _ in pairs))
