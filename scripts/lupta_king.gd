extends LuptaBoss
## King, boxerul cu coroană din ringul clubului de lângă Lexy (club.tscn, nodul `LuptaKing`, owner 22.12).
##  1. Intri în ring (scara dinspre bar) → corzile se închid după tine. Prima dată: cutscene (`_intro`); în clipa în care
##     începe, `MuzicaClub.spre_boss()` trece pe melodia „Club boss”. Replicile sunt ale owner-ului: nu le corecta.
##  2. Lupta (`viata_maxima` 500, owner): doar corp la corp. Fuge după tine în reprize: `rapid` = mai repede decât poți
##     fugi TU acum (se ține cont de Swift Boots și de țigară), apoi obosește și vine mai încet decât tine. Când te ajunge:
##     `_combo` (pumni scurți), `_greu` (te dărâmă; dacă o oprești cu scutul, amețește el). De la distanță: `_corzi` (se
##     aruncă în corzi și vine glonț, drept; dacă te ferești, se amețește de corzile din spatele tău), `_salt` (aterizează
##     pe tine și face val). Sub jumătate se înfurie: mai rapid, combo mai lung. Roșu pe mănuși = vine ceva greu.
##  3. „YOU DIED” → Retry te pune ÎN FAȚA ringului, cu muzica clubului: urci iar când vrei (poți schimba arma sau pleca),
##     iar lupta începe direct, de la „drop”-ul melodiei.
##  4. Învins: KO pe spate, coroana i se rostogolește, „KING DEFEATED”, revine „Club”; rămâne întins acolo (`marcaj_invins`).

@export var muzica: MuzicaClub
@export var lumini: LuminiClub
@export var multime: MultimeClub
## Modelul sălii: piesa `Poarta` (corzile care închid intrarea).
@export var sala: Node3D

@export_group("Marcaje")
@export var marcaj_aparut := "king_a_vorbit"
@export var marcaj_invins := "king_invins"

@export_group("Replici")
@export_multiline var replica_king := "King: This will end briefly."
@export_multiline var replica_ta := "You: Why is everyone so fucking corny bro.."

@export_group("King")
## De câte ori mai repede / mai încet decât fuga ta.
@export var rapid := Vector2(1.18, 1.36)
@export var lent := Vector2(0.58, 0.82)
@export var damage_pumn := 9.0
@export var damage_greu := 24.0
@export var damage_corzi := 26.0
@export var damage_salt := 18.0

## Ringul (tools/blender/club.py: RY, RF, RH).
const CENTRU := Vector3(0.0, 0.9, -4.5)
const LIMITA := 3.45
const COLT_KING := Vector3(0.0, 0.9, -7.4)
const LOC_RETRY := Vector3(0.0, 0.05, 2.9)
const RAZA_PUMN := 1.75
const APROAPE := 1.3
const GONG := preload("res://sunete/ring_gong.ogg")
const PUMN_AER := preload("res://sunete/king_pumn_aer.ogg")
const PUMN_CARNE := preload("res://sunete/gauntlet_lovit.ogg")
const MANUSI := preload("res://sunete/king_manusi.ogg")
const ICNETE := [preload("res://sunete/om_icnit_1.ogg"), preload("res://sunete/om_icnit_2.ogg")]
const PASI := [preload("res://sunete/pas_lemn_1.ogg"), preload("res://sunete/pas_lemn_2.ogg"), preload("res://sunete/pas_lemn_3.ogg"),
	preload("res://sunete/pas_lemn_4.ogg")]
const CAZUT := preload("res://sunete/corp_cazut.ogg")
const CORZI := preload("res://sunete/gard_zanganit.ogg")
const COROANA := preload("res://sunete/metal_coroana.ogg")

var _king: KingBoss
var _poarta: Node3D
var _zid_poarta: CollisionShape3D
## "asteapta" = e în ring și te așteaptă; "scena" = cutscene; "lupta"; "gata" = învins.
var _stare := "asteapta"
var _in_final := false
var _viteza := 0.0
var _viteza_ceruta := 0.0
## Direcția în care merge când nu te urmărește (corzile, lovitura grea); zero = spre tine.
var _directie := Vector3.ZERO
var _afara := 0.0
var _incoltit := 0


