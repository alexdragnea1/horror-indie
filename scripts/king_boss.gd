class_name KingBoss
extends Warlock
## „King”, boxerul cu coroană din ringul clubului (models/king.glb, din tools/blender/club.py; lupta: lupta_king.gd).
## Extinde Warlock doar ca să meargă cu LuptaBoss (aceleași comenzi: `priveste`, `tresare`, `prabusire`, `palma`); tot
## ce mișcă e al lui, făcut din cod:
##  - picioarele: pasul se leagă de cât chiar se mișcă (`viteza`, m/s), deci tălpile nu alunecă; la oprit, garda de box;
##  - brațele: mănușile sunt duse la un punct (`_mana`, în coordonatele trunchiului), cotul vine singur (IK cu două oase);
##  - `pumn`, `incarca`, `loveste_greu`, `salt`, `ametit`, `bate_manusile`, `arunca_mantia`, `prabusire` (KO pe spate,
##    coroana îi cade și se rostogolește).
## Fața modelului e spre +Z. `aprins` 0..1 = coroana și mănușile ard roșu (te anunță că vine ceva rapid sau greu).

signal pas

const MODEL_KING := preload("res://models/king.glb")
const MATERIAL_AUR := preload("res://shaders/material_aur.tres")
const MARIME := 1.14
## Înălțimea șoldului în model (tools/blender/club.py: KING["sezut"] + 0.03).
const SOLD := 0.93

## Cât de repede se mișcă acum pe podea (o pune lupta_king.gd).
var viteza := 0.0
var aprins := 0.0
## Cât e amețit (0..1): se clatină, garda cade.
var ameteala := 0.0
## Gâfâie (0..1): umerii urcă și coboară, garda jos.
var obosit := 0.0
var mort := false

var _corp: Node3D
var _coapsa := {}
var _gamba := {}
var _brat := {}
var _antebrat := {}
var _manusa := {}
var _v1 := {}
var _v2 := {}
var _garda := {}
## Unde e mănușa acum și cine o mișcă (un pumn are prioritate față de gardă).
var _mana := {}
var _ocupat := {"D": false, "S": false}
var _tw := {}
var _coroana: Node3D
var _mantia: Node3D
var _faza := 0.0
var _mers := 0.0
var _rasucire := 0.0
var _ghemuit := 0.0
var _inaltime := 0.0
var _culcat := 0.0
var _corp_loc := Vector3.ZERO
var _smucit := Vector3.ZERO


func _ready() -> void:
	plutire = 0.0
	_model = MODEL_KING.instantiate() as Node3D
	_model.set_script(SCRIPT_MODEL)
	_model.set("material", MATERIAL)
	_model.set("materiale", {"Coroana": MATERIAL_AUR, "Centura": MATERIAL_AUR})
	add_child(_model)
	_model.scale = Vector3.ONE * MARIME
	_corp = _model.get_node("Corp")
	_corp_loc = _corp.position
	_cap = _corp.get_node("Cap")
	_coroana = _cap.get_node("Coroana")
	_mantia = _corp.get_node("Mantia")
	for l in ["D", "S"]:
		_coapsa[l] = _model.get_node("Coapsa" + l)
		_gamba[l] = (_coapsa[l] as Node3D).get_node("Gamba" + l)
		_brat[l] = _corp.get_node("Brat" + l)
		_antebrat[l] = (_brat[l] as Node3D).get_node("Antebrat" + l)
		_manusa[l] = (_antebrat[l] as Node3D).get_node("Manusa" + l)
		_v1[l] = (_antebrat[l] as Node3D).position
		_v2[l] = (_manusa[l] as Node3D).position
		_garda[l] = (_brat[l] as Node3D).position + (_v1[l] as Vector3) + (_v2[l] as Vector3)
		_mana[l] = _garda[l]
		_tw[l] = null
	_brat_d = _brat["D"]
	_brat_s = _brat["S"]
	_lumina = OmniLight3D.new()
	_lumina.light_color = Color(1.0, 0.16, 0.1)
	_lumina.light_energy = 0.0
	_lumina.omni_range = 4.5
	_lumina.light_volumetric_fog_energy = 0.6
	_lumina.position = Vector3(0, 1.5, 0.7)
	add_child(_lumina)


