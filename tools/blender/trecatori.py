# Oamenii care trec pe trotuar (scripts/trecatori.gd, owner 23.12): haine de stradă, în picioare, cu picioarele separate și
# brațele lăsate pe lângă corp. Aceiași oameni ca în casino (casino_oameni.om), alte stiluri.
#   blender --background --factory-startup --python tools/blender/trecatori.py
import os
import sys

sys.path.append(os.path.dirname(os.path.abspath(__file__)))
import casino_oameni  # noqa: E402
from unelte import p  # noqa: E402

ALB = p("83b3b0")
AUR = p("a18463")
BRATE = {"poza_D": ((-0.25, 0.03, 1.145), (-0.235, -0.06, 0.9)), "poza_S": ((0.25, 0.03, 1.145), (0.235, -0.06, 0.9))}


def _stil(**k):
	s = {"piele": p("a56850"), "piele_umbra": p("904a40"), "pantofi": p("262d2f"), "in_picioare": True, "sezut": 0.86,
		"picioare_separate": True, "pumni": True}
	s.update(BRATE)
	s.update(k)
	return s


TRECATORI = {
	# muncitorul: geacă maro, șapcă, barbă nerasă
	"trecator_1": _stil(stil_haina="geaca", haina=p("48313b"), haina_umbra=p("262d2f"), camasa=p("7e8d87"), pantaloni=p("2a3c3d"),
		par=p("48313b"), stil_par="scurt", palarie="baseball", culoare_palarie=p("7b383a"), culoare_palarie_umbra=p("5e363e"),
		tepi=p("48313b"), pantofi=p("48313b")),
	# femeia cu cardigan mov și cercei
	"trecator_2": _stil(stil_haina="pulover", femeie=True, haina=p("655269"), haina_umbra=p("553e4d"), camasa=ALB, nasturi=AUR,
		pantaloni=p("262d2f"), par=p("48313b"), par_suvita=p("553e4d"), stil_par="voluminos", cercei=AUR, buze=p("7b383a"),
		gura=p("5e363e"), gros_brat=0.8, spranceana=0.012),
	# funcționarul: sacou gri, cravată, ochelari, chelie
	"trecator_3": _stil(stil_haina="sacou", haina=p("5e5356"), haina_umbra=p("48313b"), camasa=ALB, cravata=p("295555"),
		pantaloni=p("5e5356"), par=p("48313b"), stil_par="chel", ochelari="vedere", rama=p("262d2f"), burta=0.5),
	# băiatul în trening verde, tuns scurt
	"trecator_4": _stil(stil_haina="trening", haina=p("445d46"), haina_umbra=p("32453b"), camasa=ALB, dungi_maneca=ALB,
		pantaloni=p("445d46"), pantofi=ALB, par=p("262d2f"), stil_par="ras", lant=AUR, tepi=p("48313b"), slab=0.4),
	# bunicul: pulover, șapcă de stofă, mustață
	"trecator_5": _stil(stil_haina="pulover", haina=p("7a7b59"), haina_umbra=p("5b6d4e"), camasa=p("7e8d87"), nasturi=p("48313b"),
		pantaloni=p("48313b"), par=p("83b3b0"), stil_par="chel", palarie="sapca", culoare_palarie=p("5e5356"),
		culoare_palarie_umbra=p("48313b"), mustata=p("83b3b0"), riduri=True, slab=0.4),
	# femeia în geacă albastră, părul scurt
	"trecator_6": _stil(stil_haina="geaca", femeie=True, haina=p("295555"), haina_umbra=p("2a3c3d"), camasa=p("904a40"),
		pantaloni=p("48313b"), par=p("904a40"), stil_par="scurt", cercei=ALB, buze=p("7b383a"), gura=p("5e363e"), gros_brat=0.82,
		spranceana=0.012),
}


def toate(cale):
	for k, (nume, s) in enumerate(TRECATORI.items()):
		casino_oameni.om(cale, nume, s, 700 + k)


if __name__ == "__main__":
	toate(os.path.join(os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))), "models"))