func _ready() -> void:
	if _jucator() == null:
		return
	nume_boss = "King"
	culoare = ROSU
	inaltime_piept = 1.35
	ambient_furie = Color(0.45, 0.06, 0.05)
	ceata_furie = Color(0.12, 0.01, 0.01)
	_pregateste(null)
	multime.porneste_bataia(self, sala)
	_poarta = sala.find_child("Poarta", true, false) as Node3D
	_fa_zidul()
	_inchide_ring(false)
	_king = KingBoss.new()
	_fa_boss(_king, COLT_KING, 0.42, 2.1, 1.05)
	_king.plutire = 0.0
	_king.pas.connect(_pas_king)
	# (`_fa_boss` îl întoarce spre tine; până urci în ring stă cu spatele, spre DJ)
	_king.rotation.y = PI
	await get_tree().process_frame
	await get_tree().process_frame
	if Stare.e_marcat(marcaj_invins):
		_stare = "gata"
		_king.ascunde_mantia()
		_king.global_position = CENTRU + Vector3(0.9, 0.0, 0.6)
		_king.rotation.y = 0.6
		_king.prabusire(0.0)
		_king.cade_coroana(CENTRU + Vector3(-0.9, 0.02, 0.9), 0.0)
		_forma_tinta.disabled = true
		return
	if Stare.e_marcat(marcaj_aparut):
		_king.ascunde_mantia()
	# Continue din mijlocul luptei: nu te trezești cu el în cap, urci tu din nou
	if _in_ring(_jucator().global_position, 0.3):
		_pune_jucatorul(LOC_RETRY, CENTRU + Vector3.UP)


## Peretele invizibil din dreptul intrării (corzile `Poarta` n-au coliziune).
func _fa_zidul() -> void:
	var corp := StaticBody3D.new()
	add_child(corp)
	_zid_poarta = CollisionShape3D.new()
	var cutie := BoxShape3D.new()
	cutie.size = Vector3(1.8, 1.8, 0.12)
	_zid_poarta.shape = cutie
	corp.add_child(_zid_poarta)
	corp.position = Vector3(0.0, 1.8, -0.4)


func _inchide_ring(da: bool) -> void:
	if _poarta:
		_poarta.visible = da
	_zid_poarta.set_deferred("disabled", not da)


## E înăuntrul corzilor (cu `margine` metri în plus în afară, minus = mai înăuntru)?
func _in_ring(p: Vector3, margine := 0.0) -> bool:
	return absf(p.x - CENTRU.x) < 4.1 + margine and absf(p.z - CENTRU.z) < 4.1 + margine and p.y > 0.6


func _pas_king() -> void:
	Sunet.reda_la(PASI.pick_random(), _king.global_position, Sunet.VOLUM_EFECTE + (0.0 if _viteza > 3.5 else -5.0), 0.08, 0.62)


# ---------------------------------------------------------------------------------------------------------------
# Intrarea
# ---------------------------------------------------------------------------------------------------------------

func _process(delta: float) -> void:
	super(delta)
	if _stare == "asteapta" and _poate_incepe():
		_intra()


func _poate_incepe() -> bool:
	return is_instance_valid(_king) and _in_ring(_jucator().global_position, -0.75) and not Tranzitie.activa and not Dialog.activ \
		and not Stare.meniu_deschis and _jucator().is_physics_processing()


func _intra() -> void:
	_stare = "scena"
	_inchide_ring(true)
	if Stare.e_marcat(marcaj_aparut):
		muzica.spre_boss(true)
		Sunet.reda_la(GONG, CENTRU + Vector3.UP, Sunet.VOLUM_EFECTE)
		lumini.schimba("lupta")
		multime.schimba("lupta")
		_porneste_lupta()
	else:
		await _intro()


