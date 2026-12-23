class_name Trecatori
extends LuptaBoss
## Trecătorii de pe stradă (owner 23.12: „o șansă 1 din 5 să treacă un om sau 2 pe trotuar, oriunde ești”). Îl face
## jucator.gd în orice scenă care are stradă (`STRAZI`).
##  - La `intarziere` s după ce ajungi și apoi la fiecare `la_fiecare` s cât ești afară: `sansa` (prima dată), apoi `sansa_apoi` să treacă unul sau doi, de la
##    un capăt al străzii la celălalt. Fiecare poate fi om, vrăjitoare sau vrăjitor (`sansa_*`). Doar 1 grup deodată.
##  - Nu te bagă în seamă până nu lovești unul. Atunci te atacă pe loc: omul (20 HP) cu pumnii, vrăjitoarea (100 HP) cu
##    mingi de foc, vrăjitorul (120 HP) cu câte două mingi de foc roșii. Dacă cel lovit era însoțit de un om, omul fuge.
##  - Morți: omul și vrăjitoarea cad moale (Ragdoll), vrăjitorul se destramă în particule roșii, ca cel din curtea blocului
##    (VrajitorBoss.destramare). Din toți sar bani (BaniCazuti), cât spune `BANI`.
##  - Viața ta, scutul, „YOU DIED” și Retry sunt cele din LuptaBoss; Retry te pune unde a început bătaia.
##  - Nu vine nimeni (și cine e pe stradă dispare) cât ține o luptă cu un boss, iar la motel și în Town Center abia după ce ai
##    învins boss-ul de acolo (`dupa`).
## Drumul: o hartă de mers făcută la intrarea în scenă din coliziunea ei (ocolesc stâlpii, băncile, zidurile).

## Pentru fiecare scenă: `z` = trotuarele [z, y], `x` = zidurile nevăzute (Limite): exact de acolo apar și acolo dispar (owner 23.12), `afara` = de la ce z ești afară,
## `harta` = z-ul de la și până la care se face harta de mers, `dupa` = marcajul fără de care nu trece nimeni.
const STRAZI := {
	"res://scenes/afara_bloc.tscn": {"z": [[14.6, 0.1], [23.2, 0.1]], "x": [-14.0, 14.0], "afara": 0.0, "harta": [0.0, 24.3]},
	"res://scenes/bar.tscn": {"z": [[1.6, 0.15], [11.8, 0.15]], "x": [-18.0, 17.0], "afara": 0.0, "harta": [-14.0, 14.0]},
	"res://scenes/casino.tscn": {"z": [[1.6, 0.15], [11.8, 0.15]], "x": [-28.5, 28.5], "afara": 0.0, "harta": [-14.0, 14.0]},
	"res://scenes/magazin_arme.tscn": {"z": [[1.6, 0.15], [11.8, 0.15]], "x": [-14.6, 15.5], "afara": 0.0, "harta": [-14.0, 14.0]},
	"res://scenes/casa_lexy.tscn": {"z": [[8.9, 0.14], [18.0, 0.14]], "x": [-30.5, 30.5], "afara": 3.5, "harta": [-4.0, 19.4]},
	"res://scenes/primarie.tscn": {"z": [[7.4, 0.01], [14.6, 0.01]], "x": [-27.5, 27.5], "afara": 0.5, "harta": [-4.0, 15.5]},
	"res://scenes/motel.tscn": {"z": [[17.1, 0.0]], "x": [-32.5, 24.5], "afara": -8.0, "harta": [-10.0, 27.0], "dupa": "warlock_absorbit"},
	"res://scenes/centru.tscn": {"z": [[1.6, 0.15], [11.8, 0.15]], "x": [-21.5, 21.5], "afara": 0.0, "harta": [-14.0, 14.0], "dupa": "jocul_terminat"},
}
const VIATA := {"om": 20, "vrajitoare": 100, "vrajitor": 120}
## Câți dolari cad din fiecare (de la, până la).
const BANI := {"om": [1, 100], "vrajitoare": [1, 120], "vrajitor": [5, 200]}
const APROAPE := 1.1
const RAZA_PUMN := 1.55
const PORNIRE_PUMN := 0.4
const DURATA_PUMN := 0.85
## Cât de departe trage o vrăjitoare / un vrăjitor și de la cât se dă înapoi.
const BATAIE := 15.0
const PREA_APROAPE := 3.5

