# Clubul de techno din casa din dreapta lui Lexy (club.tscn, owner 22.12): sala pe două niveluri (intri sus, pe balcon;
# două scări coboară pe lângă pereți), ringul de box din mijloc, barul de sub balcon, scena DJ-ului, dansatorii și
# „King”, boxerul cu coroană (KingBoss, lupta_king.gd).
#   blender --background --factory-startup --python tools/blender/club.py            (toate)
#   blender --background --factory-startup --python tools/blender/club.py -- king    (doar unele: club, oameni, king)
# Axe Blender: Z în sus, -Y = spre ușă (în Godot +Z). Originea sălii = mijlocul podelei de jos (x = 0), y = 0.
# Ringul are mijlocul la (0, RY). Numerele de aici sunt și în scripts/lupta_king.gd (RING_*).
import math
import os
import random
import sys

import bpy

sys.path.append(os.path.dirname(os.path.abspath(__file__)))
from unelte import p, curata, cub, cilindru, sfera, os_intre, uneste, exporta, trunchi, desparte_fete  # noqa: E402
from lexy import perete, prisma  # noqa: E402
from casino import _text, _text_o_fata, _cutie_coliziune  # noqa: E402
from coven import _parinte  # noqa: E402
from warlock import _mantie  # noqa: E402
import casino_oameni  # noqa: E402

NEGRU = p("262d2f")
NEGRU2 = p("2a3c3d")
ALB = p("83b3b0")
AUR = p("a18463")
BRONZ = p("a56850")
METAL = p("6f6d7f")
METAL_INCHIS = p("5e5356")
CROM = p("7e8d87")
BETON = p("70706e")
ROSU = p("7b383a")
ROSU_INCHIS = p("5e363e")
ROSU_APRINS = p("904a40")
ALBASTRU = p("295555")
TEAL = p("30716f")
VERDE = p("5b6d4e")
LEMN = p("48313b")
MOV = p("655269")
PIELE, PIELE_UMBRA = p("a56850"), p("904a40")

# --- sala
LX = 11.0             # x ±LX
Y0, Y1 = -10.0, 16.0  # peretele cu ușa, peretele DJ-ului
G = 0.25
H = 8.2               # tavanul
H1 = 4.2              # balconul
YB = -3.2             # marginea balconului
GB = 0.3              # grosimea lui
# scările: 24 de trepte de 17,5 cm, de la marginea balconului spre DJ, pe lângă pereți
SX0, SX1 = 8.6, 10.8
TREPTE, LAT_TR = 24, 0.3
YS = YB + TREPTE * LAT_TR
# ringul
RY = 4.5
RP = 4.7              # jumătate din platformă
RF = 4.1              # jumătate din pătratul dintre corzi
RH = 0.9              # cât de sus e pânza
POARTA = 0.8          # jumătate din golul dintre corzi (spre bar)
CORZI = (0.45, 0.85, 1.25)
# scena DJ-ului
DY, DZ, DX = 12.6, 1.0, 5.2


def _stalp_coarda(nume, x, y, cul, piese, col):
	piese.append(cilindru(nume, 0.075, 0.075, 1.5, (x, y, RH + 0.75), METAL, laturi=8))
	piese.append(sfera("Cap stalp", 0.09, (x, y, RH + 1.52), AUR, segmente=8, inele=5))
	# perna colțului, întoarsă spre mijloc
	dx, dy = (1 if x < 0 else -1), (1 if y < RY else -1)
	piese.append(cub("Perna colt", (0.34, 0.14, 1.05), (x + dx * 0.13, y + dy * 0.13, RH + 0.82), cul, rot=(0, 0, math.atan2(dy, dx) + math.pi / 2)))
	_cutie_coliziune(col, (0.3, 0.3, 1.6), (x, y, RH + 0.8))


