# Dealurile și copacii din jurul spălătoriei (casino.tscn, nodul `Natura`; owner 23.12: „terenul de lângă clădiri pare cam
# gol, pune niște dealuri sau copaci”): două dealuri lângă clădirile vecine, unul lung în spatele lor, copaci de toamnă,
# brazi, tufe și bolovani pe ele, plus câțiva copaci printre blocurile de vizavi. Doar decor (dincolo de `Limite`).
# Niciun copac nu atinge o clădire sau alt copac (`_raza` = cât de lată îi e coroana). Patru bucăți (stânga, dreapta, spate,
# vizavi), ca jocul să deseneze doar ce ai în față.
#   blender --background --factory-startup --python tools/blender/casino_natura.py
# Aceleași axe ca strada (casino.py): originea = mijlocul fațadei, trotuarul din față la y -3,4…0, clădirile spre +Y.
import math
import os
import random
import sys

import bpy

sys.path.append(os.path.dirname(os.path.abspath(__file__)))
from mathutils import noise, Vector  # noqa: E402
from unelte import p, curata, cilindru, sfera, os_intre, uneste, exporta, _coloreaza  # noqa: E402

IARBA = (p("5b6d4e"), p("445d46"), p("7a7b59"))
SCOARTA = p("48313b")
TOAMNA = (p("a18463"), p("a56850"), p("904a40"), p("7a7b59"), p("7b383a"))
CETINA = (p("32453b"), p("445d46"), p("2a3c3d"))
PIATRA = (p("70706e"), p("5e5356"), p("7e8d87"))
# clădirile (x de la, până la, y până la): dealul urcă doar în jurul lor
CLADIRI = ((-22.0, -7.4, 14.0), (-7.4, 7.4, 23.5), (7.4, 21.0, 14.0))
X, Y = 58.0, 48.0
# golurile dintre blocurile de vizavi (casino.py, `strada`): mijlocul și lățimea
GOLURI = ((-11.77, 3.58), (9.01, 5.98), (30.15, 4.3))


def _urca(t):
	t = max(0.0, min(1.0, t))
	return t * t * (3 - 2 * t)


def _liber(x, y):
	"""Metri până la cea mai apropiată clădire (0 = în ea)."""
	return min(math.hypot(max(a - x, x - b, 0.0), max(y - c, 0.0)) for a, b, c in CLADIRI)


def inaltime(x, y):
	"""Dealul: jos la trotuar și lângă clădiri, sus în spate; la margini coboară la loc sub `Teren`."""
	h = 5.2 + 2.6 * noise.noise(Vector((x * 0.055, y * 0.055, 3.7))) + 0.7 * noise.noise(Vector((x * 0.17, y * 0.17, 8.1)))
	h *= _urca((y - 0.6) / 15.0) * _urca((_liber(x, y) + 1.0) / 9.0)
	h *= _urca((X - abs(x)) / 14.0) * _urca((Y - y) / 14.0)
	return h - 0.1


def _afara(x, y):
	"""Un punct al dealului căzut într-o clădire se mută pe cel mai apropiat perete din afară (dealul nu intră în camere)."""
	if _liber(x, y) > 0.0:
		return x, y
	locuri = []
	for a, b, c in CLADIRI:
		if a <= x <= b and y <= c:
			locuri += [(a - 0.03, y), (b + 0.03, y), (x, c + 0.03)]
	return min((q for q in locuri if _liber(*q) > 0.0), key=lambda q: math.hypot(q[0] - x, q[1] - y))


