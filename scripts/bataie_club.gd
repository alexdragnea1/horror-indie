class_name BataieClub
extends LuptaBoss
## Bătaia cu lumea din club (owner 23.12: „să poți să omori toți oamenii din club, au câte 20 HP, și dacă tragi în cineva
## vine după tine să îți dea damage, doar melee”). Îl face MultimeClub (multime_club.gd), care ține oamenii și dansul lor.
##  - Fiecare om are `VIATA` HP și ia damage-ul armelor de la boși (`LuptaBoss.damage_*`: pistolul roz 15 = două gloanțe).
##    Cine moare cade moale (Ragdoll) și rămâne mort: marcajul `MARCAJ` ține lista; când revii în club nu mai e acolo.
##  - Pe cine ai rănit vine după tine, pe drumul lui (harta de mers se face din coliziunea sălii, la intrare: scări, bar,
##    balcon; DJ-ul sare de pe scenă), și dă cu pumnul când te ajunge. Fuge mai încet decât fuga ta, mai repede decât mersul.
##    Scutul îi oprește pumnul și îl face să se dea înapoi. Cel mult `DEODATA` dau în același timp, restul așteaptă la rând.
##  - Viața ta, roșul de pe ecran, „YOU DIED” și Retry sunt cele din LuptaBoss; Retry te pune la intrare, iar lumea se
##    liniștește (morții rămân morți). După ce scapi de ei, viața îți revine singură.
##  - Cât ții lupta cu King nu vine nimeni: cine te urmărea se întoarce la dans.

const VIATA := 20
const MARCAJ := "club_morti"
const DEODATA := 3
## De la cât se oprește lângă tine și de la cât te ajunge pumnul.
const APROAPE := 1.1
const RAZA_PUMN := 1.55
const PORNIRE_PUMN := 0.4
const DURATA_PUMN := 0.85
const SOSIRE := Vector3(0.0, 4.25, 8.9)
## Marginea platformei ringului: cât King trăiește, ringul e al lui.
const RING := Vector3(0.0, 0.9, -4.5)
const RING_LAT := 4.75

const PUMN_AER := preload("res://sunete/king_pumn_aer.ogg")
const PUMN_CARNE := preload("res://sunete/gauntlet_lovit.ogg")
const SUNET_CARNE := preload("res://sunete/cutit_carne.ogg")
const ICNETE := [preload("res://sunete/om_icnit_1.ogg"), preload("res://sunete/om_icnit_2.ogg")]
const PASI := [preload("res://sunete/pas_beton_1.ogg"), preload("res://sunete/pas_beton_2.ogg"), preload("res://sunete/pas_beton_3.ogg"),
	preload("res://sunete/pas_beton_4.ogg")]

var multime: MultimeClub
var king: LuptaBoss
var sala: Node3D

var _harta := RID()
var _regiune := RID()
var _plasa: NavigationMesh
var _harta_buna := false
var _corpuri_oameni: Array[RID] = []
var _distanta := 0.0
var _de_la_lovit := 99.0
var _liniste := 0.0
var _bara_sus := false
var _drumuri := 0
var _cadru := 0
## Cei care au ajuns la 0 HP: cad câte doi pe cadru (o rachetă poate omorî zece deodată).
var _cad: Array = []


func _ready() -> void:
	if _jucator() == null:
		return
	culoare = ROSU
	_pregateste(null)
	_viata_jucator = viata_jucator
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
	_plasa.cell_size = 0.12
	_plasa.cell_height = 0.1
	_plasa.agent_radius = 0.36
	_plasa.agent_height = 1.7
	_plasa.agent_max_climb = 0.3
	_plasa.agent_max_slope = 42.0
	var sursa := NavigationMeshSourceGeometryData3D.new()
	NavigationServer3D.parse_source_geometry_data(_plasa, sursa, sala)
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


