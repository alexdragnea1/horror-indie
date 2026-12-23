# Oamenii din camera de joc din spatele spălătoriei („Casino”): cei 5 jucători de la masa de poker și bătrâna de la
# casă (îți schimbă banii pe jetoane). Îi cheamă casino.py (toate modelele casino-ului):
#   blender --background --factory-startup --python tools/blender/casino.py -- oameni
# Axe Blender: Z în sus, fața spre -Y (în Godot devine +Z). Toți stau jos; originea = podeaua de sub mijlocul șezutului.
# Piese (pentru animația din cod, vezi scripts/om_la_masa.gd):
#   `Corp` (originea în bazin) → `Cap` (originea în gât), `BratD`/`BratS` (originea în umăr) → `AntebratD`/`AntebratS`
#   (originea în cot) → punctul gol `Mana` (între degete); fumătorii au `Tigara` (sau trabucul) în mâna dreaptă, cu `Jar`.
# Modelați cu antebrațele pe masă (`masa` = înălțimea mesei), palmele pe postav: așa e și poza lor de repaus.
# D = dreapta lor = -X.
import math
import os
import random
import sys

import bpy
from mathutils import Vector

sys.path.append(os.path.dirname(os.path.abspath(__file__)))
from unelte import p, curata, cub, cilindru, sfera, os_intre, inel, uneste, exporta, trunchi, suprafata, muleaza, placa, petic, PALETA  # noqa: E402
from coven import _lerp, _parinte  # noqa: E402

NEGRU = p("262d2f")
ALB = p("83b3b0")
AUR = p("a18463")
AUR_UMBRA = p("a56850")


def _punct(nume, loc, parinte):
	"""Un punct gol (Empty) legat de `parinte`: în Godot devine un Node3D cu numele ăsta (`Mana`)."""
	ob = bpy.data.objects.new(nume, None)
	bpy.context.scene.collection.objects.link(ob)
	ob.location = loc
	bpy.context.view_layer.update()
	_parinte(ob, parinte)
	return ob


def _add(a, b):
	return tuple(x + y for x, y in zip(a, b))


def _scade(a, b):
	return tuple(x - y for x, y in zip(a, b))


def _norm(v):
	l = math.sqrt(sum(x * x for x in v))
	return tuple(x / l for x in v)


def _intre(tabel, x):
	"""Valoarea la `x` dintr-un tabel [(x, valoare), ...], liniar între puncte."""
	if x <= tabel[0][0]:
		return tabel[0][1]
	for (a, va), (b, vb) in zip(tabel, tabel[1:]):
		if x <= b:
			return va + (vb - va) * (x - a) / (b - a)
	return tabel[-1][1]


def _inel_la(inele, z):
	"""Inelul (y, rx, ry) de la înălțimea `z` al unei forme (z, y, rx, ry)."""
	return tuple(_intre([(i[0], i[j]) for i in inele], z) for j in (1, 2, 3))


# ---------------------------------------------------------------------------------------------------------------
# Capul
# ---------------------------------------------------------------------------------------------------------------

def _par_mulat(piese, nume, P, fata, unghiuri, jos, sus, gros, culoare):
	"""Păr / barbă mulate pe cap: `unghiuri` = de la 0 (fața) la 360, `jos(a)` / `sus(a)` = între ce înălțimi (a = 0 în față, 180 la
	ceafă), `gros` = cât stă în afara pielii. Marginile intră în cap, deci nu se vede nicio crăpătură."""
	creste = max(i[0] for i in fata)

	def punct(a, z, g):
		z = min(z, creste)
		y, rx, ry = _inel_la(fata, z)
		u = math.radians(a - 90.0)
		k = 0.0 if creste - z < 1e-5 else 1.0
		# lipit de capul adevărat (raza din mijlocul capului prin punct), nu de elipsa teoretică: inelele feței stau puțin înclinate
		tinta = Vector(P(math.cos(u) * rx * k, y + math.sin(u) * ry * k, z))
		mijloc = Vector(P(0.0, y, max(0.08, min(0.17, z))))
		d = (tinta - mijloc).normalized()
		loc = DETALII["cap"].ray_cast(mijloc, d)[0]
		return tuple((loc if loc is not None else tinta) + d * g)

	# rândurile trec exact prin inelele feței (acolo se frânge capul), altfel pielea iese prin păr
	praguri = [0.2, 0.22, 0.24, 0.255, 0.27, 0.278, creste]

	def randuri_z(z0, z1):
		q = [z0 + max(0.0, min(0.2, z1) - z0) * i / 4.0 for i in range(5)] + [min(z1, max(z0, v)) for v in praguri]
		return [min(z, z1) for z in q]

	coloane = []
	for a in unghiuri:
		s = min(a % 360, 360 - a % 360)
		z1 = min(sus(s), creste)
		z0 = min(jos(s), z1 - 0.002)
		c = [punct(a, z0, -0.006)] + [punct(a, z, gros) for z in randuri_z(z0, z1)]
		if any(sus(min(q % 360, 360 - q % 360)) < creste - 1e-5 for q in unghiuri):
			c.append(punct(a, z1, -0.006))
		coloane.append(c)
	inchis = abs((unghiuri[-1] - unghiuri[0]) - 360) < (unghiuri[1] - unghiuri[0]) + 1e-6
	if not inchis:
		for i, u in ((0, unghiuri[0]), (-1, unghiuri[-1])):  # capetele benzii intră și ele în cap
			s = min(u % 360, 360 - u % 360)
			z0, z1 = jos(s), min(sus(s), creste)
			coloane[i] = [punct(u, z0 + (z1 - z0) * min(1.0, k / (len(coloane[i]) - 1)), -0.006) for k in range(len(coloane[i]))]
	piese.append(petic(nume, coloane, culoare, inchis))


def _perciuni(piese, P, fata, culoare):
	for a0, a1 in ((60, 78), (282, 300)):
		_par_mulat(piese, "Perciune", P, fata, [a0 + (a1 - a0) * k / 3 for k in range(4)], lambda a: 0.142, lambda a: 0.215, 0.006, culoare)


def _brat_ochelari(piese, P, k, fy, z, culoare):
	"""De la colțul ramei, pe lângă tâmplă, până după ureche."""
	piese.append(os_intre("Brat ochelari", P(0.054 * k, fy - 0.006, z), P(0.088 * k, -0.05, z), 0.0034, culoare, laturi=4))
	piese.append(os_intre("Brat ochelari", P(0.088 * k, -0.052, z), P(0.09 * k, 0.012, z), 0.0034, culoare, laturi=4))


# Linia părului scurt: (unghi de la față, înălțime): fruntea, tâmpla, perciunele, urechea liberă, ceafa
LINIA_PARULUI = [(0, 0.243), (24, 0.243), (42, 0.226), (58, 0.196), (66, 0.158), (76, 0.158), (82, 0.2), (106, 0.2), (114, 0.13), (150, 0.1), (180, 0.092)]


def _maimuta(piese, P, fy, s):
	"""Fața de maimuță (cimpanzeu, pentru maimuțele de la Taxe din primarie.py): botul ieșit în față cu nările mari și
	gura lată, arcada groasă peste ochi, urechile mari și rotunde, în lături. Ochii, ochelarii și blana de pe cap
	(`stil_par` "blana") le pune _cap, ca la oameni. Botul e jos (sub 0,14), ca ochelarii să nu intre în el."""
	piele, umbra = s["piele"], s["piele_umbra"]
	bot = sfera("Bot", 0.05, P(0, fy - 0.012, 0.098), piele, scara=(1.25, 0.85, 0.85), segmente=10, inele=6)
	piese.append(bot)
	pe_bot = suprafata([bot])
	for k in (-1, 1):
		piese.append(sfera("Nara", 0.008, P(0.014 * k, fy - 0.051, 0.118), NEGRU, scara=(1.0, 0.6, 0.7), segmente=6, inele=3))
	for nume, lat, adanc, z, inalt, cul in (("Gura", 0.084, 0.0, 0.083, 0.007, NEGRU), ("Buza", 0.066, 0.001, 0.0725, 0.012, umbra)):
		g = P(0, 0, z)
		piese.append(muleaza(cub(nume, (lat, 0.008, inalt), (g[0], -adanc, g[2]), cul), pe_bot, pas=0.012))
	# arcada: deasupra ramei de sus a ochelarilor (0,185), nu peste ea
	piese.append(sfera("Arcada", 0.06, P(0, fy + 0.006, 0.2), umbra, scara=(1.12, 0.38, 0.2), segmente=12, inele=6))
	for k in (-1, 1):
		piese.append(sfera("Ureche mare", 0.042, P(0.112 * k, 0.015, 0.165), piele, scara=(0.32, 0.8, 1.0), segmente=8, inele=5))
		piese.append(sfera("Ureche inauntru", 0.026, P(0.122 * k, 0.012, 0.163), umbra, scara=(0.2, 0.8, 1.0), segmente=6, inele=4))


