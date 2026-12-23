"""Sunetele jackpot-ului de la păcănea (numpy + ffmpeg; Python-ul din Blender are numpy: `"C:/Program Files/Blender Foundation/Blender 5.2/5.2/python/bin/python.exe" tools/sunet_jackpot.py`).
pacanea_suspans: ultima rolă (2,6 s, urcă și bate inima); pacanea_jackpot: lovitura, fanfara de aparat, clopotul, monedele."""
import os, subprocess, wave
import numpy as np
SR = 44100
AICI = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "sunete")
rng = np.random.default_rng(7)

def gol(d): return np.zeros(int(SR * d))
def pune(b, s, t, v=1.0):
	i = int(t * SR); n = min(len(s), len(b) - i)
	if n > 0: b[i:i + n] += s[:n] * v
def ton(f, d, fel="patrat", stinge=6.0):
	t = np.arange(int(SR * d)) / SR; ph = 2 * np.pi * f * t
	s = {"patrat": sum(np.sin(k * ph) / k for k in (1, 3, 5, 7)), "sin": np.sin(ph),
		"clopot": np.sin(ph) + 0.6 * np.sin(2.76 * ph) + 0.35 * np.sin(5.4 * ph)}[fel]
	return s * np.exp(-stinge * t) * np.minimum(1, t / 0.004)
def zgomot(d, stinge): return rng.standard_normal(int(SR * d)) * np.exp(-stinge * np.arange(int(SR * d)) / SR)
def scrie(nume, st, dr, lufs):
	x = np.stack([st, dr], 1); x = np.tanh(x / np.abs(x).max() * 1.4); w = nume + "_tmp.wav"
	with wave.open(w, "wb") as f:
		f.setnchannels(2); f.setsampwidth(2); f.setframerate(SR); f.writeframes((x * 30000).astype("<i2").tobytes())
	subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", w, "-af", "lowpass=f=9000,loudnorm=I=%g:TP=-2:LRA=11" % lufs, "-ar", "44100", "-c:a", "libvorbis", "-q:a", "4",
		os.path.join(AICI, nume + ".ogg")], check=True)
	os.remove(w)

NOTA = lambda n: 440 * 2 ** ((n - 69) / 12)
# --- suspansul
d = 2.6; a = gol(d); t = np.arange(len(a)) / SR
f = 110 * 2 ** (t / d * 2.0); ph = 2 * np.pi * np.cumsum(f) / SR
a += (np.sin(ph) + 0.4 * np.sin(2.01 * ph)) * (0.1 + 0.5 * (t / d) ** 2) * (0.75 + 0.25 * np.sin(2 * np.pi * np.cumsum(5 + 9 * t / d) / SR))
x = 0.0
while x < d - 0.1:
	pune(a, ton(58, 0.22, "sin", 14), x, 1.3); pune(a, ton(52, 0.2, "sin", 16), x + 0.13, 0.9); x += 0.62 - 0.3 * x / d
scrie("pacanea_suspans", a, a, -21)
# --- jackpot-ul (13 s)
d = 13.0; L, R = gol(d), gol(d)
def doi(s, t0, v, pan=0.0): pune(L, s, t0, v * (1 - pan) ** 0.5); pune(R, s, t0, v * (1 + pan) ** 0.5)
for t0, v in ((0, 1.6), (2.59, 1.6), (5.6, 1.8)):
	u = np.arange(int(SR * 1.2)) / SR
	doi(np.sin(2 * np.pi * (45 * u + 60 * (1 - np.exp(-u * 18)) / 18 * 3)) * np.exp(-3.5 * u), t0, v); doi(zgomot(0.7, 7), t0, 0.35 * v)
# fanfara: acorduri majore care urcă, 150 BPM
s = 60 / 150 / 4; t0 = 0.95; k = 0
for acord in [(60, 64, 67), (65, 69, 72), (67, 71, 74), (72, 76, 79)] * 4:
	for i in range(8):
		if t0 > d - 1.6: break
		n = acord[i % 3] + 12 * (i // 3 % 2)
		doi(ton(NOTA(n), 0.16, stinge=9), t0, 0.26, -0.4 if i % 2 else 0.4)
		if i % 4 == 0:
			doi(ton(NOTA(acord[0] - 24), 0.3, stinge=5), t0, 0.5)
			for m in acord: doi(ton(NOTA(m), 0.35, stinge=5), t0, 0.12)
		if i % 4 == 2: doi(zgomot(0.09, 45), t0, 0.22)
		t0 += s; k += 1
# clopotul aparatului (tîrrr) și monedele
for t0 in np.concatenate([np.arange(0.1, 2.3, 1 / 14), np.arange(5.6, 9.0, 1 / 14)]): doi(ton(1950, 0.12, "clopot", 28), t0, 0.16, 0.2)
for _ in range(260): doi(ton(rng.uniform(2600, 5200), 0.18, "clopot", 34), rng.uniform(0.6, 11.5), rng.uniform(0.03, 0.13), rng.uniform(-0.9, 0.9))
g = np.clip((d - np.arange(len(L)) / SR) / 2.0, 0, 1); scrie("pacanea_jackpot", L * g, R * g, -19)