## Podeaua de sub `p` (fără oameni și fără tine).
func _podea(p: Vector3) -> float:
	var cerere := PhysicsRayQueryParameters3D.create(p + Vector3.UP * 0.7, p + Vector3.DOWN * 1.2)
	cerere.exclude = _corpuri_oameni + [_jucator().get_rid()]
	var lovit := get_world_3d().direct_space_state.intersect_ray(cerere)
	return p.y if lovit.is_empty() else (lovit.position as Vector3).y


# ---------------------------------------------------------------------------------------------------------------
# Loviturile tale
# ---------------------------------------------------------------------------------------------------------------

func adauga_corp(corp: CollisionObject3D) -> void:
	_corpuri_oameni.append(corp.get_rid())


func _distanta_tinta() -> float:
	return _distanta


## O armă de-a ta l-a lovit pe `o` (CorpOm.lovit_de).
func loveste_om(o: MultimeClub.Om, arma: String, directie: Vector3, punct: Vector3) -> void:
	if o.viata <= 0:
		return
	_distanta = _jucator().global_position.distance_to(o.nod.global_position)
	var damage := _damage_arma(arma)
	o.viata -= damage
	var d := o.nod.global_basis.inverse() * directie
	o.lovit.loveste(Vector3(d.z * 0.3, 0.0, -d.x * 0.24).limit_length(0.4), 16.0)
	Sunet.reda_la(SUNET_CARNE, punct, Sunet.VOLUM_EFECTE, 0.1)
	_sange(punct, directie)
	if o.viata <= 0:
		_cad.append([o, directie, clampf(damage * 0.55, 9.0, 26.0)])
		return
	Sunet.reda_la(ICNETE.pick_random(), o.nod.global_position + Vector3.UP * 1.6, Sunet.VOLUM_EFECTE, 0.06, o.voce)
	# un glonț îl oprește din pumn; apoi vine după tine
	o.atac = -1.0
	o.pauza = maxf(o.pauza, 0.25)
	o.viteza *= 0.4
	o.stare = MultimeClub.VINE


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


func _moare(o: MultimeClub.Om, directie: Vector3, forta: float) -> void:
	var morti: Array = (Stare.valoare_marcaj(MARCAJ, []) as Array).duplicate()
	morti.append(o.numar)
	Stare.marcheaza(MARCAJ, morti)
	_corpuri_oameni.erase(o.corp_fizic.get_rid())
	multime.scoate(o)
	var impuls := (Vector3(directie.x, 0.0, directie.z).normalized() + Vector3.UP * 0.15).normalized() * forta
	var cadavru := Ragdoll.din_model(o.model, impuls, [], 30.0)
	o.nod.queue_free()
	await get_tree().create_timer(0.45, false).timeout
	if is_instance_valid(cadavru):
		Sunet.reda_la(SUNET_CAZUT, cadavru.centru(), Sunet.VOLUM_EFECTE, 0.05)


# ---------------------------------------------------------------------------------------------------------------
# Urmărirea
# ---------------------------------------------------------------------------------------------------------------

## Lupta cu King (cu tot cu scena de dinainte și cu finalul) e a lui: ceilalți stau deoparte.
func _e_cu_king() -> bool:
	return is_instance_valid(king) and king.call("e_ocupat")


## Poți fi lovit acum? (nu în scene din cod, uși, dialoguri)
func _liber() -> bool:
	return _jucator().is_physics_processing() and not Tranzitie.activa and not Dialog.activ and not _e_cu_king()


func _process(delta: float) -> void:
	super(delta)
	if multime == null or _jucator() == null:
		return
	_drumuri = 0
	_cadru += 1
	for i in mini(_cad.size(), 2):
		var c: Array = _cad.pop_front()
		_moare(c[0], c[1], c[2])
	var cu_king := _e_cu_king()
	var liber := _liber()
	var vin := 0
	var dau := 0
	for o in multime.oameni():
		if o.stare == MultimeClub.VINE:
			vin += 1
			dau += int(o.atac >= 0.0)
	if cu_king and _lupta_activa:
		# ai urcat la King: cei care te urmăreau se întorc la dans
		for o in multime.oameni():
			if o.stare == MultimeClub.VINE:
				_du_te_acasa(o)
		_opreste()
	elif vin > 0 and liber and not _lupta_activa:
		_incepe()
	_liniste = 0.0 if vin > 0 else _liniste + delta
	if _lupta_activa and _liniste > 1.5:
		_opreste()
	for o in multime.oameni():
		if o.sare >= 0.0:
			_zboara(o, delta)
		elif o.stare == MultimeClub.VINE:
			if cu_king:
				# rănit cât te bați cu King: așteaptă pe loc până se termină
				_pe_loc(o, delta)
			else:
				dau += _vine(o, delta, liber, dau)
		elif o.stare == MultimeClub.ACASA:
			_spre_casa(o, delta)
	_vindeca(delta)