def _cap(piese, gat, s, r):
	"""Fața trasă prin inele (ca la baba / bețiv), apoi părul, pălăria, ochelarii după stil. `gat` = baza capului."""
	gx, gy, gz = gat
	piele, umbra = s["piele"], s["piele_umbra"]
	gras = s.get("gras", 0.0)    # fălci, gușă
	slab = s.get("slab", 0.0)    # obraji supți
	fem = s.get("femeie", False)

	def P(x, y, z):
		return (gx + x, gy + y, gz + z)

	maimuta = s.get("maimuta", False)  # maimuțele de la Taxe (primarie.py): blană, bot, urechi mari, arcadă
	blana = s.get("blana", piele)
	piese.append(os_intre("Gat", P(0, 0.012, -0.03), P(0, -0.005, 0.07), 0.056 + 0.012 * gras - (0.008 if fem else 0), blana, laturi=8))
	l = 1.0 - 0.12 * slab
	g = 1.0 + 0.16 * gras
	fata = [  # (z, y centru, rx, ry)
		(0.035, -0.035, 0.0, 0.0), (0.045, -0.035, 0.04 * g, 0.04), (0.07, -0.025, 0.066 * g * l * (1 + 0.1 * gras), 0.074 * g),
		(0.11, -0.012, 0.079 * g * l, 0.092), (0.155, -0.006, 0.083 * (1 + 0.06 * gras), 0.098), (0.2, 0.0, 0.083, 0.098),
		(0.24, 0.006, 0.074, 0.088), (0.27, 0.012, 0.05, 0.062), (0.285, 0.014, 0.0, 0.0),
	]
	if fem:
		fata = [(z, y, rx * 0.92, ry * 0.95) for z, y, rx, ry in fata]
	ob_fata = trunchi("Fata", [(P(0, y, z), rx, ry) for z, y, rx, ry in fata], piele, laturi=12)
	piese.append(ob_fata)
	arbore = suprafata([ob_fata])
	DETALII["cap"] = arbore

	def F(ob):  # detaliu mulat pe față (făcut cu y măsurat de la piele, vezi `muleaza`)
		piese.append(muleaza(ob, arbore, pas=0.013))

	def Q(x, adanc, z):
		return (gx + x, -adanc, gz + z)
	fy = -0.1 * (0.95 if fem else 1.0)  # fața din față, la înălțimea ochilor
	# urechile
	for k in (-1, 1):
		piese.append(sfera("Ureche", 0.026, P(0.083 * k * (0.93 if fem else 1), 0.01, 0.17), piele, scara=(0.45, 0.8, 1.0), segmente=6, inele=4))
	if maimuta:
		_maimuta(piese, P, fy, s)
	else:
		# nasul
		n = s.get("nas", 1.0)
		piese.append(trunchi("Nas", [(P(0, fy + 0.008, 0.19), 0.011, 0.01), (P(0, fy - 0.012 * n, 0.158), 0.018 * n, 0.015),
			(P(0, fy - 0.022 * n, 0.137), 0.022 * n, 0.018), (P(0, fy - 0.012 * n, 0.126), 0.0, 0.0)], umbra if s.get("nas_rosu") else piele, laturi=6))
		piese += [
			cub("Nara", (0.01, 0.01, 0.005), P(0.011, fy - 0.012 * n, 0.128), umbra),
			cub("Nara", (0.01, 0.01, 0.005), P(-0.011, fy - 0.012 * n, 0.128), umbra),
		]
		# gura
		buze = s.get("buze", umbra)
		F(cub("Gura", (0.042, 0.006, 0.007), Q(0, 0.001, 0.106), NEGRU if s.get("gura_deschisa") else s.get("gura", umbra)))
		F(cub("Buza", (0.046, 0.01, 0.009 if fem else 0.006), Q(0, 0.001, 0.096), buze))
		if fem:
			F(cub("Buza", (0.04, 0.01, 0.007), Q(0, 0.001, 0.114), buze))
	# ochii, sprâncenele
	for k in (-1, 1):
		x = 0.033 * k
		F(cub("Orbita", (0.034, 0.006, 0.022), Q(x, 0.0, 0.17), umbra))
		F(cub("Ochi", (0.026, 0.006, 0.012), Q(x, 0.0025, 0.168), ALB))
		F(cub("Pupila", (0.011, 0.004, 0.011), Q(x - 0.003 * k, 0.006, 0.167), NEGRU))
		F(cub("Spranceana", (0.036, 0.01, 0.009), Q(x * 1.05, 0.003, 0.19 + s.get("spranceana", 0.0) * (1 if k > 0 else 0.4)),
			s.get("par_sprancene", s["par"]), rot=(0, s.get("incruntat", 0.12) * k, 0)))
		if slab > 0.3:
			F(cub("Pomet", (0.004, 0.004, 0.034), Q(0.052 * k, 0.0, 0.118), umbra, rot=(0, 0.45 * k, 0)))
		if fem:
			F(sfera("Obraz", 0.011, Q(0.05 * k, 0.0, 0.14), p("904a40"), scara=(1, 0.2, 0.8), segmente=6, inele=4))
			F(cub("Gene", (0.03, 0.006, 0.006), Q(x, 0.004, 0.177), NEGRU))
		if s.get("riduri"):
			F(cub("Rid", (0.003, 0.004, 0.04), Q(0.035 * k, 0.0, 0.115), umbra, rot=(0, -0.35 * k, 0)))
			F(cub("Rid ochi", (0.014, 0.004, 0.003), Q(0.056 * k, 0.0, 0.165), umbra))
	if gras > 0.3:
		piese.append(trunchi("Gusa", [(P(0, -0.024, 0.085), 0.064 * g, 0.066 * g), (P(0, -0.024, 0.045), 0.062 * g, 0.056 * g),
			(P(0, -0.006, -0.005), 0.056 + 0.014 * gras, 0.056 + 0.01 * gras)], piele, laturi=12))
	# mustață, barbă, țepi
	if s.get("mustata"):
		F(cub("Mustata", (0.056, 0.012, 0.012), Q(0, 0.005, 0.118), s["mustata"]))
		for k in (-1, 1):
			F(cub("Mustata", (0.016, 0.012, 0.022), Q(0.028 * k, 0.005, 0.106), s["mustata"], rot=(0, 0.3 * k, 0)))
	if s.get("barba"):  # de la un perciune la altul, sub gură și sub bărbie
		_par_mulat(piese, "Barba", P, fata, range(-96, 97, 12), lambda a: _intre([(0, 0.046), (50, 0.052), (96, 0.1)], a),
			lambda a: _intre([(0, 0.089), (22, 0.09), (36, 0.124), (62, 0.132), (78, 0.172), (96, 0.172)], a), 0.007, s["barba"])
	if s.get("barbison"):  # cioc: barbă doar pe bărbie, legată de mustață pe lângă gură
		F(placa("Barbison", [(gx + x, gz + z) for x, z in ((-0.03, 0.086), (0.03, 0.086), (0.024, 0.062), (0.012, 0.048), (-0.012, 0.048),
			(-0.024, 0.062))], 0.01, 0.0, s["barbison"]))
		for k in (-1, 1):
			F(cub("Barbison", (0.01, 0.012, 0.034), Q(0.027 * k, 0.003, 0.098), s["barbison"]))
	if s.get("lupa"):  # lupa de bijutier ridicată pe frunte, pe o bandă elastică în jurul capului
		piese.append(trunchi("Banda lupa", [(P(0, 0.003, 0.219), 0.084, 0.098), (P(0, 0.005, 0.237), 0.08, 0.094)], NEGRU, laturi=12, capete=False))
		piese.append(cilindru("Lupa", 0.02, 0.016, 0.045, P(0.03, fy - 0.02, 0.24), NEGRU, laturi=8, rot=(1.25, 0, 0)))
		piese.append(cilindru("Lentila lupa", 0.016, 0.016, 0.004, P(0.03, fy - 0.042, 0.248), p("438b88"), laturi=8, rot=(1.25, 0, 0)))
	if s.get("mustata_potcoava"):  # mustață „potcoavă” (cowboy): coborâtă pe lângă gură până la bărbie
		for k in (-1, 1):
			F(cub("Mustata", (0.014, 0.012, 0.06), Q(0.03 * k, 0.004, 0.085), s["mustata_potcoava"], rot=(0, 0.12 * k, 0)))
	if s.get("perciuni"):
		_perciuni(piese, P, fata, s["perciuni"])
	if s.get("scobitoare"):  # scobitoare în colțul gurii
		piese.append(os_intre("Scobitoare", P(-0.012, fy + 0.004, 0.103), P(-0.05, fy - 0.035, 0.094), 0.0025, p("a18463"), laturi=4))
	if s.get("tepi"):  # barbă nerasă: puncte pe bărbie și pe fălci, lipite de piele
		for k in range(26):
			u = math.pi * (0.12 + 0.76 * k / 25)
			F(cub("Tep", (0.005, 0.004, 0.005), Q(math.cos(u) * 0.062 * g * l, 0.0, 0.062 + 0.03 * abs(math.cos(u)) + r.uniform(0, 0.026)), s["tepi"]))
	# părul
	par = s["par"]
	stil = s.get("stil_par", "scurt")
	# sub pălărie părul se oprește la bor (altfel iese prin calotă)
	pana_la = {"fedora": 0.252, "cowboy": 0.24, "sapca": 0.24, "baseball": 0.212}.get(s.get("palarie"), 0.3)
	if stil == "scurt":
		_par_mulat(piese, "Par", P, fata, range(0, 360, 12), lambda a: _intre(LINIA_PARULUI, a) - (0.004 if a < 30 else 0), lambda a: pana_la, 0.013, par)
	elif stil == "spate":  # pieptănat pe spate, cu gel
		piese.append(trunchi("Par", [(P(0, -0.08, 0.24), 0.06, 0.02), (P(0, -0.04, 0.275), 0.08, 0.04), (P(0, 0.03, 0.27), 0.088, 0.06),
			(P(0, 0.08, 0.22), 0.082, 0.05), (P(0, 0.1, 0.16), 0.06, 0.03)], par, laturi=10, ref=(1, 0, 0)))
		_par_mulat(piese, "Par", P, fata, range(0, 360, 12), lambda a: _intre(LINIA_PARULUI, a), lambda a: 0.3, 0.008, par)
	elif stil == "chel":  # chel în creștet, smocuri pe laterale și la ceafă
		_par_mulat(piese, "Par", P, fata, range(66, 295, 12), lambda a: _intre([(66, 0.172), (80, 0.19), (106, 0.19), (114, 0.13), (150, 0.105), (180, 0.1)], a),
			lambda a: _intre([(66, 0.205), (90, 0.224), (140, 0.214), (180, 0.204)], a), 0.013, par)
	elif stil == "ras":
		_par_mulat(piese, "Par", P, fata, range(0, 360, 12), lambda a: _intre(LINIA_PARULUI, a), lambda a: pana_la, 0.008, par)
	elif stil == "permanent":  # bucle mari, umflate (bătrâna de la casă)
		for k in range(22):
			u = r.uniform(0, math.tau)
			v = r.uniform(-0.15, 1.2)
			c = P(math.cos(u) * 0.09 * math.cos(v * 0.9), 0.03 + math.sin(u) * 0.085 * math.cos(v * 0.9) + 0.02,
				0.2 + math.sin(v * 0.9) * 0.08)
			if c[1] - gy < -0.06 and c[2] - gz < 0.24:
				continue  # fața rămâne liberă
			piese.append(sfera("Bucla", 0.038 + r.uniform(0, 0.012), c, par if k % 3 else s.get("par_suvita", par), segmente=6, inele=4))
		piese.append(sfera("Par", 0.094, P(0, 0.025, 0.22), par, scara=(1.05, 1.05, 0.8), segmente=10, inele=6))
		for k in range(6):  # buclele din față, pe linia frunții (altfel rămânea un petic chel)
			u = (k - 2.5) * 0.42
			piese.append(sfera("Bucla", 0.031, P(math.sin(u) * 0.078, 0.004 - math.cos(u) * 0.07, 0.262), par if k % 3 else s.get("par_suvita", par),
				segmente=6, inele=4))
	elif stil == "blana":  # maimuța: blana acoperă creștetul, ceafa și obrajii; fața (pielea) iese în față
		piese.append(sfera("Par", 0.1, P(0, 0.025, 0.19), par, scara=(1.05, 1.0, 1.0), segmente=10, inele=7))
		# fruntea: blana coboară până deasupra arcadei (fără ea păreau chele); în dreptul ochilor rămâne în spatele feței
		piese.append(sfera("Frunte", 0.095, P(0, -0.005, 0.238), par, scara=(1.0, 1.0, 0.62), segmente=10, inele=6))
		for k in (-1, 1):  # favoriții: blana coboară pe lângă față
			piese.append(sfera("Favorit", 0.045, P(0.07 * k, -0.035, 0.12), par, scara=(0.6, 0.9, 1.1), segmente=6, inele=4))
		for k in range(5):  # smocuri zbârlite în creștet
			u = (k - 2) * 0.35
			piese.append(cub("Smoc", (0.03, 0.03, 0.04), P(0.045 * math.sin(u), 0.02 + 0.03 * math.cos(u), 0.29), par,
				rot=(r.uniform(-0.4, 0.4), r.uniform(-0.4, 0.4), u)))
	elif stil == "voluminos":  # buclat, lung, până pe umeri (femeia)
		piese.append(sfera("Par", 0.1, P(0, 0.03, 0.215), par, scara=(1.05, 1.0, 0.85), segmente=10, inele=7))
		piese.append(sfera("Crestet", 0.08, P(0, -0.006, 0.25), par, scara=(1.0, 1.08, 0.58), segmente=10, inele=6))
		for k in range(16):
			u = math.pi * (-0.2 + 1.4 * k / 15)
			start = P(math.cos(u) * 0.088, 0.02 + math.sin(u) * 0.08, 0.22)
			jos = _add(start, (math.cos(u) * 0.05, math.sin(u) * 0.045 + 0.02, -0.26 + r.uniform(-0.03, 0.03)))
			mij = _add(_lerp(start, jos, 0.5), (math.cos(u) * 0.035, math.sin(u) * 0.03, 0))
			piese.append(trunchi("Bucla", [(start, 0.024, 0.02), (mij, 0.032, 0.026), (jos, 0.018, 0.014)],
				par if k % 3 else s.get("par_suvita", par), laturi=6, ref=(math.cos(u), math.sin(u), 0)))
		piese.append(trunchi("Breton", [(P(-0.078, -0.03, 0.25), 0.022, 0.012), (P(-0.045, -0.072, 0.25), 0.026, 0.013), (P(0, -0.09, 0.252), 0.028, 0.013),
			(P(0.045, -0.072, 0.25), 0.026, 0.013), (P(0.078, -0.03, 0.25), 0.022, 0.012)], par, laturi=5, ref=(0, 0, 1)))
	elif stil == "ciufulit":  # negru, ciufulit, cu șuvițe ridicate în toate părțile și bretonul în ace (Parry Hotter)
		piese.append(sfera("Par", 0.098, P(0, 0.012, 0.222), par, scara=(1.04, 1.04, 0.86), segmente=10, inele=7))
		piese.append(sfera("Ceafa", 0.082, P(0, 0.05, 0.15), par, scara=(1.0, 0.75, 0.9), segmente=8, inele=5))
		for k in range(18):
			u = r.uniform(0, math.tau)
			v = r.uniform(0.15, 1.25)
			c = P(math.cos(u) * 0.088 * math.cos(v), 0.02 + math.sin(u) * 0.088 * math.cos(v), 0.205 + math.sin(v) * 0.075)
			if c[1] - gy < -0.055 and c[2] - gz < 0.235:
				continue  # fața și fruntea rămân libere
			piese.append(cub("Suvita", (0.028, 0.028, 0.055), c, par, rot=(r.uniform(-0.8, 0.8), r.uniform(-0.8, 0.8), u)))
		# bretonul: țepi peste frunte, cu un gol în dreptul cicatricei
		for x in (-0.068, 0.012, 0.04, 0.066):
			piese.append(cub("Breton", (0.026, 0.02, 0.04), P(x, -0.084, 0.247), par, rot=(0.4, r.uniform(-0.5, 0.5), 0)))
	# pălăria
	palarie = s.get("palarie")
	if palarie == "fedora":
		cul, banda = s["culoare_palarie"], s.get("banda", NEGRU)
		piese.append(cilindru("Bor", 0.16, 0.16, 0.012, P(0, 0.015, 0.245), cul, laturi=14, rot=(-0.08, 0, 0)))
		piese.append(trunchi("Calota", [(P(0, 0.015, 0.25), 0.1, 0.11), (P(0, 0.018, 0.3), 0.095, 0.105), (P(0, 0.022, 0.34), 0.085, 0.095),
			(P(0, 0.028, 0.35), 0.0, 0.0)], cul, laturi=10))
		piese.append(trunchi("Indoitura", [(P(0, 0.028, 0.335), 0.03, 0.062), (P(0, 0.028, 0.351), 0.024, 0.054)], s.get("culoare_palarie_umbra", cul), laturi=10))
		piese.append(trunchi("Banda", [(P(0, 0.015, 0.256), 0.104, 0.114), (P(0, 0.016, 0.278), 0.102, 0.112)], banda, laturi=10))
		piese.append(cub("Pana", (0.012, 0.04, 0.06), P(0.1, 0.03, 0.29), p("7b383a"), rot=(0.3, 0, 0.2)))
	elif palarie == "cowboy":  # pălărie de cowboy: borul lat, ridicat pe laterale, calota înaltă cu „ciupitura” în față
		cul, umbra_p = s["culoare_palarie"], s.get("culoare_palarie_umbra", s["culoare_palarie"])
		piese.append(_bor_cowboy(P(0, 0.015, 0.232), 0.098, 0.112, 0.205, 0.19, 0.055, cul))
		calota = trunchi("Calota", [(P(0, 0.015, 0.236), 0.096, 0.108), (P(0, 0.016, 0.29), 0.094, 0.106),
			(P(0, 0.02, 0.34), 0.086, 0.1), (P(0, 0.024, 0.365), 0.07, 0.088), (P(0, 0.03, 0.372), 0.0, 0.0)], cul, laturi=12)
		piese.append(calota)
		piese.append(trunchi("Indoitura", [(P(0, 0.028, 0.355), 0.016, 0.066), (P(0, 0.028, 0.3735), 0.012, 0.058)], umbra_p, laturi=8))
		for k in (-1, 1):  # ciupitura din față, mulată pe calotă
			piese.append(muleaza(cub("Ciupitura", (0.011, 0.006, 0.05), Q(0.042 * k, 0.0, 0.33), umbra_p, rot=(0, 0.25 * k, 0)), suprafata([calota]), pas=0.013))
		piese.append(trunchi("Banda", [(P(0, 0.015, 0.243), 0.099, 0.111), (P(0, 0.015, 0.262), 0.098, 0.11)], s.get("banda", NEGRU), laturi=12))
		piese.append(cub("Catarama banda", (0.02, 0.008, 0.016), P(0.04, -0.093, 0.252), AUR, rot=(0, 0, 0.35)))
	elif palarie == "sapca":  # șapcă de stofă (bunicul)
		cul = s["culoare_palarie"]
		piese.append(sfera("Sapca", 0.1, P(0, 0.01, 0.245), cul, scara=(1.0, 1.15, 0.45), segmente=10, inele=6))
		piese.append(trunchi("Cozoroc", [(P(0, -0.06, 0.24), 0.09, 0.009), (P(0, -0.105, 0.236), 0.08, 0.008), (P(0, -0.14, 0.228), 0.046, 0.006)], cul,
			laturi=10, ref=(1, 0, 0)))
		piese.append(cub("Nasture sapca", (0.016, 0.016, 0.01), P(0, -0.02, 0.29), s.get("culoare_palarie_umbra", cul)))
	elif palarie == "vizor":  # cozorocul verde de contabil, pe o bandă în jurul capului
		cul = s.get("culoare_palarie", p("438b88"))
		piese.append(trunchi("Banda vizor", [(P(0, 0.015, 0.236), 0.106, 0.112), (P(0, 0.015, 0.256), 0.104, 0.11)], cul, laturi=12,
			capete=False))
		piese.append(trunchi("Cozoroc vizor", [(P(0, -0.07, 0.25), 0.098, 0.006), (P(0, -0.12, 0.242), 0.092, 0.006), (P(0, -0.165, 0.226), 0.07, 0.005),
			(P(0, -0.188, 0.218), 0.038, 0.004)], cul, laturi=10, ref=(1, 0, 0)))
	elif palarie == "baseball":  # șapcă de camionagiu: calota rotundă, panoul din față cu sigla, cozorocul curbat
		cul, umbra_p = s["culoare_palarie"], s.get("culoare_palarie_umbra", s["culoare_palarie"])
		calota = trunchi("Calota", [(P(0, 0.008, 0.2), 0.092, 0.104), (P(0, 0.008, 0.25), 0.09, 0.102), (P(0, 0.01, 0.29), 0.072, 0.084),
			(P(0, 0.012, 0.31), 0.04, 0.05), (P(0, 0.014, 0.316), 0.0, 0.0)], cul, laturi=12)
		piese.append(calota)
		pe_calota = suprafata([calota])
		piese.append(muleaza(cub("Panou sapca", (0.1, 0.008, 0.06), Q(0, 0.0, 0.248), s.get("panou_sapca", ALB)), pe_calota, pas=0.015))
		if s.get("sigla_sapca"):
			piese.append(muleaza(cub("Sigla sapca", (0.05, 0.006, 0.028), Q(0, 0.0045, 0.248), s["sigla_sapca"]), pe_calota, pas=0.013))
		# cozorocul: dintr-o bucată, rotunjit la vârf
		piese.append(trunchi("Cozoroc", [(P(0, -0.06, 0.214), 0.082, 0.009), (P(0, -0.11, 0.212), 0.08, 0.008), (P(0, -0.155, 0.206), 0.066, 0.007),
			(P(0, -0.182, 0.201), 0.034, 0.005)], umbra_p, laturi=10, ref=(1, 0, 0)))
		piese.append(cilindru("Nasture sapca", 0.012, 0.012, 0.01, P(0, 0.014, 0.318), umbra_p, laturi=6))
	# ochelarii
	och = s.get("ochelari")
	if och == "soare":
		for k in (-1, 1):
			piese.append(cub("Lentila", (0.042, 0.008, 0.028), P(0.035 * k, fy - 0.006, 0.168), NEGRU))
			_brat_ochelari(piese, P, k, fy, 0.175, NEGRU)
		piese.append(cub("Punte", (0.03, 0.008, 0.008), P(0, fy - 0.006, 0.176), AUR))
		piese.append(cub("Rama sus", (0.12, 0.009, 0.008), P(0, fy - 0.007, 0.184), AUR))
	elif och in ("vedere", "pisica"):
		rama = s.get("rama", NEGRU)
		for k in (-1, 1):
			x = 0.035 * k
			piese.append(cub("Rama", (0.044, 0.006, 0.006), P(x, fy - 0.006, 0.185 + (0.006 if och == "pisica" else 0)), rama,
				rot=(0, (-0.25 if och == "pisica" else 0) * k, 0)))
			piese.append(cub("Rama", (0.044, 0.006, 0.005), P(x, fy - 0.006, 0.153), rama))
			piese.append(cub("Rama", (0.005, 0.006, 0.034), P(x + 0.022 * k, fy - 0.006, 0.169), rama))
			piese.append(cub("Rama", (0.005, 0.006, 0.034), P(x - 0.02 * k, fy - 0.006, 0.169), rama))
			_brat_ochelari(piese, P, k, fy, 0.178, rama)
			if och == "pisica":  # colțurile ridicate
				piese.append(cub("Colt rama", (0.016, 0.007, 0.01), P(0.058 * k, fy - 0.004, 0.193), rama, rot=(0, -0.6 * k, 0)))
		piese.append(cub("Punte", (0.026, 0.006, 0.005), P(0, fy - 0.006, 0.175), rama))
		if s.get("lantisor_ochelari"):
			for k in (-1, 1):
				drum = [P(0.092 * k, 0.012, 0.176), P(0.096 * k, 0.02, 0.12), P(0.086 * k, 0.03, 0.065), P(0.062 * k, 0.045, 0.02)]
				for a, b in zip(drum, drum[1:]):
					piese.append(os_intre("Lantisor", a, b, 0.003, AUR, laturi=4))
	elif och == "rotunzi":  # rame rotunde subțiri (Parry Hotter): cercul din 10 bucăți tangente
		rama = s.get("rama", NEGRU)
		for k in (-1, 1):
			x = 0.034 * k
			for i in range(10):
				u = i * math.tau / 10
				piese.append(cub("Rama", (0.014, 0.006, 0.006), P(x + math.cos(u) * 0.021, fy - 0.009, 0.168 + math.sin(u) * 0.021), rama,
					rot=(0, -u - math.pi / 2, 0)))
			_brat_ochelari(piese, P, k, fy, 0.175, rama)
		piese.append(cub("Punte", (0.028, 0.006, 0.005), P(0, fy - 0.009, 0.174), rama))
	if s.get("cicatrice"):  # fulgerul de pe frunte, deasupra ochiului drept al lui (spre -X)
		def frunte(x, z):
			return P(x, -0.104 + max(0.0, z - 0.2) * 0.4, z)
		puncte = ((-0.012, 0.224), (-0.026, 0.212), (-0.014, 0.209), (-0.03, 0.195))
		for a, b in zip(puncte, puncte[1:]):
			piese.append(os_intre("Cicatrice", frunte(*a), frunte(*b), 0.0035, s["cicatrice"], laturi=4))
	if s.get("creion"):  # creionul după ureche (contabilul)
		piese.append(os_intre("Creion", P(0.118, -0.05, 0.215), P(0.112, 0.07, 0.19), 0.005, p("a18463"), laturi=6))
		piese.append(os_intre("Varf creion", P(0.118, -0.05, 0.215), P(0.119, -0.07, 0.219), 0.003, NEGRU, laturi=4))
	if s.get("cercei"):
		for k in (-1, 1):
			piese.append(sfera("Cercel", 0.012, P(0.085 * k, 0.0, 0.135), s["cercei"], segmente=6, inele=4))
	if s.get("aparat_auditiv"):
		piese.append(cub("Aparat", (0.012, 0.02, 0.025), P(0.09, 0.02, 0.17), p("a56850")))


