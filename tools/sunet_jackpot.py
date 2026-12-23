"""Sunetele jackpot-ului de la păcănea, câte unul pentru fiecare moment (owner 24.12: „mai șmechere, mai deep”).
Se rulează cu Python-ul din Blender (are numpy), plus ffmpeg:
  "C:/Program Files/Blender Foundation/Blender 5.2/5.2/python/bin/python.exe" tools/sunet_jackpot.py
Fiecare lovitură = trei straturi: atacul (se aude pe orice boxă), corpul (100-400 Hz, saturat) și subul (30-60 Hz), apoi
ecoul unei săli mari. Totul e în Re, ca să se lege între ele când se suprapun."""
import os, subprocess, wave
import numpy as np
SR = 44100
AICI = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "sunete")
rng = np.random.default_rng(24)
RE = 36.708  # Re1

def timp(d): return np.arange(int(SR * d)) / SR
def filtru(x, jos=0.0, sus=20000.0, panta=2):
	"""Trece-bandă lină (în frecvență)."""
	f = np.fft.rfftfreq(len(x), 1 / SR) + 1e-6
	h = 1 / np.sqrt(1 + (f / sus) ** (2 * panta))
	if jos: h = h / np.sqrt(1 + (jos / f) ** (2 * panta))
	return np.fft.irfft(np.fft.rfft(x) * h, len(x))
def satura(x, cat): return np.tanh(x * cat) / np.tanh(cat)
def zgomot(d): return rng.standard_normal(int(SR * d))
def coboara(f0, f1, iute, d):
	t = timp(d); return np.sin(2 * np.pi * (f1 * t + (f0 - f1) * (1 - np.exp(-t * iute)) / iute))
def alama(f, d, fc, detune=(-0.006, 0.0, 0.005)):
	"""„Braam”: fierăstraie dezacordate, făcute din armonice, cu filtrul `fc(t)` care se deschide."""
	t = timp(d); c = fc(t); s = np.zeros_like(t)
	for q in detune:
		faza = rng.uniform(0, 6.28)
		for k in range(1, int(min(60, 5000 / f)) + 1):
			s += np.sin(2 * np.pi * f * (1 + q) * k * t + faza * k) / k / (1 + (k * f / c) ** 4)
	return s / len(detune)
def metal(f, d, stinge, partiale=(1, 1.48, 2.09, 2.56, 3.39, 4.08, 5.43)):
	t = timp(d); return sum(np.sin(2 * np.pi * f * p * t + rng.uniform(0, 6)) * np.exp(-stinge * (1 + 0.45 * i) * t) / (1 + 0.5 * i) for i, p in enumerate(partiale))
class Pista:
	def __init__(s, d): s.x = np.zeros((int(SR * d), 2))
	def pune(s, m, t=0.0, v=1.0, pan=0.0):
		i = int(t * SR); n = min(len(m), len(s.x) - i)
		if n > 0: s.x[i:i + n, 0] += m[:n] * v * np.cos((pan + 1) * np.pi / 4); s.x[i:i + n, 1] += m[:n] * v * np.sin((pan + 1) * np.pi / 4)
	def sala(s, cat, rt=2.2, intunecat=3200):
		"""Ecoul: impuls stereo din zgomot care se stinge, fără sub (basul rămâne curat, la mijloc)."""
		n = len(s.x); t = timp(rt * 1.3)
		for c in (0, 1):
			ir = filtru(rng.standard_normal(len(t)) * np.exp(-6.9 * t / rt), 140, intunecat); ir[:int(0.018 * SR)] = 0; ir /= np.sqrt((ir ** 2).sum())
			N = 2 ** int(np.ceil(np.log2(n + len(ir))))
			s.x[:, c] += cat * np.fft.irfft(np.fft.rfft(s.x[:, c], N) * np.fft.rfft(ir, N), N)[:n]
	def scrie(s, nume, varf=-1.5, final=0.25, cat=1.3, prezenta=1.6, sub=0.75):
		"""Masterul: subul puțin mai jos, mediile și atacul în față (altfel bubuie, dar nu lovește), larg de la 200 Hz în sus
		(basul rămâne mono), apoi saturație."""
		x = s.x - s.x.mean(0)
		for c in (0, 1):
			x[:, c] = sub * filtru(x[:, c], 0, 70, 1) + filtru(x[:, c], 70, 20000, 1) + prezenta * filtru(x[:, c], 550, 9000, 1)
		lat = (x[:, 0] - x[:, 1]) / 2; mij = (x[:, 0] + x[:, 1]) / 2; lat = filtru(lat, 200) * 2.1
		x = np.stack([mij + lat, mij - lat], 1)
		if final: k = int(final * SR); x[-k:] *= np.linspace(1, 0, k)[:, None] ** 1.5
		x = satura(x / np.abs(x).max(), cat); x *= 10 ** (varf / 20) / np.abs(x).max(); w = nume + "_tmp.wav"
		with wave.open(w, "wb") as f:
			f.setnchannels(2); f.setsampwidth(2); f.setframerate(SR); f.writeframes((x * 32767).astype("<i2").tobytes())
		subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", w, "-c:a", "libvorbis", "-q:a", "6", os.path.join(AICI, nume + ".ogg")], check=True)
		os.remove(w)