func _intro() -> void:
	var j := _jucator()
	var c := Cutscena.porneste(self)
	_hud(false)
	j.seteaza_purtat(true)
	# clubul se stinge; melodia lui pornește pe următoarea bătaie
	lumini.schimba("intro")
	multime.schimba("lupta")
	muzica.spre_boss()
	Sunet.reda_la(CORZI, CENTRU + Vector3(0, 1.0, 4.0), Sunet.VOLUM_EFECTE - 6.0)
	c.priveste(_piept_boss(), 0.8)
	await get_tree().create_timer(1.0, false).timeout
	# 1. din spatele lui, de jos: mantia, brațele spre public
	_king.triumf(true, 1.2)
	var w := COLT_KING
	_film(w + Vector3(1.9, 0.35, 3.0), w + Vector3.UP * 1.6, 48.0, w + Vector3(-1.4, 0.45, 2.7), 3.4, _king, 1.6)
	await get_tree().create_timer(2.0, false).timeout
	# 2. se întoarce spre tine
	_king.triumf(false, 0.6)
	var spre := j.global_position - w
	create_tween().set_trans(Tween.TRANS_SINE).tween_property(_king, "rotation:y",
		_king.rotation.y + angle_difference(_king.rotation.y, atan2(spre.x, spre.z)), 0.9)
	_king.priveste((j.get_node("Cap") as Node3D).global_position)
	await get_tree().create_timer(0.75, false).timeout
	var fata := Vector3(spre.x, 0, spre.z).normalized()
	var latura := fata.cross(Vector3.UP)
	_film(w + fata * 1.5 + latura * 0.45 + Vector3.UP * 1.75, w + Vector3.UP * 1.95, 42.0, w + fata * 1.15 + latura * 0.2 + Vector3.UP * 1.85, 5.0, _king, 1.98)
	await _spune(replica_king)
	# 3. înapoi în ochii tăi
	_camera_jucator.make_current()
	_priveste_acum(_piept_boss() + Vector3.UP * 0.35)
	await _spune(replica_ta)
	# 4. aruncă mantia, își bate mănușile; gongul cade pe „drop”-ul melodiei, dacă e aproape
	_king.arunca_mantia()
	Sunet.reda_la(PUMN_AER, _piept_boss(), Sunet.VOLUM_EFECTE - 3.0, 0.0, 0.7)
	await get_tree().create_timer(0.45, false).timeout
	_king.bate_manusile()
	get_tree().create_timer(0.3, false).timeout.connect(func() -> void:
		Sunet.reda_la(MANUSI, _piept_boss(), Sunet.VOLUM_EFECTE, 0.05))
	var ramas := muzica.pana_la_drop()
	await get_tree().create_timer(clampf(ramas, 0.6, 2.6), false).timeout
	Stare.marcheaza(marcaj_aparut)
	Sunet.reda_la(GONG, CENTRU + Vector3.UP, Sunet.VOLUM_EFECTE)
	lumini.sclipeste(1.0)
	lumini.schimba("lupta")
	j.seteaza_purtat(false)
	_hud(true)
	c.opreste()
	_porneste_lupta()


func _spune(replica: String) -> void:
	Dialog.spune(PackedStringArray([replica]))
	if Dialog.activ:
		await Dialog.terminat


# ---------------------------------------------------------------------------------------------------------------
# Lupta
# ---------------------------------------------------------------------------------------------------------------

func _porneste_lupta() -> void:
	if _stare == "asteapta" or _lupta_activa:
		return  # după Retry: începe când urci tu în ring (sau ai și urcat deja, cât se lumina ecranul)
	_stare = "lupta"
	_king.ascunde_mantia()
	_viteza = 0.0
	_oprit()
	super()


## Cât de repede poți fugi tu acum (ca în jucator.gd).
func _fuga_ta() -> float:
	var bonus := RoataNoroc.BONUS_GHETE if Stare.are_obiect(RoataNoroc.ID_GHETE) else 1.0
	return float(_jucator().get("viteza_fuga")) * bonus * Tigari.bonus_viteza()


func _spre_tine() -> Vector3:
	var d := _jucator().global_position - _king.global_position
	d.y = 0.0
	return d


func _oprit() -> void:
	_viteza_ceruta = 0.0
	_directie = Vector3.ZERO


## Mersul lui: accelerează (nu pornește dintr-odată), nu trece de corzi și nu intră în tine.
func _physics_process(delta: float) -> void:
	if not is_instance_valid(_king):
		return
	if not _lupta_activa:
		if _stare != "scena":
			_king.viteza = 0.0
		return
	_tine_in_ring(delta)
	_viteza = move_toward(_viteza, _viteza_ceruta, delta * (16.0 if _viteza_ceruta > _viteza else 26.0))
	var spre := _spre_tine()
	var d := _directie if _directie != Vector3.ZERO else spre.normalized()
	var pas_acum := d * _viteza * delta
	if _directie == Vector3.ZERO:
		pas_acum = pas_acum.limit_length(maxf(spre.length() - 1.0, 0.0))
	var inainte := _king.global_position
	var p := inainte + pas_acum
	p.x = clampf(p.x, CENTRU.x - LIMITA, CENTRU.x + LIMITA)
	p.z = clampf(p.z, CENTRU.z - LIMITA, CENTRU.z + LIMITA)
	p.y = CENTRU.y
	_king.global_position = p
	_king.viteza = (p - inainte).length() / delta


