class_name SabieBlestemata
extends Arma
## Sabia blestemată din piatra din curtea barului URBAN (sabie_piatra.gd, owner 11.10). O ții în dreapta-jos, cu lama în
## sus; pe lamă arde mereu un foc verde (rămâne în urmă când o miști: dâră de foc), runele, ochii craniului și gema
## strălucesc și pulsează, o lumină verde slabă cade pe ce e în jur, iar focul se aude încet.
## Click = combo de trei lovituri „de film” (dacă mai dai click în `timp_combo` secunde după una, urmează următoarea):
##  1. tăietură în diagonală (din dreapta-sus în stânga-jos), 2. tăietură în lateral (din stânga în dreapta),
##  3. izbitura: o ridici peste cap și o trântești în pământ: unda de foc verde lovește tot ce e în `raza_izbitura`.
## Animația (owner 14.12: „mai mișto și mai smooth”): chei pe curbe (anticipare → tăietură → continuare → revenire,
## `_poza_la`), lama lasă o dâră de foc verde adevărată (`_urma`, din probe luate între cadre), click-ul dat în timpul
## loviturii e ținut minte (`_click_tinut`), lama se aprinde cât tai; camera se apleacă pe direcția tăieturii, FOV-ul „împinge”, iar
## când lovești ceva jocul îngheață o clipă (hit-stop). Damage: 600 pe lovitură la boși (`damage_sabie` în
## lupta_boss.gd); restul (oameni, vrăjitoare, obiecte) mor / se strică dintr-o lovitură, ca la celelalte arme.

const ID := "sabie_blestemata"
const NUME := "Cursed Sword"
const VERDE := Color(0.4, 1.0, 0.32)
const VERDE_ALB := Color(0.82, 1.0, 0.78)
const VERDE_INCHIS := Color(0.08, 0.3, 0.1)
const SUNETE_ATAC := [preload("res://sunete/sabie_atac_1.ogg"), preload("res://sunete/sabie_atac_2.ogg"),
	preload("res://sunete/sabie_atac_3.ogg")]
const SUNET_LOVIT := preload("res://sunete/sabie_lovit.ogg")
const SUNET_BUM := preload("res://sunete/sabie_bum.ogg")
const SUNET_AURA := preload("res://sunete/sabie_aura.ogg")
const SUNET_PERETE := preload("res://sunete/cutit_perete.ogg")
## Lama, în coordonatele modelului: de la gardă la vârf (spre -Z).
const LAMA_DE_LA := Vector3(0, 0, -0.14)
const LAMA_LA := Vector3(0, 0, -1.0)

## Cât ia un boss de la o lovitură (lupta_boss.gd o citește de aici, prin `damage_sabie`).
@export var damage := 600
## Până unde ajunge o tăietură (metri, din ochi) și cât de lată e (radiani, de o parte și de alta a privirii).
@export var bataie := 3.2
@export var latime := 0.4
## Izbitura (a treia lovitură): raza undei de foc și cât de departe în față cade.
@export var raza_izbitura := 3.2
@export var departe_izbitura := 1.9
## În cât timp după o lovitură trebuie să dai click ca să continui combo-ul (altfel o ia de la prima).
@export var timp_combo := 1.0
## Cât îngheață jocul când lovești ceva (secunde reale).
@export var hit_stop := 0.07

static var _mat_rune: StandardMaterial3D

var _pas_combo := 0
var _gata_la := 0.0
var _foc: CPUParticles3D
var _lumina_verde: OmniLight3D
var _aura: AudioStreamPlayer
var _fov_initial := 70.0


func _init() -> void:
	id = ID
	scena = preload("res://models/sabie_blestemata.glb")
	pozitie = Vector3(0.27, -0.36, -0.56)
	rotatie = Vector3(0.88, 0.38, 0.3)
	pozitie_jos = Vector3(0.3, -0.85, -0.3)


## Materialul care strălucește verde (runele, ochii craniului, gema): fără umbre, fără ceață.
static func material_rune() -> StandardMaterial3D:
	if _mat_rune == null:
		_mat_rune = StandardMaterial3D.new()
		_mat_rune.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_mat_rune.albedo_color = VERDE
		_mat_rune.disable_fog = true
	return _mat_rune


## Pune materialul verde pe piesa `Rune` a unui model al sabiei (în mână, în piatră, pe jos).
static func aprinde_rune(model: Node) -> void:
	var rune := model.find_child("Rune", true, false) as MeshInstance3D
	if rune:
		rune.material_override = material_rune()