def _ring(piese, lumini, poarta, col):
	"""Ringul: platforma cu fustă neagră („KING” pe fiecare latură), pânza cu coroana desenată, patru stâlpi cu perne,
	trei rânduri de corzi, scara dinspre bar, scăunelul și găleata din colțul lui King. `poarta` = corzile care se
	întind peste intrare cât ține lupta."""
	piese.append(cub("Platforma ring", (2 * RP, 2 * RP, RH - 0.04), (0, RY, (RH - 0.04) / 2), NEGRU))
	piese.append(cub("Panza ring", (2 * RP - 0.02, 2 * RP - 0.02, 0.05), (0, RY, RH - 0.025), CROM))
	piese.append(cub("Chenar", (2 * RP + 0.03, 2 * RP + 0.03, 0.1), (0, RY, RH - 0.12), ROSU))
	_cutie_coliziune(col, (2 * RP, 2 * RP, RH), (0, RY, RH / 2))
	# banda LED de sub chenar, pe toate laturile
	for s in (-1, 1):
		lumini.append(cub("Led ring", (2 * RP - 0.1, 0.02, 0.05), (0, RY + s * (RP + 0.012), RH - 0.24), ROSU_APRINS))
		lumini.append(cub("Led ring", (0.02, 2 * RP - 0.1, 0.05), (s * (RP + 0.012), RY, RH - 0.24), ROSU_APRINS))
	for u, x, y in ((math.pi / 2, RP + 0.014, RY), (-math.pi / 2, -RP - 0.014, RY), (math.pi, 0, RY + RP + 0.014)):
		piese.append(_text_o_fata("Scris fusta", "KING    KING    KING", (x, y, 0.32), 0.42, AUR, rot=(1.5708, 0, u)))
	# desenul de pe pânză: cercul, coroana, numele (plat, cu 1 cm peste pânză)
	n = 28
	for k in range(n):
		u = k * math.tau / n
		piese.append(cub("Cerc panza", (0.47, 0.09, 0.012), (math.cos(u) * 2.05, RY + math.sin(u) * 2.05, RH + 0.004), ROSU, rot=(0, 0, u + math.pi / 2)))
	coroana = [(-0.95, 0.2), (0.95, 0.2), (1.1, 1.15), (0.55, 0.7), (0.0, 1.35), (-0.55, 0.7), (-1.1, 1.15)]
	for a, b, c in ((0, 1, 3), (1, 2, 3), (0, 3, 5), (3, 4, 5), (0, 5, 6)):
		piese.append(prisma("Coroana panza", [(coroana[i][0], RY + coroana[i][1] - 0.1) for i in (a, b, c)], "xy", RH, RH + 0.012, AUR))
	piese.append(_text_o_fata("Scris panza", "KING", (0, RY - 0.85, RH + 0.014), 1.05, ROSU, rot=(0, 0, 0)))
	r = random.Random(4)
	for _ in range(16):  # pete vechi de sânge
		a, d = r.uniform(0, math.tau), r.uniform(0.6, 3.6)
		piese.append(cilindru("Pata", r.uniform(0.03, 0.14), 0.01, 0.006, (math.cos(a) * d, RY + math.sin(a) * d, RH + 0.018 + r.uniform(0, 0.004)),
			ROSU_INCHIS, laturi=7))
	# stâlpii, corzile (de la stâlp la stâlp; în față cu golul intrării)
	for x, y, cul in ((-RF, RY - RF, ROSU), (RF, RY - RF, ALB), (-RF, RY + RF, ALB), (RF, RY + RF, ALBASTRU)):
		_stalp_coarda("Stalp ring", x, y, cul, piese, col)
	for k, z in enumerate(CORZI):
		cul = (ALB, ROSU_APRINS, ALB)[k]
		zz = RH + z
		for a, b in (((-RF, RY + RF), (RF, RY + RF)), ((-RF, RY - RF), (-RF, RY + RF)), ((RF, RY - RF), (RF, RY + RF)),
				((-RF, RY - RF), (-POARTA, RY - RF)), ((POARTA, RY - RF), (RF, RY - RF))):
			piese.append(os_intre("Coarda", (a[0], a[1], zz), (b[0], b[1], zz), 0.024, cul, laturi=6))
		poarta.append(os_intre("Coarda poarta", (-POARTA, RY - RF, zz), (POARTA, RY - RF, zz), 0.024, cul, laturi=6))
	for s in (-1, 1):  # stâlpișorii intrării
		piese.append(cilindru("Stalp poarta", 0.035, 0.035, 1.4, (s * POARTA, RY - RF, RH + 0.7), METAL, laturi=6))
	for x in (-2.0, 2.0):  # legăturile verticale dintre corzi
		piese.append(cub("Legatura corzi", (0.03, 0.03, 0.85), (x, RY + RF, RH + 0.85), NEGRU))
		piese.append(cub("Legatura corzi", (0.03, 0.03, 0.85), (-RF, RY + x, RH + 0.85), NEGRU))
		piese.append(cub("Legatura corzi", (0.03, 0.03, 0.85), (RF, RY + x, RH + 0.85), NEGRU))
	for s in (-1, 1):
		_cutie_coliziune(col, (0.12, 2 * RF, 1.8), (s * RF, RY, RH + 0.9))
		_cutie_coliziune(col, (RF - POARTA, 0.12, 1.8), (s * (RF + POARTA) / 2, RY - RF, RH + 0.9))
	_cutie_coliziune(col, (2 * RF, 0.12, 1.8), (0, RY + RF, RH + 0.9))
	# scara (5 trepte de 18 cm), cu o dungă LED pe fiecare treaptă
	for k in range(5):
		z = 0.18 * (k + 1) - (0.004 if k == 4 else 0)
		y = RY - RP - 1.4 + 0.28 * k
		piese.append(cub("Treapta ring", (1.7, 0.28 * (5 - k), 0.18), (0, y + 0.14 * (5 - k), z - 0.09), METAL_INCHIS))
		lumini.append(cub("Led treapta", (1.5, 0.012, 0.03), (0, y - 0.01, z - 0.05), AUR))
	col.append(prisma("Rampa", [(RY - RP - 1.42, 0.0), (RY - RP + 0.02, 0.0), (RY - RP + 0.02, RH), (RY - RP, RH)], "yz", -0.85, 0.85, NEGRU))
	# colțul lui King (în spate, dreapta): scăunelul, găleata, prosopul — în afara corzilor, pe marginea platformei
	piese.append(cilindru("Scaunel", 0.17, 0.17, 0.05, (RF + 0.33, RY + 3.2, RH + 0.5), ROSU, laturi=10))
	for k in range(3):
		u = k * math.tau / 3
		piese.append(os_intre("Picior scaunel", (RF + 0.33, RY + 3.2, RH + 0.48), (RF + 0.33 + math.cos(u) * 0.16, RY + 3.2 + math.sin(u) * 0.16, RH), 0.015, METAL, laturi=5))
	piese.append(cilindru("Galeata", 0.11, 0.15, 0.28, (RF + 0.33, RY + 2.5, RH + 0.14), CROM, laturi=10))
	piese.append(cub("Prosop", (0.05, 0.34, 0.4), (RF + 0.02, RY + 1.6, RH + 1.09), ALB))


def _scara(piese, lumini, col, s):
	"""O scară de fier pe lângă perete (s = -1 stânga, 1 dreapta), cu balustradă spre sală și LED pe margini."""
	xm = s * (SX0 + SX1) / 2
	lat = SX1 - SX0
	for k in range(TREPTE):
		z = H1 - (H1 / TREPTE) * (k + 1)
		y = YB + LAT_TR * (k + 0.5)
		piese.append(cub("Treapta", (lat, LAT_TR + 0.03, 0.05), (xm, y, z + H1 / TREPTE - 0.025 - 0.175), METAL_INCHIS))
		piese.append(cub("Contratreapta", (lat, 0.02, 0.13), (xm, y - LAT_TR / 2 + 0.02, z - 0.115 + 0.175), NEGRU))
		if k % 2 == 0:
			lumini.append(cub("Led scara", (0.03, 0.12, 0.02), (s * SX0 + s * 0.04, y, z + 0.012), ROSU_APRINS))
	# vangul și balustrada
	for x in (s * SX0, s * (SX1 + 0.02)):
		piese.append(prisma("Vang", [(YB, H1 - 0.35), (YB, H1 + 0.02), (YS, 0.02), (YS - 0.65, 0.0)], "yz", x - 0.03, x + 0.03, NEGRU))
	piese.append(os_intre("Mana curenta", (s * SX0, YB, H1 + 1.0), (s * SX0, YS, 1.0), 0.03, CROM, laturi=6))
	piese.append(os_intre("Mana curenta", (s * SX0, YB, H1 + 0.55), (s * SX0, YS, 0.55), 0.015, METAL, laturi=5))
	for k in range(7):
		t = k / 6
		z = H1 * (1 - t)
		y = YB + (YS - YB) * t
		piese.append(cub("Montant", (0.04, 0.04, 1.0), (s * SX0, y, z + 0.5), METAL))
	# coliziunea: rampa (o placă groasă, treci pe sub ea) și peretele balustradei
	col.append(prisma("Rampa", [(YB - 0.02, H1), (YB - 0.02, H1 - 0.4), (YS - 0.7, 0.0), (YS, 0.0)], "yz", min(s * SX0, s * (LX + 0.02)), max(s * SX0, s * (LX + 0.02)), NEGRU))
	col.append(prisma("Rampa", [(YB, H1 - 0.3), (YB, H1 + 1.1), (YS, 1.1), (YS, 0.0)], "yz", s * SX0 - 0.05, s * SX0 + 0.05, NEGRU))


