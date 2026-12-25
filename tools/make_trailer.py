#!/usr/bin/env python3
"""Cut the trailer from recorded gameplay: one or two words at a time, hard cuts on the beat, black gaps (docs/design/trailer.md).

  python3 tools/make_trailer.py <footage dir> [out.mp4] [anton.ttf] [--have]

The footage dir holds <name>.mp4 (or .avi) and <name>.log for the takes in .github/workflows/reel.yml (flyover to Brookswood in its clip list). The logs carry
"MARK <event> <frame>" lines, so each shot is placed on an event, not by hand. The font is the landing page's own Anton
(site/fonts/anton.woff2 unpacked to a .ttf). The score is godot/assets/audio/music_*.ogg with the game sound under it.
"""
import os, re, subprocess, sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
AUD = os.path.join(ROOT, "godot/assets/audio")
HAVE = "--have" in sys.argv; sys.argv = [x for x in sys.argv if x != "--have"]
F = sys.argv[1]
OUT = sys.argv[2] if len(sys.argv) > 2 else os.path.join(ROOT, "site/trailer.mp4")
FONT = sys.argv[3] if len(sys.argv) > 3 else os.path.join(F, "anton.ttf")
LIGHT = "/System/Library/Fonts/Helvetica.ttc"
TMP = os.path.join(F, "cut"); os.makedirs(TMP, exist_ok=True)
FPS = 30; RED = "0xe2362c"; INK = "0x0c0d11"
SLOW, FAST = 60 / 90, 60 / 120   # one beat of the cruise cue and of the chase cue, in seconds

# A shot: (source, event, nth, offset s, beats, look, words). source None = black. look: full, inset, doors (black opens onto it).
# A word: (beat it lands on, text, style, x, y): big = Anton, red = Anton in red, small = Helvetica. x, y are the centre, 0 to 1.
ACT1 = [(None, "", 0, 0, 1, "", [(0, "This is", "small", .5, .5)]),
        ("flyover", "title", 0, 3.0, 4, "doors", [(1, "VANCOUVER", "big", .5, .5)]),
        ("Ben", "step_drive_to", 1, -14.2, 2, "full", [(0, "where", "small", .3, .36), (1, "RENT", "big", .5, .36)]),
        (None, "", 0, 0, 1, "", [(0, "costs more than", "small", .5, .5)]),
        ("crash", "boom", 0, -0.3, 3, "full", [(0, "CRIME.", "red", .5, .82)]),
        (None, "", 0, 0, 2, "", [(0, "So one family", "small", .5, .44), (1, "went into business.", "small", .5, .54)])]
ACT2 = [("card-Joshua", "card", 0, 2.5, 3, "full", [(0, "JOSHUA", "big", .5, .79)]),
        ("card-Ben", "card", 0, 2.5, 3, "full", [(0, "BEN", "big", .5, .79)]),
        ("card-Dad", "card", 0, 2.5, 3, "full", [(0, "DAD", "big", .5, .79)]),
        ("card-Sarah", "card", 0, 2.5, 3, "full", [(0, "SARAH", "big", .5, .79)]),
        (None, "", 0, 0, 1, "", [(0, "You can", "small", .5, .5)]),
        ("Joshua", "step_drive_to", 0, 25.0, 2, "full", [(0, "DRIVE", "big", .5, .82)]),
        ("Joshua", "kill_thief", 0, -0.9, 2, "full", [(0, "FIGHT", "big", .5, .84)]),
        ("Expo", "step_foot_chase", 0, 3.2, 3, "full", [(0, "RUN", "big", .5, .84)]),
        ("crash", "crash", 0, -0.8, 2, "full", [(0, "CRASH", "red", .5, .82)]),
        ("Expo", "train", 0, 19.8, 4, "full", [(0, "race", "small", .5, .70), (1, "THE SKYTRAIN", "big", .5, .84)]),
        ("Boat", "step_drive_to", 1, 5.4, 4, "full", [(0, "or take", "small", .5, .12), (1, "THE BOAT", "big", .5, .24)]),
        ("Brookswood", "start_Brian", 0, 56.3, 4, "full", [(0, "all the way to", "small", .5, .13), (1, "BROOKSWOOD", "big", .5, .25)]),
        ("Brookswood", "start_Brian", 0, 79.0, 2, "full", [])]