func _pregateste() -> void:
	aprinde_rune(_model)
	_fov_initial = _camera.fov
	# focul verde de pe lamă: particule în lume (rămân în urmă când miști sabia = dâra de foc)
	_foc = foc_pe_lama(_model, 44, 0.38)
	# lumina verde slabă de pe lamă
	_lumina_verde = OmniLight3D.new()
	_lumina_verde.light_color = VERDE
	_lumina_verde.light_energy = 0.0
	_lumina_verde.omni_range = 3.0
	_lumina_verde.light_volumetric_fog_energy = 0.0
	_lumina_verde.position = (LAMA_DE_LA + LAMA_LA) / 2.0
	_model.add_child(_lumina_verde)
	_aura = AudioStreamPlayer.new()
	_aura.stream = SUNET_AURA
	_aura.volume_db = Sunet.VOLUM_EFECTE - 9.0
	_aura.bus = &"Efecte"
	add_child(_aura)


## Focul verde care arde pe o lamă (`model` = sabia; în mână, în piatră sau cât plutește): particule care urcă și se
## sting, în coordonatele lumii.
static func foc_pe_lama(model: Node3D, cate: int, viata: float) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * 0.04
	quad.material = Arma.material_particule(true, 0.35)
	p.mesh = quad
	p.amount = cate
	p.lifetime = viata
	p.local_coords = false
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(0.006, 0.02, (LAMA_DE_LA.z - LAMA_LA.z) / 2.0)
	p.position = (LAMA_DE_LA + LAMA_LA) / 2.0
	p.direction = Vector3.UP
	p.spread = 25.0
	p.initial_velocity_min = 0.05
	p.initial_velocity_max = 0.25
	p.gravity = Vector3(0, 2.2, 0)
	p.damping_min = 0.5
	p.damping_max = 1.0
	var curba := Curve.new()
	curba.add_point(Vector2(0.0, 0.5))
	curba.add_point(Vector2(0.25, 1.0))
	curba.add_point(Vector2(1.0, 0.0))
	p.scale_amount_curve = curba
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.35, 1.0])
	g.colors = PackedColorArray([Color(VERDE_ALB, 0.9), Color(VERDE, 0.75), Color(VERDE_INCHIS, 0.0)])
	p.color_ramp = g
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	model.add_child(p)
	return p


func _actualizeaza(delta: float) -> void:
	var la_vedere := Stare.in_mana == id and _jos < 0.99
	_foc.emitting = la_vedere
	# cât lovești, lama se aprinde (scade singur spre 0)
	_aprins = maxf(_aprins - delta * 3.0, 0.0)
	# lumina și runele pulsează (bătăile unei inimi), și se aprind tare cât lovești
	var puls := 0.75 + 0.25 * sin(_timp * 3.1) + 0.12 * sin(_timp * 11.0)
	_lumina_verde.light_energy = ((0.9 * puls + 3.0 * _aprins) if la_vedere else 0.0)
	if Stare.in_mana == id:
		material_rune().albedo_color = VERDE * (0.8 + 0.35 * puls + 0.9 * _aprins)
	if la_vedere and not _aura.playing:
		_aura.play()
	elif not la_vedere and _aura.playing:
		_aura.stop()
	if _pas_combo != 0 and Time.get_ticks_msec() / 1000.0 > _gata_la + timp_combo:
		_pas_combo = 0
	# animația loviturii (cu timpul jocului: hit-stop-ul o îngheață și pe ea) și dâra de foc a lamei
	_ruleaza_animatia(delta)
	_actualizeaza_urma(delta)
	# click dat în timpul loviturii: lovitura următoare pornește cum se poate
	if _click_tinut and gata <= 0.0:
		_click_tinut = false
		if poate_trage():
			_trage()


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed("trage"):
		return
	if poate_trage():
		_trage()
	elif visible and _jos < 0.05 and gata > 0.0 and gata <= FEREASTRA_CLICK and Stare.in_mana == id:
		_click_tinut = true  # (buffer de input: combo-ul curge fără să pierzi click-uri)


func _trage() -> void:
	var pas := _pas_combo
	_pas_combo = (_pas_combo + 1) % 3
	match pas:
		0:
			_porneste_lovitura(LOVITURA_DIAGONALA)
		1:
			_porneste_lovitura(LOVITURA_LATERALA)
		2:
			_porneste_lovitura(LOVITURA_IZBITURA)