const PUMN_AER := preload("res://sunete/king_pumn_aer.ogg")
const PUMN_CARNE := preload("res://sunete/gauntlet_lovit.ogg")
const SUNET_CARNE := preload("res://sunete/cutit_carne.ogg")
const SUNET_TIPAT := preload("res://sunete/om_tipat.ogg")
const SUNET_APRINDE := preload("res://sunete/minge_foc_aprinsa.ogg")
const SUNET_MOARE := preload("res://sunete/warlock_moare.ogg")
const ICNETE := [preload("res://sunete/om_icnit_1.ogg"), preload("res://sunete/om_icnit_2.ogg")]

## Șansa să treacă cineva la prima încercare, la `intarziere` s după ce ajungi.
@export_range(0.0, 1.0) var sansa := 0.35
## Șansa la fiecare încercare de după prima. 0,154 = în total 45% să fi venit cineva după 35 s (owner 23.12): 1 - 0,65 × 0,846.
@export_range(0.0, 1.0) var sansa_apoi := 0.154
## La câte secunde se încearcă din nou, cât ești afară; prima dată la `intarziere` s după ce ajungi.
@export var la_fiecare := 30.0
@export var intarziere := 4.0
## Șansa să fie doi, nu unul.
@export var sansa_doi := 0.5
## Cât de des e vrăjitoare / vrăjitor (restul sunt oameni).
@export var sansa_vrajitoare := 0.25
@export var sansa_vrajitor := 0.15
@export var damage_pumn := 8.0
@export var damage_foc_vrajitoare := 12.0
@export var damage_foc_vrajitor := 11.0

var strada := {}
var trecatori: Array[Trecator] = []

var _harta := RID()
var _regiune := RID()
var _plasa: NavigationMesh
var _harta_buna := false
var _ceas := 0.0
var _prima := true  # prima încercare de când ai ajuns
var _distanta := 0.0
var _de_la_lovit := 99.0
var _liniste := 0.0
var _bara_sus := false
var _loc_lupta := Vector3.ZERO
var _alti_bosi: Array[LuptaBoss] = []


## O cheamă jucătorul când intră în scenă.
static func adauga(jucator: Node) -> void:
	if not jucator.is_inside_tree():
		return
	var scena := jucator.get_tree().current_scene
	if scena == null or not STRAZI.has(scena.scene_file_path) or scena.has_node("Trecatori"):
		return
	var t := Trecatori.new()
	t.name = "Trecatori"
	t.strada = STRAZI[scena.scene_file_path]
	scena.add_child(t)


func _ready() -> void:
	culoare = Color(1.0, 0.5, 0.18)
	_pregateste(null)
	_viata_jucator = viata_jucator
	_ceas = intarziere
	for n in get_parent().find_children("*", "", true, false):
		if n is LuptaBoss and n != self:
			_alti_bosi.append(n)
	_fa_harta()


func _exit_tree() -> void:
	for r in [_regiune, _harta]:
		if r.is_valid():
			NavigationServer3D.free_rid(r)


# ---------------------------------------------------------------------------------------------------------------
# Harta de mers
# ---------------------------------------------------------------------------------------------------------------

