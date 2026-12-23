# Magazinul de arme „Freedom” (Gun Store): clădirea mică de cărămidă cu bannerul (steagul american, „FREEDOM”, un Glock),
# strada din fața lui, decorul de dinăuntru (tejgheaua cu vitrină, peretele cu arme, rafturile cu muniție, trofeul cu
# coarne), armele pe care le vinde (cuțitul, shotgun-ul, AK-47, bazooka + racheta) și vânzătorul (Gun Clerk, cowboy).
#   blender --background --factory-startup --python tools/blender/magazin_arme.py            (toate)
#   blender --background --factory-startup --python tools/blender/magazin_arme.py -- ak47    (doar unele)
# Axe Blender: Z în sus, fața clădirii spre -Y (în Godot devine +Z, spre stradă); înăuntru e spre +Y (Godot -Z).
# Armele: originea în mâner (unde le ții), țeava spre +Y (în Godot -Z, adică înainte, ca pistolul).
import math
import os
import random
import sys

import bpy

sys.path.append(os.path.dirname(os.path.abspath(__file__)))
from unelte import p, curata, cub, cilindru, sfera, os_intre, tesit, uneste, exporta, trunchi, desparte_fete  # noqa: E402
from lexy import perete, prisma  # noqa: E402
from pistoale import placa, ax, pe_y  # noqa: E402
from coven import _parinte  # noqa: E402
from casino import _text, _text_o_fata, _tor, _cutie_coliziune  # noqa: E402
import casino_oameni  # noqa: E402

NEGRU = p("262d2f")
ALB = p("83b3b0")
AUR = p("a18463")
CROM = p("7e8d87")
METAL = p("6f6d7f")
METAL_INCHIS = p("5e5356")
GEAM = p("2a3c3d")
LEMN = p("5e363e")
LEMN_INCHIS = p("48313b")
LEMN_DESCHIS = p("904a40")
ROSU = p("7b383a")
CARAMIDA = p("7b383a")
MORTAR = p("5e363e")
BETON = p("70706e")
TENCUIALA = p("7e8d87")
ALBASTRU = p("2a3c3d")  # albastrul steagului (cel mai apropiat din paletă)
VERDE_ARMA = p("5b6d4e")
VERDE_INCHIS = p("445d46")
MASLINIU = p("7a7b59")
BRONZ = p("a56850")

# --- clădirea
W = 4.0      # jumătate din lățimea dinăuntru
G = 0.25     # grosimea pereților
FL = 0.15    # podeaua (= trotuarul)
HC = 3.0     # tavanul
TOP = 3.3    # acoperișul
D = 7.0      # fața dinăuntru a peretelui din spate
SALA_X = -9.52  # unde stă sala Salsafit (mijlocul fațadei ei), vezi strada()
USA = (1.6, 2.7, FL, FL + 2.3)
VITRINA = (-3.4, 0.9, 0.85, 2.45)
# tejgheaua: de la x TX0 la TX1, fața spre client la y TY0, spatele la TY1, blatul la TZ
TX0, TX1, TY0, TY1, TZ = -3.0, 1.0, 4.4, 5.0, FL + 0.95


# ---------------------------------------------------------------------------------------------------------------
# Clădirea (cu bannerul)
# ---------------------------------------------------------------------------------------------------------------

def cladire(cale):
	"""Magazinul: fațada de cărămidă cu vitrina (cu gratii) și ușa, bannerul „FREEDOM” de pe parapet (steagul american
	în stânga, Glock-ul în dreapta), pereții, podeaua de scânduri, lambriul, tavanul cu neoane, peretele cu arme din spate
	(panou cu șanțuri). Piese: `Cladire`, `Lumini`, `Geamuri`, `Coliziune`."""
	curata()
	piese, lumini, geamuri, col = [], [], [], []

	def strange():
		piese[:] = [uneste(piese, "Cladire")]

	# --- podeaua: scânduri pe Y, trei nuanțe, peste o șapă
	# șapa și acoperișul stau cu 2 cm înăuntrul pereților: cu fețele laterale în planul pereților de afară se băteau cu ei
	# pe ecran (pereții laterali, spatele, fațada sub parapet)
	piese.append(cub("Sapa", (2 * W + 2 * G - 0.04, D + G - 0.04, 0.2), (0, (D + G) / 2, FL - 0.12), METAL_INCHIS))
	_cutie_coliziune(col, (2 * W + 2 * G, D + G, 0.3), (0, (D + G) / 2, FL - 0.15))
	x, k = -W, 0
	while x < W - 0.001:
		lat = min(0.16, W - x)
		piese.append(cub("Scandura", (lat, D - G, 0.02), (x + lat / 2, (G + D) / 2, FL - 0.01), (LEMN, LEMN_INCHIS, LEMN_DESCHIS)[k % 3]))
		x += lat
		k += 1
	piese.append(cub("Prag", (USA[1] - USA[0], G, 0.02), ((USA[0] + USA[1]) / 2, G / 2, FL - 0.01), METAL))
	strange()

	# --- pereții: fațada de cărămidă (afară) cu golurile, înăuntru lambriu de lemn
	g2 = G / 2
	goluri = [(USA[0], USA[1], USA[2] - 0.2, USA[3]), (VITRINA[0], VITRINA[1], VITRINA[2], VITRINA[3])]
	perete(piese, "Fatada", "x", -W - G, W + G, 0.0, g2, 0.0, TOP, CARAMIDA, goluri)
	perete(piese, "Fatada int", "x", -W, W, g2, G, FL, HC, LEMN, goluri)
	for a, b in [(-W - G, USA[0]), (USA[1], W + G)]:
		_cutie_coliziune(col, (b - a, G, TOP), ((a + b) / 2, G / 2, TOP / 2))
	_cutie_coliziune(col, (USA[1] - USA[0], G, TOP - USA[3]), ((USA[0] + USA[1]) / 2, G / 2, (TOP + USA[3]) / 2))
	# rosturile cărămizilor: linii orizontale la 7,5 cm și verticale decalate (doar pe fațadă, unde le vezi de aproape)
	def bucati(z, x0, x1):
		"""Bucățile de pe [x0, x1] care nu trec prin vitrină sau ușă, la înălțimea z."""
		taieturi = [(a, b) for a, b, za, zb in (USA, VITRINA) if za - 0.03 < z < zb + 0.03]
		rez, x = [], x0
		for a, b in sorted(taieturi):
			if a - 0.04 > x:
				rez.append((x, a - 0.04))
			x = max(x, b + 0.04)
		if x < x1:
			rez.append((x, x1))
		return rez
	z = 0.6
	rand = 0
	while z < TOP - 0.05:
		for a, b in bucati(z, -W - G, W + G):
			piese.append(cub("Rost", (b - a, 0.012, 0.012), ((a + b) / 2, -0.006, z), MORTAR))
		# rosturile verticale (cărămizile de 25 cm, decalate la fiecare rând)
		xx = -W - G + (0.125 if rand % 2 else 0.25)
		while xx < W + G - 0.05:
			if any(a < xx < b for a, b in bucati(z + 0.0375, -W - G, W + G)):
				piese.append(cub("Rost", (0.012, 0.012, 0.063), (xx, -0.006, z + 0.0375), MORTAR))
			xx += 0.25
		z += 0.075
		rand += 1
		if rand % 6 == 0:
			strange()
	strange()
	for s in (-1, 1):
		# (începe în spatele fațadei: fețele din față nu se mai bat una cu alta la colțuri)
		piese.append(cub("Perete lateral", (g2, D + G - g2, TOP), (s * (W + G - g2 / 2), (D + G + g2) / 2, TOP / 2), TENCUIALA))
		piese.append(cub("Lambriu", (g2, D - G, HC - FL), (s * (W + g2 / 2), (G + D) / 2, (FL + HC) / 2), LEMN))
		_cutie_coliziune(col, (G, D + G, TOP), (s * (W + G / 2), (D + G) / 2, TOP / 2))
	piese.append(cub("Spate", (2 * W + 2 * G, g2, TOP), (0, D + G - g2 / 2, TOP / 2), TENCUIALA))
	piese.append(cub("Spate int", (2 * W, g2, HC - FL), (0, D + g2 / 2, (FL + HC) / 2), LEMN))
	_cutie_coliziune(col, (2 * W + 2 * G, G, TOP), (0, D + G / 2, TOP / 2))
	# lambriul: șipci verticale închise la fiecare 30 cm, plinta, brâul, cornișa
	def sipci(x0, x1, y0, y1, axa, spre):
		lung = (x1 - x0) if axa == "x" else (y1 - y0)
		for i in range(1, int(lung / 0.3)):
			u = (x0 if axa == "x" else y0) + i * 0.3
			if axa == "x":
				if USA[0] - 0.05 < u < USA[1] + 0.05 or VITRINA[0] - 0.05 < u < VITRINA[1] + 0.05:
					continue
				piese.append(cub("Sipca", (0.02, 0.012, HC - FL - 0.2), (u, y0 + spre * 0.006, (FL + HC) / 2 + 0.05), LEMN_INCHIS))
			else:
				piese.append(cub("Sipca", (0.012, 0.02, HC - FL - 0.2), (x0 + spre * 0.006, u, (FL + HC) / 2 + 0.05), LEMN_INCHIS))
		if axa == "x":
			piese.append(cub("Plinta", (lung, 0.03, 0.12), ((x0 + x1) / 2, y0 + spre * 0.015, FL + 0.06), LEMN_INCHIS))
			piese.append(cub("Cornisa", (lung, 0.06, 0.1), ((x0 + x1) / 2, y0 + spre * 0.03, HC - 0.05), LEMN_INCHIS))
		else:
			piese.append(cub("Plinta", (0.03, lung, 0.12), (x0 + spre * 0.015, (y0 + y1) / 2, FL + 0.06), LEMN_INCHIS))
			piese.append(cub("Cornisa", (0.06, lung, 0.1), (x0 + spre * 0.03, (y0 + y1) / 2, HC - 0.05), LEMN_INCHIS))
	sipci(-W, -W, G, D, "y", 1)
	sipci(W, W, G, D, "y", -1)
	for a, b in ((-W, VITRINA[0]), (VITRINA[1], USA[0]), (USA[1], W)):
		piese.append(cub("Plinta", (b - a, 0.03, 0.12), ((a + b) / 2, G + 0.015, FL + 0.06), LEMN_INCHIS))
	piese.append(cub("Cornisa", (2 * W, 0.06, 0.1), (0, G + 0.03, HC - 0.05), LEMN_INCHIS))
	strange()

	# --- peretele cu arme din spate: panou cu șanțuri orizontale (slatwall), cu ramă
	px0, px1, pz0, pz1 = -3.7, 3.7, FL + 0.75, HC - 0.25
	piese.append(cub("Panou arme", (px1 - px0, 0.03, pz1 - pz0), ((px0 + px1) / 2, D - 0.015, (pz0 + pz1) / 2), LEMN_DESCHIS))
	z = pz0 + 0.1
	while z < pz1 - 0.05:
		piese.append(cub("Sant panou", (px1 - px0 - 0.04, 0.012, 0.018), ((px0 + px1) / 2, D - 0.036, z), LEMN_INCHIS))
		z += 0.15
	for x in (px0, px1):
		piese.append(cub("Rama panou", (0.06, 0.06, pz1 - pz0 + 0.06), (x, D - 0.03, (pz0 + pz1) / 2), LEMN_INCHIS))
	for zz in (pz0, pz1):
		piese.append(cub("Rama panou", (px1 - px0 + 0.06, 0.06, 0.06), ((px0 + px1) / 2, D - 0.03, zz), LEMN_INCHIS))
	strange()

	# --- tavanul: plăci albe, neoane în două rânduri, un detector de fum
	piese.append(cub("Tavan", (2 * W, D - G, 0.1), (0, (G + D) / 2, HC + 0.05), ALB))
	for x in [-W + 1.0 * i for i in range(1, 8)]:
		piese.append(cub("Profil", (0.025, D - G, 0.012), (x, (G + D) / 2, HC - 0.006), METAL))
	for y in [G + 1.0 * j for j in range(1, 7)]:
		piese.append(cub("Profil", (2 * W, 0.025, 0.01), (0, y, HC - 0.016), METAL))
	for x in (-2.0, 1.5):
		for y in (1.7, 4.0, 6.0):
			piese.append(cub("Corp neon", (0.3, 1.25, 0.06), (x, y, HC - 0.05), METAL))
			for dx in (-0.07, 0.07):
				lumini.append(cub("Neon", (0.045, 1.18, 0.03), (x + dx, y, HC - 0.095), ALB))
	piese.append(cilindru("Detector fum", 0.06, 0.06, 0.03, (-0.5, 2.6, HC - 0.035), ALB, laturi=10))
	strange()

	# --- tocul ușii, vitrina (geamul, rama, gratiile de afară, autocolantele)
	a, b, za, zb = USA
	for xx in (a + 0.03, b - 0.03):
		piese.append(cub("Toc", (0.068, G + 0.02, zb - za), (xx, G / 2, (za + zb) / 2), METAL_INCHIS))
	piese.append(cub("Toc", (b - a, G + 0.02, 0.06), ((a + b) / 2, G / 2, zb - 0.03), METAL_INCHIS))
	va, vb, vz0, vz1 = VITRINA
	geamuri.append(cub("Geam", (vb - va, 0.012, vz1 - vz0), ((va + vb) / 2, g2, (vz0 + vz1) / 2), GEAM))
	for xx in (va, vb):
		piese.append(cub("Rama vitrina", (0.06, G + 0.04, vz1 - vz0), (xx, G / 2, (vz0 + vz1) / 2), METAL_INCHIS))
	for zz in (vz0, vz1):
		piese.append(cub("Rama vitrina", (vb - va, G + 0.04, 0.06), ((va + vb) / 2, G / 2, zz), METAL_INCHIS))
	piese.append(cub("Pervaz", (vb - va, 0.3, 0.04), ((va + vb) / 2, G + 0.15, vz0 - 0.02), LEMN_INCHIS))
	# gratiile: bare verticale, două traverse, prinse în cărămidă
	xx = va + 0.12
	while xx < vb - 0.05:
		piese.append(cilindru("Gratie", 0.012, 0.012, vz1 - vz0 + 0.1, (xx, -0.05, (vz0 + vz1) / 2), NEGRU, laturi=6))
		xx += 0.14
	for zz in (vz0 + 0.25, vz1 - 0.25):
		piese.append(cub("Traversa", (vb - va + 0.1, 0.02, 0.03), ((va + vb) / 2, -0.07, zz), NEGRU))
	for continut, xx, zz, marime, cul in (("GUNS  AMMO  KNIVES", -1.25, 2.2, 0.13, ALB), ("WE BUY GUNS", -1.25, 1.1, 0.12, AUR)):
		piese.append(_text_o_fata("Autocolant", continut, (xx, g2 - 0.009, zz), marime, cul))
		piese.append(_text_o_fata("Autocolant", continut, (xx, g2 + 0.009, zz), marime, cul, rot=(1.5708, 0, 3.14159)))
	# soclul de beton de sub vitrină și un aplic de lumină deasupra ușii
	for sa, sb in ((-W - G, USA[0]), (USA[1], W + G)):  # (nu și prin dreptul ușii)
		piese.append(cub("Soclu", (sb - sa, 0.03, 0.45), ((sa + sb) / 2, -0.015, 0.225), BETON))
	piese.append(cub("Aplica usa", (0.3, 0.16, 0.08), ((a + b) / 2, -0.08, zb + 0.25), NEGRU))
	lumini.append(cub("Bec usa", (0.2, 0.1, 0.03), ((a + b) / 2, -0.08, zb + 0.2), AUR))
	# camera de supraveghere în colțul din dreapta-sus al fațadei
	piese.append(cub("Camera supraveghere", (0.1, 0.22, 0.09), (W - 0.2, -0.2, TOP - 0.35), ALB, rot=(0.3, 0, -0.4)))
	piese.append(cub("Suport camera", (0.04, 0.12, 0.04), (W - 0.15, -0.07, TOP - 0.3), METAL))
	strange()

	# --- parapetul cu bannerul
	PZ0, PZ1 = TOP, TOP + 1.35
	piese.append(cub("Parapet", (2 * W + 2 * G, G, PZ1 - PZ0), (0, G / 2, (PZ0 + PZ1) / 2), CARAMIDA))
	piese.append(cub("Copertina parapet", (2 * W + 2 * G + 0.1, G + 0.1, 0.06), (0, G / 2, PZ1 + 0.03), METAL))
	piese.append(cub("Acoperis", (2 * W + 2 * G - 0.04, D + G - 0.04, 0.25), (0, (D + G) / 2, TOP - 0.135), METAL_INCHIS))
	_cutie_coliziune(col, (2 * W + 2 * G, D + G, 0.3), (0, (D + G) / 2, TOP - 0.15))
	banner(piese, PZ0 + 0.1, PZ1 - 0.12)
	strange()

	# fețele lipite (desenele bannerului pe placa lui, rosturile, ramele): piesa mai mică iese puțin în față
	desparte_fete(fixe=("Fatada", "Fatada int", "Perete lateral", "Spate", "Spate int", "Sapa", "Tavan", "Parapet",
		"Acoperis", "Banner", "Lambriu", "Scandura"))
	uneste(piese, "Cladire")
	uneste(lumini, "Lumini")
	uneste(geamuri, "Geamuri")
	uneste(col, "Coliziune")
	exporta(os.path.join(cale, "magazin_arme_cladire.glb"))


