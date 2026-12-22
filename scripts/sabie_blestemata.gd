class_name SabieBlestemata
extends ArmaAlba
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
## Izbitura (a treia lovitură): raza undei de foc și cât de departe în față cade.
@export var raza_izbitura := 3.2
@export var departe_izbitura := 1.9

static var _mat_rune: StandardMaterial3D

var _foc: CPUParticles3D
var _lumina_verde: OmniLight3D
var _aura: AudioStreamPlayer


func _init() -> void:
	id = ID
	scena = preload("res://models/sabie_blestemata.glb")
	pozitie = Vector3(0.27, -0.36, -0.56)
	rotatie = Vector3(0.88, 0.38, 0.3)
	pozitie_jos = Vector3(0.3, -0.85, -0.3)
	bataie = 3.2
	latime = 0.4
	hit_stop = 0.07
	timp_combo = 1.0
	lama_de_la = LAMA_DE_LA
	lama_la = LAMA_LA
	culoare_urma = VERDE
	culoare_urma_alb = VERDE_ALB
	lovituri = [LOVITURA_DIAGONALA, LOVITURA_LATERALA, LOVITURA_IZBITURA]
	sunete_atac.assign(SUNETE_ATAC)
	omega = 17.0
	pivot = Vector3(0, 0, 0.02)
	inaltime_gest = 0.7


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
	super()
	aprinde_rune(_model)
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
	super(delta)
	var la_vedere := Stare.in_mana == id and _jos < 0.99
	_foc.emitting = la_vedere
	# lumina și runele pulsează (bătăile unei inimi), și se aprind tare cât lovești
	var puls := 0.75 + 0.25 * sin(_timp * 3.1) + 0.12 * sin(_timp * 11.0)
	_lumina_verde.light_energy = ((0.9 * puls + 3.0 * _aprins) if la_vedere else 0.0)
	if Stare.in_mana == id:
		material_rune().albedo_color = VERDE * (0.8 + 0.35 * puls + 0.9 * _aprins)
	if la_vedere and not _aura.playing:
		_aura.play()
	elif not la_vedere and _aura.playing:
		_aura.stop()


# ---------------------------------------------------------------- loviturile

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
	"sunet": [0.27, 2], "urma": [0.3, 0.4], "cheama": [0.385, "_trantit"], "camera": [0.33, 0.0, 10.0],
}


## O scoți: vine dintr-o parte, mătură aerul cu focul după ea și se oprește cu lama în sus, aprinsă.
func _scoate() -> void:
	var t := _gest_nou()
	g_poz = Vector3(-0.42, -0.12, 0.1)
	g_rot = Vector3(-1.5, 1.2, 1.1)
	t.tween_callback(func() -> void:
		_aprins = 1.0
		_suna(SUNETE_ATAC[0], -3.0, 0.85))
	t.tween_property(self, "g_poz", Vector3(0.06, 0.12, -0.05), 0.24).set_ease(Tween.EASE_OUT)
	t.parallel().tween_property(self, "g_rot", Vector3(0.25, -0.35, -0.3), 0.24).set_ease(Tween.EASE_OUT)
	t.tween_callback(func() -> void: _aprins = 1.0)
	_poza(t, Vector3.ZERO, Vector3.ZERO, 0.3)


## R: o învârți o dată pe lângă tine (focul face un cerc) și o ridici, cu runele arzând.
func _tasta_r() -> void:
	var t := _gest_nou()
	_poza(t, Vector3(0.04, 0.06, 0.02), Vector3(-0.5, -0.2, 0.0), 0.14)
	t.tween_callback(func() -> void: _aprins = 1.0)
	_invarte(t, -1.0, 0.5)
	_poza(t, Vector3(-0.2, 0.14, -0.05), Vector3(0.45, 0.0, -0.45), 0.24)
	t.tween_callback(func() -> void:
		_aprins = 1.0
		_suna(SUNETE_ATAC[1], -6.0, 0.7)
		Zguduire.porneste(_camera, 0.006, 0.3))
	t.tween_interval(0.45)
	_poza(t, Vector3.ZERO, Vector3.ZERO, 0.32)


## Tăietura propriu-zisă: raze pe lățimea ei (de la stânga la dreapta privirii); fiecare țintă o singură dată.
func _loveste() -> bool:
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
	return lovit_ceva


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
	_tresare_privirea(-0.05, 0.32)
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
