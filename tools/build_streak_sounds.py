"""Synthesises the sounds of the new killstreaks into sunset/audio/streaks."""
import os, wave
import numpy as np
R = 32000
OUT = os.path.join(os.path.dirname(__file__), "..", "sunset", "audio", "streaks")
rng = np.random.default_rng(7)
t = lambda s: np.arange(int(s * R)) / R

def band(s, lo, hi, loop=False):
    """Noise between two frequencies. Periodic, so a whole clip loops cleanly."""
    n = int(s * R); f = np.fft.rfftfreq(n, 1 / R)
    z = rng.normal(size=f.size) + 1j * rng.normal(size=f.size)
    z *= 1 / (1 + (f / hi) ** 6) * (1 - 1 / (1 + (f / max(lo, 1)) ** 6))
    x = np.fft.irfft(z, n); return x / np.abs(x).max()

def save(name, x, peak=0.85):
    x = np.tanh(x / np.abs(x).max() * 1.4); x = x / np.abs(x).max() * peak
    with wave.open(os.path.join(OUT, name + ".wav"), "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(R); w.writeframes((x * 32767).astype("<i2").tobytes())

def edges(x, a=0.004, b=0.02):
    n, m = int(a * R), int(b * R); x[:n] *= np.linspace(0, 1, n); x[-m:] *= np.linspace(1, 0, m); return x

def rotor(rate, weight):
    s = t(2.0); p = (s * rate) % 1
    beat = np.exp(-p * 7) * np.sin(2 * np.pi * 58 * p / rate) * 1.5
    return beat * weight + band(2, 90, 900) * (0.25 + 0.75 * np.exp(-p * 5)) * 0.8 + band(2, 2200, 5200) * 0.1 + 0.08 * np.sin(2 * np.pi * 620 * s)

os.makedirs(OUT, exist_ok=True)
save("rotor_heavy", rotor(11, 1.3)); save("rotor_light", rotor(17, 0.8))
s = t(2.0)
save("fan_loop", sum(np.sin(2 * np.pi * f * s) / (i + 1) for i, f in enumerate((140, 280, 421, 560))) * 0.5 + band(2, 300, 2500) * 0.5)
save("wasp_loop", sum(np.sin(2 * np.pi * f * s + 2 * np.sin(2 * np.pi * 9 * s)) / (i + 1) for i, f in enumerate((310, 620, 931))) + band(2, 1500, 6000) * 0.4)
save("missile_loop", band(2, 60, 1800) + band(2, 30, 120) * 0.8)
save("static_loop", band(2, 900, 9000) * (0.6 + 0.4 * np.sign(np.sin(2 * np.pi * 7 * s))), 0.5)
s = t(5.0); g = np.exp(-((s - 2.0) / 0.75) ** 2)
save("jet_pass", edges((band(5, 70, 1400) + band(5, 1500, 5500) * np.exp(-((s - 1.7) / 0.5) ** 2)) * g, 0.02, 0.2))
s = t(0.16)
save("gun_shot", edges(band(0.16, 120, 5200) * np.exp(-s * 34) + np.sin(2 * np.pi * 95 * s) * np.exp(-s * 24)))
s = t(1.1); p = (s * 62) % 1
save("cannon_burst", edges(np.exp(-p * 2.5) * band(1.1, 45, 2600) * np.minimum(1, (1.1 - s) * 4), 0.01, 0.2))
s = t(1.3)
save("launch", edges(band(1.3, 80, 3600) * np.exp(-s * 2.6) * np.minimum(1, s * 30) + np.sin(2 * np.pi * 60 * s) * np.exp(-s * 6)))
s = t(0.5)
save("crate_land", edges(np.sin(2 * np.pi * 72 * s) * np.exp(-s * 13) + band(0.5, 200, 2600) * np.exp(-s * 26) * 0.8 + np.sin(2 * np.pi * 870 * s) * np.exp(-s * 30) * 0.2))
s = t(0.6)
save("crate_open", edges(sum(np.where(s > o, np.sin(2 * np.pi * f * (s - o)) * np.exp(-np.maximum(s - o, 0) * 9), 0) for o, f in ((0, 523), (0.09, 659), (0.18, 880)))))
save("ready", edges(sum(np.where(s > o, np.sin(2 * np.pi * f * (s - o)) * np.exp(-np.maximum(s - o, 0) * 11), 0) for o, f in ((0, 440), (0.12, 587)))))
s = t(0.09); save("select", edges(np.sin(2 * np.pi * 980 * s) * np.exp(-s * 45)))
s = t(0.35); save("lock", edges(np.sin(2 * np.pi * 1250 * s) * (np.sin(2 * np.pi * 9 * s) > 0)))
for i, (f0, d) in enumerate(((430, 0.2), (380, 0.24), (480, 0.17))):
    s = t(d); f = f0 * (1 + 0.55 * np.sin(np.pi * s / d)) * np.exp(-s * 1.5)
    ph = 2 * np.pi * np.cumsum(f) / R
    v = sum(np.sin(ph * k) / k ** 0.8 for k in range(1, 9)) * (1 + 0.5 * np.sin(2 * np.pi * 70 * s))
    save("bark_%d" % i, edges((v + band(d, 500, 3200) * 1.6) * np.sin(np.pi * s / d) ** 0.6))
s = t(1.0); ph = 2 * np.pi * np.cumsum(85 + 9 * np.sin(2 * np.pi * 3 * s)) / R
save("growl", edges((sum(np.sin(ph * k) / k ** 0.7 for k in range(1, 12)) * (0.6 + 0.4 * np.sin(2 * np.pi * 27 * s)) + band(1, 250, 1500)) * np.sin(np.pi * s), 0.05, 0.1))
print("wrote", len(os.listdir(OUT)))
