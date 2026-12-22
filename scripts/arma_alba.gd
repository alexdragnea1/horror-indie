class_name ArmaAlba
extends Arma
## Baza armelor albe (Cutit, Katana, SabieBlestemata, Gauntlet, Furca). Mecanismul a fost făcut întâi pentru sabia
## blestemată (owner 14.12), apoi mutat aici pentru toate (22.12, „animații la fel de șmechere”):
##  - `lovituri` = combo-ul: fiecare click e următoarea; după `timp_combo` secunde de pauză o ia de la prima;
##  - lovitura merge pe curbe (anticipare → tăietură → continuare → revenire), lama lasă o dâră de lumină, camera se
##    apleacă pe direcția ei, iar când atingi ceva jocul îngheață o clipă (`hit_stop`);
##  - click-ul dat puțin prea devreme e ținut minte (`FEREASTRA_CLICK`).
## Cadența („gata” din fiecare lovitură) și damage-ul sunt ale armei, nu ale animației.

## Până unde ajunge (metri, din ochi) și cât de lată e tăietura (radiani, de o parte și de alta a privirii; 0 = o rază).
@export var bataie := 2.0
@export var latime := 0.0
## În cât timp după o lovitură trebuie să dai click ca să continui combo-ul.
@export var timp_combo := 0.7
## Cât îngheață jocul când lovești ceva (secunde reale).
@export var hit_stop := 0.045

var lovituri: Array = []
var sunete_atac: Array[AudioStream] = []
var volum_atac := -1.0
var inaltime_atac := 1.0
var sunet_carne: AudioStream = preload("res://sunete/cutit_carne.ogg")
var sunet_perete: AudioStream = preload("res://sunete/cutit_perete.ogg")
var culoare_scantei := Color(1.0, 0.85, 0.5)
## Un perete contează doar mai aproape de atât din `bataie`.
var bataie_perete := 1.0
## Cât de tare împinge cadavrele și obiectele.
var impuls := 10.0
## Dâra: capetele lamei (în coordonatele modelului), culorile, cât de tare se vede și cât trăiește (secunde).
var lama_de_la := Vector3(0, 0, -0.1)
var lama_la := Vector3(0, 0, -0.9)
var culoare_urma := Color(0.55, 0.72, 0.8)
var culoare_urma_alb := Color(0.95, 1.0, 1.0)
var urma_tarie := 0.7
var urma_viata := 0.1

var _pas_combo := 0
var _gata_la := 0.0
var _fov_initial := 70.0


func _pregateste() -> void:
	_fov_initial = _camera.fov


func _actualizeaza(delta: float) -> void:
	# cât lovești, lama se aprinde (scade singur spre 0)
	_aprins = maxf(_aprins - delta * 3.0, 0.0)
	if _pas_combo != 0 and Time.get_ticks_msec() / 1000.0 > _gata_la + timp_combo:
		_pas_combo = 0
	# animația loviturii (cu timpul jocului: hit-stop-ul o îngheață și pe ea) și dâra lamei
	_ruleaza_animatia(delta)
	_actualizeaza_urma(delta)
	# click dat în timpul loviturii: lovitura următoare pornește cum se poate
	if _click_tinut and gata <= 0.0:
		_click_tinut = false
		if poate_trage():
			_trage()


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed("trage"):
		_vezi_tasta_r(event)
	elif poate_trage():
		_trage()
	elif visible and _jos < 0.05 and gata > 0.0 and gata <= FEREASTRA_CLICK and Stare.in_mana == id:
		_click_tinut = true  # (buffer de input: combo-ul curge fără să pierzi click-uri)


func _trage() -> void:
	var pas := _pas_combo % lovituri.size()
	_pas_combo = (pas + 1) % lovituri.size()
	_porneste_lovitura(lovituri[pas])


