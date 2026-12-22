class_name Bazooka
extends Arma
## Bazooka de la Gun Store ($500), pe umărul drept. Click = racheta (`Racheta`) pleacă din tub cu o flacără în față și
## un nor de foc și fum în spate, tubul îți sare pe umăr și te zgâlțâie; unde lovește: Explozie (cea mare, vezi
## explozie.gd). Apoi reîncarci: tubul coboară, o rachetă nouă intră pe la spate (vârful ei apare iar în gura tubului),
## clic metalic, înapoi pe umăr. Arma e grea: arcuri lente și mici (tubul stă lipit de cap, owner 09.10). O scoți aruncând-o
## pe umăr; R = o salți pe umăr și te uiți prin lunetă.

const ID := "bazooka"
const NUME := "Bazooka"
const SUNET_LANSARE := preload("res://sunete/bazooka_lansare.ogg")
const SUNET_INCARCARE := preload("res://sunete/bazooka_incarcare.ogg")
const SUNET_UMAR := preload("res://sunete/arma_grea.ogg")
const GURA := Vector3(0, 0, -0.68)
const SPATE := Vector3(0, 0, 0.93)
## Poza de reîncărcare (adunată la `pozitie` / `rotatie`): tubul lăsat de pe umăr, gura spre jos și spre mijloc.
const RELOAD_POZ := Vector3(-0.02, -0.07, 0.03)
const RELOAD_ROT := Vector3(-0.2, 0.22, 0.18)

var _incarcata := true
var _de_la_foc := 10.0
var _racheta: Node3D
var _racheta_repaus := Vector3.ZERO


func _init() -> void:
	id = ID
	scena = preload("res://models/bazooka.glb")
	pozitie = Vector3(0.21, -0.12, -0.2)
	rotatie = Vector3(0.0, 0.04, 0.0)
	pozitie_jos = Vector3(0.3, -0.6, 0.05)
	foc_stea = true
	omega = 13.0
	inaltime_gest = 0.55


func _pregateste() -> void:
	_racheta = _piesa("Racheta")
	if _racheta:
		_racheta_repaus = _racheta.position


func poate_trage() -> bool:
	return _incarcata and super()


func _actualizeaza(delta: float) -> void:
	_de_la_foc += delta
	# reîncarcă singură (și o ia de la capăt dacă ai lăsat-o jos la jumătate)
	if not _incarcata and _de_la_foc > 0.75 and not _in_gest() and _poate_gesticula():
		_reincarca()


func _reset_piese() -> void:
	if _racheta:
		_racheta.position = _racheta_repaus
		_racheta.rotation.z = 0.0
		_racheta.visible = _incarcata


func _trage() -> void:
	_opreste_gest()
	_incarcata = false
	_de_la_foc = 0.0
	Sunet.reda(SUNET_LANSARE, Sunet.VOLUM_EFECTE + 3.0, 0.03)
	_anunta("bazooka")
	var de_la := _model.global_transform * (GURA + Vector3(0, 0, -0.1))
	var spatiu := get_world_3d().direct_space_state
	# lipit de un perete, gura tubului e deja dincolo de el: racheta pleacă de unde lovește drumul cameră → gură
	# (altfel trecea prin perete și exploda în camera de alături)
	var pana_la_gura := PhysicsRayQueryParameters3D.create(_camera.global_position, de_la, 1 | Ragdoll.STRAT)
	pana_la_gura.exclude = [_jucator.get_rid()]
	var perete := spatiu.intersect_ray(pana_la_gura)
	if not perete.is_empty():
		de_la = perete.position + (perete.normal as Vector3) * 0.05
	# racheta zboară spre ce e în mijlocul ecranului (nu paralel cu tubul, care stă în dreapta)
	var tinta := _camera.global_position - _camera.global_basis.z * 200.0
	var cerere := PhysicsRayQueryParameters3D.create(_camera.global_position, tinta, 1 | Ragdoll.STRAT)
	cerere.exclude = [_jucator.get_rid()]
	var lovit := spatiu.intersect_ray(cerere)
	if not lovit.is_empty():
		tinta = lovit.position
	var directie := (tinta - de_la).normalized()
	if (tinta - de_la).length() < 1.0:
		directie = -_camera.global_basis.z
	Racheta.lanseaza(self, de_la, directie, [_jucator.get_rid()])
	if _racheta:
		_racheta.hide()
	_fulger(GURA, 3.4, 0.08)
	_fum_gura(GURA, 3.0)
	_flacara_spate()
	# reculul: lovitura o simte capul (privirea sare în sus) și tubul doar tresare pe umăr; înainte tubul se
	# smucea 9 cm spre ochi și se rotea, iar luneta intra în cameră (owner, 09.10: „buguită când tragi”)
	_lovitura_capului(0.12, 0.02)
	Zguduire.porneste(_camera, 0.035, 0.45)
	_izbeste(Vector3(0.25, -0.3, 0.75), Vector3(1.5, 0.35, 1.0))


