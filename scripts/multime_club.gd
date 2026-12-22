class_name MultimeClub
extends Node3D
## Oamenii din club (club.tscn, owner 22.12): dansează pe bătaia muzicii (`MuzicaClub.bataie`), fiecare în felul lui; cât
## ține lupta se întorc spre ring și sar; DJ-ul, barmanul și paznicii stau la locul lor. Puși din cod (`LOCURI`), mereu
## la fel (`saminta`). Au coliziune (un cilindru) și tresar când îi lovești; nu mor.

const MODELE := [preload("res://models/club_om_1.glb"), preload("res://models/club_om_2.glb"), preload("res://models/club_om_3.glb"),
	preload("res://models/club_om_4.glb"), preload("res://models/club_om_5.glb")]
const DJ := preload("res://models/club_dj.glb")
const PAZNIC := preload("res://models/club_paznic.glb")
const BARMAN := preload("res://models/barman_urban.glb")
const SCRIPT_MODEL := preload("res://scripts/model_ps2.gd")
const MATERIAL := preload("res://shaders/material_model.tres")
const SUNET_CARNE := preload("res://sunete/cutit_carne.ogg")
const RING := Vector3(0.0, 0.0, -4.5)
const SCENA := Vector3(0.0, 1.0, -14.0)
const BALCON := 4.2
## Unde dansează: între ring și DJ, pe lângă ring (drumul de lângă scări rămâne liber), în fața barului, pe balcon.
const LOCURI := [
	Vector3(-7.4, 0, -10.6), Vector3(-5.8, 0, -11.6), Vector3(-4.3, 0, -10.3), Vector3(-2.9, 0, -11.5), Vector3(-1.2, 0, -10.4),
	Vector3(0.5, 0, -11.4), Vector3(1.9, 0, -10.3), Vector3(3.5, 0, -11.3), Vector3(5.0, 0, -10.4), Vector3(6.5, 0, -11.5), Vector3(7.7, 0, -10.2),
	Vector3(-5.7, 0, -8.6), Vector3(-6.4, 0, -7.0), Vector3(-5.6, 0, -5.4), Vector3(-6.5, 0, -3.7), Vector3(-5.7, 0, -1.9),
	Vector3(5.8, 0, -8.4), Vector3(6.4, 0, -6.6), Vector3(5.6, 0, -5.0), Vector3(6.5, 0, -3.4), Vector3(5.7, 0, -1.6),
	Vector3(-3.6, 0, 1.3), Vector3(-4.9, 0, 2.3), Vector3(3.7, 0, 1.4), Vector3(4.9, 0, 2.5), Vector3(-2.6, 0, 5.4), Vector3(2.7, 0, 5.5),
	Vector3(-3.0, BALCON, 3.75), Vector3(3.9, BALCON, 3.8), Vector3(-7.1, BALCON, 4.3), Vector3(6.1, BALCON, 4.4)]

@export var muzica: MuzicaClub
@export var saminta := 5

## "club" = dansează; "lupta" = se uită la ring; "urale" = sar toți.
var mod := "club"
var _oameni: Array[Om] = []


## Corpul de care te lovești; la glonț / cuțit omul tresare.
class CorpOm extends StaticBody3D:
	var om: Om

	func impuscat(directie: Vector3, punct := Vector3.ZERO) -> void:
		om.tresarire = 1.0
		om.smucit = om.nod.global_basis.inverse() * directie
		Sunet.reda_la(SUNET_CARNE, punct if punct != Vector3.ZERO else global_position + Vector3.UP, Sunet.VOLUM_EFECTE, 0.1)

	func lovit_de_foc(directie: Vector3, punct := Vector3.ZERO) -> void:
		impuscat(directie, punct)


class Om:
	var nod: Node3D
	var corp: Node3D
	var cap: Node3D
	var brat := {}
	var picior := {}
	## 0 = dă din cap, 1 = pumnul în aer, 2 = se leagănă, 3 = sare; 4 = DJ, 5 = stă (paznicul, barmanul)
	var fel := 0
	var faza := 0.0
	var unghi := 0.0
	var energie := 1.0
	var tresarire := 0.0
	var smucit := Vector3.ZERO
	var corp_y := 0.0


func _ready() -> void:
	var r := RandomNumberGenerator.new()
	r.seed = saminta
	for i in LOCURI.size():
		var p: Vector3 = LOCURI[i]
		var spre := (RING if p.y > 1.0 else SCENA) - p
		var o := _pune(MODELE[(i * 3 + i / 5) % MODELE.size()], p + Vector3(r.randf_range(-0.15, 0.15), 0, r.randf_range(-0.15, 0.15)),
			atan2(spre.x, spre.z) + r.randf_range(-0.5, 0.5))
		o.fel = r.randi_range(0, 3) if p.y < 1.0 else [0, 2][i % 2]
		o.faza = r.randf_range(-0.06, 0.06)
		o.energie = r.randf_range(0.7, 1.15)
		o.nod.scale = Vector3.ONE * r.randf_range(0.95, 1.05)
	var dj := _pune(DJ, Vector3(0, 1.0, -14.25), 0.0)
	dj.fel = 4
	for d in [[PAZNIC, Vector3(-1.75, 0, 1.25), 0.35], [PAZNIC, Vector3(1.4, BALCON, 9.2), PI + 0.3], [BARMAN, Vector3(0.4, 0, 8.05), PI]]:
		_pune(d[0], d[1], d[2]).fel = 5