## Lovitura propriu-zisă: raze pe lățimea ei; primul „viu” atins o primește (o singură țintă), altfel peretele.
func _loveste() -> bool:
	var de_la := _camera.global_position
	var privire := -_camera.global_basis.z
	var perete := {}
	for unghi: float in ([0.0, -latime, latime] if latime > 0.0 else [0.0]):
		var directie := privire.rotated(Vector3.UP, unghi)
		var cerere := PhysicsRayQueryParameters3D.create(de_la, de_la + directie * bataie, 1 | Ragdoll.STRAT)
		cerere.exclude = [_jucator.get_rid()]
		var lovit := get_world_3d().direct_space_state.intersect_ray(cerere)
		if lovit.is_empty():
			continue
		var tinta: Object = lovit.collider
		if tinta.has_method("lovit_de"):
			tinta.lovit_de(id, directie, lovit.position)
		elif tinta.has_method("impuscat"):
			tinta.impuscat(directie, lovit.position)
		elif tinta is RigidBody3D:
			(tinta as RigidBody3D).apply_impulse(directie * impuls, lovit.position - (tinta as RigidBody3D).global_position)
		else:
			if perete.is_empty() and de_la.distance_to(lovit.position) <= bataie * bataie_perete:
				perete = lovit
			continue
		_impact(lovit.position, lovit.normal, true)
		return true
	if not perete.is_empty():
		_impact(perete.position, perete.normal, false)
		return true
	return false


## Ai atins ceva: sunetul, scânteile, arma sare înapoi în mână, camera se zguduie, jocul îngheață o clipă.
func _impact(punct: Vector3, normala: Vector3, viu: bool) -> void:
	Sunet.reda_la(sunet_carne if viu else sunet_perete, punct, Sunet.VOLUM_EFECTE - (0.0 if viu else 2.0), 0.1)
	if not viu:
		_scantei(punct, normala, 12, culoare_scantei)
		_praf(punct, normala)
	_izbeste(Vector3(0, 0.3, 1.6), Vector3(3.0, 0, randf_range(-3.0, 3.0)))
	Zguduire.porneste(_camera, 0.011 if viu else 0.007, 0.16)
	if viu:
		_ingheata()


## Hit-stop: jocul aproape se oprește o clipă (timp real), apoi merge mai departe.
func _ingheata(cat := 1.0) -> void:
	if Engine.time_scale < 1.0:
		return
	Engine.time_scale = 0.05
	# legat de Engine, nu de armă: dacă arma dispare între timp (altă scenă), timpul tot revine
	get_tree().create_timer(hit_stop * cat, true, false, true).timeout.connect(Engine.set_time_scale.bind(1.0))


# ---------------------------------------------------------------- animația loviturilor

## O lovitură = chei de animație (timp, poziție și rotație peste poza de repaus, cum se ajunge la ea: „out” încetinește
## spre cheie, „in” accelerează, „inout” amândouă) și evenimente (când pornește dâra, când lovește, sunetul, camera).
## Pozițiile trec printr-o curbă Catmull-Rom, rotațiile prin quaternioni (spherical_cubic_interpolate), deci lama
## merge pe arc, fără colțuri. Prima cheie e mereu poza din care pornește (și din mijlocul altei lovituri).
##   ochi: anticipare (o tragi înapoi) → tăietura (foarte repede) → continuarea (trece de țintă și încetinește) → revine
## Cât înainte să se termine lovitura poți da deja click pentru următoarea (buffer).
const FEREASTRA_CLICK := 0.25
## Dâra lamei: câte probe iau pe cadru (din animație, între cadre).
const URMA_PROBE := 5

var _chei: Array = []        # [timp, poz, quaternion, ease]
var _t_anim := -1.0          # -1 = nicio lovitură
var _evenimente: Array = []  # [timp, Callable]
var _click_tinut := false
var _aprins := 0.0
var _urma: MeshInstance3D
var _urma_mesh: ImmediateMesh
var _urma_activa := false
var _probe: Array = []       # [vârsta, baza (camera), mijloc, vârf]
var _t_urma := 0.0           # ultima clipă din animație din care am luat probe