ACT3 = [(None, "", 0, 0, 2, "", [(0, "until", "small", .5, .5)]),
        ("police", "police", 0, 2.0, 3, "doors", [(1, "THE COPS", "big", .5, .5)]),
        ("police", "shot_at", 0, -0.5, 2, "full", []), ("police", "roadblock", 0, 1.0, 2, "full", []),
        ("Joshua", "step_chase", 0, 1.0, 2, "full", []), ("Sarah", "step_chase", 0, 2.0, 2, "full", []), ("Brian", "ram", 0, -0.8, 2, "full", []),
        ("police", "crash", 0, -0.6, 1, "full", []), ("Sarah", "step_kill", 0, 1.5, 1, "full", []), ("Joshua", "kill_thief", 0, -1.0, 1, "full", []),
        ("crash", "boom", 1, -0.4, 1, "full", []), ("Brian", "step_chase", 0, 2.0, 1, "full", []),
        ("police", "shot_at", 3, -0.5, 1, "full", []), ("Joshua", "ram", 0, -0.6, 1, "full", []),
        ("police", "canucked", 0, -0.6, 3, "full", [])]
END = [(None, "", 0, 0, 2, "", [(0, "Mom says", "small", .5, .5)]),
       (None, "", 0, 0, 3, "", [(0, "DINNER'S", "big", .5, .36), (1, "AT SIX.", "red", .5, .62)]),
       ("flyover", "title", 0, 14.0, 7, "doors", [(1, "VANCOUVER VICE", "big", .5, .44), (3, "Free. Mac, Windows, Linux or your browser.", "small", .5, .62),
                                                  (4, "vancouvervice.jaybulb.com", "small", .5, .70)])]

def sh(*a):
    r = subprocess.run(a, stdout=subprocess.DEVNULL, stderr=subprocess.PIPE, text=True)
    if r.returncode: raise SystemExit(f"exit {r.returncode}: " + " ".join(a)[:900] + "\n" + r.stderr[-1500:])

def take(src):
    for x in (".mp4", ".avi"):
        if os.path.exists(os.path.join(F, src + x)): return os.path.join(F, src + x)

def marks(src):
    out = {}; p = os.path.join(F, src + ".log")
    if os.path.exists(p):
        for m in re.finditer(r"^MARK (\S+) (\d+)", open(p).read(), re.M): out.setdefault(m.group(1), []).append(int(m.group(2)) / FPS)
    return out

if HAVE:  # a first cut from the takes that are in: a line whose take is missing borrows another shot, the rest are dropped
    SPARE = {("Ben", "step_drive_to"): ("Joshua", "start_Joshua", 0, 7.0), ("crash", "boom"): ("Joshua", "boom", 0, -0.7)}
    for act in (ACT1, ACT2, ACT3, END):
        act[:] = [SPARE[s[:2]] + s[4:] if s[0] and not take(s[0]) and s[:2] in SPARE and s[6] else s for s in act if not s[0] or take(s[0]) or (s[:2] in SPARE and s[6])]
    if not take("police"): ACT3.pop(0)  # "until" leads into the cops

def length(path):
    r = subprocess.run(["ffprobe", "-v", "error", "-show_entries", "format=duration", "-of", "csv=p=0", path], capture_output=True, text=True)
    return float(r.stdout.strip() or 0)

SRC = sorted({s[0] for s in ACT1 + ACT2 + ACT3 + END if s[0]}); M = {s: marks(s) for s in SRC}; USED = {}; clips = []