def bubuitura(d, f0=150, f1=34, tare=1.0):
	t = timp(d)
	sub = coboara(f0, f1, 16, d) * np.exp(-2.6 * t / max(tare, 0.3))
	corp = satura(coboara(f0 * 1.9, f1 * 2, 22, d) * np.exp(-6 * t), 3.0)
	atac = filtru(zgomot(d), 900, 6500) * np.exp(-70 * t)
	buf = filtru(zgomot(d), 50, 420) * np.exp(-7 * t)
	return satura(sub * 1.1 + corp * 0.55 + buf * 1.1, 1.6) + atac * 0.35
def pocnet_metal(d=0.5):
	t = timp(d); return metal(146.8, d, 9) * 0.5 + filtru(zgomot(d), 1500, 5000) * np.exp(-55 * t) * 0.5

# --- suspansul (2,6 s): inima, drona care se deschide, vântul care urcă; se taie brusc, apoi e liniște
d = 2.6; t = timp(d); p = Pista(d); k = t / d
drona = alama(RE * 2, d, lambda t: 110 + 1500 * (t / d) ** 2.5) * (0.35 + 0.65 * k ** 1.5) * (1 - 0.35 * k * (0.5 + 0.5 * np.sin(2 * np.pi * np.cumsum(4 + 12 * k) / SR)))
p.pune(drona, 0, 0.8, -0.25); p.pune(alama(RE * 2 * 1.0595, d, lambda t: 100 + 900 * (t / d) ** 3) * k ** 2, 0, 0.55, 0.3)  # semitonul: neliniștea
p.pune(np.sin(2 * np.pi * np.cumsum(RE * 2 ** (k * 1.0)) / SR) * (0.4 + 0.5 * k), 0, 0.8)
for f0 in (147, 220, 294):  # urcă fără sfârșit
	p.pune(np.sin(2 * np.pi * np.cumsum(f0 * 2 ** (k ** 1.6)) / SR) * k ** 2.5, 0, 0.16, rng.uniform(-0.7, 0.7))
v = filtru(zgomot(d), 300, 5000) * k ** 4; p.pune(v, 0, 0.35, -0.6); p.pune(np.roll(v, 900), 0, 0.35, 0.6)
x = 0.0
while x < d - 0.2:
	for dt, vv in ((0, 1.0), (0.16, 0.7)): p.pune(bubuitura(0.4, 95, 42, 0.35), x + dt, vv * (0.8 + 0.4 * x / d))
	x += 0.66 - 0.32 * x / d
p.sala(0.45, 1.2); p.scrie("jackpot_suspans", -3, 0.012, 1.3, 2.6)

# --- ultima rolă se încuie: un zăvor greu
p = Pista(0.9); p.pune(bubuitura(0.6, 170, 48, 0.3), 0, 1); p.pune(pocnet_metal(0.6), 0, 0.8, -0.2); p.pune(pocnet_metal(0.4), 0.045, 0.4, 0.3); p.sala(0.35, 0.9); p.scrie("jackpot_zavor", -3)

# --- lovitura mare
def lovitura(d, note, fmax, extra):
	p = Pista(d); t = timp(d)
	p.pune(bubuitura(d, 190, 32, 1.5), 0, 1.5)
	p.pune(bubuitura(0.8, 110, 45, 0.4), 0.11, 0.4)
	for n, (r, v) in enumerate(note):
		b = satura(alama(RE * r, d, lambda t: 160 + fmax * np.exp(-1.5 * t) * np.minimum(1, t / 0.06)) * 1.4, 1.8) * np.minimum(1, t / 0.02) * np.exp(-1.15 * t)
		p.pune(b, 0, v, (-0.35, 0.35, 0.0)[n % 3])
	p.pune(metal(73.4, d, 1.6), 0, 0.35, 0.2); p.pune(filtru(zgomot(d), 2500, 8000) * np.exp(-3.2 * t), 0, 0.12, -0.5); p.pune(filtru(zgomot(d), 2500, 8000) * np.exp(-3.2 * t), 0.01, 0.12, 0.5)
	extra(p); p.sala(0.75, 2.8, 5200); return p
lovitura(4.2, [(1, 0.8), (2, 0.8), (3, 0.4)], 1500, lambda p: None).scrie("jackpot_lovitura", -1.5, 1.0, 1.7)

# --- fiecare literă: tobă mare + fier (în joc urcă în notă)
p = Pista(1.3); p.pune(bubuitura(1.1, 150, 40, 0.55), 0, 1.3); p.pune(pocnet_metal(0.8), 0, 0.75, 0.15); p.pune(satura(alama(RE * 4, 0.6, lambda t: 1600 * np.exp(-9 * t) + 120), 2) * np.exp(-6 * timp(0.6)), 0, 0.5)
p.sala(0.6, 1.5, 4800); p.scrie("jackpot_litera", -3, 0.3, 1.6)

