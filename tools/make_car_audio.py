"""Engine and siren loops for the native game, synthesized from scratch (CC0). No numpy needed.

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


def siren():
    # Wail: 680 Hz up to 1550 Hz and back in 4 s, twice. The phase is scaled to whole cycles so the loop never clicks.
    n = SR * 8; T = 4.0
    freq = [680 + 870 * (0.5 - 0.5 * math.cos(2 * math.pi * (i / SR) / T)) for i in range(n)]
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
    engine(); siren(); print("engine.ogg, siren.ogg written")