func _incepe() -> void:
	_runda += 1
	_lupta_activa = true
	_bara_sus = true
	_bara.arata_jucator(_viata_jucator, viata_jucator)


func _opreste() -> void:
	_lupta_activa = false
	_runda += 1


## După 5 secunde fără pumni, cu toți potoliți, viața îți revine; apoi bara dispare.
func _vindeca(delta: float) -> void:
	_de_la_lovit += delta
	if _lupta_activa or not _bara_sus or _jos:
		return
	if _de_la_lovit > 5.0:
		_viata_jucator = minf(_viata_jucator + delta * 20.0, viata_jucator)
		_bara.viata_jucator(_viata_jucator, viata_jucator)
	if _viata_jucator >= viata_jucator or _e_cu_king():
		_bara_sus = false
		_viata_jucator = viata_jucator
		_bara.ascunde(0.8)


func _pe_loc(o: MultimeClub.Om, delta: float) -> void:
	o.atac = -1.0
	o.viteza = move_toward(o.viteza, 0.0, delta * 12.0)


func _intoarce(o: MultimeClub.Om, spre: Vector3) -> void:
	if Vector2(spre.x, spre.z).length() > 0.05:
		o.spre = atan2(spre.x, spre.z)


## Un cadru din urmărire. Întoarce 1 dacă tocmai a pornit un pumn.
func _vine(o: MultimeClub.Om, delta: float, liber: bool, dau: int) -> int:
	var j := _jucator()
	var d := j.global_position - o.nod.global_position
	var plan := Vector2(d.x, d.z).length()
	var langa := absf(d.y) < 1.2
	if not liber or not _are_harta():
		_pe_loc(o, delta)
		return 0
	o.pauza -= delta
	if o.atac >= 0.0:
		_intoarce(o, d)
		_pumn(o, delta)
		# un pas mic odată cu pumnul
		_misca(o, d if plan > 0.95 else Vector3.ZERO, 1.2, delta)
		return 0
	if langa and plan < RAZA_PUMN - 0.15 and o.pauza <= 0.0 and dau < DEODATA:
		o.atac = 0.0
		o.a_dat = false
		o.mana_care = "S" if o.mana_care == "D" else "D"
		return 1
	if langa and plan < APROAPE:
		_intoarce(o, d)
		_misca(o, Vector3.ZERO, 0.0, delta)
		return 0
	var pas := _pas_pe_drum(o, j.global_position, delta)
	_intoarce(o, d if langa and plan < 2.2 else pas)
	_misca(o, pas, o.viteza_max, delta)
	return 0


## Direcția următorului pas pe drumul spre `tinta` (drumul se reface de câteva ori pe secundă).
func _pas_pe_drum(o: MultimeClub.Om, tinta: Vector3, delta: float) -> Vector3:
	var p := o.nod.global_position
	o.ceas_drum -= delta
	if o.ceas_drum <= 0.0 and _drumuri < 2:  # (cel mult două drumuri noi pe cadru, să nu sacadeze când vin mulți)
		_drumuri += 1
		o.ceas_drum = randf_range(0.3, 0.5)
		o.drum = NavigationServer3D.map_get_path(_harta, p, tinta, true)
		# DJ-ul: de pe scenă nu se coboară pe picioare; sare de pe margine, spre sală
		if p.z < -12.5 and p.y > 0.7 and tinta.z > -12.6:
			var jos := Vector3(clampf(lerpf(p.x, tinta.x, 0.25), -4.4, 4.4), 0.0, -11.9)
			if absf(p.z + 13.0) < 0.35 or o.drum.size() < 2 or o.drum[-1].distance_to(p) < 0.3:
				_sari(o, NavigationServer3D.map_get_closest_point(_harta, jos))
				return Vector3.ZERO
	while not o.drum.is_empty() and Vector2(o.drum[0].x - p.x, o.drum[0].z - p.z).length() < 0.2:
		o.drum.remove_at(0)
	if o.drum.is_empty():
		return Vector3.ZERO
	var d := o.drum[0] - p
	return Vector3(d.x, 0.0, d.z)