def banner(piese, z0, z1):
	"""Bannerul de pe parapet (fața spre -Y): placa neagră cu tiv roșu, steagul american (13 dungi, 50 de stele) în stânga,
	„FREEDOM” mare în mijloc (cu umbră roșie), „GUNS & AMMO • EST. 1776” dedesubt, un Glock din profil în dreapta."""
	bw = 2 * W + 0.1
	zm = (z0 + z1) / 2
	piese.append(cub("Banner", (bw, 0.03, z1 - z0), (0, -0.03, zm), NEGRU))
	for zz in (z0 + 0.02, z1 - 0.02):
		# tivul iese puțin peste muchiile plăcii (jos, sus, în lateral): cu ele în același plan se băteau
		piese.append(cub("Tiv banner", (bw + 0.01, 0.04, 0.05), (0, -0.04, zz), ROSU))
	for xx in (-bw / 2 + 0.02, bw / 2 - 0.02):
		piese.append(cub("Tiv banner", (0.05, 0.04, z1 - z0 + 0.01), (xx, -0.04, zm), ROSU))
	for sx in (-1, 1):  # șuruburile cu care e prins
		for zz in (z0 + 0.12, z1 - 0.12):
			piese.append(cilindru("Surub", 0.02, 0.02, 0.012, (sx * (bw / 2 - 0.12), -0.064, zz), CROM, laturi=6, rot=(1.5708, 0, 0)))
	# fața desenelor: la 2,5 cm în fața plăcii (la 0,7 cm dungile steagului se băteau cu placa pe ecran, de jos din stradă)
	y = -0.07
	# --- steagul american: 13 dungi (roșu sus și jos), cantonul albastru cu 50 de stele (rânduri de 6 și de 5)
	fx0, fx1 = -bw / 2 + 0.2, -1.55
	fz0, fz1 = z0 + 0.14, z1 - 0.14
	h = (fz1 - fz0) / 13
	for i in range(13):
		zz = fz1 - h * (i + 0.5)
		piese.append(cub("Dunga steag", (fx1 - fx0, 0.01, h), ((fx0 + fx1) / 2, y, zz), ROSU if i % 2 == 0 else ALB))
	cx1, cz0 = fx0 + (fx1 - fx0) * 0.4, fz1 - h * 7
	piese.append(cub("Canton", (cx1 - fx0, 0.012, fz1 - cz0), ((fx0 + cx1) / 2, y - 0.006, (cz0 + fz1) / 2), ALBASTRU))
	for r in range(9):
		cate = 6 if r % 2 == 0 else 5
		for c in range(cate):
			sx = fx0 + (cx1 - fx0) * ((c + (0.5 if cate == 6 else 1.0)) / 6.0)
			sz = fz1 - (fz1 - cz0) * ((r + 1) / 10.0)
			piese.append(cub("Stea", (0.026, 0.008, 0.026), (sx, y - 0.016, sz), ALB, rot=(0, 0.785, 0)))
	# catargul mic de sub steag (doar un bețișor de aur, ca la steagurile de birou), ca să nu fie doar un dreptunghi
	piese.append(cilindru("Catarg", 0.015, 0.015, fz1 - fz0 + 0.12, (fx0 - 0.06, y, (fz0 + fz1) / 2), AUR, laturi=6))
	piese.append(sfera("Varf catarg", 0.03, (fx0 - 0.06, y, fz1 + 0.08), AUR, segmente=6, inele=4))
	# --- „FREEDOM”: literele albe, cu o umbră roșie puțin în dreapta-jos (relief)
	tx = 0.08
	piese.append(_text("Umbra freedom", "FREEDOM", (tx + 0.035, y + 0.004, zm + 0.1 - 0.035), 0.58, ROSU))
	piese.append(_text("Litere freedom", "FREEDOM", (tx, y - 0.01, zm + 0.1), 0.58, ALB))
	piese.append(cub("Linie", (2.3, 0.01, 0.025), (tx, y, zm - 0.24), AUR))
	piese.append(_text("Scris banner", "GUNS & AMMO  *  EST. 1776", (tx, y - 0.01, zm - 0.36), 0.12, AUR))
	# --- Glock-ul din profil (țeava spre dreapta): închizătorul cu zimți, cadrul, mânerul înclinat, trăgaciul, apărătoarea
	# (urcat cu 13 cm: mânerul ieșea pe sub banner, peste cărămizi; owner 11.10 „pistolul e bugat”)
	gx, gz = 2.75, zm + 0.15
	piese.append(cub("Inchizator", (1.55, 0.016, 0.26), (gx, y - 0.004, gz + 0.12), CROM))
	for i in range(7):  # zimții din spate
		piese.append(cub("Zimt", (0.025, 0.01, 0.2), (gx - 0.72 + i * 0.05, y - 0.016, gz + 0.12), METAL_INCHIS))
	piese.append(cub("Fereastra evacuare", (0.3, 0.01, 0.08), (gx + 0.05, y - 0.016, gz + 0.2), NEGRU))
	piese.append(cub("Inaltator", (0.05, 0.01, 0.05), (gx + 0.7, y - 0.012, gz + 0.27), METAL_INCHIS))
	piese.append(cub("Inaltator", (0.06, 0.01, 0.05), (gx - 0.68, y - 0.012, gz + 0.27), METAL_INCHIS))
	piese.append(cub("Cadru", (1.4, 0.016, 0.13), (gx + 0.05, y, gz - 0.06), METAL))
	piese.append(cub("Sina", (0.4, 0.01, 0.025), (gx + 0.45, y - 0.012, gz - 0.11), METAL_INCHIS))
	# mânerul: înclinat cu talpa spre spate (stânga), ca la un pistol adevărat (înainte era invers, cu talpa spre țeavă);
	# canelurile merg pe axa lui, de-a curmezișul
	unghi = 0.3
	ax, az = -math.sin(unghi), -math.cos(unghi)  # axa mânerului, în jos
	mx, mz = gx - 0.5, gz - 0.33
	piese.append(cub("Maner", (0.34, 0.016, 0.55), (mx, y, mz), METAL, rot=(0, unghi, 0)))
	for i in range(5):  # canelurile mânerului
		t = -0.08 + 0.065 * i
		piese.append(cub("Canelura", (0.26, 0.01, 0.02), (mx + ax * t, y - 0.012, mz + az * t), METAL_INCHIS, rot=(0, unghi, 0)))
	# apărătoarea trăgaciului: de la mâner până sub cadru, în față
	piese.append(cub("Aparatoare", (0.5, 0.016, 0.045), (gx - 0.07, y, gz - 0.33), METAL))
	piese.append(cub("Aparatoare", (0.045, 0.016, 0.24), (gx + 0.17, y, gz - 0.22), METAL, rot=(0, 0.3, 0)))
	piese.append(cub("Tragaci", (0.035, 0.012, 0.14), (gx - 0.04, y - 0.006, gz - 0.2), METAL_INCHIS, rot=(0, 0.2, 0)))
	piese.append(cilindru("Gura teava", 0.06, 0.06, 0.01, (gx + 0.776, y - 0.004, gz + 0.12), NEGRU, laturi=10, rot=(0, 1.5708, 0)))


