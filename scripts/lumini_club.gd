class_name LuminiClub
extends Node3D
## Luminile clubului (club.tscn, owner 22.12: „flashing lights și nu vreau să se vadă mare lucru”), făcute din cod și duse
## de bătaia muzicii (`MuzicaClub.bataie`):
##  - stroboscopul: CEL MULT o sclipire pe bătaie (2,2 pe secundă; sub 3 pe secundă, limita sub care luminile nu sunt
##    periculoase pentru cei cu epilepsie fotosensibilă — nu o urca), cu pauze, ca întunericul să fie întuneric;
##  - 6 capete mobile (reflectoare care mătură sala prin ceață), evantaiul de lasere, ecranul LED din spatele DJ-ului;
##  - `mod`: "club"; "intro" = totul negru, doar King în lumină; "lupta" = ringul se vede bine, restul e roșu și negru;
##    "furie" = jumătatea a doua a luptei; "final" = King e jos.

const SHADER_ECRAN := preload("res://shaders/ecran_club.gdshader")
const SHADER_RAZA := preload("res://shaders/raza_vraja.gdshader")
const ROSU := Color(1.0, 0.09, 0.07)
const ALB := Color(0.82, 0.92, 1.0)
const MOV := Color(0.55, 0.16, 1.0)
const VERDE := Color(0.15, 1.0, 0.45)
const AURIU := Color(1.0, 0.72, 0.32)
const RING := Vector3(0.0, 0.9, -4.5)

@export var muzica: MuzicaClub
## Modelul sălii (piesa `Lumini` = toate LED-urile).
@export var sala: Node3D

var mod := "club"

var _strob: OmniLight3D
var _strob_jos: OmniLight3D
var _capete: Array[SpotLight3D] = []
var _ring: SpotLight3D
var _ring_contur: Array[OmniLight3D] = []
## Lumina din față (dinspre bar): fără ea King e doar o siluetă, reflectorul mare bate de sus.
var _cheie: SpotLight3D
var _lasere: Array[MeshInstance3D] = []
var _nod_lasere: Node3D
var _mat_laser: ShaderMaterial
var _mat_ecran: ShaderMaterial
var _lumina_ecran: SpotLight3D
var _leduri: GeometryInstance3D
var _sclipire := 0.0
var _ultima_bataie := -1
var _timp := 0.0
## Cât se vede ringul (0..1), lin.
var _k_ring := 0.0


func _ready() -> void:
	# stroboscopul: alb-rece, din tavan peste toată sala; fără umbre (se aprinde câteva cadre)
	_strob = _omni(Vector3(0, 6.6, -6.0), ALB, 26.0, 0.25)
	_strob_jos = _omni(Vector3(0, 6.4, 3.0), ALB, 18.0, 0.1)
	# barul, scara, ieșirea: cât să nu te pierzi
	_omni(Vector3(0, 2.6, 8.6), ROSU, 7.0, 0.3).light_energy = 1.1
	_omni(Vector3(0, 6.7, 7.6), ROSU, 8.0, 0.2).light_energy = 1.7
	for s in [-1.0, 1.0]:
		_omni(Vector3(9.6 * s, 3.4, -0.4), ROSU, 6.0, 0.2).light_energy = 0.55
	# capetele mobile: pe grinda DJ-ului și pe cele de deasupra ringului
	for i in 6:
		var l := SpotLight3D.new()
		l.position = [Vector3(-7.5, 6.4, -11.2), Vector3(7.5, 6.4, -11.2), Vector3(-2.6, 6.4, -11.2), Vector3(2.6, 6.4, -11.2),
			Vector3(-6.0, 6.9, 1.9), Vector3(6.0, 6.9, 1.9)][i]
		l.spot_range = 17.0
		l.spot_angle = 9.0
		l.spot_attenuation = 0.7
		l.spot_angle_attenuation = 0.6
		l.light_volumetric_fog_energy = 7.0
		l.shadow_enabled = i < 2
		add_child(l)
		_capete.append(l)
	# ringul: un reflector mare de sus (cu umbră) și două contururi, să se citească loviturile lui King
	_ring = SpotLight3D.new()
	_ring.position = RING + Vector3(0, 6.3, 0.0)
	_ring.rotation.x = -PI / 2
	_ring.spot_range = 11.0
	_ring.spot_angle = 43.0
	_ring.spot_attenuation = 0.6
	_ring.shadow_enabled = true
	_ring.light_volumetric_fog_energy = 0.45
	add_child(_ring)
	_cheie = SpotLight3D.new()
	_cheie.spot_range = 14.0
	_cheie.spot_angle = 30.0
	_cheie.spot_attenuation = 0.5
	_cheie.light_volumetric_fog_energy = 0.1
	add_child(_cheie)
	_cheie.look_at_from_position(Vector3(1.8, 5.2, 1.6), RING + Vector3(0, 1.2, -1.0))
	for p in [Vector3(-5.2, 3.4, -9.6), Vector3(5.2, 3.4, 0.6)]:
		_ring_contur.append(_omni(p, ROSU, 11.0, 0.2))
	_fa_ecranul()
	_fa_laserele()
	if sala:
		_leduri = sala.find_child("Lumini", true, false) as GeometryInstance3D