# ---------------------------------------------------------------- animația loviturilor

## O lovitură = chei de animație (timp, poziție și rotație peste poza de repaus, cum se ajunge la ea: „out” încetinește
## spre cheie, „in” accelerează, „inout” amândouă) și evenimente (când pornește dâra, când lovește, sunetul, camera).
## Pozițiile trec printr-o curbă Catmull-Rom, rotațiile prin quaternioni (spherical_cubic_interpolate), deci lama
## merge pe arc, fără colțuri. Prima cheie e mereu poza din care pornește (și din mijlocul altei lovituri).
##   ochi: anticipare (o tragi înapoi) → tăietura (foarte repede) → continuarea (trece de țintă și încetinește) → revine
const LOVITURA_DIAGONALA := {
	"gata": 0.27, "combo": 0.24,
	"chei": [
		[0.13, Vector3(0.15, 0.23, 0.11), Vector3(0.5, -0.72, -0.66), "out"],
		[0.165, Vector3(-0.08, 0.06, -0.14), Vector3(-0.45, 0.2, 0.2), "in"],
		[0.205, Vector3(-0.42, -0.2, -0.16), Vector3(-1.45, 1.1, 1.0), "lin"],
		[0.31, Vector3(-0.5, -0.28, -0.11), Vector3(-1.62, 1.26, 1.1), "out"],
		[0.6, Vector3.ZERO, Vector3.ZERO, "inout"],
	],
	"sunet": [0.1, 0], "urma": [0.13, 0.3], "loveste": 0.18, "camera": [0.15, -0.07, 6.0],
}
const LOVITURA_LATERALA := {
	"gata": 0.26, "combo": 0.23,
	"chei": [
		[0.12, Vector3(-0.38, 0.08, 0.06), Vector3(-0.75, 1.08, 1.25), "out"],
		[0.158, Vector3(-0.06, 0.05, -0.25), Vector3(-0.8, 0.12, 1.3), "in"],
		[0.195, Vector3(0.26, 0.0, -0.16), Vector3(-0.85, -0.85, 1.35), "lin"],
		[0.3, Vector3(0.35, -0.04, -0.08), Vector3(-0.88, -1.08, 1.38), "out"],
		[0.6, Vector3.ZERO, Vector3.ZERO, "inout"],
	],
	"sunet": [0.09, 1], "urma": [0.12, 0.29], "loveste": 0.17, "camera": [0.14, 0.06, 6.0],
}
const LOVITURA_IZBITURA := {
	"gata": 0.88, "combo": 0.75,
	"chei": [
		[0.2, Vector3(-0.15, 0.25, 0.13), Vector3(0.78, -0.4, -0.28), "out"],
		[0.3, Vector3(-0.17, 0.29, 0.16), Vector3(0.9, -0.42, -0.3), "inout"],
		[0.345, Vector3(-0.19, 0.08, -0.22), Vector3(-0.6, -0.4, -0.28), "in"],
		[0.385, Vector3(-0.2, -0.26, -0.22), Vector3(-2.0, -0.4, -0.28), "lin"],
		[0.46, Vector3(-0.2, -0.2, -0.2), Vector3(-1.86, -0.4, -0.28), "out"],
		[0.62, Vector3(-0.19, -0.21, -0.19), Vector3(-1.88, -0.4, -0.28), "inout"],
		[0.98, Vector3.ZERO, Vector3.ZERO, "inout"],
	],
	"sunet": [0.27, 2], "urma": [0.3, 0.4], "trantit": 0.385, "camera": [0.33, 0.0, 10.0],
}
## Cât înainte să se termine lovitura poți da deja click pentru următoarea (buffer).
const FEREASTRA_CLICK := 0.25
## Dâra de foc: cât trăiește o bucată din ea (secunde) și câte probe iau pe cadru (din animație, între cadre).
const URMA_VIATA := 0.13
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
	_evenimente.append([sunet[0], func() -> void: Sunet.reda(SUNETE_ATAC[sunet[1]], Sunet.VOLUM_EFECTE - 1.0, 0.08)])
	var urma: Array = l.urma
	_evenimente.append([urma[0], func() -> void:
		_urma_activa = true
		_aprins = 1.0])
	_evenimente.append([urma[1], func() -> void: _urma_activa = false])
	var cam: Array = l.camera
	_evenimente.append([cam[0], _impinge_camera.bind(cam[1], cam[2])])
	if l.has("loveste"):
		_evenimente.append([l.loveste, _loveste])
	if l.has("trantit"):
		_evenimente.append([l.trantit, func() -> void:
			_trantit()
			_tresare_privirea(-0.05, 0.32)])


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