# ---------------------------------------------------------------------------------------------------------------
# Strada
# ---------------------------------------------------------------------------------------------------------------

def strada(cale):
	"""Strada din fața magazinului: trotuarul, bordura, asfaltul, trotuarul și blocurile de vizavi, terenul (iarbă) de sub
	tot; în stânga sala „SALSAFIT GYM” (sala.tscn, doar locul ei), în dreapta un maidan cu gard de plasă, un tomberon și o mașină arsă, apoi un
	diner închis. Piese: `Strada`, `Lumini`, `Coliziune`."""
	curata()
	r = random.Random(17)
	piese, lumini, col = [], [], []
	L = 120.0
	piese.append(cub("Teren", (L, 110.0, 0.1), (0, -15.0, -0.11), p("5b6d4e")))
	piese.append(cub("Trotuar", (L, 3.4, FL), (0, -1.7, FL / 2), BETON))
	for xx in range(-60, 61, 1):
		piese.append(cub("Rost", (0.012, 3.4, 0.02), (xx * 1.0, -1.7, FL), METAL_INCHIS))
	piese.append(cub("Bordura", (L, 0.2, FL + 0.02), (0, -3.5, (FL + 0.02) / 2), TENCUIALA))
	piese.append(cub("Asfalt", (L, 7.4, 0.05), (0, -7.3, -0.025), NEGRU))
	for xx in range(-58, 60, 4):
		piese.append(cub("Marcaj", (2.0, 0.12, 0.02), (xx, -7.3, 0.0), AUR))
	piese.append(cub("Bordura", (L, 0.2, FL + 0.02), (0, -11.1, (FL + 0.02) / 2), TENCUIALA))
	piese.append(cub("Trotuar", (L, 3.0, FL), (0, -12.7, FL / 2), BETON))
	_cutie_coliziune(col, (L, 3.4, FL), (0, -1.7, FL / 2))
	_cutie_coliziune(col, (L, 0.2, FL + 0.02), (0, -3.5, (FL + 0.02) / 2))
	_cutie_coliziune(col, (L, 7.4, 0.05), (0, -7.3, -0.025))
	_cutie_coliziune(col, (L, 3.2, FL), (0, -12.6, FL / 2))
	# hidrant, stâlp de iluminat
	piese += [
		cilindru("Hidrant", 0.11, 0.11, 0.55, (-5.6, -2.9, FL + 0.275), ROSU, laturi=8),
		sfera("Hidrant cap", 0.11, (-5.6, -2.9, FL + 0.55), ROSU, scara=(1, 1, 0.7), segmente=8, inele=4),
		cilindru("Stalp", 0.07, 0.09, 6.5, (-9.5, -3.1, FL + 3.25), METAL, laturi=8),
		os_intre("Brat stalp", (-9.5, -3.1, FL + 6.3), (-9.5, -4.6, FL + 6.5), 0.04, METAL, laturi=6),
		cub("Lampa stalp", (0.25, 0.5, 0.1), (-9.5, -4.7, FL + 6.45), METAL_INCHIS),
	]
	_cutie_coliziune(col, (0.2, 0.2, 6.5), (-9.5, -3.1, FL + 3.25))
	# --- stânga: sala „SALSAFIT GYM” (owner 07.12; sala.tscn instanțiată în magazin_arme.tscn la x SALA_X, lipită de
	# Gun Store, fațada tot la y = 0) ocupă x -14,77…-4,27. Fără alt vecin (bucata rămasă din LIQUOR părea o parte a
	# sălii, de altă culoare): limita din stânga a scenei (`Limite/Stanga`) e lângă peretele sălii.
	# --- dreapta: maidanul cu gard de plasă, tomberonul, mașina arsă; apoi diner-ul închis
	mx0, mx1 = W + G + 0.01, 13.5  # până în diner (altfel rămânea o gaură între gard și diner)
	piese.append(cub("Pietris", (mx1 - mx0, 12.0, 0.04), ((mx0 + mx1) / 2, 6.0, FL - 0.02), p("70706e")))
	_cutie_coliziune(col, (mx1 - mx0, 12.0, 0.2), ((mx0 + mx1) / 2, 6.0, FL - 0.1))
	gy = 0.6  # gardul, puțin în spatele trotuarului
	xx = mx0 + 0.1
	while xx < mx1:
		piese.append(cilindru("Stalp gard", 0.03, 0.03, 2.0, (xx, gy, FL + 1.0), METAL, laturi=6))
		xx += 2.2
	piese.append(os_intre("Teava gard", (mx0 + 0.1, gy, FL + 2.0), (mx1, gy, FL + 2.0), 0.022, METAL, laturi=6))
	for k in range(int((mx1 - mx0) / 0.12)):  # ochiurile plasei: diagonale în ambele sensuri
		x0 = mx0 + 0.1 + k * 0.12
		for semn in (-1, 1):
			a = (x0, gy, FL + 0.05)
			b = (x0 + semn * 0.4, gy, FL + 1.95)
			if mx0 + 0.1 <= b[0] <= mx1:
				piese.append(os_intre("Plasa", a, b, 0.004, CROM, laturi=3))
	_cutie_coliziune(col, (mx1 - mx0, 0.1, 2.0), ((mx0 + mx1) / 2, gy, FL + 1.0))
	piese.append(cub("Afis gard", (0.7, 0.012, 0.45), (8.0, gy - 0.03, FL + 1.3), ALB))
	piese.append(_text("Scris afis", "NO\nTRESPASSING", (8.0, gy - 0.04, FL + 1.3), 0.08, ROSU))
	# tomberonul verde și mașina arsă din maidan
	piese.append(cub("Tomberon", (1.8, 1.1, 1.2), (10.5, 3.5, FL + 0.6), VERDE_INCHIS))
	piese.append(cub("Capac tomberon", (1.85, 1.15, 0.06), (10.5, 3.5, FL + 1.23), NEGRU, rot=(0.15, 0, 0)))
	piese.append(cub("Masina arsa", (1.8, 4.2, 0.7), (7.4, 6.2, FL + 0.55), p("48313b"), rot=(0, 0, 0.12)))
	piese.append(cub("Cabina arsa", (1.6, 2.0, 0.6), (7.35, 6.5, FL + 1.15), METAL_INCHIS, rot=(0, 0, 0.12)))
	for dx, dy in ((-0.9, 4.9), (0.9, 4.9), (-0.9, 7.5), (0.9, 7.5)):
		piese.append(cilindru("Janta", 0.3, 0.3, 0.2, (7.4 + dx, dy, FL + 0.3), METAL_INCHIS, laturi=8, rot=(0, 1.5708, 0)))
	_cutie_coliziune(col, (1.8, 1.1, 1.2), (10.5, 3.5, FL + 0.6))
	piese.append(cub("Diner", (12.0, 12.0, 4.0), (19.5, 6.0, 2.0), p("6f6d7f")))
	_cutie_coliziune(col, (12.0, 12.0, 4.0), (19.5, 6.0, 2.0))  # (fără ea treceai prin diner și ajungeai în maidan)
	piese.append(cub("Oblon diner", (6.0, 0.04, 2.4), (18.0, -0.02, 1.3), METAL))
	piese.append(cub("Firma diner", (3.6, 0.12, 0.7), (18.0, -0.06, 3.3), ALB))
	piese.append(_text("Scris diner", "DINER", (18.0, -0.13, 3.3), 0.42, ROSU))
	# --- vizavi: blocuri în ceață, cu alei, între ele parcări (ca la casino)
	for k in range(5):
		bx = -40 + k * 20 + r.uniform(-2, 2)
		h = r.choice((9.0, 12.0, 14.5))
		piese.append(cub("Bloc vizavi", (16.0, 10.0, h), (bx, -20.0, h / 2), r.choice((BETON, METAL, TENCUIALA))))
		for fx in range(5):
			for fz in range(int(h / 3) - 1):
				aprins = r.random() < 0.15
				(lumini if aprins else piese).append(cub("Geam bloc", (1.2, 0.02, 1.2), (bx - 6 + fx * 3, -14.99, 2.5 + fz * 3),
					AUR if aprins else GEAM))
		piese.append(cub("Alee bloc", (2.0, 0.8, 0.04), (bx, -14.6, 0.0), BETON))
		piese.append(cub("Usa bloc", (1.4, 0.02, 1.8), (bx, -14.97, 0.9), METAL_INCHIS))
	for k in range(4):
		px = -30 + k * 20
		piese.append(cub("Parcare", (3.6, 10.8, 0.04), (px, -20.0, -0.04), NEGRU))
	uneste(piese, "Strada")
	uneste(lumini, "Lumini")
	uneste(col, "Coliziune")
	exporta(os.path.join(cale, "magazin_arme_strada.glb"))


