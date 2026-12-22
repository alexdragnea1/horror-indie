# Pistoalele din mâna ta: glock-ul roz (de la Head Witch) și cel placat cu aur, un Desert Eagle (easter egg-ul din spatele
# conacului). Refăcute pe 22.12 (owner: „vreau să arate mai polished”): profile adevărate în loc de cutii, muchii teșite
# care prind lumina, oțel și cauciuc adevărat lângă roz / aur.
#   blender --background --factory-startup --python tools/blender/pistoale.py                 (amândouă)
#   blender --background --factory-startup --python tools/blender/pistoale.py -- pistol_roz   (doar unul)
# Țeava spre +Y (în Godot -Z, înainte), sus = +Z, originea = locul unde îl ții (sus pe mâner).
# Piesele separate le mișcă scripts/pistol.gd: `Inchizator` + `OtelInchizator` + `Strasuri` / `LuciuInchizator` (fug
# înapoi la foc), `Tragaci` și `Cocos` (originea unde se rotesc), `Incarcator` (iese în lungul mânerului), `Pistol`
# (cadrul), `Otel` (țeava, cauciucul, pârghiile). Ce începe cu „Otel” și `Incarcator` rămân în culorile lor (vezi
# ModelPS2.MATERIAL_OTEL); restul e colorat în joc de material_roz.tres / material_aur.tres.
import math
import os
import sys

sys.path.append(os.path.dirname(os.path.abspath(__file__)))
from unelte import p, curata, cub, cilindru, sfera, uneste, exporta, trunchi, tesit  # noqa: E402
from lexy import prisma  # noqa: E402

DESCHIS = p("83b3b0")   # roz deschis în joc
MEDIU = p("778c96")     # roz mai închis
ADANC = p("6f6d7f")     # magenta (șanțuri)
ROSU = p("7b383a")
NEGRU = p("262d2f")
CAUCIUC = p("2a3c3d")
GRI = p("5e5356")
OTEL = p("6f6d7f")
OTEL_DESCHIS = p("778c96")
ALB = p("83b3b0")
AUR = p("a18463")
AUR_INCHIS = p("a56850")
INCLINARE = -0.28       # mânerul, spre spate


def placa(nume, puncte, latime, culoare, muchie=0.0, culoare_muchie=None, x=0.0, segmente=1):
	"""Profil din lateral (y, z) extrudat pe lățime, cu muchiile teșite."""
	ob = prisma(nume, puncte, "yz", x - latime / 2, x + latime / 2, culoare)
	return tesit(ob, muchie, culoare_muchie, segmente) if muchie > 0 else ob


def ax(nume, raza, x0, x1, y, z, culoare, laturi=8):
	"""Cilindru culcat pe X (știfturi, butoane)."""
	return cilindru(nume, raza, raza, abs(x1 - x0), ((x0 + x1) / 2, y, z), culoare, laturi=laturi, rot=(0, math.pi / 2, 0))


def pe_y(nume, raza, y0, y1, x, z, culoare, laturi=10, raza_sus=None):
	return cilindru(nume, raza, raza if raza_sus is None else raza_sus, y1 - y0, (x, (y0 + y1) / 2, z), culoare, laturi=laturi, rot=(-math.pi / 2, 0, 0))


def inima(cy, cz, marime):
	"""Conturul unei inimi (y, z), răsucită puțin ca mânerul."""
	puncte = []
	for k in range(16):
		u = k * math.tau / 16
		a = 16 * math.sin(u) ** 3 / 17.0
		b = (13 * math.cos(u) - 5 * math.cos(2 * u) - 2 * math.cos(3 * u) - math.cos(4 * u)) / 17.0
		c, s = math.cos(INCLINARE), math.sin(INCLINARE)
		puncte.append((cy + marime * (a * c - b * s), cz + marime * (a * s + b * c)))
	return puncte


