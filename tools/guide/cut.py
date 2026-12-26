#!/usr/bin/env python3
"""Cuts the let's play: Sarah talks over the takes reel.yml films (its lp-* clips), with her face cam and captions.

  uv run --with numpy --with pillow tools/guide/cut.py FOOTAGE [OUT] [--draft]

FOOTAGE holds each take's .mp4 and .log (gh run download <Reel run> -D FOOTAGE). The logs carry "MARK <event> <frame>"
lines, so a shot starts on something that happened, not at a time picked by hand. script.json gives each line its
"shots": [take, event, nth, seconds from it, share of the line, speed, zoom]; an empty event counts from the take's
start. A line runs as long as its voice clip (tools/guide/voice.py) plus "wait" before it and "after" behind it.
OUT (tools/guide/out) gets letsplay-1080p.mp4, letsplay.mp4 (720p, under the website's 25 MB), letsplay.jpg (the
poster), letsplay.vtt and sheet.jpg (a frame every 4 s, to look at). --draft cuts it small and fast."""
import json, os, re, subprocess, sys
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw, ImageFont

here = Path(__file__).parent; root = here.parents[1]
DRAFT = "--draft" in sys.argv; argv = [a for a in sys.argv[1:] if not a.startswith("--")]
foot = Path(argv[0]); out = Path(argv[1]) if len(argv) > 1 else here / "out"; tmp = out / "cut"; tmp.mkdir(parents=True, exist_ok=True)
W, H = (960, 540) if DRAFT else (1920, 1080)
FPS, RATE = 30, 48000; HOP = RATE // FPS
NIGHT, PAPER, RED, GOLD = (12, 13, 16), (243, 241, 236), (224, 54, 44), (232, 178, 26)  # site/css/brand.css
script = json.loads(Path(os.environ.get("GUIDE_SCRIPT", here / "script.json")).read_text())  # another script, to try a cut out


def ff(*a, feed=None, grab=False):
    r = subprocess.run(["ffmpeg", "-v", "error", "-y", *map(str, a)], input=feed, capture_output=grab, check=True)
    return r.stdout if grab else None


def seconds(path):
    return float(subprocess.run(["ffprobe", "-v", "error", "-show_entries", "format=duration", "-of", "csv=p=0", str(path)], capture_output=True, text=True, check=True).stdout)


# --- The takes and what happened in them ---
films = {p.stem: p for p in sorted(foot.rglob("*.mp4")) if p.with_suffix(".log").exists() and tmp not in p.parents}
marks = {}
for name, p in films.items():
    for m in re.finditer(r"^MARK (\S+) (\d+)", p.with_suffix(".log").read_text(errors="replace"), re.M):
        marks.setdefault(name, {}).setdefault(m[1], []).append(int(m[2]) / FPS)
if "--marks" in sys.argv:  # what there is to cut on
    for name in films:
        print(f"{name}: {seconds(films[name]):.0f} s")
        for ev, ts in sorted(marks.get(name, {}).items(), key=lambda kv: kv[1][0]):
            print(f"  {ev:18s} {len(ts):3d}  " + " ".join(f"{t:.1f}" for t in ts[:14]) + (" ..." if len(ts) > 14 else ""))
    sys.exit()

# --- Every line: how long it runs and which pieces of film it gets ---
lines, segs, clock = [], [], 0
for line in script:
    voice = here / "voice" / f"{line['id']}.mp3"; said = seconds(voice)
    wait, after = line.get("wait", .15), line.get("after", .5)
    n = round((wait + said + after) * FPS); shots = line["shots"]; whole = sum(s[4] if len(s) > 4 else 1 for s in shots); left = n
    for k, s in enumerate(shots):
        take, ev, nth, off = s[:4]; speed = s[5] if len(s) > 5 else 1; zoom = s[6] if len(s) > 6 else None
        frames = left if k == len(shots) - 1 else round(n * (s[4] if len(s) > 4 else 1) / whole); left -= frames
        if take not in films: sys.exit(f"{line['id']}: no take {take} in {foot}")
        if ev and (ev not in marks.get(take, {}) or len(marks[take][ev]) <= (nth if nth >= 0 else -nth - 1)): sys.exit(f"{line['id']}: {take} has no {ev} #{nth}")
        at = max(0.0, (marks[take][ev][nth] if ev else 0.0) + off)
        if at + frames / FPS * speed > seconds(films[take]) + .5: sys.exit(f"{line['id']}: {take} ends before {at + frames / FPS * speed:.1f} s")
        segs.append(dict(take=take, at=at, frames=frames, speed=speed, zoom=zoom, gain=line.get("game", .5)))
    lines.append(dict(line, start=clock, wait=wait, said=said, frames=n, voice=voice)); clock += n