func palma() -> Vector3:
	return (_manusa["D"] as Node3D).global_position


func varf_toiag() -> Vector3:
	return palma()


func ascunde_mantia() -> void:
	if is_instance_valid(_mantia):
		_mantia.visible = false


# ---------------------------------------------------------------------------------------------------------------
# Mișcarea, în fiecare cadru
# ---------------------------------------------------------------------------------------------------------------

func _process(delta: float) -> void:
	_timp += delta
	_sclipiri()
	_mers = lerpf(_mers, clampf(viteza / 4.5, 0.0, 1.35) if not mort else 0.0, 1.0 - exp(-delta * 9.0))
	var lung := lerpf(1.15, 2.7, clampf(_mers, 0.0, 1.0))  # metri la doi pași
	var inainte := sin(_faza)
	_faza = fposmod(_faza + viteza / lung * TAU * delta, TAU * 64.0)
	if viteza > 0.3 and signf(sin(_faza)) != signf(inainte) and not mort:
		pas.emit()
	_picioarele()
	# trunchiul: aplecat la fugă, clătinat când e amețit, umflat când gâfâie
	var respira := sin(_timp * (2.2 + obosit * 5.0)) * (0.012 + obosit * 0.05)
	var leagan := sin(_timp * 3.1) * 0.22 * ameteala
	var fuga := clampf(_mers, 0.0, 1.2)
	_corp.rotation = Vector3(_aplecare + 0.06 + fuga * 0.24 + obosit * 0.3 + respira + _smucit.x + absf(leagan) * 0.5,
		_rasucire + sin(_faza) * 0.16 * fuga, leagan + _smucit.z)
	_corp.position = _corp_loc + Vector3(sin(_timp * 3.1) * 0.05 * ameteala, -_ghemuit + absf(cos(_faza)) * 0.05 * fuga, 0.0)
	_bratele(delta)
	_model.position.y = plutire + _inaltime + _culcat * 0.24
	_model.rotation.x = -_culcat * PI * 0.49
	_capul(delta)


func _picioarele() -> void:
	# genunchii îndoiți după cât e ghemuit (coapsa înainte, gamba înapoi): talpa rămâne pe pânză
	var a := acos(clampf(1.0 - (_ghemuit + 0.03 * (1.0 - _culcat)) / (SOLD - 0.06), 0.3, 1.0))
	var k := clampf(_mers * 1.15, 0.0, 1.25)
	for l in ["D", "S"]:
		var u := _faza + (0.0 if l == "D" else PI)
		var stat := (0.2 if l == "S" else -0.16) * (1.0 - clampf(k * 2.0, 0.0, 1.0)) * (1.0 - _culcat)
		var sold := a + stat + sin(u) * 0.72 * k
		var genunchi := 2.0 * a + maxf(cos(u), 0.0) * 1.35 * k + maxf(-stat, 0.0) * 0.5
		(_coapsa[l] as Node3D).rotation = Vector3(-sold, 0.0, (0.1 if l == "S" else -0.1) * (1.0 - k * 0.6) + (0.12 if l == "S" else -0.12) * _culcat)
		(_gamba[l] as Node3D).rotation.x = genunchi
		(_coapsa[l] as Node3D).position.y = SOLD - _ghemuit * 0.98 - 0.02


func _bratele(delta: float) -> void:
	for l in ["D", "S"]:
		if not _ocupat[l]:
			var s := -1.0 if l == "D" else 1.0
			var t: Vector3 = _garda[l]
			# jocul de brațe: garda tremură pe pas, la fugă pompează, obosit sau amețit cade
			t.y += sin(_timp * 5.0 + s) * 0.018
			var f := clampf(_mers - 0.35, 0.0, 1.0)
			t += Vector3(0.06 * s, -0.2, -0.05 - sin(_faza) * 0.3 * s * -1.0) * f
			t = t.lerp(Vector3(0.36 * s, 0.02, 0.2), clampf(obosit * 0.85 + ameteala, 0.0, 1.0))
			if mort:
				t = Vector3(0.62 * s, 0.4, -0.02)
			_mana[l] = (_mana[l] as Vector3).lerp(t, 1.0 - exp(-delta * 11.0))
		_ik(l, _mana[l])