# ---------------------------------------------------------------------------------------------------------------
# Decorul de dinăuntru
# ---------------------------------------------------------------------------------------------------------------

def _cutie_munitie(piese, x, y, z, cul, r, lat=0.16):
	"""O cutie de cartușe pe raft (cu fața spre +X): cutia, eticheta albă."""
	w, d, h = 0.1 + r.uniform(0, 0.03), lat, 0.08 + r.uniform(0, 0.04)
	piese.append(cub("Cutie munitie", (w, d, h), (x, y, z + h / 2), cul))
	piese.append(cub("Eticheta munitie", (0.008, d * 0.7, h * 0.45), (x + w / 2 + 0.004, y, z + h / 2), ALB))
	return h


def decor(cale):
	"""Dinăuntru: tejgheaua de lemn cu vitrina de sticlă (pistoale și cuțite pe postav), casa de marcat, clopoțelul,
	cana, ușița batantă de la capătul tejghelei, rafturile cu muniție (stânga), steagul mare, trofeul cu coarne,
	afișele („WE DON'T DIAL 911”, „2ND AMENDMENT”, „NO REFUNDS”, „CASH ONLY”), ținte de hârtie, preșul de la
	intrare, scaunul înalt al vânzătorului, coșul de gunoi, etichetele de preț. Piese: `Decor`, `Lumini`, `Geamuri`
	(sticla vitrinei), `Coliziune`."""
	curata()
	r = random.Random(23)
	piese, lumini, geamuri, col = [], [], [], []

	def strange():
		piese[:] = [uneste(piese, "Decor")]

	# --- tejgheaua: dulapul de lemn, vitrina de sticlă deasupra (rama de lemn, postavul), blatul de sticlă
	zc = FL + 0.4  # unde începe vitrina
	piese.append(cub("Dulap tejghea", (TX1 - TX0, TY1 - TY0, zc - FL - 0.08), ((TX0 + TX1) / 2, (TY0 + TY1) / 2, (FL + 0.08 + zc) / 2), LEMN))
	piese.append(cub("Plinta tejghea", (TX1 - TX0 + 0.02, TY1 - TY0 + 0.02, 0.08), ((TX0 + TX1) / 2, (TY0 + TY1) / 2, FL + 0.04),
		LEMN_INCHIS))
	for i in range(8):
		xx = TX0 + 0.25 + i * 0.5
		piese.append(cub("Panou tejghea", (0.42, 0.012, 0.18), (xx, TY0 - 0.006, FL + 0.24), LEMN_INCHIS))
	piese.append(cub("Postav vitrina", (TX1 - TX0 - 0.06, TY1 - TY0 - 0.06, 0.02), ((TX0 + TX1) / 2, (TY0 + TY1) / 2, zc + 0.01),
		p("445d46")))
	geamuri.append(cub("Geam", (TX1 - TX0 - 0.06, 0.012, TZ - zc - 0.05), ((TX0 + TX1) / 2, TY0 + 0.03, (zc + TZ) / 2 - 0.01), GEAM))
	geamuri.append(cub("Geam", (TX1 - TX0 - 0.06, TY1 - TY0 - 0.06, 0.012), ((TX0 + TX1) / 2, (TY0 + TY1) / 2, TZ - 0.006), GEAM))
	for xx in (TX0 + 0.03, TX1 - 0.03):
		geamuri.append(cub("Geam", (0.012, TY1 - TY0 - 0.09, TZ - zc - 0.05), (xx, (TY0 + TY1) / 2, (zc + TZ) / 2 - 0.01), GEAM))
	for xx in (TX0 + 0.015, TX1 - 0.015):  # stâlpii ramei
		for yy in (TY0 + 0.015, TY1 - 0.015):
			piese.append(cub("Rama vitrina", (0.03, 0.03, TZ - zc - 0.012), (xx, yy, (zc + TZ - 0.012) / 2), LEMN_INCHIS))
	for yy in (TY0 + 0.015, TY1 - 0.015):
		piese.append(cub("Rama vitrina", (TX1 - TX0, 0.03, 0.03), ((TX0 + TX1) / 2, yy, TZ + 0.003), LEMN_INCHIS))
	_cutie_coliziune(col, (TX1 - TX0, TY1 - TY0, TZ - FL), ((TX0 + TX1) / 2, (TY0 + TY1) / 2, (FL + TZ) / 2))
	# în vitrină: pistoale (culcate), cuțite, etichete de preț
	for i in range(7):
		xx = TX0 + 0.35 + i * 0.52
		yy = (TY0 + TY1) / 2
		zp = zc + 0.02
		cul = (NEGRU, METAL, NEGRU, p("5e5356"), NEGRU, CROM, NEGRU)[i]
		if i % 3 != 2:  # pistol culcat pe postav
			piese.append(cub("Pistol vitrina", (0.19, 0.03, 0.018), (xx, yy, zp + 0.009), cul))
			piese.append(cub("Maner vitrina", (0.05, 0.11, 0.016), (xx - 0.07, yy - 0.06, zp + 0.008), NEGRU, rot=(0, 0, 0.3)))
		else:  # cuțit
			piese.append(cub("Lama vitrina", (0.18, 0.025, 0.006), (xx + 0.03, yy, zp + 0.003), CROM))
			piese.append(cub("Maner cutit vitrina", (0.11, 0.03, 0.02), (xx - 0.11, yy, zp + 0.01), LEMN_INCHIS))
		piese.append(cub("Pret vitrina", (0.06, 0.035, 0.004), (xx, yy - 0.17, zp + 0.002), ALB))
	strange()
	# pe blat: casa de marcat veche, clopoțelul, cana de cafea, o cutie de cartușe, „CASH ONLY”
	kx, ky = -2.35, (TY0 + TY1) / 2 + 0.05
	piese.append(cub("Casa marcat", (0.36, 0.34, 0.14), (kx, ky, TZ + 0.07), METAL_INCHIS))
	piese.append(cub("Casa marcat", (0.34, 0.16, 0.12), (kx, ky + 0.07, TZ + 0.18), METAL_INCHIS, rot=(-0.4, 0, 0)))
	piese.append(cub("Afisaj casa", (0.18, 0.06, 0.05), (kx, ky + 0.12, TZ + 0.29), NEGRU))
	lumini.append(cub("Cifre casa", (0.13, 0.008, 0.025), (kx, ky + 0.088, TZ + 0.29), p("61a19f")))
	for i in range(2):
		for j in range(4):
			piese.append(cub("Tasta", (0.04, 0.035, 0.012), (kx - 0.09 + j * 0.06, ky - 0.13 + i * 0.05, TZ + 0.146), ALB))
	piese.append(cub("Sertar casa", (0.34, 0.012, 0.06), (kx, ky - 0.176, TZ + 0.05), METAL))
	piese.append(cilindru("Clopotel", 0.045, 0.05, 0.03, (-1.55, TY0 + 0.15, TZ + 0.015), AUR, laturi=10))
	piese.append(sfera("Clopotel", 0.04, (-1.55, TY0 + 0.15, TZ + 0.035), AUR, scara=(1, 1, 0.6), segmente=8, inele=4))
	piese.append(cilindru("Cana", 0.04, 0.04, 0.1, (0.55, TY1 - 0.15, TZ + 0.05), ALB, laturi=10))
	piese.append(_tor("Toarta cana", 0.03, 0.008, (0.6, TY1 - 0.15, TZ + 0.05), ALB, rot=(1.5708, 0, 0), segmente=8))
	piese.append(cilindru("Cafea", 0.035, 0.035, 0.005, (0.55, TY1 - 0.15, TZ + 0.098), LEMN_INCHIS, laturi=10))
	piese.append(cub("Cutie cartuse", (0.16, 0.1, 0.09), (0.15, TY1 - 0.2, TZ + 0.045), ROSU))
	piese.append(cub("Eticheta cartuse", (0.11, 0.008, 0.04), (0.15, TY1 - 0.254, TZ + 0.045), ALB))
	for i in range(6):  # cartușe lângă cutie
		piese.append(cilindru("Cartus", 0.006, 0.006, 0.04, (0.3 + i * 0.02, TY1 - 0.18, TZ + 0.02), AUR, laturi=6))
	piese.append(cub("Carton", (0.3, 0.012, 0.16), (-1.95, TY0 + 0.12, TZ + 0.085), ALB, rot=(-0.2, 0, 0)))
	piese.append(_text("Scris carton", "CASH ONLY", (-1.95, TY0 + 0.11, TZ + 0.088), 0.045, ROSU, rot=(1.5708 - 0.2, 0, 0)))
	# ușița batantă de la capătul din stânga al tejghelei (te oprește să treci în spate)
	ux0, ux1 = -W, TX0
	uy = (TY0 + TY1) / 2
	piese.append(cub("Usita", (ux1 - ux0 - 0.04, 0.05, 0.82), ((ux0 + ux1) / 2, uy, FL + 0.5), LEMN))
	piese.append(cub("Usita blat", (ux1 - ux0 - 0.02, 0.09, 0.04), ((ux0 + ux1) / 2, uy, FL + 0.93), LEMN_INCHIS))
	for zz in (0.3, 0.65):
		piese.append(cub("Usita panou", (ux1 - ux0 - 0.2, 0.012, 0.2), ((ux0 + ux1) / 2, uy - 0.031, FL + zz), LEMN_INCHIS))
	_cutie_coliziune(col, (ux1 - ux0, 0.1, 1.0), ((ux0 + ux1) / 2, uy, FL + 0.5))
	# în dreapta tejghelei, până la perete: un paravan scund
	_cutie_coliziune(col, (W - TX1, 0.1, 1.0), ((TX1 + W) / 2, uy, FL + 0.5))
	piese.append(cub("Paravan", (W - TX1, 0.1, 0.93), ((TX1 + W) / 2, uy, FL + 0.465), LEMN))
	piese.append(cub("Paravan blat", (W - TX1, 0.16, 0.04), ((TX1 + W) / 2, uy, FL + 0.95), LEMN_INCHIS))
	# scaunul înalt al vânzătorului și coșul de gunoi, în spatele tejghelei (scaunul în stânga, să nu fie în drumul lui spre
	# cuțitul de pe perete: owner, 08.10)
	sx = -2.0
	piese.append(cilindru("Scaun inalt", 0.18, 0.18, 0.06, (sx, 6.2, FL + 0.75), ROSU, laturi=10))
	for k in range(4):
		u = k * math.pi / 2 + 0.4
		piese.append(os_intre("Picior scaun", (sx + math.cos(u) * 0.06, 6.2 + math.sin(u) * 0.06, FL + 0.72),
			(sx + math.cos(u) * 0.2, 6.2 + math.sin(u) * 0.2, FL), 0.015, METAL, laturi=4))
	piese.append(cilindru("Cos gunoi", 0.15, 0.13, 0.4, (-2.6, 5.6, FL + 0.2), METAL_INCHIS, laturi=8))
	strange()

	# --- stânga: două corpuri de rafturi cu muniție (cutii colorate, eticheta spre camera)
	rx = -W + 0.22
	for ry0 in (1.0, 2.4):
		ry1 = ry0 + 1.2
		for zz in (FL + 0.02, FL + 0.55, FL + 1.05, FL + 1.55, FL + 2.0):
			piese.append(cub("Polita", (0.4, ry1 - ry0 - 0.03, 0.03), (rx, (ry0 + ry1) / 2, zz), LEMN_INCHIS))
			if zz < FL + 1.9:
				yy = ry0 + 0.12
				while yy < ry1 - 0.12:
					cul = r.choice((ROSU, AUR, p("5b6d4e"), NEGRU, p("295555"), BRONZ))
					_cutie_munitie(piese, rx, yy, zz + 0.015, cul, r, lat=0.14)
					yy += 0.17
		for yy in (ry0, ry1):
			piese.append(cub("Montant raft", (0.4, 0.03, 2.05), (rx, yy, FL + 1.025), LEMN_INCHIS))
		_cutie_coliziune(col, (0.44, ry1 - ry0, 2.05), (rx, (ry0 + ry1) / 2, FL + 1.02))
	strange()
	# ținte de hârtie pe peretele din stânga, deasupra rafturilor (silueta neagră pe alb, cercuri, găuri)
	for yy in (1.6, 3.0):
		piese.append(cub("Tinta", (0.012, 0.5, 0.62), (-W + 0.012, yy, 2.6), ALB))
		piese.append(cub("Silueta", (0.008, 0.26, 0.36), (-W + 0.022, yy, 2.52), NEGRU))
		piese.append(sfera("Cap silueta", 0.07, (-W + 0.022, yy, 2.78), NEGRU, scara=(0.1, 1, 1.15), segmente=8, inele=5))
		for raza in (0.06, 0.12):
			piese.append(_tor("Cerc tinta", raza, 0.006, (-W + 0.03, yy, 2.55), ALB, rot=(0, 1.5708, 0), segmente=16))
		for gx, gz in ((0.03, 2.6), (-0.05, 2.47), (0.07, 2.5)):  # găurile de glonț
			piese.append(cub("Gaura", (0.008, 0.015, 0.015), (-W + 0.036, yy + gx, gz), ALB))
	# pe fațada dinăuntru: „NO REFUNDS” lângă ușă și „SMILE, YOU'RE ON CAMERA” deasupra vitrinei (citite dinăuntru)
	piese.append(cub("Afis", (0.6, 0.012, 0.4), (3.35, G + 0.006, 2.2), ALB))
	piese.append(_text("Scris afis", "NO\nREFUNDS", (3.35, G + 0.015, 2.2), 0.1, ROSU, rot=(1.5708, 0, 3.14159)))
	piese.append(cub("Afis", (0.7, 0.012, 0.3), (-1.25, G + 0.006, 2.72), AUR))
	piese.append(_text("Scris afis", "SMILE, YOU'RE\nON CAMERA", (-1.25, G + 0.015, 2.72), 0.06, NEGRU, rot=(1.5708, 0, 3.14159)))

	# --- dreapta: steagul mare pe perete, „WE DON'T DIAL 911”, „2ND AMENDMENT”
	sx = W - 0.012
	sy0, sy1, sz0, sz1 = 1.0, 3.3, 1.5, 2.7
	h = (sz1 - sz0) / 13
	for i in range(13):
		piese.append(cub("Dunga steag", (0.01, sy1 - sy0, h), (sx, (sy0 + sy1) / 2, sz1 - h * (i + 0.5)), ROSU if i % 2 == 0 else ALB))
	cy1 = sy0 + (sy1 - sy0) * 0.4
	cz0 = sz1 - h * 7
	piese.append(cub("Canton", (0.012, cy1 - sy0, sz1 - cz0), (sx - 0.009, (sy0 + cy1) / 2, (cz0 + sz1) / 2), ALBASTRU))
	for rr in range(9):
		cate = 6 if rr % 2 == 0 else 5
		for c in range(cate):
			yy = sy0 + (cy1 - sy0) * ((c + (0.5 if cate == 6 else 1.0)) / 6.0)
			zz = sz1 - (sz1 - cz0) * ((rr + 1) / 10.0)
			piese.append(cub("Stea", (0.008, 0.018, 0.018), (sx - 0.019, yy, zz), ALB, rot=(0.785, 0, 0)))
	# „WE DON'T DIAL 911” (cu un revolver desenat), lângă tejghea
	piese.append(cub("Placa 911", (0.02, 0.8, 0.5), (W - 0.01, 3.95, 2.2), NEGRU))
	piese.append(_text("Scris 911", "WE DON'T\nDIAL 911", (W - 0.025, 3.95, 2.3), 0.085, AUR, rot=(1.5708, 0, -1.5708)))
	piese.append(cub("Revolver desen", (0.008, 0.3, 0.05), (W - 0.025, 3.9, 2.06), ALB))
	piese.append(cub("Revolver desen", (0.008, 0.07, 0.13), (W - 0.025, 4.06, 2.0), ALB, rot=(-0.4, 0, 0)))
	piese.append(cub("Placa", (0.02, 1.6, 0.25), (W - 0.01, 2.15, 2.86), LEMN_INCHIS))
	piese.append(_text("Scris placa", "2ND AMENDMENT", (W - 0.025, 2.15, 2.86), 0.11, AUR, rot=(1.5708, 0, -1.5708)))
	strange()
	# trofeul cu coarne de cerb pe peretele din spate, în dreapta, deasupra panoului
	tx, ty, tz = 2.6, D - 0.02, 2.55
	piese.append(cub("Placa trofeu", (0.36, 0.04, 0.44), (tx, ty - 0.02, tz), LEMN_INCHIS))
	piese.append(trunchi("Gat cerb", [((tx, ty - 0.04, tz - 0.05), 0.11, 0.1), ((tx, ty - 0.2, tz + 0.02), 0.09, 0.085)], BRONZ, laturi=8))
	piese.append(trunchi("Cap cerb", [((tx, ty - 0.2, tz + 0.03), 0.08, 0.08), ((tx, ty - 0.32, tz - 0.02), 0.06, 0.06),
		((tx, ty - 0.42, tz - 0.06), 0.035, 0.03), ((tx, ty - 0.44, tz - 0.07), 0.0, 0.0)], BRONZ, laturi=8))
	piese.append(sfera("Bot cerb", 0.03, (tx, ty - 0.43, tz - 0.07), NEGRU, segmente=6, inele=4))
	for k in (-1, 1):
		piese.append(sfera("Ochi cerb", 0.015, (tx + 0.055 * k, ty - 0.3, tz + 0.0), NEGRU, segmente=6, inele=4))
		piese.append(cub("Ureche cerb", (0.03, 0.03, 0.1), (tx + 0.1 * k, ty - 0.2, tz + 0.08), BRONZ, rot=(0, 0.8 * k, 0)))
		baza = (tx + 0.05 * k, ty - 0.2, tz + 0.1)
		varf = (tx + 0.22 * k, ty - 0.24, tz + 0.38)
		piese.append(os_intre("Corn", baza, varf, 0.013, ALB, laturi=4))
		for t, dz in ((0.35, 0.14), (0.6, 0.12), (0.85, 0.1)):
			a = tuple(baza[i] + (varf[i] - baza[i]) * t for i in range(3))
			piese.append(os_intre("Ramura corn", a, (a[0] - 0.02 * k, a[1] - 0.06, a[2] + dz), 0.009, ALB, laturi=4))
	# preșul de la intrare: „COME BACK WITH A WARRANT”
	piese.append(cub("Pres", (1.4, 0.9, 0.012), ((USA[0] + USA[1]) / 2, G + 0.55, FL + 0.006), NEGRU))
	piese.append(_text("Scris pres", "COME BACK\nWITH A WARRANT", ((USA[0] + USA[1]) / 2, G + 0.55, FL + 0.014), 0.07, ALB, rot=(0, 0, 0)))
	# etichetele de preț de sub armele de vânzare, pe panoul din spate, și suportul cuțitului
	for continut, xx, zz in (("$500", 0.15, 2.05), ("$250", 0.15, 1.62), ("$25", 0.15, 1.22), ("$5", 0.75, 1.36)):
		piese.append(cub("Eticheta pret", (0.2, 0.012, 0.1), (xx, D - 0.042, zz), ALB))
		piese.append(_text("Scris pret", continut, (xx, D - 0.051, zz), 0.06, ROSU))
	piese.append(cub("Suport cutit", (0.4, 0.04, 0.16), (0.75, D - 0.05, 1.52), LEMN_INCHIS))
	strange()

	uneste(piese, "Decor")
	uneste(lumini, "Lumini")
	uneste(geamuri, "Geamuri")
	uneste(col, "Coliziune")
	exporta(os.path.join(cale, "decor_magazin_arme.glb"))


