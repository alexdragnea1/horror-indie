class_name Shotgun
extends Arma
## Shotgun-ul cu pompă de la Gun Store ($25). Click = bubuitura: `alice` raze împrăștiate în con (cine are `impuscat`
## îl primește o dată, pereții primesc praf și găuri, cadavrele sunt aruncate), flacăra mare, fumul, reculul care-ți
## aruncă arma și capul în sus. Apoi arma se înclină și tragi de pompă: `Pompa` merge înapoi (sare tubul roșu din
## fereastra de evacuare), apoi înainte; abia după asta poți trage din nou. Reculul și gesturile sunt cele din Arma.
## Cartușele sunt nesfârșite: după ce ai tras `INCARCATE` / 2 și ai stat puțin, bagă altele, pe rând, pe dedesubt (sau R;
## poți trage oricând între ele). Cu el plin, R = îl învârți o dată pe lângă tine și tragi de pompă, ca în filme.

const ID := "shotgun"
const NUME := "Shotgun"
const FOC: Array[AudioStream] = [preload("res://sunete/shotgun_foc_1.ogg"), preload("res://sunete/shotgun_foc_2.ogg")]
const SUNET_CARTUS := preload("res://sunete/cartus_bagat.ogg")
const SUNET_POMPA := preload("res://sunete/shotgun_pompa.ogg")
## Gura țevii și fereastra de evacuare, în coordonatele modelului.
const GURA := Vector3(0, 0.022, -0.675)
const EVACUARE := Vector3(0.03, 0.014, -0.09)
## Cât merge pompa înapoi.
const CURSA_POMPA := 0.09
const INCARCATE := 6
const LINISTE := 1.6
## Pe unde intră cartușele (sub receptor), în coordonatele modelului.
const GURA_CARTUSE := Vector3(0, -0.03, -0.1)

@export var alice := 9
@export var imprastiere := 0.075
@export var bataie := 45.0

var _cartuse := INCARCATE
var _de_la_foc := 10.0
var _g_pompa := 0.0  # cât e trasă pompa (0..1)
var _pompa: Node3D
var _pompa_repaus := Vector3.ZERO
var _cartus: MeshInstance3D


func _init() -> void:
	id = ID
	scena = preload("res://models/shotgun.glb")
	pozitie = Vector3(0.17, -0.2, -0.3)
	rotatie = Vector3(0.02, 0.05, 0.0)
	pozitie_jos = Vector3(0.22, -0.65, -0.15)
	foc_stea = true
	scantei = 2  # (de fiecare alică)
	omega = 17.0
	inaltime_gest = 0.65
	pivot = Vector3(0, -0.03, -0.02)


func _pregateste() -> void:
	_pompa = _piesa("Pompa")
	if _pompa:
		_pompa_repaus = _pompa.position
	# cartușul roșu pe care îl vezi intrând pe dedesubt
	_cartus = MeshInstance3D.new()
	var forma := CylinderMesh.new()
	forma.top_radius = 0.0105
	forma.bottom_radius = 0.0105
	forma.height = 0.06
	forma.radial_segments = 8
	forma.rings = 1
	_cartus.mesh = forma
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("7b383a")
	mat.emission_enabled = true
	mat.emission = Color("7b383a") * 0.5
	_cartus.material_override = mat
	_cartus.rotation.x = PI / 2.0
	_cartus.hide()
	_model.add_child(_cartus)


func _actualizeaza(delta: float) -> void:
	_de_la_foc += delta
	if _pompa:
		_pompa.position = _pompa_repaus + Vector3(0, 0, CURSA_POMPA * _g_pompa)
	if _cartuse <= INCARCATE / 2 and _de_la_foc > LINISTE and not _in_gest() and _poate_gesticula():
		_incarca()


func _reset_piese() -> void:
	_g_pompa = 0.0
	if _cartus:
		_cartus.hide()


