class_name Warlock
extends Node3D
## Warlock-ul (models/warlock.glb, din tools/blender/warlock.py), făcut din cod de atac_conac.gd. Plutește puțin deasupra
## pământului (`plutire`), runele de pe robă și cristalul toiagului pulsează, ochii ard, o lumină roșie și jar care urcă
## în jurul lui. Mișcările le comandă scena: `ridica_toiagul`, `ridica_mana`, `priveste`, `aparitie`, `dispari`.
## Fața modelului e spre +Z (îl întorci cu rotation.y).
## Corpul are inerție: se apleacă în direcția în care plutește, brațele rămân puțin în urmă, umerii se duc după brațul ridicat,
## capul și tresăritul sunt arcuri (Miscare). Un teleport (salt de peste `SALT` metri) nu lasă urme.

const MODEL := preload("res://models/warlock.glb")
const MATERIAL := preload("res://shaders/material_model.tres")
const SCRIPT_MODEL := preload("res://scripts/model_ps2.gd")
## Mâna stângă, față de umăr (brațul atârnă; vezi warlock() în tools/blender/warlock.py).
const MANA_STANGA := Vector3(0.05, -0.74, 0.08)

const SALT := 1.2

## Cât de sus plutește (metri).
var plutire := 0.5
## 0..1: cât de tare ard runele, ochii și cristalul (crește la vraja mare).
var furie := 0.3

var _model: Node3D
var _cap: Node3D
var _brat_d: Node3D
var _brat_s: Node3D
var _cristal: Node3D
var _lumina: OmniLight3D
var _jar: CPUParticles3D
var _timp := randf() * 10.0
var _privire := Vector3.ZERO
var _cap_x := Miscare.Arc.new()
var _cap_y := Miscare.Arc.new()
var _cap_z := Miscare.Arc.new()
## Poza capului când nu se uită la nimeni (x = în jos).
var _cap_poza := 0.0
var _aplecat := Miscare.Arc.new()
## Impulsul unei lovituri (x = pe spate, y = răsucit).
var _lovit := Miscare.ArcV.new()
## Viteza netezită, în coordonatele lui, și ce lasă ea în corp (inerția).
var _viteza_lui := Miscare.ArcV.new()
var _umeri := Miscare.ArcV.new()
var _loc_vechi := Vector3.INF
var _faza_puls := 0.0
var _tremurat := 0.0


func _ready() -> void:
	_model = MODEL.instantiate() as Node3D
	_model.set_script(SCRIPT_MODEL)
	_model.set("material", MATERIAL)
	_model.set("stralucitoare", PackedStringArray(["Lumini", "Ochi", "Cristal"]))
	_model.set("stralucire", 1.6)
	add_child(_model)
	_cap = _model.get_node("Cap")
	_brat_d = _model.get_node("BratDrept")
	_brat_s = _model.get_node("BratStang")
	_cristal = _model.find_child("Cristal", true, false)
	_lumina = OmniLight3D.new()
	_lumina.light_color = Color(1.0, 0.22, 0.15)
	_lumina.light_energy = 2.0
	_lumina.omni_range = 7.0
	_lumina.omni_attenuation = 1.2
	_lumina.light_volumetric_fog_energy = 1.5
	_lumina.position = Vector3(0, 1.6, 0.8)
	add_child(_lumina)
	# lumina de contur, din spate (roba neagră pe cerul de noapte nu s-ar vedea deloc)
	var contur := OmniLight3D.new()
	contur.light_color = Color(1.0, 0.35, 0.28)
	contur.light_energy = 3.5
	contur.omni_range = 4.5
	contur.omni_attenuation = 1.0
	contur.light_volumetric_fog_energy = 0.0
	contur.position = Vector3(0, 2.3, -1.3)
	add_child(contur)
	_jar = VrajaAtac.particule(self, 40, 2.5, 0.06, [Color(1.0, 0.7, 0.4, 1.0), Color(0.95, 0.2, 0.1, 0.9), Color(0.4, 0.1, 0.1, 0.0)])
	_jar.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_jar.emission_box_extents = Vector3(0.8, 0.2, 0.8)
	_jar.position = Vector3(0, 0.3, 0)
	_jar.direction = Vector3.UP
	_jar.spread = 25.0
	_jar.initial_velocity_min = 0.4
	_jar.initial_velocity_max = 1.4
	_jar.gravity = Vector3(0, 0.3, 0)
	_jar.preprocess = 2.5
	_jar.emitting = true