# ---------------------------------------------------------------------------------------------------------------
# Armele (originea în mâner, țeava spre +Y, sus = +Z)
# ---------------------------------------------------------------------------------------------------------------

def _aparatoare(y0, y1, z0, jos, culoare, gros=0.0058):
	"""Apărătoarea trăgaciului: o buclă rotunjită din (y1, z0) în față până la (y0, z0) în spate, coborând la `jos`."""
	m = (z0 + jos) / 2
	return trunchi("Aparatoare", [((0, y1, z0), gros, 0.0032), ((0, y1 + 0.003, m), gros, 0.0032), ((0, y1 - 0.01, jos + 0.004), gros, 0.0032),
		((0, y1 - 0.028, jos), gros, 0.003), ((0, y0 + 0.022, jos), gros, 0.003), ((0, y0 + 0.005, jos + 0.006), gros, 0.003), ((0, y0, z0), gros, 0.0032)],
		culoare, laturi=6)


def _tragaci(y, z, culoare):
	return trunchi("Tragaci", [((0, y, z), 0.0036, 0.0036), ((0, y - 0.004, z - 0.012), 0.0036, 0.0034), ((0, y - 0.003, z - 0.021), 0.0034, 0.003),
		((0, y + 0.003, z - 0.028), 0.003, 0.0022)], culoare, laturi=6)


