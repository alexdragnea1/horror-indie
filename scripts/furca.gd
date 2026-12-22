class_name Furca
extends ArmaAlba
## Furca rezemată de spatele casei din dreapta primăriei (FurcaJos, furca_jos.gd; owner 24.11). O ții cu ambele mâini,
## în dreapta-jos, cu dinții spre mijlocul ecranului. Click = un împuns cu avânt: o tragi puțin înapoi, apoi te
## arunci înainte (`Jucator.avant`, `viteza_avant` m/s timp de `durata_avant` s) și împungi. Cât ține avântul, ce
## ajunge în dinți (`bataie` metri din ochi, trei raze pe lățimea furcii) e lovit o dată: bossii iau
## `LuptaBoss.damage_furca` (100, `lovit_de("furca")`), restul primesc `impuscat`, ca de la un glonț; avântul se
## oprește în ce ai lovit (și în pereți, unde sar scântei). Animația e pe curbele din ArmaAlba, pe rând: împuns drept și
## împuns răsucit. O scoți învârtind-o; R = o învârți în față ca pe o elice.

const ID := "furca"
const NUME := "Pitchfork"
const DREPT := {
	"gata": 0.8, "combo": 0.75,
	"chei": [
		[0.12, Vector3(0.05, 0.04, 0.24), Vector3(0.1, 0.07, -0.12), "out"],
		[0.2, Vector3(-0.13, 0.06, -0.44), Vector3(-0.05, -0.11, 0.05), "in"],
		[0.35, Vector3(-0.135, 0.065, -0.48), Vector3(-0.055, -0.115, 0.08), "out"],
		[0.72, Vector3.ZERO, Vector3.ZERO, "inout"],
	],
	"sunet": [0.1, 0], "urma": [0.12, 0.26], "cheama": [0.12, "_porneste_avantul"], "camera": [0.12, 0.0, -9.0],
}
const RASUCIT := {
	"gata": 0.8, "combo": 0.75,
	"chei": [
		[0.12, Vector3(0.07, 0.07, 0.24), Vector3(0.05, 0.08, -1.1), "out"],
		[0.2, Vector3(-0.13, 0.07, -0.44), Vector3(-0.05, -0.11, 0.9), "in"],
		[0.35, Vector3(-0.135, 0.075, -0.48), Vector3(-0.055, -0.115, 1.2), "out"],
		[0.74, Vector3.ZERO, Vector3.ZERO, "inout"],
	],
	"sunet": [0.1, 0], "urma": [0.12, 0.26], "cheama": [0.12, "_porneste_avantul"], "camera": [0.12, 0.05, -9.0],
}

## Avântul: viteza (m/s) și cât ține (s); 11 × 0,22 ≈ 2,4 m.
@export var viteza_avant := 11.0
@export var durata_avant := 0.22

var _impunge := 0.0
var _lovit_deja := false


func _init() -> void:
	id = ID
	scena = preload("res://models/furca.glb")
	# coada trece pe lângă cameră din dreapta-jos (capătul ei rămâne în spatele ochilor), capul furcii e la ~1,1 m în față
	pozitie = Vector3(0.22, -0.3, 0.05)
	rotatie = Vector3(0.24, 0.17, 0.12)
	pozitie_jos = Vector3(0.26, -0.85, 0.05)
	# până unde ajung dinții (metri, din ochi) și cât de lată e furca (radiani)
	bataie = 2.3
	latime = 0.1
	bataie_perete = 0.75
	impuls = 20.0
	hit_stop = 0.055
	omega = 18.0
	inaltime_gest = 0.65
	lovituri = [DREPT, RASUCIT]
	sunete_atac = [preload("res://sunete/gauntlet_aer.ogg")]
	inaltime_atac = 0.85
	sunet_perete = preload("res://sunete/gauntlet_perete.ogg")
	culoare_scantei = Color(1.0, 0.75, 0.4)
	pivot = Vector3(0, 0, -0.25)
	lama_de_la = Vector3(-0.1, 0.02, -1.15)
	lama_la = Vector3(0.1, 0.02, -1.15)
	urma_tarie = 0.35


func _porneste_avantul() -> void:
	var inainte := -_jucator.global_basis.z
	inainte.y = 0.0
	if _jucator.has_method("avant"):
		_jucator.avant(inainte.normalized() * viteza_avant, durata_avant)
	_impunge = durata_avant + 0.05
	_lovit_deja = false


func _actualizeaza(delta: float) -> void:
	super(delta)
	if _impunge <= 0.0:
		return
	_impunge -= delta
	if not _lovit_deja:
		_loveste()


## Cât ține avântul: primul lucru ajuns în dinți e lovit și avântul se oprește. Un perete îl oprește doar de aproape
## (unul la capătul bătăii încă nu e în dinți).
func _loveste() -> bool:
	var atins := super()
	if atins:
		_lovit_deja = true
		_impunge = 0.0
		if _jucator.has_method("avant"):
			_jucator.avant(Vector3.ZERO, 0.0)
		_lovitura_capului(0.03, 0.01)
	return atins


## O scoți: vine de jos, o tură lungă pe lângă tine, și cade în mâini cu dinții înainte.
func _scoate() -> void:
	var t := _gest_nou()
	g_poz = Vector3(0.05, 0.05, -0.1)
	_invarte(t, -1.0, 0.45)
	t.tween_callback(_izbeste.bind(Vector3(0, -0.6, 0.5), Vector3(-1.5, 0, 0)))
	_poza(t, Vector3.ZERO, Vector3.ZERO, 0.22)


## R: elicea. O întorci de-a latul în fața ta și o învârți ca pe un băț de kung-fu, apoi o bați la loc în palme.
func _tasta_r() -> void:
	var t := _gest_nou()
	_poza(t, Vector3(-0.22, 0.12, -0.75), Vector3(-0.24, 1.4, -0.12), 0.24)
	_invarte(t, -2.0, 0.62)
	_invarte(t, 1.0, 0.4)
	_poza(t, Vector3(-0.05, 0.05, -0.12), Vector3(0.1, 0.1, 0.0), 0.22)
	t.tween_callback(func() -> void:
		_suna(SUNET_PRINS, 0.0, 0.55)
		_izbeste(Vector3(0, -0.8, 0.8), Vector3(-2.0, 0, 0)))
	_poza(t, Vector3.ZERO, Vector3.ZERO, 0.2)
