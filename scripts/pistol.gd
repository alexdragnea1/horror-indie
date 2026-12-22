class_name Pistol
extends Arma
## Glock-ul roz de la Head Witch și pistolul de aur (`auriu()`), în mâna ta dreaptă (la persoana întâi). Le pune
## jucator.gd sub cameră; se vede doar cel din mână (`Stare.in_mana` = `id`). Click stânga = un glonț, câte unul la
## `pauza` secunde, câte vrei: un glonț omoară pe loc doar personajele `omorabil` (Personaj.impuscat) și, după ce ți-a
## cerut bețivul, vrăjitoarele din cerc; pe ceilalți nu-i atinge. Ce lovește glonțul e în Arma._glont().
##
## Animația (owner 22.12: „mult mai șmecheră”) are trei straturi care se adună:
##  1. reculul: două arcuri (poziție și rotație), lovite la fiecare foc; se leagănă și se liniștesc singure, deci
##     focurile trase repede se adună. Capul sare și el, apoi coboară aproape la loc;
##  2. mecanismul (`_misca_piesele`): închizătorul fuge înapoi, sare tubul, se trântește la loc; trăgaciul, cocoșul;
##  3. gesturile (tween-uri): scosul din inventar, reîncărcarea, șmecheria. NICIUNUL nu te ține pe loc: dacă tragi,
##     gestul se întrerupe și pistolul e gata (`_opreste_gest`).
## Cele două au caracter diferit: rozul e iute (se învârte pe deget, foc roz), aurul e greu (cocoșul, „ting”, recul mare).
## Gloanțele sunt nesfârșite: după ce ai tras mai mult de jumătate de încărcător și ai stat `LINISTE` secunde, îl schimbă
## singur. R = îl schimbi când vrei tu; cu el plin, R = șmecheria.

const ID := "pistol_roz"
## Modelul e în culorile paletei (cea mai deschisă); materialul ăsta îl face roz, cum a cerut owner-ul.
const MODEL := preload("res://models/pistol_roz.glb")
const MATERIAL_ROZ := preload("res://shaders/material_roz.tres")
## Pistolul placat cu aur (easter egg-ul din spatele conacului, pistol_aur_masa.gd): alt obiect în inventar.
const ID_AUR := "pistol_aur"
const MODEL_AUR := preload("res://models/pistol_aur.glb")
const MATERIAL_AUR := preload("res://shaders/material_aur.tres")

const FOC_ROZ: Array[AudioStream] = [preload("res://sunete/pistol_foc_1.ogg"), preload("res://sunete/pistol_foc_2.ogg"),
	preload("res://sunete/pistol_foc_3.ogg")]
const FOC_AUR: Array[AudioStream] = [preload("res://sunete/pistol_aur_foc_1.ogg"),
	preload("res://sunete/pistol_aur_foc_2.ogg"), preload("res://sunete/pistol_aur_foc_3.ogg")]
const SUNET_TRAS := preload("res://sunete/pistol_tras.ogg")
const SUNET_TRANTIT := preload("res://sunete/pistol_trantit.ogg")
const SUNET_MAG_SCOS := preload("res://sunete/pistol_mag_scos.ogg")
const SUNET_MAG_PUS := preload("res://sunete/pistol_mag_pus.ogg")
const SUNET_MAG_CAZUT := preload("res://sunete/pistol_mag_cazut.ogg")
const SUNET_INVARTIT := preload("res://sunete/pistol_invartit.ogg")
const SUNET_PRINS := preload("res://sunete/pistol_prins.ogg")
const SUNET_COCOS := preload("res://sunete/pistol_cocos.ogg")
const SUNET_SCLIPIRE := preload("res://sunete/pistol_sclipire.ogg")

## În jurul cui se învârte pe deget (apărătoarea trăgaciului) și încotro iese încărcătorul din mâner.
const DEGET := Vector3(0, -0.014, -0.045)
const AX_MAG := Vector3(0, -0.961, 0.276)
## Poza modelului în mână: țeava puțin spre mijlocul ecranului, ca la jocurile vechi.
const POZA := Vector3(0.04, 0.07, 0.0)
const LINISTE := 1.3