def cutit(cale):
	"""Cuțitul de luptă: mânerul negru cu locuri de degete și inele, garda arcuită, lama „clip point” cu tăișul
	deschis la culoare, canalul, zimții de pe cotor, pomul cu șurub. Originea = mijlocul mânerului; lama spre +Y,
	tăișul în jos. Refăcut pe 22.12."""
	curata()
	piese = [
		placa("Maner cutit", [(-0.068, -0.0165), (-0.052, -0.0195), (-0.037, -0.0168), (-0.021, -0.0202), (-0.005, -0.0172), (0.012, -0.0205),
			(0.03, -0.0172), (0.048, -0.0185), (0.048, 0.017), (0.01, 0.0195), (-0.03, 0.0185), (-0.068, 0.0165)], 0.029, NEGRU, 0.0065,
			p("2a3c3d")),
		tesit(cub("Pomel", (0.03, 0.02, 0.041), (0, -0.0765, 0), METAL_INCHIS), 0.005, METAL),
		ax("Gaura pomel", 0.0055, -0.0155, 0.0155, -0.0775, 0, NEGRU, laturi=8),
		placa("Garda", [(0.0485, -0.034), (0.0535, -0.0405), (0.0605, -0.0395), (0.0585, -0.03), (0.0585, 0.026), (0.0625, 0.0345), (0.056, 0.036),
			(0.0485, 0.03)], 0.0215, METAL_INCHIS, 0.0025, METAL),
		cub("Guler lama", (0.0105, 0.01, 0.034), (0, 0.062, -0.0015), METAL),
		# lama: corpul, teșitura de sus spre vârf, fâșia ascuțită de jos (mai subțire și deschisă la culoare)
		placa("Lama", [(0.058, -0.0125), (0.21, -0.0125), (0.2705, 0.0045), (0.226, 0.0155), (0.2, 0.0165), (0.058, 0.0165)], 0.0062, CROM, 0.0014, ALB),
		placa("Tais", [(0.07, -0.0195), (0.204, -0.0195), (0.246, -0.0065), (0.274, 0.0045), (0.21, -0.0118), (0.07, -0.0118)], 0.0028, ALB),
		cub("Canal", (0.0068, 0.112, 0.0042), (0, 0.125, 0.006), p("5e5356")),
	]
	for i in range(5):
		y = -0.056 + i * 0.0235
		piese.append(prisma("Inel maner", [(-0.0152, -0.0125), (-0.0085, -0.0205), (0.0085, -0.0205), (0.0152, -0.0125), (0.0152, 0.0125), (0.0085, 0.0202),
			(-0.0085, 0.0202), (-0.0152, 0.0125)], "xz", y - 0.0026, y + 0.0026, p("5e5356")))
	for sx in (-1, 1):
		piese.append(ax("Nit", 0.0034, sx * 0.014, sx * 0.0156, -0.0435, 0, METAL, laturi=6))
		piese.append(ax("Nit", 0.0034, sx * 0.014, sx * 0.0156, 0.027, 0, METAL, laturi=6))
	for i in range(7):
		y = 0.076 + i * 0.0125
		piese.append(prisma("Zimt", [(y, 0.015), (y + 0.0125, 0.015), (y + 0.0035, 0.0238)], "yz", -0.0026, 0.0026, CROM))
	uneste(piese, "Cutit")
	exporta(os.path.join(cale, "cutit.glb"))


def shotgun(cale):
	"""Shotgun-ul cu pompă: patul de lemn cu gât de prins și talpă de cauciuc, receptorul rotunjit la spate cu fereastra
	de evacuare (pe dreapta, +X), portcartușul cu cinci cartușe roșii pe stânga (partea pe care o vezi tu), țeava cu
	șină ventilată, tubul magaziei, înălțătorul (bila albă). `Pompa` (lemn cu caneluri) e piesă separată: se trage
	înapoi (spre patul armei) și revine după fiecare foc. Originea = mânerul (gâtul patului). Refăcut pe 22.12."""
	curata()
	lemn, lemn_umbra, lemn_lumina = p("904a40"), p("5e363e"), p("a56850")
	piese = [
		trunchi("Pat", [((0, -0.425, -0.058), 0.0215, 0.069), ((0, -0.33, -0.047), 0.0225, 0.061), ((0, -0.23, -0.034), 0.0215, 0.047),
			((0, -0.155, -0.021), 0.0195, 0.0335), ((0, -0.1, -0.009), 0.0195, 0.0275), ((0, -0.06, -0.001), 0.021, 0.0305)], lemn, laturi=12,
			ref=(1, 0, 0)),
		trunchi("Distantier", [((0, -0.4305, -0.0585), 0.0222, 0.0705), ((0, -0.4245, -0.058), 0.0222, 0.0705)], METAL, laturi=12, ref=(1, 0, 0)),
		trunchi("Talpa pat", [((0, -0.449, -0.0605), 0.0195, 0.066), ((0, -0.443, -0.06), 0.0222, 0.0705), ((0, -0.4305, -0.0585), 0.0222, 0.0705)], NEGRU,
			laturi=12, ref=(1, 0, 0)),
		# receptorul
		placa("Receptor", [(-0.066, -0.026), (-0.06, -0.034), (0.186, -0.034), (0.19, -0.03), (0.19, 0.044), (0.184, 0.05), (-0.03, 0.05), (-0.058, 0.038),
			(-0.066, 0.02)], 0.046, NEGRU, 0.006, METAL_INCHIS),
		cub("Fereastra evacuare", (0.004, 0.084, 0.03), (0.0222, 0.09, 0.016), METAL_INCHIS),
		tesit(cub("Inchizator", (0.004, 0.05, 0.022), (0.0236, 0.105, 0.0165), METAL), 0.0015, CROM),
		pe_y("Cartus fereastra", 0.0085, 0.056, 0.079, 0.0195, 0.0165, p("7b383a"), laturi=8),
		cub("Gura incarcare", (0.026, 0.085, 0.0025), (0, 0.1, -0.0345), METAL_INCHIS),
		ax("Siguranta", 0.0042, -0.0252, 0.0252, -0.028, -0.024, METAL, laturi=8),
		_aparatoare(-0.045, 0.045, -0.032, -0.066, NEGRU),
		_tragaci(0.008, -0.03, METAL),
		# țeava, șina ventilată, tubul magaziei
		pe_y("Teava", 0.0135, 0.185, 0.664, 0, 0.022, METAL_INCHIS, laturi=12),
		pe_y("Gura teava", 0.0152, 0.652, 0.672, 0, 0.022, NEGRU, laturi=12),
		pe_y("Gaura teava", 0.0098, 0.671, 0.6728, 0, 0.022, p("48313b"), laturi=10),
		cub("Sina", (0.0085, 0.47, 0.0034), (0, 0.42, 0.0425), NEGRU),
		pe_y("Tub magazie", 0.0122, 0.185, 0.58, 0, -0.012, NEGRU, laturi=12),
		pe_y("Capac magazie", 0.0142, 0.578, 0.596, 0, -0.012, METAL, laturi=10),
		pe_y("Varf capac", 0.0085, 0.594, 0.603, 0, -0.012, METAL_INCHIS, laturi=8),
		tesit(cub("Brida", (0.0315, 0.018, 0.056), (0, 0.56, 0.005), METAL_INCHIS), 0.005, METAL),
		sfera("Inaltator", 0.0058, (0, 0.648, 0.0475), ALB, segmente=8, inele=5),
		cub("Picior inaltator", (0.004, 0.012, 0.006), (0, 0.648, 0.043), NEGRU),
		tesit(cub("Curea prindere", (0.008, 0.02, 0.014), (0, -0.36, -0.113), METAL), 0.002),
	]
	for i in range(11):
		piese.append(cub("Picior sina", (0.005, 0.01, 0.009), (0, 0.205 + i * 0.043, 0.0375), NEGRU))
	for y, z in ((0.17, -0.02), (-0.045, -0.018), (0.02, -0.024)):
		piese.append(ax("Stift", 0.0028, -0.0236, 0.0236, y, z, METAL, laturi=6))
	for sx in (-1, 1):  # rombul săpat pe gâtul patului
		for k in range(4):
			piese.append(cub("Crestatura pat", (0.0015, 0.038, 0.0022), (sx * 0.0192, -0.122 + k * 0.003, -0.026 + k * 0.0085), lemn_umbra, rot=(0.24, 0, 0)))
	# portcartușul de pe stânga
	piese.append(tesit(cub("Portcartus", (0.005, 0.108, 0.026), (-0.0245, 0.065, 0.008), METAL_INCHIS), 0.0015, METAL))
	for k in range(5):
		y = 0.024 + k * 0.0205
		piese.append(cilindru("Cartus", 0.0082, 0.0082, 0.04, (-0.0325, y, 0.0165), p("7b383a"), laturi=8))
		piese.append(cilindru("Cartus alama", 0.0088, 0.0088, 0.013, (-0.0325, y, -0.0095), AUR, laturi=8))
	piese.append(cub("Elastic", (0.0185, 0.106, 0.0085), (-0.0325, 0.065, 0.009), NEGRU))
	uneste(piese, "Shotgun")
	pompa = [trunchi("Pompa", [((0, 0.232, -0.006), 0.018, 0.021), ((0, 0.24, -0.007), 0.0235, 0.0265), ((0, 0.262, -0.008), 0.0262, 0.0292),
		((0, 0.41, -0.008), 0.0262, 0.0292), ((0, 0.432, -0.007), 0.0235, 0.0265), ((0, 0.44, -0.006), 0.018, 0.021)], lemn, laturi=12, ref=(1, 0, 0))]
	for i in range(8):
		y = 0.268 + i * 0.0182
		pompa.append(trunchi("Canelura pompa", [((0, y, -0.008), 0.0272, 0.0302), ((0, y + 0.0068, -0.008), 0.0272, 0.0302)], lemn_umbra if i % 2 == 0 else lemn_lumina,
			laturi=12, ref=(1, 0, 0)))
	uneste(pompa, "Pompa", (0, 0.33, -0.008))
	exporta(os.path.join(cale, "shotgun.glb"))