def _bor_cowboy(centru, rx0, ry0, rx1, ry1, ridicare, culoare, segmente=24, inele_bor=4, gros=0.008):
	"""Borul pălăriei de cowboy: o coroană plină (de la elipsa calotei rx0/ry0 la marginea rx1/ry1), ridicată pe laterale
	(cu `ridicare` la margine, mai mult cu cât e mai departe de calotă) și puțin lăsată în față și în spate."""
	import bmesh
	bm = bmesh.new()
	cx, cy, cz = centru
	sus, jos = [], []
	for i in range(inele_bor + 1):
		t = i / inele_bor
		rs, rj = [], []
		for j in range(segmente):
			u = math.tau * j / segmente
			x = math.cos(u) * (rx0 + (rx1 - rx0) * t)
			y = math.sin(u) * (ry0 + (ry1 - ry0) * t)
			z = ridicare * (math.cos(u) ** 2) * t * t - 0.02 * (math.sin(u) ** 2) * t * t
			rs.append(bm.verts.new((cx + x, cy + y, cz + z + gros / 2)))
			rj.append(bm.verts.new((cx + x, cy + y, cz + z - gros / 2)))
		sus.append(rs)
		jos.append(rj)
	for i in range(inele_bor):
		for j in range(segmente):
			k = (j + 1) % segmente
			bm.faces.new((sus[i][j], sus[i + 1][j], sus[i + 1][k], sus[i][k]))
			bm.faces.new((jos[i][j], jos[i][k], jos[i + 1][k], jos[i + 1][j]))
	for j in range(segmente):  # marginile (interioară și exterioară)
		k = (j + 1) % segmente
		bm.faces.new((sus[0][j], sus[0][k], jos[0][k], jos[0][j]))
		bm.faces.new((sus[-1][j], jos[-1][j], jos[-1][k], sus[-1][k]))
	bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
	me = bpy.data.meshes.new("Bor")
	bm.to_mesh(me)
	bm.free()
	ob = bpy.data.objects.new("Bor", me)
	bpy.context.scene.collection.objects.link(ob)
	from unelte import _coloreaza
	_coloreaza(ob, culoare)
	return ob