## O scenă din cod (sefa_antrenament.gd) îl poate înclina pe o parte („gangsta”, radiani pe Z). Tot scenele îl țin la
## vedere cu `Pistol.in_scena` (= Arma.in_scena).
static var inclinare := 0.0
## Ultimul pistol scos: la intrarea în altă scenă cu el în mână doar se ridică, fără tot numărul.
static var _ultimul := ""

## Cât de departe ajunge glonțul (metri).
@export var bataie := 80.0
@export var pauza := 0.35

# --- caracterul fiecăruia (aici rozul, cel de aur în `auriu()`)
var _aur := false
var _gura := Vector3(0, 0.0395, -0.15)
var _evacuare := Vector3(0.012, 0.062, -0.055)
var _incarcator := 15
## Cât fuge închizătorul înapoi (metri) și cât ține drumul lui (1 = glock).
var _cursa := 0.036
var _durata_cursa := 1.0
## Arcul reculului: pulsația (mai mare = mai nervos), apoi loviturile primite la foc.
var _omega := 27.0
var _lovitura_poz := Vector3(0.0, 0.25, 2.6)
var _lovitura_rot := 19.0
var _lovitura_cap := 0.036

# --- starea
var _gloante := 15
var _de_la_foc := 10.0
var _inclinat := 0.0
var _de_scos := false
var _gest: Tween
var _g_poz := Vector3.ZERO
var _g_rot := Vector3.ZERO
var _g_tras := 0.0  # închizătorul tras de mână (0..1)
var _g_mag := 0.0  # cât a ieșit încărcătorul (metri, în lungul mânerului)
var _g_mag_rot := 0.0
var _g_cocos := 1.0  # 1 = armat
var _rotire := 0.0  # învârtitul pe deget (radiani)
var _arc_poz := Vector3.ZERO
var _arc_poz_v := Vector3.ZERO
var _arc_rot := Vector3.ZERO
var _arc_rot_v := Vector3.ZERO
var _cap_tinta := 0.0
var _cap_acum := 0.0
var _nr_smecherie := 0
# --- piesele modelului și unde stau ele în repaus
var _glisante: Array[Node3D] = []
var _tragaci: Node3D
var _cocos: Node3D
var _mag: Node3D
var _mag_repaus := Vector3.ZERO
var _urma_mat: StandardMaterial3D


func _init() -> void:
	id = ID
	scena = MODEL
	material = MATERIAL_ROZ
	stralucitoare = PackedStringArray(["Strasuri"])
	stralucire = 1.4
	culoare_foc = Color(1.0, 0.5, 0.72)
	foc_stea = true
	pozitie = Vector3(0.16, -0.15, -0.32)
	pozitie_jos = Vector3(0.18, -0.45, -0.26)


## Pistolul de aur.
static func auriu() -> Pistol:
	var p := Pistol.new()
	p._aur = true
	p.id = ID_AUR
	p.scena = MODEL_AUR
	p.material = MATERIAL_AUR
	p.stralucitoare = PackedStringArray(["Luciu", "LuciuInchizator"])
	p.stralucire = 0.6
	p.culoare_foc = Color(1.0, 0.78, 0.35)
	p._gura = Vector3(0, 0.046, -0.195)
	p._evacuare = Vector3(0.022, 0.055, 0.0)
	p._incarcator = 7
	p._cursa = 0.04
	p._durata_cursa = 1.35
	p._omega = 20.0
	p._lovitura_poz = Vector3(0.0, 0.35, 3.0)
	p._lovitura_rot = 21.0
	p._lovitura_cap = 0.055
	return p


func _pregateste() -> void:
	_gloante = _incarcator
	for nume: String in ["Inchizator", "Strasuri", "LuciuInchizator"]:
		var piesa := _piesa(nume)
		if piesa:
			_glisante.append(piesa)
	_tragaci = _piesa("Tragaci")
	_cocos = _piesa("Cocos")
	_mag = _piesa("Incarcator")
	if _mag:
		_mag_repaus = _mag.position
	_urma_mat = Arma.material_particule(true)
	_urma_mat.billboard_mode = BaseMaterial3D.BILLBOARD_DISABLED
	_urma_mat.albedo_texture = null
	_urma_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_urma_mat.albedo_color = Color(culoare_foc.lerp(Color.WHITE, 0.4), 0.7)
	_misca_piesele()