def ak47(cale):
	"""AK-47: patul cu talpă de oțel, receptorul cu nituri și selectorul lung, capacul rotunjit cu nervuri, mânerul de
	pistol, garda bombată, tubul de gaze cu găuri, cătarea cu urechi, frâna de gură tăiată oblic, vergeaua. Piese
	separate pentru animații: `Incarcator` (curbat, se scoate și se pune la reîncărcare; originea sus, unde intră în
	armă) și `Manivela` (maneta de armare din dreapta, +X: merge înapoi la fiecare foc). Originea = mânerul de pistol.
	Refăcut pe 22.12."""
	curata()
	lemn, lemn_umbra, lemn_lumina = p("904a40"), p("5e363e"), p("a56850")
	piese = [
		trunchi("Pat", [((0, -0.455, -0.051), 0.0198, 0.0605), ((0, -0.36, -0.04), 0.0205, 0.0535), ((0, -0.25, -0.022), 0.0195, 0.0415),
			((0, -0.16, -0.004), 0.0185, 0.031), ((0, -0.11, 0.004), 0.0198, 0.0305)], lemn, laturi=12, ref=(1, 0, 0)),
		trunchi("Talpa pat", [((0, -0.47, -0.053), 0.0185, 0.058), ((0, -0.464, -0.052), 0.0208, 0.0622), ((0, -0.452, -0.0505), 0.0208, 0.0622)], METAL, laturi=12,
			ref=(1, 0, 0)),
		tesit(cub("Prindere curea", (0.01, 0.03, 0.012), (0, -0.36, -0.094), METAL_INCHIS), 0.002, METAL),
		# receptorul: cutia de tablă și capacul rotunjit
		placa("Receptor", [(-0.118, -0.012), (-0.108, -0.0265), (0.212, -0.0265), (0.212, 0.032), (-0.118, 0.032)], 0.0415, METAL_INCHIS, 0.0035, METAL),
		tesit(prisma("Capac receptor", [(-0.0188, 0.03), (-0.0188, 0.042), (-0.0145, 0.0525), (-0.006, 0.0575), (0.006, 0.0575), (0.0145, 0.0525), (0.0188, 0.042),
			(0.0188, 0.03)], "xz", -0.112, 0.172, METAL), 0.0018),
		cub("Buton capac", (0.013, 0.012, 0.012), (0, -0.117, 0.044), METAL_INCHIS),
		cub("Santul manivelei", (0.0424, 0.15, 0.0052), (0, 0.105, 0.0285), NEGRU),
		# selectorul: tija lungă din dreapta
		placa("Selector", [(-0.048, 0.004), (-0.04, -0.003), (0.062, 0.0105), (0.078, 0.006), (0.078, 0.0205), (0.06, 0.0205), (-0.038, 0.014)], 0.003, NEGRU,
			0.0008, METAL, x=0.0222),
		_aparatoare(-0.045, 0.034, -0.025, -0.06, METAL_INCHIS),
		_tragaci(-0.008, -0.025, NEGRU),
		cub("Parghie incarcator", (0.014, 0.006, 0.028), (0, 0.0445, -0.042), METAL, rot=(0.2, 0, 0)),
		cub("Gura incarcator", (0.0325, 0.082, 0.009), (0, 0.093, -0.0285), METAL),
		# mânerul de pistol
		placa("Maner", [(-0.047, -0.022), (-0.054, -0.055), (-0.068, -0.095), (-0.074, -0.118), (-0.11, -0.112), (-0.106, -0.09), (-0.094, -0.05), (-0.088, -0.022)],
			0.0305, lemn, 0.007, lemn_lumina),
		# gărzile de lemn, bombate
		trunchi("Garda jos", [((0, 0.21, -0.004), 0.021, 0.0235), ((0, 0.226, -0.006), 0.0262, 0.0285), ((0, 0.3, -0.007), 0.0282, 0.0305),
			((0, 0.37, -0.004), 0.0252, 0.027), ((0, 0.39, -0.002), 0.0215, 0.023)], lemn, laturi=12, ref=(1, 0, 0)),
		trunchi("Garda sus", [((0, 0.225, 0.045), 0.0155, 0.014), ((0, 0.24, 0.046), 0.0178, 0.016), ((0, 0.345, 0.046), 0.0178, 0.016),
			((0, 0.36, 0.045), 0.0155, 0.014)], lemn, laturi=10, ref=(1, 0, 0)),
		tesit(cub("Inel garda", (0.044, 0.014, 0.0585), (0, 0.394, 0.008), METAL_INCHIS), 0.006, METAL),
		pe_y("Tub gaze", 0.0098, 0.355, 0.452, 0, 0.047, METAL_INCHIS, laturi=10),
		tesit(cub("Bloc gaze", (0.0245, 0.034, 0.05), (0, 0.458, 0.03), METAL_INCHIS), 0.004, METAL),
		pe_y("Teava", 0.0095, 0.385, 0.605, 0, 0.012, NEGRU, laturi=10),
		pe_y("Vergea", 0.0028, 0.39, 0.59, 0, -0.0035, METAL, laturi=6),
		# frâna de gură, tăiată oblic (partea de jos iese mai în față)
		pe_y("Frana gura", 0.0128, 0.598, 0.627, 0, 0.012, METAL_INCHIS, laturi=10),
		placa("Frana oblica", [(0.62, 0.0), (0.642, 0.0), (0.642, 0.006), (0.626, 0.024), (0.62, 0.024)], 0.0165, METAL_INCHIS, 0.0025, METAL),
		pe_y("Gaura teava", 0.006, 0.6385, 0.6425, 0, 0.0065, NEGRU, laturi=8),
		# cătarea cu urechi și înălțătorul reglabil
		tesit(cub("Suport catare", (0.024, 0.03, 0.032), (0, 0.545, 0.022), NEGRU), 0.003, METAL_INCHIS),
		cub("Catare", (0.0032, 0.004, 0.024), (0, 0.545, 0.05), ALB),
		tesit(cub("Inaltator", (0.028, 0.055, 0.018), (0, 0.198, 0.051), METAL_INCHIS), 0.003, METAL),
		cub("Rigla inaltator", (0.013, 0.05, 0.004), (0, 0.19, 0.0625), NEGRU, rot=(-0.09, 0, 0)),
		cub("Crestatura inaltator", (0.0165, 0.005, 0.0075), (0, 0.167, 0.0665), NEGRU),
	]
	for sx in (-1, 1):
		piese.append(os_intre("Ureche catare", (sx * 0.009, 0.545, 0.035), (sx * 0.0112, 0.545, 0.054), 0.0036, NEGRU, laturi=5))
		piese.append(os_intre("Ureche catare", (sx * 0.0112, 0.545, 0.053), (sx * 0.0045, 0.545, 0.065), 0.0034, NEGRU, laturi=5))
		for y, z in ((-0.1, 0.012), (-0.086, -0.012), (0.03, -0.0165), (0.195, 0.012), (0.195, -0.0125)):
			piese.append(sfera("Nit", 0.0036, (sx * 0.0208, y, z), METAL, scara=(0.45, 1, 1), segmente=6, inele=4))
		piese.append(tesit(cub("Adancitura", (0.0428, 0.052, 0.012), (0, 0.094, -0.009), p("553e4d")), 0.002))
		for k in range(3):  # mânerul: crestături
			piese.append(cub("Crestatura maner", (0.0012, 0.026, 0.0024), (sx * 0.0153, -0.083 - k * 0.0035, -0.068 - k * 0.011), lemn_umbra, rot=(0.12, 0, 0)))
		for k in range(4):  # găurile de aerisire din tubul de gaze
			piese.append(sfera("Gaura gaze", 0.003, (sx * 0.0088, 0.38 + k * 0.016, 0.0495), NEGRU, segmente=5, inele=3))
		piese.append(trunchi("Sant garda", [((sx * 0.0262, 0.235, -0.001), 0.0022, 0.0045), ((sx * 0.0278, 0.3, -0.001), 0.0022, 0.0055),
			((sx * 0.025, 0.365, 0.0), 0.0022, 0.0045)], lemn_umbra, laturi=6))
	for k in range(5):  # nervurile capacului
		piese.append(tesit(prisma("Nervura capac", [(-0.0196, 0.034), (-0.0196, 0.0424), (-0.0151, 0.0533), (-0.0063, 0.0586), (0.0063, 0.0586), (0.0151, 0.0533),
			(0.0196, 0.0424), (0.0196, 0.034)], "xz", -0.085 + k * 0.048, -0.077 + k * 0.048, METAL_INCHIS), 0.0008))
	uneste(piese, "AK47")

	# încărcătorul curbat: bucăți între două arce, cu o nervură în lung și dungi de-a latul
	def arc(u, r):  # u = 0 sus … 1 jos; r = 0 spatele, 1 fața; centrul cercului e în fața armei
		a = u * 0.62
		raza = 0.327 + 0.074 * (1.0 - r)
		return (0.458 - raza * math.cos(a), -0.022 - raza * math.sin(a))
	inc = []
	n = 6
	for k in range(n):
		a, b = k / n, (k + 1) / n
		inc.append(prisma("Incarcator", [arc(a, 0), arc(a, 1), arc(b, 1), arc(b, 0)], "yz", -0.0125, 0.0125, METAL_INCHIS))
		inc.append(prisma("Nervura lunga", [arc(a, 0.38), arc(a, 0.62), arc(b, 0.62), arc(b, 0.38)], "yz", -0.0148, 0.0148, METAL))
		if k:
			inc.append(prisma("Nervura", [arc(a - 0.012, 0.04), arc(a - 0.012, 0.96), arc(a + 0.012, 0.96), arc(a + 0.012, 0.04)], "yz", -0.0138, 0.0138, METAL))
	inc.append(tesit(prisma("Talpa", [arc(0.985, -0.05), arc(0.985, 1.05), arc(1.045, 1.05), arc(1.045, -0.05)], "yz", -0.0155, 0.0155, NEGRU), 0.0015, METAL))
	inc.append(pe_y("Glont", 0.0055, 0.07, 0.108, 0, -0.0175, AUR, laturi=6))
	uneste(inc, "Incarcator", (0, 0.035, -0.03))
	uneste([
		cub("Tija manivela", (0.016, 0.018, 0.0105), (0.0205, 0.17, 0.0285), METAL),
		os_intre("Manivela", (0.024, 0.17, 0.0285), (0.045, 0.1665, 0.031), 0.0052, CROM, laturi=8),
		sfera("Capat manivela", 0.0068, (0.0455, 0.1665, 0.031), CROM, segmente=8, inele=5),
	], "Manivela", (0.034, 0.17, 0.026))
	exporta(os.path.join(cale, "ak47.glb"))