func _fa_harta() -> void:
	_plasa = NavigationMesh.new()
	_plasa.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	_plasa.geometry_collision_mask = 1
	_plasa.cell_size = 0.15
	_plasa.cell_height = 0.1
	_plasa.agent_radius = 0.3
	_plasa.agent_height = 1.7
	_plasa.agent_max_climb = 0.3
	_plasa.agent_max_slope = 42.0
	var z: Array = strada.harta
	_plasa.filter_baking_aabb = AABB(Vector3(strada.x[0] - 2.0, -0.6, z[0]), Vector3(strada.x[1] - strada.x[0] + 4.0, 4.0, z[1] - z[0]))
	# zidurile nevăzute (Limite) sunt doar pentru tine, iar autobuzele pleacă: nu intră în hartă
	var scoase := {}
	for n in get_parent().find_children("*", "StaticBody3D", true, false):
		if n is AnimatableBody3D or String(n.name).begins_with("Limite"):
			scoase[n] = n.collision_layer
			n.collision_layer = 0
	var sursa := NavigationMeshSourceGeometryData3D.new()
	NavigationServer3D.parse_source_geometry_data(_plasa, sursa, get_parent())
	for n: StaticBody3D in scoase:
		n.collision_layer = scoase[n]
	NavigationServer3D.bake_from_source_geometry_data_async(_plasa, sursa, _harta_gata)


func _harta_gata() -> void:
	if not is_inside_tree():
		return
	_harta = NavigationServer3D.map_create()
	NavigationServer3D.map_set_cell_size(_harta, _plasa.cell_size)
	NavigationServer3D.map_set_cell_height(_harta, _plasa.cell_height)
	NavigationServer3D.map_set_active(_harta, true)
	_regiune = NavigationServer3D.region_create()
	NavigationServer3D.region_set_map(_regiune, _harta)
	NavigationServer3D.region_set_navigation_mesh(_regiune, _plasa)


func _are_harta() -> bool:
	if not _harta_buna:
		_harta_buna = _harta.is_valid() and NavigationServer3D.map_get_iteration_id(_harta) > 0
	return _harta_buna


func _excluse() -> Array[RID]:
	var r: Array[RID] = [_jucator().get_rid()]
	for t in trecatori:
		r.append(t.corp_fizic.get_rid())
	return r


func _podea(p: Vector3) -> float:
	# puțin spre stradă: pe muchia zidului nevăzut raza lovea zidul și trecătorul apărea la 1 m în aer
	p.x = clampf(p.x, strada.x[0] + 0.35, strada.x[1] - 0.35)
	var cerere := PhysicsRayQueryParameters3D.create(p + Vector3.UP * 0.7, p + Vector3.DOWN * 1.2, 1)
	cerere.exclude = _excluse()
	var lovit := get_world_3d().direct_space_state.intersect_ray(cerere)
	return p.y if lovit.is_empty() else (lovit.position as Vector3).y


# ---------------------------------------------------------------------------------------------------------------
# Cine trece
# ---------------------------------------------------------------------------------------------------------------

## O luptă cu un boss (sau scena de dinainte / de după ea) e a lui: strada e goală.
func _e_boss() -> bool:
	for l in _alti_bosi:
		if is_instance_valid(l) and (l._lupta_activa or is_instance_valid(l._boss)):
			return true
	return false


func _in_scena() -> bool:
	return Tranzitie.activa or Dialog.activ or get_tree().get_first_node_in_group(Cutscena.GRUP) != null


func _incearca(delta: float) -> void:
	if not trecatori.is_empty() or _lupta_activa or _in_scena() or not _are_harta() or not _jucator().is_physics_processing():
		return
	if strada.has("dupa") and not Stare.e_marcat(strada.dupa) or _jucator().global_position.z < strada.afara or _e_boss():
		return
	_ceas -= delta
	if _ceas > 0.0:
		return
	_ceas = la_fiecare
	var noroc := sansa if _prima else sansa_apoi
	_prima = false
	if randf() < noroc:
		trimite(2 if randf() < sansa_doi else 1)


func _alege_felul() -> String:
	var x := randf()
	if x < sansa_vrajitor:
		return "vrajitor"
	return "vrajitoare" if x < sansa_vrajitor + sansa_vrajitoare else "om"