## Mersul: accelerează, se dă la o parte de ceilalți, rămâne pe harta de mers, cu tălpile pe podea.
func _misca(o: MultimeClub.Om, directie: Vector3, viteza: float, delta: float) -> void:
	directie.y = 0.0
	var vrea := viteza if directie.length() > 0.02 else 0.0
	var p := o.nod.position
	var fata := directie.normalized()
	var impins := Vector3.ZERO
	for alt in multime.oameni():
		var x := p - alt.nod.position
		if absf(x.x) > 0.75 or absf(x.z) > 0.75 or alt == o or absf(x.y) > 1.0:
			continue
		if alt.stare == MultimeClub.LINISTIT and vrea == 0.0:
			continue
		x.y = 0.0
		var cat := x.length()
		if cat < 0.62:
			# îl ocolește: împins înapoi și puțin într-o parte (altfel doi care vin cap în cap se blochează)
			var n := x / cat if cat > 0.01 else Vector3.RIGHT.rotated(Vector3.UP, o.saminta)
			impins += (n + n.cross(Vector3.UP) * 0.4) * (0.62 - cat) * 9.0
		if alt.stare == MultimeClub.VINE and alt.viteza < 1.0 and cat < 0.75 and x.dot(fata) < -0.3 * cat:
			vrea = minf(vrea, 0.5)  # rândul din față stă: nu împinge în el, așteaptă
	o.viteza_vruta = move_toward(o.viteza_vruta, vrea, delta * (9.0 if vrea > o.viteza_vruta else 16.0))
	var nou := p + (fata * o.viteza_vruta + impins).limit_length(maxf(viteza, 1.4)) * delta
	# harta stă cu ~15 cm peste podea; pe pante cel mai apropiat punct cade puțin în spate, deci sub 12 cm nu contează
	# (întrebată pe rând, o dată la trei cadre de fiecare om)
	if (_cadru + o.numar) % 3 == 0:
		var pe_harta := NavigationServer3D.map_get_closest_point(_harta, nou + Vector3.UP * 0.15)
		o.abatut = pe_harta if Vector2(pe_harta.x - nou.x, pe_harta.z - nou.z).length() > 0.12 else Vector3.INF
	if o.abatut != Vector3.INF:
		nou.x = move_toward(nou.x, o.abatut.x, delta * 6.0)
		nou.z = move_toward(nou.z, o.abatut.z, delta * 6.0)
	if not Stare.e_marcat("king_invins") and absf(nou.x - RING.x) < RING_LAT and absf(nou.z - RING.z) < RING_LAT and nou.y > 0.6 and nou.y < 3.0:
		nou = p  # ringul e al lui King
	nou.y = lerpf(p.y, _podea(nou), 1.0 - exp(-delta * 18.0))
	o.nod.global_position = nou
	var real := Vector2(nou.x - p.x, nou.z - p.z).length() / maxf(delta, 0.0001)
	o.viteza = lerpf(o.viteza, real, 1.0 - exp(-delta * 12.0))


# ------------------------------------------------------------------------------------------------ săritura (DJ-ul)

func _sari(o: MultimeClub.Om, la: Vector3) -> void:
	o.sare = 0.0
	o.sare_de = o.nod.global_position
	o.sare_la = la
	_intoarce(o, la - o.sare_de)
	o.drum.clear()