def _boxe(piese, lumini, col, x, y, z, n, s=1.0):
	"""Un turn de boxe: n cutii cu difuzoare (con + capac) spre -Y."""
	for k in range(n):
		zz = z + 0.55 * s + k * 1.12 * s
		piese.append(cub("Boxa", (1.1 * s, 0.9 * s, 1.1 * s), (x, y, zz), NEGRU))
		for dz, raza in ((-0.2, 0.3), (0.32, 0.13)):
			piese.append(cilindru("Con boxa", raza * s, raza * 0.55 * s, 0.05, (x, y - 0.46 * s, zz + dz * s), METAL_INCHIS, laturi=14, rot=(1.5708, 0, 0)))
			piese.append(sfera("Capac boxa", raza * 0.4 * s, (x, y - 0.47 * s, zz + dz * s), METAL, scara=(1, 0.5, 1), segmente=8, inele=5))
	_cutie_coliziune(col, (1.1 * s, 0.9 * s, 1.12 * s * n), (x, y, z + 0.56 * s * n))


def _bar(piese, lumini, col):
	"""Barul de sub balcon, lipit de peretele dinspre ușă: tejgheaua cu LED, rafturile luminate cu sticle, taburetele."""
	r = random.Random(21)
	bx, by0, by1 = 4.6, -7.5, -6.85
	piese.append(cub("Tejghea", (2 * bx, by1 - by0, 1.02), (0, (by0 + by1) / 2, 0.51), NEGRU2))
	piese.append(cub("Blat", (2 * bx + 0.16, by1 - by0 + 0.2, 0.06), (0, (by0 + by1) / 2, 1.05), METAL_INCHIS))
	lumini.append(cub("Led bar", (2 * bx - 0.1, 0.02, 0.05), (0, by1 + 0.012, 0.9), ROSU_APRINS))
	for x in range(-4, 5):
		piese.append(cub("Panou bar", (0.05, 0.03, 0.8), (x * 1.0, by1 + 0.01, 0.42), METAL))
	_cutie_coliziune(col, (2 * bx + 0.1, by1 - by0 + 0.15, 1.08), (0, (by0 + by1) / 2, 0.54))
	# rafturile din spate
	piese.append(cub("Fund raft", (7.6, 0.06, 2.0), (0, Y0 + 0.05, 2.0), NEGRU2))
	for k, z in enumerate((1.1, 1.65, 2.2)):
		piese.append(cub("Raft", (7.6, 0.3, 0.04), (0, Y0 + 0.2, z), METAL))
		lumini.append(cub("Led raft", (7.4, 0.015, 0.03), (0, Y0 + 0.36, z - 0.005), ALB if k != 1 else ROSU_APRINS))
		x = -3.6
		while x < 3.6:
			cul = r.choice((VERDE, AUR, ROSU, ALB, TEAL, BRONZ, MOV))
			h = r.uniform(0.2, 0.3)
			piese.append(cilindru("Sticla", 0.04, 0.04, h, (x, Y0 + 0.2, z + 0.02 + h / 2), cul, laturi=6))
			piese.append(cilindru("Gat sticla", 0.016, 0.014, 0.09, (x, Y0 + 0.2, z + 0.06 + h), cul, laturi=5))
			x += r.uniform(0.13, 0.24)
	piese.append(cub("Dulap bar", (7.6, 0.5, 0.95), (0, Y0 + 0.27, 0.475), LEMN))
	_cutie_coliziune(col, (7.6, 0.55, 2.6), (0, Y0 + 0.27, 1.3))
	for x in (-3.8, -2.6, -1.4, 1.4, 2.6, 3.8):
		piese.append(cilindru("Sezut taburet", 0.17, 0.17, 0.07, (x, by1 + 0.5, 0.76), ROSU_INCHIS, laturi=10))
		piese.append(cilindru("Picior taburet", 0.03, 0.03, 0.72, (x, by1 + 0.5, 0.37), CROM, laturi=6))
		piese.append(cilindru("Talpa taburet", 0.17, 0.15, 0.03, (x, by1 + 0.5, 0.015), CROM, laturi=10))
		_cutie_coliziune(col, (0.3, 0.3, 0.8), (x, by1 + 0.5, 0.4))
	for x in (-3.1, -0.6, 0.9, 3.3):  # pahare uitate pe blat
		piese.append(cilindru("Pahar", 0.03, 0.036, 0.1, (x, -7.05, 1.13), ALB, laturi=7))
	lumini.append(_text("Scris bar", "BAR", (0, Y0 + 0.12, 2.75), 0.55, ROSU_APRINS, rot=(1.5708, 0, math.pi)))


def _loja(piese, col, s):
	"""Canapelele de sub balcon, în colțuri (s = stânga / dreapta), cu masa joasă."""
	x = s * (LX - 0.5)
	piese.append(cub("Sezut loja", (0.9, 3.6, 0.42), (x, -7.6, 0.21), ROSU_INCHIS))
	piese.append(cub("Spatar loja", (0.25, 3.6, 0.6), (s * (LX - 0.14), -7.6, 0.72), ROSU_INCHIS))
	piese.append(cub("Sezut loja", (2.4, 0.9, 0.41), (s * (LX - 2.2), Y0 + 0.5, 0.205), ROSU_INCHIS))
	piese.append(cub("Spatar loja", (2.4, 0.25, 0.59), (s * (LX - 2.2), Y0 + 0.14, 0.705), ROSU_INCHIS))
	for y in (-9.0, -7.9, -6.8):
		piese.append(cub("Cusatura", (0.91, 0.015, 0.015), (x, y, 0.425), NEGRU))
	xm = s * (LX - 2.4)
	piese.append(cub("Masuta", (0.9, 0.9, 0.05), (xm, -7.7, 0.42), METAL))
	piese.append(cub("Picior masuta", (0.12, 0.12, 0.4), (xm, -7.7, 0.2), NEGRU))
	for dx, dy, cul in ((0.2, 0.1, VERDE), (-0.15, -0.2, AUR), (0.05, 0.28, VERDE)):
		piese.append(cilindru("Sticla", 0.032, 0.03, 0.2, (xm + dx, -7.7 + dy, 0.545), cul, laturi=6))
	_cutie_coliziune(col, (0.9, 3.6, 0.95), (x, -7.6, 0.475))
	_cutie_coliziune(col, (2.4, 0.9, 0.95), (s * (LX - 2.2), Y0 + 0.5, 0.475))
	_cutie_coliziune(col, (0.9, 0.9, 0.46), (xm, -7.7, 0.23))


