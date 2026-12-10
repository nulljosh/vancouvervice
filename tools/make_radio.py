#!/usr/bin/env python3
"""Car radio for Vancouver Vice: twelve original stations, synthesized from scratch (CC0), standard library plus ffmpeg.

Every groove, progression and melody here is generated for this game from a small recipe per station (tempo, key, chords,
drums, bass, keys, lead); nothing is taken from any real song. Reuses make_music's instruments and its -16 LUFS finish.

Run: python3 tools/make_radio.py   (writes godot/assets/audio/radio_00.ogg .. radio_11.ogg and radio_tune.ogg)
"""
import math, os, random, shutil, sys, time

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import make_music as mm

SR = mm.SR
voice, mix, noise, mtof = mm.voice, mm.mix, mm.noise, mm.mtof
SAW, SQR, SIN, WARM = mm.SAW, mm.SQR, mm.SIN, mm.WARM
MINOR = [0, 2, 3, 5, 7, 8, 10]
MAJOR = [0, 2, 4, 5, 7, 9, 11]
DORIAN = [0, 2, 3, 5, 7, 9, 10]
BARS = 16

# name and kind are shown in the game (godot/scripts/audio.gd RADIO keeps the same order)
STATIONS = [
    dict(name="88.1 RAIN FM", kind="Lo-fi beats", bpm=78, swing=0.62, key=57, mode=MINOR, prog=[0, 5, 3, 4],
         drums="boombap", bass="warm", keys="rhodes", lead="soft"),
    dict(name="91.7 SEAWALL", kind="Synthwave", bpm=104, swing=0.5, key=52, mode=MINOR, prog=[0, 5, 2, 6],
         drums="four", bass="octave", keys="pad", lead="saw"),
    dict(name="94.5 THE PATTULLO", kind="Deep house", bpm=122, swing=0.54, key=53, mode=DORIAN, prog=[0, 0, 3, 3],
         drums="house", bass="dub", keys="stab", lead=None),
    dict(name="96.9 GRANVILLE STRIP", kind="Drum and bass", bpm=172, swing=0.5, key=50, mode=MINOR, prog=[0, 0, 5, 6],
         drums="dnb", bass="sub", keys="pad", lead=None),
    dict(name="99.3 FALSE CREEK", kind="Ambient", bpm=70, swing=0.5, key=60, mode=MAJOR, prog=[0, 3, 5, 4],
         drums=None, bass="warm", keys="pad", lead="soft"),
    dict(name="101.1 EXPO LINE", kind="Techno", bpm=128, swing=0.5, key=45, mode=MINOR, prog=[0, 0, 0, 1],
         drums="techno", bass="pulse", keys="arp", lead=None),
    dict(name="103.5 KITS BEACH", kind="Reggae", bpm=84, swing=0.58, key=55, mode=MAJOR, prog=[0, 3, 4, 3],
         drums="onedrop", bass="dub", keys="skank", lead="soft"),
    dict(name="105.7 GASTOWN JAZZ", kind="Jazz", bpm=112, swing=0.66, key=53, mode=DORIAN, prog=[1, 4, 0, 5],
         drums="jazz", bass="walk", keys="rhodes", lead="soft"),
    dict(name="107.3 NORTH SHORE ROCK", kind="Rock", bpm=140, swing=0.5, key=52, mode=MINOR, prog=[0, 5, 2, 6],
         drums="rock", bass="octave", keys="power", lead="saw"),
    dict(name="100.5 FRASER FUNK", kind="Funk", bpm=106, swing=0.56, key=52, mode=DORIAN, prog=[0, 0, 3, 0],
         drums="funk", bass="funk", keys="stab", lead="square"),
    dict(name="93.3 NIGHT MARKET", kind="Chiptune", bpm=150, swing=0.5, key=60, mode=MAJOR, prog=[0, 5, 3, 4],
         drums="chip", bass="octave", keys="arp", lead="square"),
    dict(name="89.9 RENT DUE", kind="Trap", bpm=140, swing=0.5, key=49, mode=MINOR, prog=[0, 5, 0, 6],
         drums="trap", bass="sub", keys="pad", lead="bell"),
]