## Dacă ai ajuns cumva afară cât ține lupta (Unstuck, o izbitură), te pune la loc între corzi.
func _tine_in_ring(delta: float) -> void:
	var j := _jucator()
	_afara = 0.0 if _in_ring(j.global_position, 0.05) else _afara + delta
	if _afara > 0.4 and not _jos:
		_afara = 0.0
		var p := j.global_position
		j.global_position = Vector3(clampf(p.x, -3.2, 3.2), CENTRU.y + 0.05, clampf(p.z, CENTRU.z - 3.2, CENTRU.z + 3.2))
		j.velocity = Vector3.ZERO


func _intoarce_boss(spre: Vector3, k: float) -> void:
	# în fuga dreaptă și în lovitura grea nu se mai întoarce după tine: de aceea te poți feri
	if _directie != Vector3.ZERO:
		spre = _king.global_position + _directie
		k = maxf(k, 0.25)
	elif _king and (_king.ameteala > 0.3 or _king.mort):
		return
	super(spre, k)


func _lupta() -> void:
	var r := _runda
	_king.obosit = 0.0
	if not await _asteapta(0.5):
		return
	var a_fost_rapid := false
	while r == _runda and _lupta_activa:
		if _faza_doi_ceruta and not _faza_doi:
			await _furia()
			if r != _runda:
				return
		# cât ești pe jos nu te calcă în picioare: se plimbă și te lasă să te ridici
		if _jos:
			_oprit()
			if not await _asteapta(0.25):
				return
			continue
		var departe := _spre_tine().length()
		var zar := randf()
		if departe > 3.2 and zar < (0.42 if _faza_doi else 0.28):
			if randf() < 0.55:
				await _corzi()
			else:
				await _salt()
			a_fost_rapid = true
		else:
			# o repriză rapidă, apoi una înceată (uneori două încete la rând)
			var fuge := not a_fost_rapid and zar < 0.85
			a_fost_rapid = fuge
			await _repriza(fuge)
		if r != _runda:
			return


## O repriză: vine după tine (rapid sau încet) până te ajunge sau i se termină suflul, apoi lovește / gâfâie.
func _repriza(fuge: bool) -> void:
	var r := _runda
	var factor := randf_range(rapid.x, rapid.y) if fuge else randf_range(lent.x, lent.y)
	if _faza_doi:
		factor *= 1.08
	if fuge:
		# te anunță: icnește și i se aprind mănușile
		_voce(1.0)
		create_tween().tween_property(_king, "aprins", 0.55, 0.2)
	var timp := randf_range(1.7, 2.5) if fuge else randf_range(1.6, 2.8)
	var ajuns := false
	while timp > 0.0:
		_viteza_ceruta = _fuga_ta() * factor
		await get_tree().physics_frame
		if r != _runda or not _lupta_activa:
			return
		if get_tree().paused:
			continue
		timp -= get_physics_process_delta_time()
		if _jos:
			break
		if _spre_tine().length() < APROAPE + 0.15:
			ajuns = true
			break
	_oprit()
	if fuge:
		create_tween().tween_property(_king, "aprins", 0.0, 0.3)
	if ajuns and randf() < (0.38 if _faza_doi else 0.3):
		await _greu()
	elif ajuns:
		await _combo()
	elif fuge and not _jos:
		await _gafaie(1.3 if _faza_doi else 1.7)


## A fugit degeaba: își trage sufletul (momentul tău).
func _gafaie(durata: float) -> void:
	_king.obosit = 0.0
	create_tween().tween_property(_king, "obosit", 1.0, 0.25)
	await _asteapta(durata)
	create_tween().tween_property(_king, "obosit", 0.0, 0.25)


func _ameteste(durata: float) -> void:
	_oprit()
	_king.calmeaza()
	await get_tree().create_timer(0.21, false).timeout
	create_tween().tween_property(_king, "ameteala", 1.0, 0.15)
	_voce(0.8)
	await _asteapta(durata)
	create_tween().tween_property(_king, "ameteala", 0.0, 0.3)


func _voce(inaltime: float) -> void:
	Sunet.reda_la(ICNETE.pick_random(), _piept_boss() + Vector3.UP * 0.4, Sunet.VOLUM_EFECTE, 0.06, 0.72 * inaltime)


