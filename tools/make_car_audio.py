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


if __name__ == "__main__":
    engine(); siren()
    for k in range(2): write_ogg("gull_%d.ogg" % k, gull(11 + k * 5))
    print("engine.ogg, siren.ogg, gull_0.ogg, gull_1.ogg written")