# ---------------------------------------------------------------- dâra de foc a lamei

## Panglica de foc care rămâne în urma lamei cât tai: în coordonatele camerei (merge cu privirea, ca sabia), din probe
## luate din animație între cadre (URMA_PROBE pe cadru), deci netedă și la tăieturile cele mai repezi. Doar pe partea
## dinspre vârf a lamei (o panglică, nu o foaie): transparentă spre mânere, alb-verde la vârf, se stinge spre coadă.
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
	while not _probe.is_empty() and _probe[0][0] > URMA_VIATA:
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
		var fa: float = pow(1.0 - a[0] / URMA_VIATA, 2.0)
		var fb: float = pow(1.0 - b[0] / URMA_VIATA, 2.0)
		# două benzi: de la 62 % din lamă la 88 % (se aprinde treptat) și de acolo la vârf (marginea albă)
		_banda(a[1], a[2], b[1], b[2], Color(VERDE, 0.0), Color(VERDE, 0.5 * fa), Color(VERDE, 0.5 * fb), Color(VERDE, 0.0))
		_banda(a[2], a[3], b[2], b[3], Color(VERDE, 0.5 * fa), Color(VERDE_ALB, 0.9 * fa), Color(VERDE_ALB, 0.9 * fb), Color(VERDE, 0.5 * fb))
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
	return [tr * LAMA_DE_LA.lerp(LAMA_LA, 0.62), tr * LAMA_DE_LA.lerp(LAMA_LA, 0.88), tr * LAMA_LA]


## Tăietura propriu-zisă: raze pe lățimea ei (de la stânga la dreapta privirii); fiecare țintă o singură dată.
func _loveste() -> void:
	var de_la := _camera.global_position
	var privire := -_camera.global_basis.z
	var deja: Array = []
	var perete := {}
	var lovit_ceva := false
	for i in 7:
		var unghi := lerpf(-latime, latime, i / 6.0)
		var directie := privire.rotated(_camera.global_basis.y, unghi)
		var cerere := PhysicsRayQueryParameters3D.create(de_la, de_la + directie * bataie, 1 | Ragdoll.STRAT)
		cerere.exclude = [_jucator.get_rid()]
		var lovit := get_world_3d().direct_space_state.intersect_ray(cerere)
		if lovit.is_empty():
			continue
		var tinta: Object = lovit.collider
		if tinta in deja:
			continue
		deja.append(tinta)
		if _raneste(tinta, directie, lovit.position):
			lovit_ceva = true
			explozie_verde(self, lovit.position, 0.6)
			Sunet.reda_la(SUNET_LOVIT, lovit.position, Sunet.VOLUM_EFECTE, 0.1)
		elif perete.is_empty():
			perete = lovit
	if lovit_ceva:
		_ingheata()
		Zguduire.porneste(_camera, 0.02, 0.2)
	elif not perete.is_empty():
		Sunet.reda_la(SUNET_PERETE, perete.position, Sunet.VOLUM_EFECTE - 2.0, 0.1)
		explozie_verde(self, perete.position + perete.normal * 0.03, 0.3)


## Lovește `tinta` dacă se poate (boss, om, obiect, cadavru); întoarce true dacă a fost ceva „viu” sau mișcabil.
func _raneste(tinta: Object, directie: Vector3, punct: Vector3) -> bool:
	if tinta.has_method("lovit_de"):
		tinta.lovit_de(id, directie, punct)
	elif tinta.has_method("impuscat"):
		tinta.impuscat(directie, punct)
	elif tinta is RigidBody3D:
		(tinta as RigidBody3D).apply_impulse(directie * 14.0 + Vector3.UP * 4.0, punct - (tinta as RigidBody3D).global_position)
	else:
		return false
	return true