func _pune(scena: PackedScene, p: Vector3, unghi: float) -> Om:
	var o := Om.new()
	o.nod = Node3D.new()
	add_child(o.nod)
	o.nod.position = p
	o.nod.rotation.y = unghi
	o.unghi = unghi
	var m := scena.instantiate() as Node3D
	m.set_script(SCRIPT_MODEL)
	m.set("material", MATERIAL)
	m.set("umbre", false)
	o.nod.add_child(m)
	o.corp = m.find_child("Corp", true, false)
	o.corp_y = o.corp.position.y
	o.cap = m.find_child("Cap", true, false)
	for l in ["D", "S"]:
		o.brat[l] = m.find_child("Brat" + l, true, false)
		o.picior[l] = m.find_child("Picior" + l, true, false)
	var c := CorpOm.new()
	c.om = o
	var forma := CollisionShape3D.new()
	var cil := CylinderShape3D.new()
	cil.radius = 0.27
	cil.height = 1.75
	forma.shape = cil
	forma.position.y = 0.875
	c.add_child(forma)
	o.nod.add_child(c)
	_oameni.append(o)
	return o


func schimba(nou: String) -> void:
	mod = nou


func _process(delta: float) -> void:
	if muzica == null:
		return
	var b0 := muzica.bataie()
	for o in _oameni:
		_danseaza(o, b0 + o.faza, delta)


func _danseaza(o: Om, b: float, delta: float) -> void:
	var f := fposmod(b, 1.0)
	var sus := sin(PI * f)            # jos pe bătaie, sus între bătăi
	var legan := sin(PI * b)          # stânga pe una, dreapta pe cealaltă
	var e := o.energie
	var fel := o.fel
	var unghi := o.unghi
	if fel < 4 and mod != "club":
		# lupta: toți spre ring; o parte sar cu pumnul sus
		var spre := RING - o.nod.position
		unghi = atan2(spre.x, spre.z)
		fel = 3 if mod == "urale" or fel % 2 == 1 else 1
	o.nod.rotation.y = lerp_angle(o.nod.rotation.y, unghi, 1.0 - exp(-delta * 3.0))
	var y := 0.0
	var lateral := 0.0
	var fata := 0.0
	var cap := 0.0
	var bd := 0.0
	var bs := 0.0
	match fel:
		0:
			y = 0.03 * sus
			fata = 0.06 * (1.0 - sus)
			cap = 0.28 * (1.0 - sus)
			bd = 0.12 * legan
			bs = -0.12 * legan
		1:
			y = 0.045 * sus
			lateral = 0.05 * legan
			cap = 0.15 * (1.0 - sus)
			bd = -0.45 * (1.0 - sus)
			bs = 0.15 * legan
		2:
			y = 0.03 * sus
			lateral = 0.13 * legan
			cap = 0.1 * (1.0 - sus)
			bd = 0.3 * legan
			bs = 0.3 * legan
		3:
			y = 0.17 * sus
			cap = 0.12 * (1.0 - sus)
			bd = -0.3 * sus
			bs = -0.3 * sus
		4:
			fata = 0.12 + 0.05 * (1.0 - sus)
			cap = 0.35 * (1.0 - sus)
			bd = 0.08 * sin(b * TAU / 4.0)
			bs = -0.08 * sin(b * TAU / 8.0)
		_:
			y = 0.0
			cap = 0.03 * sin(b * 0.4)
	o.tresarire = move_toward(o.tresarire, 0.0, delta * 2.5)
	var k := ease(o.tresarire, 0.4)
	o.corp.position.y = o.corp_y + y * e
	o.corp.rotation = Vector3(fata * e + o.smucit.z * 0.22 * k, 0.0, lateral * e - o.smucit.x * 0.18 * k)
	o.cap.rotation.x = cap * e
	(o.brat["D"] as Node3D).rotation.x = bd * e
	(o.brat["S"] as Node3D).rotation.x = bs * e
	# picioarele rămân sub el: la sărit urcă tot omul, la legănat se îndreaptă invers
	for l in ["D", "S"]:
		var p := o.picior[l] as Node3D
		if p:
			p.rotation.z = lateral * e * 0.5
			p.position.y = p.get_meta("y", p.position.y)
			if not p.has_meta("y"):
				p.set_meta("y", p.position.y)
			p.position.y += (y * e if fel == 3 else 0.0)
