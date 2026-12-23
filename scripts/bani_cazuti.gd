class_name BaniCazuti
extends Node3D
## Banii care sar dintr-un trecător omorât (owner 23.12): bancnote care țâșnesc în sus, plutesc legănându-se și se așază pe
## jos. Prima (sau teancul, de la $100) devine un obiect adevărat, „[E] Pick up cash ($37.00)”, cu toată suma; când îl iei,
## restul bancnotelor zboară spre tine. Suma intră în `Stare.aruncate` din prima clipă: dacă pleci sau închizi jocul, banii
## te așteaptă tot acolo.
##   BaniCazuti.arunca(self, piept, loc_pe_jos, centi)

const MODEL := preload("res://models/bancnota.glb")
const SCRIPT_MODEL := preload("res://scripts/model_ps2.gd")
const MATERIAL := preload("res://shaders/material_model.tres")
const SUNET := preload("res://sunete/bancnota.ogg")
const MARIME := 1.3
const URCA := 0.45

var _bucati: Array[Dictionary] = []
var _timp := 0.0
var _cheie := ""
var _centi := 0
var _pus := false
var _lumina: OmniLight3D


static func arunca(nod: Node, de_la: Vector3, pe_jos: Vector3, centi: int) -> BaniCazuti:
	var b := BaniCazuti.new()
	nod.get_tree().current_scene.add_child(b)
	b._porneste(de_la, pe_jos, centi)
	return b


func _porneste(de_la: Vector3, pe_jos: Vector3, centi: int) -> void:
	_centi = centi
	var unghi := randf() * TAU
	_cheie = Bani.ID
	var n := 2
	while Stare.aruncate.has(_cheie):
		_cheie = "%s_%d" % [Bani.ID, n]
		n += 1
	Stare.aruncate[_cheie] = {"id": Bani.ID, "scena": get_tree().current_scene.scene_file_path, "nume": Bani.nume(centi),
		"poz": [pe_jos.x, pe_jos.y, pe_jos.z], "unghi": unghi, "valoare": centi}
	Stare.schimbat.emit()
	for i in clampi(3 + centi / 1200, 3, 18):
		var m: Node3D
		if i == 0 and centi >= ObiecteLume.TEANC_DE_LA:
			m = (load(ObiecteLume.SCENA_TEANC) as PackedScene).instantiate() as Node3D
			m.scale = Vector3(MARIME, MARIME * clampf(0.3 + centi / 100.0 / 1500.0, 0.3, 3.5), MARIME)
		else:
			m = MODEL.instantiate() as Node3D
			m.set_script(SCRIPT_MODEL)
			m.set("material", MATERIAL)
			m.scale = Vector3.ONE * MARIME
		add_child(m)
		var la := pe_jos
		if i > 0:
			la = _podea(pe_jos, Vector3.FORWARD.rotated(Vector3.UP, i * 2.4) * randf_range(0.18, 0.75)) + Vector3.UP * (0.004 + i * 0.0015)
		_bucati.append({"nod": m, "de_la": de_la, "la": la, "sus": randf_range(0.45, 1.0) if i > 0 else 0.4,
			"cade": randf_range(0.9, 1.7) if i > 0 else 0.75, "faza": randf() * TAU, "unghi": unghi if i == 0 else randf() * TAU,
			"rostogol": Vector3(randf_range(-9, 9), 0.0, randf_range(-9, 9)) if i > 0 else Vector3(TAU, 0, 0), "gata": false})
	_misca()
	Sunet.reda_la(SUNET, de_la, Sunet.VOLUM_EFECTE, 0.1, 0.9)
	_lumina = OmniLight3D.new()
	_lumina.light_color = Color(1.0, 0.85, 0.5)
	_lumina.light_energy = 0.0
	_lumina.omni_range = 1.8
	add_child(_lumina)
	_lumina.global_position = pe_jos + Vector3.UP * 0.5
	create_tween().tween_property(_lumina, "light_energy", 0.7, 1.2)