## Izbitura în pământ: unda de foc verde pe sol, coloana de flăcări, pietrele, lumina, zguduitura, și tot ce e în rază
## e lovit (o singură dată).
func _trantit() -> void:
	var fata := -_camera.global_basis.z
	fata.y = 0.0
	fata = fata.normalized() if fata.length() > 0.01 else -_jucator.global_basis.z
	var deasupra := _jucator.global_position + fata * departe_izbitura + Vector3.UP * 1.5
	var cerere := PhysicsRayQueryParameters3D.create(deasupra, deasupra + Vector3.DOWN * 4.0)
	cerere.exclude = [_jucator.get_rid()]
	var jos := get_world_3d().direct_space_state.intersect_ray(cerere)
	var punct: Vector3 = jos.position if not jos.is_empty() else _jucator.global_position + fata * departe_izbitura
	Sunet.reda(SUNET_BUM, Sunet.VOLUM_EFECTE, 0.05)
	Zguduire.porneste(_camera, 0.06, 0.55)
	unda_verde(self, punct, raza_izbitura)
	explozie_verde(self, punct + Vector3.UP * 0.1, 1.6)
	# tot ce e în rază
	var forma := SphereShape3D.new()
	forma.radius = raza_izbitura
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = forma
	q.transform = Transform3D(Basis(), punct + Vector3.UP * 0.8)
	q.collision_mask = 1 | Ragdoll.STRAT
	q.exclude = [_jucator.get_rid()]
	var deja: Array = []
	var lovit_ceva := false
	for r in get_world_3d().direct_space_state.intersect_shape(q, 64):
		var tinta: Object = r.collider
		if tinta in deja or tinta is StaticBody3D and not (tinta.has_method("lovit_de") or tinta.has_method("impuscat")):
			continue
		deja.append(tinta)
		var poz: Vector3 = (tinta as Node3D).global_position if tinta is Node3D else punct
		var directie := poz - punct
		directie.y = 0.0
		directie = directie.normalized() if directie.length() > 0.01 else fata
		if _raneste(tinta, directie, poz + Vector3.UP * 0.9):
			lovit_ceva = true
	if lovit_ceva:
		_ingheata(1.6)


## Hit-stop: jocul aproape se oprește o clipă (timp real), apoi merge mai departe.
func _ingheata(cat := 1.0) -> void:
	if Engine.time_scale < 1.0:
		return
	Engine.time_scale = 0.05
	# legat de Engine, nu de sabie: dacă sabia dispare între timp (altă scenă), timpul tot revine
	get_tree().create_timer(hit_stop * cat, true, false, true).timeout.connect(Engine.set_time_scale.bind(1.0))


