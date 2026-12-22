class_name AK47
extends Arma
## AK-47 de la Gun Store ($250). Automat: cât ții apăsat click stânga trage `cadenta` gloanțe pe secundă; fiecare
## glonț: flacăra, `Manivela` (maneta de armare) sare înapoi, un tub de alamă zboară în dreapta, arma tresare și
## privirea urcă puțin (tot mai împrăștiat cât ții apăsat). După `incarcator` gloanțe reîncarcă singur: arma se
## înclină, `Incarcator` cade, vine altul, îl bagi, tragi de manetă. R = reîncarci când vrei (dacă tragi înainte să intre
## cel nou, rămâi cu ce aveai); cu el plin, R = îl întorci pe ambele părți și verifici închizătorul. Reculul: arcurile din Arma.

const ID := "ak47"
const NUME := "AK-47"
const FOC: Array[AudioStream] = [preload("res://sunete/ak_foc_1.ogg"), preload("res://sunete/ak_foc_2.ogg"),
	preload("res://sunete/ak_foc_3.ogg")]
const SUNET_MAG_CAZUT := preload("res://sunete/pistol_mag_cazut.ogg")
const SUNET_SCOS := preload("res://sunete/ak_incarcator_scos.ogg")
const SUNET_PUS := preload("res://sunete/ak_incarcator_pus.ogg")
const SUNET_ARMAT := preload("res://sunete/ak_armat.ogg")
const GURA := Vector3(0, 0.012, -0.645)
const EVACUARE := Vector3(0.03, 0.03, -0.07)

@export var cadenta := 10.0
@export var incarcator := 30
@export var bataie := 80.0

var _gloante := 30
var _imprastiere := 0.0
var _de_la_foc := 10.0
var _g_maneta := 0.0  # maneta trasă de mână (0..1)
var _g_mag := 0.0  # cât a ieșit încărcătorul (0 = în armă, 1 = scos din cadru)
var _manivela: Node3D
var _manivela_repaus := Vector3.ZERO
var _inc: Node3D
var _inc_repaus := Transform3D.IDENTITY


func _init() -> void:
	id = ID
	scena = preload("res://models/ak47.glb")
	pozitie = Vector3(0.16, -0.19, -0.3)
	rotatie = Vector3(0.02, 0.05, 0.0)
	pozitie_jos = Vector3(0.22, -0.65, -0.15)
	foc_stea = true
	scantei = 5
	omega = 30.0
	inaltime_gest = 0.75


func _pregateste() -> void:
	_gloante = incarcator
	_manivela = _piesa("Manivela")
	if _manivela:
		_manivela_repaus = _manivela.position
	_inc = _piesa("Incarcator")
	if _inc:
		_inc_repaus = _inc.transform


## Automat: trage cât ții apăsat (primul glonț vine tot de aici, nu din _unhandled_input).
func _unhandled_input(event: InputEvent) -> void:
	_vezi_tasta_r(event)


func _actualizeaza(delta: float) -> void:
	_de_la_foc += delta
	var apasat := Input.is_action_pressed("trage")
	if not apasat:
		_imprastiere = move_toward(_imprastiere, 0.0, delta * 0.12)
	if _gloante <= 0:
		# gol: reîncarcă singur (și o ia de la capăt dacă l-ai lăsat jos la jumătate)
		if _de_la_foc > 0.15 and not _in_gest() and _poate_gesticula():
			_reincarca()
	elif apasat and poate_trage():
		_foc()
	# maneta: înapoi la fiecare glonț, apoi arcul o trimite la loc; sau trasă de mână
	var foc := clampf(_de_la_foc / 0.02, 0.0, 1.0) if _de_la_foc < 0.03 else clampf(1.0 - (_de_la_foc - 0.03) / 0.045, 0.0, 1.0)
	if _manivela:
		_manivela.position = _manivela_repaus + Vector3(0, 0, maxf(foc * 0.06, _g_maneta * 0.09))
	if _inc:
		# iese răsucindu-se în față (cârligul din față ține ultimul), apoi cade
		_inc.transform = _inc_repaus.rotated_local(Vector3.RIGHT, minf(_g_mag * 3.0, 0.7))
		_inc.position += Vector3(0.0, -0.45, -0.02) * _g_mag
		_inc.visible = _g_mag < 0.97


func _reset_piese() -> void:
	_g_maneta = 0.0
	_g_mag = 0.0