func _scoasa() -> void:
	_de_scos = _ultimul != id
	_ultimul = id


# ---------------------------------------------------------------- în fiecare cadru

func _actualizeaza(delta: float) -> void:
	_de_la_foc += delta
	if Stare.in_mana != id:
		if _ultimul == id:
			_ultimul = ""
		_de_scos = false
	if not visible or (Stare.meniu_deschis and not in_scena):
		_opreste_gest()  # lăsat jos în mijlocul unui gest: data viitoare e întreg
	elif _de_scos and _jos < 0.85:
		_de_scos = false
		_scoate()
	elif _gloante <= _incarcator / 2 and _de_la_foc > LINISTE and not _in_gest() and _poate_gesticula():
		_reincarca()
	_arcuri(delta)
	_misca_piesele()
	_inclinat = move_toward(_inclinat, inclinare, delta * 4.0)
	# înclinat pe o parte îl ridici în fața ochilor (altfel intră sub caseta de dialog)
	anim_poz = _g_poz + _arc_poz + Vector3(-0.07, 0.1, 0.04) * (_inclinat / 1.25)
	anim_rot = _g_rot + _arc_rot + Vector3(0.0, 0.0, _inclinat)


## Arcurile reculului (puțin sub amortizarea critică: trec o dată peste repaus și se opresc) și capul care coboară la loc.
func _arcuri(delta: float) -> void:
	var ramas := minf(delta, 0.1)
	while ramas > 0.0:  # pași mici: același recul și la 30, și la 240 de cadre
		var pas := minf(ramas, 1.0 / 240.0)
		ramas -= pas
		_arc_poz_v += (-_arc_poz * _omega * _omega - _arc_poz_v * 1.25 * _omega) * pas
		_arc_poz += _arc_poz_v * pas
		_arc_rot_v += (-_arc_rot * _omega * _omega - _arc_rot_v * 1.05 * _omega) * pas
		_arc_rot += _arc_rot_v * pas
	_cap_tinta *= exp(-7.0 * delta)
	var nou := lerpf(_cap_acum, _cap_tinta, 1.0 - exp(-45.0 * delta))
	if absf(nou - _cap_acum) > 0.00001:
		_recul_cap(nou - _cap_acum)
	_cap_acum = nou


## Pune piesele la locul lor, după focul de acum și după gestul de acum.
func _misca_piesele() -> void:
	var t := _de_la_foc / _durata_cursa
	var foc := 0.0  # închizătorul: înapoi într-o clipă, stă, apoi arcul îl trântește la loc
	if t < 0.016:
		foc = t / 0.016
	elif t < 0.05:
		foc = 1.0
	elif t < 0.1:
		foc = 1.0 - pow((t - 0.05) / 0.05, 2.0)
	var tras := maxf(foc, _g_tras)
	for piesa in _glisante:
		piesa.position.z = tras * _cursa
	if _tragaci:
		_tragaci.rotation.x = -0.4 * clampf(1.0 - _de_la_foc / 0.14, 0.0, 1.0)
	if _cocos:
		# cade la foc, iar închizătorul care vine peste el îl armează din nou
		var armat := _g_cocos if t > 0.016 else 0.0
		_cocos.rotation.x = maxf(armat * 0.55, tras * 0.8)
	if _mag:
		_mag.position = _mag_repaus + AX_MAG * _g_mag
		_mag.rotation = Vector3(_g_mag_rot, 0.0, _g_mag_rot * 0.4)
		_mag.visible = _g_mag < 0.44
	# învârtit în jurul degetului, apoi poza din mână
	var invartit := Transform3D(Basis(Vector3.RIGHT, _rotire), DEGET) * Transform3D(Basis.IDENTITY, -DEGET)
	_model.transform = Transform3D(Basis.from_euler(POZA), Vector3.ZERO) * invartit


# ---------------------------------------------------------------- trasul

func _unhandled_input(event: InputEvent) -> void:
	super(event)
	var tasta := event as InputEventKey
	if tasta and tasta.pressed and not tasta.echo and tasta.physical_keycode == KEY_R \
			and not _in_gest() and poate_trage() and _poate_gesticula():
		if _gloante < _incarcator:
			_reincarca()
		else:
			_smecherie()