## Explozie de foc verde în `punct` (lovitura în cineva, sabia smulsă din piatră): flăcări care țâșnesc în toate
## părțile, scântei, o lumină care se stinge. `marime` 1 = cât un om.
static func explozie_verde(nod: Node, punct: Vector3, marime := 1.0) -> void:
	var lume := nod.get_tree().current_scene
	var flacari := CPUParticles3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * 0.22 * marime
	quad.material = Arma.material_particule(true, 0.6)
	flacari.mesh = quad
	flacari.amount = int(26 * clampf(marime, 0.5, 2.0))
	flacari.lifetime = 0.55
	flacari.one_shot = true
	flacari.explosiveness = 0.95
	flacari.local_coords = false
	flacari.direction = Vector3.UP
	flacari.spread = 180.0
	flacari.initial_velocity_min = 1.0 * marime
	flacari.initial_velocity_max = 3.2 * marime
	flacari.damping_min = 3.0
	flacari.damping_max = 5.0
	flacari.gravity = Vector3(0, 2.5, 0)
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.3, 1.0])
	g.colors = PackedColorArray([Color(VERDE_ALB, 1.0), Color(VERDE, 0.85), Color(VERDE_INCHIS, 0.0)])
	flacari.color_ramp = g
	var curba := Curve.new()
	curba.add_point(Vector2(0.0, 0.6))
	curba.add_point(Vector2(0.3, 1.0))
	curba.add_point(Vector2(1.0, 0.1))
	flacari.scale_amount_curve = curba
	flacari.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	lume.add_child(flacari)
	flacari.global_position = punct
	flacari.emitting = true
	var scantei := CPUParticles3D.new()
	var q2 := QuadMesh.new()
	q2.size = Vector2.ONE * 0.035
	q2.material = Arma.material_particule(true)
	scantei.mesh = q2
	scantei.amount = int(18 * clampf(marime, 0.5, 2.0))
	scantei.lifetime = 0.7
	scantei.one_shot = true
	scantei.explosiveness = 1.0
	scantei.local_coords = false
	scantei.spread = 180.0
	scantei.initial_velocity_min = 3.0 * marime
	scantei.initial_velocity_max = 6.0 * marime
	scantei.gravity = Vector3(0, -6.0, 0)
	scantei.color = VERDE_ALB
	scantei.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	lume.add_child(scantei)
	scantei.global_position = punct
	scantei.emitting = true
	var lumina := OmniLight3D.new()
	lumina.light_color = VERDE
	lumina.light_energy = 4.0 * marime
	lumina.omni_range = 4.0 * marime
	lumina.light_volumetric_fog_energy = 0.0
	lume.add_child(lumina)
	lumina.global_position = punct + Vector3.UP * 0.2
	var t := lumina.create_tween()
	t.tween_property(lumina, "light_energy", 0.0, 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	nod.get_tree().create_timer(1.2, false).timeout.connect(func() -> void:
		for x: Node in [flacari, scantei, lumina]:
			if is_instance_valid(x):
				x.queue_free())


## Unda de foc verde care fuge pe pământ din `punct` până la `raza` (izbitura, piatra care crapă): un inel plat care
## crește și se stinge, cu flăcări care țâșnesc de pe marginea lui.
static func unda_verde(nod: Node, punct: Vector3, raza: float) -> void:
	var lume := nod.get_tree().current_scene
	var inel := MeshInstance3D.new()
	var tor := TorusMesh.new()
	tor.inner_radius = 0.88
	tor.outer_radius = 1.0
	tor.rings = 24
	tor.ring_segments = 4
	inel.mesh = tor
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.albedo_color = Color(VERDE, 0.85)
	mat.disable_fog = true
	inel.material_override = mat
	inel.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	lume.add_child(inel)
	inel.global_position = punct + Vector3.UP * 0.06
	inel.scale = Vector3(0.2, 0.15, 0.2)
	var t := inel.create_tween().set_parallel()
	t.tween_property(inel, "scale", Vector3(raza, 0.6, raza), 0.45).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	t.tween_property(mat, "albedo_color:a", 0.0, 0.5).set_delay(0.1)
	t.chain().tween_callback(inel.queue_free)
	# flăcările de pe margine: un cerc de particule care țâșnesc în sus și spre afară
	var foc := CPUParticles3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * 0.3
	quad.material = Arma.material_particule(true, 0.8)
	foc.mesh = quad
	foc.amount = 60
	foc.lifetime = 0.6
	foc.one_shot = true
	foc.explosiveness = 1.0
	foc.local_coords = false
	foc.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	foc.emission_ring_axis = Vector3.UP
	foc.emission_ring_radius = raza * 0.35
	foc.emission_ring_inner_radius = raza * 0.25
	foc.emission_ring_height = 0.05
	foc.direction = Vector3.UP
	foc.spread = 35.0
	foc.initial_velocity_min = 2.0
	foc.initial_velocity_max = 5.0
	foc.radial_accel_min = 6.0
	foc.radial_accel_max = 10.0
	foc.damping_min = 2.0
	foc.damping_max = 3.0
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.4, 1.0])
	g.colors = PackedColorArray([Color(VERDE_ALB, 1.0), Color(VERDE, 0.8), Color(VERDE_INCHIS, 0.0)])
	foc.color_ramp = g
	foc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	lume.add_child(foc)
	foc.global_position = punct + Vector3.UP * 0.1
	foc.emitting = true
	# pietrele și bulgării de pământ care sar
	var pietre := CPUParticles3D.new()
	var cub := BoxMesh.new()
	cub.size = Vector3.ONE * 0.07
	var mp := StandardMaterial3D.new()
	mp.albedo_color = Color("48313b")
	cub.material = mp
	pietre.mesh = cub
	pietre.amount = 16
	pietre.lifetime = 1.0
	pietre.one_shot = true
	pietre.explosiveness = 1.0
	pietre.local_coords = false
	pietre.direction = Vector3.UP
	pietre.spread = 45.0
	pietre.initial_velocity_min = 3.0
	pietre.initial_velocity_max = 6.0
	pietre.gravity = Vector3(0, -12.0, 0)
	pietre.angular_velocity_min = -400.0
	pietre.angular_velocity_max = 400.0
	pietre.scale_amount_min = 0.5
	pietre.scale_amount_max = 1.3
	lume.add_child(pietre)
	pietre.global_position = punct + Vector3.UP * 0.1
	pietre.emitting = true
	nod.get_tree().create_timer(1.6, false).timeout.connect(func() -> void:
		for x: Node in [foc, pietre]:
			if is_instance_valid(x):
				x.queue_free())