def incarcator(centru, talpa, lung=0.1):
	"""Tubul de oțel din mâner, cu fereastra prin care se văd gloanțele, talpa lată de cauciuc și două gloanțe sus.
	În joc iese în lungul lui: în Godot (0, -0,961, 0,276) = în jos și puțin spre spate."""
	c, d = math.cos(INCLINARE), math.sin(INCLINARE)

	def pe_ax(z, y=0.0, x=0.0):  # `z` în lungul mânerului, `y` spre față
		return (centru[0] + x, centru[1] + y * c - z * d, centru[2] + y * d + z * c)
	r = (INCLINARE, 0, 0)
	piese = [
		tesit(cub("Tub", (0.02, 0.036, lung), pe_ax(0.0), OTEL, rot=r), 0.003, OTEL_DESCHIS),
		tesit(cub("Talpa magazie", (talpa[0], talpa[1], 0.013), pe_ax(-0.0605, 0.001), NEGRU, rot=r), 0.0035, GRI),
	]
	for k in range(5):  # găurile prin care numeri gloanțele
		piese.append(cub("Gaura", (0.0212, 0.005, 0.005), pe_ax(-0.03 + k * 0.015, -0.009), AUR, rot=r))
	for k, x in ((0, -0.004), (1, 0.004)):
		piese.append(trunchi("Glont", [(pe_ax(lung / 2 + 0.002 + k * 0.006, -0.013, x), 0.0046, 0.0046),
			(pe_ax(lung / 2 + 0.002 + k * 0.006, 0.006, x), 0.0046, 0.0046), (pe_ax(lung / 2 + 0.002 + k * 0.006, 0.016, x), 0.002, 0.002)],
			AUR, laturi=6))
	uneste(piese, "Incarcator", centru)