## O scenă din cod trage singură (chemare_demon.gd): cu pistolul ridicat (`in_scena`), spre mijlocul ecranului.
func trage_acum() -> void:
	_trage()


func _trage() -> void:
	_opreste_gest()
	gata = pauza
	_de_la_foc = 0.0
	_gloante = maxi(_gloante - 1, 0)
	Sunet.reda((FOC_AUR if _aur else FOC_ROZ).pick_random(), Sunet.VOLUM_EFECTE, 0.03)
	_fulger(_gura, 1.7 if _aur else 1.15, 0.045)
	_fum_gura(_gura, 1.3 if _aur else 0.7)
	_anunta(id)
	# reculul: înapoi și cu gura țevii în sus, puțin altfel de fiecare dată
	var parte := randf_range(-1.0, 1.0)
	_arc_poz_v += _lovitura_poz + Vector3(parte * 0.2, 0.0, 0.0)
	_arc_rot_v += Vector3(_lovitura_rot, parte * 1.6, -parte * 4.0 - 1.5)
	_recul_cap(_lovitura_cap * 0.25, randf_range(-0.003, 0.003))  # o parte rămâne…
	_cap_tinta += _lovitura_cap  # …restul coboară la loc
	Zguduire.porneste(_camera, 0.009 if _aur else 0.005, 0.16 if _aur else 0.1)
	var directie := -_camera.global_basis.z
	var lovit := _glont(directie, bataie, 30.0)
	var capat: Vector3 = lovit.position if not lovit.is_empty() else _camera.global_position + directie * 45.0
	_urma(capat)
	# tubul sare când închizătorul e în spate
	get_tree().create_timer(0.03, false).timeout.connect(_arunca_tubul)


func _arunca_tubul() -> void:
	if is_inside_tree() and visible:
		_tub(_evacuare, Color("a18463"), 0.03 if _aur else 0.022, 0.007 if _aur else 0.0055)


## Dâra de lumină a glonțului: o clipă, de la gura țevii până unde a lovit.
func _urma(capat: Vector3) -> void:
	var start := _model.global_transform * _gura
	var drum := capat - start
	var lungime := drum.length()
	if lungime < 2.5:
		return
	var dir := drum / lungime
	var dara := MeshInstance3D.new()
	var forma := BoxMesh.new()
	forma.size = Vector3(0.012, 0.012, 1.0)
	dara.mesh = forma
	dara.material_override = _urma_mat
	dara.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	get_tree().current_scene.add_child(dara)
	var sus := Vector3.UP if absf(dir.y) < 0.95 else Vector3.RIGHT
	var lung := minf(lungime * 0.45, 7.0)
	var pune := func(k: float) -> void:
		dara.global_transform = Transform3D(Basis.looking_at(dir, sus).scaled_local(Vector3(1, 1, lung)),
			start + dir * lerpf(0.6 + lung * 0.5, maxf(lungime - lung * 0.5, lung * 0.5), k))
	pune.call(0.0)
	var t := dara.create_tween()
	t.tween_method(pune, 0.0, 1.0, 0.055)
	t.tween_callback(dara.queue_free)


## Pe lângă praf, scântei din perete.
func _praf(punct: Vector3, normala: Vector3) -> void:
	super(punct, normala)
	var p := _particule(12 if _aur else 7, 0.28, 0.022, Color(1.0, 0.85, 0.5))
	p.direction = normala
	p.spread = 50.0
	p.initial_velocity_min = 1.5
	p.initial_velocity_max = 4.5
	p.gravity = Vector3(0, -9.0, 0)
	get_tree().current_scene.add_child(p)
	p.global_position = punct + normala * 0.02
	p.emitting = true
	get_tree().create_timer(0.8, false).timeout.connect(p.queue_free)


# ---------------------------------------------------------------- gesturile

func _in_gest() -> bool:
	return _gest != null and _gest.is_valid()


## Reîncărcarea și șmecheria: doar cât ești liber, nu în scene și nici când vorbești.
func _poate_gesticula() -> bool:
	return visible and _jos < 0.05 and not in_scena and not Dialog.armele_oprite()