## Trimite `cati` trecători pe un trotuar, dintr-un capăt; doi merg unul lângă altul. `fel` gol = la întâmplare.
func trimite(cati: int, fel := "") -> void:
	var trotuar: Array = (strada.z as Array).pick_random()
	# de la un zid nevăzut la celălalt; nu din cel lângă care stai tu
	var de_la: float = strada.x[0]
	var pana_la: float = strada.x[1]
	var eu := _jucator().global_position.x
	if absf(eu - de_la) < 10.0 or (randf() < 0.5 and absf(eu - pana_la) >= 10.0):
		de_la = strada.x[1]
		pana_la = strada.x[0]
	var viteza := randf_range(1.15, 1.45)
	for i in cati:
		var t := Trecator.new()
		add_child(t)
		t.fa(fel if fel != "" else _alege_felul(), self)
		t.viata = VIATA[t.fel]
		t.viteza_mers = viteza
		var z: float = trotuar[0] + (0.3 if i == 0 else -0.3)
		t.global_position = NavigationServer3D.map_get_closest_point(_harta, Vector3(de_la, trotuar[1], z))
		t.global_position.y = _podea(t.global_position)
		t.tinta = Vector3(pana_la, trotuar[1], z)
		t.pune_unghi(atan2(signf(pana_la - de_la), 0.0))
		t.apare()
		trecatori.append(t)


func _goleste_strada() -> void:
	for t in trecatori:
		t.pleaca()
	trecatori.clear()


# ---------------------------------------------------------------------------------------------------------------
# Loviturile tale
# ---------------------------------------------------------------------------------------------------------------

func _distanta_tinta() -> float:
	return _distanta


## O armă de-a ta l-a lovit pe `t` (Trecator.Corp.lovit_de).
func loveste(t: Trecator, arma: String, directie: Vector3, punct: Vector3) -> void:
	if t.mort or t.viata <= 0:
		return
	_distanta = _jucator().global_position.distance_to(t.global_position)
	var damage := _damage_arma(arma)
	t.viata -= damage
	t.tresare(directie, clampf(damage / 25.0, 0.5, 2.0))
	Sunet.reda_la(SUNET_CARNE, punct, Sunet.VOLUM_EFECTE, 0.1)
	if t.fel == "vrajitor":
		_scantei_lovitura(punct, -directie, damage)
	else:
		_sange(punct, directie)
	if t.viata <= 0:
		_moare.call_deferred(t, directie, clampf(damage * 0.55, 9.0, 26.0))
		return
	Sunet.reda_la(sunet_durere_vrajitor() if t.fel == "vrajitor" else ICNETE.pick_random(), t.cap(), Sunet.VOLUM_EFECTE, 0.06, t.voce)
	if t.stare != Trecator.ATACA:
		t.stare = Trecator.ATACA
		t.pauza = 0.1
		t.ceas_drum = 0.0
	elif t.fel == "om":
		# un glonț îl oprește din pumn
		t.atac = -1.0
		t.pauza = maxf(t.pauza, 0.25)
	t.rabdare = 25.0
	t.viteza_vruta *= 0.4
	_sperie(t)


func sunet_durere_vrajitor() -> AudioStream:
	return preload("res://sunete/warlock_durere.ogg")


## Omul care mergea lângă cel lovit o ia la fugă.
func _sperie(lovit: Trecator) -> void:
	for t in trecatori:
		if t != lovit and t.fel == "om" and t.stare == Trecator.TRECE:
			t.stare = Trecator.FUGE
			t.viteza_mers = 3.6
			Sunet.reda_la(SUNET_TIPAT, t.cap(), Sunet.VOLUM_EFECTE - 4.0, 0.05, t.voce)


func _sange(punct: Vector3, directie: Vector3) -> void:
	var s := VrajaAtac.particule(self, 14, 0.5, 0.03, [Color(0.45, 0.06, 0.06), Color(0.25, 0.04, 0.05, 0.0)])
	s.global_position = punct
	s.one_shot = true
	s.explosiveness = 1.0
	s.direction = -directie + Vector3.UP * 0.5
	s.spread = 40.0
	s.initial_velocity_min = 0.8
	s.initial_velocity_max = 2.2
	s.gravity = Vector3(0, -9.8, 0)
	s.emitting = true
	get_tree().create_timer(1.0, false).timeout.connect(s.queue_free)