def bazooka(cale):
	"""Bazooka (tub de 1,5 m, verde-măsliniu): pâlnia din spate cu gura neagră, colierele cu șurub, sprijinul de umăr
	căptușit, două mânere cu locuri de degete, carcasa trăgaciului, luneta rotundă în stânga, cablul, dungile galbene de
	avertizare. `Racheta` (vârful focosului, văzut în gura tubului) e piesă separată: dispare la tragere și intră la loc
	la reîncărcare. Originea = mânerul din spate. Refăcută pe 22.12."""
	curata()
	piese = [
		pe_y("Tub", 0.045, -0.8, 0.64, 0, 0.0, MASLINIU, laturi=16),
		trunchi("Palnie", [((0, -0.925, 0), 0.066, 0.066), ((0, -0.905, 0), 0.066, 0.066), ((0, -0.86, 0), 0.054, 0.054), ((0, -0.8, 0), 0.0475, 0.0475)],
			VERDE_INCHIS, laturi=16, ref=(1, 0, 0)),
		pe_y("Gaura palnie", 0.056, -0.9265, -0.924, 0, 0.0, NEGRU, laturi=16),
		trunchi("Gura tub", [((0, 0.605, 0), 0.0465, 0.0465), ((0, 0.615, 0), 0.0515, 0.0515), ((0, 0.665, 0), 0.0535, 0.0535), ((0, 0.672, 0), 0.051, 0.051)],
			VERDE_INCHIS, laturi=16, ref=(1, 0, 0)),
		pe_y("Gaura tub", 0.0445, 0.671, 0.6732, 0, 0.0, NEGRU, laturi=16),
		# sprijinul de umăr
		placa("Sprijin umar", [(-0.47, -0.04), (-0.47, -0.075), (-0.44, -0.092), (-0.22, -0.092), (-0.195, -0.075), (-0.18, -0.04)], 0.05, VERDE_INCHIS, 0.006, p("5b6d4e")),
		placa("Perna umar", [(-0.455, -0.088), (-0.44, -0.108), (-0.33, -0.1), (-0.225, -0.108), (-0.205, -0.088)], 0.062, NEGRU, 0.007, p("2a3c3d")),
		# mânerul, trăgaciul, mânerul din față
		placa("Maner", [(0.026, -0.06), (0.019, -0.082), (0.014, -0.096), (0.011, -0.112), (0.004, -0.128), (0.001, -0.146), (-0.007, -0.166), (-0.049, -0.166),
			(-0.043, -0.13), (-0.03, -0.09), (-0.024, -0.06)], 0.033, NEGRU, 0.0065, p("2a3c3d")),
		placa("Carcasa tragaci", [(-0.03, -0.04), (-0.03, -0.068), (-0.018, -0.076), (0.088, -0.076), (0.102, -0.062), (0.102, -0.04)], 0.042, VERDE_INCHIS, 0.0045,
			p("5b6d4e")),
		_aparatoare(0.028, 0.088, -0.074, -0.112, METAL_INCHIS),
		_tragaci(0.06, -0.074, METAL),
		ax("Siguranta", 0.006, -0.024, 0.024, 0.0, -0.058, p("7b383a"), laturi=8),
		placa("Maner fata", [(0.323, -0.045), (0.321, -0.072), (0.316, -0.088), (0.319, -0.104), (0.314, -0.12), (0.316, -0.142), (0.284, -0.142), (0.281, -0.1), (0.278, -0.045)],
			0.031, NEGRU, 0.0065, p("2a3c3d")),
		# luneta: corpul rotund pe un picior, cu inel de reglaj și lentile
		tesit(cub("Suport catare", (0.03, 0.07, 0.016), (-0.05, 0.12, 0.032), METAL_INCHIS), 0.003, METAL),
		pe_y("Luneta", 0.0165, 0.075, 0.165, -0.072, 0.06, NEGRU, laturi=12),
		pe_y("Ocular", 0.0205, 0.067, 0.086, -0.072, 0.06, METAL_INCHIS, laturi=12),
		pe_y("Obiectiv", 0.0215, 0.15, 0.174, -0.072, 0.06, METAL_INCHIS, laturi=12),
		pe_y("Lentila", 0.015, 0.0655, 0.0675, -0.072, 0.06, GEAM, laturi=12),
		pe_y("Lentila", 0.016, 0.1735, 0.1755, -0.072, 0.06, GEAM, laturi=12),
		cilindru("Turela", 0.0072, 0.0072, 0.012, (-0.072, 0.118, 0.08), METAL, laturi=8),
		# cablul: din carcasă, pe lângă tub, până la pâlnie
		trunchi("Cablu", [((0.022, 0.03, -0.055), 0.0042, 0.0042), ((0.041, -0.02, -0.035), 0.0042, 0.0042), ((0.0485, -0.1, -0.008), 0.0042, 0.0042),
			((0.0485, -0.5, 0.0), 0.0042, 0.0042), ((0.0485, -0.74, 0.0), 0.0042, 0.0042), ((0.045, -0.79, 0.012), 0.0042, 0.0042)], NEGRU, laturi=6),
		tesit(cub("Cutie cablu", (0.016, 0.05, 0.03), (0.048, -0.6, 0.002), VERDE_INCHIS), 0.003, p("5b6d4e")),
	]
	for y in (-0.52, -0.16, 0.2, 0.48):  # colierele, cu urechea și șurubul lor
		piese.append(trunchi("Colier", [((0, y - 0.018, 0), 0.0468, 0.0468), ((0, y - 0.014, 0), 0.0492, 0.0492), ((0, y + 0.014, 0), 0.0492, 0.0492),
			((0, y + 0.018, 0), 0.0468, 0.0468)], METAL_INCHIS, laturi=16, ref=(1, 0, 0)))
		piese.append(tesit(cub("Ureche colier", (0.012, 0.022, 0.012), (0, y, 0.0525), METAL), 0.002))
	for y in (-0.72, -0.67, 0.56, 0.585):
		piese.append(pe_y("Dunga galbena", 0.0462, y - (0.013 if y < 0 else 0.007), y + (0.013 if y < 0 else 0.007), 0, 0.0, AUR, laturi=16))
	uneste(piese, "Bazooka")
	uneste([trunchi("Racheta", [((0, 0.5, 0.0), 0.04, 0.04), ((0, 0.62, 0.0), 0.04, 0.04), ((0, 0.665, 0.0), 0.036, 0.036), ((0, 0.7, 0.0), 0.024, 0.024),
		((0, 0.722, 0.0), 0.01, 0.01), ((0, 0.73, 0.0), 0.0, 0.0)], MASLINIU, laturi=14, ref=(1, 0, 0)),
		trunchi("Banda racheta", [((0, 0.674, 0.0), 0.0352, 0.0352), ((0, 0.684, 0.0), 0.0318, 0.0318)], AUR, laturi=14, ref=(1, 0, 0)),
		pe_y("Focos", 0.0115, 0.712, 0.731, 0, 0.0, METAL, laturi=8, raza_sus=0.006)], "Racheta", (0, 0.6, 0))
	exporta(os.path.join(cale, "bazooka.glb"))


def racheta(cale):
	"""Racheta care zboară (bazooka): corpul cu inele, focosul rotunjit cu vârf de metal, benzile galbene, patru
	aripioare trase spre spate, duza neagră. Originea = mijlocul, vârful spre +Y. Refăcută pe 22.12."""
	curata()
	piese = [
		pe_y("Corp racheta", 0.033, -0.17, 0.09, 0, 0, METAL_INCHIS, laturi=14),
		trunchi("Focos", [((0, 0.075, 0), 0.033, 0.033), ((0, 0.095, 0), 0.043, 0.043), ((0, 0.18, 0), 0.043, 0.043), ((0, 0.225, 0), 0.037, 0.037),
			((0, 0.26, 0), 0.026, 0.026), ((0, 0.285, 0), 0.011, 0.011)], MASLINIU, laturi=14, ref=(1, 0, 0)),
		pe_y("Varf", 0.012, 0.28, 0.3, 0, 0, METAL, laturi=8, raza_sus=0.004),
		pe_y("Banda racheta", 0.0442, 0.115, 0.128, 0, 0, AUR, laturi=14),
		pe_y("Banda racheta", 0.0442, 0.138, 0.144, 0, 0, AUR, laturi=14),
		pe_y("Inel corp", 0.0355, 0.0, 0.012, 0, 0, METAL, laturi=14),
		pe_y("Inel corp", 0.0355, -0.085, -0.073, 0, 0, METAL, laturi=14),
		pe_y("Duza", 0.034, -0.205, -0.168, 0, 0, NEGRU, laturi=14, raza_sus=0.024),
		pe_y("Foc duza", 0.026, -0.2065, -0.2045, 0, 0, p("904a40"), laturi=12),
	]
	for k in range(4):
		aripa = tesit(prisma("Aripioara", [(-0.06, 0.03), (-0.135, 0.084), (-0.182, 0.084), (-0.165, 0.03)], "yz", -0.003, 0.003, MASLINIU), 0.0014, AUR)
		aripa.rotation_euler = (0, k * math.pi / 2 + math.pi / 4, 0)
		piese.append(aripa)
	uneste(piese, "Racheta")
	exporta(os.path.join(cale, "racheta.glb"))


# ---------------------------------------------------------------------------------------------------------------
# Vânzătorul (Gun Clerk): cowboy modern, în picioare, cu palmele pe tejghea
# ---------------------------------------------------------------------------------------------------------------

VANZATOR = {
	"piele": p("a56850"), "piele_umbra": p("904a40"), "haina": p("5e363e"), "haina_umbra": p("48313b"),
	"camasa": p("7b383a"), "maneca": p("7b383a"), "carouri": p("48313b"), "stil_haina": "vesta", "bolo": p("438b88"),
	"curea": p("48313b"), "toc_pistol": p("5e363e"), "pantaloni": p("295555"), "pantofi": p("904a40"),
	"in_picioare": True, "sezut": 0.86, "masa": TZ - FL,
	"par": p("48313b"), "stil_par": "scurt", "palarie": "cowboy", "culoare_palarie": p("a18463"),
	"culoare_palarie_umbra": p("a56850"), "banda": p("48313b"),
	"mustata": p("48313b"), "mustata_potcoava": p("48313b"), "perciuni": p("48313b"), "tepi": p("5e363e"),
	"scobitoare": True, "incruntat": 0.25, "riduri": True, "gros_brat": 1.05, "burta": 0.35, "nas": 1.1,
	# palmele pe marginea din spate a tejghelei (el stă la 0,28 m în spatele ei)
	"poza_D": ((-0.27, -0.06, 1.15), (-0.16, -0.3, TZ - FL + 0.025)),
	"poza_S": ((0.27, -0.06, 1.15), (0.16, -0.3, TZ - FL + 0.025)),
}


def vanzator(cale):
	casino_oameni.om(cale, "gun_clerk", VANZATOR, 77)


def arme(cale):
	cutit(cale)
	shotgun(cale)
	ak47(cale)
	bazooka(cale)
	racheta(cale)


def toate(cale):
	cladire(cale)
	strada(cale)
	decor(cale)
	arme(cale)
	vanzator(cale)


if __name__ == "__main__":
	cale_modele = os.path.join(os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))), "models")
	if "--" in sys.argv:
		for nume in sys.argv[sys.argv.index("--") + 1:]:
			globals()[nume](cale_modele)
	else:
		toate(cale_modele)
