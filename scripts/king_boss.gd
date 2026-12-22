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
## Rămâne la capătul drumului (brațul armat, brațele în lături), nu se întoarce singur în gardă.
var _tine := {"D": false, "S": false}
## Drumul fiecărei mănuși și al trunchiului (Miscare.Drum: un pumn nou pleacă din viteza celui vechi).
var _drumuri := {}
var _r_rasucire := Miscare.Drum.new()
var _r_ghemuit := Miscare.Drum.new()
var _r_aplecare := Miscare.Drum.new()
var _coroana: Node3D
var _mantia: Node3D
var _faza := 0.0
var _mers := 0.0
var _mers_arc := Miscare.Arc.new()
var _rasucire := 0.0
var _ghemuit := 0.0
var _inaltime := 0.0
var _culcat := 0.0
var _corp_loc := Vector3.ZERO
var _ameteala := 0.0
var _obosit := 0.0
var _faza_aer := 0.0
var _smucit := Miscare.ArcV.new()
var _garda_arc := {}
var _axa := {"D": Vector3.ZERO, "S": Vector3.ZERO}
var _viteza_l := Miscare.Arc.new()
var _salt_tw: Tween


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
		_drumuri[l] = Miscare.Drum.new(_garda[l])
		_garda_arc[l] = Miscare.ArcV.new(_garda[l])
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
	_rasucire = _r_rasucire.spre(delta).x
	_ghemuit = _r_ghemuit.spre(delta).x
	_aplecare = _r_aplecare.spre(delta).x
	_smucit.spre(Vector3.ZERO, delta, 15.0)
	_mers = _mers_arc.spre(clampf(viteza / 4.5, 0.0, 1.35) if not mort else 0.0, delta, 13.0)
	var mers := maxf(_viteza_l.spre(viteza, delta, 20.0), 0.0)
	var lung := lerpf(1.15, 2.7, clampf(_mers, 0.0, 1.0))  # metri la doi pași
	var inainte := sin(_faza)
	_faza = fposmod(_faza + mers / lung * TAU * delta, TAU * 64.0)
	if viteza > 0.3 and signf(sin(_faza)) != signf(inainte) and not mort:
		pas.emit()
	_picioarele()
	# trunchiul: aplecat la fugă, clătinat când e amețit, umflat când gâfâie
	_ameteala = lerpf(_ameteala, ameteala, 1.0 - exp(-delta * 8.0))
	_obosit = lerpf(_obosit, obosit, 1.0 - exp(-delta * 6.0))
	_faza_aer += delta * (2.2 + _obosit * 5.0)
	var leagan := sin(_timp * 3.1) * 0.22 * _ameteala
	var respira := sin(_faza_aer) * (0.012 + _obosit * 0.05)
	var fuga := clampf(_mers, 0.0, 1.2)
	# jocul de glezne: pe loc saltă ușor de pe un picior pe altul
	var salta := (1.0 - clampf(_mers * 3.0, 0.0, 1.0)) * (1.0 - _obosit) * (1.0 - _ameteala) * (0.0 if mort else 1.0)
	_corp.rotation = Vector3(_aplecare + 0.06 + fuga * 0.24 + _obosit * 0.3 + respira + _smucit.x.x + leagan * leagan * 1.6,
		_rasucire + sin(_faza) * 0.16 * fuga + sin(_timp * 2.6) * 0.035 * salta, leagan + _smucit.x.z + sin(_timp * 2.6) * 0.018 * salta)
	_corp.position = _corp_loc + Vector3(sin(_timp * 3.1) * 0.05 * _ameteala + sin(_timp * 2.6) * 0.02 * salta,
		-_ghemuit + (0.5 + 0.5 * cos(_faza * 2.0)) * 0.05 * fuga + sin(_timp * 5.2) * 0.008 * salta, 0.0)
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
		var genunchi := 2.0 * a + maxf(cos(u), 0.0) * maxf(cos(u), 0.0) * 1.45 * k + maxf(-stat, 0.0) * 0.5
		(_coapsa[l] as Node3D).rotation = Vector3(-sold, 0.0, (0.1 if l == "S" else -0.1) * (1.0 - k * 0.6) + (0.12 if l == "S" else -0.12) * _culcat)
		(_gamba[l] as Node3D).rotation.x = genunchi
		(_coapsa[l] as Node3D).position.y = SOLD - _ghemuit * 0.98 - 0.02


func _bratele(delta: float) -> void:
	for l in ["D", "S"]:
		var drum: Miscare.Drum = _drumuri[l]
		var garda: Miscare.ArcV = _garda_arc[l]
		if _ocupat[l]:
			_mana[l] = drum.spre(delta)
			garda.x = drum.x
			garda.v = drum.v
			if not drum.merge() and not _tine[l]:
				_ocupat[l] = false
		else:
			var s := -1.0 if l == "D" else 1.0
			var t: Vector3 = _garda[l]
			# jocul de brațe: garda tremură pe pas, la fugă pompează, obosit sau amețit cade
			t.y += sin(_timp * 5.0 + s) * 0.018
			t.z += sin(_timp * 2.6 + s) * 0.015
			var f := clampf(_mers - 0.35, 0.0, 1.0)
			t += Vector3(0.06 * s, -0.2, -0.05 - sin(_faza) * 0.3 * s * -1.0) * f
			t = t.lerp(Vector3(0.36 * s, 0.02, 0.2), clampf(_obosit * 0.85 + _ameteala, 0.0, 1.0))
			if mort:
				t = Vector3(0.62 * s, 0.4, -0.02)
			_mana[l] = garda.spre(t, delta, 15.0)
			drum.x = garda.x
			drum.v = garda.v
		_ik(l, _mana[l])