## Ajunge pumnul la tine? Aproape, în fața lui.
func _te_ajunge(raza: float, con := 0.45) -> bool:
	var d := _spre_tine()
	return d.length() < raza and (d.length() < 0.6 or _king.global_basis.z.dot(d.normalized()) > con)


## Lovitura aterizează (sau nu): scutul o oprește. Întoarce "gol", "scut" sau "lovit".
func _aterizeaza(raza: float, damage: float, doboara: bool, impins: float, con := 0.45) -> String:
	if _jos or not _te_ajunge(raza, con):
		return "gol"
	if ScutJucator.activ:
		_scut_lovit(_king.palma())
		return "scut"
	Sunet.reda(PUMN_CARNE, Sunet.VOLUM_EFECTE, 0.1)
	_raneste(damage, _king.global_position, doboara, impins)
	return "lovit"


## Pumni scurți, stânga-dreapta: 2 (3 în furie), cu câte un pas spre tine între ei.
func _combo() -> void:
	var cati := 3 if _faza_doi else 2
	for i in cati:
		var l := "S" if i % 2 == 0 else "D"
		var armare := 0.3 if i == 0 else 0.2
		_king.pumn(l, armare)
		_viteza_ceruta = _fuga_ta() * 0.55
		if not await _asteapta(armare + 0.05):
			return
		_oprit()
		Sunet.reda_la(PUMN_AER, _king.palma(), Sunet.VOLUM_EFECTE - 3.0, 0.1, 1.15)
		if not await _asteapta(0.04):
			return
		_aterizeaza(RAZA_PUMN, damage_pumn, false, 2.5)
		if not await _asteapta(0.13):
			return
	await _asteapta(0.35 if _faza_doi else 0.6)


## Lovitura grea: se încarcă 0,65 s (mănușile ard), își alege direcția, apoi se aruncă. Te dărâmă; în scut, amețește el.
func _greu() -> void:
	var durata := 0.55 if _faza_doi else 0.7
	_king.incarca(durata)
	_voce(0.85)
	if not await _asteapta(durata * 0.8):
		return
	_directie = _spre_tine().normalized()
	if not await _asteapta(durata * 0.2):
		return
	_king.loveste_greu()
	Sunet.reda_la(PUMN_AER, _king.palma(), Sunet.VOLUM_EFECTE + 2.0, 0.05, 0.75)
	_viteza = 9.0
	_viteza_ceruta = 9.0
	if not await _asteapta(0.12):
		return
	_oprit()
	var cum := _aterizeaza(RAZA_PUMN + 0.25, damage_greu, true, 6.0, 0.6)
	if cum == "scut":
		await _ameteste(1.3)
	else:
		await _asteapta(0.75 if cum == "gol" else 0.5)


## Se aruncă în corzile din spatele lui și vine glonț prin locul în care erai; ratat, îl amețesc corzile din față.
func _corzi() -> void:
	var r := _runda
	var fuga := -_spre_tine().normalized()
	_voce(1.0)
	create_tween().tween_property(_king, "aprins", 1.0, 0.4)
	_directie = fuga
	_viteza_ceruta = 6.5
	var timp := 1.4
	while timp > 0.0 and not _la_corzi(fuga):
		await get_tree().physics_frame
		if r != _runda:
			return
		if not get_tree().paused:
			timp -= get_physics_process_delta_time()
	Sunet.reda_la(CORZI, _king.global_position + Vector3.UP, Sunet.VOLUM_EFECTE - 3.0, 0.1, 0.7)
	_oprit()
	_viteza = 0.0
	if not await _asteapta(0.28):
		return
	# acum alege direcția: de aici încolo merge drept
	_directie = _spre_tine().normalized()
	_king.brat_intins(true)
	_viteza_ceruta = maxf(_fuga_ta() * 1.9, 8.5)
	timp = 1.3
	var a_lovit := "gol"
	while timp > 0.0:
		await get_tree().physics_frame
		if r != _runda:
			return
		if get_tree().paused:
			continue
		timp -= get_physics_process_delta_time()
		if _viteza > 4.0:
			a_lovit = _aterizeaza(1.25, damage_corzi, true, 8.0, 0.2)
			if a_lovit != "gol":
				break
			if _la_corzi(_directie):
				break
	_oprit()
	_king.brat_intins(false)
	create_tween().tween_property(_king, "aprins", 0.0, 0.3)
	if a_lovit == "lovit":
		await _asteapta(0.6)
		return
	if a_lovit == "gol":
		Sunet.reda_la(CORZI, _king.global_position + Vector3.UP, Sunet.VOLUM_EFECTE, 0.1, 0.6)
	await _ameteste(1.6)