def _teren(piese, r):
	pas = 2.6
	fete = {c: ([], []) for c in IARBA}
	nx, ny = int(2 * X / pas), int((Y - 0.3) / pas)
	v = {}
	for i in range(nx + 1):
		for j in range(ny + 1):
			x, y = -X + i * pas, 0.3 + j * pas
			if 0 < i < nx and j > 0:
				x, y = x + r.uniform(-0.5, 0.5), y + r.uniform(-0.5, 0.5)
			inauntru = _liber(x, y) <= 0.0
			x, y = _afara(x, y)
			v[i, j] = (x, y, inaltime(x, y), inauntru)
	for i in range(nx):
		for j in range(ny):
			a, b, c, d = v[i, j], v[i + 1, j], v[i + 1, j + 1], v[i, j + 1]
			for tri in ((a, b, c), (a, c, d)) if (i + j) % 2 else ((a, b, d), (b, c, d)):
				if max(q[2] for q in tri) < -0.05 or all(q[3] for q in tri) or _liber(sum(q[0] for q in tri) / 3, sum(q[1] for q in tri) / 3) <= 0.0:
					continue
				mx, my = sum(q[0] for q in tri) / 3, sum(q[1] for q in tri) / 3
				n = noise.noise(Vector((mx * 0.12, my * 0.12, 1.3))) + r.uniform(-0.12, 0.12)
				vf, fc = fete[IARBA[1] if n > 0.2 else (IARBA[2] if n < -0.25 else IARBA[0])]
				fc.append((len(vf), len(vf) + 1, len(vf) + 2))
				vf.extend(q[:3] for q in tri)
	for cul, (vf, fc) in fete.items():
		me = bpy.data.meshes.new("Deal")
		me.from_pydata(vf, [], fc)
		me.update()
		ob = bpy.data.objects.new("Deal", me)
		bpy.context.scene.collection.objects.link(ob)
		_coloreaza(ob, cul)
		piese.append(ob)


def _raza(h, brad):
	"""Cât de departe de trunchi ajunge coroana."""
	return 0.2 * h + 0.3 if brad else 0.3 + 0.27 * h * 1.45


def _copac(piese, r, x, y, z, h):
	"""Copac de toamnă: trunchi puțin strâmb, trei crengi, coroana din bulgări mici."""
	vx, vy, vz = x + r.uniform(-0.3, 0.3), y + r.uniform(-0.3, 0.3), z + h * 0.55
	piese.append(os_intre("Trunchi", (x, y, z - 0.5), (vx, vy, vz), 0.032 * h, SCOARTA, laturi=6))
	raza = h * 0.27
	culori = r.sample(TOAMNA, 3)
	for k in range(3):
		a = k * 2.1 + r.uniform(0, 1)
		cap = (vx + raza * 0.9 * math.cos(a), vy + raza * 0.9 * math.sin(a), vz + h * r.uniform(0.1, 0.22))
		piese.append(os_intre("Creanga", (x * 0.3 + vx * 0.7, y * 0.3 + vy * 0.7, z + h * 0.4), cap, 0.014 * h, SCOARTA, laturi=4))
	for k in range(8):
		a, d = k * 0.8 + r.uniform(0, 0.6), r.uniform(0.25, 0.8) * raza
		piese.append(sfera("Frunze", raza * r.uniform(0.44, 0.65), (vx + d * math.cos(a), vy + d * math.sin(a), vz + h * r.uniform(0.02, 0.36)),
			r.choice(culori), scara=(1, 1, 0.78), segmente=6, inele=4))


def _brad(piese, r, x, y, z, h):
	piese.append(cilindru("Trunchi brad", 0.03 * h, 0.012 * h, h * 0.8, (x, y, z + h * 0.35), SCOARTA, laturi=5))
	for k in range(5):
		t = k / 5
		piese.append(cilindru("Cetina", (1 - t) * h * 0.2 + 0.2, 0.04, h * 0.3, (x + r.uniform(-0.08, 0.08), y + r.uniform(-0.08, 0.08),
			z + h * (0.26 + 0.17 * k)), r.choice(CETINA), laturi=7, rot=(r.uniform(-0.05, 0.05), r.uniform(-0.05, 0.05), r.uniform(0, 1))))