## Brațul cu două oase: mănușa ajunge în `tinta` (coordonatele trunchiului), cotul în jos și în afară.
func _ik(l: String, tinta: Vector3) -> void:
	var brat: Node3D = _brat[l]
	var v1: Vector3 = _v1[l]
	var v2: Vector3 = _v2[l]
	var t := tinta - brat.position
	var l1 := v1.length()
	var l2 := v2.length()
	var d := maxf(Miscare.intins(t.length(), l1 + l2 - 0.003), absf(l1 - l2) + 0.02)
	var dir := t.normalized() if t.length() > 0.001 else Vector3.FORWARD
	var unghi := acos(clampf((l1 * l1 + d * d - l2 * l2) / (2.0 * l1 * d), -1.0, 1.0))
	# axa cotului se mută lin (când mănușa trece prin dreptul cotului, altfel el s-ar răsturna într-un cadru)
	var noua := dir.cross(Vector3(-0.55 if l == "D" else 0.55, -1.0, -0.25))
	var veche: Vector3 = _axa[l]
	var axa := noua.normalized() if noua.length() > 0.001 else Vector3.RIGHT
	if veche != Vector3.ZERO:
		axa = Miscare.axa_lina(veche, axa, dir, (1.0 - exp(-get_process_delta_time() * 28.0)) * clampf(noua.length() * 1.5, 0.1, 1.0))
	_axa[l] = axa
	axa = (axa - dir * axa.dot(dir)).normalized()
	var u := dir.rotated(axa, unghi)
	var f := (dir * d - u * l1).normalized()
	var r1 := Basis(Quaternion(v1.normalized(), u))
	brat.basis = r1
	(_antebrat[l] as Node3D).basis = r1.inverse() * Basis(Quaternion((r1 * v2).normalized(), f)) * r1


func _capul(delta: float) -> void:
	var dorit := Vector2(0.12 * _obosit + 0.25 * _ameteala, 0.0)
	if _privire != Vector3.ZERO and not mort and ameteala < 0.5:
		var local := _corp.to_local(_privire) - _cap.position
		dorit = Vector2(clampf(-atan2(local.y, Vector2(local.x, local.z).length()), -0.5, 0.5), clampf(atan2(local.x, local.z), -1.0, 1.0))
	_cap_x.spre(dorit.x, delta, 12.0)
	_cap_y.spre(dorit.y, delta, 12.0)
	_cap_z.spre(sin(_timp * 4.2) * 0.3 * _ameteala - _smucit.x.z * 1.4 + clampf(-_cap_y.v * 0.03, -0.1, 0.1), delta, 14.0)
	_cap.rotation = Vector3(_cap_x.x + _smucit.x.x * 1.2, _cap_y.x, _cap_z.x)


func _sclipiri() -> void:
	var arde := aprins * (1.1 + 0.5 * sin(_timp * 22.0)) + _sclipire * 1.2
	for n in [_manusa["D"], _manusa["S"], _coroana]:
		if is_instance_valid(n):
			(n as GeometryInstance3D).set_instance_shader_parameter("stralucire", arde + (0.25 if n == _coroana else 0.0))
	_lumina.light_energy = 0.9 * aprins


# ---------------------------------------------------------------------------------------------------------------
# Loviturile
# ---------------------------------------------------------------------------------------------------------------

## Duce mănușa `l` pe `drum` ([punct, durată, fel], ...), din poziția și viteza ei de acum. `tine` = rămâne acolo.
func _drum(l: String, drum: Array, tine := false) -> void:
	_ocupat[l] = true
	_tine[l] = tine
	(_drumuri[l] as Miscare.Drum).porneste(drum)


## Pumn scurt cu `l`: `armare` s trage înapoi (de aici știi că vine), apoi pleacă drept înainte în 0,09 s.
func pumn(l: String, armare: float) -> void:
	var s := -1.0 if l == "D" else 1.0
	_drum(l, [[Vector3(0.38 * s, 0.36, 0.17), armare], [Vector3(-0.04 * s, 0.56, 0.95), 0.09, Miscare.LOVITURA], [Vector3(-0.02 * s, 0.54, 0.8), 0.12]])
	_r_rasucire.unu([[-0.5 * s, armare], [0.55 * s, 0.09, Miscare.LOVITURA], [0.0, 0.42]])
	_r_aplecare.unu([[-0.05, armare], [0.12, 0.09, Miscare.LOVITURA], [0.0, 0.42]])