def _scena_dj(piese, lumini, col):
	piese.append(cub("Scena", (2 * DX, Y1 - DY, DZ), (0, (DY + Y1) / 2, DZ / 2), NEGRU))
	piese.append(cub("Buza scena", (2 * DX + 0.06, 0.1, 0.08), (0, DY - 0.02, DZ - 0.03), METAL))
	lumini.append(cub("Led scena", (2 * DX - 0.1, 0.02, 0.06), (0, DY - 0.015, 0.55), ROSU_APRINS))
	_cutie_coliziune(col, (2 * DX, Y1 - DY, DZ), (0, (DY + Y1) / 2, DZ / 2))
	_cutie_coliziune(col, (2 * DX, 0.1, 3.0), (0, DY + 0.05, DZ + 1.5))  # pe scenă nu urci
	# pupitrul cu platanele și mixerul
	yp = 13.55
	piese.append(cub("Pupitru", (2.6, 0.7, 0.95), (0, yp, DZ + 0.475), NEGRU2))
	piese.append(cub("Blat pupitru", (2.7, 0.8, 0.05), (0, yp, DZ + 0.975), METAL_INCHIS))
	for s in (-1, 1):
		piese.append(cub("Platan", (0.62, 0.5, 0.08), (s * 0.72, yp + 0.05, DZ + 1.04), NEGRU))
		piese.append(cilindru("Disc", 0.2, 0.2, 0.02, (s * 0.72, yp + 0.05, DZ + 1.095), METAL, laturi=16))
		piese.append(cilindru("Eticheta disc", 0.06, 0.06, 0.012, (s * 0.72, yp + 0.05, DZ + 1.112), ROSU, laturi=10))
	piese.append(cub("Mixer", (0.5, 0.5, 0.1), (0, yp + 0.05, DZ + 1.05), NEGRU))
	for i in range(4):
		for j in range(3):
			(lumini if (i + j) % 3 == 0 else piese).append(cub("Buton", (0.03, 0.03, 0.02), (-0.15 + i * 0.1, yp - 0.08 + j * 0.1, DZ + 1.112), ROSU_APRINS if (i + j) % 3 == 0 else CROM))
	lumini.append(_text("Scris pupitru", "NO SLEEP", (0, yp - 0.37, DZ + 0.5), 0.36, ALB))
	# rama ecranului (ecranul e pus în Godot: ecran_club.gdshader)
	for s in (-1, 1):
		piese.append(cub("Rama ecran", (0.12, 0.2, 5.3), (s * 5.06, Y1 - 0.1, 4.3), METAL))
	for z in (1.7, 6.9):
		piese.append(cub("Rama ecran", (10.24, 0.2, 0.12), (0, Y1 - 0.1, z), METAL))
	for s in (-1, 1):
		_boxe(piese, lumini, col, s * 6.4, 14.6, 0.0, 4)
		_boxe(piese, lumini, col, s * 7.9, 15.0, 0.0, 3)


def _grinda(piese, a, b, latura=0.3):
	"""Grindă de scenă (truss) din patru țevi cu zăbrele, pe X sau pe Y."""
	pe_x = abs(a[0] - b[0]) > abs(a[1] - b[1])
	for i in (-1, 1):
		for j in (-1, 1):
			d = (0, i * latura / 2, j * latura / 2) if pe_x else (i * latura / 2, 0, j * latura / 2)
			piese.append(os_intre("Teava", tuple(a[k] + d[k] for k in range(3)), tuple(b[k] + d[k] for k in range(3)), 0.022, CROM, laturi=5))
	lung = math.dist(a, b)
	n = int(lung / 0.5)
	for k in range(n):
		t0, t1 = k / n, (k + 1) / n
		pa = [a[i] + (b[i] - a[i]) * t0 for i in range(3)]
		pb = [a[i] + (b[i] - a[i]) * t1 for i in range(3)]
		s = latura / 2 * (1 if k % 2 else -1)
		for i in (-1, 1):
			d = i * latura / 2
			q0 = (pa[0], pa[1] + d, pa[2] - s) if pe_x else (pa[0] + d, pa[1], pa[2] - s)
			q1 = (pb[0], pb[1] + d, pb[2] + s) if pe_x else (pb[0] + d, pb[1], pb[2] + s)
			piese.append(os_intre("Zabrea", q0, q1, 0.012, METAL, laturi=4))