def frame_ok(path, t):
    """How well a 32x18 grey frame at t reads: a wall or a black screen has little spread, night mush is dark. 1.0 and up is fine."""
    px = subprocess.run(["ffmpeg", "-v", "error", "-ss", f"{t:.2f}", "-i", path, "-frames:v", "1", "-vf", "scale=32:18,format=gray", "-f", "rawvideo", "-"], capture_output=True).stdout
    if len(px) < 576: return 0.0
    sd = lambda v: (sum((x - sum(v) / len(v)) ** 2 for x in v) / len(v)) ** 0.5
    return min(sum(px) / len(px) / 45.0, sd(px) / 22.0, sd(px[:288]) / 14.0)

def pick(path, src, t0, dur):
    """Nudge a shot off dark frames, walls, camera changes and moments already used; best of a few nearby starts."""
    best, score = t0, -1.0
    for d in [0.0, -1.5, 1.5, -3.0, 3.0, -5.0, 5.0, -8.0, 8.0, -12.0, 12.0, -18.0, 18.0]:
        t = max(0.0 if src == "flyover" else 6.0, min(t0 + d, length(path) - dur - 0.1))  # the first 6 s are the loading cards
        for c in M[src].get("cam", []):  # --cine takes change angle every 7 s: never cut across a change
            if t < c < t + dur: t = c + 0.05 if c - t < dur / 2 else c - dur - 0.05
        if any(a < t + dur and t < b for a, b in USED.get(src, [])): continue
        sc = min(frame_ok(path, t + 0.1), frame_ok(path, t + dur / 2), frame_ok(path, t + dur - 0.1)) - abs(d) * 0.02
        if sc > score: best, score = t, sc
        if sc >= 1.0: break
    USED.setdefault(src, []).append((best - 0.5, best + dur + 0.5)); return best, score

def words(ws, beat):
    out = ""
    for k, (at, text, style, x, y) in enumerate(ws):
        f = os.path.join(TMP, f"w{abs(hash((text, style))) % 10**9}.txt"); open(f, "w").write(text)
        font, size, col = (LIGHT, 44, "white") if style == "small" else (FONT, 176 if y < .8 else 84, "white" if style == "big" else RED)
        if len(text) > 12 and style != "small": size = 150
        if len(text) > 30: size = 30
        out += (f",drawtext=fontfile={font}:textfile={f}:fontcolor={col}:fontsize={size}:shadowcolor=black@0.45:shadowx=0:shadowy={max(2, size // 40)}"
                f":x=w*{x}-tw/2:y=h*{y}-th/2:enable='gte(t,{at * beat:.3f})'")
    return out

def shot(i, s, beat):
    src, ev, nth, off, beats, look, ws = s; dur = beats * beat; out = os.path.join(TMP, f"{i:02d}.mp4")
    enc = ["-t", f"{dur:.3f}", "-r", str(FPS), "-ac", "2", "-ar", "44100", "-c:v", "libx264", "-preset", "veryfast", "-crf", "17", "-pix_fmt", "yuv420p", "-c:a", "aac", out]
    black = f"color=c={INK}:s=1280x720:r={FPS}:d={dur:.3f}"; path = take(src) if src else None
    if src and not path: print(f"shot {i:02d} {src}: no footage, left black")
    if not path:
        sh("ffmpeg", "-y", "-f", "lavfi", "-i", black, "-f", "lavfi", "-t", f"{dur:.3f}", "-i", "anullsrc=r=44100:cl=stereo", "-vf", "null" + words(ws, beat), *enc); clips.append(out); return
    ts = M[src].get(ev, []); t0, sc = pick(path, src, (ts[min(nth, len(ts) - 1)] if ts else 20.0) + off, dur)
    print(f"shot {i:02d} {src} {ev}{'' if ts else ' (no mark)'} at {t0:.1f}s, look {sc:.2f}")
    base = "scale=1280:720,setsar=1,fps=30" + (",eq=brightness=-0.03" if ws and look != "inset" else "")  # words over a picture need it a shade darker
    if look == "inset": g = f"[0:v]scale=880:496,setsar=1,fps=30[v];[1:v][v]overlay=(W-w)/2:64:shortest=1{words(ws, beat)}[o]"
    elif look == "doors": g = (f"[0:v]{base}[v];[1:v]crop=640:720:0:0,split[l][r];[v][l]overlay=x='-640*min(1,(t/{beat:.3f})*(t/{beat:.3f}))':y=0[a];"
                               f"[a][r]overlay=x='640+640*min(1,(t/{beat:.3f})*(t/{beat:.3f}))':y=0{words(ws, beat)}[o]")
    else: g = f"[0:v]{base}{words(ws, beat)}[o]"
    sh("ffmpeg", "-y", "-ss", f"{t0:.3f}", "-t", f"{dur:.3f}", "-i", path, "-f", "lavfi", "-i", black, "-filter_complex", g, "-map", "[o]", "-map", "0:a?",
       "-af", f"volume={0 if src == 'flyover' else 1},aresample=44100,apad", *enc); clips.append(out)