func _la_corzi(spre: Vector3) -> bool:
	var p := _king.global_position - CENTRU
	return (absf(p.x) >= LIMITA - 0.05 and signf(p.x) == signf(spre.x) and absf(spre.x) > 0.25) \
		or (absf(p.z) >= LIMITA - 0.05 and signf(p.z) == signf(spre.z) and absf(spre.z) > 0.25)


## Sare unde erai (cercul roșu de pe pânză îți arată locul) și face un val de jur împrejur.
func _salt() -> void:
	var r := _runda
	var tinta := _jucator().global_position
	tinta.x = clampf(tinta.x, -3.0, 3.0)
	tinta.z = clampf(tinta.z, CENTRU.z - 3.0, CENTRU.z + 3.0)
	tinta.y = CENTRU.y
	_oprit()
	_king.salt(0.4, 0.75)
	_voce(0.9)
	var cerc := _inel(tinta + Vector3.UP * 0.05, 1.0, Color(culoare, 0.9))
	cerc.scale = Vector3(0.3, 0.04, 0.3)
	create_tween().tween_property(cerc, "scale", Vector3(1.5, 0.04, 1.5), 1.1)
	VrajaAtac.sunet_la(self, SUNET_CERC, tinta + Vector3.UP, Sunet.VOLUM_EFECTE - 3.0, 8.0, 0.05)
	if not await _asteapta(0.4):
		return
	var zbor := create_tween()
	zbor.tween_property(_king, "global_position", tinta, 0.75)
	if not await _asteapta(0.75):
		zbor.kill()
		return
	if is_instance_valid(cerc):
		cerc.queue_free()
	Sunet.reda_la(CAZUT, tinta, Sunet.VOLUM_EFECTE + 2.0, 0.05, 0.7)
	VrajaAtac.sunet_la(self, SUNET_UNDA_SOC, tinta, Sunet.VOLUM_EFECTE - 4.0, 10.0)
	Zguduire.porneste(_camera_jucator, 0.03, 0.35)
	lumini.sclipeste(0.8)
	_praf(tinta)
	await _val_de_soc(tinta, 2.7, 0.35, damage_salt, r)
	await _asteapta(0.8)


## Sub jumătate: își bate mănușile, urlă, luminile se fac roșii; de aici e mai rapid și lovește de trei ori.
func _furia() -> void:
	_faza_doi = true
	_oprit()
	_king.calmeaza()
	if not await _asteapta(0.25):
		return
	_king.bate_manusile()
	create_tween().tween_property(_king, "aprins", 1.0, 0.4)
	lumini.schimba("furie")
	_tween_cer(0.6, 1.0)
	for i in 2:
		if not await _asteapta(0.3):
			return
		Sunet.reda_la(MANUSI, _piept_boss(), Sunet.VOLUM_EFECTE + 2.0, 0.05)
		_voce(0.75)
		if i == 0:
			_king.bate_manusile()
	Zguduire.porneste(_camera_jucator, 0.02, 0.4)
	if not await _asteapta(0.35):
		return
	create_tween().tween_property(_king, "aprins", 0.0, 0.4)


# ---------------------------------------------------------------------------------------------------------------
# „YOU DIED”, învins
# ---------------------------------------------------------------------------------------------------------------

func _ai_murit() -> void:
	_oprit()
	_viteza = 0.0
	_king.calmeaza()
	_king.triumf(true, 0.8)
	muzica.spre_club(4.0)
	multime.schimba("urale")
	await super()


## Pe negru: tu în fața scării ringului, el înapoi în colțul lui; ringul e iar deschis.
func _reia_lupta() -> void:
	_stare = "asteapta"
	_inchide_ring(false)
	_king.triumf(false, 0.05)
	_king.global_position = COLT_KING
	_king.rotation.y = 0.0
	_king.calmeaza()
	lumini.schimba("club")
	multime.schimba("club")
	_pune_jucatorul(LOC_RETRY, CENTRU + Vector3.UP)


func _la_invins() -> void:
	Stare.marcheaza(marcaj_invins)