## Brațul cu două oase: mănușa ajunge în `tinta` (coordonatele trunchiului), cotul în jos și în afară.
func _ik(l: String, tinta: Vector3) -> void:
	var brat: Node3D = _brat[l]
	var v1: Vector3 = _v1[l]
	var v2: Vector3 = _v2[l]
	var t := tinta - brat.position
	var l1 := v1.length()
	var l2 := v2.length()
	var d := clampf(t.length(), absf(l1 - l2) + 0.02, l1 + l2 - 0.004)
	var dir := t.normalized() if t.length() > 0.001 else Vector3.FORWARD
	var unghi := acos(clampf((l1 * l1 + d * d - l2 * l2) / (2.0 * l1 * d), -1.0, 1.0))
	var axa := dir.cross(Vector3(-0.55 if l == "D" else 0.55, -1.0, -0.25))
	axa = axa.normalized() if axa.length() > 0.001 else Vector3.RIGHT
	var u := dir.rotated(axa, unghi)
	var f := (dir * d - u * l1).normalized()
	var r1 := Basis(Quaternion(v1.normalized(), u))
	brat.basis = r1
	(_antebrat[l] as Node3D).basis = r1.inverse() * Basis(Quaternion((r1 * v2).normalized(), f)) * r1


func _capul(delta: float) -> void:
	var dorit := Vector2(0.12 * obosit + 0.25 * ameteala, 0.0)
	if _privire != Vector3.ZERO and not mort and ameteala < 0.5:
		var local := _corp.to_local(_privire) - _cap.position
		dorit = Vector2(clampf(-atan2(local.y, Vector2(local.x, local.z).length()), -0.5, 0.5), clampf(atan2(local.x, local.z), -1.0, 1.0))
	_cap.rotation.x = lerp_angle(_cap.rotation.x, dorit.x, 1.0 - exp(-delta * 7.0))
	_cap.rotation.y = lerp_angle(_cap.rotation.y, dorit.y, 1.0 - exp(-delta * 7.0))
	_cap.rotation.z = sin(_timp * 4.2) * 0.3 * ameteala


func _sclipiri() -> void:
	var arde := aprins * (1.1 + 0.5 * sin(_timp * 22.0)) + _sclipire * 1.2
	for n in [_manusa["D"], _manusa["S"], _coroana]:
		if is_instance_valid(n):
			(n as GeometryInstance3D).set_instance_shader_parameter("stralucire", arde + (0.25 if n == _coroana else 0.0))
	_lumina.light_energy = 0.9 * aprins


# ---------------------------------------------------------------------------------------------------------------
# Loviturile
# ---------------------------------------------------------------------------------------------------------------

func _muta_mana(l: String) -> Tween:
	if _tw[l]:
		(_tw[l] as Tween).kill()
	_ocupat[l] = true
	_tw[l] = create_tween()
	return _tw[l]


func _spre(t: Tween, l: String, unde: Vector3, durata: float, trans := Tween.TRANS_QUAD, usor := Tween.EASE_OUT) -> void:
	t.tween_method(func(v: Vector3) -> void: _mana[l] = v, _mana[l], unde, durata).set_trans(trans).set_ease(usor)


## Duce mănușa `l` la fiecare punct din `drum` ([punct, durată]), apoi o lasă înapoi în gardă.
func _drum(l: String, drum: Array) -> Tween:
	var t := _muta_mana(l)
	var de_la: Vector3 = _mana[l]
	for d in drum:
		t.tween_method(func(v: Vector3) -> void: _mana[l] = v, de_la, d[0], d[1]).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		de_la = d[0]
	t.tween_callback(func() -> void: _ocupat[l] = false)
	return t


## Pumn scurt cu `l`: `armare` s trage înapoi (de aici știi că vine), apoi pleacă drept înainte în 0,09 s.
func pumn(l: String, armare: float) -> void:
	var s := -1.0 if l == "D" else 1.0
	_drum(l, [[Vector3(0.36 * s, 0.4, 0.05), armare], [Vector3(-0.04 * s, 0.56, 0.95), 0.09], [Vector3(-0.02 * s, 0.54, 0.8), 0.1]])
	var t := create_tween().set_trans(Tween.TRANS_QUAD)
	t.tween_property(self, "_rasucire", 0.5 * s * -1.0, armare)
	t.tween_property(self, "_rasucire", 0.55 * s, 0.09)
	t.tween_property(self, "_rasucire", 0.0, 0.3)


