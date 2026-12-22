class_name Civil
extends Node3D
## Un om din piața din Town Center (centru.tscn), îngrozit de Head Witch: tremură, se uită la ea, din când în când țipă.
## Modelul e copilul `Model` (models/civil_N.glb, din tools/blender/centru.py; stă în picioare, cu mâinile sus sau la
## gură). Îl omoară intro-ul luptei (lupta_head_witch.gd): `ridica` (îl ia în aer), `omoara` (ragdoll).

const SUNET_TIPAT := preload("res://sunete/om_tipat.ogg")
const SUNETE_ICNIT := [preload("res://sunete/om_icnit_1.ogg"), preload("res://sunete/om_icnit_2.ogg")]

## Spre ce se uită (pus de lupta_head_witch.gd: Head Witch).
var spre: Node3D
## Cât de tare tremură (0..1).
var frica := 1.0
var mort := false

var _model: Node3D
var _cap: Node3D
var _timp := randf() * 10.0
var _pauza_tipat := randf_range(2.0, 7.0)
var _fuga := Vector3.ZERO
var _viteza_fuga := 0.0
var _viteza := 0.0
## 0 = pe loc, 1 = fuge (poza trece lin), și arcurile capului.
var _fuge := Miscare.Arc.new()
var _cap_x := Miscare.Arc.new()
var _cap_y := Miscare.Arc.new()
var _pas := 0.0
var _corp: Node3D
var _brate: Array[Node3D] = []


func _ready() -> void:
	_model = get_node("Model")
	_cap = _model.get_node_or_null("Corp/Cap")
	_corp = _model.get_node_or_null("Corp")
	for l in ["BratD", "BratS"]:
		var b := _model.get_node_or_null("Corp/" + l) as Node3D
		if b:
			_brate.append(b)


func _process(delta: float) -> void:
	if mort:
		return
	_timp += delta
	var d := _fuga - global_position
	d.y = 0.0
	var alearga := _viteza_fuga > 0.0
	if alearga:
		# prinde viteză în ~0,3 s și încetinește spre capăt
		_viteza = move_toward(_viteza, minf(_viteza_fuga, sqrt(2.0 * 9.0 * d.length())), delta * 14.0)
		if d.length() > 0.02:
			global_position += d.normalized() * minf(_viteza * delta, d.length())
	var f := _fuge.spre(clampf(_viteza / 3.0, 0.0, 1.0) if alearga else 0.0, delta, 12.0)
	_pas += delta * 9.0 * f
	# fuge: aplecat în față, sare din pas în pas (o parabolă rotunjită), umerii se răsucesc, brațele se zbat
	var salt := 0.5 - 0.5 * cos(_pas * 2.0)
	# pe loc: tremură și se leagănă, ca cineva care nu știe încotro să fugă
	var teama := frica * (1.0 - f)
	_model.position.x = (sin(_timp * 31.0) * 0.004 + sin(_timp * 23.0) * 0.002) * teama
	if alearga:
		_model.position.y = salt * 0.075 * f
	_model.rotation = Vector3(0.22 * f - 0.05 * teama + sin(_timp * 23.0) * 0.006 * teama, 0.0,
		sin(_timp * 1.7) * 0.03 * teama + sin(_pas) * 0.05 * f)
	if _corp:
		_corp.rotation = Vector3(0.05 * sin(_pas * 2.0 - 0.6) * f + sin(_timp * 2.6) * 0.012 * teama,
			sin(_pas) * 0.14 * f + Miscare.leagan(_timp, 2.0) * 0.05 * teama, 0.0)
	for i in _brate.size():
		_brate[i].rotation.x = sin(_pas + PI * i) * 0.3 * f + sin(_timp * 19.0 + i) * 0.01 * teama + Miscare.leagan(_timp * 1.6, i + 3.0) * 0.05 * teama
	if _cap:
		var la := Vector2.ZERO
		if is_instance_valid(spre) and not alearga:
			var local := (_cap.get_parent() as Node3D).to_local(spre.global_position + Vector3.UP * 1.6) - _cap.position
			la = Vector2(clampf(-atan2(local.y, Vector2(local.x, local.z).length()), -0.5, 0.4), clampf(atan2(local.x, local.z), -0.9, 0.9))
		_cap_x.spre(la.x - 0.12 * f, delta, 7.0)
		_cap_y.spre(la.y + Miscare.leagan(_timp * 1.5, 5.0) * 0.06 * teama, delta, 7.0)
		_cap.rotation = Vector3(_cap_x.x, _cap_y.x, clampf(-_cap_y.v * 0.05, -0.12, 0.12))
	if alearga:
		return
	_pauza_tipat -= delta
	if _pauza_tipat <= 0.0:
		_pauza_tipat = randf_range(5.0, 12.0)
		tipa(-14.0)


func tipa(volum := -6.0) -> void:
	Sunet.reda_la(SUNET_TIPAT, global_position + Vector3.UP * 1.6, Sunet.VOLUM_EFECTE + volum, 0.15)


## O ia la fugă spre `unde` (pe jos, fără coliziuni: e în cutscene), cu `viteza` m/s.
func fugi(unde: Vector3, viteza := 4.0) -> void:
	_fuga = unde
	_viteza_fuga = viteza
	var d := unde - global_position
	Miscare.du(self, "rotation:y", rotation.y + angle_difference(rotation.y, atan2(d.x, d.z)), 0.3)
	tipa(-4.0)


## Îl ridică în aer (vraja ei): urcă `cat` metri în `durata` s, cu picioarele bălăngănindu-se și corpul răsucit.
func ridica(cat: float, durata: float) -> Tween:
	frica = 2.5
	var t := create_tween().set_parallel()
	t.tween_property(_model, "position:y", cat, durata).set_custom_interpolator(Miscare.curba())
	Miscare.pas(t, self, "rotation:y", rotation.y + randf_range(-1.2, 1.2), durata)
	return t


## Moare: modelul devine ragdoll, cu brânciul `impuls` (N·s); un icnet. Întoarce ragdoll-ul.
func omoara(impuls: Vector3) -> Ragdoll:
	if mort:
		return null
	mort = true
	Sunet.reda_la(SUNETE_ICNIT.pick_random(), global_position + Vector3.UP * 1.5, Sunet.VOLUM_EFECTE - 2.0, 0.1)
	return Ragdoll.din_model(_model, impuls, [], 30.0)