## Tubul coboară puțin de pe umăr și se înclină spre mijloc (rămâne în cadru: înainte ieșea de tot din ecran și părea că
## bazooka a dispărut), racheta nouă intră din spate înșurubându-se, o împingi până face clic, și înapoi pe umăr.
func _reincarca() -> void:
	var t := _gest_nou()
	_poza(t, RELOAD_POZ, RELOAD_ROT, 0.32)
	if _racheta:
		t.tween_callback(_racheta.show)
		t.tween_property(_racheta, "position", _racheta_repaus + Vector3(0, 0, 0.07), 0.4) \
			.from(_racheta_repaus + Vector3(0, 0, 0.55)).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		t.parallel().tween_property(_racheta, "rotation:z", 0.0, 0.4).from(-4.0).set_ease(Tween.EASE_OUT)
		t.tween_property(_racheta, "position", _racheta_repaus, 0.06).set_ease(Tween.EASE_IN)
	t.tween_callback(func() -> void:
		_incarcata = true
		_suna(SUNET_INCARCARE, -1.0)
		_izbeste(Vector3(0, 0.12, -0.6), Vector3(-0.9, 0, 0.9)))
	t.tween_interval(0.14)
	_poza(t, Vector3.ZERO, Vector3.ZERO, 0.36)
	t.tween_callback(_pe_umar)


## Tubul se așază pe umăr: greutatea lui te lasă puțin în jos.
func _pe_umar() -> void:
	_suna(SUNET_UMAR, -3.0)
	_izbeste(Vector3(0, -0.35, 0.1), Vector3(-0.7, 0, 0.5))
	_tresare(0.018)


## Privirea se lasă puțin în jos și revine.
func _tresare(cat: float) -> void:
	_cap_tinta -= cat


func _scoate() -> void:
	var t := _gest_nou()
	g_poz = Vector3(0.06, -0.14, 0.02)
	g_rot = Vector3(0.5, -0.2, -0.35)
	t.tween_property(self, "g_poz", Vector3(0.0, 0.035, 0.0), 0.26).set_ease(Tween.EASE_OUT)
	t.parallel().tween_property(self, "g_rot", Vector3(0.05, 0.0, 0.03), 0.26).set_ease(Tween.EASE_OUT)
	_poza(t, Vector3.ZERO, Vector3.ZERO, 0.1)
	t.tween_callback(_pe_umar)


func _tasta_r() -> void:
	var t := _gest_nou()
	# o salți pe umăr…
	_poza(t, Vector3(0.0, 0.045, 0.0), Vector3(0.06, 0.0, 0.06), 0.16)
	_poza(t, Vector3.ZERO, Vector3.ZERO, 0.1)
	t.tween_callback(_pe_umar)
	t.tween_interval(0.25)
	# …și ochești prin lunetă, măturând încet orizontul
	_poza(t, Vector3(-0.075, 0.015, -0.05), Vector3(0.0, 0.05, 0.0), 0.3)
	_poza(t, Vector3(-0.07, 0.02, -0.05), Vector3(0.02, 0.12, 0.03), 0.4)
	_poza(t, Vector3(-0.075, 0.015, -0.05), Vector3(0.0, -0.04, -0.02), 0.5)
	_poza(t, Vector3.ZERO, Vector3.ZERO, 0.3)


## Flacăra și norul de fum care ies prin spatele tubului (backblast).
func _flacara_spate() -> void:
	var spate := _model.global_transform * SPATE
	var inapoi := _model.global_basis.z.normalized()
	var foc := _particule(18, 0.35, 0.18, Color(1.0, 0.7, 0.35, 0.9))
	foc.direction = inapoi
	foc.spread = 25.0
	foc.initial_velocity_min = 4.0
	foc.initial_velocity_max = 8.0
	foc.damping_min = 8.0
	foc.damping_max = 12.0
	var fum := _particule(26, 1.6, 0.35, Color(0.62, 0.6, 0.58, 0.55))
	fum.direction = inapoi
	fum.spread = 40.0
	fum.initial_velocity_min = 2.0
	fum.initial_velocity_max = 6.0
	fum.damping_min = 3.0
	fum.damping_max = 5.0
	fum.gravity = Vector3(0, 0.4, 0)
	for p in [foc, fum]:
		get_tree().current_scene.add_child(p)
		p.global_position = spate
		p.emitting = true
		get_tree().create_timer(2.0, false).timeout.connect(p.queue_free)