## Lupta, cu tot cu scenele ei (cât ține, restul lumii nu se bagă: bataie_club.gd).
func e_ocupat() -> bool:
	return _stare in ["scena", "lupta"] or _in_final


func _finalul(_din_lupta: bool) -> void:
	_stare = "gata"
	_in_final = true
	var j := _jucator()
	var c := Cutscena.porneste(self)
	_hud(false)
	j.seteaza_purtat(true)
	_oprit()
	_king.calmeaza()
	_bara.ascunde(0.4)
	_forma_tinta.set_deferred("disabled", true)
	# (dacă erai jos când l-ai terminat: te ridici)
	create_tween().tween_property(j.get_node("Cap") as Node3D, "position", Vector3(0.0, 1.55, 0.0), 0.5)
	create_tween().tween_property(_camera_jucator, "rotation:z", 0.0, 0.5)
	_jos = false
	Sunet.reda(SUNET_IMPACT, Sunet.VOLUM_EFECTE - 3.0)
	_voce(0.7)
	lumini.schimba("intro")
	muzica.spre_club(7.0)
	c.priveste(_piept_boss(), 0.4)
	# se clatină spre mijlocul ringului (cade pe spate, 2 m: să nu-i iasă capul printre corzi)
	create_tween().tween_property(_king, "ameteala", 1.0, 0.3)
	var spate := -_king.global_basis.z
	var loc := _king.global_position
	loc.x = clampf(loc.x + spate.x * 2.2, -3.3, 3.3) - spate.x * 2.2
	loc.z = clampf(loc.z + spate.z * 2.2, CENTRU.z - 3.3, CENTRU.z + 3.3) - spate.z * 2.2
	loc.x = clampf(loc.x, -LIMITA, LIMITA)
	loc.z = clampf(loc.z, CENTRU.z - LIMITA, CENTRU.z + LIMITA)
	create_tween().set_trans(Tween.TRANS_SINE).tween_property(_king, "global_position", loc, 1.2)
	await get_tree().create_timer(1.3, false).timeout
	var latura := spate.cross(Vector3.UP)
	if absf((loc + latura * 3.0).x) > 3.9 or absf((loc + latura * 3.0).z - CENTRU.z) > 3.9:
		latura = -latura
	var mijloc := loc + spate * 0.9
	_film(mijloc + latura * 2.9 - spate * 0.6 + Vector3.UP * 0.55, mijloc + Vector3.UP * 0.9, 58.0, mijloc + latura * 2.5 + Vector3.UP * 0.4, 5.0, null)
	await get_tree().create_timer(0.35, false).timeout
	var cade := _king.prabusire(0.75)
	await get_tree().create_timer(0.5, false).timeout
	var coroana := loc + spate * 2.0 + latura * 1.3
	coroana.x = clampf(coroana.x, -3.6, 3.6)
	coroana.z = clampf(coroana.z, CENTRU.z - 3.6, CENTRU.z + 3.6)
	coroana.y = CENTRU.y + 0.02
	_king.cade_coroana(coroana, 1.7)
	await cade.finished
	Sunet.reda_la(CAZUT, loc, Sunet.VOLUM_EFECTE + 3.0, 0.0, 0.65)
	_praf(loc + spate * 1.0)
	Zguduire.porneste(_camera_film, 0.03, 0.35)
	lumini.sclipeste(1.0)
	lumini.schimba("final")
	multime.schimba("urale")
	for k in 3:
		get_tree().create_timer(0.1 + k * 0.32, false).timeout.connect(func() -> void:
			Sunet.reda_la(COROANA, coroana, Sunet.VOLUM_EFECTE - 2.0 - k * 5.0, 0.05, 1.0 + k * 0.08))
	Sunet.reda(SUNET_DOBORAT, Sunet.VOLUM_EFECTE)
	get_tree().create_timer(0.6, false).timeout.connect(func() -> void:
		Sunet.reda_la(GONG, CENTRU + Vector3.UP, Sunet.VOLUM_EFECTE))
	await _bara.mesaj("KING DEFEATED", BaraBoss.AURIU, 2.6)
	_tween_cer(0.0, 1.0)
	_camera_jucator.make_current()
	_priveste_acum(loc + spate * 1.0 + Vector3.UP * 0.2)
	_inchide_ring(false)
	lumini.schimba("club")
	j.seteaza_purtat(false)
	_hud(true)
	await c.opreste()
	_in_final = false
	await get_tree().create_timer(6.0, false).timeout
	multime.schimba("club")