## Lovitura grea, partea 1: brațul drept tras mult în spate, genunchii îndoiți, mănușile se aprind.
func incarca(durata: float) -> void:
	var t := _muta_mana("D")
	_spre(t, "D", Vector3(-0.62, 0.5, -0.3), durata)
	var c := create_tween().set_parallel().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	c.tween_property(self, "_rasucire", -0.8, durata)
	c.tween_property(self, "_ghemuit", 0.14, durata)
	c.tween_property(self, "aprins", 1.0, durata * 0.7)


## Partea 2: tot corpul după pumn.
func loveste_greu() -> void:
	_drum("D", [[Vector3(0.05, 0.62, 0.98), 0.12], [Vector3(0.4, 0.4, 0.6), 0.2]])
	var c := create_tween().set_trans(Tween.TRANS_QUAD)
	c.tween_property(self, "_rasucire", 0.9, 0.12)
	c.parallel().tween_property(self, "_aplecare", 0.35, 0.12)
	c.tween_interval(0.2)
	c.tween_property(self, "_rasucire", 0.0, 0.35)
	c.parallel().tween_property(self, "_aplecare", 0.0, 0.35)
	c.parallel().tween_property(self, "_ghemuit", 0.0, 0.35)
	c.parallel().tween_property(self, "aprins", 0.0, 0.3)


## Brațul întins în lateral (fuga din corzi).
func brat_intins(da: bool) -> void:
	if da:
		_spre(_muta_mana("D"), "D", Vector3(-0.85, 0.52, 0.42), 0.18)
	else:
		_drum("D", [[_garda["D"], 0.25]])


## Sare: se ghemuiește `ghemuit` s, zboară `zbor` s, aterizează cu amândouă mănușile în pânză.
func salt(ghemuit: float, zbor: float) -> void:
	var c := create_tween().set_trans(Tween.TRANS_QUAD)
	c.tween_property(self, "_ghemuit", 0.32, ghemuit).set_ease(Tween.EASE_OUT)
	c.parallel().tween_property(self, "aprins", 1.0, ghemuit)
	c.tween_property(self, "_inaltime", 1.9, zbor * 0.5).set_ease(Tween.EASE_OUT)
	c.parallel().tween_property(self, "_ghemuit", 0.1, zbor * 0.3)
	c.tween_property(self, "_inaltime", 0.0, zbor * 0.5).set_ease(Tween.EASE_IN)
	c.tween_property(self, "_ghemuit", 0.34, 0.06)
	c.parallel().tween_property(self, "_aplecare", 0.7, 0.06)
	c.tween_interval(0.35)
	c.tween_property(self, "_ghemuit", 0.0, 0.4)
	c.parallel().tween_property(self, "_aplecare", 0.0, 0.4)
	c.parallel().tween_property(self, "aprins", 0.0, 0.4)
	for l in ["D", "S"]:
		var s := -1.0 if l == "D" else 1.0
		_drum(l, [[Vector3(0.4 * s, 0.2, -0.1), ghemuit], [Vector3(0.25 * s, 1.0, 0.25), zbor * 0.6], [Vector3(0.2 * s, 0.05, 0.6), zbor * 0.4],
			[Vector3(0.2 * s, 0.02, 0.6), 0.4]])


## Își lovește mănușile una de alta (în intro și când se înfurie).
func bate_manusile() -> void:
	for l in ["D", "S"]:
		var s := -1.0 if l == "D" else 1.0
		_drum(l, [[Vector3(0.42 * s, 0.5, 0.4), 0.22], [Vector3(0.1 * s, 0.46, 0.5), 0.08], [Vector3(0.14 * s, 0.46, 0.5), 0.12]])


## Brațele în lături, spre public (`da`), sau înapoi în gardă.
func triumf(da: bool, durata := 0.7) -> void:
	for l in ["D", "S"]:
		var s := -1.0 if l == "D" else 1.0
		if da:
			_spre(_muta_mana(l), l, Vector3(0.62 * s, 0.98, 0.12), durata)
		else:
			_drum(l, [[_garda[l], durata]])