# ---------------------------------------------------------------------------------------------------------------
# Corpul
# ---------------------------------------------------------------------------------------------------------------

def _mana(piese, incheietura, directie, s, strans=False):
	"""Mâna: încheietura, palma turtită, patru degete înainte și degetul mare spre mijloc. `directie` = încotro arată degetele: la
	masă orizontal (palma pe postav), la un braț ridicat sau lăsat în jos merge după antebraț (altfel încheietura pare ruptă).
	Întoarce punctul dintre degete."""
	piele = s["piele"]
	d = _norm(directie)
	o = math.hypot(d[0], d[1])
	lat = (-d[1] / o, d[0] / o, 0.0) if o > 0.35 else (1.0, 0.0, 0.0)
	lat = _norm(_scade(lat, tuple(v * sum(a * b for a, b in zip(lat, d)) for v in d)))
	n = (d[1] * lat[2] - d[2] * lat[1], d[2] * lat[0] - d[0] * lat[2], d[0] * lat[1] - d[1] * lat[0])
	if n[2] < 0:
		n = tuple(-v for v in n)
	jos = -0.16 if o > 0.8 else 0.0  # pe masă vârfurile degetelor coboară puțin

	def L(inainte, lateral, sus):
		return tuple(incheietura[i] + d[i] * inainte + lat[i] * lateral + n[i] * sus for i in range(3))

	piese.append(trunchi("Incheietura", [(L(-0.05, 0, 0), 0.027, 0.024), (L(0.0, 0, 0), 0.026, 0.02), (L(0.03, 0, 0), 0.034, 0.015)], piele, laturi=8, ref=lat))
	piese.append(trunchi("Palma", [(L(0.0, 0, 0), 0.026, 0.016), (L(0.025, 0, 0), 0.039, 0.018), (L(0.06, 0, 0), 0.041, 0.016),
		(L(0.084, 0, 0), 0.035, 0.01)], piele, laturi=8, ref=lat))
	for k in range(4):
		x = (k - 1.5) * 0.0185
		lung = 0.052 if k in (1, 2) else 0.044
		if strans:
			varf = L(0.1, x, -0.02)
		else:
			varf = L(0.08 + lung, x, jos * lung)
		piese.append(os_intre("Deget", L(0.074, x, 0), varf, 0.0088, piele, laturi=5))
	# degetul mare: spre mijlocul corpului
	spre = -1 if (incheietura[0] * lat[0] > 0) else 1
	piese.append(os_intre("Deget mare", L(0.022, 0.03 * spre, -0.002), L(0.062, 0.057 * spre, -0.006), 0.0105, piele, laturi=5))
	if s.get("inele"):
		piese.append(cub("Inel", (0.018, 0.012, 0.012), L(0.09, 0.0095 * spre, 0.004), s["inele"]))
	if s.get("unghii"):
		for k in range(4):
			x = (k - 1.5) * 0.0185
			lung = 0.052 if k in (1, 2) else 0.044
			piese.append(cub("Unghie", (0.009, 0.01, 0.004), L(0.076 + lung, x, 0.0065 + jos * lung), s["unghii"]))
	return L(0.095, 0, 0.015)


