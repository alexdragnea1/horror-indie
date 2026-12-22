extends Node3D
## Un grup de vrăjitoare care stau la povești în living room-ul conacului (conac_interior.tscn, nodurile `Grup...`).
## Copiii nodului sunt vrăjitoarele (StaticBody3D cu un `Model` vrajitoare_salon_N.glb). Pe rând, câte una vorbește:
## gesticulează cu brațul drept (`BratDrept`), dă din cap și i se aud „vorbele” (bipurile vocii din dialog, la ea în
## poziție, fiecare cu vocea ei), iar celelalte se uită la ea, mai dau din cap, mai sorb din pocal (`BratStang`).
## Când treci pe lângă ele (`distanta_privire`), se mai uită și la tine. Peste tot, un murmur încet (`murmur`).
## Cu ele nu se vorbește (nu sunt Interactabil): sunt prea ocupate.

@export var murmur: AudioStream
@export var volum_murmur := -18.0
## Cât vorbește una până îi ia vorba alta (secunde, între cele două valori).
@export var replica_minima := 2.2
@export var replica_maxima := 4.8
@export var distanta_privire := 3.0
@export var volum_voce := -16.0

const VOCE := preload("res://sunete/dialog_voce.ogg")

var _vrajitoare: Array[Node3D] = []
var _voci: Array[float] = []
var _vorbeste := 0
var _pana_la_schimbare := 0.0
var _pana_la_bip := 0.0
var _timp := 0.0
## Cum stă fiecare când vorbesc între ele.
var _baza: Array[float] = []
var _sorb: Array[float] = []
## Arcurile fiecăreia (Miscare): capul (x, y, z), brațul care gesticulează, pocalul, cât de tare vorbește acum (0..1).
var _arcuri: Array[Dictionary] = []


func _ready() -> void:
	var centru := Vector3.ZERO
	for copil in get_children():
		if copil is Node3D and copil.has_node("Model/Cap"):
			_vrajitoare.append(copil)
			centru += (copil as Node3D).position
	if _vrajitoare.is_empty():
		return
	centru /= _vrajitoare.size()
	for v in _vrajitoare:
		# fiecare stă cu fața spre mijlocul grupului (modelele privesc spre +Z)
		var d := centru - v.position
		v.rotation.y = atan2(d.x, d.z) + randf_range(-0.25, 0.25)
		_voci.append(randf_range(0.62, 0.95))
		_sorb.append(randf_range(3.0, 12.0))
		_baza.append(v.rotation.y)
		_arcuri.append({"rotire": Miscare.Arc.new(v.rotation.y), "cap": Miscare.ArcV.new(), "brat": Miscare.ArcV.new(), "pocal": Miscare.Arc.new(), "vorba": Miscare.Arc.new(), "umeri": Miscare.Arc.new()})
	_vorbeste = randi() % _vrajitoare.size()
	_timp = randf() * 10.0
	if murmur:
		var p := AudioStreamPlayer3D.new()
		p.stream = murmur
		p.bus = &"Ambianta"
		p.volume_db = volum_murmur
		p.unit_size = 2.5
		p.max_distance = 14.0
		add_child(p)
		p.position = centru + Vector3.UP * 1.5
		p.play(randf() * 8.0)


# --- una dintre ele omoară pe cineva (spanzurat.gd: omul căruia i-ai împușcat sfoara)
const SUNET_INCARCA := preload("res://sunete/minge_foc_aprinsa.ogg")
const SUNET_RAS := preload("res://sunete/warlock_ras.ogg")
var _ucigasa := -1
var _victima := Vector3.ZERO
var _brat_sus := 0.0
var _rade := 0.0
var _glob: Node3D
static var _ultima_ucigasa := -1


## Care vrăjitoare trage în `tinta`: una cu drumul liber (fără cealaltă și fără `ocolite` în calea vrăjii), pe rând.
func alege_ucigasa(tinta: Vector3, ocolite: Array[Vector3]) -> int:
	var buna := -1
	for i in _vrajitoare.size():
		var de_la := _vrajitoare[i].global_position
		var puncte := ocolite.duplicate()
		for j in _vrajitoare.size():
			if j != i:
				puncte.append(_vrajitoare[j].global_position)
		var liber := true
		for p: Vector3 in puncte:
			var a := Vector2(de_la.x, de_la.z)
			var q := Vector2(p.x, p.z)
			if Geometry2D.get_closest_point_to_segment(q, a, Vector2(tinta.x, tinta.z)).distance_to(q) < 0.42:
				liber = false
		if liber and (buna < 0 or buna == _ultima_ucigasa):
			buna = i
	return maxi(buna, 0)


