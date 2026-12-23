# Dealurile și copacii din jurul spălătoriei (casino.tscn, nodul `Natura`; owner 23.12: „terenul de lângă clădiri pare cam
# gol, pune niște dealuri sau copaci”): două dealuri lângă clădirile vecine, unul lung în spatele lor, copaci de toamnă,
# brazi, tufe și bolovani pe ele, plus câțiva copaci printre blocurile de vizavi. Doar decor (dincolo de `Limite`).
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
X, Y = 60.0, 58.0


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
	h *= _urca((X - abs(x)) / 14.0) * _urca((Y - y) / 16.0)
	return h - 0.1


def _teren(piese, r):
	pas = 2.0
	fete = {c: ([], []) for c in IARBA}
	nx, ny = int(2 * X / pas), int((Y - 0.3) / pas)
	v = {}
	for i in range(nx + 1):
		for j in range(ny + 1):
			x, y = -X + i * pas, 0.3 + j * pas
			if 0 < i < nx and j > 0:
				x, y = x + r.uniform(-0.5, 0.5), y + r.uniform(-0.5, 0.5)
			v[i, j] = (x, y, inaltime(x, y))
	for i in range(nx):
		for j in range(ny):
			a, b, c, d = v[i, j], v[i + 1, j], v[i + 1, j + 1], v[i, j + 1]
			for tri in ((a, b, c), (a, c, d)) if (i + j) % 2 else ((a, b, d), (b, c, d)):
				if max(q[2] for q in tri) < -0.05 or max(_liber(q[0], q[1]) for q in tri) <= 0.0:
					continue
				mx, my = sum(q[0] for q in tri) / 3, sum(q[1] for q in tri) / 3
				n = noise.noise(Vector((mx * 0.12, my * 0.12, 1.3))) + r.uniform(-0.12, 0.12)
				vf, fc = fete[IARBA[1] if n > 0.2 else (IARBA[2] if n < -0.25 else IARBA[0])]
				fc.append((len(vf), len(vf) + 1, len(vf) + 2))
				vf.extend(tri)
	for cul, (vf, fc) in fete.items():
		me = bpy.data.meshes.new("Deal")
		me.from_pydata(vf, [], fc)
		me.update()
		ob = bpy.data.objects.new("Deal", me)
		bpy.context.scene.collection.objects.link(ob)
		_coloreaza(ob, cul)
		piese.append(ob)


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
	for k in range(9):
		a, d = k * 0.8 + r.uniform(0, 0.6), r.uniform(0.25, 0.85) * raza
		piese.append(sfera("Frunze", raza * r.uniform(0.42, 0.68), (vx + d * math.cos(a), vy + d * math.sin(a), vz + h * r.uniform(0.02, 0.36)),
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
	piese = []
	_teren(piese, r)
	pusi = []

	def incape(x, y, dist):
		if any(math.hypot(x - a, y - b) < dist for a, b in pusi):
			return False
		pusi.append((x, y))
		return True

	# câțiva copaci puși de mână, aproape de trotuar, de o parte și de alta (îi vezi de lângă ziduri)
	for x, y, h, brad in ((-25.5, 4.2, 6.5, False), (-31.0, 3.0, 5.2, False), (-28.5, 9.5, 9.0, True), (-37.0, 5.5, 7.4, False),
			(24.5, 3.8, 6.0, False), (27.8, 8.0, 8.6, True), (31.0, 3.4, 6.8, False), (37.5, 4.5, 5.6, False)):
		pusi.append((x, y))
		(_brad if brad else _copac)(piese, r, x, y, inaltime(x, y), h)
	# restul la întâmplare, pe dealuri: pâlcuri de brazi și copaci de toamnă
	pus = 0
	for _ in range(3000):
		if pus >= 62:
			break
		x, y = r.uniform(-54, 54), r.uniform(4.0, 46.0)
		if _liber(x, y) < 3.4 or not incape(x, y, 3.6):
			continue
		pus += 1
		if noise.noise(Vector((x * 0.07, y * 0.07, 11.0))) > 0.0:
			_brad(piese, r, x, y, inaltime(x, y), r.uniform(6.5, 11.0))
		else:
			_copac(piese, r, x, y, inaltime(x, y), r.uniform(5.0, 8.0))
	# tufe, bolovani și smocuri de iarbă înaltă, mai mult spre trotuar
	for k in range(120):
		x = r.choice((-1, 1)) * r.uniform(22.6, 52.0)
		y = 0.9 + 14.0 * r.random() ** 1.6
		z = inaltime(x, y)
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
	# vizavi: copaci în curțile dintre blocuri (blocurile sunt la x -40…40, din 20 în 20, late de 16)
	for k in range(6):
		x = -50 + k * 20
		_brad(piese, r, x + r.uniform(-0.4, 0.4), -r.uniform(18.0, 19.5), -0.1, r.uniform(7.0, 10.0))
		_copac(piese, r, x + r.uniform(-0.4, 0.4), -r.uniform(23.5, 25.0), -0.1, r.uniform(5.5, 7.5))
	uneste(piese, "Natura")
	exporta(os.path.join(cale, "casino_natura.glb"))


if __name__ == "__main__":
	natura(os.path.join(os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))), "models"))