func _moare(t: Trecator, directie: Vector3, forta: float) -> void:
	if t.mort:
		return
	t.mort = true
	trecatori.erase(t)
	t.corp_fizic.collision_layer = 0
	_sperie(t)
	var piept := t.global_position + Vector3.UP * 1.15
	var dolari := randi_range(BANI[t.fel][0], BANI[t.fel][1])
	BaniCazuti.arunca(self, piept, _loc_bani(t.global_position), dolari * 100)
	if t.boss:
		VrajaAtac.sunet_la(self, SUNET_MOARE, piept, Sunet.VOLUM_EFECTE - 2.0, 10.0, 0.05)
		VrajaAtac.sunet_la(self, SUNET_ABSORBTIE, piept, Sunet.VOLUM_EFECTE - 4.0, 10.0, 0.0)
		t.boss.ridica_mana(0.0, 0.4)
		t.boss.destramare(2.2)
		get_tree().create_timer(7.0, false).timeout.connect(t.queue_free)
		return
	Sunet.reda_la(ICNETE.pick_random(), t.cap(), Sunet.VOLUM_EFECTE, 0.06, t.voce)
	var impuls := (Vector3(directie.x, 0.0, directie.z).normalized() + Vector3.UP * 0.15).normalized() * forta
	var cadavru := Ragdoll.din_model(t.model, impuls, ["Ochi"], 30.0)
	t.queue_free()
	await get_tree().create_timer(0.45, false).timeout
	if is_instance_valid(cadavru):
		Sunet.reda_la(SUNET_CAZUT, cadavru.centru(), Sunet.VOLUM_EFECTE, 0.05)


## Unde cad banii: lângă el, spre tine, unde poți ajunge (nu dincolo de zidurile nevăzute, nu în perete).
func _loc_bani(p: Vector3) -> Vector3:
	var spre := (_jucator().global_position - p) * Vector3(1, 0, 1)
	var loc := p + spre.limit_length(0.8)
	loc.x = clampf(loc.x, strada.x[0] + 0.8, strada.x[1] - 0.8)
	if _are_harta():
		loc = NavigationServer3D.map_get_closest_point(_harta, loc)
	loc.y = _podea(loc)
	return loc


# ---------------------------------------------------------------------------------------------------------------
# Un cadru
# ---------------------------------------------------------------------------------------------------------------

## Poți fi lovit acum? (nu în scene din cod, uși, dialoguri)
func _liber() -> bool:
	return _jucator().is_physics_processing() and not _in_scena()


func _raneste(damage: float, dinspre: Vector3, doboara: bool, impins := 4.0) -> void:
	if not _liber():
		return
	_de_la_lovit = 0.0
	super(damage, dinspre, doboara, impins)


func _process(delta: float) -> void:
	super(delta)
	if _jucator() == null:
		return
	_incearca(delta)
	if trecatori.is_empty() and not _lupta_activa and not _bara_sus:
		return
	if not trecatori.is_empty() and _e_boss():
		_goleste_strada()
	var ataca := trecatori.any(func(t: Trecator) -> bool: return t.stare == Trecator.ATACA)
	var liber := _liber()
	if ataca and liber and not _lupta_activa and not _jos:
		_incepe()
	_liniste = 0.0 if ataca else _liniste + delta
	if _lupta_activa and _liniste > 1.5:
		_opreste()
	for t: Trecator in trecatori.duplicate():
		if t.stare == Trecator.ATACA:
			if not liber or not _lupta_activa:
				_stai(t, delta)
			elif t.fel == "om":
				_bate(t, delta)
			else:
				_vrajeste(t, delta)
		else:
			_trece(t, delta)
	_vindeca(delta)


func _incepe() -> void:
	_runda += 1
	_lupta_activa = true
	_bara_sus = true
	_loc_lupta = _jucator().global_position
	_bara.arata_jucator(_viata_jucator, viata_jucator)


func _opreste() -> void:
	_lupta_activa = false
	_runda += 1