# --- x50: încă o lovitură, pe cvintă, cu aur care se împrăștie
def aur(p):
	for i in range(26): p.pune(metal(RE * rng.choice([32, 40, 48, 64, 80]), 1.2, 5, (1, 2.76, 5.4)), 0.05 + 0.9 * rng.random() ** 1.6, 0.045, rng.uniform(-0.9, 0.9))
lovitura(3.6, [(1, 0.7), (1.5, 0.6), (2, 0.7), (4, 0.3)], 2300, aur).scrie("jackpot_x50", -1.5, 0.9, 1.7)

# --- numărătoarea (2,6 s): motorul care se turează + monede grele tot mai dese
def moneda(g=1.0):
	f = rng.uniform(900, 2100) / g; return metal(f, 0.35, 17, (1, 1.52, 2.33, 3.1)) + filtru(zgomot(0.35), 1500, 5000) * np.exp(-120 * timp(0.35)) * 0.6
d = 2.6; t = timp(d); k = t / d; p = Pista(d)
for r, v in ((1, 0.7), (2, 0.6), (3, 0.3), (4, 0.3)):
	f = RE * r * 2 ** (k * 7 / 12); ph = 2 * np.pi * np.cumsum(f) / SR; c = 150 + 1700 * k ** 2
	p.pune(sum(np.sin(q * ph) / q / (1 + (q * f / c) ** 4) for q in range(1, 30)) * (0.3 + 0.7 * k), 0, v * 0.7, (-0.4, 0.4, 0, 0.2)[r - 1])
x = 0.0
while x < d - 0.05:
	q = x / d; p.pune(bubuitura(0.25, 120 + 60 * q, 50 + 20 * q, 0.25), x, 0.4 + 0.35 * q); p.pune(moneda(), x, 0.22, rng.uniform(-0.6, 0.6)); x += 0.15 - 0.095 * q
p.pune(filtru(zgomot(d), 400, 5000) * k ** 4, 0, 0.3); p.sala(0.35, 1.0); p.scrie("jackpot_numarare", -4, 0.012, 1.3, 1.6)

# --- finalul: lovitura care se deschide în acord major, larg, cu clopote joase
def cor(p):
	d = 6.5; t = timp(d); env = np.minimum(1, t / 0.25) * np.exp(-0.42 * t)
	for i, (r, v) in enumerate(((2, 0.6), (3, 0.5), (4, 0.5), (5, 0.42), (6, 0.36), (8, 0.3), (10, 0.18))):
		for s in (-1, 1):
			p.pune(alama(RE * r, d, lambda t: 500 + 1300 * np.exp(-0.7 * t), (s * 0.004, s * -0.0025)) * env * (1 + 0.12 * np.sin(2 * np.pi * 4.6 * t + i)), 0, v * 0.75, s * (0.25 + 0.1 * i))
	for i, r in enumerate((8, 12, 16, 20, 16, 24)): p.pune(metal(RE * r, 3.0, 1.8, (1, 2.0, 2.76, 5.4)), 0.12 + i * 0.16, 0.16, (-0.6, 0.6)[i % 2])
lovitura(7.0, [(1, 0.8), (2, 0.6)], 1800, cor).scrie("jackpot_final", -1.5, 2.0, 1.7)

# --- munții de monede (buclă de 4 s: coada trece la început)
d = 4.0; p = Pista(d + 1.0)
for i in range(330): p.pune(moneda(rng.uniform(0.9, 2.2)), rng.random() * d, rng.uniform(0.05, 0.3) ** 1.3, rng.uniform(-0.95, 0.95))
for i in range(26): p.pune(filtru(zgomot(0.3), 60, 500) * np.exp(-16 * timp(0.3)), rng.random() * d, rng.uniform(0.3, 0.8), rng.uniform(-0.5, 0.5))
p.sala(0.25, 0.8, 4500); n = int(SR * d); c = p.x[n:].copy(); p.x = p.x[:n]; p.x[:len(c)] += c; p.scrie("jackpot_monede", -6, 0, 1.2, 0.0)

# --- iei banii: totul e tras înapoi, apoi o bufnitură scurtă
d = 1.5; p = Pista(d); q = 0.62; t = timp(q)
p.pune(filtru(zgomot(q), 120, 3500) * (t / q) ** 3, 0, 0.6); p.pune(np.sin(2 * np.pi * np.cumsum(RE * 2 * 2 ** (t / q * 1.6)) / SR) * (t / q) ** 2, 0, 0.6)
for i in range(40): p.pune(moneda(1.4), q * (1 - rng.random() ** 2) * 0.95, 0.12, rng.uniform(-0.8, 0.8))
p.pune(bubuitura(0.8, 140, 38, 0.5), q, 1.2); p.pune(pocnet_metal(0.5), q, 0.35); p.sala(0.3, 1.2); p.scrie("jackpot_iau", -3, 0.3, 1.5)