def club(cale):
	"""Sala. Piese: `Club`, `PereteNegru` (pereții și tavanul, material_negru.tres), `Lumini` (LED-urile),
	`Poarta` (corzile de la intrarea ringului), `Coliziune`."""
	curata()
	piese, negre, lumini, poarta, col = [], [], [], [], []
	r = random.Random(17)

	def strange():
		piese[:] = [uneste(piese, "Club")]

	# --- podeaua de jos: plăci de beton lustruit, sub toată sala
	for i in range(-11, 11, 2):
		for j in range(-10, 16, 2):
			piese.append(cub("Placa", (1.985, 1.985, 0.04), (i + 1.0, j + 1.0, -0.02), r.choice((METAL_INCHIS, METAL_INCHIS, BETON, NEGRU2))))
	piese.append(cub("Sapa", (2 * LX, Y1 - Y0, 0.1), (0, (Y0 + Y1) / 2, -0.08), NEGRU))
	_cutie_coliziune(col, (2 * LX + 1, Y1 - Y0 + 1, 0.4), (0, (Y0 + Y1) / 2, -0.2))
	# --- balconul
	piese.append(cub("Balcon", (2 * LX, YB - Y0, GB - 0.02), (0, (Y0 + YB) / 2, H1 - GB / 2 - 0.01), NEGRU2))
	for i in range(-11, 11, 2):
		for j, dy in ((Y0, 2.0), (Y0 + 2, 2.0), (Y0 + 4, 2.0), (Y0 + 6, 0.8)):
			piese.append(cub("Tabla balcon", (1.985, dy - 0.015, 0.02), (i + 1.0, j + dy / 2, H1 - 0.01), METAL if (i + int(j)) % 4 else METAL_INCHIS))
	_cutie_coliziune(col, (2 * LX, YB - Y0, GB), (0, (Y0 + YB) / 2, H1 - GB / 2))
	lumini.append(cub("Led balcon", (2 * SX0 - 0.2, 0.02, 0.06), (0, YB + 0.012, H1 - 0.15), ROSU_APRINS))
	# balustrada, între scări
	for x in range(-8, 9):
		piese.append(cub("Montant", (0.04, 0.04, 1.05), (x * 1.06, YB - 0.08, H1 + 0.525), METAL))
	for z, raza in ((1.05, 0.032), (0.7, 0.014), (0.4, 0.014), (0.12, 0.014)):
		piese.append(os_intre("Mana curenta", (-SX0, YB - 0.08, H1 + z), (SX0, YB - 0.08, H1 + z), raza, CROM if z > 1 else METAL, laturi=6))
	_cutie_coliziune(col, (2 * SX0, 0.12, 1.2), (0, YB - 0.08, H1 + 0.6))
	for s in (-1, 1):  # bucățica dintre scară și perete
		piese.append(cub("Montant", (0.04, 0.04, 1.05), (s * (SX1 + 0.1), YB - 0.08, H1 + 0.525), METAL))
	strange()
	for s in (-1, 1):
		_scara(piese, lumini, col, s)
	strange()
	# stâlpii balconului
	for x in (-7.6, -5.6, 5.6, 7.6):
		piese.append(cub("Stalp", (0.36, 0.36, H1 - GB), (x, YB - 0.5, (H1 - GB) / 2), BETON))
		for z in (0.3, 0.6, 0.9):
			piese.append(cub("Banda stalp", (0.38, 0.38, 0.12), (x, YB - 0.5, z), AUR if z != 0.6 else NEGRU))
		_cutie_coliziune(col, (0.36, 0.36, H1), (x, YB - 0.5, H1 / 2))
	# --- pereții (negri), tavanul
	usa = [(-0.5, 0.5, H1, H1 + 2.2)]
	perete(negre, "Perete usa", "x", -LX - G, LX + G, Y0 - G, Y0, 0.0, H, NEGRU, usa)
	for a, b in ((-LX - G, -0.5), (0.5, LX + G)):
		_cutie_coliziune(col, (b - a, G, H), ((a + b) / 2, Y0 - G / 2, H / 2))
	_cutie_coliziune(col, (1.0, G, H1), (0, Y0 - G / 2, H1 / 2))
	_cutie_coliziune(col, (1.0, G, H - H1 - 2.2), (0, Y0 - G / 2, (H + H1 + 2.2) / 2))
	negre.append(cub("Hol usa", (1.0, 0.04, 2.2), (0, Y0 - G - 0.1, H1 + 1.1), NEGRU))
	_cutie_coliziune(col, (1.2, 0.1, 2.4), (0, Y0 - G - 0.05, H1 + 1.2))
	for s in (-1, 1):
		negre.append(cub("Perete lateral", (G, Y1 - Y0, H), (s * (LX + G / 2), (Y0 + Y1) / 2, H / 2), NEGRU))
		_cutie_coliziune(col, (G, Y1 - Y0 + 1, H), (s * (LX + G / 2), (Y0 + Y1) / 2, H / 2))
	negre.append(cub("Perete DJ", (2 * LX + 2 * G, G, H), (0, Y1 + G / 2, H / 2), NEGRU))
	_cutie_coliziune(col, (2 * LX + 2 * G, G, H), (0, Y1 + G / 2, H / 2))
	negre.append(cub("Tavan", (2 * LX, Y1 - Y0, 0.1), (0, (Y0 + Y1) / 2, H + 0.05), NEGRU))
	# pilaștri de beton, panouri de burete, dungi LED verticale
	for y in (-1.0, 3.0, 7.0, 11.0):
		for s in (-1, 1):
			piese.append(cub("Pilastru", (0.22, 0.6, H), (s * (LX - 0.1), y + 1.0 * 0, H / 2), BETON))
			lumini.append(cub("Led perete", (0.02, 0.06, 5.5), (s * (LX - 0.222), y, 5.0), ROSU_APRINS))
	for s in (-1, 1):
		for y in (1.0, 5.0, 9.0, 13.0):
			for i in range(3):
				for j in range(2):
					piese.append(cub("Burete", (0.08, 0.86, 0.86), (s * (LX - 0.045 - 0.03 * ((i + j) % 2)), y - 0.9 + i * 0.9, 5.2 + j * 0.9), NEGRU2 if (i + j) % 2 else METAL_INCHIS))
	# conducte de ventilație pe tavan
	for x in (-9.2, 9.2):
		piese.append(cilindru("Tubulatura", 0.35, 0.35, 24.0, (x, 3.0, H - 0.55), METAL, laturi=10, rot=(1.5708, 0, 0)))
		for y in range(-8, 15, 3):
			piese.append(cilindru("Inel tubulatura", 0.375, 0.375, 0.08, (x, y, H - 0.55), METAL_INCHIS, laturi=10, rot=(1.5708, 0, 0)))
	strange()
	# --- grinzile de lumini: pătratul de deasupra ringului și cele două de-a latul
	zg = 6.7
	for s in (-1, 1):
		_grinda(piese, (-4.6, RY + s * 4.6, zg), (4.6, RY + s * 4.6, zg))
		_grinda(piese, (s * 4.6, RY - 4.6, zg), (s * 4.6, RY + 4.6, zg))
	_grinda(piese, (-LX + 0.4, 11.4, zg), (LX - 0.4, 11.4, zg))
	_grinda(piese, (-LX + 0.4, -2.0, zg + 0.5), (LX - 0.4, -2.0, zg + 0.5))
	for x in (-4.6, 4.6):
		for y in (RY - 4.6, RY + 4.6):
			piese.append(os_intre("Cablu grinda", (x, y, zg), (x, y, H), 0.012, METAL, laturi=4))
	# lămpile stroboscopice (cutiile; luminile le face lumini_club.gd)
	for x, y, z in ((-4.6, 11.2, zg - 0.3), (0, 11.2, zg - 0.3), (4.6, 11.2, zg - 0.3), (-6, -1.8, zg + 0.2), (6, -1.8, zg + 0.2)):
		piese.append(cub("Corp strob", (0.7, 0.2, 0.22), (x, y, z), NEGRU))
		lumini.append(cub("Bec strob", (0.6, 0.02, 0.14), (x, y - 0.108 if y > 0 else y + 0.108, z), ALB))
	strange()
	_ring(piese, lumini, poarta, col)
	strange()
	_bar(piese, lumini, col)
	for s in (-1, 1):
		_loja(piese, col, s)
	strange()
	_scena_dj(piese, lumini, col)
	strange()
	# --- sus, pe balcon: mese înalte, canapea, garderoba, semnul de ieșire, afișe
	for x, y in ((-3.4, -4.6), (3.4, -4.6), (-6.6, -5.2), (6.6, -5.2)):
		piese.append(cilindru("Masa inalta", 0.36, 0.36, 0.05, (x, y, H1 + 1.08), METAL_INCHIS, laturi=12))
		piese.append(cilindru("Picior masa", 0.04, 0.04, 1.06, (x, y, H1 + 0.53), CROM, laturi=6))
		piese.append(cilindru("Talpa masa", 0.26, 0.24, 0.03, (x, y, H1 + 0.015), CROM, laturi=12))
		piese.append(cilindru("Sticla", 0.032, 0.03, 0.2, (x + 0.12, y - 0.05, H1 + 1.205), VERDE, laturi=6))
		piese.append(cilindru("Pahar", 0.03, 0.036, 0.1, (x - 0.12, y + 0.08, H1 + 1.155), ALB, laturi=7))
		_cutie_coliziune(col, (0.5, 0.5, 1.1), (x, y, H1 + 0.55))
	for s in (-1, 1):
		piese.append(cub("Sezut loja", (3.4, 0.85, 0.42), (s * 4.6, Y0 + 0.45, H1 + 0.21), ROSU_INCHIS))
		piese.append(cub("Spatar loja", (3.4, 0.22, 0.6), (s * 4.6, Y0 + 0.12, H1 + 0.72), ROSU_INCHIS))
		_cutie_coliziune(col, (3.4, 0.85, 0.9), (s * 4.6, Y0 + 0.45, H1 + 0.45))
	piese.append(cub("Garderoba", (0.7, 2.6, 1.05), (-9.4, -8.0, H1 + 0.525), NEGRU2))
	piese.append(cub("Blat garderoba", (0.85, 2.7, 0.05), (-9.4, -8.0, H1 + 1.075), METAL))
	_cutie_coliziune(col, (0.8, 2.7, 1.1), (-9.4, -8.0, H1 + 0.55))
	piese.append(os_intre("Bara haine", (-10.6, -9.6, H1 + 1.75), (-10.6, -6.6, H1 + 1.75), 0.02, CROM, laturi=6))
	y = -9.4
	while y < -6.7:
		piese.append(cub("Haina", (0.42, 0.1, r.uniform(0.8, 1.1)), (-10.6, y, H1 + 1.2), r.choice((NEGRU, LEMN, ALBASTRU, ROSU_INCHIS, METAL)), rot=(0, 0, r.uniform(-0.15, 0.15))))
		y += r.uniform(0.16, 0.3)
	lumini.append(_text("Scris garderoba", "COATS  $5", (-9.02, -8.0, H1 + 0.6), 0.26, ALB, rot=(1.5708, 0, math.pi / 2)))
	piese.append(cub("Panou exit", (0.9, 0.06, 0.34), (0, Y0 + 0.04, H1 + 2.5), NEGRU))
	lumini.append(_text("Scris exit", "EXIT", (0, Y0 + 0.08, H1 + 2.5), 0.24, ROSU_APRINS, rot=(1.5708, 0, math.pi)))
	piese.append(cub("Toc usa", (0.08, 0.3, 2.24), (-0.54, Y0 - 0.1, H1 + 1.12), METAL))
	piese.append(cub("Toc usa", (0.08, 0.3, 2.24), (0.54, Y0 - 0.1, H1 + 1.12), METAL))
	piese.append(cub("Toc usa", (1.16, 0.3, 0.08), (0, Y0 - 0.1, H1 + 2.24), METAL))
	for x, t1, t2 in ((-1.7, "TONIGHT", "KING vs YOU"), (1.7, "NO PHOTOS", "NO REFUNDS")):
		piese.append(cub("Afis", (1.05, 0.02, 1.4), (x, Y0 + 0.012, H1 + 1.6), NEGRU2))
		piese.append(cub("Chenar afis", (0.95, 0.02, 0.05), (x, Y0 + 0.022, H1 + 2.12), ROSU))
		piese.append(_text_o_fata("Scris afis", t1, (x, Y0 + 0.034, H1 + 1.85), 0.17, ALB, rot=(1.5708, 0, math.pi)))
		piese.append(_text_o_fata("Scris afis", t2, (x, Y0 + 0.034, H1 + 1.3), 0.14, AUR, rot=(1.5708, 0, math.pi)))
	strange()
	uneste(piese, "Club")
	uneste(negre, "PereteNegru")
	uneste(lumini, "Lumini")
	uneste(poarta, "Poarta")
	uneste(col, "Coliziune")
	exporta(os.path.join(cale, "club.glb"))