func _process(delta: float) -> void:
	_timp += delta
	_model.position.y = plutire + sin(_timp * 1.3) * 0.07 * clampf(plutire * 2.0, 0.0, 1.0)
	_model.rotation.z = sin(_timp * 0.7) * 0.02
	_inertie(delta)
	_model.rotation.x = _aplecat.spre(_aplecare, delta, 13.0) + _lovit.x.x + _viteza_lui.x.z * 0.035 + _umeri.x.x + sin(_timp * 0.9 + 1.0) * 0.012
	_model.rotation.y = _lovit.x.y + _umeri.x.y + sin(_timp * 0.53) * 0.02
	_model.rotation.z -= _viteza_lui.x.x * 0.04
	# tremurul: mărunt și repede, dar un tremur, nu un zgomot
	_tremurat = lerpf(_tremurat, 1.0 if _tremura else 0.0, 1.0 - exp(-delta * 6.0))
	if _tremurat > 0.001:
		_model.position.x = (sin(_timp * 47.0) + sin(_timp * 31.0)) * 0.009 * _tremurat
		_model.position.y += (sin(_timp * 53.0) + sin(_timp * 37.0)) * 0.007 * _tremurat
		_model.position.z = sin(_timp * 43.0 + 1.0) * 0.012 * _tremurat
	_faza_puls += delta * (3.0 + furie * 9.0)
	var puls := 0.5 + 0.5 * sin(_faza_puls)
	var arde := 1.0 + furie * 2.5 + puls * (0.4 + furie) + _sclipire * 4.0
	for nume in ["Lumini", "Cap/Ochi"]:
		var m := _model.get_node_or_null(nume) as GeometryInstance3D
		if m:
			m.set_instance_shader_parameter("stralucire", arde)
	if _cristal:
		(_cristal as GeometryInstance3D).set_instance_shader_parameter("stralucire", arde * 1.4)
	_lumina.light_energy = (1.5 + furie * 5.0) * (0.85 + 0.15 * puls)
	_capul(delta)


## Cât de repede plutește (fără teleporturi) și ce face asta cu brațele și umerii.
func _inertie(delta: float) -> void:
	var v := Vector3.ZERO
	if _loc_vechi != Vector3.INF and delta > 0.0 and _loc_vechi.distance_to(global_position) < SALT:
		v = (global_basis.orthonormalized().inverse() * (global_position - _loc_vechi) / delta).limit_length(7.0)
	_loc_vechi = global_position
	_viteza_lui.spre(v, delta, 6.0)
	_lovit.spre(Vector3.ZERO, delta, 14.0)
	# umărul brațului ridicat merge înainte, spatele se lasă puțin pe spate
	var d := clampf(-_brat_d.rotation.x, -0.5, 2.5)
	var s := clampf(-_brat_s.rotation.x, -0.5, 2.5)
	_umeri.spre(Vector3(-(d + s) * 0.022, (d - s) * 0.07, 0.0), delta, 7.0)
	var trage := Vector3(_viteza_lui.x.z * 0.05, 0.0, _viteza_lui.x.x * 0.05)
	Miscare.strat(_brat_d, trage + Vector3(sin(_timp * 1.3 + 0.6) * 0.025, 0.0, -0.02 + sin(_timp * 1.1) * 0.02))
	Miscare.strat(_brat_s, trage + Vector3(sin(_timp * 1.3 + 1.4) * 0.03, 0.0, 0.02 + sin(_timp * 1.1 + 2.0) * 0.02))


func _capul(delta: float) -> void:
	var la := Vector2(_cap_poza, 0.0)
	if _privire != Vector3.ZERO:
		var local: Vector3 = (_cap.get_parent() as Node3D).to_local(_privire) - _cap.position
		la = Vector2(clampf(-atan2(local.y, Vector2(local.x, local.z).length()), -0.6, 0.6), clampf(atan2(local.x, local.z), -1.0, 1.0))
	_cap_x.spre(la.x + Miscare.leagan(_timp, 7.0) * 0.02, delta, 8.0)
	_cap_y.spre(la.y + Miscare.leagan(_timp, 5.0) * 0.03, delta, 8.0)
	_cap_z.spre(clampf(-_cap_y.v * 0.05, -0.15, 0.15) + Miscare.leagan(_timp, 9.0) * 0.03, delta, 6.0)
	_cap.rotation = Vector3(_cap_x.x - _lovit.x.x * 0.8, _cap_y.x, _cap_z.x)


## Capul se întoarce spre `punct` (în lume); Vector3.ZERO = drept înainte.
func priveste(punct: Vector3) -> void:
	_privire = punct
	_cap_poza = 0.0


