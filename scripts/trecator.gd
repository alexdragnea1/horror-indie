class_name Trecator
extends Node3D
## Un trecător de pe trotuar (îl face Trecatori, trecatori.gd, care îi ține și drumul, viața și atacurile; aici e doar cum
## arată și cum se mișcă): "om" (models/trecator_1..6), "vrajitoare" (vrajitoare_salon_1..4), "vrajitor" (VrajitorBoss,
## vrajitor_1..3). Fața modelelor e spre +Z. Totul trece prin arcurile din Miscare (regula „nimic nu sare”).

const OAMENI := [preload("res://models/trecator_1.glb"), preload("res://models/trecator_2.glb"), preload("res://models/trecator_3.glb"),
	preload("res://models/trecator_4.glb"), preload("res://models/trecator_5.glb"), preload("res://models/trecator_6.glb")]
const FEMEI := [1, 5]
const VRAJITOARE := [preload("res://models/vrajitoare_salon_1.glb"), preload("res://models/vrajitoare_salon_2.glb"),
	preload("res://models/vrajitoare_salon_3.glb"), preload("res://models/vrajitoare_salon_4.glb")]
const VRAJITORI := [preload("res://models/vrajitor_1.glb"), preload("res://models/vrajitor_2.glb"), preload("res://models/vrajitor_3.glb")]
const SCRIPT_MODEL := preload("res://scripts/model_ps2.gd")
const MATERIAL := preload("res://shaders/material_model.tres")
const PASI := [preload("res://sunete/pas_beton_1.ogg"), preload("res://sunete/pas_beton_2.ogg"), preload("res://sunete/pas_beton_3.ogg"),
	preload("res://sunete/pas_beton_4.ogg")]
## Unde stă palma (în coordonatele trunchiului, partea stângă; dreapta = în oglindă): pe lângă corp și în gardă.
const JOS := Vector3(0.25, -0.08, 0.04)
const GARDA := Vector3(0.15, 0.42, 0.38)
## Palma vrăjitoarei, față de umărul drept.
const PALMA := Vector3(-0.03, -0.62, 0.05)

enum { TRECE, ATACA, FUGE }


## Corpul de care te lovești; armele îi dau damage prin `lovit_de`, ca la boși.
class Corp extends StaticBody3D:
	var om: Trecator
	var strada: Trecatori

	func lovit_de(arma: String, directie: Vector3, punct: Vector3) -> void:
		strada.loveste(om, arma, directie, punct if punct.distance_to(global_position) > 0.1 else punct + Vector3.UP * 1.2)


var fel := "om"
var stare := TRECE
var viata := 20
var mort := false
var voce := 1.0
var corp_fizic: Corp
var model: Node3D
## Doar la vrăjitor: el își mișcă singur brațele, capul și lumina.
var boss: VrajitorBoss

# --- drumul (Trecatori)
var viteza_mers := 1.3
var tinta := Vector3.ZERO
var drum := PackedVector3Array()
var ceas_drum := 0.0
var viteza_vruta := 0.0
## Cât merge cu adevărat (m/s) și încotro se uită corpul.
var viteza := 0.0
var spre := 0.0
var priveste := Vector3.INF
# --- atacul (Trecatori)
var pauza := 0.0
## Secunde de la începutul loviturii / vrăjii (-1 = nu atacă).
var atac := -1.0
var aruncate := 0
var mana_care := "S"
var rabdare := 0.0
var parte := 1.0
var ceas_parte := 0.0

var _corp: Node3D
var _corp_loc := Vector3.ZERO
var _cap: Node3D
var _brat := {}
var _antebrat := {}
var _palma := {}
var _picior := {}
var _picior_loc := {}
var _mana := {}
var _timp := randf() * 20.0
var _saminta := randf() * 20.0
var _lovit := Miscare.ArcV.new()
var _intors := Miscare.Arc.new()
var _cap_x := Miscare.Arc.new()
var _cap_y := Miscare.Arc.new()
var _lupta := Miscare.Arc.new()
var _rasucit := Miscare.Arc.new()
var _brat_vraja := Miscare.Arc.new()
var _mers := Miscare.Mers.new(0.88, 0.4)