## Gestul se termină acum: toate piesele la locul lor, pistolul întreg și gata de tras.
func _opreste_gest() -> void:
	if _gest:
		_gest.kill()
		_gest = null
	_g_poz = Vector3.ZERO
	_g_rot = Vector3.ZERO
	_g_tras = 0.0
	_g_mag = 0.0
	_g_mag_rot = 0.0
	_g_cocos = 1.0
	_rotire = 0.0


func _gest_nou() -> Tween:
	_opreste_gest()
	_gest = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	return _gest


func _suna(sunet: AudioStream, volum := 0.0, inaltime := 1.0) -> void:
	Sunet.reda(sunet, Sunet.VOLUM_EFECTE + volum, 0.03, &"Efecte", inaltime)


## O lovitură mică în arcuri: palma care îl prinde, încărcătorul care intră, închizătorul trântit.
func _izbeste(poz: Vector3, rot: Vector3) -> void:
	_arc_poz_v += poz
	_arc_rot_v += rot


func _poza(t: Tween, poz: Vector3, rot: Vector3, durata: float) -> void:
	t.tween_property(self, "_g_poz", poz, durata)
	t.parallel().tween_property(self, "_g_rot", rot, durata)


## Pasul din gest: se învârte pe deget de `ture` ori și se oprește în palmă.
func _invarte(t: Tween, ture: float, durata: float) -> void:
	t.tween_callback(_suna.bind(SUNET_INVARTIT, -3.0, 0.8 if _aur else 1.05))
	t.tween_property(self, "_rotire", TAU * ture, durata).from(0.0).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	t.tween_callback(func() -> void:
		_rotire = 0.0
		_suna(SUNET_PRINS, -3.0, 0.85 if _aur else 1.0)
		_izbeste(Vector3(0, -0.5, 0.5), Vector3(-signf(ture) * -5.0, 0, 2.0)))


## Pasul din gest: tragi închizătorul înapoi și îi dai drumul.
func _armeaza(t: Tween) -> void:
	t.tween_callback(_suna.bind(SUNET_TRAS, -2.0, 0.85 if _aur else 1.0))
	t.tween_property(self, "_g_tras", 1.0, 0.08).set_ease(Tween.EASE_OUT)
	t.parallel().tween_property(self, "_g_poz", Vector3(0.0, 0.0, 0.025), 0.08).as_relative()
	t.tween_interval(0.06)
	_da_drumul(t)


func _da_drumul(t: Tween) -> void:
	t.tween_callback(func() -> void:
		_suna(SUNET_TRANTIT, -1.0, 0.82 if _aur else 1.0)
		_izbeste(Vector3(0, 0, -1.1), Vector3(-4.5, 0, 0)))
	t.tween_property(self, "_g_tras", 0.0, 0.035).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)


## Îl scoți din inventar. Roz: vine învârtindu-se pe deget, îl prinzi, tragi închizătorul. Aur: o tură grea pe spate,
## îl arăți pe o parte și armezi cocoșul cu degetul.
func _scoate() -> void:
	var t := _gest_nou()
	if _aur:
		_g_cocos = 0.0
		_g_poz = Vector3(-0.04, 0.02, -0.02)
		_invarte(t, 1.0, 0.42)
		_poza(t, Vector3(-0.05, 0.05, -0.02), Vector3(0.12, 0.45, 0.35), 0.16)
		t.tween_callback(func() -> void:
			_suna(SUNET_COCOS, 0.0, 0.9)
			_suna(SUNET_SCLIPIRE, -7.0)
			_izbeste(Vector3.ZERO, Vector3(3.0, 0, 0)))
		t.tween_property(self, "_g_cocos", 1.0, 0.06)
		t.tween_interval(0.14)
	else:
		_g_poz = Vector3(-0.03, 0.03, -0.02)
		_invarte(t, -2.0, 0.36)
		_poza(t, Vector3(-0.03, 0.03, 0.0), Vector3(0.1, 0.18, 0.4), 0.09)
		_armeaza(t)
		t.tween_interval(0.05)
	_poza(t, Vector3.ZERO, Vector3.ZERO, 0.16)