# ---------------------------------------------------------------------------------------------------------------
# Oamenii din club (casino_oameni.om, în picioare, cu picioarele separate)
# ---------------------------------------------------------------------------------------------------------------

BRATE_JOS = {"poza_D": ((-0.27, 0.0, 1.13), (-0.2, -0.24, 1.08)), "poza_S": ((0.27, 0.0, 1.13), (0.2, -0.24, 1.08))}
BRATE_SUS = {"poza_D": ((-0.31, -0.08, 1.6), (-0.2, -0.14, 1.86)), "poza_S": ((0.31, -0.08, 1.6), (0.2, -0.14, 1.86))}
UN_BRAT = {"poza_D": ((-0.31, -0.08, 1.6), (-0.2, -0.14, 1.86)), "poza_S": ((0.27, 0.0, 1.13), (0.16, -0.24, 1.14))}


def _stil(**k):
	s = {"piele": PIELE, "piele_umbra": PIELE_UMBRA, "haina": NEGRU, "haina_umbra": NEGRU2, "camasa": NEGRU, "pantaloni": NEGRU,
		"pantofi": NEGRU, "par": NEGRU, "in_picioare": True, "sezut": 0.86, "picioare_separate": True}
	s.update(k)
	return s


OAMENI_CLUB = {
	"club_om_1": _stil(stil_haina="tricou", maneca_scurta=True, stil_par="ras", ochelari="soare", lant=ALB, **BRATE_JOS),
	"club_om_2": _stil(stil_haina="rochie", brate_goale=True, femeie=True, haina=ROSU_INCHIS, haina_umbra=ROSU, stil_par="voluminos",
		par=ALB, par_suvita=CROM, buze=NEGRU, gura=ROSU_INCHIS, gros_brat=0.78, **BRATE_SUS),
	"club_om_3": _stil(stil_haina="gol", brate_goale=True, haina=PIELE, haina_umbra=PIELE_UMBRA, stil_par="ciufulit", ochelari="soare",
		slab=0.6, pantaloni=ALBASTRU, **UN_BRAT),
	"club_om_4": _stil(stil_haina="geaca", camasa=ALB, femeie=True, stil_par="scurt", par=ROSU, cercei=ALB, buze=ROSU, gura=ROSU_INCHIS,
		gros_brat=0.85, **BRATE_JOS),
	"club_om_5": _stil(stil_haina="trening", haina=TEAL, haina_umbra=ALBASTRU, camasa=ALB, dungi_maneca=ALB, pantaloni=TEAL, pantofi=ALB,
		stil_par="spate", tepi=LEMN, **BRATE_SUS),
	# DJ-ul: hanorac negru, ochelari, brațele pe platane
	"club_dj": _stil(stil_haina="tricou", haina=NEGRU2, camasa=NEGRU2, stil_par="chel", par=LEMN, barba=LEMN, ochelari="soare",
		scris_tricou=ROSU, poza_D=((-0.32, -0.14, 1.16), (-0.42, -0.4, 1.12)), poza_S=((0.32, -0.14, 1.16), (0.42, -0.4, 1.12))),
	# paznicul: costum, masiv, mâinile împreunate în față
	"club_paznic": _stil(stil_haina="sacou", camasa=ALB, cravata=NEGRU, stil_par="ras", ochelari="soare", gros_brat=1.3, lat=1.25, umeri=1.2,
		incruntat=0.3, tepi=LEMN, poza_D=((-0.3, -0.02, 1.12), (-0.07, -0.26, 0.98)), poza_S=((0.3, -0.02, 1.12), (0.05, -0.29, 0.99))),
}