func _omni(p: Vector3, culoare: Color, raza: float, ceata: float) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.position = p
	l.light_color = culoare
	l.omni_range = raza
	l.omni_attenuation = 0.9
	l.light_energy = 0.0
	l.light_volumetric_fog_energy = ceata
	add_child(l)
	return l


func _fa_ecranul() -> void:
	var e := MeshInstance3D.new()
	e.name = "Ecran"
	var q := QuadMesh.new()
	q.size = Vector2(10.0, 5.08)
	e.mesh = q
	e.position = Vector3(0, 4.3, -15.86)
	_mat_ecran = ShaderMaterial.new()
	_mat_ecran.shader = SHADER_ECRAN
	e.material_override = _mat_ecran
	e.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(e)
	_lumina_ecran = SpotLight3D.new()
	_lumina_ecran.position = Vector3(0, 4.3, -15.7)
	_lumina_ecran.rotation.y = PI
	_lumina_ecran.spot_range = 13.0
	_lumina_ecran.spot_angle = 65.0
	_lumina_ecran.light_volumetric_fog_energy = 0.5
	add_child(_lumina_ecran)


## Evantaiul: 9 raze subțiri din același punct, deasupra DJ-ului, peste capetele oamenilor.
func _fa_laserele() -> void:
	_nod_lasere = Node3D.new()
	_nod_lasere.position = Vector3(0, 6.2, -11.4)
	add_child(_nod_lasere)
	_mat_laser = ShaderMaterial.new()
	_mat_laser.shader = preload("res://shaders/laser_club.gdshader")
	for i in 9:
		var m := MeshInstance3D.new()
		var c := CylinderMesh.new()
		c.top_radius = 0.012
		c.bottom_radius = 0.02
		c.height = 24.0
		c.radial_segments = 5
		c.rings = 1
		c.cap_top = false
		c.cap_bottom = false
		m.mesh = c
		m.material_override = _mat_laser
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_nod_lasere.add_child(m)
		_lasere.append(m)


func schimba(nou: String) -> void:
	mod = nou


## O sclipire cerută de luptă (King lovește pământul, cade).
func sclipeste(putere := 1.0) -> void:
	_sclipire = maxf(_sclipire, putere)


func _process(delta: float) -> void:
	if muzica == null:
		return
	_timp += delta
	var b := muzica.bataie()
	var nr := int(floor(b))
	var faza := fposmod(b, 1.0)
	var puls := pow(1.0 - faza, 3.0)
	if nr != _ultima_bataie:
		_ultima_bataie = nr
		_bataie_noua(nr)
	_sclipire = move_toward(_sclipire, 0.0, delta * 9.0)
	var lupta := mod == "lupta" or mod == "furie"
	_strob.light_energy = _sclipire * (2.6 if lupta else 5.5)
	_strob_jos.light_energy = _sclipire * (0.8 if lupta else 2.6)
	_misca_capetele(b, puls, delta)
	_misca_laserele(b)
	# ringul
	var tinta := 0.16 if mod == "club" else (0.75 if mod == "intro" else 1.0)
	_k_ring = move_toward(_k_ring, tinta, delta * (4.0 if mod == "intro" else 1.5))
	_ring.light_color = _ring.light_color.lerp(ROSU.lerp(ALB, 0.25) if mod == "furie" else (ROSU if mod == "club" else AURIU.lerp(ALB, 0.45)), delta * 4.0)
	_ring.light_energy = 7.0 * _k_ring * (0.85 + 0.25 * puls)
	_cheie.light_color = _ring.light_color
	_cheie.light_energy = 2.6 * maxf(_k_ring - 0.16, 0.0)
	for i in 2:
		_ring_contur[i].light_color = ROSU if mod != "final" else AURIU
		_ring_contur[i].light_energy = (0.0 if mod == "intro" else 2.4) * _k_ring * (0.7 + 0.6 * (puls if nr % 2 == i else 0.2))
	# ecranul
	var ecran := 0.0 if mod == "intro" else 1.0
	var acum: float = _mat_ecran.get_shader_parameter("putere") if _mat_ecran.get_shader_parameter("putere") != null else 1.0
	_mat_ecran.set_shader_parameter("putere", move_toward(acum, ecran, delta * 3.0))
	_mat_ecran.set_shader_parameter("bataie", b)
	_lumina_ecran.light_energy = 1.6 * (0.25 + 0.75 * puls) * acum
	_lumina_ecran.light_color = _culoare_sala(nr)
	if _leduri:
		_leduri.set_instance_shader_parameter("stralucire", (0.4 if mod == "intro" else 1.3) + 1.6 * puls)