## După 5 secunde fără lovituri, viața îți revine; apoi bara dispare.
func _vindeca(delta: float) -> void:
	_de_la_lovit += delta
	if _lupta_activa or not _bara_sus or _jos:
		return
	if _de_la_lovit > 5.0:
		_viata_jucator = minf(_viata_jucator + delta * 20.0, viata_jucator)
		_bara.viata_jucator(_viata_jucator, viata_jucator)
	if _viata_jucator >= viata_jucator or _e_boss():
		_bara_sus = false
		_viata_jucator = viata_jucator
		_bara.ascunde(0.8)


# ---------------------------------------------------------------------------------------------------------------
# Mersul
# ---------------------------------------------------------------------------------------------------------------

func _intoarce(t: Trecator, incotro: Vector3) -> void:
	if Vector2(incotro.x, incotro.z).length() > 0.05:
		t.spre = atan2(incotro.x, incotro.z)


func _stai(t: Trecator, delta: float) -> void:
	t.atac = -1.0
	_misca(t, Vector3.ZERO, 0.0, delta)


## Pe trotuar, spre capătul celălalt; când trece pe lângă tine îți aruncă o privire.
func _trece(t: Trecator, delta: float) -> void:
	var p := t.global_position
	if absf(t.tinta.x - p.x) < 0.3:
		trecatori.erase(t)
		t.pleaca()
		return
	var ochi := (_jucator().get_node("Cap") as Node3D).global_position
	var d := ochi - t.cap()
	var in_fata := t.global_basis.z.dot(d.normalized()) > 0.1
	t.priveste = ochi if t.stare == Trecator.TRECE and d.length() < 4.5 and in_fata else Vector3.INF
	var pas := _pas_pe_drum(t, t.tinta, delta, 2.5)
	# stai în drumul lui: te ocolește
	var spre_tine := (_jucator().global_position - p) * Vector3(1, 0, 1)
	if spre_tine.length() < 1.6 and pas.length() > 0.01 and spre_tine.normalized().dot(pas.normalized()) > 0.5:
		var lateral := pas.normalized().cross(Vector3.UP)
		if lateral.dot(spre_tine) > 0.0:
			lateral = -lateral
		pas = pas.normalized() + lateral * 1.2
		t.ceas_drum = minf(t.ceas_drum, 0.4)
	_intoarce(t, pas)
	_misca(t, pas, t.viteza_mers, delta)


## Direcția următorului pas pe drumul spre `la`; drumul se reface la `des` secunde.
func _pas_pe_drum(t: Trecator, la: Vector3, delta: float, des := 0.4) -> Vector3:
	var p := t.global_position
	t.ceas_drum -= delta
	if t.ceas_drum <= 0.0:
		t.ceas_drum = des * randf_range(0.8, 1.2)
		t.drum = NavigationServer3D.map_get_path(_harta, p, la, true)
	while not t.drum.is_empty() and Vector2(t.drum[0].x - p.x, t.drum[0].z - p.z).length() < 0.2:
		t.drum.remove_at(0)
	if t.drum.is_empty():
		return Vector3.ZERO
	return (t.drum[0] - p) * Vector3(1, 0, 1)