def _brat(piese_brat, piese_antebrat, umar, cot, incheietura, s, latura):
	"""Mâneca (sacou / pulover / rochie fără mâneci) de la umăr la cot și de la cot la încheietură, cu manșeta."""
	haina, umbra = s["haina"], s["haina_umbra"]
	maneca = s.get("maneca", haina)
	gros = s.get("gros_brat", 1.0)
	scurta = s.get("maneca_scurta")  # mânecă scurtă: de la jumătatea brațului în jos e pielea
	piese_brat.append(sfera("Umar", 0.062 * gros, _add(umar, (0, 0, -0.01)), maneca, segmente=8, inele=5))
	axa = _norm(_scade(cot, umar))
	k = -1 if latura == "D" else 1
	afara = _norm(_scade((k, 0.0, 0.0), tuple(v * k * axa[0] for v in axa)))  # partea de afară a brațului
	peste = (axa[1] * afara[2] - axa[2] * afara[1], axa[2] * afara[0] - axa[0] * afara[2], axa[0] * afara[1] - axa[1] * afara[0])
	inceput = _lerp(umar, cot, 0.42) if scurta else umar  # sub mâneca scurtă nu mai e piele (ieșea prin umăr)
	piese_brat.append(trunchi("Brat", [(inceput, 0.068 * gros, 0.068 * gros), (_lerp(umar, cot, 0.6), 0.061 * gros, 0.057 * gros),
		(cot, 0.056 * gros, 0.054 * gros)], maneca if not (s.get("brate_goale") or scurta) else s.get("blana", s["piele"]), laturi=8, ref=(0, 0, 1)))
	if scurta:
		piese_brat.append(trunchi("Maneca scurta", [(_lerp(umar, cot, -0.12), 0.05 * gros, 0.05 * gros), (umar, 0.076 * gros, 0.076 * gros),
			(_lerp(umar, cot, 0.55), 0.076 * gros, 0.073 * gros)], maneca, laturi=8, ref=(0, 0, 1)))
		for t, cul in (((0.2, s["flori"][0]), (0.4, s["flori"][1])) if s.get("flori") else ()):
			piese_brat.append(sfera("Floare", 0.018, _add(_lerp(umar, cot, t), tuple(v * 0.072 * gros for v in afara)), cul, scara=(0.5, 1, 1), segmente=6, inele=3))
	goale = s.get("brate_goale") or scurta
	piese_antebrat.append(sfera("Cot", 0.056 * gros, cot, maneca if not goale else s.get("blana", s["piele"]), segmente=8, inele=5))
	capat = _lerp(cot, incheietura, 0.92)
	piese_antebrat.append(trunchi("Antebrat", [(cot, 0.054 * gros, 0.052 * gros), (_lerp(cot, incheietura, 0.5), 0.05 * gros, 0.046 * gros),
		(capat, 0.046 * gros, 0.042 * gros)], maneca if not goale else s.get("blana", s["piele"]), laturi=8, ref=(0, 0, 1)))
	if goale and s.get("tatuaj"):  # tatuaje pe antebraț: câteva pete închise, pe partea de sus
		for t, dz in ((0.3, 0.0), (0.5, 0.01), (0.68, -0.005)):
			piese_antebrat.append(sfera("Tatuaj", 0.024, _add(_lerp(cot, incheietura, t), tuple(v * (0.04 * gros + dz * 0.5) for v in afara)), s["tatuaj"],
				scara=(0.5, 1.0, 1.0), segmente=6, inele=3))
	if not goale:
		if s.get("manseta"):
			piese_antebrat.append(os_intre("Manseta", _lerp(cot, incheietura, 0.9), _lerp(cot, incheietura, 1.0), 0.04, s["manseta"], laturi=8))
		else:
			piese_antebrat.append(os_intre("Tiv maneca", _lerp(cot, incheietura, 0.86), capat, 0.049 * gros, umbra, laturi=8))
		if s.get("dungi_maneca"):  # trening: două dungi pe lateral
			for o in (-0.013, 0.013):
				def pe_maneca(q, raza, o=o):
					return _add(q, tuple(afara[i] * raza * gros + peste[i] * o for i in range(3)))
				piese_brat.append(os_intre("Dunga", pe_maneca(umar, 0.062), pe_maneca(cot, 0.05), 0.0065, s["dungi_maneca"], laturi=4))
	if s.get("carouri"):  # cămașă în carouri: inele închise pe mânecă (de departe se citesc drept carouri)
		for t in (0.22, 0.5, 0.78):
			piese_brat.append(os_intre("Carou", _lerp(umar, cot, t - 0.03), _lerp(umar, cot, t + 0.03), 0.073 * gros, s["carouri"], laturi=8))
		for t in (0.25, 0.55):
			piese_antebrat.append(os_intre("Carou", _lerp(cot, incheietura, t - 0.03), _lerp(cot, incheietura, t + 0.03), 0.06 * gros,
				s["carouri"], laturi=8))
	if s.get("ceas") and latura == "S":
		piese_antebrat.append(os_intre("Ceas", _lerp(cot, incheietura, 0.97), _lerp(cot, incheietura, 1.04), 0.043, s["ceas"], laturi=8))


def _mai_inchis(culoare):
	"""Culoarea din paletă cea mai apropiată de o variantă puțin mai închisă (gulerul se desprinde de cămașă)."""
	tinta = [c * 0.8 for c in culoare[:3]]
	return min((p(c) for c in PALETA if sum(p(c)[:3]) < sum(culoare[:3]) * 0.95), key=lambda q: sum((a - b) ** 2 for a, b in zip(q, tinta)), default=culoare)


# Suprafața corpului ultimului om făcut, pentru `extra` (cravata lui Jean, sângele spânzuraților), vezi `pe_corp`
DETALII = {}


def pe_corp(ob, spate=False, pas=0.03):
	"""Mulează o piesă de-a lui `extra` pe corpul omului: y măsurat de la piele, ca în _tors."""
	return muleaza(ob, DETALII["piept"], semn=1 if spate else -1, pas=pas)


def _talpa(x, contur, z, culoare):
	"""Talpa după forma pantofului: contur = [(y, jumătate de lățime), ...] de la călcâi la vârf."""
	return trunchi("Talpa", [((x, y, z), rx, 0.008) for y, rx in contur], culoare, laturi=8, ref=(1, 0, 0))