## Locul de pe jos al unei bancnote; cu un zid sau o treaptă la mijloc rămâne lângă grămadă.
func _podea(centru: Vector3, abatere: Vector3) -> Vector3:
	var spatiu := get_world_3d().direct_space_state
	var sus := centru + Vector3.UP * 0.3
	var raza := PhysicsRayQueryParameters3D.create(sus, sus + abatere * 1.2, 1)
	if not spatiu.intersect_ray(raza).is_empty():
		abatere *= 0.15
	var p := centru + abatere
	var lovit := spatiu.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3.UP * 0.3, p + Vector3.DOWN * 0.6, 1))
	return Vector3(p.x, (lovit.position as Vector3).y, p.z) if not lovit.is_empty() else centru


func _process(delta: float) -> void:
	if _bucati.is_empty():
		return
	_timp += delta
	_misca()


func _misca() -> void:
	for b in _bucati:
		if b.gata:
			continue
		var nod: Node3D = b.nod
		var total: float = URCA + b.cade
		var k := clampf(_timp / total, 0.0, 1.0)
		var de_la: Vector3 = b.de_la
		var la: Vector3 = b.la
		var varf: float = de_la.y + b.sus
		var p := de_la.lerp(la, 1.0 - (1.0 - k) * (1.0 - k))
		var jos := clampf((_timp - URCA) / b.cade, 0.0, 1.0)
		if _timp < URCA:
			var u := _timp / URCA
			p.y = lerpf(de_la.y, varf, 1.0 - (1.0 - u) * (1.0 - u))
		else:
			# plutește: prinde viteză încet, apoi cade aproape la fel de repede
			p.y = lerpf(varf, la.y, jos * jos * (1.6 - 0.6 * jos))
		# se leagănă ca o frunză, tot mai puțin spre pământ
		var viu := 1.0 - Miscare.neted(clampf((k - 0.55) / 0.45, 0.0, 1.0))
		var f: float = b.faza + _timp * 6.0
		p += Vector3(sin(f), 0.0, cos(f * 0.8)) * 0.09 * viu * minf(_timp * 3.0, 1.0)
		nod.global_position = p
		var r: Vector3 = b.rostogol
		var stins := 1.0 - Miscare.neted(clampf(k * 1.05, 0.0, 1.0))
		nod.rotation = Vector3(r.x * stins + sin(f) * 0.5 * viu * (1.0 - stins), b.unghi + stins * 3.0, r.z * stins + cos(f) * 0.5 * viu * (1.0 - stins))
		if k >= 1.0:
			b.gata = true
			if nod == _bucati[0].nod:
				_pune_obiectul()


## Prima bucată a aterizat: în locul ei, exact la fel, obiectul pe care îl iei cu E.
func _pune_obiectul() -> void:
	if _pus or not Stare.aruncate.has(_cheie):
		return
	_pus = true
	(_bucati[0].nod as Node3D).hide()
	var o := ObiecteLume.pune_jos(get_tree().current_scene, _cheie, Stare.aruncate[_cheie])
	# bancnota e mică: o prinzi cu privirea și dacă te uiți la cele din jurul ei
	var forma := CollisionShape3D.new()
	var sfera := SphereShape3D.new()
	sfera.radius = 0.45
	forma.shape = sfera
	o.add_child(forma)
	o.folosit.connect(_luat)


func _luat() -> void:
	Stare._arata_mesaj("Picked up: " + Jetoane.bani(_centi))
	Sunet.reda(SUNET, Sunet.VOLUM_EFECTE, 0.05)
	var jucator := get_tree().get_first_node_in_group("jucator") as Node3D
	var t := create_tween().set_parallel()
	t.tween_property(_lumina, "light_energy", 0.0, 0.3)
	for i in range(1, _bucati.size()):
		var nod: Node3D = _bucati[i].nod
		_bucati[i].gata = true
		var de_la := nod.global_position
		var marime := nod.scale
		t.tween_method(func(k: float) -> void:
			if is_instance_valid(jucator):
				nod.global_position = de_la.lerp(jucator.global_position + Vector3.UP * 0.9, k) + Vector3.UP * 0.3 * sin(PI * k)
			nod.scale = marime * maxf(1.0 - k * k * 0.9, 0.05), 0.0, 1.0, 0.3 + 0.02 * i).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN).set_delay(0.015 * i)
	t.chain().tween_callback(queue_free)