## Schimbi încărcătorul: îl răsucești, cel gol cade, bați altul în mâner, închizătorul la loc. Rozul se mai și
## învârte o dată pe deget înainte de armat; cel de aur stă cu închizătorul deschis și se închide cu un „ting”.
func _reincarca() -> void:
	var t := _gest_nou()
	# sus și spre mijloc, ca să se vadă și talpa mânerului (pe acolo iese încărcătorul)
	_poza(t, Vector3(-0.09, 0.13, -0.09), Vector3(0.35, 0.35, 0.4), 0.17)
	if _aur:
		t.parallel().tween_property(self, "_g_tras", 1.0, 0.1)
	# cel gol: clic, alunecă afară, apoi cade; se aude pe jos ceva mai târziu
	t.tween_callback(func() -> void:
		_suna(SUNET_MAG_SCOS, -1.0, 0.88 if _aur else 1.0)
		_izbeste(Vector3(-0.3, 0.3, 0), Vector3(0, 0, -5.0)))
	t.tween_property(self, "_g_mag", 0.45, 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	t.parallel().tween_property(self, "_g_mag_rot", 0.7, 0.22).set_ease(Tween.EASE_IN)
	t.tween_callback(func() -> void:
		get_tree().create_timer(0.16, false).timeout.connect(_suna.bind(SUNET_MAG_CAZUT, -10.0, 0.85 if _aur else 1.0)))
	t.tween_interval(0.14)
	# cel nou: vine de jos, se oprește la gura mânerului, apoi îl bați cu palma
	t.tween_property(self, "_g_mag_rot", 0.0, 0.0)
	t.tween_property(self, "_g_mag", 0.045, 0.19).from(0.4).set_ease(Tween.EASE_OUT)
	t.tween_interval(0.04)
	t.tween_property(self, "_g_mag", 0.0, 0.04).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	t.tween_callback(func() -> void:
		_gloante = _incarcator
		_suna(SUNET_MAG_PUS, 0.0, 0.85 if _aur else 1.0)
		_izbeste(Vector3(0, 1.5, 0), Vector3(3.5, 0, 3.0)))
	t.tween_interval(0.12)
	if _aur:
		_poza(t, Vector3(-0.04, 0.05, -0.01), Vector3(0.05, 0.2, 0.15), 0.16)
		_da_drumul(t)
		t.tween_callback(_suna.bind(SUNET_SCLIPIRE, -8.0))
		t.tween_interval(0.1)
	else:
		_poza(t, Vector3(-0.03, 0.03, -0.01), Vector3(0.0, 0.05, 0.05), 0.1)
		_invarte(t, -1.0, 0.24)
		_armeaza(t)
	_poza(t, Vector3.ZERO, Vector3.ZERO, 0.18)


## R cu încărcătorul plin: te dai mare. Pe rând: îl învârți (înainte, apoi înapoi) sau îl admiri pe ambele părți.
func _smecherie() -> void:
	var t := _gest_nou()
	_nr_smecherie += 1
	if _nr_smecherie % 2 == 1:
		_poza(t, Vector3(-0.05, 0.05, -0.03), Vector3.ZERO, 0.12)
		_invarte(t, -2.0 if _aur else -3.0, 0.6 if _aur else 0.5)
		t.tween_interval(0.05)
		_invarte(t, 1.0 if _aur else 2.0, 0.42)
		# îl oprești pe o parte, ca în filme
		_poza(t, Vector3(-0.06, 0.07, 0.0), Vector3(0.05, 0.05, 1.2), 0.14)
		t.tween_callback(_suna.bind(SUNET_SCLIPIRE, -8.0, 0.9 if _aur else 1.25))
		t.tween_interval(0.35)
	else:
		_poza(t, Vector3(-0.1, 0.07, -0.02), Vector3(0.15, 1.15, 0.15), 0.3)
		t.tween_callback(_suna.bind(SUNET_SCLIPIRE, -8.0, 0.9 if _aur else 1.25))
		t.tween_interval(0.4)
		_poza(t, Vector3(-0.08, 0.07, -0.02), Vector3(0.1, -0.95, -0.15), 0.38)
		t.tween_interval(0.25)
		_armeaza(t)
		t.tween_interval(0.08)
	_poza(t, Vector3.ZERO, Vector3.ZERO, 0.22)