## Accelerează, se dă la o parte de ceilalți, rămâne pe harta de mers, cu tălpile pe jos.
func _misca(t: Trecator, directie: Vector3, cat: float, delta: float) -> void:
	directie.y = 0.0
	var vrea := cat if directie.length() > 0.02 else 0.0
	var p := t.global_position
	var impins := Vector3.ZERO
	for alt in trecatori:
		var x := (p - alt.global_position) * Vector3(1, 0, 1)
		if alt != t and x.length() < 0.6:
			impins += (x.normalized() if x.length() > 0.01 else Vector3.RIGHT) * (0.6 - x.length()) * 6.0
	t.viteza_vruta = move_toward(t.viteza_vruta, vrea, delta * (9.0 if vrea > t.viteza_vruta else 14.0))
	var nou := p + (directie.normalized() * t.viteza_vruta + impins).limit_length(maxf(cat, 1.4)) * delta
	var pe_harta := NavigationServer3D.map_get_closest_point(_harta, nou + Vector3.UP * 0.1)
	if Vector2(pe_harta.x - nou.x, pe_harta.z - nou.z).length() > 0.1:
		var inapoi := delta * maxf(cat, 1.4) * 1.4  # lin: mai repede se vedea ca o smucitură
		nou.x = move_toward(nou.x, pe_harta.x, inapoi)
		nou.z = move_toward(nou.z, pe_harta.z, inapoi)
	nou.x = clampf(nou.x, strada.x[0], strada.x[1])  # nu trec de zidurile nevăzute
	nou.y = lerpf(p.y, _podea(nou), 1.0 - exp(-delta * 18.0))
	t.global_position = nou
	var real := Vector2(nou.x - p.x, nou.z - p.z).length() / maxf(delta, 0.0001)
	t.viteza = lerpf(t.viteza, minf(real, 6.0), 1.0 - exp(-delta * 12.0))


## I-a trecut furia (nu te mai găsește de mult): își vede de drum.
func _se_satura(t: Trecator, delta: float, te_ajunge: bool) -> bool:
	t.rabdare = 25.0 if te_ajunge else t.rabdare - delta
	if t.rabdare > 0.0:
		return false
	t.stare = Trecator.TRECE
	t.atac = -1.0
	t.ridica_mana(false)
	t.ceas_drum = 0.0
	return true


# ---------------------------------------------------------------------------------------------------------------
# Atacurile lor
# ---------------------------------------------------------------------------------------------------------------

## Omul: vine după tine și dă cu pumnul (ca în club, bataie_club.gd).
func _bate(t: Trecator, delta: float) -> void:
	var j := _jucator()
	var d := j.global_position - t.global_position
	var plan := Vector2(d.x, d.z).length()
	var langa := absf(d.y) < 1.2
	t.priveste = (j.get_node("Cap") as Node3D).global_position
	t.pauza -= delta
	if _se_satura(t, delta, langa and plan < 2.5):
		return
	if t.atac >= 0.0:
		_intoarce(t, d)
		_pumn(t, delta)
		_misca(t, d if plan > 0.95 else Vector3.ZERO, 1.2, delta)
	elif langa and plan < APROAPE + 0.3:
		_intoarce(t, d)
		_misca(t, d if plan > APROAPE else Vector3.ZERO, 1.2, delta)
		if t.pauza <= 0.0:
			t.atac = 0.0
			t.aruncate = 0
			t.mana_care = "S" if t.mana_care == "D" else "D"
	else:
		var pas := _pas_pe_drum(t, j.global_position, delta)
		_intoarce(t, d if langa and plan < 2.2 else pas)
		_misca(t, pas, 3.7, delta)


func _pumn(t: Trecator, delta: float) -> void:
	t.atac += delta
	if t.aruncate == 0 and t.atac >= PORNIRE_PUMN:
		t.aruncate = 1
		var d := _jucator().global_position - t.global_position
		var plan := Vector3(d.x, 0.0, d.z)
		var fata := t.global_basis.z.normalized()
		if absf(d.y) > 1.2 or plan.length() > RAZA_PUMN or (plan.length() > 0.5 and fata.dot(plan.normalized()) < 0.4):
			Sunet.reda_la(PUMN_AER, t.global_position + Vector3.UP * 1.3, Sunet.VOLUM_EFECTE - 6.0, 0.1, 1.15)
		elif ScutJucator.activ:
			_scut_lovit(t.global_position + Vector3.UP * 1.35 + fata * 0.5)
			t.tresare(-fata, 1.0)
			t.pauza = 1.8
		else:
			Sunet.reda(PUMN_CARNE, Sunet.VOLUM_EFECTE - 3.0, 0.1)
			_raneste(damage_pumn, t.global_position, false, 2.5)
	if t.atac >= DURATA_PUMN:
		t.atac = -1.0
		t.pauza = maxf(t.pauza, randf_range(0.5, 1.0))