## Oprește tot ce făcea (moarte, Retry, final): garda sus, pe picioare.
func calmeaza() -> void:
	for l in ["D", "S"]:
		if _tw[l]:
			(_tw[l] as Tween).kill()
		_ocupat[l] = false
	viteza = 0.0
	var c := create_tween().set_parallel()
	for v in ["_rasucire", "_ghemuit", "_aplecare", "_inaltime", "aprins", "ameteala", "obosit"]:
		c.tween_property(self, v, 0.0, 0.2)


## Mantia: și-o smulge, zboară în spate și se pierde în întuneric.
func arunca_mantia() -> void:
	if not is_instance_valid(_mantia) or not _mantia.visible:
		return
	var m := _mantia
	_mantia = null
	var unde := m.global_transform
	m.reparent(get_parent())
	m.global_transform = unde
	var spate := -global_basis.z
	var t := m.create_tween().set_parallel()
	t.tween_property(m, "global_position", unde.origin + spate * 1.7 + Vector3.UP * 0.5, 0.35).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	t.tween_property(m, "global_position:y", unde.origin.y - 1.1, 0.6).set_delay(0.35).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	t.tween_property(m, "rotation:x", m.rotation.x - 1.3, 0.95)
	t.tween_method(func(v: float) -> void: ModelPS2.disparitie(m, v), 0.0, 1.0, 0.45).set_delay(0.75)
	t.chain().tween_callback(m.queue_free)


# ---------------------------------------------------------------------------------------------------------------
# Lovit, învins
# ---------------------------------------------------------------------------------------------------------------

func tresare(dinspre: Vector3, putere := 1.0) -> void:
	var d := global_basis.inverse() * Vector3(dinspre.x, 0.0, dinspre.z).normalized()
	_smucit = Vector3(-d.z * 0.14, 0.0, d.x * 0.12) * putere
	_sclipire = 1.0
	var t := create_tween().set_parallel().set_trans(Tween.TRANS_SINE)
	t.tween_property(self, "_smucit", Vector3.ZERO, 0.25)
	t.tween_property(self, "_sclipire", 0.0, 0.2)


## KO: cade pe spate, lat. Coroana cade cu un sfert de secundă mai târziu (`cade_coroana`).
func prabusire(durata: float) -> Tween:
	_privire = Vector3.ZERO
	calmeaza()
	mort = true
	var t := create_tween()
	t.tween_property(self, "_culcat", 1.0, maxf(durata, 0.01)).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	if durata > 0.1:
		t.tween_property(self, "_culcat", 0.95, 0.09).set_trans(Tween.TRANS_SINE)
		t.tween_property(self, "_culcat", 1.0, 0.09).set_trans(Tween.TRANS_SINE)
	return t


## Coroana îi sare de pe cap și se rostogolește pe pânză până la `unde` (în lume); `durata` 0 = e deja acolo.
func cade_coroana(unde: Vector3, durata: float) -> void:
	if not is_instance_valid(_coroana):
		return
	var c := _coroana
	_coroana = null
	var de_la := c.global_transform
	c.reparent(get_parent())
	c.global_transform = de_la
	c.set("instance_shader_parameters/stralucire", 0.35)
	var culcata := Basis.from_euler(Vector3(0.0, 0.7, 0.0)).scaled(Vector3.ONE * MARIME * 1.12)
	if durata <= 0.0:
		c.global_transform = Transform3D(culcata, unde)
		return
	var pas_c := func(k: float) -> void:
		var p := de_la.origin.lerp(unde, k)
		# trei sărituri din ce în ce mai mici
		var h := absf(cos(k * PI * 2.5)) * (1.0 - k) * (1.0 - k)
		p.y = lerpf(unde.y, de_la.origin.y + 0.35, h) + 0.12 * (1.0 - k) * float(k > 0.2)
		var rasucit := Basis.from_euler(Vector3((1.0 - k) * 11.0, 0.7 + (1.0 - k) * 5.0, (1.0 - k) * 4.0)).scaled(Vector3.ONE * MARIME * 1.12)
		c.global_transform = Transform3D(rasucit, p)
	c.create_tween().tween_method(pas_c, 0.0, 1.0, durata).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