def oameni(cale):
	for k, (nume, s) in enumerate(OAMENI_CLUB.items()):
		casino_oameni.om(cale, nume, s, 900 + k)
	# barmanul e cel de la URBAN, cu picioarele separate (în club poate fugi după tine)
	import bar
	casino_oameni.om(cale, "club_barman", dict(bar.BARMAN, picioare_separate=True), 91)


# ---------------------------------------------------------------------------------------------------------------
# King: boxerul cu coroană
# ---------------------------------------------------------------------------------------------------------------

KING = {
	"piele": PIELE, "piele_umbra": PIELE_UMBRA, "haina": PIELE, "haina_umbra": PIELE_UMBRA, "camasa": PIELE, "stil_haina": "gol",
	"brate_goale": True, "gros_brat": 1.65, "lat": 1.4, "umeri": 1.4, "par": NEGRU, "stil_par": "ras", "barbison": NEGRU, "mustata": NEGRU,
	"incruntat": -0.42, "nas": 1.25, "nas_rosu": True, "pantaloni": ROSU, "sezut": 0.9, "fara_picioare": True,
	# garda: coatele la coaste, mănușile la bărbie
	"poza_D": ((-0.38, -0.16, 1.2), (-0.17, -0.38, 1.42)), "poza_S": ((0.38, -0.16, 1.2), (0.17, -0.42, 1.46)),
}