func _porneste_lovitura(l: Dictionary) -> void:
	_opreste_gest()
	gata = l.gata
	_gata_la = Time.get_ticks_msec() / 1000.0 + l.combo
	# prima cheie: poza de acum (dacă tai din mijlocul altei lovituri, continuă de acolo, fără salt)
	_chei = [[0.0, anim_poz, Quaternion.from_euler(rotatie + anim_rot), "lin"]]
	for k: Array in l.chei:
		_chei.append([k[0], k[1], Quaternion.from_euler(rotatie + k[2]).normalized(), k[3]])
	# quaternionii vecini pe aceeași emisferă (altfel interpolarea o ia pe drumul lung, cu o rotire în plus)
	for i in range(1, _chei.size()):
		if (_chei[i - 1][2] as Quaternion).dot(_chei[i][2]) < 0.0:
			_chei[i][2] = -(_chei[i][2] as Quaternion)
	_t_anim = 0.0
	_t_urma = 0.0
	_urma_activa = false  # (lovitura întreruptă nu mai apucă să-și oprească dâra)
	_evenimente.clear()
	var sunet: Array = l.sunet
	_evenimente.append([sunet[0], func() -> void: Sunet.reda(sunete_atac[sunet[1]], Sunet.VOLUM_EFECTE + volum_atac, 0.08, &"Efecte", inaltime_atac)])
	var urma: Array = l.urma
	_evenimente.append([urma[0], func() -> void:
		_urma_activa = true
		_aprins = 1.0])
	_evenimente.append([urma[1], func() -> void: _urma_activa = false])
	var cam: Array = l.camera
	_evenimente.append([cam[0], _impinge_camera.bind(cam[1], cam[2])])
	if l.has("cheama"):
		_evenimente.append([l.cheama[0], Callable(self, l.cheama[1])])
	if l.has("loveste"):
		_evenimente.append([l.loveste, _loveste])


func _ruleaza_animatia(delta: float) -> void:
	if _t_anim < 0.0:
		return
	_t_anim += delta
	var i := 0
	while i < _evenimente.size():
		if _t_anim >= _evenimente[i][0]:
			var e: Callable = _evenimente[i][1]
			_evenimente.remove_at(i)
			e.call()
		else:
			i += 1
	var sfarsit: float = _chei[-1][0]
	if _t_anim >= sfarsit:
		anim_poz = Vector3.ZERO
		anim_rot = Vector3.ZERO
		_t_anim = -1.0
		_urma_activa = false
		return
	var p := _poza_la(_t_anim)
	anim_poz = p[0]
	anim_rot = (p[1] as Quaternion).get_euler() - rotatie


## Poza (poziția peste repaus, rotația întreagă ca quaternion) la clipa `t` a loviturii.
func _poza_la(t: float) -> Array:
	var n := _chei.size()
	var i := 0
	while i < n - 2 and t >= _chei[i + 1][0]:
		i += 1
	var a: Array = _chei[i]
	var b: Array = _chei[i + 1]
	var u := clampf((t - a[0]) / maxf(b[0] - a[0], 0.0001), 0.0, 1.0)
	match b[3]:
		"in":
			u = u * u
		"out":
			u = 1.0 - pow(1.0 - u, 3.0)
		"inout":
			u = u * u * (3.0 - 2.0 * u)
	var pre: Array = _chei[maxi(i - 1, 0)]
	var post: Array = _chei[mini(i + 2, n - 1)]
	var poz := (a[1] as Vector3).cubic_interpolate(b[1], pre[1], post[1], u)
	var q := (a[2] as Quaternion).spherical_cubic_interpolate(b[2], pre[2], post[2], u).normalized()
	return [poz, q]


## Capul se apleacă puțin pe direcția tăieturii și FOV-ul se strânge, apoi revin (senzația de „greutate”).
func _impinge_camera(aplecare: float, fov: float) -> void:
	var t := create_tween().set_trans(Tween.TRANS_SINE)
	t.tween_property(_camera, "fov", _fov_initial - fov, 0.07).set_ease(Tween.EASE_OUT)
	t.parallel().tween_property(_cap, "rotation:z", aplecare, 0.1).set_ease(Tween.EASE_OUT)
	t.tween_property(_camera, "fov", _fov_initial, 0.4).set_ease(Tween.EASE_IN_OUT)
	t.parallel().tween_property(_cap, "rotation:z", 0.0, 0.45).set_ease(Tween.EASE_IN_OUT)
	_tresare_privirea(-absf(aplecare) * 0.2 - 0.006, 0.2)