func fa(fel_nou: String, strada: Trecatori) -> void:
	fel = fel_nou
	_mers.faza = randf() * TAU
	if fel == "vrajitor":
		boss = VrajitorBoss.new()
		boss.model_scena = VRAJITORI.pick_random()
		boss.plutire = 0.0
		boss.furie = 0.0
		add_child(boss)
		model = boss._model
		voce = randf_range(0.95, 1.1)
	else:
		var i := randi() % (OAMENI if fel == "om" else VRAJITOARE).size()
		model = ((OAMENI if fel == "om" else VRAJITOARE)[i] as PackedScene).instantiate() as Node3D
		model.set_script(SCRIPT_MODEL)
		model.set("material", MATERIAL)
		if fel == "vrajitoare":
			model.set("stralucitoare", PackedStringArray(["Ochi"]))
		add_child(model)
		_corp = model.find_child("Corp", true, false)
		_corp_loc = _corp.position
		_cap = model.find_child("Cap", true, false)
		voce = randf_range(0.9, 1.05)
		if fel == "om":
			if i in FEMEI:
				voce = randf_range(1.35, 1.5)
			for l: String in ["D", "S"]:
				_brat[l] = model.find_child("Brat" + l, true, false)
				_antebrat[l] = model.find_child("Antebrat" + l, true, false)
				_palma[l] = (_antebrat[l] as Node3D).get_child(0)
				_picior[l] = model.find_child("Picior" + l, true, false)
				_picior_loc[l] = (_picior[l] as Node3D).position
				_mana[l] = Miscare.ArcV.new(_in_parte(JOS, l))
		else:
			voce = 1.6
			_brat["D"] = model.get_node("BratDrept")
			_brat["S"] = model.get_node_or_null("BratStang")  # cea mov ține mâna în șold (e lipită de corp)
	corp_fizic = Corp.new()
	corp_fizic.om = self
	corp_fizic.strada = strada
	var forma := CollisionShape3D.new()
	var cil := CylinderShape3D.new()
	cil.radius = 0.27 if fel == "om" else 0.33
	cil.height = 1.75 if fel == "om" else 1.85
	forma.shape = cil
	forma.position.y = cil.height / 2.0
	corp_fizic.add_child(forma)
	add_child(corp_fizic)


static func _in_parte(p: Vector3, l: String) -> Vector3:
	return p if l == "S" else Vector3(-p.x, p.y, p.z)


## Se uită direct încolo (la apariție, fără întoarcere).
func pune_unghi(u: float) -> void:
	spre = u
	_intors.x = u
	_intors.v = 0.0
	rotation.y = u


func cap() -> Vector3:
	return global_position + Vector3.UP * 1.6


## De unde pleacă vraja.
func palma() -> Vector3:
	if boss:
		return boss.palma()
	return (_brat["D"] as Node3D).to_global(PALMA)


## Ridică mâna pentru vrajă / o lasă jos.
func ridica_mana(sus: bool) -> void:
	if boss:
		boss.ridica_mana(-1.5 if sus else 0.0, 0.28 if sus else 0.5, 0.0)


func tresare(directie: Vector3, putere: float) -> void:
	if boss:
		boss.tresare(-directie, putere)
		return
	var d := global_basis.inverse() * directie
	_lovit.loveste(Vector3(d.z * 0.3, 0.0, -d.x * 0.24).limit_length(0.4), 16.0)


func apare() -> void:
	ModelPS2.disparitie(model, 1.0)
	create_tween().tween_method(func(v: float) -> void: ModelPS2.disparitie(model, v), 1.0, 0.0, 1.0)


func pleaca() -> void:
	mort = true
	corp_fizic.collision_layer = 0
	var t := create_tween()
	t.tween_method(func(v: float) -> void: ModelPS2.disparitie(model, v), 0.0, 1.0, 0.8)
	t.tween_callback(queue_free)


func _process(delta: float) -> void:
	if mort:
		return
	_timp += delta
	rotation.y = _intors.spre_unghi(spre, delta, 6.0 if stare == TRECE else 10.0)
	if boss:
		boss.furie = move_toward(boss.furie, 0.6 if stare == ATACA else 0.0, delta * 2.0)
		boss.priveste(priveste if priveste != Vector3.INF else Vector3.ZERO)
		return
	_mers.inainteaza(viteza, delta)
	if fel == "om" and _mers.pas_nou and viteza > 0.4:
		Sunet.reda_la(PASI.pick_random(), global_position, Sunet.VOLUM_EFECTE - (9.0 if viteza > 2.0 else 13.0), 0.1)
	_lovit.spre(Vector3.ZERO, delta, 16.0)
	var la := Vector2.ZERO
	if priveste != Vector3.INF:
		var local := (_cap.get_parent() as Node3D).to_local(priveste) - _cap.position
		la = Vector2(clampf(-atan2(local.y, Vector2(local.x, local.z).length()), -0.5, 0.5), clampf(atan2(local.x, local.z), -1.0, 1.0))
	_cap_x.spre(la.x + Miscare.leagan(_timp, _saminta) * 0.03, delta, 7.0)
	_cap_y.spre(la.y + Miscare.leagan(_timp * 0.7, _saminta + 3.0) * 0.1, delta, 7.0)
	_cap.rotation = Vector3(_cap_x.x, _cap_y.x, clampf(-_cap_y.v * 0.05, -0.12, 0.12)) + _lovit.x * 0.7
	if fel == "om":
		_anima_om(delta)
	else:
		_anima_vrajitoare(delta)


