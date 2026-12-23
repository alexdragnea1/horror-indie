extends Node3D
## O vacă care paște în ceață, departe (primarie.tscn, owner 17.11: „o vacă sau două în depărtare, în ceață”):
## modelul `Model` (vaca.glb din sat_campuri.py) cu `Cap` (originea în ceafă) și `Coada` (originea la rădăcină).
## Paște: capul jos câteva secunde (rumegă: capul se mișcă puțin), apoi îl ridică și se uită în jur; dă din coadă.
## E dincolo de zidurile invizibile, dar gloanțele, Fireball-ul și rachetele trec de ele (`Limite` din primarie.tscn stă pe
## stratul 5, pe care îl vede doar jucătorul). Se poate omorî (owner 23.12): mugește, cade pe o parte (Ragdoll) și rămâne
## acolo, și la Continue (marcajul `<numele nodului>_moarta`).

const SUNET_MOARE := preload("res://sunete/vaca_moare.ogg")
const SUNET_CARNE := preload("res://sunete/cutit_carne.ogg")
const SUNET_CADERE := preload("res://sunete/corp_cazut.ogg")
## Cât cântărește (kg) și cu ce viteză (m/s) o răstoarnă lovitura.
const MASA := 300.0
const RASTURNARE := 3.4

## Cât de jos își lasă capul să pască (radiani, pe X).
@export var cap_jos := 0.75
@export var saminta := 1

var _cap: Node3D
var _coada: Node3D
var _timp := 0.0
var _r := RandomNumberGenerator.new()
var _tw: Tween
var _tinte: Array[TintaObiect] = []
var _cadavru: Ragdoll
var mort := false


func _ready() -> void:
	_r.seed = saminta
	_timp = _r.randf_range(0.0, 10.0)
	_cap = find_child("Cap", true, false) as Node3D
	_coada = find_child("Coada", true, false) as Node3D
	if Stare.e_marcat(_marcaj()):
		_zace.call_deferred()
		return
	_tinta(self, find_child("Corp", true, false) as MeshInstance3D)
	if _cap:
		_tinta(_cap, _cap as MeshInstance3D)
		_cap.rotation.x = cap_jos
		_paste()


func _marcaj() -> String:
	return String(name).to_snake_case() + "_moarta"


func _tinta(parinte: Node3D, bucata: MeshInstance3D) -> void:
	var t := TintaObiect.adauga(parinte, bucata.mesh.get_aabb())
	t.lovit.connect(_lovita)
	_tinte.append(t)


func _lovita(directie: Vector3, punct: Vector3, _foc: bool) -> void:
	if mort:
		return
	OmOmorabil.sange(self, punct, directie, 1.6)
	Sunet.reda_la(SUNET_CARNE, punct, Sunet.VOLUM_EFECTE, 0.1)
	# e la 11-16 m: mugetul se aude ca de aproape
	VrajaAtac.sunet_la(self, SUNET_MOARE, global_position + Vector3.UP * 1.2, Sunet.VOLUM_EFECTE, 10.0, 0.06)
	# cade pe partea opusă ție, oriunde ar fi întoarsă
	var lat := global_basis.x.normalized()
	if lat.dot(directie) < 0.0:
		lat = -lat
	_cade.call_deferred((lat + Vector3.UP * 0.12) * RASTURNARE * MASA)
	await get_tree().create_timer(0.75, false).timeout
	if is_instance_valid(_cadavru):
		VrajaAtac.sunet_la(self, SUNET_CADERE, _cadavru.centru(), Sunet.VOLUM_EFECTE, 10.0, 0.05)


## La Continue: e deja jos, pe o parte.
func _zace() -> void:
	var model := $Model as Node3D
	model.rotation.z = PI * 0.5
	model.position.y = 0.4
	if _cap:
		_cap.rotation = Vector3.ZERO
	_cade(Vector3.ZERO)


func _cade(impuls: Vector3) -> void:
	if mort:
		return
	mort = true
	set_process(false)
	Stare.marcheaza(_marcaj())
	if _tw:
		_tw.kill()
	for t in _tinte:
		t.collision_layer = 0
		t.queue_free()
	_cadavru = Ragdoll.din_model($Model, impuls, [], MASA)


func _process(delta: float) -> void:
	_timp += delta
	if _coada:
		# coada se leagănă încet, iar din când în când o plesnește peste o muscă
		var plesnit := maxf(0.0, sin(_timp * 0.4 + saminta)) ** 12
		_coada.rotation.z = sin(_timp * 1.6) * 0.18 + sin(_timp * 9.0) * 0.4 * plesnit
		_coada.rotation.x = -0.1 + plesnit * 0.3


## Ciclul: paște (capul jos, rumegă) câteva secunde, apoi ridică puțin capul și se uită într-o parte, și iar.
func _paste() -> void:
	while is_inside_tree() and not mort:
		var t := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		t.tween_property(_cap, "rotation", Vector3(cap_jos, _r.randf_range(-0.2, 0.2), 0.0), 1.4)
		for k in _r.randi_range(4, 8):
			t.tween_property(_cap, "rotation:x", cap_jos + 0.06, 0.45)
			t.tween_property(_cap, "rotation:x", cap_jos, 0.45)
		t.tween_property(_cap, "rotation", Vector3(_r.randf_range(-0.1, 0.15), _r.randf_range(-0.5, 0.5), 0.0), 1.6)
		t.tween_interval(_r.randf_range(2.0, 4.5))
		_tw = t
		await t.finished
