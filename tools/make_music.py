#!/usr/bin/env python3
"""Original music loops for Vancouver Vice, synthesized from scratch (CC0). Standard library only, needs ffmpeg.

Every progression, bass line and lead here was written for this game; nothing is taken from GTA or any real song.
Cues (see docs/design/music.md for when each plays):
  music_cruise.ogg         90 bpm, F minor, laid-back west-coast drive, 16 bars
  music_chase_1/2/3.ogg    120 bpm, A minor/Phrygian police-chase stems on one grid, 16 bars each:
                           1 pulse bass + ticking hats, 2 drums, 3 lead + stabs. Play all three together, fade by stars.
  music_mission.ogg        100 bpm, D minor, half-time mission tension, 16 bars
Renders at 22.05 kHz, resamples to 44.1 kHz stereo, loudness-matched to -16 LUFS (loudnorm measures, a fixed gain applies,
so the loop seam is untouched). Notes wrap past the end into the start, so every file loops without a click.

Run: python3 tools/make_music.py   (writes godot/assets/audio/music_*.ogg)
"""
import json, math, os, random, re, shutil, subprocess, sys, tempfile, time, wave
from array import array

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import make_audio as ma   # reuse its wavetables, voice(), noise(), mix() and mtof()

SR = 22050
ma.SR = SR                # make_audio's helpers read the module SR, so they render at our rate
OUT = ma.OUT
TARGET = -16.0
TAU = ma.TAU
SAW, SQR, SIN = ma.SAW, ma.SQR, ma.SIN
WARM = ma.table([(1, 1), (2, 0.35), (3, 0.12), (4, 0.05)])
mtof, voice, noise, mix = ma.mtof, ma.voice, ma.noise, ma.mix
CACHE = {}
TMP = tempfile.mkdtemp()   # intermediate wavs, removed at the end


def cached(key, make):
    if key not in CACHE: CACHE[key] = make()
    return CACHE[key]


def buf(n):
    return array("d", bytes(8 * n))