func vrajitoare(i: int) -> Node3D:
	return _vrajitoare[i]


func capul(i: int) -> Vector3:
	return (_vrajitoare[i].get_node("Model/Cap") as Node3D).global_position + Vector3.UP * 0.12


func palma(i: int) -> Vector3:
	var brat := _vrajitoare[i].get_node("Model/BratDrept") as MeshInstance3D
	return brat.global_transform * _palma_locala(brat)


func _palma_locala(brat: MeshInstance3D) -> Vector3:
	var c := brat.mesh.get_aabb()
	return Vector3(c.get_center().x, c.position.y - 0.03, c.get_center().z)


## Tace, se întoarce spre `tinta` și ridică brațul, cu vraja aprinsă în palmă. Cealaltă se întoarce să se uite.
func tinteste(i: int, tinta: Vector3) -> void:
	_ucigasa = i
	_victima = tinta
	_brat_sus = -2.35
	var brat := _vrajitoare[i].get_node("Model/BratDrept") as MeshInstance3D
	_glob = Node3D.new()
	brat.add_child(_glob)
	_glob.position = _palma_locala(brat)
	var sfera := MeshInstance3D.new()
	var mesh := SphereMesh.new()
	mesh.radius = 0.055
	mesh.height = 0.11
	mesh.radial_segments = 8
	mesh.rings = 5
	sfera.mesh = mesh
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = VrajaAtac.CULORI["verde"][0]
	sfera.material_override = mat
	sfera.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_glob.add_child(sfera)
	var lumina := OmniLight3D.new()
	lumina.light_color = VrajaAtac.CULORI["verde"][1]
	lumina.light_energy = 0.0
	lumina.omni_range = 4.0
	_glob.add_child(lumina)
	sfera.scale = Vector3.ONE * 0.05
	var t := _glob.create_tween().set_parallel().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.tween_property(sfera, "scale", Vector3.ONE, 0.4)
	t.tween_property(lumina, "light_energy", 2.2, 0.4)
	Sunet.reda_la(SUNET_INCARCA, _glob.global_position, Sunet.VOLUM_EFECTE, 0.05, 1.25)


## Zvâcnește brațul înainte și dă drumul vrăjii; întoarce vraja (await vraja.lovit).
func trage_vraja(in_ce: Vector3) -> VrajaAtac:
	var de_la := palma(_ucigasa)
	_brat_sus = -1.35
	if is_instance_valid(_glob):
		_glob.queue_free()
	return VrajaAtac.trage(self, de_la, in_ce, "verde", 0.55, 0.22, 0.0, false)


## Lasă brațul jos și râde, întoarsă spre `cine` (tu).
func rade(cine: Vector3) -> void:
	_victima = cine
	_brat_sus = 0.0
	_rade = 1.9
	Sunet.reda_la(SUNET_RAS, capul(_ucigasa), Sunet.VOLUM_EFECTE, 0.0, 1.6)


## Gata: se întoarce la povești, ca și cum nimic.
func linisteste() -> void:
	_ultima_ucigasa = _ucigasa
	_ucigasa = -1
	_pana_la_schimbare = 0.0


func _process(delta: float) -> void:
	if _vrajitoare.is_empty():
		return
	_timp += delta
	_pana_la_schimbare -= delta
	_rade = maxf(_rade - delta, 0.0)
	if _pana_la_schimbare <= 0.0:
		var alta := randi() % _vrajitoare.size()
		if alta == _vorbeste and _vrajitoare.size() > 1:
			alta = (alta + 1) % _vrajitoare.size()
		_vorbeste = alta
		_pana_la_schimbare = randf_range(replica_minima, replica_maxima)
	var jucator := get_tree().get_first_node_in_group("jucator") as Node3D
	for i in _vrajitoare.size():
		_anima(i, delta, jucator)
	# vorbele: bipuri scurte, în rafale, cu pauze între cuvinte
	if _ucigasa >= 0:
		return
	_pana_la_bip -= delta
	if _pana_la_bip <= 0.0:
		var v := _vrajitoare[_vorbeste]
		var cap: Node3D = v.get_node("Model/Cap")
		Sunet.reda_la(VOCE, cap.global_position, volum_voce, 0.0, _voci[_vorbeste] * randf_range(0.92, 1.08))
		_pana_la_bip = randf_range(0.08, 0.13) if randf() > 0.12 else randf_range(0.3, 0.55)