def _king_extra(corp):
	"""Ce are în plus față de un om obișnuit. Piese: `CoapsaD/S` → `GambaD/S` (șold, genunchi), `ManusaD/S` (pe antebrațe),
	`Coroana` (pe `Cap`; cade când e învins), `Centura` (de campion), `Mantia` (pe `Corp`; o aruncă înainte de luptă)."""
	z0 = KING["sezut"]
	r = random.Random(5)
	# mușchii: pieptul, abdomenul, trapezii
	muschi = []
	for k in (-1, 1):
		muschi.append(sfera("Pectoral", 0.115, (0.105 * k, -0.068, z0 + 0.475), PIELE, scara=(1.05, 0.5, 0.75), segmente=10, inele=6))
		muschi.append(sfera("Trapez", 0.09, (0.12 * k, 0.03, z0 + 0.62), PIELE, scara=(1.2, 0.8, 0.7), segmente=8, inele=5))
		for j in range(3):
			muschi.append(sfera("Patratel", 0.044, (0.045 * k, -0.118 + 0.003 * j, z0 + 0.16 + j * 0.082), PIELE_UMBRA, scara=(0.95, 0.35, 0.8), segmente=8, inele=4))
	_parinte(uneste(muschi, "Muschi", (0, 0.03, z0 + 0.06)), corp)
	# picioarele: coapsa cu șortul, genunchiul; gamba cu gheata înaltă de box
	for k, l in ((-1, "D"), (1, "S")):
		sold, gen, gl = (0.14 * k, 0.03, z0 + 0.03), (0.155 * k, 0.0, 0.49), (0.165 * k, 0.03, 0.1)
		jos = tuple(a + (b - a) * 0.68 for a, b in zip(sold, gen))
		coapsa = [
			trunchi("Coapsa", [(sold, 0.12, 0.12), (gen, 0.078, 0.08)], PIELE, laturi=10, ref=(1, 0, 0)),
			trunchi("Sort", [((sold[0], sold[1], sold[2] + 0.05), 0.135, 0.15), (sold, 0.145, 0.15), (jos, 0.142, 0.148)], ROSU, laturi=12, ref=(1, 0, 0)),
			trunchi("Tiv sort", [(tuple(a + (b - a) * 0.62 for a, b in zip(sold, gen)), 0.15, 0.156), (jos, 0.15, 0.156)], AUR, laturi=12, ref=(1, 0, 0), capete=False),
			cub("Dunga sort", (0.02, 0.07, 0.26), (sold[0] + 0.146 * k, 0.02, sold[2] - 0.12), AUR),
			sfera("Genunchi", 0.08, gen, PIELE, segmente=8, inele=5)]
		ob_c = uneste(coapsa, "Coapsa" + l, sold)
		gamba = [
			trunchi("Gamba", [(gen, 0.074, 0.076), ((0.16 * k, 0.03, 0.36), 0.078, 0.088), (gl, 0.052, 0.054)], PIELE, laturi=10, ref=(1, 0, 0)),
			trunchi("Gheata", [((0.162 * k, 0.03, 0.32), 0.084, 0.092), (gl, 0.066, 0.07), ((0.165 * k, 0.03, 0.03), 0.066, 0.08)], NEGRU, laturi=10, ref=(1, 0, 0)),
			trunchi("Bot gheata", [((0.165 * k, 0.09, 0.055), 0.0, 0.0), ((0.165 * k, 0.07, 0.055), 0.06, 0.05), ((0.165 * k, -0.1, 0.045), 0.062, 0.04),
				((0.165 * k, -0.19, 0.035), 0.0, 0.0)], NEGRU, laturi=8, ref=(1, 0, 0)),
			trunchi("Talpa gheata", [((0.165 * k, y, 0.013), rx, 0.013) for y, rx in ((0.118, 0.035), (0.095, 0.064), (-0.09, 0.068), (-0.16, 0.044),
				(-0.198, 0.012))], ALB, laturi=8, ref=(1, 0, 0))]
		for j in range(4):
			gamba.append(cub("Siret", (0.07, 0.012, 0.012), (0.163 * k, -0.068 + 0.02 * (j / 3) - 0.004 * j, 0.12 + j * 0.055), ALB))
		_parinte(uneste(gamba, "Gamba" + l, gen), ob_c)
		# mănușa, peste degete
		ob_a = bpy.data.objects["Antebrat" + l]
		cot, inch = KING["poza_" + l]
		d = casino_oameni._norm(casino_oameni._scade(inch, cot))
		c = tuple(inch[i] + d[i] * 0.07 for i in range(3))
		m = [sfera("Manusa", 0.118, c, ROSU, scara=(1.0, 1.05, 1.1), segmente=12, inele=8),
			sfera("Deget manusa", 0.05, (c[0] - 0.085 * k, c[1] + 0.02, c[2] + 0.03), ROSU_APRINS, scara=(0.8, 1.0, 1.5), segmente=8, inele=5),
			os_intre("Manseta manusa", tuple(inch[i] - d[i] * 0.09 for i in range(3)), tuple(inch[i] + d[i] * 0.01 for i in range(3)), 0.088, AUR, laturi=12)]
		_parinte(uneste(m, "Manusa" + l, inch), ob_a)
	# centura de campion
	cen = [trunchi("Banda centura", [((0, 0.03, z0 + 0.06), 0.262, 0.166), ((0, 0.03, z0 + 0.17), 0.256, 0.17)], AUR, laturi=16, capete=False),
		cilindru("Placa centura", 0.105, 0.095, 0.03, (0, -0.152, z0 + 0.115), AUR, laturi=14, rot=(1.5708, 0, 0)),
		cilindru("Placa centura", 0.06, 0.05, 0.02, (0, -0.176, z0 + 0.115), ROSU, laturi=8, rot=(1.5708, 0, 0))]
	_parinte(uneste(cen, "Centura", (0, 0.03, z0 + 0.1)), corp)
	# coroana: banda, 7 vârfuri cu bile, pietrele roșii; puțin strâmbă
	cap = bpy.data.objects["Cap"]
	gz = z0 + 0.665
	cz, raza = gz + 0.275, 0.118
	cor = [trunchi("Banda coroana", [((0, 0.02, cz), raza - 0.014, raza), ((0, 0.02, cz + 0.055), raza - 0.008, raza + 0.008)], AUR, laturi=14, capete=False),
		trunchi("Banda coroana", [((0, 0.02, cz + 0.055), raza - 0.02, raza - 0.006), ((0, 0.02, cz), raza - 0.026, raza - 0.012)], AUR, laturi=14, capete=False),
		cilindru("Catifea coroana", raza - 0.02, raza - 0.03, 0.05, (0, 0.02, cz + 0.03), ROSU_INCHIS, laturi=14)]
	for k in range(7):
		u = -math.pi / 2 + k * math.tau / 7
		x, y = math.cos(u) * (raza - 0.008), 0.02 + math.sin(u) * (raza + 0.004)
		cor.append(trunchi("Varf coroana", [((x, y, cz + 0.045), 0.04, 0.009), ((x * 1.08, 0.02 + (y - 0.02) * 1.08, cz + 0.135), 0.004, 0.004)], AUR, laturi=6, ref=(-math.sin(u), math.cos(u), 0)))
		cor.append(sfera("Bila coroana", 0.013, (x * 1.09, 0.02 + (y - 0.02) * 1.09, cz + 0.142), AUR, segmente=6, inele=4))
		cor.append(sfera("Piatra coroana", 0.013, (x * 1.06, 0.02 + (y - 0.02) * 1.06, cz + 0.028), ROSU, segmente=6, inele=4))
	ob_cor = uneste(cor, "Coroana", (0, 0.02, cz))
	_parinte(ob_cor, cap)
	# mantia regală: de la umeri până la glezne, cu guler de blană albă
	man = []
	_mantie(man, "Panza mantie", z0 + 0.63, 0.14, (0.3, 0.17), (0.42, 0.36), math.pi * -0.06, math.pi * 1.06, ROSU_INCHIS, r, falduri=8, grosime=0.02)
	for k in range(15):
		u = math.pi * (-0.12 + 1.24 * k / 14)
		man.append(sfera("Blana", 0.06 + r.uniform(0, 0.012), (math.cos(u) * 0.27, 0.02 + math.sin(u) * 0.14, z0 + 0.645), ALB if k % 3 else NEGRU, segmente=7, inele=5))
	_parinte(uneste(man, "Mantia", (0, 0.03, z0 + 0.64)), corp)


def king(cale):
	s = dict(KING)
	s["extra"] = _king_extra
	casino_oameni.om(cale, "king", s, 950)


def toate(cale):
	club(cale)
	oameni(cale)
	king(cale)


if __name__ == "__main__":
	CALE = os.path.join(os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))), "models")
	cerute = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
	for nume in cerute or ["toate"]:
		globals()[nume](CALE)