i = 0
for act, beat in ((ACT1, SLOW), (ACT2, FAST), (ACT3, FAST), (END, SLOW)):
    for s in act: shot(i, s, beat); i += 1
a1, a2, a3, a4 = (sum(s[4] for s in a) * b for a, b in ((ACT1, SLOW), (ACT2, FAST), (ACT3, FAST), (END, SLOW)))
lst = os.path.join(TMP, "list.txt"); open(lst, "w").write("".join(f"file '{c}'\n" for c in clips))
video = os.path.join(TMP, "video.mp4"); sh("ffmpeg", "-y", "-f", "concat", "-safe", "0", "-i", lst, "-c", "copy", video)

# The score: the cruise cue, the first chase stem under the crew, every stem for the cops, silence for Mom, the cruise cue home.
a = lambda n: os.path.join(AUD, f"music_{n}.ogg"); quiet = END[0][4] * SLOW  # Mom talks, the music stops
fc = (f"[0:a]atrim=0:{a1:.3f},afade=t=in:d=0.4[c];[1:a]aloop=loop=-1:size=2e6,atrim=0:{a2 + a3:.3f}[s1];"
      f"[2:a]aloop=loop=-1:size=2e6,atrim=0:{a2 + a3:.3f},volume=0:enable='lt(t,{a2 / 2:.3f})'[s2];"
      f"[3:a]aloop=loop=-1:size=2e6,atrim=0:{a2 + a3:.3f},volume=0:enable='lt(t,{a2:.3f})'[s3];"
      f"[s1][s2][s3]amix=inputs=3:normalize=0,afade=t=out:st={a2 + a3 - 0.08:.3f}:d=0.08[h];anullsrc=r=44100:cl=stereo,atrim=0:{quiet:.3f}[z];"
      f"[4:a]atrim=0:{a4 - quiet:.3f},afade=t=out:st={a4 - quiet - 1.5:.3f}:d=1.5[e];[c][h][z][e]concat=n=4:v=0:a=1[out]")
music = os.path.join(TMP, "music.wav")
sh("ffmpeg", "-y", "-i", a("cruise"), "-i", a("chase_1"), "-i", a("chase_2"), "-i", a("chase_3"), "-i", a("cruise"), "-filter_complex", fc, "-map", "[out]", "-ar", "44100", music)
sh("ffmpeg", "-y", "-i", video, "-i", music, "-filter_complex", "[0:a]volume=0.45[g];[1:a]volume=0.9[mu];[mu][g]amix=inputs=2:duration=longest:normalize=0,alimiter=limit=0.95[a]",
   "-map", "0:v", "-map", "[a]", "-c:v", "libx264", "-preset", "slow", "-crf", "23", "-maxrate", "2.4M", "-bufsize", "4.8M", "-pix_fmt", "yuv420p", "-movflags", "+faststart",
   "-c:a", "aac", "-b:a", "128k", "-shortest", OUT)
print(f"{OUT}: {length(OUT):.1f} s, {os.path.getsize(OUT) / 1e6:.1f} MB, {len(clips)} shots")
