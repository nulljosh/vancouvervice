#!/usr/bin/env python3
"""Synthesizes every sound in the native build from scratch, no samples, so it is all original and CC0:
title music, the city bed (rain + traffic), gulls, wet footsteps and UI blips.
Writes Ogg Vorbis to godot/assets/audio. Usage: python3 tools/make_audio.py (about a minute, pure Python, needs ffmpeg)."""
import math, os, random, struct, subprocess, tempfile, wave

SR = 32000
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "godot", "assets", "audio")
TAU = 2 * math.pi
random.seed(604)


def write(name, L, R=None, level=0.89, q=4):
    R = R if R is not None else L
    peak = max(1e-9, max(abs(x) for x in L), max(abs(x) for x in R))
    g = level / peak * 32767
    tmp = os.path.join(tempfile.mkdtemp(), name + ".wav")
    with wave.open(tmp, "wb") as w:
        w.setnchannels(2); w.setsampwidth(2); w.setframerate(SR)
        w.writeframes(b"".join(struct.pack("<hh", int(l * g), int(r * g)) for l, r in zip(L, R)))
    subprocess.run(["ffmpeg", "-loglevel", "error", "-y", "-i", tmp, "-c:a", "libvorbis", "-q:a", str(q), os.path.join(OUT, name + ".ogg")], check=True)
    print("wrote", name, "%.1f s" % (len(L) / SR))


def table(harmonics):
    n = 2048
    return [sum(a * math.sin(TAU * k * i / n) for k, a in harmonics) for i in range(n)]

SAW = table([(k, 1 / k) for k in range(1, 10)])
SQR = table([(k, 1 / k) for k in range(1, 12, 2)])
SIN = table([(1, 1)])


def mtof(m):
    return 440 * 2 ** ((m - 69) / 12)


def lp_coef(fc):
    return 1 - math.exp(-TAU * fc / SR)


def voice(tab, freq, dur, amp=1.0, attack=0.005, decay=None, release=0.05, lp=None, glide=None):
    """One note: wavetable oscillator, attack, then either exponential decay or a sustain with release; optional lowpass."""
    n = int((dur + release) * SR); out = [0.0] * n; ph = random.random() * 2048; y = 0.0; a = lp_coef(lp) if lp else 0
    for i in range(n):
        t = i / SR
        f = freq if glide is None else glide(t)
        ph = (ph + f * 2048 / SR) % 2048
        x = tab[int(ph)]
        env = min(1.0, t / attack) if attack > 0 else 1.0
        if decay: env *= math.exp(-t / decay)
        if t > dur: env *= max(0.0, 1 - (t - dur) / release)
        x *= env * amp
        if lp: y += a * (x - y); x = y
        out[i] = x
    return out


def noise(n, amp=1.0, decay=None, lp=None, hp=None):
    out = [0.0] * n; y = 0.0; z = 0.0; a = lp_coef(lp) if lp else 0; b = lp_coef(hp) if hp else 0
    for i in range(n):
        x = random.uniform(-1, 1)
        if lp: y += a * (x - y); x = y
        if hp: z += b * (x - z); x = x - z
        if decay: x *= math.exp(-i / SR / decay)
        out[i] = x * amp
    return out


def mix(L, R, src, at, pan=0.0, wrap=True):
    """Adds src at sample offset `at`, equal-power pan -1..1; tails wrap to the start so loops are seamless."""
    gl = math.cos((pan + 1) * math.pi / 4); gr = math.sin((pan + 1) * math.pi / 4); n = len(L)
    for i, x in enumerate(src):
        j = at + i
        if j >= n:
            if not wrap: break
            j %= n
        L[j] += x * gl; R[j] += x * gr


def music():
    """Title theme: 100 bpm, Am F C G, wide detuned pads, a pulsing bass, drum machine, a plucked arp from bar 5."""
    beat = 60 / 100; bar = 4 * beat; N = int(8 * bar * SR); L = [0.0] * N; R = [0.0] * N
    chords = [[57, 60, 64, 69], [53, 57, 60, 65], [48, 52, 55, 64], [55, 59, 62, 67]]
    roots = [33, 29, 36, 31]
    s = lambda t: int(t * SR)
    for b in range(8):
        c = chords[b % 4]; t0 = b * bar
        for m in c:
            mix(L, R, voice(SAW, mtof(m) * 1.002, bar, 0.10, attack=0.5, release=0.8, lp=1400), s(t0), -0.6)
            mix(L, R, voice(SAW, mtof(m) * 0.998, bar, 0.10, attack=0.5, release=0.8, lp=1400), s(t0), 0.6)
        for e in range(8):
            mix(L, R, voice(SQR, mtof(roots[b % 4] + (12 if e % 4 == 3 else 0)), beat / 2 * 0.8, 0.32, decay=0.18, release=0.02, lp=520), s(t0 + e * beat / 2))
        for q in range(4):
            tq = t0 + q * beat
            if q in (0, 2) or (q == 3 and b % 2):
                k = voice(SIN, 0, 0.32, 0.9, attack=0.001, decay=0.12, release=0.02, glide=lambda t: 45 + 90 * math.exp(-t / 0.03))
                mix(L, R, k, s(tq if q != 3 else tq + beat / 2))
            if q in (1, 3):
                sn = noise(s(0.22), 0.35, decay=0.07, lp=5000, hp=900)
                tone = voice(SIN, 190, 0.1, 0.25, attack=0.001, decay=0.05, release=0.01)
                mix(L, R, [a + (tone[i] if i < len(tone) else 0) for i, a in enumerate(sn)], s(tq))
            for h in range(2):
                mix(L, R, noise(s(0.05), 0.12, decay=0.012, hp=7000), s(tq + h * beat / 2), -0.3 if h else 0.3)
        if b >= 4:
            arp = c + [c[1] + 12, c[2] + 12, c[3] + 12, c[1] + 12]
            for x in range(16):
                p = voice(SAW, mtof(arp[x % len(arp)] + 12), 0.12, 0.09, attack=0.002, decay=0.09, release=0.05, lp=2600)
                pan = -0.5 if x % 2 else 0.5; at = s(t0 + x * beat / 4)
                mix(L, R, p, at, pan)
                mix(L, R, [v * 0.35 for v in p], at + s(beat * 0.75), -pan)
    return [math.tanh(1.3 * v) for v in L], [math.tanh(1.3 * v) for v in R]


