class_name Cutit
extends ArmaAlba
## Cuțitul de la Gun Store ($5). Click = combo de trei (ArmaAlba): înjunghiere, tăietură în diagonală, tăietură pe dos.
## Atinge doar ce e la `bataie` metri: cine are `impuscat` îl primește (aceleași reguli ca la pistol), în perete sar
## scântei. Îl scoți învârtindu-l pe deget; R = îl arunci în aer și îl prinzi, sau îl plimbi printre degete.

const ID := "cutit"
const NUME := "Knife"

const INJUNGHIERE := {
	"gata": 0.5, "combo": 0.45,
	"chei": [
		[0.09, Vector3(0.05, -0.03, 0.12), Vector3(-0.1, 0.12, 0.25), "out"],
		[0.155, Vector3(-0.13, 0.09, -0.27), Vector3(-0.32, -0.28, 0.5), "in"],
		[0.24, Vector3(-0.145, 0.1, -0.3), Vector3(-0.34, -0.3, 0.75), "out"],
		[0.5, Vector3.ZERO, Vector3.ZERO, "inout"],
	],
	"sunet": [0.07, 0], "urma": [0.1, 0.17], "loveste": 0.155, "camera": [0.11, 0.0, 4.0],
}
const DIAGONALA := {
	"gata": 0.5, "combo": 0.45,
	"chei": [
		[0.1, Vector3(0.07, 0.17, 0.04), Vector3(0.6, 0.0, -0.9), "out"],
		[0.14, Vector3(-0.1, 0.08, -0.16), Vector3(0.1, 0.5, 0.0), "in"],
		[0.18, Vector3(-0.32, -0.06, -0.12), Vector3(-0.4, 1.05, 0.9), "lin"],
		[0.27, Vector3(-0.4, -0.13, -0.06), Vector3(-0.55, 1.2, 1.1), "out"],
		[0.52, Vector3.ZERO, Vector3.ZERO, "inout"],
	],
	"sunet": [0.07, 0], "urma": [0.1, 0.25], "loveste": 0.15, "camera": [0.11, -0.04, 4.0],
}
const PE_DOS := {
	"gata": 0.5, "combo": 0.45,
	"chei": [
		[0.1, Vector3(-0.36, 0.06, 0.02), Vector3(-0.3, 1.2, 1.5), "out"],
		[0.14, Vector3(-0.14, 0.08, -0.2), Vector3(-0.32, 0.3, 1.6), "in"],
		[0.18, Vector3(0.06, 0.07, -0.15), Vector3(-0.34, -0.65, 1.65), "lin"],
		[0.27, Vector3(0.13, 0.05, -0.08), Vector3(-0.35, -0.9, 1.7), "out"],
		[0.52, Vector3.ZERO, Vector3.ZERO, "inout"],
	],
	"sunet": [0.07, 0], "urma": [0.1, 0.25], "loveste": 0.15, "camera": [0.11, 0.04, 4.0],
}

var _nr_smecherie := 0


func _init() -> void:
	id = ID
	scena = preload("res://models/cutit.glb")
	pozitie = Vector3(0.2, -0.2, -0.33)
	rotatie = Vector3(0.35, 0.3, -0.5)
	pozitie_jos = Vector3(0.24, -0.6, -0.22)
	bataie = 1.9
	impuls = 8.0
	hit_stop = 0.035
	omega = 28.0
	inaltime_gest = 1.25
	lovituri = [INJUNGHIERE, DIAGONALA, PE_DOS]
	sunete_atac = [preload("res://sunete/cutit_fasait.ogg")]
	volum_atac = -3.0
	lama_de_la = Vector3(0, 0, -0.06)
	lama_la = Vector3(0, 0, -0.27)
	urma_tarie = 0.75


func _scoate() -> void:
	var t := _gest_nou()
	g_poz = Vector3(-0.05, 0.06, 0.0)
	_invarte(t, 2.0, 0.32)
	t.tween_callback(_suna.bind(preload("res://sunete/lama_clinchet.ogg"), -8.0, 1.2))
	_poza(t, Vector3.ZERO, Vector3.ZERO, 0.2)


func _tasta_r() -> void:
	var t := _gest_nou()
	_nr_smecherie += 1
	if _nr_smecherie % 2 == 1:
		# aruncat în aer: coboară puțin (elanul), urcă învârtindu-se, cade înapoi în palmă
		_poza(t, Vector3(-0.08, -0.03, 0.0), Vector3(0.1, -0.2, 0.4), 0.13)
		t.tween_callback(_suna.bind(SUNET_INVARTIT, -3.0, 1.3))
		t.tween_property(self, "g_poz:y", 0.27, 0.27).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		t.parallel().tween_property(self, "rotire", TAU * 3.0, 0.56).set_trans(Tween.TRANS_LINEAR)
		t.parallel().tween_property(self, "g_poz:y", -0.02, 0.27).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN).set_delay(0.29)
		t.tween_callback(func() -> void:
			rotire = 0.0
			_suna(SUNET_PRINS, 0.0, 1.2)
			_izbeste(Vector3(0, -1.6, 0.4), Vector3(-6.0, 0, 3.0)))
		t.tween_interval(0.12)
	else:
		# printre degete: în față, apoi pe dos, apoi lama spre lumină
		_poza(t, Vector3(-0.1, 0.07, -0.02), Vector3(0.0, -0.1, 0.4), 0.13)
		_invarte(t, -2.0, 0.34)
		_invarte(t, 2.0, 0.34)
		_poza(t, Vector3(-0.13, 0.09, -0.03), Vector3(0.75, 0.75, 0.5), 0.18)
		t.tween_callback(_suna.bind(preload("res://sunete/lama_clinchet.ogg"), -6.0, 1.2))
		t.tween_interval(0.35)
	_poza(t, Vector3.ZERO, Vector3.ZERO, 0.22)
