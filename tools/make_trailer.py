#!/usr/bin/env python3
"""Cut the 90 s trailer from recorded gameplay (see docs/design/trailer.md).

  python3 tools/make_trailer.py <footage dir> [out.mp4]

The footage dir holds <name>.avi and <name>.log for flyover, Joshua, Brian, Ben, crash, police, Expo, Boat and Finale, recorded with
GodotQA and --write-movie. The logs carry "MARK <event> <frame>" lines, so each shot is placed on an event, not by
hand. The score is built from godot/assets/audio/music_*.ogg, with the game sound mixed in under it.
"""
import os, re, subprocess, sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
AUD = os.path.join(ROOT, "godot/assets/audio")
ART = os.path.join(ROOT, "godot/assets/art/key-art.png")
FONT = "/System/Library/Fonts/Supplemental/Impact.ttf"
FPS = 30.0
F = sys.argv[1]
OUT = sys.argv[2] if len(sys.argv) > 2 else os.path.join(ROOT, "site/trailer.mp4")
TMP = os.path.join(F, "cut"); os.makedirs(TMP, exist_ok=True)

CRUISE, MISSION, CHASE = 60 / 90 * 4, 60 / 100 * 4, 60 / 120 * 4   # one bar of each cue, in seconds

# (source, event, nth occurrence, offset s, length in bars, card text). event None = offset from the start.
ACT1 = [("flyover", "title", 0, 3.0, 2, ""), ("Ben", "step_drive_to", 0, 6.0, 1, "VANCOUVER."),
        ("Joshua", "step_drive_to", 0, 25.0, 1, ""), ("Brian", "step_drive_to", 0, 4.0, 1, "RENT IS DUE."),
        ("police", "start_Joshua", 0, 14.0, 1, ""), ("flyover", "title", 0, 14.0, 1, "")]
ACT2 = [("Joshua", "start_Joshua", 0, 1.5, 1, "JOSHUA"), ("Joshua", "step_kill", 0, 1.0, 2, ""),
        ("Expo", "train", 0, 3.0, 1, ""),
        ("Brian", "step_kill", 0, 0.5, 2, "BRIAN"), ("Brian", "step_chase", 0, 2.0, 1, ""),
        ("Ben", "start_Ben", 0, 1.0, 1, "BEN"), ("Ben", "step_hold", 0, 1.0, 2, ""), ("Boat", "step_drive_to", 1, 6.0, 1, "")]
ACT3 = [("police", "police", 0, 2.0, 1, ""), ("police", "shot_at", 0, -0.5, 1, ""), ("police", "roadblock", 0, 1.0, 1, ""),
        ("Joshua", "step_chase", 0, 1.0, 1, ""), ("Expo", "step_foot_chase", 0, 0.5, 1, ""), ("Brian", "ram", 0, -0.8, 1, ""),
        ("crash", "crash", 0, -0.8, 1, ""), ("crash", "boom", 0, -0.4, 1.5, ""), ("Joshua", "kill_thief", 0, -1.2, 1, ""),
        ("Finale", "step_ride", 0, 6.0, 1, ""), ("Finale", "kill_thief", 0, -1.2, 1, ""), ("police", "canucked", 0, -0.6, 1.5, ""),
        ("crash", "boom", 1, -0.4, 1, ""), ("police", "crash", 0, -0.6, 1, ""), ("Joshua", "passed", 0, -3.0, 1.5, ""),
        ("Ben", "passed", 0, 0.3, 1, ""), ("Brian", "passed", 0, 0.3, 1, "")]

def sh(*a): subprocess.run(a, check=True, stdout=subprocess.DEVNULL, stderr=subprocess.PIPE)

def marks(src):
    out = {}
    try:
        for m in re.finditer(r"^MARK (\S+) (\d+)", open(os.path.join(F, src + ".log")).read(), re.M):
            out.setdefault(m.group(1), []).append(int(m.group(2)) / FPS)
    except FileNotFoundError: pass
    return out

M = {s: marks(s) for s in ["flyover", "Joshua", "Brian", "Ben", "crash", "police", "Expo", "Boat", "Finale"]}

def length(path):
    r = subprocess.run(["ffprobe", "-v", "error", "-show_entries", "format=duration", "-of", "csv=p=0", path], capture_output=True, text=True)
    return float(r.stdout.strip() or 0)

def card(text, big=False):
    if not text: return ""
    size = 150 if big else 96
    t = text.replace(":", r"\:").replace("'", "")
    return (f",drawtext=fontfile={FONT}:text='{t}':fontsize={size}:fontcolor=white:borderw=6:bordercolor=black@0.85"
            f":x=(w-tw)/2:y=h*0.68-th/2:alpha='min(1,t*4)'")