def pistol_roz(cale):
	"""Glock-ul roz: închizătorul deschis la culoare cu strasuri în lateral, cadrul mai închis, plăsele adânci cu o
	inimă roșie, cătarea neagră cu puncte albe, țeava de oțel."""
	curata()
	# --- cadrul: profilul dintr-o bucată, șina din față, apărătoarea rotunjită, mânerul cu locuri de degete
	piese = [
		placa("Cadru", [(-0.05, 0.0222), (0.119, 0.0222), (0.125, 0.017), (0.125, 0.007), (0.119, 0.003), (0.06, 0.001),
			(0.0, -0.001), (-0.02, -0.001), (-0.04, 0.004), (-0.058, 0.0135), (-0.058, 0.0185)], 0.0245, MEDIU, 0.0022, DESCHIS),
		placa("Maner", [(0.014, 0.002), (0.006, -0.014), (0.0005, -0.026), (0.001, -0.036), (-0.0055, -0.047), (-0.0045, -0.057),
			(-0.0115, -0.069), (-0.0105, -0.079), (-0.0165, -0.097), (-0.0665, -0.097), (-0.0675, -0.086), (-0.062, -0.06),
			(-0.0535, -0.034), (-0.0455, -0.014), (-0.047, 0.006)], 0.0285, MEDIU, 0.005, DESCHIS, segmente=1),
		trunchi("Aparatoare", [((0, 0.071, 0.004), 0.0062, 0.0036), ((0, 0.0745, -0.008), 0.0062, 0.0036), ((0, 0.072, -0.022), 0.0062, 0.0036),
			((0, 0.061, -0.0305), 0.0062, 0.0036), ((0, 0.036, -0.033), 0.0062, 0.0034), ((0, 0.012, -0.029), 0.0062, 0.0034),
			((0, 0.0, -0.019), 0.0062, 0.004)], MEDIU, laturi=8),
	]
	# plăselele: panouri adânci pe laterale, cu nervuri, și inima în mijloc
	for sx in (-1, 1):
		piese.append(placa("Plasea", [(-0.006, -0.02), (-0.0125, -0.05), (-0.0235, -0.088), (-0.059, -0.088), (-0.0555, -0.06), (-0.042, -0.02)],
			0.0022, ADANC, 0.0008, MEDIU, x=sx * 0.0142))
		for k in range(3):
			z = -0.0665 - k * 0.0075
			piese.append(cub("Nervura", (0.0012, 0.03, 0.0022), (sx * 0.0156, -0.0365 - k * 0.0022, z), MEDIU, rot=(INCLINARE, 0, 0)))
		piese.append(tesit(prisma("Inima", inima(-0.031, -0.0405, 0.0125), "yz", sx * 0.0145 if sx > 0 else -0.0178,
			0.0178 if sx > 0 else sx * 0.0145, ROSU), 0.0012, None, unghi=0.9))
	uneste(piese, "Pistol")

	# --- oțelul fix: țeava, tija, șina, pârghiile, știfturile
	otel = [
		pe_y("Teava", 0.0072, -0.004, 0.142, 0, 0.0405, OTEL, laturi=10),
		pe_y("Buza tevii", 0.0078, 0.139, 0.1435, 0, 0.0405, OTEL_DESCHIS, laturi=10),
		pe_y("Gaura tevii", 0.0045, 0.142, 0.1442, 0, 0.0405, NEGRU, laturi=8),
		pe_y("Tija arc", 0.0035, 0.1, 0.1345, 0, 0.0275, GRI, laturi=6),
		cub("Sina jos", (0.0212, 0.16, 0.0024), (0, 0.032, 0.0226), NEGRU),
		tesit(cub("Oprire inchizator", (0.003, 0.034, 0.0045), (-0.0135, 0.016, 0.0178), NEGRU), 0.001, GRI),
		ax("Buton magazie", 0.0042, -0.0158, -0.012, 0.0035, -0.0125, NEGRU, laturi=8),
	]
	for y, z in ((0.046, 0.0125), (-0.036, 0.0125), (0.0, 0.0085)):
		otel.append(ax("Stift", 0.0022, -0.0128, 0.0128, y, z, GRI, laturi=6))
	for y in (0.09, 0.102, 0.114):  # șina de sub țeavă, unde s-ar prinde lanterna
		otel.append(cub("Canal sina", (0.0252, 0.0045, 0.006), (0, y, 0.0062), NEGRU))
	uneste(otel, "Otel")

	# --- închizătorul
	inchizator = [
		placa("Inchizator", [(-0.0485, 0.024), (-0.0485, 0.049), (-0.0445, 0.0562), (0.127, 0.0562), (0.1355, 0.05), (0.1355, 0.031),
			(0.13, 0.024)], 0.0272, DESCHIS, 0.0036, DESCHIS),
		cub("Banda sus", (0.0125, 0.142, 0.0012), (0, 0.052, 0.0562), MEDIU),
	]
	for k in range(6):  # crestăturile din spate și din față, înclinate, pe ambele părți
		inchizator.append(cub("Crestatura", (0.0278, 0.0028, 0.02), (0, -0.041 + k * 0.0066, 0.0395), ADANC, rot=(-0.18, 0, 0)))
	for k in range(4):
		inchizator.append(cub("Crestatura", (0.0278, 0.0028, 0.015), (0, 0.1025 + k * 0.0066, 0.0375), ADANC, rot=(-0.18, 0, 0)))
	uneste(inchizator, "Inchizator")
	otel_i = [
		# fereastra de evacuare: rama neagră și camera cartușului, lucioasă
		cub("Rama fereastra", (0.0162, 0.044, 0.0165), (0.0064, 0.058, 0.0494), NEGRU),
		tesit(cub("Camera", (0.0125, 0.036, 0.0145), (0.0068, 0.0585, 0.0508), OTEL_DESCHIS), 0.002, ALB),
		# cătarea din spate (cu crestătură) și cea din față, cu punctele albe
		cub("Catare spate", (0.0205, 0.009, 0.0036), (0, -0.036, 0.0584), NEGRU),
		cub("Catare stanga", (0.0068, 0.009, 0.0058), (-0.0069, -0.036, 0.062), NEGRU),
		cub("Catare dreapta", (0.0068, 0.009, 0.0058), (0.0069, -0.036, 0.062), NEGRU),
		cub("Inaltator", (0.0052, 0.011, 0.0082), (0, 0.121, 0.0602), NEGRU),
		cub("Punct", (0.0028, 0.0012, 0.0028), (-0.0069, -0.0408, 0.0622), ALB),
		cub("Punct", (0.0028, 0.0012, 0.0028), (0.0069, -0.0408, 0.0622), ALB),
		cub("Punct", (0.003, 0.0012, 0.003), (0, 0.1152, 0.0618), ALB),
		# gura din față și capacul din spate
		pe_y("Loc teava", 0.0094, 0.1335, 0.1362, 0, 0.0405, NEGRU, laturi=10),
		tesit(cub("Capac spate", (0.0195, 0.0024, 0.021), (0, -0.0488, 0.0385), NEGRU), 0.0009, GRI),
	]
	uneste(otel_i, "OtelInchizator")
	stras = []
	for sx in (-1, 1):
		for k in range(6):
			stras.append(sfera("Stras", 0.0036, (sx * 0.0137, 0.0085 + k * 0.0168, 0.0375), ALB, scara=(0.62, 1, 1), segmente=6, inele=4))
	stras.append(sfera("Stras", 0.004, (0, -0.0502, 0.0385), ALB, scara=(1, 0.5, 1), segmente=6, inele=4))
	uneste(stras, "Strasuri")

	uneste([trunchi("Tragaci", [((0, 0.032, 0.004), 0.0036, 0.004), ((0, 0.0285, -0.008), 0.0036, 0.0036), ((0, 0.0285, -0.0165), 0.0036, 0.0032),
		((0, 0.0335, -0.0255), 0.0032, 0.0024)], ROSU, laturi=6)], "Tragaci", (0, 0.032, 0.0))
	incarcator((0, -0.025, -0.045), (0.034, 0.056))
	exporta(os.path.join(cale, "pistol_roz.glb"))