func _te_vede(t: Trecator) -> bool:
	var cerere := PhysicsRayQueryParameters3D.create(t.global_position + Vector3.UP * 1.4, _piept_jucator(), 1)
	cerere.exclude = _excluse()
	return get_world_3d().direct_space_state.intersect_ray(cerere).is_empty()


## Vrăjitoarea și vrăjitorul: stau la distanță, se mută într-o parte și în alta și aruncă mingi de foc.
func _vrajeste(t: Trecator, delta: float) -> void:
	var j := _jucator()
	var d := (j.global_position - t.global_position) * Vector3(1, 0, 1)
	var plan := d.length()
	t.priveste = (j.get_node("Cap") as Node3D).global_position
	t.pauza -= delta
	var vede := plan < BATAIE and _te_vede(t)
	if _se_satura(t, delta, vede):
		return
	if t.atac >= 0.0:
		_intoarce(t, d)
		_misca(t, Vector3.ZERO, 0.0, delta)
		t.atac += delta
		var cate := 2 if t.fel == "vrajitor" else 1
		if t.aruncate < cate and t.atac >= 0.34 + t.aruncate * 0.3:
			t.aruncate += 1
			_arunca_foc(t)
		if t.atac >= 0.34 + (cate - 1) * 0.3 + 0.3:
			t.atac = -1.0
			t.ridica_mana(false)
			t.pauza = randf_range(1.6, 2.3) if t.fel == "vrajitor" else randf_range(1.2, 1.8)
		return
	if vede:
		_intoarce(t, d)
		if t.pauza <= 0.0:
			t.atac = 0.0
			t.aruncate = 0
			t.ridica_mana(true)
			Sunet.reda_la(SUNET_APRINDE, t.palma(), Sunet.VOLUM_EFECTE - 2.0, 0.08)
			return
		t.ceas_parte -= delta
		if t.ceas_parte <= 0.0:
			t.ceas_parte = randf_range(1.0, 2.2)
			t.parte = -t.parte
		var lateral := d.normalized().cross(Vector3.UP) * t.parte
		_misca(t, -d.normalized() + lateral * 0.4 if plan < PREA_APROAPE else lateral, 1.8 if plan < PREA_APROAPE else 1.1, delta)
	else:
		var pas := _pas_pe_drum(t, j.global_position, delta)
		_intoarce(t, pas)
		_misca(t, pas, 2.6, delta)


## O minge de foc spre tine; se sparge în primul zid sau în pământ, puțin în spatele tău.
func _arunca_foc(t: Trecator) -> void:
	var de_la := t.palma()
	var tinta := _piept_jucator()
	var la := tinta + (tinta - de_la).normalized() * 12.0
	var cerere := PhysicsRayQueryParameters3D.create(de_la, la, 1)
	cerere.exclude = _excluse()
	var lovit := get_world_3d().direct_space_state.intersect_ray(cerere)
	if not lovit.is_empty():
		la = lovit.position
	var rosu := t.fel == "vrajitor"
	culoare = ROSU if rosu else Color(1.0, 0.5, 0.18)
	var v := VrajaAtac.trage(self, de_la, la, "foc_rosu" if rosu else "foc", 0.7, maxf(de_la.distance_to(la) / (15.0 if rosu else 13.0), 0.05), 0.0, false)
	_proiectile.append([v, damage_foc_vrajitor if rosu else damage_foc_vrajitoare, 0.75, _runda])


# ---------------------------------------------------------------------------------------------------------------
# „YOU DIED”
# ---------------------------------------------------------------------------------------------------------------

## Pe negru: strada goală, tu unde a început bătaia.
func _reia_lupta() -> void:
	for t in trecatori:
		t.mort = true
		t.queue_free()
	trecatori.clear()
	_pune_jucatorul(_loc_lupta, _loc_lupta - _jucator().global_basis.z * 3.0)


func _porneste_lupta() -> void:
	_viata_jucator = viata_jucator
	_bara_sus = false
	_ceas = la_fiecare