func _trage() -> void:
	var t := _gest_nou()
	gata = 1.15
	_de_la_foc = 0.0
	_cartuse = maxi(_cartuse - 1, 0)
	Sunet.reda(FOC.pick_random(), Sunet.VOLUM_EFECTE + 2.0, 0.03)
	_fulger(GURA, 2.6, 0.06)
	_fum_gura(GURA, 2.0)
	_anunta("shotgun")
	var deja := []
	for i in alice:
		var directie := _directie(imprastiere)
		var lovit := _glont(directie, bataie, 18.0, deja)
		if i % 3 == 0:
			_urma_glont(GURA, lovit.position if not lovit.is_empty() else _camera.global_position + directie * 30.0, 0.008)
	_lovitura_capului(0.12, 0.015)
	Zguduire.porneste(_camera, 0.016, 0.22)
	_izbeste(Vector3(0.0, 0.9, 5.2), Vector3(15.0, randf_range(-1.0, 1.5), randf_range(1.0, 4.0)))
	# pompa: arma înclinată spre stânga, pompa trasă înapoi (tubul sare), apoi înainte
	t.tween_interval(0.36)
	_poza(t, Vector3(-0.04, 0.03, 0.0), Vector3(0.16, 0.05, 0.38), 0.13)
	_pompeaza(t, true)
	t.tween_interval(0.05)
	_poza(t, Vector3.ZERO, Vector3.ZERO, 0.2)


## Pasul din gest: clic-clac. `cu_tub` = sare și tubul tras.
func _pompeaza(t: Tween, cu_tub := false) -> void:
	t.tween_callback(func() -> void:
		_suna(SUNET_POMPA, -1.0)
		_izbeste(Vector3(0, -0.3, 1.2), Vector3(2.5, 0, 0)))
	t.tween_property(self, "_g_pompa", 1.0, 0.09).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	if cu_tub:
		t.tween_callback(_tub.bind(EVACUARE, Color("7b383a"), 0.06, 0.011))
	t.tween_interval(0.06)
	t.tween_callback(_izbeste.bind(Vector3(0, 0.2, -1.6), Vector3(-3.5, 0, 0)))
	t.tween_property(self, "_g_pompa", 0.0, 0.07).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)


## Îl scoți: vine cu țeava în sus și tragi de pompă dintr-o smucitură.
func _scoate() -> void:
	var t := _gest_nou()
	g_poz = Vector3(-0.07, 0.06, -0.12)
	g_rot = Vector3(1.05, 0.1, 0.25)
	t.tween_interval(0.14)
	_pompeaza(t)
	t.tween_interval(0.06)
	t.tween_property(self, "g_poz", Vector3.ZERO, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.parallel().tween_property(self, "g_rot", Vector3.ZERO, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## Bagi cartușele câte unul: arma întoarsă cu burta spre tine, fiecare intră cu un clic, apoi o dată pompa.
func _incarca() -> void:
	var t := _gest_nou()
	_poza(t, Vector3(-0.1, 0.12, -0.06), Vector3(0.42, 0.42, -0.75), 0.24)
	for k in INCARCATE - _cartuse:
		t.tween_callback(func() -> void:
			_cartus.position = GURA_CARTUSE + Vector3(-0.05, -0.16, 0.06)
			_cartus.show())
		t.tween_property(_cartus, "position", GURA_CARTUSE + Vector3(0, -0.015, 0.03), 0.13).set_ease(Tween.EASE_OUT)
		t.tween_property(_cartus, "position", GURA_CARTUSE + Vector3(0, 0.02, -0.05), 0.06).set_ease(Tween.EASE_IN)
		t.tween_callback(func() -> void:
			_cartus.hide()
			_cartuse += 1
			_suna(SUNET_CARTUS, -1.0, 0.97 + 0.03 * k)
			_izbeste(Vector3(0, 0.45, -0.25), Vector3(1.8, 0, 1.5)))
		t.tween_interval(0.06)
	_poza(t, Vector3(-0.04, 0.03, 0.0), Vector3(0.16, 0.05, 0.38), 0.18)
	_pompeaza(t)
	t.tween_interval(0.05)
	_poza(t, Vector3.ZERO, Vector3.ZERO, 0.2)


func _tasta_r() -> void:
	if _cartuse < INCARCATE:
		_incarca()
		return
	# o tură pe lângă tine (țeava întâi în jos), prins, pompa
	var t := _gest_nou()
	_poza(t, Vector3(0.0, 0.05, -0.18), Vector3(0.1, 0.0, 0.0), 0.14)
	_invarte(t, -1.0, 0.5)
	_poza(t, Vector3(-0.07, 0.06, -0.1), Vector3(0.75, 0.1, 0.3), 0.13)
	_pompeaza(t)
	t.tween_interval(0.2)
	_poza(t, Vector3.ZERO, Vector3.ZERO, 0.26)