## Brațul cu toiagul: `cat` radiani pe X (minus = înainte și în sus; -2,9 = toiagul drept spre cer).
func ridica_toiagul(cat: float, durata: float) -> Tween:
	return Miscare.du(_brat_d, "rotation:x", cat, durata, Miscare.ARC)


## Brațul stâng (cu ghearele): `cat` ca la toiag; `lateral` = cât îl deschide în lături (Z).
func ridica_mana(cat: float, durata: float, lateral := 0.0) -> Tween:
	var t := create_tween().set_parallel()
	Miscare.pas(t, _brat_s, "rotation:x", cat, durata, Miscare.ARC)
	Miscare.pas(t, _brat_s, "rotation:z", lateral, durata, Miscare.ARC)
	return t


func varf_toiag() -> Vector3:
	return _cristal.global_position if _cristal else global_position + Vector3.UP * 2.6


func palma() -> Vector3:
	return _brat_s.to_global(MANA_STANGA)


## Apare (pe pixeli, ca demonul) în `durata` secunde.
func aparitie(durata: float) -> Tween:
	ModelPS2.disparitie(_model, 1.0)
	var t := create_tween()
	t.tween_method(func(v: float) -> void: ModelPS2.disparitie(_model, v), 1.0, 0.0, durata)
	return t


func dispari(durata: float) -> Tween:
	var t := create_tween()
	t.tween_method(func(v: float) -> void: ModelPS2.disparitie(_model, v), 0.0, 1.0, durata)
	t.parallel().tween_property(_lumina, "light_energy", 0.0, durata)
	t.tween_callback(queue_free)
	return t


# ---------------------------------------------------------------- lupta de la motel (lupta_warlock.gd)

var _sclipire := 0.0
var _aplecare := 0.0
var _tremura := false


## Se topește pe pixeli fără să plece din scenă (teleportul: apoi `aparitie` în alt loc).
func ascunde(durata: float) -> Tween:
	var t := create_tween()
	t.tween_method(func(v: float) -> void: ModelPS2.disparitie(_model, v), 0.0, 1.0, durata)
	return t


## L-a lovit ceva: tresare (se dă puțin înapoi), runele și ochii sclipesc o clipă.
func tresare(dinspre: Vector3, putere := 1.0) -> void:
	var d := global_basis.inverse() * Vector3(dinspre.x, 0.0, dinspre.z).normalized()
	# un impuls: arcul urcă la 0,12 / 0,1 rad în ~70 ms, apoi revine
	_lovit.loveste((Vector3(clampf(d.z, -1.0, 1.0) * 0.12, clampf(-d.x, -1.0, 1.0) * 0.1, 0.0) * putere).limit_length(0.45), 14.0)
	var t := create_tween()
	_sclipire = 1.0
	t.tween_property(self, "_sclipire", 0.0, 0.2)


## Învins: cade pe pământ (nu mai plutește), se apleacă în față, toiagul și brațul îi atârnă, focul din el se stinge.
func prabusire(durata: float) -> Tween:
	_privire = Vector3.ZERO
	var t := create_tween().set_parallel().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	t.tween_property(self, "plutire", -0.3, durata)
	t.tween_property(self, "_aplecare", 0.45, durata)
	t.tween_property(self, "furie", 0.0, durata)
	Miscare.pas(t, _brat_d, "rotation", Vector3(0.35, 0.0, 0.15), durata, Miscare.ARC)
	Miscare.pas(t, _brat_s, "rotation", Vector3(0.1, 0.0, 0.0), durata, Miscare.ARC)
	_cap_poza = 0.5
	# izbitura de pământ
	t.chain().tween_callback(func() -> void: _lovit.loveste(Vector3(0.06, 0.0, 0.0), 14.0))
	return t


## Head Witch îi trage puterile: se ridică în aer, cu brațele desfăcute și capul pe spate, și tremură.
func smuls(durata: float) -> Tween:
	# brațul drept e pe -X: în lături înseamnă Z negativ (cu plus își încrucișa brațele pe piept, owner 17.10)
	_tremura = true
	var t := create_tween().set_parallel().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	t.tween_property(self, "plutire", 0.7, durata)
	t.tween_property(self, "_aplecare", -0.25, durata)
	Miscare.pas(t, _brat_d, "rotation", Vector3(-0.4, 0.0, -1.1), durata)
	Miscare.pas(t, _brat_s, "rotation", Vector3(-0.4, 0.0, 1.1), durata)
	_privire = Vector3.ZERO
	_cap_poza = -0.55
	t.tween_property(self, "furie", 1.0, durata * 0.6)
	return t