func _anima(i: int, delta: float, jucator: Node3D) -> void:
	var v := _vrajitoare[i]
	var model: Node3D = v.get_node("Model")
	var cap: Node3D = model.get_node("Cap")
	var brat := model.get_node_or_null("BratDrept") as Node3D
	var pocal := model.get_node_or_null("BratStang") as Node3D
	var t := _timp + i * 1.7
	var in_scena := _ucigasa >= 0
	var omoara := i == _ucigasa
	var vorbeste := i == _vorbeste and not in_scena
	# se legănă ușor de pe un picior pe altul
	var a: Dictionary = _arcuri[i]
	# cea care omoară se întoarce toată spre el, repede; cealaltă doar pe jumătate, să vadă
	var spre_el := atan2(_victima.x - v.global_position.x, _victima.z - v.global_position.z)
	var unde := _baza[i]
	if in_scena:
		unde += angle_difference(unde, spre_el) * (1.0 if omoara else 0.45)
	v.rotation.y = (a.rotire as Miscare.Arc).spre_unghi(unde, delta, 11.0 if omoara else 5.0)
	var vorba := (a.vorba as Miscare.Arc).spre(1.0 if vorbeste else 0.0, delta, 4.0)
	var c := a.cap as Miscare.ArcV
	model.rotation = Vector3(Miscare.leagan(t, i + 2.0) * 0.008 + vorba * 0.02,
		(a.umeri as Miscare.Arc).spre(c.x.y * 0.14, delta, 4.0), sin(t * 0.9) * 0.015)
	model.scale.y = 1.0 + sin(t * 1.9) * 0.006
	# la cine se uită: la cea care vorbește (cea care vorbește se uită prin grup), uneori la tine
	var tinta: Vector3 = _vrajitoare[_vorbeste].get_node("Model/Cap").global_position
	if vorbeste:
		var alta := _vrajitoare[(i + 1 + int(t * 0.3) % maxi(_vrajitoare.size() - 1, 1)) % _vrajitoare.size()]
		tinta = alta.get_node("Model/Cap").global_position
	if in_scena:
		tinta = _victima
	elif jucator and v.global_position.distance_to(jucator.global_position) < distanta_privire and sin(t * 0.7) > 0.2:
		tinta = jucator.global_position + Vector3.UP * 1.5
	var local := v.to_local(tinta)
	var unghi := clampf(atan2(local.x, local.z), -1.1, 1.1)
	# dă din cap cât vorbește; celelalte aprobă din când în când
	var dat_din_cap := lerpf(maxf(sin(t * 1.3), 0.0) * maxf(sin(t * 1.3), 0.0) * 0.06, sin(t * 5.0) * 0.045 + sin(t * 3.1) * 0.03, vorba)
	if in_scena:
		dat_din_cap = -0.12 * signf(_rade) + sin(_rade * 24.0) * 0.07 * minf(_rade, 1.0)
	var sus := 0.0
	if pocal:
		_sorb[i] = maxf(_sorb[i], 1.0) if in_scena else _sorb[i] - delta
		if _sorb[i] < 0.0:
			sus = 1.0
			if _sorb[i] < -1.6:
				_sorb[i] = randf_range(6.0, 14.0)
		sus = (a.pocal as Miscare.Arc).spre(sus, delta, 5.0)
		pocal.rotation.x = -0.9 * sus + sin(t * 1.9) * 0.012
	c.spre(Vector3(dat_din_cap - sus * 0.12, unghi + Miscare.leagan(t, i + 5.0) * 0.03, -unghi * 0.08 + Miscare.leagan(t, i + 9.0) * 0.04), delta, 6.5)
	cap.rotation = c.x
	if brat and omoara:
		brat.rotation = (a.brat as Miscare.ArcV).spre(Vector3(_brat_sus, 0.0, 0.0), delta, 26.0 if _brat_sus > -2.0 and _brat_sus < 0.0 else 11.0)
	elif brat:
		var gest := Vector3(-0.55 - 0.25 * sin(t * 3.1), 0.0, -0.25 - 0.15 * sin(t * 2.3 + 1.0)) * vorba
		brat.rotation = (a.brat as Miscare.ArcV).spre(gest, delta, 9.0) + Vector3(sin(t * 1.9 + 0.5) * 0.012, 0.0, Miscare.leagan(t, i + 1.0) * 0.012)