class Song:
    """A loop of whole bars on an integer-sample beat grid. at(bar, sixteenth) gives a sample offset, with swing."""
    def __init__(self, bpm, bars, swing=0.5):
        self.beat = round(60 / bpm * SR); self.bars = bars; self.swing = swing
        self.n = bars * 4 * self.beat

    def bus(self):
        return buf(self.n), buf(self.n)

    def at(self, bar, s16):
        p = bar * 16 + s16
        return int(self.beat * (p // 2) / 2 + (p % 2) * self.swing * self.beat / 2)

    def sec(self, s16):
        return s16 * self.beat / 4 / SR


# ---------- instruments ----------

def kick(f0=46, body=0.16):
    return cached(("kick", f0, body), lambda: voice(SIN, 0, 0.32, 1.0, attack=0.001, decay=body, release=0.02,
                                                     glide=lambda t: f0 + 120 * math.exp(-t / 0.022)))


def snare(tone=185, snap=0.09):
    def make():
        sn = noise(int(0.25 * SR), 0.45, decay=snap, lp=6500, hp=1100)
        tn = voice(SIN, tone, 0.12, 0.35, attack=0.001, decay=0.05, release=0.01)
        return [a + (tn[i] if i < len(tn) else 0) for i, a in enumerate(sn)]
    return cached(("snare", tone, snap), make)


def hat(dur=0.05):
    return cached(("hat", dur), lambda: noise(int((dur + 0.02) * SR), 0.5, decay=dur / 3, hp=7000))


def rim(f=1900):
    def make():
        c = voice(SIN, f, 0.02, 0.4, attack=0.0005, decay=0.012, release=0.005)
        k = noise(len(c), 0.25, decay=0.004, hp=2500)
        return [a + b for a, b in zip(c, k)]
    return cached(("rim", f), make)


def tom(f):
    return cached(("tom", f), lambda: voice(SIN, 0, 0.3, 0.8, attack=0.001, decay=0.12, release=0.02,
                                            glide=lambda t: f * (1 + 0.5 * math.exp(-t / 0.02))))


def crash():
    return cached("crash", lambda: noise(int(1.6 * SR), 0.35, decay=0.5, lp=9000, hp=3500))


def rhodes(m, dur, vel):
    """Electric piano by FM: sine carrier, 1:1 modulator whose index decays (the bark), plus a short metallic tine."""
    def make():
        f = mtof(m); n = int((dur + 0.3) * SR); out = [0.0] * n; w = TAU * f / SR
        for i in range(n):
            t = i / SR
            env = min(1.0, t / 0.003) * math.exp(-t / 1.3) * (1.0 if t < dur else max(0.0, 1 - (t - dur) / 0.3))
            idx = 0.2 + 1.3 * vel * math.exp(-t / 0.15)
            out[i] = env * vel * (math.sin(w * i + idx * math.sin(w * i)) + 0.1 * math.exp(-t / 0.03) * math.sin(w * 7.03 * i))
        return out
    return cached(("rh", m, dur, vel), make)


def pulse_bass(m, dur, acc):
    """Analog-style bass: two slightly detuned saws through a two-pole lowpass whose cutoff snaps open and closes."""
    def make():
        f = mtof(m); n = int((dur + 0.015) * SR); out = [0.0] * n; p1 = p2 = 0.0; y1 = y2 = 0.0
        for i in range(n):
            t = i / SR
            p1 = (p1 + f * 2048 / SR) % 2048; p2 = (p2 + f * 1.007 * 2048 / SR) % 2048
            x = SAW[int(p1)] + SAW[int(p2)]
            a = 1 - math.exp(-TAU * (140 + (700 + 1100 * acc) * math.exp(-t / 0.05)) / SR)
            y1 += a * (x - y1); y2 += a * (y1 - y2)
            env = min(1.0, t / 0.002) * (1.0 if t < dur else max(0.0, 1 - (t - dur) / 0.015))
            out[i] = math.tanh(1.5 * y2) * env * (0.7 + 0.3 * acc)
        return out
    return cached(("pb", m, dur, acc), make)


def lead(song, notes, tab, amp, glide=0.035, detune=0.0, lp=None, vib=0.01):
    """One continuous oscillator that slides between notes, like a portamento mono synth.
    notes: (bar, sixteenth, midi, length in sixteenths). Leave a rest before the loop end so the seam stays silent."""
    n = song.n; tgt = buf(n); gate = buf(n); last = 0.0
    for bar, s, m, ln in sorted(notes):
        a = song.at(bar, s); b = min(n, a + int(ln * song.beat / 4))
        for i in range(a, b): tgt[i] = mtof(m); gate[i] = 1.0
    out = buf(n); f = next(x for x in tgt if x) ; g = 0.0; p1 = p2 = 0.0; y = 0.0
    kf = 1 - math.exp(-1 / (glide * SR)); kg = 1 - math.exp(-1 / (0.015 * SR)); ka = 1 - math.exp(-TAU * (lp or 1) / SR)
    vper = song.beat // 3; since = 0
    for i in range(n):
        if tgt[i]: last = tgt[i]
        f += kf * (last - f); g += kg * (gate[i] - g)
        since = since + 1 if gate[i] else 0
        fv = f * (1 + vib * min(1.0, since / (0.4 * SR)) * math.sin(TAU * i / vper))
        p1 = (p1 + fv * 2048 / SR) % 2048
        x = tab[int(p1)]
        if detune:
            p2 = (p2 + fv * (1 + detune) * 2048 / SR) % 2048; x = 0.5 * (x + tab[int(p2)])
        if lp: y += ka * (x - y); x = y
        out[i] = x * g * amp
    return out


def echo(L, R, d, fb, taps=3):
    """Ping-pong echo, circular so the repeats of the last bars land on the first."""
    mid = array("d", ((a + b) * 0.5 for a, b in zip(L, R)))
    for k in range(1, taps + 1):
        g = fb ** k; dd = k * d; dst = R if k % 2 else L
        for i in range(len(dst)): dst[i] += g * mid[i - dd]


def add(dstL, dstR, srcL, srcR, g=1.0):
    for i in range(len(dstL)): dstL[i] += g * srcL[i]; dstR[i] += g * srcR[i]


def glue(L, R, drive=1.3):
    """Tape-style saturation on the whole mix, normalised first so the drive means the same thing on every cue."""
    pk = max(1e-9, max(map(abs, L)), max(map(abs, R)))
    for i in range(len(L)): L[i] = math.tanh(drive * L[i] / pk); R[i] = math.tanh(drive * R[i] / pk)


# ---------- cues ----------

def cruise():
    s = Song(90, 16, swing=0.6); L, R = s.bus(); rL, rR = s.bus(); eL, eR = s.bus()
    Fm, Db, Bbm, Csus, C7 = [56, 60, 63, 67], [53, 56, 60, 63], [53, 56, 60, 61], [55, 58, 60, 65], [55, 58, 61, 64]
    chords = [Fm, Fm, Db, Db, Bbm, Bbm, Csus, C7]; roots = [41, 41, 37, 37, 34, 34, 36, 36]
    comp = [[(0, 6, 0.9), (6, 3, 0.55), (10, 5, 0.75)], [(2, 4, 0.6), (8, 7, 0.8)]]
    bassline = [(0, 0, 5), (6, 0, 2), (7, 12, 1), (10, 7, 3), (14, 12, 2)]
    for b in range(s.bars):
        c = chords[b % 8]; r = roots[b % 8]
        for st, ln, v in comp[b % 2]:
            for k, m in enumerate(c): mix(rL, rR, rhodes(m, s.sec(ln), v), s.at(b, st) + k * 40, -0.3 + 0.2 * k)
        for st, o, ln in bassline:
            mix(L, R, cached(("bass", r + o, ln), lambda: voice(WARM, mtof(r + o), s.sec(ln) * 0.9, 0.75, attack=0.004,
                                                                    decay=0.6, release=0.04, lp=650)), s.at(b, st))
        for st in ([0, 7, 10, 13] if b % 2 else [0, 7, 10]): mix(L, R, kick(), s.at(b, st))
        for st in (4, 12): mix(L, R, [x * 0.8 for x in snare(200, 0.08)], s.at(b, st), 0.05)
        if b % 8 == 7:
            for st in (13, 14, 15): mix(L, R, [x * 0.3 for x in snare(200, 0.05)], s.at(b, st), 0.1)
        for st in range(16):
            if st == 14 and b % 2: mix(L, R, [x * 0.12 for x in hat(0.22)], s.at(b, st), 0.35)
            else: mix(L, R, [x * (0.16 if st % 2 == 0 else 0.07) for x in hat()], s.at(b, st), 0.35)
    for i in range(s.n):   # stereo tremolo on the keys, one sway per beat so it divides the loop
        w = 0.28 * math.sin(TAU * i / s.beat); rL[i] *= 1 + w; rR[i] *= 1 - w
    add(L, R, rL, rR, 0.55)
    whistle = [(8, 0, 72, 6), (8, 6, 75, 4), (8, 10, 77, 6), (9, 8, 75, 4), (9, 12, 72, 4), (10, 0, 73, 8), (10, 8, 72, 4),
               (10, 12, 68, 4), (11, 0, 70, 12), (12, 0, 72, 4), (12, 4, 75, 4), (12, 8, 80, 8), (13, 0, 79, 8), (13, 8, 77, 8),
               (14, 0, 75, 6), (14, 6, 72, 4), (14, 10, 70, 6), (15, 0, 72, 8)]
    ld = lead(s, whistle, ma.table([(1, 1), (3, 0.08)]), 0.22, glide=0.05, vib=0.012)
    mix(eL, eR, ld, 0, 0.15); echo(eL, eR, s.beat * 3 // 4, 0.35, 3); add(L, R, eL, eR)
    glue(L, R, 1.2); return s, L, R


def chase():
    s = Song(120, 16); roots = [33, 33, 29, 31, 33, 33, 36, 34]
    qual = [[0, 3, 7], [0, 3, 7], [0, 4, 7], [0, 4, 7], [0, 3, 7], [0, 3, 7], [0, 4, 7], [0, 4, 7]]
    # stem 1: pulse bass, low drone, ticking hats and a clock rim
    L1, R1 = s.bus(); octs = [0, 0, 12, 0, 0, 0, 12, 0, 0, 0, 12, 0, 0, 12, 0, 7]
    for b in range(s.bars):
        r = roots[b % 8]
        for st in range(16):
            mix(L1, R1, pulse_bass(r + octs[st], s.sec(0.8), 1.0 if st % 4 == 0 else 0.3), s.at(b, st))
            mix(L1, R1, [x * (0.11 if st % 2 else 0.05) for x in hat(0.03)], s.at(b, st), 0.45 if st % 2 else -0.45)
        for q in range(4): mix(L1, R1, [x * 0.25 for x in rim(2400 if q % 2 else 1900)], s.at(b, q * 4 + 2), -0.2)
        for d, p in ((1.0, -0.5), (1.006, 0.5)):
            mix(L1, R1, cached(("drone", r, d), lambda: voice(SAW, mtof(r + 12) * d, s.sec(16), 0.12, attack=0.25,
                                                                release=0.3, lp=420)), s.at(b, 0), p)
    # stem 2: breakbeat drums with tom fills
    L2, R2 = s.bus()
    for b in range(s.bars):
        fill = b % 4 == 3
        for st in ([0, 3, 8, 10] if b % 2 == 0 else [0, 7, 8, 11]):
            if not (fill and st > 11): mix(L2, R2, kick(48, 0.13), s.at(b, st))
        for st in (4, 12): mix(L2, R2, snare(175, 0.11), s.at(b, st))
        for st in (7, 15):
            if not fill: mix(L2, R2, [x * 0.22 for x in snare(175, 0.04)], s.at(b, st), 0.15)
        for st in (2, 6, 10, 14): mix(L2, R2, [x * 0.2 for x in hat(0.16)], s.at(b, st), 0.3)
        if fill:
            for k, st in enumerate((12, 13, 14, 15)): mix(L2, R2, tom([190, 160, 130, 100][k]), s.at(b, st), 0.4 - 0.25 * k)
        if b % 8 == 0: mix(L2, R2, crash(), s.at(b, 0), -0.3)
    for i in range(s.n): L2[i] = math.tanh(1.4 * L2[i]) / 1.1; R2[i] = math.tanh(1.4 * R2[i]) / 1.1
    # stem 3: menacing detuned lead and offbeat chord stabs, through a ping-pong echo
    L3, R3 = s.bus(); eL, eR = s.bus()
    for b in range(s.bars):
        r = roots[b % 8] + 24
        for k, st in enumerate((3, 6, 10)):
            for m in qual[b % 8] + [12]:
                mix(eL, eR, cached(("stab", r + m), lambda: voice(SAW, mtof(r + m), 0.07, 0.16, attack=0.002, decay=0.09,
                                                                    release=0.04, lp=2200)), s.at(b, st), 0.5 if k % 2 else -0.5)
    line = [(0, 0, 76, 12), (0, 12, 77, 4), (1, 0, 76, 8), (1, 8, 72, 8), (2, 0, 77, 12), (2, 12, 76, 4), (3, 0, 74, 16),
            (4, 0, 76, 8), (4, 8, 81, 8), (5, 0, 80, 12), (5, 12, 77, 4), (6, 0, 79, 8), (6, 8, 76, 8), (7, 0, 77, 8), (7, 8, 76, 6)]
    ld = lead(s, [(b + 8 * c, st, m - 12 * c, ln) for c in (0, 1) for b, st, m, ln in line], SAW, 0.3, glide=0.06,
              detune=0.008, lp=1900, vib=0.008)
    mix(L3, R3, ld, 0, 0.0); echo(eL, eR, s.beat * 3 // 4, 0.4, 3); add(L3, R3, eL, eR)
    for i in range(s.n):   # drum-led balance: bass stem under the drums, lead just above the bass
        L1[i] *= 0.7; R1[i] *= 0.7; L2[i] *= 1.5; R2[i] *= 1.5; L3[i] *= 1.25; R3[i] *= 1.25
    return s, [(L1, R1), (L2, R2), (L3, R3)]


def mission():
    s = Song(100, 16); L, R = s.bus(); pL, pR = s.bus()
    Dm, Bb, Gm, Asus, A7 = [50, 53, 57, 64], [50, 53, 57, 60], [46, 50, 53, 57], [50, 52, 55, 57], [49, 52, 55, 58]
    chords = [Dm, Dm, Bb, Bb, Gm, Gm, Asus, A7]; roots = [38, 38, 34, 34, 31, 31, 33, 33]
    for b in range(s.bars):
        c = chords[b % 8]; r = roots[b % 8]
        for m in (c if b % 2 == 0 else []):   # one swell per chord, two bars long
            for d, p in ((1.0, -0.6), (1.004, 0.6)):
                mix(L, R, cached(("pad", m, d), lambda: voice(SAW, mtof(m) * d, s.sec(32), 0.07, attack=0.9, release=0.9,
                                                              lp=650)), s.at(b, 0), p)
        for st in range(0, 16, 2):
            mix(L, R, cached(("hb", r, st % 4), lambda: voice(WARM, mtof(r), s.sec(1.6), 0.6 if st % 4 == 0 else 0.35,
                                                               attack=0.004, decay=0.2, release=0.03, lp=380)), s.at(b, st))
        arp = [c[0] + 12, c[2] + 12, c[1] + 12, c[3] + 12, c[2] + 24, c[3] + 12, c[1] + 12, c[2] + 12]
        for k in range(8):
            m = arp[k] + (12 if b >= 8 and k % 4 == 3 else 0)
            mix(pL, pR, cached(("pl", m), lambda: voice(SQR, mtof(m), 0.06, 0.12, attack=0.002, decay=0.12, release=0.05,
                                                        lp=1500)), s.at(b, 2 * k), 0.4 if k % 2 else -0.4)
        for st in (0, 3): mix(L, R, kick(42, 0.2), s.at(b, st))
        mix(L, R, [x * 0.7 for x in snare(160, 0.14)], s.at(b, 8), 0.1)
        for q in range(4): mix(L, R, [x * 0.3 for x in rim(2100 if q % 2 else 1600)], s.at(b, q * 4), 0.3)
        for st in range(1, 16, 2): mix(L, R, [x * 0.05 for x in hat(0.03)], s.at(b, st), -0.3)
        if b % 4 == 3:   # noise riser into the next phrase
            n = s.beat * 4; rs = noise(n, 0.3, lp=3000, hp=400)
            mix(L, R, [x * (i / n) ** 2 for i, x in enumerate(rs)], s.at(b, 0), 0.0)
    echo(pL, pR, s.beat * 3 // 4, 0.45, 4); add(L, R, pL, pR)
    glue(L, R, 1.2); return s, L, R


# ---------- output ----------

def ffmpeg(*args):
    return subprocess.run(["ffmpeg", "-hide_banner", "-nostats", "-y", *args], check=True, capture_output=True, text=True)


def to44(name, L, R, scale):
    """22.05 kHz render -> 44.1 kHz float wav. Pads both ends with the loop's own wrap so the resampler sees a seamless
    signal, then trims to exactly 2N samples."""
    n = len(L); pad = 2048; src = os.path.join(TMP, name + "_22.wav"); dst = os.path.join(TMP, name + ".wav")
    pcm = array("h", bytes(4 * (n + 2 * pad)))
    for j in range(n + 2 * pad):
        i = (j - pad) % n
        pcm[2 * j] = max(-32767, min(32767, int(L[i] * scale * 32767)))
        pcm[2 * j + 1] = max(-32767, min(32767, int(R[i] * scale * 32767)))
    with wave.open(src, "wb") as w:
        w.setnchannels(2); w.setsampwidth(2); w.setframerate(SR); w.writeframes(pcm.tobytes())
    ffmpeg("-i", src, "-af", "aresample=44100,atrim=start_sample=%d:end_sample=%d,asetpts=PTS-STARTPTS" % (2 * pad, 2 * pad + 2 * n),
           "-c:a", "pcm_f32le", dst)
    os.remove(src)
    return dst


def loudness(path):
    err = ffmpeg("-i", path, "-af", "loudnorm=I=%g:TP=-1.5:LRA=11:print_format=json" % TARGET, "-f", "null", "-").stderr
    d = json.loads(re.findall(r"\{[^{}]*\}", err)[-1])
    return float(d["input_i"]), float(d["input_tp"])


def encode(path, name, gain_db):
    ffmpeg("-i", path, "-af", "volume=%.2fdB" % gain_db, "-ar", "44100", "-c:a", "libvorbis", "-q:a", "5", os.path.join(OUT, name + ".ogg"))
    print("wrote %-14s gain %+.1f dB" % (name, gain_db))


def gain_for(path):
    i, tp = loudness(path)
    return min(TARGET - i, -1.0 - tp)   # hit -16 LUFS unless that would push true peak past -1 dBTP


def finish(name, L, R):
    p = to44(name, L, R, 0.9); encode(p, name, gain_for(p))


if __name__ == "__main__":
    t0 = time.time(); random.seed(1997); os.makedirs(OUT, exist_ok=True)
    s, L, R = cruise(); finish("music_cruise", L, R); CACHE.clear(); del L, R
    s, stems = chase()
    SL, SR_ = s.bus()
    for a, b in stems: add(SL, SR_, a, b)
    pk = max(max(map(abs, SL)), max(map(abs, SR_))); scale = 0.9 / pk
    g = gain_for(to44("chase_sum", SL, SR_, scale))   # one gain for all stems, so the full stack lands at -16 LUFS
    for k, (a, b) in enumerate(stems): encode(to44("chase_%d" % (k + 1), a, b, scale), "music_chase_%d" % (k + 1), g)
    CACHE.clear(); del stems, SL, SR_
    s, L, R = mission(); finish("music_mission", L, R)
    shutil.rmtree(TMP, ignore_errors=True)
    print("done in %.0f s" % (time.time() - t0))