def _voluta(cx, cy, cz, raza, sens, culoare):
	"""O volută gravată (spirală) pe laterala țevii."""
	inele = []
	for k in range(11):
		u = k / 10.0
		r = raza * (1.0 - 0.82 * u)
		a = u * math.tau * 1.25
		inele.append(((cx, cy + sens * r * math.cos(a), cz + r * math.sin(a)), 0.0009, 0.0011 * (1.15 - 0.5 * u)))
	return trunchi("Voluta", inele, culoare, laturi=4)


def pistol_aur(cale):
	"""Pistolul placat cu aur (Desert Eagle): țeava teșită cu șină crestată și volute gravate, închizătorul scurt din
	spate (doar el fuge), cocoșul, plăsele de cauciuc negru în romburi cu medalion, gura de oțel. `Luciu` și
	`LuciuInchizator` strălucesc puțin în joc. Gura țevii la (0, 0,195, 0,046)."""
	curata()
	piese, luciu, otel = [], [], []
	# --- cadrul și mânerul
	piese += [
		placa("Cadru", [(-0.056, 0.0245), (0.15, 0.0245), (0.16, 0.018), (0.156, 0.007), (0.146, 0.003), (0.082, 0.0), (0.0, -0.002),
			(-0.03, -0.001), (-0.05, 0.006), (-0.07, 0.0155), (-0.07, 0.021)], 0.0265, AUR, 0.0024, AUR_INCHIS),
		placa("Maner", [(0.014, 0.002), (0.005, -0.014), (-0.001, -0.032), (-0.0095, -0.062), (-0.0185, -0.1), (-0.0735, -0.1),
			(-0.0745, -0.088), (-0.067, -0.058), (-0.0565, -0.03), (-0.0495, -0.012), (-0.054, 0.008)], 0.027, AUR, 0.0045, AUR_INCHIS),
		trunchi("Aparatoare", [((0, 0.074, 0.004), 0.0062, 0.0038), ((0, 0.0785, -0.008), 0.0062, 0.0038), ((0, 0.077, -0.024), 0.0062, 0.0038),
			((0, 0.065, -0.034), 0.0062, 0.0038), ((0, 0.038, -0.0365), 0.0062, 0.0036), ((0, 0.012, -0.032), 0.0062, 0.0036),
			((0, 0.0, -0.02), 0.0062, 0.0042)], AUR, laturi=8),
		# cârligul de sub apărătoare
		cub("Carlig", (0.0105, 0.007, 0.006), (0, 0.0735, -0.034), AUR_INCHIS, rot=(0.6, 0, 0)),
	]
	# --- țeava: secțiune teșită (lată jos, îngustă sus), fixă
	piese.append(tesit(prisma("Teava", [(-0.0098, 0.0635), (-0.0156, 0.0515), (-0.0156, 0.0255), (0.0156, 0.0255), (0.0156, 0.0515), (0.0098, 0.0635)],
		"xz", 0.0315, 0.186, AUR), 0.0018, AUR_INCHIS))
	piese.append(cub("Camera cartus", (0.02, 0.09, 0.024), (0, -0.004, 0.0425), AUR_INCHIS))  # sub închizător
	for sx in (-1, 1):
		# câmpul gravat: două linii și trei volute care se leagă
		for z in (0.0295, 0.0495):
			piese.append(cub("Gravura", (0.0012, 0.128, 0.0012), (sx * 0.0158, 0.108, z), AUR_INCHIS))
		for k in range(4):
			piese.append(_voluta(sx * 0.0159, 0.062 + k * 0.031, 0.0395 + (0.0012 if k % 2 else -0.0012), 0.0082, 1 if k % 2 else -1, AUR_INCHIS))
		for k in range(3):
			luciu.append(sfera("Nit gravura", 0.0017, (sx * 0.0158, 0.0775 + k * 0.031, 0.0395), AUR, scara=(0.5, 1, 1), segmente=6, inele=4))
	# șina de sus, crestată, cu cătarea
	luciu.append(tesit(cub("Sina", (0.0112, 0.146, 0.0052), (0, 0.109, 0.0655), AUR), 0.0012))
	for k in range(9):
		otel.append(cub("Crestatura sina", (0.0118, 0.0045, 0.0026), (0, 0.048 + k * 0.0138, 0.0674), NEGRU))
	otel.append(cub("Catare", (0.0045, 0.012, 0.0072), (0, 0.176, 0.0708), NEGRU))
	otel.append(cub("Punct", (0.0028, 0.0012, 0.0028), (0, 0.1696, 0.0724), ALB))
	uneste(piese, "Pistol")

	# --- oțelul și cauciucul fix: gura țevii, plăselele, pârghiile
	otel += [
		pe_y("Inel gura", 0.0108, 0.183, 0.1885, 0, 0.0455, OTEL_DESCHIS, laturi=12),
		pe_y("Teava otel", 0.0084, 0.186, 0.193, 0, 0.0455, OTEL, laturi=12),
		pe_y("Gaura tevii", 0.006, 0.1915, 0.1937, 0, 0.0455, NEGRU, laturi=10),
		ax("Buton magazie", 0.0044, -0.0165, -0.012, 0.004, -0.0135, OTEL, laturi=8),
		tesit(cub("Oprire inchizator", (0.0032, 0.036, 0.005), (-0.0145, 0.018, 0.0178), OTEL), 0.001, OTEL_DESCHIS),
	]
	for y, z in ((0.052, 0.0125), (-0.04, 0.0125)):
		otel.append(ax("Surub", 0.0028, -0.0142, 0.0142, y, z, OTEL_DESCHIS, laturi=6))
	for sx in (-1, 1):
		otel.append(placa("Plasea", [(-0.007, -0.0165), (-0.0135, -0.045), (-0.0255, -0.0925), (-0.066, -0.0925), (-0.0605, -0.058), (-0.0475, -0.0165)],
			0.0045, NEGRU, 0.0014, CAUCIUC, x=sx * 0.0152))
		# rombul dublu, ca la mânerele scumpe
		for a, b in (((-0.018, -0.024), (-0.056, -0.052)), ((-0.0445, -0.0215), (-0.0225, -0.058)), ((-0.024, -0.062), (-0.0605, -0.0875)),
				((-0.0575, -0.06), (-0.031, -0.089))):
			d = math.hypot(b[0] - a[0], b[1] - a[1])
			otel.append(cub("Romb", (0.0012, d, 0.0014), (sx * 0.0176, (a[0] + b[0]) / 2, (a[1] + b[1]) / 2), GRI,
				rot=(math.atan2(b[1] - a[1], b[0] - a[0]), 0, 0)))
		luciu.append(ax("Medalion", 0.0098, sx * 0.0165, sx * 0.0192, -0.0365, -0.0475, AUR, laturi=14))
		luciu.append(ax("Medalion sus", 0.0066, sx * 0.0185, sx * 0.0202, -0.0365, -0.0475, AUR, laturi=5))
	uneste(otel, "Otel")
	uneste(luciu, "Luciu")

	# --- închizătorul din spate
	inchizator = [tesit(prisma("Inchizator", [(-0.0118, 0.0668), (-0.0174, 0.0548), (-0.0174, 0.0255), (0.0174, 0.0255), (0.0174, 0.0548),
		(0.0118, 0.0668)], "xz", -0.0595, 0.0305, AUR), 0.0022, AUR_INCHIS)]
	for k in range(6):
		inchizator.append(cub("Crestatura", (0.0354, 0.003, 0.021), (0, -0.0535 + k * 0.0068, 0.0415), AUR_INCHIS, rot=(-0.18, 0, 0)))
	uneste(inchizator, "Inchizator")
	uneste([
		cub("Fereastra", (0.006, 0.04, 0.0165), (0.0153, 0.006, 0.0525), NEGRU),
		tesit(cub("Cartus", (0.0068, 0.028, 0.0095), (0.0153, 0.007, 0.0525), OTEL_DESCHIS), 0.0015, ALB),
		cub("Catare spate", (0.0215, 0.009, 0.0036), (0, -0.05, 0.0684), NEGRU),
		cub("Catare stanga", (0.0072, 0.009, 0.0055), (-0.0071, -0.05, 0.0722), NEGRU),
		cub("Catare dreapta", (0.0072, 0.009, 0.0055), (0.0071, -0.05, 0.0722), NEGRU),
		cub("Punct", (0.0028, 0.0012, 0.0028), (-0.0071, -0.0548, 0.0724), ALB),
		cub("Punct", (0.0028, 0.0012, 0.0028), (0.0071, -0.0548, 0.0724), ALB),
		tesit(cub("Siguranta", (0.0385, 0.016, 0.0055), (0, -0.0405, 0.0585), OTEL), 0.0013, OTEL_DESCHIS),
		cub("Placa spate", (0.02, 0.002, 0.018), (0, -0.0598, 0.0405), NEGRU),
	], "OtelInchizator")
	uneste([cub("Muchie", (0.0125, 0.078, 0.0014), (0, -0.0085, 0.0669), AUR)], "LuciuInchizator")

	# --- cocoșul (coada lui iese în spate, ridată) și trăgaciul
	uneste([
		trunchi("Cocos", [((0, -0.062, 0.036), 0.0045, 0.0045), ((0, -0.0655, 0.047), 0.0045, 0.0046), ((0, -0.0685, 0.056), 0.0045, 0.004),
			((0, -0.077, 0.062), 0.0052, 0.0028)], AUR, laturi=6),
		cub("Rid cocos", (0.0108, 0.0018, 0.0018), (0, -0.0735, 0.0628), AUR_INCHIS, rot=(-0.6, 0, 0)),
		cub("Rid cocos", (0.0108, 0.0018, 0.0018), (0, -0.0765, 0.0645), AUR_INCHIS, rot=(-0.6, 0, 0)),
	], "Cocos", (0, -0.062, 0.04))
	uneste([trunchi("Tragaci", [((0, 0.032, 0.004), 0.004, 0.0042), ((0, 0.0285, -0.009), 0.004, 0.0038), ((0, 0.0285, -0.018), 0.004, 0.0034),
		((0, 0.034, -0.028), 0.0034, 0.0024)], AUR, laturi=6)], "Tragaci", (0, 0.032, 0.0))
	incarcator((0, -0.03, -0.045), (0.034, 0.061), 0.104)
	exporta(os.path.join(cale, "pistol_aur.glb"))


if __name__ == "__main__":
	cale_modele = os.path.join(os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))), "models")
	for nume in (sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else ["pistol_roz", "pistol_aur"]):
		globals()[nume](cale_modele)
