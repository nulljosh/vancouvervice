"""Engine, siren and gull sounds for the native game, synthesized from scratch (CC0). No numpy needed.

The old engine was a pure tone, so when its pitch followed the speed it wailed like a siren the whole drive.
The new one is a firing-pulse rumble: low harmonics, a per-cycle "putt" and road noise.
The siren is a North American wail (two rise-and-fall cycles) through a horn-speaker clip and band limit.

Run: python3 tools/make_car_audio.py  (writes godot/assets/audio/engine.ogg and siren.ogg via ffmpeg)
"""
import math, os, random, struct, subprocess, tempfile, wave

SR = 44100
OUT = os.path.join(os.path.dirname(__file__), "..", "godot", "assets", "audio")


def write_ogg(name, samples):
    peak = max(abs(s) for s in samples) or 1.0
    tmp = tempfile.NamedTemporaryFile(suffix=".wav", delete=False).name
    with wave.open(tmp, "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR)
        w.writeframes(b"".join(struct.pack("<h", int(s / peak * 0.89 * 32767)) for s in samples))
    subprocess.run(["ffmpeg", "-loglevel", "error", "-y", "-i", tmp, "-c:a", "libvorbis", "-q:a", "5", os.path.join(OUT, name)], check=True)
    os.remove(tmp)


def lowpass(x, hz):
    a = 1.0 - math.exp(-2.0 * math.pi * hz / SR); y = 0.0; out = []
    for s in x:
        y += a * (s - y); out.append(y)
    return out


def highpass(x, hz):
    lp = lowpass(x, hz)
    return [s - l for s, l in zip(x, lp)]


def engine():
    # 2 s at 42 firings a second: exactly 84 cycles, so the loop is seamless.
    rnd = random.Random(7); n = SR * 2; f = 42.0
    phases = [rnd.random() * 6.283 for _ in range(10)]
    noise = lowpass([rnd.uniform(-1, 1) for _ in range(n)], 900)
    x = []
    for i in range(n):
        t = i / SR; c = (t * f) % 1.0
        s = sum((1.0 / h ** 0.9) * math.sin(2 * math.pi * h * f * t + phases[h]) for h in range(1, 10))
        putt = math.exp(-c * 9.0)                      # each firing kicks, then dies away
        s = math.tanh(1.6 * s) * (0.55 + 0.45 * putt) + noise[i] * (0.25 + 0.6 * putt)
        x.append(s)
    x = lowpass(lowpass(x, 1400), 2400)
    write_ogg("engine.ogg", x)


def gull(seed):
    """A gull's laugh: 3 to 5 harsh 'kyow' barks, each snapping high and dropping fast, ragged and breathy.
    The old gull was a clean sawtooth gliding up and back down, which is exactly what a siren does."""
    rnd = random.Random(seed); calls = rnd.randint(3, 5); gap = rnd.uniform(0.2, 0.26)
    n = int((calls * gap + 0.35) * SR); out = [0.0] * n
    for c in range(calls):
        top = rnd.uniform(1250, 1550) * (1.0 - 0.05 * c); dur = rnd.uniform(0.13, 0.19); m = int(dur * SR); ph = 0.0
        breath = lowpass(highpass([rnd.uniform(-1, 1) for _ in range(m)], 900), 3500)
        for i in range(m):
            t = i / SR; f = top * (0.62 + 0.38 * math.exp(-t / (dur * 0.35))) * (1 + 0.03 * rnd.uniform(-1, 1))
            ph += 2 * math.pi * f / SR
            env = min(1.0, t / 0.008) * math.exp(-t / (dur * 0.55))
            rough = 0.55 + 0.45 * abs(math.sin(2 * math.pi * rnd.uniform(90, 140) * t))
            v = math.tanh(2.2 * (math.sin(ph) + 0.5 * math.sin(2 * ph + 0.7) + 0.3 * math.sin(3 * ph))) * rough + 0.35 * breath[i]
            k = int(c * gap * SR) + i
            if k < n: out[k] += v * env * (0.7 + 0.3 * rnd.random())
    return highpass(lowpass(out, 4200), 500)


def siren():
    # Two wails (680 Hz up to 1550 Hz and back in 4 s), then 4 s of yelp (the fast whoop a cruiser uses up close).
    # The phase is scaled to whole cycles so the 12 s loop never clicks.
    n = SR * 12; T = 4.0
    freq = [680 + 870 * (0.5 - 0.5 * math.cos(2 * math.pi * (i / SR) / T)) if i < SR * 8 else
            700 + 850 * ((i / SR - 8.0) % (1 / 3.0)) * 3.0 for i in range(n)]
    total = sum(freq) / SR; k = round(total) / total
    x = []; ph = 0.0
    for i in range(n):
        ph += 2 * math.pi * freq[i] * k / SR
        s = math.tanh(3.0 * math.sin(ph)) + 0.18 * math.sin(2 * ph) + 0.08 * math.sin(3 * ph)   # horn speaker, driven hard
        x.append(s)
    x = highpass(lowpass(lowpass(x, 3800), 5200), 380)
    # A short slap of the street behind it, so it sits in the city and not in your ear.
    d1, d2 = int(SR * 0.043), int(SR * 0.11)
    x = [x[i] + 0.22 * x[i - d1] + 0.12 * x[i - d2] for i in range(n)]
    write_ogg("siren.ogg", x)


def crash():
    """Metal crunch: a body thump, a ragged crumple of noise, then glass tinkling down."""
    rnd = random.Random(3); n = int(SR * 1.1)
    thump = [math.sin(2 * math.pi * (60 - 25 * i / n) * i / SR) * math.exp(-i / (SR * 0.09)) for i in range(n)]
    crunch = highpass(lowpass([rnd.uniform(-1, 1) for _ in range(n)], 2600), 250)
    crackle = 1.0; out = []
    for i in range(n):
        if i % 220 == 0: crackle = rnd.uniform(0.3, 1.0)
        out.append(1.2 * thump[i] + crunch[i] * crackle * math.exp(-i / (SR * 0.2)) * 1.4)
    for _ in range(14):  # glass
        at = int(rnd.uniform(0.05, 0.7) * SR); f = rnd.uniform(3000, 6500); a = rnd.uniform(0.08, 0.25)
        for j in range(int(SR * 0.06)):
            if at + j < n: out[at + j] += a * math.sin(2 * math.pi * f * j / SR) * math.exp(-j / (SR * 0.012))
    write_ogg("crash.ogg", out)


def boom():
    """A car going up: a sub thump, a big low roar and a crackling tail."""
    rnd = random.Random(5); n = int(SR * 2.6)
    roar = lowpass(lowpass([rnd.uniform(-1, 1) for _ in range(n)], 500), 700)
    crack = highpass([rnd.uniform(-1, 1) for _ in range(n)], 1500)
    out = []; c = 0.0
    for i in range(n):
        t = i / SR
        if i % 400 == 0: c = rnd.random() ** 6
        sub = math.sin(2 * math.pi * (48 - 18 * min(1, t / 0.4)) * t) * math.exp(-t / 0.35)
        out.append(1.6 * sub + 2.2 * roar[i] * math.exp(-t / 0.7) + 0.5 * crack[i] * c * math.exp(-t / 1.2))
    write_ogg("boom.ogg", out)


def tink():
    """A round hitting a car: a short metallic ping and a click."""
    rnd = random.Random(9); n = int(SR * 0.16)
    out = [rnd.uniform(-1, 1) * math.exp(-i / (SR * 0.002)) for i in range(n)]
    for f, a in ((2300, 0.5), (3700, 0.35), (5200, 0.25)):
        for i in range(n): out[i] += a * math.sin(2 * math.pi * f * i / SR) * math.exp(-i / (SR * 0.035))
    write_ogg("tink.ogg", out)


def squeal():
    """Tyres at the limit: a 2 s loop of a wavering tone around 1 kHz riding on scrubbed noise. Played louder and
    higher the harder the car corners or brakes."""
    rnd = random.Random(21); n = SR * 2
    noise = highpass(lowpass([rnd.uniform(-1, 1) for _ in range(n)], 3200), 500)
    x = []; ph = 0.0
    for i in range(n):
        t = i / SR
        f = 980 + 60 * math.sin(2 * math.pi * 3.0 * t) + 25 * math.sin(2 * math.pi * 7.5 * t)  # 3 and 7.5 Hz wobble: whole cycles in 2 s
        ph += 2 * math.pi * f / SR
        tone = math.sin(ph) + 0.35 * math.sin(2 * ph) + 0.15 * math.sin(3 * ph)
        x.append(tone * 0.5 + noise[i] * 0.6)
    fade = int(SR * 0.02)  # tiny crossfade at the seam
    for i in range(fade): x[i] = x[i] * (i / fade) + x[n - fade + i] * (1 - i / fade)
    write_ogg("squeal.ogg", x[:n - fade])


def wind():
    """Air rushing past a moving car: low rumbling noise with slow gusts, a seamless 4 s loop."""
    rnd = random.Random(33); n = SR * 4
    raw = [rnd.uniform(-1, 1) for _ in range(n)]
    low = lowpass(lowpass(raw, 420), 700); hiss = highpass(lowpass(raw, 2600), 900)
    x = []
    for i in range(n):
        t = i / SR
        g = 0.7 + 0.3 * math.sin(2 * math.pi * 0.5 * t) * math.sin(2 * math.pi * 0.25 * t + 1.0)  # gusts: whole cycles in 4 s
        x.append((low[i] * 1.0 + hiss[i] * 0.25) * g)
    fade = int(SR * 0.05)
    for i in range(fade): x[i] = x[i] * (i / fade) + x[n - fade + i] * (1 - i / fade)
    write_ogg("wind.ogg", x[:n - fade])


if __name__ == "__main__":
    squeal(); wind()
    import sys
    if "--only-new" in sys.argv: raise SystemExit(print("squeal, wind written"))
    engine(); siren(); crash(); boom(); tink()
    for k in range(2): write_ogg("gull_%d.ogg" % k, gull(11 + k * 5))
    print("engine, siren, crash, boom, tink, gull_0, gull_1 written")