## Privirea „tresare” în jos cu `cat` radiani și revine în `durata` (doar diferența: mouse-ul merge mai departe).
func _tresare_privirea(cat: float, durata: float) -> void:
	var pus := [0.0]
	var t := create_tween()
	var pas := func(v: float) -> void:
		var tinta := cat * sin(v * PI) * (1.0 - v * 0.3)
		_cap.rotation.x = clampf(_cap.rotation.x + tinta - pus[0], deg_to_rad(-85), deg_to_rad(85))
		pus[0] = tinta
	t.tween_method(pas, 0.0, 1.0, durata)


# ---------------------------------------------------------------- dâra lamei

## Panglica de lumină care rămâne în urma lamei cât tai: în coordonatele camerei (merge cu privirea, ca sabia), din probe
## luate din animație între cadre (URMA_PROBE pe cadru), deci netedă și la tăieturile cele mai repezi. Doar pe partea
## dinspre vârf a lamei (o panglică, nu o foaie): transparentă spre mânere, aproape albă la vârf, se stinge spre coadă.
func _fa_urma() -> void:
	_urma_mesh = ImmediateMesh.new()
	_urma = MeshInstance3D.new()
	_urma.mesh = _urma_mesh
	_urma.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.disable_fog = true
	mat.no_depth_test = true
	mat.render_priority = 10
	_urma.material_override = mat
	_camera.add_child(_urma)


func _actualizeaza_urma(delta: float) -> void:
	if _urma == null:
		_fa_urma()
	for p in _probe:
		p[0] += delta
	while not _probe.is_empty() and _probe[0][0] > urma_viata:
		_probe.pop_front()
	if _urma_activa and _t_anim >= 0.0:
		var de_la := maxf(_t_urma, _t_anim - delta)
		for s in URMA_PROBE:
			var tt := lerpf(de_la, _t_anim, float(s + 1) / URMA_PROBE)
			_probe.append([_t_anim - tt] + _lama_la(tt))
		_t_urma = _t_anim
	_urma_mesh.clear_surfaces()
	if _probe.size() < 2:
		return
	_urma_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in _probe.size() - 1:
		var a: Array = _probe[i]
		var b: Array = _probe[i + 1]
		var fa: float = pow(1.0 - a[0] / urma_viata, 2.0)
		var fb: float = pow(1.0 - b[0] / urma_viata, 2.0)
		# două benzi: de la 62 % din lamă la 88 % (se aprinde treptat) și de acolo la vârf (marginea albă)
		_banda(a[1], a[2], b[1], b[2], Color(culoare_urma, 0.0), Color(culoare_urma, urma_tarie * 0.5 * fa), Color(culoare_urma, urma_tarie * 0.5 * fb), Color(culoare_urma, 0.0))
		_banda(a[2], a[3], b[2], b[3], Color(culoare_urma, urma_tarie * 0.5 * fa), Color(culoare_urma_alb, urma_tarie * 0.9 * fa), Color(culoare_urma_alb, urma_tarie * 0.9 * fb), Color(culoare_urma, urma_tarie * 0.5 * fb))
	_urma_mesh.surface_end()


func _banda(a0: Vector3, a1: Vector3, b0: Vector3, b1: Vector3, ca0: Color, ca1: Color, cb1: Color, cb0: Color) -> void:
	for v: Array in [[a0, ca0], [a1, ca1], [b1, cb1], [a0, ca0], [b1, cb1], [b0, cb0]]:
		_urma_mesh.surface_set_color(v[1])
		_urma_mesh.surface_add_vertex(v[0])


## Garda, mijlocul și vârful lamei în coordonatele camerei, la clipa `t` a animației (poza de repaus + animația +
## balansul de acum; respirația și mersul sunt prea mici ca să conteze).
func _lama_la(t: float) -> Array:
	var p := _poza_la(t)
	var tr := Transform3D(Basis((p[1] as Quaternion)), pozitie + (p[0] as Vector3) + _balans) * _model.transform
	return [tr * lama_de_la.lerp(lama_la, 0.62), tr * lama_de_la.lerp(lama_la, 0.88), tr * lama_la]