clips = []
USED = {}  # source -> [(t0, t1)] windows already cut, so no angle shows twice

def frame_ok(path, t):
    """Mean and spread of a 32x18 grey frame at t: a wall or a black screen has little spread, night mush is dark."""
    r = subprocess.run(["ffmpeg", "-v", "error", "-ss", f"{t:.2f}", "-i", path, "-frames:v", "1", "-vf", "scale=32:18,format=gray",
                        "-f", "rawvideo", "-"], capture_output=True)
    px = r.stdout
    if len(px) < 32 * 18: return 0.0
    mean = sum(px) / len(px); sd = (sum((v - mean) ** 2 for v in px) / len(px)) ** 0.5
    top = px[: len(px) // 2]; tm = sum(top) / len(top); tsd = (sum((v - tm) ** 2 for v in top) / len(top)) ** 0.5
    return min(mean / 45.0, sd / 22.0, tsd / 14.0)  # a flat top half is a wall filling the frame  # 1.0 and up reads fine on a phone; under that it's dark or flat

def pick(path, src, t0, dur):
    """Nudge a shot off dark frames, walls, camera changes and windows already used; best of a few nearby starts."""
    best, score = t0, -1.0
    for d in [0.0, -1.5, 1.5, -3.0, 3.0, -5.0, 5.0, -8.0, 8.0, -12.0, 12.0, -18.0, 18.0, -26.0, 26.0]:
        t = max(0.0 if src == "flyover" else 6.0, min(t0 + d, length(path) - dur - 0.1))  # the first 6 s are the loading cards
        for c in M.get(src, {}).get("cam", []):  # --cine takes change angle every 7 s: never cut across a change
            if t < c < t + dur: t = c + 0.05 if c - t < dur / 2 else c - dur - 0.05
        if any(a < t + dur and t < b for a, b in USED.get(src, [])): continue
        sc = min(frame_ok(path, t + 0.1), frame_ok(path, t + dur / 2), frame_ok(path, t + dur - 0.1)) - abs(d) * 0.02
        if sc > score: best, score = t, sc
        if sc >= 1.0: break
    USED.setdefault(src, []).append((best - 1.0, best + dur + 1.0))
    return best, score

# A 5.0 take that wasn't filmed this round falls back to the shot it replaced.
FALLBACK = {("Expo", "train"): ("Joshua", "step_pickup", 0, 0.5), ("Boat", "step_drive_to"): ("Ben", "step_stars", 0, 0.5),
            ("Expo", "step_foot_chase"): ("Joshua", "ram", 0, -0.8), ("Finale", "step_ride"): ("police", "shot_at", 3, -0.5),
            ("Finale", "kill_thief"): ("Brian", "kill_thief", 0, -1.2)}

def shot(i, src, ev, nth, off, dur, text):
    if not any(os.path.exists(os.path.join(F, src + x)) for x in (".avi", ".mp4")) and (src, ev) in FALLBACK:
        src, ev, nth, off = FALLBACK[(src, ev)]
    avi = os.path.join(F, src + ".avi")
    if not os.path.exists(avi): avi = os.path.join(F, src + ".mp4")  # the Trailer footage workflow uploads mp4
    if not os.path.exists(avi): avi = os.path.join(F, "Joshua.mp4" if os.path.exists(os.path.join(F, "Joshua.mp4")) else "Joshua.avi"); ev = None
    times = M.get(src, {}).get(ev, []) if ev else [0.0]
    t0 = (times[min(nth, len(times) - 1)] if times else 20.0) + off
    t0, sc = pick(avi, src, t0, dur)
    print(f"shot {i:02d} {src} {ev} at {t0:.1f}s, look {sc:.2f}")
    out = os.path.join(TMP, f"{i:02d}.mp4")
    vol = "0" if src == "flyover" else "1"
    sh("ffmpeg", "-y", "-ss", f"{t0:.3f}", "-t", f"{dur:.3f}", "-i", avi,
       "-vf", f"scale=1280:720,fps=30,setsar=1{card(text)}", "-af", f"volume={vol},aresample=44100",
       "-ac", "2", "-c:v", "libx264", "-preset", "veryfast", "-crf", "18", "-pix_fmt", "yuv420p", "-c:a", "aac", out)
    clips.append(out)

def still(i, dur, text, art=False, sub=""):
    out = os.path.join(TMP, f"{i:02d}.mp4")
    src = ["-loop", "1", "-t", f"{dur}", "-i", ART] if art else ["-f", "lavfi", "-t", f"{dur}", "-i", "color=c=black:s=1280x720:r=30"]
    vf = "scale=1280:720,setsar=1,fps=30"
    if art: vf += f",zoompan=z='1+0.0006*on':d={int(dur * 30)}:s=1280x720:fps=30"
    if text: vf += card(text, big=True).replace("y=h*0.68", "y=h*0.42")
    if sub: vf += f",drawtext=fontfile={FONT}:text='{sub}':fontsize=40:fontcolor=white@0.9:x=(w-tw)/2:y=h*0.62"
    sh("ffmpeg", "-y", *src, "-f", "lavfi", "-t", f"{dur}", "-i", "anullsrc=r=44100:cl=stereo",
       "-vf", vf, "-c:v", "libx264", "-preset", "veryfast", "-crf", "18", "-pix_fmt", "yuv420p", "-c:a", "aac", "-shortest", out)
    clips.append(out)

i = 0
for s in ACT1: shot(i, *s[:4], s[4] * CRUISE, s[5]); i += 1
for s in ACT2: shot(i, *s[:4], s[4] * MISSION, s[5]); i += 1
for s in ACT3: shot(i, *s[:4], s[4] * CHASE, s[5]); i += 1
a1 = sum(s[4] for s in ACT1) * CRUISE; a2 = sum(s[4] for s in ACT2) * MISSION; a3 = sum(s[4] for s in ACT3) * CHASE
still(i, 1.0, ""); i += 1                                   # the hard stop
still(i, 4.5, "", art=True); i += 1                         # key art, logo and all
still(i, 4.0, "FREE", sub="Mac  /  Windows  /  Linux      vancouvervice.jaybulb.com"); i += 1

lst = os.path.join(TMP, "list.txt")
open(lst, "w").write("".join(f"file '{c}'\n" for c in clips))
video = os.path.join(TMP, "video.mp4")
sh("ffmpeg", "-y", "-f", "concat", "-safe", "0", "-i", lst, "-c", "copy", video)

# the score: cruise, then the mission loop, then the chase stems coming in a layer every 4 bars, a beat of silence,
# and the cruise loop again under the cards
a = lambda n: os.path.join(AUD, f"music_{n}.ogg")
fc = (f"[0:a]atrim=0:{a1:.3f},afade=t=in:d=0.6,afade=t=out:st={a1 - 0.3:.3f}:d=0.3[c];"
      f"[1:a]atrim=0:{a2:.3f},afade=t=out:st={a2 - 0.3:.3f}:d=0.3[m];"
      f"[2:a]aloop=loop=-1:size=2e6,atrim=0:{a3:.3f}[s1];"
      f"[3:a]aloop=loop=-1:size=2e6,atrim=0:{a3:.3f},volume=enable='lt(t,{4 * CHASE})':volume=0[s2];"
      f"[4:a]aloop=loop=-1:size=2e6,atrim=0:{a3:.3f},volume=enable='lt(t,{8 * CHASE})':volume=0[s3];"
      f"[s1][s2][s3]amix=inputs=3:normalize=0,afade=t=out:st={a3 - 0.15:.3f}:d=0.15[h];"
      f"anullsrc=r=44100:cl=stereo,atrim=0:1[z];"
      f"[5:a]atrim=0:8.5,afade=t=in:d=0.4,afade=t=out:st=7:d=1.5[e];"
      f"[c][m][h][z][e]concat=n=5:v=0:a=1[out]")
music = os.path.join(TMP, "music.wav")
sh("ffmpeg", "-y", "-i", a("cruise"), "-i", a("mission"), "-i", a("chase_1"), "-i", a("chase_2"), "-i", a("chase_3"), "-i", a("cruise"),
   "-filter_complex", fc, "-map", "[out]", "-ar", "44100", music)

sh("ffmpeg", "-y", "-i", video, "-i", music, "-filter_complex",
   "[0:a]volume=0.45[g];[1:a]volume=0.9[mu];[mu][g]amix=inputs=2:duration=longest:normalize=0,alimiter=limit=0.95[a]",
   "-map", "0:v", "-map", "[a]", "-c:v", "libx264", "-preset", "slow", "-crf", "24", "-maxrate", "1.8M", "-bufsize", "3.6M",
   "-pix_fmt", "yuv420p", "-movflags", "+faststart", "-c:a", "aac", "-b:a", "128k", "-shortest", OUT)
print(f"{OUT}: {length(OUT):.1f} s, {os.path.getsize(OUT) / 1e6:.1f} MB, {len(clips)} shots "
      f"(marks found: {', '.join(f'{k} {sum(len(v) for v in m.values())}' for k, m in M.items())})")