END = round(3.0 * FPS); total = clock + END
print(f"{len(lines)} lines, {len(segs)} shots, {total / FPS:.1f} s")


# --- Film: each shot cut to the frame, then joined ---
def cut(i, s):
    path = tmp / f"{i:03d}.mp4"; vf = []
    if s["speed"] != 1: vf.append(f"setpts=PTS/{s['speed']}")
    vf.append(f"fps={FPS}")
    if s["zoom"]:  # [centre x, centre y, times]: a push in on what she is talking about
        cx, cy, z = s["zoom"]; vf.append(f"crop=iw/{z}:ih/{z}:(iw-iw/{z})*{cx}:(ih-ih/{z})*{cy}")
    vf += [f"scale={W}:{H}:flags=lanczos", "tpad=stop_mode=clone:stop_duration=20"]
    ff("-ss", f"{s['at']:.3f}", "-i", films[s["take"]], "-an", "-vf", ",".join(vf), "-frames:v", s["frames"], "-c:v", "libx264", "-preset", "veryfast",
       "-crf", 24 if DRAFT else 13, "-pix_fmt", "yuv420p", path)
    return path


def heard(s):
    """The game's own sound for a shot, to the sample."""
    n = s["frames"] * HOP; tempo = []
    if s["speed"] != 1: tempo = ["-af", f"atempo={s['speed']}"]
    raw = ff("-ss", f"{s['at']:.3f}", "-t", f"{s['frames'] / FPS * s['speed'] + .2:.3f}", "-i", films[s["take"]], "-vn", *tempo, "-f", "f32le", "-ac", "2", "-ar", RATE, "-", grab=True)
    a = np.frombuffer(raw, np.float32).reshape(-1, 2)[:n]
    a = np.vstack([a, np.zeros((n - len(a), 2), np.float32)]) * s["gain"]
    edge = min(RATE // 100, n // 2); ramp = np.linspace(0, 1, edge, dtype=np.float32)[:, None]  # no click at a cut
    a[:edge] *= ramp; a[-edge:] *= ramp[::-1]
    return a


card = Image.new("RGB", (W, H), NIGHT)
logo = Image.open(root / "brand/logo.png").convert("RGBA"); lw = round(W * .34); logo = logo.resize((lw, round(lw * logo.height / logo.width)), Image.LANCZOS)
card.paste(logo, ((W - lw) // 2, round(H * .30)), logo)
plain_font = lambda size, bold=True: ImageFont.truetype("/System/Library/Fonts/Helvetica.ttc", size, index=1 if bold else 0)
d = ImageDraw.Draw(card); url = "crimecouver.jaybulb.com"; uf = plain_font(round(H * .036), False)
d.text(((W - d.textlength(url, font=uf)) / 2, round(H * .30) + logo.height + round(H * .06)), url, font=uf, fill=(163, 166, 173))
card.save(tmp / "end.png")
parts = [cut(i, s) for i, s in enumerate(segs)]
ff("-loop", "1", "-framerate", FPS, "-i", tmp / "end.png", "-frames:v", END, "-vf", f"fade=t=in:d=0.4,format=yuv420p", "-c:v", "libx264", "-preset", "veryfast", "-crf", 24 if DRAFT else 13, tmp / "end.mp4")
(tmp / "list.txt").write_text("".join(f"file '{p.resolve()}'\n" for p in parts + [tmp / "end.mp4"]))
ff("-f", "concat", "-safe", "0", "-i", tmp / "list.txt", "-c", "copy", tmp / "film.mp4")

# --- Sound: her voice on top, the game ducking under it ---
game = np.vstack([heard(s) for s in segs] + [np.zeros((END * HOP, 2), np.float32)])
voice = np.zeros(total * HOP, np.float32)
for l in lines:
    clip = np.frombuffer(ff("-i", l["voice"], "-f", "f32le", "-ac", "1", "-ar", RATE, "-", grab=True), np.float32)
    a = (l["start"] + round(l["wait"] * FPS)) * HOP; voice[a:a + len(clip)] += clip[:len(voice) - a] * l.get("gain", 1.0)
loud = np.sqrt((voice.reshape(-1, HOP) ** 2).mean(1)); level = np.percentile(loud[loud > .005], 85) if (loud > .005).any() else 1.0
talk = np.clip(loud / level, 0, 1)  # per frame, 0 quiet to 1 speaking up: the face cam moves to it
near = np.zeros(total); hold = 0.0
for f in range(total):  # the game stays down through the gaps between her words, and comes back after about a second
    hold = 1.0 if talk[f] > .12 else max(0.0, hold - 1 / (FPS * .9)); near[f] = hold
near = np.convolve(near, np.ones(7) / 7, "same")
duck = np.interp(np.arange(total * HOP), np.arange(total) * HOP + HOP / 2, 1 - .7 * near).astype(np.float32)
mix = game * duck[:, None] + voice[:, None] * 1.25
mix[-END * HOP:] *= np.linspace(1, 0, END * HOP, dtype=np.float32)[:, None] ** 2
mix = np.tanh(mix * 1.1) / np.tanh(1.1)  # peaks rounded off, never clipped
ff("-f", "f32le", "-ac", "2", "-ar", RATE, "-i", "-", tmp / "sound.wav", feed=mix.astype(np.float32).tobytes())


# --- Captions: the words as they go on screen, a short line at a time ---
def phrases(text):
    """Tags out, cut at the stops, and never longer than one line."""
    parts = [p.strip() for p in re.split(r"(?<=[.!?,])\s+", re.sub(r"\[[^\]]*\]\s*", "", text)) if p.strip()]
    rows = []
    for p in parts:
        if rows and len(rows[-1]) + len(p) < 30 and rows[-1][-1] == ",":
            rows[-1] += " " + p
            continue
        words, n = p.split(), -(-len(p) // 34)
        while words:  # long ones break into even pieces
            want, piece = len(" ".join(words)) / max(1, n), words.pop(0)
            while words and len(piece) + 1 + len(words[0]) <= max(want + 3, 14):
                piece += " " + words.pop(0)
            rows.append(piece)
            n -= 1
    return rows


cues = []  # (first frame, last frame, words)
for l in lines:
    rows = phrases(l["say"]); size = np.array([len(r) + 6 for r in rows], float); edge = np.concatenate([[0], np.cumsum(size) / size.sum()])
    a = l["start"] + l["wait"] * FPS
    for k, r in enumerate(rows):
        cues.append((round(a + edge[k] * l["said"] * FPS), round(a + edge[k + 1] * l["said"] * FPS) + (4 if k == len(rows) - 1 else 0), r))
stamp = lambda f: "%02d:%02d:%06.3f" % (f / FPS // 3600, f / FPS // 60 % 60, f / FPS % 60)
(out / "letsplay.vtt").write_text("WEBVTT\n\n" + "".join(f"{stamp(a)} --> {stamp(b)}\n{r}\n\n" for a, b, r in cues))

# --- The band along the bottom: captions in the middle, Sarah's cam on the right ---
BH = round(H * .34); M = round(H * .033); CS = round(H * .24); R = round(CS * .1)
cap_font = plain_font(round(H * .037)); tag_font = ImageFont.truetype(str(root / "site/fonts/anton.woff2"), round(H * .026))
face = Image.open(root / "site/img/crew-sarah.jpg").convert("RGB").crop((95, 55, 505, 465))
shape = Image.new("L", (CS, CS), 0); ImageDraw.Draw(shape).rounded_rectangle((0, 0, CS - 1, CS - 1), R, fill=255)
STEPS = 12
cams = []
for k in range(STEPS + 1):  # the same picture a little closer and a little higher the louder she is: a face cam that nods along
    e = k / STEPS; size = round(CS * (1.04 + .07 * e)); big = face.resize((size, size), Image.LANCZOS)
    x = (size - CS) // 2; y = min(size - CS, round((size - CS) * .5 + CS * .035 * e))
    cam = Image.new("RGBA", (CS, CS)); cam.paste(big.crop((x, y, x + CS, y + CS)), (0, 0)); cam.putalpha(shape)
    ring = tuple(round(PAPER[c] + (GOLD[c] - PAPER[c]) * e) for c in range(3))
    dr = ImageDraw.Draw(cam); wide = max(3, round(H * .0045)); dr.rounded_rectangle((0, 0, CS - 1, CS - 1), R, outline=ring + (255,), width=wide)
    tw = round(dr.textlength("SARAH", font=tag_font)); th = round(H * .036); pad = round(H * .011)
    dr.rounded_rectangle((wide + pad // 2, CS - wide - pad // 2 - th, wide + pad // 2 + tw + pad * 2, CS - wide - pad // 2), round(th * .28), fill=NIGHT + (235,))
    dr.text((wide + pad // 2 + pad, CS - wide - pad // 2 - th / 2), "SARAH", font=tag_font, fill=PAPER + (255,), anchor="lm")
    cams.append(cam)
caps = {}


def caption(words):
    if words not in caps:
        probe = ImageDraw.Draw(Image.new("L", (8, 8))); tw = round(probe.textlength(words, font=cap_font)); px, th = round(H * .02), round(H * .058)
        pill = Image.new("RGBA", (tw + px * 2, th)); dr = ImageDraw.Draw(pill)
        dr.rounded_rectangle((0, 0, pill.width - 1, th - 1), round(th * .32), fill=NIGHT + (215,))
        dr.text((pill.width / 2, th / 2), words, font=cap_font, fill=(255, 255, 255, 255), anchor="mm")
        caps[words] = pill
    return caps[words]


smooth = np.zeros(total); e = 0.0
for f in range(total):  # up quickly on a word, down slowly after it
    e = talk[f] if talk[f] > e else e + (talk[f] - e) * .35; smooth[f] = e
empty = Image.new("RGBA", (W, BH)).tobytes(); said_at = {f: r for a, b, r in cues for f in range(a, b)}


def band():
    for f in range(total):
        if f >= clock: yield empty; continue
        img = Image.new("RGBA", (W, BH)); words = said_at.get(f)
        img.alpha_composite(cams[round(float(smooth[f]) * STEPS)], (W - CS - M, BH - CS - M))
        if words:
            pill = caption(words); img.alpha_composite(pill, ((W - pill.width) // 2, BH - M - pill.height))
        yield img.tobytes()


# --- One pass: the film, the band over it, the sound ---
big = out / ("letsplay-draft.mp4" if DRAFT else "letsplay-1080p.mp4")
enc = subprocess.Popen(["ffmpeg", "-v", "error", "-y", "-i", str(tmp / "film.mp4"), "-f", "rawvideo", "-pix_fmt", "rgba", "-s", f"{W}x{BH}", "-r", str(FPS), "-i", "-", "-i", str(tmp / "sound.wav"),
                        "-filter_complex", f"[0:v][1:v]overlay=0:{H - BH}:format=auto,format=yuv420p[v];[2:a]loudnorm=I=-15:TP=-1.5[a]", "-map", "[v]", "-map", "[a]",
                        "-c:v", "libx264", "-preset", "veryfast" if DRAFT else "medium", "-crf", "26" if DRAFT else "19", "-c:a", "aac", "-b:a", "192k", "-ar", "48000", "-movflags", "+faststart", str(big)], stdin=subprocess.PIPE)
for frame in band(): enc.stdin.write(frame)
enc.stdin.close()
if enc.wait(): sys.exit("the last pass failed")
rows = -(-(total // (4 * FPS) + 1) // 6)
ff("-i", big, "-vf", f"fps=1/4,scale=480:-1,tile=6x{rows}", "-frames:v", "1", "-q:v", "4", out / "sheet.jpg")
hello = next((l for l in lines if l["id"] == "hello"), lines[0])
ff("-ss", f"{(hello['start'] + hello['frames'] * .5) / FPS:.2f}", "-i", big, "-frames:v", "1", "-vf", "scale=1280:-2", "-q:v", "3", out / "letsplay.jpg")
if not DRAFT:  # the website's copy: 720p, and under the 25 MB a file may be there
    rate = int(min(2_000_000, 23.0e6 * 8 / (total / FPS) - 100_000))
    ff("-i", big, "-vf", "scale=1280:-2:flags=lanczos", "-c:v", "libx264", "-preset", "slow", "-b:v", rate, "-maxrate", int(rate * 2.2), "-bufsize", int(rate * 4.4), "-pix_fmt", "yuv420p",
       "-c:a", "aac", "-b:a", "96k", "-movflags", "+faststart", out / "letsplay.mp4")
    size = (out / "letsplay.mp4").stat().st_size; print(f"letsplay.mp4 {size / 1e6:.1f} MB")
    if size > 25_000_000: sys.exit("letsplay.mp4 is over the website's 25 MB")
print(f"LETSPLAY DONE {total / FPS:.1f} s -> {big}")