def chord(st, deg):
    """Seventh chord on a scale degree, voiced around the key."""
    sc = st["mode"]
    return [st["key"] + sc[(deg + 2 * k) % 7] + 12 * ((deg + 2 * k) // 7) for k in range(4)]


def root(st, deg):
    return st["key"] - 24 + st["mode"][deg % 7]


def drums(s, L, R, kind, b):
    K, S, H = mm.kick, mm.snare, mm.hat
    def hit(src, st, g=1.0, pan=0.0): mix(L, R, [x * g for x in src], s.at(b, st), pan)
    if kind == "boombap":
        for st in (0, 7, 10): hit(K(48, 0.18), st, 0.9)
        for st in (4, 12): hit(S(190, 0.1), st, 0.7)
        for st in range(0, 16, 2): hit(H(), st, 0.12 if st % 4 else 0.18, 0.3)
    elif kind in ("four", "house", "techno"):
        for st in (0, 4, 8, 12): hit(K(44 if kind == "techno" else 47, 0.14), st)
        if kind != "techno" or b % 2: [hit(S(220, 0.06), st, 0.45) for st in (4, 12)]
        for st in (2, 6, 10, 14): hit(H(0.12 if kind == "house" else 0.06), st, 0.22, 0.25)
        if kind == "techno":
            for st in range(16): hit(mm.rim(2600), st, 0.08 if st % 4 else 0.0, -0.3)
    elif kind == "dnb":
        for st in (0, 10): hit(K(50, 0.12), st)
        for st in (4, 12): hit(S(240, 0.07), st, 0.8)
        if b % 2: hit(S(240, 0.05), 15, 0.35)
        for st in range(16): hit(H(0.03), st, 0.1 if st % 2 else 0.16, 0.35)
    elif kind == "onedrop":
        hit(K(46, 0.16), 8); hit(mm.rim(1700), 8, 0.7)
        for st in range(2, 16, 4): hit(H(0.04), st, 0.15, 0.3)
    elif kind == "jazz":
        for st in (0, 6, 8, 12, 14): hit(noise(int(0.4 * SR), 0.2, decay=0.25, lp=9000, hp=4000), st, 0.35, 0.4)
        for st in (4, 12): hit(H(0.06), st, 0.18, -0.2)
        if b % 4 == 3: hit(S(180, 0.12), 14, 0.25)
    elif kind == "rock":
        for st in (0, 8, 10): hit(K(50, 0.15), st)
        for st in (4, 12): hit(S(200, 0.12), st, 0.85)
        for st in range(0, 16, 2): hit(H(0.05), st, 0.2, 0.25)
        if b % 8 == 0: hit(mm.crash(), 0, 0.5, 0.3)
        if b % 4 == 3:
            for k, st in enumerate((12, 13, 14, 15)): hit(mm.tom(160 - 25 * k), st, 0.6, -0.4 + 0.25 * k)
    elif kind == "funk":
        for st in (0, 3, 10): hit(K(48, 0.13), st)
        for st in (4, 12): hit(S(210, 0.08), st, 0.75)
        for st in (7, 9): hit(S(210, 0.04), st, 0.18)
        for st in range(16): hit(H(0.03), st, 0.08 if st % 2 else 0.15, 0.3)
    elif kind == "chip":
        for st in (0, 8): hit(cached_sq_kick(), st, 0.8)
        for st in (4, 12): hit(noise(int(0.08 * SR), 0.5, decay=0.03, hp=1500), st, 0.5)
        for st in range(0, 16, 2): hit(noise(int(0.03 * SR), 0.4, decay=0.008, hp=6000), st, 0.25, 0.3)
    elif kind == "trap":
        for st in ((0, 7, 11) if b % 2 else (0, 10)): hit(K(42, 0.3), st)
        hit(S(200, 0.1), 8, 0.85)
        for st in range(0, 16, 2): hit(H(0.03), st, 0.14, 0.3)
        if b % 2:
            for k in range(6): mix(L, R, [x * 0.1 for x in H(0.02)], s.at(b, 12) + k * s.beat // 6, 0.3)


def cached_sq_kick():
    return mm.cached("sqk", lambda: voice(SQR, 0, 0.12, 0.6, attack=0.001, decay=0.05, release=0.01,
                                          glide=lambda t: 55 + 200 * math.exp(-t / 0.02)))


def bassline(s, L, R, st, kind, b, deg):
    r = root(st, deg); sc = st["mode"]
    def note(m, at, ln, amp=0.75, tab=WARM, lp=650):
        mix(L, R, mm.cached(("b", kind, m, ln, amp), lambda: voice(tab, mtof(m), s.sec(ln) * 0.92, amp, attack=0.004,
                                                                    decay=0.7, release=0.04, lp=lp)), s.at(b, at))
    if kind == "warm":
        note(r, 0, 6); note(r + 7, 10, 4, 0.55)
    elif kind == "octave":
        for k in range(8): mix(L, R, mm.pulse_bass(r + (12 if k % 2 else 0), s.sec(1.6), 0.6 if k % 2 else 0.9), s.at(b, 2 * k))
    elif kind == "pulse":
        for k in range(16): mix(L, R, mm.pulse_bass(r, s.sec(0.8), 1.0 if k % 4 == 2 else 0.35), s.at(b, k))
    elif kind == "dub":
        note(r, 0, 5, 0.85, SIN, 300); note(r, 6, 2, 0.6, SIN, 300); note(r + 7, 10, 3, 0.7, SIN, 300)
    elif kind == "sub":
        for at, ln in ((0, 7), (10, 5)):
            mix(L, R, mm.cached(("808", r, ln), lambda: voice(SIN, mtof(r - 12 if r > 40 else r), s.sec(ln), 0.95,
                                                              attack=0.002, release=0.08,
                                                              glide=lambda t, f=mtof(r - 12 if r > 40 else r): f * (1 + 0.6 * math.exp(-t / 0.03)))),
                s.at(b, at))
    elif kind == "walk":
        steps = [r, r + sc[2] - sc[0] if False else r + 3 + (1 if sc is MAJOR else 0), r + 7, r + 10]
        for k, m in enumerate(steps): note(m, 4 * k, 3, 0.7, WARM, 500)
    elif kind == "funk":
        for at, o, ln in ((0, 0, 2), (3, 12, 1), (6, 0, 1), (8, 10, 2), (11, 12, 1), (14, 7, 2)): note(r + o, at, ln, 0.8, SAW, 900)


def keys(s, L, R, st, kind, b, c):
    if kind == "rhodes":
        for at, ln, v in ([(0, 6, 0.8), (6, 3, 0.5), (10, 5, 0.7)] if b % 2 == 0 else [(2, 4, 0.55), (8, 7, 0.75)]):
            for k, m in enumerate(c): mix(L, R, mm.rhodes(m, s.sec(ln), v), s.at(b, at) + k * 35, -0.3 + 0.2 * k)
    elif kind == "pad" and b % 2 == 0:
        for m in c:
            for d, p in ((1.0, -0.6), (1.005, 0.6)):
                mix(L, R, mm.cached(("pad", m, d, s.beat), lambda: voice(SAW, mtof(m) * d, s.sec(32), 0.06, attack=0.8,
                                                                          release=0.8, lp=900)), s.at(b, 0), p)
    elif kind in ("stab", "skank"):
        hits = (2, 6, 10, 14) if kind == "skank" else (3, 10)
        for at in hits:
            for k, m in enumerate(c[:3]):
                mix(L, R, mm.cached(("stab", m), lambda: voice(SQR, mtof(m), 0.07, 0.09, attack=0.002, decay=0.06,
                                                               release=0.03, lp=2200)), s.at(b, at), -0.3 + 0.3 * k)
    elif kind == "arp":
        seq = [c[0], c[1], c[2], c[3], c[2] + 12, c[3], c[1], c[2]]
        for k in range(16):
            m = seq[k % 8] + 12
            mix(L, R, mm.cached(("arp", m), lambda: voice(SQR, mtof(m), 0.05, 0.08, attack=0.002, decay=0.08,
                                                          release=0.03, lp=2600)), s.at(b, k), 0.35 if k % 2 else -0.35)
    elif kind == "power":
        r = c[0] - 12
        for k in range(8):
            for m, p in ((r, -0.5), (r + 7, 0.5), (r + 12, 0.0)):
                mix(L, R, mm.cached(("pw", m), lambda: voice(SAW, mtof(m), s.sec(1.7), 0.09, attack=0.003, decay=0.25,
                                                             release=0.03, lp=1400)), s.at(b, 2 * k), p)


def melody(s, st, rnd):
    """A two-phrase tune in the station's scale over the second half, resting before the seam."""
    sc = st["mode"]; pent = [sc[i] for i in (0, 2, 3, 4, 6)] if sc is MINOR else [sc[i] for i in (0, 1, 2, 4, 5)]
    notes = []; motif = []
    at = 0
    while at < 28:  # a 2-bar motif in sixteenths
        ln = rnd.choice([2, 2, 3, 4, 4, 6]); deg = rnd.randrange(len(pent)); motif.append((at, deg, ln)); at += ln + rnd.choice([0, 0, 1, 2])
    for ph in range(4):   # bars 8..15, motif twice, the second time a step higher and cut short
        base = 8 + ph * 2
        for at, deg, ln in motif:
            if ph == 3 and at > 18: break
            d = deg + (1 if ph % 2 else 0)
            m = st["key"] + 12 + pent[d % len(pent)] + 12 * (d // len(pent))
            notes.append((base + at // 16, at % 16, m, ln))
    return notes


def station(i, st):
    rnd = random.Random(1000 + i)
    s = mm.Song(st["bpm"], BARS, swing=st["swing"]); L, R = s.bus(); eL, eR = s.bus()
    for b in range(BARS):
        deg = st["prog"][(b // 2) % len(st["prog"])] if st["bpm"] < 100 else st["prog"][b % len(st["prog"])]
        c = chord(st, deg)
        if st["drums"] and not (b < 2 and st["drums"] in ("trap", "techno")): drums(s, L, R, st["drums"], b)
        bassline(s, L, R, st, st["bass"], b, deg)
        keys(s, L, R, st, st["keys"], b, c)
    if st["lead"]:
        tab = {"soft": mm.ma.table([(1, 1), (3, 0.08)]), "saw": SAW, "square": SQR,
               "bell": mm.ma.table([(1, 1), (2.76 if False else 3, 0.35), (5, 0.12)])}[st["lead"]]
        ld = mm.lead(s, melody(s, st, rnd), tab, 0.16 if st["lead"] in ("saw", "square") else 0.2, glide=0.03,
                     lp=2400 if st["lead"] in ("saw", "square") else None, vib=0.01)
        mix(eL, eR, ld, 0, 0.1); mm.echo(eL, eR, s.beat * 3 // 4, 0.3, 3); mm.add(L, R, eL, eR)
    mm.glue(L, R, 1.15)
    return L, R


def tune():
    """The dial between stations: a short burst of band-limited static."""
    n = int(0.35 * SR); st = noise(n, 0.6, decay=0.12, lp=5000, hp=600)
    L = mm.buf(n); R = mm.buf(n)
    for i, x in enumerate(st): L[i] = R[i] = x
    return L, R


if __name__ == "__main__":
    t0 = time.time(); os.makedirs(mm.OUT, exist_ok=True)
    only = [int(a) for a in sys.argv[1:]] or range(len(STATIONS))
    for i in only:
        L, R = station(i, STATIONS[i]); mm.finish("radio_%02d" % i, L, R); mm.CACHE.clear()
        print("%s  %s  %.0f s" % (STATIONS[i]["name"], STATIONS[i]["kind"], time.time() - t0), flush=True)
    L, R = tune(); p = mm.to44("radio_tune", L, R, 0.5); mm.encode(p, "radio_tune", -6.0)
    shutil.rmtree(mm.TMP, ignore_errors=True)
    print("done in %.0f s" % (time.time() - t0))