## Lovitura grea, partea 1: brațul drept tras mult în spate, genunchii îndoiți, mănușile se aprind.
func incarca(durata: float) -> void:
	_drum("D", [[Vector3(-0.62, 0.5, -0.3), durata]], true)
	_r_rasucire.unu([[-0.8, durata]])
	_r_ghemuit.unu([[0.14, durata]])
	var c := create_tween()
	c.tween_property(self, "aprins", 1.0, durata * 0.7)


## Partea 2: tot corpul după pumn.
func loveste_greu() -> void:
	_drum("D", [[Vector3(0.05, 0.62, 0.98), 0.12, Miscare.LOVITURA, Vector3(-0.32, 0.0, 0.12)], [Vector3(0.4, 0.4, 0.6), 0.26]])
	_r_rasucire.unu([[0.9, 0.12, Miscare.LOVITURA], [0.98, 0.2], [0.0, 0.5]])
	_r_aplecare.unu([[0.35, 0.12, Miscare.LOVITURA], [0.38, 0.2], [0.0, 0.45]])
	_r_ghemuit.unu([[0.14, 0.32], [0.0, 0.4]])
	var c := create_tween()
	c.tween_property(self, "aprins", 0.0, 0.3).set_delay(0.32)


## Brațul întins în lateral (fuga din corzi).
func brat_intins(da: bool) -> void:
	if da:
		_drum("D", [[Vector3(-0.85, 0.52, 0.42), 0.2]], true)
	else:
		_drum("D", [[_garda["D"], 0.25]])


## Sare: se ghemuiește `ghemuit` s, zboară `zbor` s, aterizează cu amândouă mănușile în pânză.
func salt(ghemuit: float, zbor: float) -> void:
	var c := create_tween()
	_salt_tw = c
	c.tween_property(self, "aprins", 1.0, ghemuit)
	# în aer: o parabolă adevărată (urcă încetinind, cade accelerând)
	c.tween_method(func(v: float) -> void: _inaltime = 1.9 * 4.0 * v * (1.0 - v), 0.0, 1.0, zbor)
	c.tween_interval(0.41)
	c.tween_property(self, "aprins", 0.0, 0.4)
	_r_ghemuit.unu([[0.32, ghemuit], [0.0, zbor * 0.2], [0.12, zbor * 0.8], [0.34, 0.07], [0.3, 0.34], [0.0, 0.5]])
	_r_aplecare.unu([[0.3, ghemuit], [-0.12, zbor * 0.4], [0.25, zbor * 0.6], [0.7, 0.08], [0.62, 0.33], [0.0, 0.5]])
	for l in ["D", "S"]:
		var s := -1.0 if l == "D" else 1.0
		_drum(l, [[Vector3(0.44 * s, 0.13, 0.12), ghemuit], [Vector3(0.25 * s, 1.0, 0.25), zbor * 0.6, Miscare.NETED, Vector3(0.1 * s, 0.0, 0.3)], [Vector3(0.2 * s, 0.05, 0.6), zbor * 0.4, Miscare.LOVITURA, Vector3(0.0, 0.0, 0.2)],
			[Vector3(0.2 * s, 0.02, 0.6), 0.4]])


## Își lovește mănușile una de alta (în intro și când se înfurie).
func bate_manusile() -> void:
	for l in ["D", "S"]:
		var s := -1.0 if l == "D" else 1.0
		_drum(l, [[Vector3(0.42 * s, 0.5, 0.4), 0.22], [Vector3(0.1 * s, 0.46, 0.5), 0.09, Miscare.LOVITURA], [Vector3(0.14 * s, 0.46, 0.5), 0.12]])


## Brațele în lături, spre public (`da`), sau înapoi în gardă.
func triumf(da: bool, durata := 0.7) -> void:
	for l in ["D", "S"]:
		var s := -1.0 if l == "D" else 1.0
		if da:
			_drum(l, [[Vector3(0.62 * s, 0.98, 0.12), durata]], true)
		else:
			_drum(l, [[_garda[l], durata]])


## Oprește tot ce făcea (moarte, Retry, final): garda sus, pe picioare.
func calmeaza() -> void:
	if _salt_tw and _salt_tw.is_valid():
		_salt_tw.kill()
	for l in ["D", "S"]:
		_ocupat[l] = false
		_tine[l] = false
	viteza = 0.0
	var c := create_tween().set_parallel()
	for d: Miscare.Drum in [_r_rasucire, _r_ghemuit, _r_aplecare]:
		d.unu([[0.0, 0.3]])
	for v in ["_inaltime", "aprins", "ameteala", "obosit"]:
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
	# un impuls în arc: 0,14 / 0,12 rad în ~65 ms, capul mai tare decât umerii
	_smucit.loveste((Vector3(-d.z * 0.14, 0.0, d.x * 0.12) * putere).limit_length(0.45), 15.0)
	_sclipire = 1.0
	create_tween().tween_property(self, "_sclipire", 0.0, 0.2).set_trans(Tween.TRANS_SINE)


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