func _zboara(o: MultimeClub.Om, delta: float) -> void:
	o.sare += delta / 0.62
	var k := minf(o.sare, 1.0)
	var p := o.sare_de.lerp(o.sare_la, k)
	p.y = lerpf(o.sare_de.y, o.sare_la.y, k * k) + 0.55 * 4.0 * k * (1.0 - k)
	o.nod.global_position = p
	o.viteza = 0.0
	if o.sare >= 1.0:
		o.sare = -1.0
		o.ceas_drum = 0.0
		Sunet.reda_la(PASI.pick_random(), p, Sunet.VOLUM_EFECTE, 0.05, 0.7)


# ------------------------------------------------------------------------------------------------ pumnul

func _pumn(o: MultimeClub.Om, delta: float) -> void:
	o.atac += delta
	if not o.a_dat and o.atac >= PORNIRE_PUMN:
		o.a_dat = true
		var j := _jucator()
		var d := j.global_position - o.nod.global_position
		var plan := Vector3(d.x, 0.0, d.z)
		var fata := o.nod.global_basis.z.normalized()
		if absf(d.y) > 1.2 or plan.length() > RAZA_PUMN or (plan.length() > 0.5 and fata.dot(plan.normalized()) < 0.4):
			Sunet.reda_la(PUMN_AER, o.nod.global_position + Vector3.UP * 1.3, Sunet.VOLUM_EFECTE - 6.0, 0.1, 1.15)
		elif ScutJucator.activ:
			_scut_lovit(o.nod.global_position + Vector3.UP * 1.35 + fata * 0.5)
			o.lovit.loveste(Vector3(-0.38, 0.0, 0.0), 14.0)
			o.pauza = 1.8
		else:
			Sunet.reda(PUMN_CARNE, Sunet.VOLUM_EFECTE - 3.0, 0.1)
			_de_la_lovit = 0.0
			_raneste(o.damage, o.nod.global_position, false, 2.5)
	if o.atac >= DURATA_PUMN:
		o.atac = -1.0
		o.pauza = maxf(o.pauza, randf_range(0.5, 1.1))


# ------------------------------------------------------------------------------------------------ înapoi la dans

func _du_te_acasa(o: MultimeClub.Om) -> void:
	o.atac = -1.0
	o.ceas_drum = 0.0
	o.stare = MultimeClub.ACASA


func _spre_casa(o: MultimeClub.Om, delta: float) -> void:
	if not _are_harta():
		return
	var p := o.nod.global_position
	var d := o.acasa - p
	var plan := Vector2(d.x, d.z).length()
	# locul DJ-ului e sus, pe scenă: sare înapoi
	if d.y > 0.7 and d.y < 1.4 and p.z < -11.0 and p.z > -12.6:
		_sari(o, Vector3(clampf(p.x, -4.0, 4.0), o.acasa.y, -13.05))
		return
	if plan < 0.3 and absf(d.y) < 0.4:
		o.nod.global_position = p.move_toward(o.acasa, delta * 0.8)
		_pe_loc(o, delta)
		o.spre = o.unghi
		if p.distance_to(o.acasa) < 0.02:
			o.stare = MultimeClub.LINISTIT
		return
	var tinta := o.acasa
	if d.y > 0.7 and d.y < 1.4:
		tinta = Vector3(0.0, 0.0, -11.9)
	var pas := _pas_pe_drum(o, tinta, delta)
	_intoarce(o, pas if pas != Vector3.ZERO else d)
	_misca(o, pas if pas != Vector3.ZERO else d, 1.9, delta)


# ---------------------------------------------------------------------------------------------------------------
# „YOU DIED”
# ---------------------------------------------------------------------------------------------------------------

## Pe negru: tu la intrare, ei la locurile lor (morții rămân morți).
func _reia_lupta() -> void:
	multime.linisteste()
	_pune_jucatorul(SOSIRE, Vector3(0.0, SOSIRE.y, 0.0))


func _porneste_lupta() -> void:
	_viata_jucator = viata_jucator
	_bara_sus = false