func _foc() -> void:
	_opreste_gest()
	gata = 1.0 / cadenta
	_de_la_foc = 0.0
	_gloante -= 1
	Sunet.reda(FOC.pick_random(), Sunet.VOLUM_EFECTE, 0.04)
	_fulger(GURA, 1.7, 0.04)
	if randf() < 0.4:
		_fum_gura(GURA, 0.8)
	_anunta("ak47")
	var directie := _directie(0.006 + _imprastiere)
	var lovit := _glont(directie, bataie, 10.0)
	_urma_glont(GURA, lovit.position if not lovit.is_empty() else _camera.global_position + directie * 45.0)
	_imprastiere = minf(_imprastiere + 0.004, 0.05)
	_recul_cap(0.012 + randf() * 0.006, randf_range(-0.006, 0.006))
	Zguduire.porneste(_camera, 0.005, 0.09)
	_izbeste(Vector3(randf_range(-0.25, 0.25), 0.2, 2.6), Vector3(5.5, randf_range(-1.5, 1.5), randf_range(-3.5, 3.5)))
	_tub(EVACUARE, Color("a18463"))


## Pasul din gest: tragi de manetă și îi dai drumul.
func _armeaza(t: Tween) -> void:
	t.tween_callback(func() -> void:
		_suna(SUNET_ARMAT, -1.0)
		_izbeste(Vector3(0, 0, 1.0), Vector3(1.5, 0, 0)))
	t.tween_property(self, "_g_maneta", 1.0, 0.1).set_ease(Tween.EASE_OUT)
	t.tween_interval(0.05)
	t.tween_property(self, "_g_maneta", 0.0, 0.04).set_ease(Tween.EASE_IN)
	t.tween_callback(_izbeste.bind(Vector3(0, 0, -1.5), Vector3(-3.0, 0, -1.5)))


func _reincarca() -> void:
	var t := _gest_nou()
	# arma ridicată și înclinată spre tine, cu încărcătorul în față; cel gol iese și cade
	_poza(t, Vector3(-0.12, 0.15, -0.14), Vector3(0.36, 0.45, -0.45), 0.28)
	t.tween_callback(func() -> void:
		_suna(SUNET_SCOS, -2.0)
		_izbeste(Vector3(0, 0.4, 0), Vector3(1.5, 0, -3.5)))
	t.tween_property(self, "_g_mag", 1.0, 0.3).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	t.tween_callback(func() -> void:
		get_tree().create_timer(0.12, false).timeout.connect(_suna.bind(SUNET_MAG_CAZUT, -8.0, 0.7)))
	t.tween_interval(0.24)
	# cel nou vine de jos, se agață în față, apoi îl trântești la loc
	t.tween_property(self, "_g_mag", 0.12, 0.26).from(0.95).set_ease(Tween.EASE_OUT)
	t.tween_interval(0.05)
	t.tween_property(self, "_g_mag", 0.0, 0.06).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	t.tween_callback(func() -> void:
		_gloante = incarcator
		_suna(SUNET_PUS)
		_izbeste(Vector3(0, 1.3, 0), Vector3(3.5, 0, 4.0)))
	t.tween_interval(0.14)
	# arma se întoarce cu maneta spre tine
	_poza(t, Vector3(-0.05, 0.05, 0.0), Vector3(0.2, 0.35, -0.42), 0.22)
	_armeaza(t)
	t.tween_interval(0.08)
	_poza(t, Vector3.ZERO, Vector3.ZERO, 0.24)


## Îl scoți: vine cu țeava în sus, îl dai jos pe manetă și o tragi.
func _scoate() -> void:
	var t := _gest_nou()
	g_poz = Vector3(-0.04, 0.02, -0.03)
	g_rot = Vector3(0.95, 0.15, -0.5)
	_poza(t, Vector3(-0.05, 0.05, 0.0), Vector3(0.22, 0.35, -0.42), 0.2)
	_armeaza(t)
	t.tween_interval(0.05)
	_poza(t, Vector3.ZERO, Vector3.ZERO, 0.2)


func _tasta_r() -> void:
	if _gloante < incarcator:
		_reincarca()
		return
	var t := _gest_nou()
	_poza(t, Vector3(-0.16, 0.1, -0.12), Vector3(0.3, 0.75, 0.25), 0.32)
	t.tween_interval(0.35)
	_poza(t, Vector3(-0.08, 0.1, -0.1), Vector3(0.35, -0.6, -0.45), 0.36)
	_armeaza(t)
	t.tween_interval(0.25)
	_poza(t, Vector3.ZERO, Vector3.ZERO, 0.28)