## Pe fiecare bătaie: stroboscopul (dacă e rândul lui) și, din 16 în 16, alt desen pe ecran.
func _bataie_noua(nr: int) -> void:
	var in_fraza := posmod(nr, 32)
	match mod:
		"club":
			# 8 bătăi de sclipiri din 32, una la două bătăi în rest pe a doua jumătate: mai mult întuneric decât lumină
			if in_fraza >= 24 or (in_fraza >= 8 and in_fraza < 16 and nr % 2 == 0):
				_sclipire = 1.0
		"lupta":
			if in_fraza % 8 == 0:
				_sclipire = 0.6
		"furie":
			if in_fraza % 2 == 0:
				_sclipire = 0.7
		"final":
			_sclipire = 0.8 if nr % 2 == 0 else 0.0
	var fraza := posmod(floori(nr / 16.0), 5)
	_mat_ecran.set_shader_parameter("mod_ecran", 9 if mod != "club" else [0, 1, 4, 2, 3][fraza])
	var c := _culoare_sala(nr)
	_mat_ecran.set_shader_parameter("culoare", Vector3(c.r, c.g, c.b))


func _culoare_sala(nr: int) -> Color:
	if mod == "lupta" or mod == "furie" or mod == "intro":
		return ROSU
	if mod == "final":
		return AURIU
	return [ROSU, ROSU, ALB, MOV][posmod(floori(nr / 32.0), 4)]


func _misca_capetele(b: float, puls: float, _delta: float) -> void:
	var nr := int(floor(b))
	for i in _capete.size():
		var l := _capete[i]
		var u := b * TAU / 16.0 + i * 1.1
		var tinta: Vector3
		var energie := 0.0
		match mod:
			"club":
				tinta = Vector3(sin(u) * 8.5, 0.0, -5.0 + cos(u * 0.7 + i) * 8.0)
				# pe rând: nu toate odată
				energie = 9.0 * (0.35 + 0.65 * puls) if posmod(nr + i, 3) != 0 else 0.0
			"intro":
				energie = 0.0
				tinta = RING
			_:
				tinta = RING + Vector3(sin(u) * 6.5, -0.9, cos(u + i * 2.0) * 6.5)
				energie = 5.0 * puls if posmod(nr + i, 2) == 0 else 0.0
		l.look_at_from_position(l.position, tinta, Vector3.FORWARD if absf(tinta.x - l.position.x) < 0.01 and absf(tinta.z - l.position.z) < 0.01 else Vector3.UP)
		l.light_energy = energie
		l.light_color = _culoare_sala(nr) if i % 2 == 0 else (MOV if mod == "club" else ROSU)


func _misca_laserele(b: float) -> void:
	var fraza := posmod(floori(b / 16.0), 4)
	var pornite := (mod == "club" and fraza % 2 == 1) or mod == "furie" or mod == "final"
	_nod_lasere.visible = pornite
	if not pornite:
		return
	var c := VERDE if mod == "club" else (AURIU if mod == "final" else ROSU)
	_mat_laser.set_shader_parameter("culoare", c)
	var deschidere := 0.75 + 0.35 * sin(b * TAU / 8.0)
	var inclinare := 0.06 + 0.13 * sin(b * TAU / 16.0)
	for i in _lasere.size():
		var a := (float(i) / (_lasere.size() - 1) - 0.5) * 2.0 * deschidere
		var d := Vector3(sin(a), -inclinare, cos(a)).normalized()
		_lasere[i].transform = Transform3D(Basis(Quaternion(Vector3.DOWN, d)), d * 12.0)