def city():
    """24 s loop: steady rain on pavement, drops, the low rumble of downtown and a few cars hissing past on wet road."""
    N = 24 * SR; L = noise(N, 0.22, lp=3200, hp=500); R = noise(N, 0.22, lp=3200, hp=500)
    for _ in range(24 * 50):
        d = voice(SIN, random.uniform(2200, 5200), 0.004, random.uniform(0.02, 0.07), attack=0.0005, decay=0.004, release=0.004)
        mix(L, R, d, random.randrange(N), random.uniform(-0.9, 0.9))
    brown = [0.0] * N; y = 0.0
    for i in range(N):
        y = 0.995 * y + random.uniform(-1, 1) * 0.05; brown[i] = y
    y = 0.0; a = lp_coef(180)
    for i in range(N):
        y += a * (brown[i] - y); g = 0.9 + 0.35 * math.sin(TAU * i / N * 2)
        L[i] += y * g * 2.2; R[i] += y * g * 2.0
    for k in range(4):
        dur = random.uniform(3.5, 5.0); n = int(dur * SR); hiss = noise(n, 0.5, lp=1600, hp=200); f0 = random.uniform(70, 95)
        eng = voice(SAW, 0, dur, 0.18, attack=0.01, release=0.01, lp=400, glide=lambda t, f0=f0, dur=dur: f0 * (1.04 - 0.08 * t / dur))
        at = int((k * 6 + random.uniform(0, 3)) * SR); d = 1 if k % 2 else -1
        gl = math.e; L0 = [0.0] * n; R0 = [0.0] * n
        for i in range(n):
            t = i / n; env = math.exp(-((t - 0.5) / 0.18) ** 2); pan = d * (2 * t - 1)
            v = (hiss[i] + eng[i]) * env
            L0[i] = v * math.cos((pan + 1) * math.pi / 4); R0[i] = v * math.sin((pan + 1) * math.pi / 4)
        for i in range(n):
            j = (at + i) % N; L[j] += L0[i]; R[j] += R0[i]
    return L, R


def gull(seed):
    """A gull: three or four rough 'kee-ow' calls gliding up then down."""
    random.seed(seed); calls = random.randint(3, 4); N = int((calls * 0.32 + 0.3) * SR); out = [0.0] * N
    for c in range(calls):
        top = random.uniform(1500, 1900); dur = random.uniform(0.18, 0.26)
        v = voice(SAW, 0, dur, 0.5, attack=0.02, release=0.06, lp=4200,
                  glide=lambda t, top=top, dur=dur: (900 + (top - 900) * min(1, t / (dur * 0.3))) if t < dur * 0.3 else top - (top - 1000) * (t - dur * 0.3) / (dur * 0.7))
        rough = [x * (0.7 + 0.3 * math.sin(TAU * 47 * i / SR)) for i, x in enumerate(v)]
        mix(out, [0.0] * N, rough, int(c * 0.32 * SR), -1, wrap=False)
    return out


def step(seed):
    """A footstep on wet pavement: heel thump, scuff and a little splash."""
    random.seed(seed); N = int(0.22 * SR); out = [0.0] * N
    th = voice(SIN, 0, 0.08, 0.7, attack=0.001, decay=0.03, release=0.01, glide=lambda t: 55 + 50 * math.exp(-t / 0.01))
    sc = noise(int(0.12 * SR), 0.5, decay=0.025, lp=random.uniform(1400, 2200))
    sp = noise(int(0.12 * SR), 0.18, decay=0.04, hp=3000)
    for src, at in ((th, 0), (sc, 0), (sp, int(0.012 * SR))):
        for i, x in enumerate(src):
            if at + i < N: out[at + i] += x
    return out


def blip(freqs, gap, dur, amp):
    N = int((gap * len(freqs) + dur + 0.02) * SR); out = [0.0] * N
    for k, f in enumerate(freqs):
        v = voice(SIN, f, dur, amp, attack=0.002, decay=dur / 3, release=0.01)
        for i, x in enumerate(v): out[int(k * gap * SR) + i] += x
    return out


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    write("title_theme", *music(), level=0.85)
    write("city_rain", *city(), level=0.8)
    # gull_0/1.ogg now come from tools/make_car_audio.py (the old glide sounded like a siren)
    for k in range(4):
        s = step(21 + k); write("step_%d" % k, s, s, level=0.8)
    h = blip([1760], 0, 0.035, 0.5); write("ui_hover", h, h, level=0.5)
    c = blip([880, 1320], 0.035, 0.06, 0.5); write("ui_click", c, c, level=0.7)