def _tors(piese, z0, s, picioare=None):
	"""Trunchiul (sacou/pulover/trening/rochie), bazinul, picioarele cu pantofii. Întoarce inelele trunchiului."""
	h = 1.18  # cât de înalt e trunchiul (față de valorile de mai jos)
	burta = s.get("burta", 0.0)
	fem = s.get("femeie", False)
	haina, umbra = s["haina"], s["haina_umbra"]
	lat = (0.92 if fem else 1.0) * s.get("lat", 1.0)  # `lat` = mai lat în umeri și piept (Gym Bro, sala.py)
	inele = [  # (z față de șezut, y, rx, ry)
		(0.02, 0.03, 0.17 * lat, 0.13), (0.13, 0.02 - 0.05 * burta, (0.175 + 0.05 * burta) * lat, 0.135 + 0.07 * burta),
		(0.25, 0.01 - 0.05 * burta, (0.18 + 0.05 * burta) * lat, 0.135 + 0.065 * burta), (0.36, 0.0 - 0.02 * burta, 0.195 * lat, 0.13 + 0.03 * burta),
		(0.46, 0.01, 0.205 * lat, 0.12), (0.52, 0.02, 0.16 * lat, 0.095), (0.56, 0.02, 0.075, 0.06),
	]
	if fem:  # talia și pieptul
		inele[1] = (0.13, 0.03, 0.15, 0.11)
		inele[2] = (0.25, 0.02, 0.145, 0.11)
		inele[3] = (0.36, 0.0, 0.17, 0.135)
	picior_separat = s.get("fara_picioare")
	gol = s.get("stil_haina") == "gol"
	lb = 0.95 if fem else lat
	if not gol and not s.get("curea"):  # poala hainei trece peste șold (nu mai iese bazinul ca un colac pe sub ea)
		inele[0] = (0.02, 0.03, max(inele[0][2], 0.19 * lb), 0.146) if s.get("in_picioare") else (0.015, 0.035, max(inele[0][2], 0.196 * lb), 0.163)
	trunchiul = trunchi("Trunchi", [((0, y, z0 + z * h), rx, ry) for z, y, rx, ry in inele], haina, laturi=12)
	piese.append(trunchiul)
	sus = _inel_la(inele, 0.1)
	in_afara = 0.006 if (gol or s.get("curea")) else -0.012  # betelia peste piele / cămașa băgată în pantaloni, sau sub haină
	if s.get("in_picioare") or picior_separat:
		jos = z0 - (0.06 if picior_separat else 0.1)
		sold = [((0, sus[0], z0 + 0.1 * h), sus[1] + in_afara, sus[2] + in_afara), ((0, 0.03, z0 + 0.02), 0.183 * lb, 0.138),
			((0, 0.03, z0 - 0.04), 0.185 * lb, 0.132), ((0, 0.025, jos), 0.165 * lb, 0.1)]
	else:  # așezat: fundul stă pe scaun, la aceeași înălțime ca înainte
		sold = [((0, 0.033, z0 + 0.07), 0.165 * lb, 0.12), ((0, 0.035, z0 + 0.022), 0.18 * lb, 0.145),
			((0, 0.035, z0 + 0.004), 0.187 * lb, 0.156), ((0, 0.03, z0 - 0.02), 0.15 * lb, 0.12)]
	bazin = trunchi("Bazin", sold, s.get("pantaloni", haina), laturi=12)
	piese.append(bazin)
	pe_piept = suprafata([trunchiul, bazin])

	def H(z):
		return z0 + z * h

	def M(ob, pas=0.03):  # detaliu mulat pe piept: făcut cu y măsurat de la haină (-0,01 = un centimetru în față)
		piese.append(muleaza(ob, pe_piept, pas=pas))

	def V(nume, puncte, gros, adanc, culoare, k=1):  # poligon (x, z față de șezut) mulat; k = -1 îl oglindește
		M(placa(nume, [(x * k, H(z)) for x, z in puncte][::k], gros, adanc, culoare))

	def nasturi(inaltimi, culoare, raza=0.01, x=0.0):
		for z in inaltimi:
			M(cilindru("Nasture", raza, raza, 0.006, (x, -0.004, H(z)), culoare, laturi=6, rot=(1.5708, 0, 0)))

	def guler(culoare, frunze=True, adanc=0.003):  # gulerul de cămașă: banda din jurul gâtului și cele două colțuri
		umbra_g = _mai_inchis(culoare)
		rg = 0.072 + 0.016 * s.get("gras", 0.0) - (0.006 if fem else 0.0)
		piese.append(trunchi("Guler", [((0, 0.02, H(0.54)), rg + 0.012, rg + 0.004), ((0, 0.02, z0 + 0.674), rg, rg - 0.003)], umbra_g, laturi=12,
			capete=False))
		if frunze:
			for k in (-1, 1):
				V("Colt guler", ((0.004, 0.548), (0.034, 0.497), (0.072, 0.53), (0.062, 0.556)), 0.007, adanc, umbra_g, k)

	def cravata(culoare, x=0.0, sus=0.525):
		V("Cravata", ((x - 0.01, sus - 0.02), (x + 0.01, sus - 0.02), (x + 0.021, 0.3), (x + 0.002, 0.272), (x - 0.017, 0.3)), 0.007, 0.0045, culoare)
		V("Nod cravata", ((x - 0.017, sus + 0.012), (x + 0.017, sus + 0.012), (x + 0.01, sus - 0.022), (x - 0.01, sus - 0.022)), 0.012, 0.004, culoare)

	stil = s.get("stil_haina", "sacou")
	if stil == "sacou":
		# cămașa în deschizătura în V, gulerul, cravata, reverele, nasturii, batista din buzunar
		V("Camasa", ((-0.075, 0.556), (0.075, 0.556), (0.06, 0.44), (0.0, 0.235), (-0.06, 0.44)), 0.004, 0.0, s["camasa"])
		guler(s["camasa"])
		if s.get("cravata"):
			cravata(s["cravata"])
		for k in (-1, 1):
			V("Rever", ((0.004, 0.222), (0.05, 0.42), (0.062, 0.545), (0.098, 0.535), (0.1, 0.475), (0.116, 0.462), (0.086, 0.36)), 0.007, 0.002, umbra, k)
		nasturi((0.185, 0.1), NEGRU if haina != NEGRU else p("5e5356"), 0.011, 0.012)
		M(cub("Batista", (0.04, 0.006, 0.022), (0.128, -0.002, H(0.43)), s.get("batista", ALB)))
	elif stil == "geaca":  # geacă de piele descheiată, tricoul dedesubt, fermoarul pe margini
		V("Tricou", ((-0.062, 0.556), (0.062, 0.556), (0.055, 0.03), (-0.055, 0.03)), 0.004, 0.0, s["camasa"])
		piese.append(trunchi("Guler", [((0, 0.022, H(0.535)), 0.09, 0.077), ((0, 0.028, z0 + 0.69), 0.082, 0.072)], umbra, laturi=12, capete=False))
		for k in (-1, 1):
			V("Fermoar", ((0.054, 0.03), (0.06, 0.5), (0.068, 0.5), (0.062, 0.03)), 0.007, 0.002, AUR, k)
			V("Guler", ((0.068, 0.54), (0.066, 0.44), (0.118, 0.485), (0.108, 0.538)), 0.01, 0.002, umbra, k)
	elif stil == "pulover":  # pulover cu nasturi (cardigan) peste cămașă
		V("Camasa", ((-0.066, 0.556), (0.066, 0.556), (0.05, 0.48), (0.0, 0.385), (-0.05, 0.48)), 0.004, 0.0, s["camasa"])
		guler(s["camasa"])
		V("Margine", ((-0.0025, 0.385), (0.0025, 0.385), (0.0025, 0.03), (-0.0025, 0.03)), 0.003, 0.0, umbra)
		nasturi((0.345, 0.26, 0.175, 0.09), s.get("nasturi", NEGRU))
		for k in (-1, 1):
			V("Buzunar", ((0.055, 0.16), (0.125, 0.16), (0.125, 0.07), (0.055, 0.07)), 0.004, 0.0, umbra, k)
	elif stil == "trening":
		M(cub("Fermoar", (0.01, 0.008, 0.6), (0, -0.002, H(0.29)), ALB))
		piese.append(trunchi("Guler", [((0, 0.02, H(0.53)), 0.09, 0.077), ((0, 0.02, H(0.6)), 0.083, 0.072)], haina, laturi=12, capete=False))
		for k in (-1, 1):
			V("Dunga", ((0.104, 0.03), (0.112, 0.5), (0.122, 0.5), (0.114, 0.03)), 0.004, 0.0, s.get("dungi_maneca", ALB), k)
	elif stil == "rochie":  # rochie cu bretele: pielea umerilor și decolteul rotunjit
		piese.append(trunchi("Baza gatului", [((0, 0.02, H(0.55)), 0.082, 0.067), ((0, 0.02, H(0.572)), 0.06, 0.056)], s["piele"], laturi=12))
		V("Decolteu", ((-0.1, 0.55), (0.1, 0.55), (0.128, 0.505), (0.085, 0.47), (0.045, 0.43), (0.0, 0.418), (-0.045, 0.43), (-0.085, 0.47), (-0.128, 0.505)),
			0.004, 0.0, s["piele"])
		for k in (-1, 1):
			V("Bretea", ((0.078, 0.455), (0.066, 0.548), (0.09, 0.548), (0.106, 0.475)), 0.005, 0.003, umbra, k)
	elif stil == "vesta":  # vestă de piele peste cămașa în carouri (cowboy): cămașa în V, nasturi-capse, cravata bolo
		cam, car = s["camasa"], s.get("carouri", umbra)
		lat_v = [(0.03, 0.012), (0.2, 0.03), (0.42, 0.062), (0.556, 0.075)]
		V("Camasa", [(-w, z) for z, w in lat_v] + [(w, z) for z, w in lat_v[::-1]], 0.004, 0.0, cam)
		for z in (0.12, 0.2, 0.28, 0.36, 0.44, 0.52):
			w = _intre(lat_v, z)
			M(cub("Carou", (w * 2 - 0.004, 0.006, 0.01), (0, -0.0025, H(z)), car))
		for k in (-1, 1):
			V("Carou", ((0.018, 0.2), (0.022, 0.55), (0.032, 0.55), (0.028, 0.2)), 0.0045, 0.001, car, k)
			V("Margine vesta", [(w - 0.002, z) for z, w in lat_v] + [(w + 0.014, z) for z, w in lat_v[::-1]], 0.007, 0.001, umbra, k)
		guler(cam, adanc=0.006)
		nasturi((0.4, 0.31, 0.22, 0.13), ALB, 0.007)
		if s.get("bolo"):
			for k in (-1, 1):
				M(cub("Snur bolo", (0.005, 0.005, 0.19), (0.011 * k, -0.009, H(0.42)), NEGRU))
			M(sfera("Rama bolo", 0.027, (0, -0.012, H(0.505)), AUR, scara=(1, 0.3, 1.2), segmente=8, inele=5))
			M(sfera("Bolo", 0.022, (0, -0.017, H(0.505)), s["bolo"], scara=(1, 0.4, 1.2), segmente=8, inele=5))
	elif stil == "camasa_birou":  # cămașă de birou (maimuțele de la Taxe): guler, cravată, buzunar cu pixuri, nasturi
		guler(umbra, adanc=0.004)
		nasturi((0.24, 0.15, 0.07) if s.get("cravata") else (0.44, 0.34, 0.24, 0.14), umbra, 0.009)
		if s.get("cravata"):  # cravata slăbită: nodul mai jos și puțin într-o parte
			cravata(s["cravata"], 0.006, 0.505)
		for dx, cul in ((0.083, p("295555")), (0.098, p("7b383a")), (0.112, NEGRU)):
			M(cub("Pix", (0.008, 0.007, 0.05), (dx, -0.0035, H(0.435)), cul))
		V("Buzunar", ((0.065, 0.43), (0.13, 0.43), (0.13, 0.355), (0.0975, 0.345), (0.065, 0.355)), 0.006, 0.0025, umbra)
	elif stil == "gol":  # fără tricou (spânzurații din subsolul conacului): sfârcurile, buricul, coastele dacă e slab
		for k in (-1, 1):
			M(sfera("Sfarc", 0.011, (0.085 * k, 0, H(0.42)), umbra, scara=(1, 0.35, 1), segmente=6, inele=4))
		M(sfera("Buric", 0.01, (0, 0, H(0.15)), umbra, scara=(1, 0.3, 1.3), segmente=6, inele=4))
		if s.get("slab", 0.0) > 0.3:
			for z in (0.33, 0.29, 0.25):
				for k in (-1, 1):
					M(cub("Coasta", (0.07, 0.006, 0.006), (0.1 * k, 0, H(z)), umbra, rot=(0, 0.35 * k, 0)))
	elif stil == "tricou":  # tricou simplu cu guler rotund (barmanul)
		piese.append(trunchi("Guler tricou", [((0, 0.02, H(0.545)), 0.096, 0.077), ((0, 0.02, H(0.568)), 0.081, 0.071)], umbra, laturi=12, capete=False))
		if s.get("scris_tricou"):
			M(cub("Sigla tricou", (0.12, 0.006, 0.07), (0, -0.001, H(0.42)), s["scris_tricou"]))
	elif stil == "hawaiana":  # cămașă hawaiiană descheiată la gât (Johnny): pielea în V, nasturii, florile imprimate
		V("Decolteu", ((-0.066, 0.556), (0.066, 0.556), (0.052, 0.48), (0.0, 0.36), (-0.052, 0.48)), 0.004, 0.0, s["piele"])
		if s.get("par_piept"):
			for k in range(12):
				M(cub("Par piept", (0.006, 0.004, 0.006), ((k % 3 - 1) * 0.02 + 0.006 * (k // 3 % 2), -0.004, H(0.5 - 0.028 * (k // 3))), s["par_piept"]))
		piese.append(trunchi("Guler", [((0, 0.024, H(0.54)), 0.088, 0.076), ((0, 0.03, z0 + 0.69), 0.082, 0.072)], umbra, laturi=12, capete=False))
		for k in (-1, 1):
			V("Guler", ((0.056, 0.55), (0.034, 0.445), (0.1, 0.47), (0.108, 0.535)), 0.008, 0.003, umbra, k)
			V("Margine camasa", ((0.0, 0.352), (0.046, 0.46), (0.056, 0.46), (0.008, 0.34)), 0.005, 0.001, umbra, k)
		nasturi((0.3, 0.215, 0.13), s.get("nasturi", ALB), 0.009)
		# florile: pete rotunde mulate pe față și pe spate
		rr = random.Random(7)
		pe_spate = suprafata([trunchiul])
		for k in range(56):
			z, x = rr.uniform(0.05, 0.5), rr.uniform(-0.17, 0.17)
			spate = k >= 32
			if not spate and abs(x) < 0.11 and z > 0.35:
				continue  # decolteul și gulerul
			if abs(x) > _inel_la(inele, z)[1] * 0.88:
				continue
			cul = s["flori"][k % len(s["flori"])] if k % 3 else s.get("frunze", umbra)
			ob = sfera("Floare", rr.uniform(0.016, 0.026), (x, 0.0, H(z)), cul, scara=(1.0, 0.22, 1.0), segmente=6, inele=4)
			piese.append(muleaza(ob, pe_spate, semn=1 if spate else -1))
	if s.get("sort"):  # șorțul: legat la brâu, cade peste coapse, puțin curbat după ele; cu șnurul și buzunarul
		br = _inel_la(inele, 0.06)
		y_sus = min(br[0] - br[2], 0.03 - 0.138) - 0.012
		coloane = []
		for i in range(13):
			u = (i - 6) / 6.0
			col = []
			for j in range(9):
				t = j / 8.0
				y = _intre([(0.0, y_sus), (0.25, min(y_sus, -0.13)), (1.0, -0.108)], t)
				col.append((u * (0.165 + 0.012 * t), y + 0.075 * u * u, H(0.07) + (z0 - 0.47 - H(0.07)) * t))
			coloane.append(col)
		sort = petic("Sort", coloane, s["sort"])
		piese.append(sort)
		piese.append(muleaza(cub("Buzunar sort", (0.19, 0.006, 0.12), (0, -0.004, z0 - 0.09), umbra), suprafata([sort])))
		piese.append(trunchi("Snur sort", [((0, br[0], H(0.05)), br[1] + 0.008, br[2] + 0.008), ((0, br[0], H(0.075)), br[1] + 0.008, br[2] + 0.008)],
			s["sort"], laturi=12, capete=False))
	if s.get("curea"):  # cureaua lată cu catarama mare, de rodeo
		rx, ry = max(sus[1] + 0.012, 0.187 * lb), max(sus[2] + 0.012, 0.142)
		piese.append(trunchi("Curea", [((0, 0.5 * (0.03 + sus[0]), H(0.055)), rx, ry), ((0, sus[0], H(0.093)), rx, ry)], s["curea"], laturi=12, capete=False))
		fata_c = 0.5 * (0.03 + sus[0]) - ry
		piese.append(cub("Catarama", (0.085, 0.012, 0.058), (0, fata_c - 0.004, H(0.074)), AUR))
		piese.append(cub("Catarama mijloc", (0.05, 0.008, 0.034), (0, fata_c - 0.012, H(0.074)), p("a56850")))
	if s.get("toc_pistol"):  # tocul de piele pe șoldul drept, cu mânerul pistolului afară
		piese.append(cub("Toc pistol", (0.05, 0.13, 0.2), (-0.21, 0.04, z0 - 0.06), s["toc_pistol"], rot=(0.1, 0, 0)))
		piese.append(cub("Maner pistol", (0.032, 0.05, 0.1), (-0.21, 0.07, z0 + 0.07), NEGRU, rot=(-0.3, 0, 0)))
	if s.get("lant"):
		drum, lung = [], [0.0]  # zalele stau la distanțe egale DE-A LUNGUL pieptului (sus, la umeri, pieptul e aproape orizontal)
		for k in range(121):
			u = math.pi * (0.03 + 0.94 * k / 120)
			x, z = math.cos(u) * 0.08, H(0.55 - math.sin(u) * (0.14 if not fem else 0.085))
			loc = pe_piept.ray_cast(Vector((x, -3.0, z)), Vector((0, 1, 0)))[0]
			drum.append(Vector((x, loc[1], z)))
			if k:
				lung.append(lung[-1] + (drum[-1] - drum[-2]).length)
		n = round(lung[-1] / 0.0165)
		for k in range(n + 1):
			i = min(range(121), key=lambda j: abs(lung[j] - lung[-1] * k / n))
			piese.append(sfera("Za", 0.0098, drum[i] + Vector((0, -0.005, 0.003)), s["lant"], segmente=6, inele=4))
		if s.get("medalion"):
			M(cub("Medalion", (0.04, 0.008, 0.05), (0, -0.011, H(0.385)), s["lant"]))
	if s.get("brosa"):
		M(sfera("Brosa", 0.018, (-0.1, -0.006, H(0.43)), s["brosa"], scara=(1, 0.4, 1), segmente=6, inele=4))
	if s.get("fara_picioare"):  # picioarele le face cine cere omul (Gym Bro, culcat pe bancă: sala.py)
		return inele
	pant, pantofi = s.get("pantaloni", haina), s.get("pantofi", NEGRU)
	if s.get("in_picioare"):
		# în picioare: picioarele drepte (blugi), cizme de cowboy cu tocul înalt și vârful ascuțit. Merg în `picioare`
		# (alt obiect, fără respirație: altfel tălpile s-ar mișca prin podea)
		for k in (-1, 1):
			# `picioare` poate fi și un dict {-1: [...], 1: [...]}: câte un obiect pe picior (perechea din spatele blocului fuge)
			pp = picioare[k] if isinstance(picioare, dict) else (picioare if picioare is not None else piese)
			sold, genunchi, glezna = (0.1 * k, 0.03, z0 + 0.04 * h), (0.105 * k, 0.0, 0.5), (0.11 * k, 0.02, 0.1)
			pp.append(trunchi("Coapsa", [(sold, 0.076 if fem else 0.088, 0.086), (genunchi, 0.066, 0.066)], pant, laturi=8, ref=(1, 0, 0)))
			pp.append(sfera("Genunchi", 0.067, genunchi, pant, segmente=8, inele=5))
			pp.append(trunchi("Gamba", [(genunchi, 0.064, 0.064), ((0.107 * k, 0.03, 0.33), 0.062, 0.066), (glezna, 0.05, 0.05)], pant,
				laturi=8, ref=(1, 0, 0)))
			if s.get("descult"):
				# desculț, cu tălpile atârnând (spânzurații din subsolul conacului): glezna goală, laba întinsă în jos
				piele = s["piele"]
				pp.append(trunchi("Glezna", [((0.11 * k, 0.02, 0.16), 0.042, 0.042), ((0.11 * k, 0.02, 0.07), 0.036, 0.036)], piele,
					laturi=8, ref=(1, 0, 0)))
				pp.append(sfera("Calcai", 0.038, (0.11 * k, 0.035, 0.06), piele, segmente=8, inele=5))
				pp.append(trunchi("Laba", [((0.11 * k, 0.02, 0.07), 0.035, 0.03), ((0.11 * k, -0.06, 0.0), 0.04, 0.022),
					((0.11 * k, -0.1, -0.035), 0.0, 0.0)], piele, laturi=8, ref=(1, 0, 0)))
				for d in range(4):
					pp.append(sfera("Deget picior", 0.011, (0.11 * k + (d - 1.5) * 0.017 * k, -0.095, -0.03), s["piele_umbra"],
						segmente=6, inele=4))
				continue
			# cizma: carâmbul până la jumătatea gambei, laba lungă și ascuțită, tocul
			pp.append(trunchi("Caramb", [((0.11 * k, 0.025, 0.06), 0.058, 0.064), ((0.109 * k, 0.03, 0.3), 0.068, 0.072)], pantofi,
				laturi=8, ref=(1, 0, 0), capete=False))
			pp.append(trunchi("Cizma", [((0.11 * k, 0.06, 0.05), 0.0, 0.0), ((0.11 * k, 0.05, 0.06), 0.055, 0.05),
				((0.11 * k, -0.06, 0.05), 0.05, 0.035), ((0.11 * k, -0.17, 0.035), 0.03, 0.022), ((0.11 * k, -0.21, 0.03), 0.0, 0.0)],
				pantofi, laturi=8, ref=(1, 0, 0)))
			pp.append(_talpa(0.11 * k, ((0.075, 0.03), (0.055, 0.054), (-0.06, 0.053), (-0.17, 0.034), (-0.216, 0.008)), 0.014, NEGRU if pantofi != NEGRU else p("2a3c3d")))
			pp.append(cub("Toc", (0.07, 0.07, 0.05), (0.11 * k, 0.05, 0.025), NEGRU))
			pp.append(os_intre("Cusatura", (0.11 * k, -0.075, 0.075), (0.11 * k, 0.04, 0.16), 0.004, AUR, laturi=4))
		return inele
	# picioarele: coapsele înainte pe scaun, gambele în jos, pantofii
	for k in (-1, 1):
		sold, genunchi, glezna = (0.1 * k, 0.0, z0 + 0.06 * h), (0.115 * k, -0.42, z0 + 0.06 * h), (0.12 * k, -0.47, 0.09)
		piese.append(trunchi("Coapsa", [(sold, 0.088, 0.085), (genunchi, 0.07, 0.068)], pant, laturi=8, ref=(0, 0, 1)))
		piese.append(sfera("Genunchi", 0.072, genunchi, pant, segmente=8, inele=5))
		piese.append(trunchi("Gamba", [(genunchi, 0.066, 0.066), (glezna, 0.052, 0.05)], pant if not fem else s["piele"], laturi=8, ref=(0, 0, 1)))
		if fem:  # pantofi cu toc
			piese.append(trunchi("Pantof", [((0.12 * k, -0.47, 0.07), 0.04, 0.04), ((0.12 * k, -0.56, 0.03), 0.04, 0.025),
				((0.12 * k, -0.6, 0.015), 0.0, 0.0)], pantofi, laturi=6))
			piese.append(cub("Toc", (0.015, 0.015, 0.07), (0.12 * k, -0.45, 0.035), pantofi))
		else:
			piese.append(trunchi("Pantof", [((0.12 * k, -0.43, 0.045), 0.0, 0.0), ((0.12 * k, -0.44, 0.05), 0.05, 0.045),
				((0.12 * k, -0.55, 0.04), 0.052, 0.035), ((0.12 * k, -0.62, 0.03), 0.0, 0.0)], pantofi, laturi=8))
			piese.append(_talpa(0.12 * k, ((-0.418, 0.03), (-0.44, 0.053), (-0.55, 0.055), (-0.605, 0.03), (-0.628, 0.008)), 0.008, NEGRU if pantofi != NEGRU else p("48313b")))
	return inele


def om(cale, nume, s, saminta):
	"""Un om așezat la masă (sau la tejghea): `s` = stilul (culori, păr, pălărie, haine), vezi OAMENI."""
	curata()
	r = random.Random(saminta)
	z0 = s.get("sezut", 0.48)
	masa = s.get("masa", 0.77)
	corp = []
	picioare = {-1: [], 1: []} if s.get("picioare_separate") or s.get("genunchi_separati") else []
	_tors(corp, z0, s, picioare)
	ob_corp = uneste(corp, "Corp", (0, 0.03, z0 + 0.06))
	if s.get("genunchi_separati"):
		# `CoapsaD` / `CoapsaS` (originea în șold) cu `GambaD` / `GambaS` (originea în genunchi): poate cădea în genunchi
		for k, l in ((-1, "D"), (1, "S")):
			sus = [o for o in picioare[k] if o.name.split(".")[0] in ("Coapsa", "Genunchi")]
			jos = [o for o in picioare[k] if o not in sus]
			coapsa = uneste(sus, "Coapsa" + l, (0.1 * k, 0.03, z0 + 0.04 * 1.18))
			_parinte(uneste(jos, "Gamba" + l, (0.105 * k, 0.0, 0.5)), coapsa)
	elif isinstance(picioare, dict):
		# `PiciorD` / `PiciorS`, cu originea în șold (se balansează la fugă)
		for k, l in ((-1, "D"), (1, "S")):
			uneste(picioare[k], "Picior" + l, (0.1 * k, 0.03, z0 + 0.04 * 1.18))
	elif picioare:
		uneste(picioare, "Picioare")

	# capul (originea în gât)
	gat = (0, 0.015, z0 + 0.665)
	cap = []
	_cap(cap, gat, s, r)
	ob_cap = uneste(cap, "Cap", gat)
	ob_cap.scale = (1.12, 1.12, 1.12)  # capul puțin mai mare: la 480x270 fețele mici nu se citesc
	bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
	_parinte(ob_cap, ob_corp)

	# brațele, pe masă: cotul sprijinit SUS pe bordura capitonată (la masa de poker e la 0,36…0,40 m în fața omului și
	# urcă la 0,10 peste postav), palma pe postav, dincolo de bordură; așa antebrațul trece peste ea, nu prin ea.
	# La tejgheaua bătrânei (`masa` dat, fără bordură) cotul stă pe blat.
	gros = s.get("gros_brat", 1.0)
	bordura = "masa" not in s
	for k, l in ((-1, "D"), (1, "S")):
		umar = (0.19 * k * s.get("umeri", 1.0), 0.01, z0 + 0.555)
		if bordura:
			cot = (0.24 * k, -0.38, masa + 0.12 + 0.05 * gros)
			inch = (0.11 * k, -0.62, masa + 0.035)
		else:
			cot = (0.24 * k, -0.27, masa + 0.045)
			inch = (0.11 * k, -0.52, masa + 0.03)
		if s.get("poza_" + l):  # altă poză de repaus pentru brațul ăsta
			cot, inch = s["poza_" + l]
		brat, antebrat = [], []
		_brat(brat, antebrat, umar, cot, inch, s, l)
		directie = _norm(_scade(inch, cot))
		oriz = math.hypot(directie[0], directie[1])
		dupa = max(0.0, min(1.0, (abs(directie[2]) / max(oriz, 1e-3) - 0.6) / 0.4))  # brațul ridicat / lăsat: mâna îl continuă
		dir_mana = _norm((directie[0], directie[1], directie[2] * dupa))
		mana_pt = _mana(antebrat, inch, dir_mana, s, strans=bool(s.get("pumni")) or (s.get("tigara") is not None and l == "D"))
		ob_brat = uneste(brat, "Brat" + l, umar)
		_parinte(ob_brat, ob_corp)
		ob_antebrat = uneste(antebrat, "Antebrat" + l, cot)
		_parinte(ob_antebrat, ob_brat)
		_punct("Mana", mana_pt, ob_antebrat)
		if l == "D" and s.get("tigara"):
			# țigara / trabucul între degete, cu vârful aprins (`Jar`, strălucește în joc)
			trabuc = s["tigara"] == "trabuc"
			lung, raza = (0.1, 0.01) if trabuc else (0.075, 0.0045)
			d = dir_mana
			a = _add(mana_pt, (-d[1] * 0.02 * k, d[0] * 0.02 * k, 0.005))
			b = _add(a, (d[0] * lung * 0.7 - d[1] * lung * 0.7 * k, d[1] * lung * 0.7 + d[0] * lung * 0.7 * k, 0.01))
			ob_t = uneste([os_intre("Tigara", a, b, raza, p("5e363e") if trabuc else ALB, laturi=6),
				os_intre("Filtru", a, _lerp(a, b, 0.25), raza * 1.05, p("a56850") if not trabuc else p("7b383a"), laturi=6)], "Tigara", a)
			_parinte(ob_t, ob_antebrat)
			ob_jar = uneste([os_intre("Jar", b, _add(b, tuple((bb - aa) * 0.06 for aa, bb in zip(a, b))), raza * 1.02,
				p("904a40"), laturi=6)], "Jar", b)
			_parinte(ob_jar, ob_t)
	DETALII["piept"] = suprafata([ob_corp])
	if s.get("extra"):  # ce mai ține / poartă, făcut de cine cere omul (ex. cartea lui Parry, debara.py): primește corpul
		s["extra"](ob_corp)
	exporta(os.path.join(cale, nume + ".glb"))


# Stilurile: 5 jucători (2 fumează: „Don”-ul cu trabucul și slăbănogul) + bătrâna de la casă.
OAMENI = {
	# „Don”-ul: gras, costum în dungi, fedora, trabuc, inele de aur, mustață căruntă
	"jucator_poker_1": ({
		"piele": p("a56850"), "piele_umbra": p("904a40"), "haina": p("2a3c3d"), "haina_umbra": p("262d2f"), "camasa": ALB,
		"cravata": p("7b383a"), "dungi": p("6f6d7f"), "pantaloni": p("2a3c3d"), "par": p("7e8d87"), "stil_par": "chel",
		"palarie": "fedora", "culoare_palarie": p("262d2f"), "culoare_palarie_umbra": p("2a3c3d"), "banda": p("7b383a"),
		"mustata": p("7e8d87"), "gras": 0.8, "burta": 1.0, "gros_brat": 1.15, "tigara": "trabuc", "inele": AUR,
		"nas": 1.25, "nas_rosu": True, "incruntat": 0.3, "batista": p("7b383a"), "manseta": ALB, "riduri": True,
	}, 11),
	# slăbănogul cu geacă de piele, ochelari de soare, păr dat cu gel, lanț de aur, țigară
	"jucator_poker_2": ({
		"piele": p("a56850"), "piele_umbra": p("904a40"), "haina": p("262d2f"), "haina_umbra": p("2a3c3d"), "camasa": p("48313b"),
		"stil_haina": "geaca", "pantaloni": p("2a3c3d"), "par": p("262d2f"), "stil_par": "spate", "ochelari": "soare",
		"slab": 0.8, "lant": AUR, "tigara": "tigara", "tepi": p("48313b"), "gros_brat": 0.9, "pantofi": p("48313b"),
	}, 22),
	# bunicul: cardigan, șapcă de stofă, ochelari, țepi albi, aparat auditiv
	"jucator_poker_3": ({
		"piele": p("a56850"), "piele_umbra": p("904a40"), "haina": p("7a7b59"), "haina_umbra": p("5b6d4e"), "camasa": p("7e8d87"),
		"stil_haina": "pulover", "nasturi": p("48313b"), "pantaloni": p("5e5356"), "par": p("83b3b0"), "stil_par": "chel",
		"palarie": "sapca", "culoare_palarie": p("5e5356"), "culoare_palarie_umbra": p("48313b"), "ochelari": "vedere",
		"rama": p("48313b"), "tepi": p("7e8d87"), "slab": 0.5, "riduri": True, "aparat_auditiv": True, "spranceana": 0.01,
		"pantofi": p("48313b"),
	}, 33),
	# femeia: rochie roșie, păr buclat, perle, cercei, ruj
	"jucator_poker_4": ({
		"piele": p("a56850"), "piele_umbra": p("904a40"), "haina": p("7b383a"), "haina_umbra": p("5e363e"), "camasa": p("7b383a"),
		"stil_haina": "rochie", "brate_goale": True, "femeie": True, "par": p("a18463"), "par_suvita": p("a56850"),
		"stil_par": "voluminos", "lant": ALB, "cercei": AUR, "buze": p("7b383a"), "gura": p("5e363e"), "unghii": p("7b383a"),
		"pantofi": p("262d2f"), "gros_brat": 0.78, "inele": AUR, "spranceana": 0.012, "incruntat": -0.1,
	}, 44),
	# tânărul în trening cu dungi, cap ras, lanț cu medalion, țigară
	"jucator_poker_5": ({
		"piele": p("a56850"), "piele_umbra": p("904a40"), "haina": p("295555"), "haina_umbra": p("2a3c3d"), "camasa": ALB,
		"stil_haina": "trening", "dungi_maneca": ALB, "pantaloni": p("295555"), "par": p("48313b"), "stil_par": "ras",
		"lant": AUR, "medalion": True, "tepi": p("48313b"), "pantofi": ALB, "ceas": AUR,
	}, 55),
	# bătrâna de la casă: permanent cărunt, ochelari „ochi de pisică” pe lănțișor, cardigan, perle, ruj; stă pe un
	# scaun înalt, cu coatele pe tejghea (tejgheaua e mai înaltă decât masa de poker)
	"batrana_casino": ({
		"piele": p("a56850"), "piele_umbra": p("904a40"), "haina": p("904a40"), "haina_umbra": p("7b383a"), "camasa": p("83b3b0"),
		"stil_haina": "pulover", "nasturi": AUR, "pantaloni": p("5e5356"), "femeie": True, "par": p("83b3b0"),
		"par_suvita": p("7e8d87"), "stil_par": "permanent", "ochelari": "pisica", "rama": p("7b383a"), "lantisor_ochelari": True,
		"lant": ALB, "brosa": AUR, "buze": p("7b383a"), "gura": p("5e363e"), "riduri": True, "unghii": p("7b383a"),
		"inele": AUR, "sezut": 0.72, "masa": 1.06, "pantofi": p("48313b"), "gros_brat": 0.85, "spranceana": 0.015,
	}, 66),
}


def toate(cale):
	for nume, (s, saminta) in OAMENI.items():
		om(cale, nume, s, saminta)
