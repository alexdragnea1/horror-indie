class_name Katana
extends ArmaAlba
## Katana găsită în parcarea barului „URBAN”, în colțul din spatele tomberonului (KatanaJos, owner 10.10). O ții în
## dreapta-jos, cu lama în sus, aplecată spre mijlocul ecranului. Click = combo de trei tăieturi mari (ArmaAlba): în
## diagonală, în lateral, apoi de jos în sus. Ajunge mai departe decât cuțitul (`bataie`) și prinde și ce e puțin în
## lateral (trei raze pe lățimea tăieturii). O scoți ca din teacă; R = o scuturi de sânge și o învârți.

const ID := "katana"
const NUME := "Katana"
const SUNET_SCOASA_LAMA := preload("res://sunete/lama_scoasa.ogg")
const SUNET_CLINCHET := preload("res://sunete/lama_clinchet.ogg")

const DIAGONALA := {
	"gata": 0.6, "combo": 0.55,
	"chei": [
		[0.13, Vector3(0.13, 0.2, 0.1), Vector3(0.4, -0.65, -0.6), "out"],
		[0.165, Vector3(-0.08, 0.04, -0.12), Vector3(-0.5, 0.2, 0.2), "in"],
		[0.205, Vector3(-0.4, -0.18, -0.14), Vector3(-1.4, 1.05, 0.95), "lin"],
		[0.31, Vector3(-0.48, -0.25, -0.1), Vector3(-1.6, 1.2, 1.05), "out"],
		[0.62, Vector3.ZERO, Vector3.ZERO, "inout"],
	],
	"sunet": [0.1, 0], "urma": [0.13, 0.3], "loveste": 0.18, "camera": [0.14, -0.06, 6.0],
}
const LATERALA := {
	"gata": 0.6, "combo": 0.55,
	"chei": [
		[0.13, Vector3(-0.36, 0.06, 0.05), Vector3(-0.85, 1.05, 1.2), "out"],
		[0.165, Vector3(-0.06, 0.04, -0.22), Vector3(-0.9, 0.12, 1.25), "in"],
		[0.205, Vector3(0.24, 0.0, -0.14), Vector3(-0.95, -0.85, 1.3), "lin"],
		[0.31, Vector3(0.33, -0.04, -0.06), Vector3(-0.98, -1.08, 1.33), "out"],
		[0.62, Vector3.ZERO, Vector3.ZERO, "inout"],
	],
	"sunet": [0.1, 0], "urma": [0.13, 0.3], "loveste": 0.18, "camera": [0.14, 0.055, 6.0],
}
const DE_JOS := {
	"gata": 0.6, "combo": 0.55,
	"chei": [
		[0.14, Vector3(0.12, -0.14, 0.06), Vector3(-1.75, -0.75, 0.75), "out"],
		[0.175, Vector3(-0.04, 0.0, -0.2), Vector3(-0.9, 0.05, 0.5), "in"],
		[0.215, Vector3(-0.22, 0.2, -0.14), Vector3(0.1, 0.65, 0.3), "lin"],
		[0.33, Vector3(-0.28, 0.27, -0.08), Vector3(0.4, 0.8, 0.2), "out"],
		[0.64, Vector3.ZERO, Vector3.ZERO, "inout"],
	],
	"sunet": [0.11, 0], "urma": [0.14, 0.31], "loveste": 0.19, "camera": [0.15, 0.04, 8.0],
}


func _init() -> void:
	id = ID
	scena = preload("res://models/katana.glb")
	pozitie = Vector3(0.26, -0.3, -0.42)
	rotatie = Vector3(1.0, 0.42, 0.25)
	pozitie_jos = Vector3(0.3, -0.75, -0.3)
	bataie = 2.5
	latime = 0.16
	hit_stop = 0.055
	omega = 22.0
	inaltime_gest = 0.85
	lovituri = [DIAGONALA, LATERALA, DE_JOS]
	sunete_atac = [preload("res://sunete/cutit_fasait.ogg")]
	volum_atac = -2.0
	inaltime_atac = 0.8  # (mai grav: lamă lungă)
	lama_de_la = Vector3(0, 0, -0.16)
	lama_la = Vector3(0, 0.03, -0.89)
	urma_tarie = 0.85
	urma_viata = 0.12


## Ca din teacă: pornește culcată la șoldul stâng, iese cântând, se ridică și se așază.
func _scoate() -> void:
	var t := _gest_nou()
	g_poz = Vector3(-0.5, -0.1, 0.12)
	g_rot = Vector3(-0.95, 1.35, 1.3)
	t.tween_interval(0.06)
	t.tween_callback(_suna.bind(SUNET_SCOASA_LAMA, -2.0))
	t.tween_property(self, "g_poz", Vector3(0.05, 0.1, -0.06), 0.2).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	t.parallel().tween_property(self, "g_rot", Vector3(0.15, -0.4, -0.25), 0.2).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	t.tween_callback(_izbeste.bind(Vector3(0.5, 0.3, 0), Vector3(1.5, -2.5, -2.0)))
	t.tween_interval(0.08)
	_poza(t, Vector3.ZERO, Vector3.ZERO, 0.28)


## R: „chiburi” (o scuturi scurt spre jos, ca de sânge), o învârți pe lângă tine, apoi îi admiri tăișul.
func _tasta_r() -> void:
	var t := _gest_nou()
	_poza(t, Vector3(-0.12, 0.12, 0.02), Vector3(0.3, 0.5, 0.3), 0.18)
	t.tween_callback(_suna.bind(sunete_atac[0], -5.0, 0.95))
	t.tween_property(self, "g_poz", Vector3(-0.02, 0.1, -0.12), 0.08).set_ease(Tween.EASE_IN)
	t.parallel().tween_property(self, "g_rot", Vector3(-1.05, -0.2, 0.0), 0.08).set_ease(Tween.EASE_IN)
	t.tween_callback(_izbeste.bind(Vector3(0, -0.6, 0), Vector3(-3.0, 0, 0)))
	t.tween_interval(0.22)
	_poza(t, Vector3(0.02, 0.05, 0.0), Vector3(-0.2, -0.2, 0.0), 0.16)
	_invarte(t, -1.0, 0.42)
	_poza(t, Vector3(-0.2, 0.1, -0.02), Vector3(-0.35, 0.75, 0.55), 0.24)
	t.tween_callback(_suna.bind(SUNET_CLINCHET, -5.0))
	t.tween_interval(0.4)
	_poza(t, Vector3.ZERO, Vector3.ZERO, 0.3)