func _anima_om(delta: float) -> void:
	var garda := _lupta.spre(0.0 if stare == TRECE else (0.55 if stare == FUGE else 1.0), delta, 8.0)
	var fuge := clampf((viteza - 1.4) / 2.0, 0.0, 1.0)
	var s := 1.0 if mana_care == "D" else -1.0
	var pumn := 0.0
	if atac >= 0.0:
		pumn = s * (-0.35 if atac < 0.28 else (0.5 if atac < 0.52 else 0.0))
	var rasuc := _rasucit.spre(pumn, delta, 20.0)
	var bazin := _mers.bazin()
	_corp.position = _corp_loc + Vector3(sin(_mers.faza) * 0.012 * _mers.cat, bazin, 0.0)
	_corp.rotation = Vector3(0.02 + 0.13 * fuge + 0.05 * garda + 0.12 * absf(rasuc) + sin(_timp * 1.7) * 0.008,
		rasuc + 0.07 * sin(_mers.faza) * _mers.cat, sin(_mers.faza) * 0.015 * _mers.cat) + _lovit.x
	for i in 2:
		var l: String = ["S", "D"][i]
		var p := _picior[l] as Node3D
		p.position = _picior_loc[l] + Vector3(0.0, bazin, 0.0)
		p.rotation.x = _mers.picior(i)
		# mâinile se leagănă pe rând, invers față de picior
		var leagan := sin(_mers.faza + (0.0 if i == 0 else PI)) * _mers.cat
		var unde := JOS.lerp(GARDA, garda) + Vector3(0.0, absf(leagan) * 0.025 - 0.1 * fuge * garda, leagan * lerpf(0.15, 0.1, garda))
		var iute := 13.0
		if atac >= 0.0 and l == mana_care:
			if atac < 0.28:
				unde = Vector3(0.3, 0.4, 0.08)
			elif atac < 0.52:
				unde = Vector3(0.05, 0.56, 0.62)
				iute = 42.0
		_du_mana(l, (_mana[l] as Miscare.ArcV).spre(_in_parte(unde, l), delta, iute), garda)


func _anima_vrajitoare(delta: float) -> void:
	# roba: pașii se văd doar în legănat
	model.position.y = absf(sin(_mers.faza)) * 0.025 * _mers.cat
	model.rotation = Vector3(0.03 * _mers.cat + sin(_timp * 1.6) * 0.006, sin(_mers.faza) * 0.05 * _mers.cat, sin(_mers.faza) * 0.03 * _mers.cat) + _lovit.x
	var cat := 0.0
	if atac >= 0.0:
		cat = -1.9 if atac < 0.32 else -1.35
	(_brat["D"] as Node3D).rotation = Vector3(_brat_vraja.spre(cat, delta, 14.0) + sin(_mers.faza) * 0.16 * _mers.cat, 0.0, sin(_timp * 1.3) * 0.01)
	if _brat["S"]:
		(_brat["S"] as Node3D).rotation.x = sin(_timp * 1.9) * 0.012 - sin(_mers.faza) * 0.04 * _mers.cat


## IK din două oase: brațul și antebrațul duc palma la `la` (în coordonatele trunchiului). Cotul: în spate pe lângă corp, în
## jos și în afară în gardă.
func _du_mana(l: String, la: Vector3, garda: float) -> void:
	var brat := _brat[l] as Node3D
	var ante := _antebrat[l] as Node3D
	var os1 := ante.position
	var os2 := (_palma[l] as Node3D).position
	var a := os1.length()
	var b := os2.length()
	var d := la - brat.position
	var cat := maxf(Miscare.intins(d.length(), a + b), absf(a - b) + 0.05)
	var dir := d.normalized()
	var pol := _in_parte(Vector3(0.25, 0.0, -1.0).lerp(Vector3(0.6, -0.8, -0.2), clampf(garda, 0.0, 1.0)), l)
	pol = (pol - dir * pol.dot(dir)).normalized()
	var c := clampf((a * a + cat * cat - b * b) / (2.0 * a * cat), -1.0, 1.0)
	var cot := dir * c * a + pol * sqrt(1.0 - c * c) * a
	var q1 := Quaternion(os1.normalized(), cot.normalized())
	brat.quaternion = q1
	ante.quaternion = Quaternion(os2.normalized(), (q1.inverse() * (dir * cat - cot)).normalized())