def natura(cale):
	curata()
	noise.seed_set(5)
	r = random.Random(23)
	parti = {"Teren": [], "Stanga": [], "Dreapta": [], "Spate": [], "Vizavi": []}
	_teren(parti["Teren"], r)
	pusi = []

	def parte(x, y):
		return parti["Stanga" if x < -21.0 else ("Dreapta" if x > 20.0 else "Spate")]

	def planteaza(x, y, h, brad):
		raza = _raza(h, brad)
		if _liber(x, y) < raza + 0.25 or any(math.hypot(x - a, y - b) < raza + q + 0.1 for a, b, q in pusi):
			return False
		pusi.append((x, y, raza))
		(_brad if brad else _copac)(parte(x, y), r, x, y, inaltime(x, y), h)
		return True

	# câțiva copaci puși de mână, aproape de trotuar, de o parte și de alta (îi vezi de lângă ziduri)
	for x, y, h, brad in ((-25.6, 4.4, 6.5, False), (-31.6, 3.4, 5.4, False), (-28.6, 9.6, 9.0, True), (-37.5, 5.5, 7.0, False),
			(24.4, 4.2, 6.2, False), (27.8, 9.4, 8.6, True), (30.6, 3.8, 6.4, False), (36.6, 4.8, 5.8, False)):
		if not planteaza(x, y, h, brad):
			raise ValueError("copacul de la (%s, %s) n-are loc" % (x, y))
	# restul la întâmplare, pe dealuri: pâlcuri de brazi și copaci de toamnă
	pus = 0
	for _ in range(4000):
		if pus >= 46:
			break
		x, y = r.uniform(-50, 50), r.uniform(4.5, 37.0)
		brad = noise.noise(Vector((x * 0.07, y * 0.07, 11.0))) > 0.0
		pus += planteaza(x, y, r.uniform(6.5, 11.0) if brad else r.uniform(5.0, 7.5), brad)
	# tufe, bolovani și smocuri de iarbă înaltă, mai mult spre trotuar
	for k in range(100):
		x = r.choice((-1, 1)) * r.uniform(22.6, 52.0)
		y = 0.9 + 14.0 * r.random() ** 1.6
		z = inaltime(x, y)
		if any(math.hypot(x - a, y - b) < 0.9 for a, b, _q in pusi):
			continue  # nu în trunchi
		piese = parte(x, y)
		if k % 4 == 0:
			for _j in range(3):
				piese.append(sfera("Tufa", r.uniform(0.3, 0.6), (x + r.uniform(-0.4, 0.4), y + r.uniform(-0.3, 0.3), z + 0.2),
					r.choice(CETINA[:2] + (TOAMNA[3], TOAMNA[1])), scara=(1, 1, 0.8), segmente=6, inele=4))
		elif k % 9 == 1:
			piese.append(sfera("Bolovan", r.uniform(0.25, 0.7), (x, y, z + 0.08), r.choice(PIATRA), scara=(1.2, 0.9, 0.65), segmente=6, inele=4))
		else:
			for _j in range(4):
				h = r.uniform(0.25, 0.55)
				piese.append(cilindru("Smoc", 0.07, 0.0, h, (x + r.uniform(-0.3, 0.3), y + r.uniform(-0.3, 0.3), z + h / 2 - 0.04),
					r.choice(IARBA[1:]), laturi=4, rot=(r.uniform(-0.25, 0.25), r.uniform(-0.25, 0.25), 0)))
	# vizavi: câte un brad subțire în golurile dintre blocuri, cât să încapă
	for x, lat in GOLURI:
		h = min((lat / 2 - 0.45) / 0.2, 9.0)
		_brad(parti["Vizavi"], r, x, -18.5, -0.1, h)
		_brad(parti["Vizavi"], r, x, -23.0, -0.1, h * 0.85)
	for nume, piese in parti.items():
		uneste(piese, nume)
	exporta(os.path.join(cale, "casino_natura.glb"))


if __name__ == "__main__":
	natura(os.path.join(os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))), "models"))
