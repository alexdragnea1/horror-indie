extends Node3D
## Un om spânzurat de mâini în camera de tortură din subsolul conacului (owner 12.10, conac_interior.tscn, `Spanzurati`).
## Nodul stă în cârligul grinzii (unde se termină frânghia); copilul `Model` = spanzurat_N.glb (casino_oameni.om, cu
## frânghia până la 2,28 m deasupra tălpilor, deci `Model` e la y = -2,28). Se leagănă încet și se răsucește pe frânghie,
## capul îi atârnă în piept; din când în când geme și ridică puțin capul (mai des când ești aproape).
##
## **Sfoara se poate rupe** (owner 23.12): o împuști (orice armă; ținta `Sfoara`, de la cârlig la încheieturi) și pornește
## scena `_elibereaza`: cade în genunchi, cu mâinile încă legate, își ridică privirea spre tine, iar una dintre vrăjitoarele
## de lângă masă (`GrupTortura`, grup_vrajitoare.gd) se întoarce și îl omoară cu o vrajă. Marcajul `spanzuratN_mort`:
## la întoarcere zace pe jos, sub capătul rupt al sforii. Fiecare om are scena lui.

@export var gemete: Array[AudioStream] = []
@export var volum := -12.0
## Cât de des geme (secunde, între cele două valori).
@export var pauza_geamat := Vector2(7.0, 18.0)

const PODEA := -4.2
const CARLIG := 2.28  # deasupra tălpilor, în model
const SFOARA_RUPTA := preload("res://sunete/papusa_sfoara.ogg")
const CAZUT := preload("res://sunete/papusa_cade.ogg")
const TIPAT := preload("res://sunete/om_tipat.ogg")
const GAFAIT := preload("res://sunete/pereche_gasp.ogg")
const CORP_CAZUT := preload("res://sunete/corp_cazut.ogg")
## Bucățile care nu devin corpuri separate când moare (petele de sânge, sfoara de la mâini).
const LIPITE: PackedStringArray = ["Sange", "Funie", "SangeBratD", "SangeBratS", "SangeCoapsaD", "SangeCoapsaS"]
## Piciorul (model): șoldul, coapsa, gamba până la vârful degetelor, laba în față.
const SOLD := 0.907
const COAPSA := 0.41
const GAMBA := 0.535
const LABA := 0.1

enum {ATARNA, CADE, MORT}


## Sfoara: ce lovesc armele.
class Sfoara extends StaticBody3D:
	var om: Node

	func impuscat(directie: Vector3, _punct := Vector3.ZERO) -> void:
		om.sfoara_lovita(directie)

	func lovit_de_foc(directie: Vector3, _punct := Vector3.ZERO) -> void:
		om.sfoara_lovita(directie)


var _stare := ATARNA
var _cap: Node3D
var _corp: Node3D
var _model: Node3D
var _sfoara: Sfoara
var _capat: Node3D  # bucata de sfoară rămasă în cârlig
var _capat_arc := Miscare.ArcV.new()
var _timp := 0.0
var _faza := 0.0
var _pana_la_geamat := 0.0
var _ridicat := 0.0
var _ridicat_arc := Miscare.Arc.new()
var _pana_la_verificare := 0.0
# căderea
var _t_cadere := 0.0
var _jos := false
var _ghemuit := Miscare.Arc.new()  # 0 = picioarele întinse, 1 = în genunchi
var _maini := Miscare.Arc.new()  # 0 = deasupra capului, 1 = în față
var _roaga := Miscare.Arc.new()  # 0 = mototolit, 1 = capul și mâinile ridicate spre tine
var _roaga_tinta := 0.0
var _obiectiv := 0.0
var _tween_obiectiv: Tween


## Achievement-ul „Find the coven's secret.” (Realizari.TORTURA): ești în camera de tortură, adică aproape de
## spânzurat pe orizontală și cu tălpile sub cârlig (în sala de deasupra ești peste el).
func _verifica_gasit() -> void:
	var jucator := get_tree().get_first_node_in_group("jucator") as Node3D
	if jucator == null:
		return
	var d := jucator.global_position - global_position
	if Vector2(d.x, d.z).length() < 5.0 and d.y < -1.0:
		Realizari.deblocheaza(Realizari.TORTURA)


func marcaj() -> String:
	return String(name).to_lower() + "_mort"


func _ready() -> void:
	_model = $Model
	_cap = find_child("Cap", true, false) as Node3D
	_corp = _model.get_node("Corp")
	_faza = randf() * TAU
	_pana_la_geamat = randf_range(2.0, pauza_geamat.y)
	if Stare.e_marcat(marcaj()):
		_taie_sfoara(Vector3.ZERO)
		_jos = true
		_ghemuit.x = 1.0
		_maini.x = 1.0
		_pozitie()
		await get_tree().physics_frame
		_moare(Vector3(randf_range(-0.5, 0.5), 0.0, 1.0) * 25.0)
		return
	_sfoara = Sfoara.new()
	_sfoara.name = "Sfoara" + String(name)
	_sfoara.om = self
	var forma := CollisionShape3D.new()
	var cilindru := CylinderShape3D.new()
	cilindru.radius = 0.09
	cilindru.height = 0.4
	forma.shape = cilindru
	_sfoara.add_child(forma)
	get_parent().add_child.call_deferred(_sfoara)
	_sfoara.position = position + Vector3.DOWN * 0.2


func _process(delta: float) -> void:
	_timp += delta
	_pana_la_verificare -= delta
	if _pana_la_verificare <= 0.0:
		_pana_la_verificare = 0.5
		_verifica_gasit()
	if _capat:
		var r := _capat_arc.spre(Vector3.ZERO, delta, 6.5, 0.12)
		_capat.rotation = r + Vector3(sin(_timp * 0.8 + _faza), 0.0, sin(_timp * 0.63)) * 0.02
	match _stare:
		ATARNA:
			_atarna(delta)
		CADE:
			_cade(delta)


func _atarna(delta: float) -> void:
	var t := _timp + _faza
	# legănatul pe frânghie: puțin înainte-înapoi și într-o parte, plus o răsucire lentă
	rotation = Vector3(sin(t * 0.8) * 0.03, sin(t * 0.21) * 0.4, sin(t * 0.63 + 1.0) * 0.025)
	# capul atârnă în piept; când geme îl ridică puțin, apoi îl lasă iar
	_ridicat = move_toward(_ridicat, 0.0, delta * 0.35)
	var sus := _ridicat_arc.spre(ease(_ridicat, 0.5), delta, 4.5)
	if _cap:
		# îl ridică greu, tremurând, și îi cade iar în piept; rămâne puțin în urma frânghiei
		_cap.rotation = Vector3(lerpf(0.5, 0.08, sus) + sin(t * 1.3) * 0.02 + sin(t * 17.0) * 0.012 * sus,
			sin(t * 0.21 - 0.5) * 0.12, -sin(t * 0.63 + 0.4) * 0.05 + sus * 0.06)
	_pana_la_geamat -= delta
	if _pana_la_geamat <= 0.0:
		var jucator := get_tree().get_first_node_in_group("jucator") as Node3D
		var aproape := jucator != null and jucator.global_position.distance_to(global_position) < 5.0
		_pana_la_geamat = randf_range(pauza_geamat.x, pauza_geamat.y) * (0.6 if aproape else 1.0)
		_geme(randf_range(0.78, 0.92))
		_ridicat = 1.0


func _geme(inaltime: float, tare := 0.0) -> void:
	if not gemete.is_empty() and _cap:
		Sunet.reda_la(gemete.pick_random(), _cap.global_position, volum + tare, 0.0, inaltime)


# ---------------------------------------------------------------- căderea și îngenuncheatul

## Cade ca o piatră, i se înmoaie genunchii când atinge podeaua, apoi ridică greu capul și mâinile legate spre tine.
func _cade(delta: float) -> void:
	_t_cadere += delta
	rotation = rotation.lerp(Vector3(0.0, rotation.y, 0.0), 1.0 - exp(-delta * 10.0))
	_ghemuit.spre(1.0 if _jos else 0.0, delta, 13.0)
	_maini.spre(1.0 if _t_cadere > 0.12 else 0.0, delta, 9.0)
	_roaga.spre(_roaga_tinta, delta, 6.0)
	_pozitie()
	if not _jos and _model.position.y <= _pe_podea() + 0.001:
		_jos = true
		Sunet.reda_la(CAZUT, global_position + Vector3.DOWN * 2.7, Sunet.VOLUM_EFECTE, 0.05)
		_geme(1.0, 6.0)


## Cât de sus e modelul ca să atingă podeaua cu genunchii sau cu tălpile, cum sunt îndoite picioarele acum.
func _pe_podea() -> float:
	var g := clampf(_ghemuit.x, 0.0, 1.0)
	var coapsa := 0.35 * g
	var gamba := 1.65 * g
	var sub_sold := COAPSA * cos(coapsa) + maxf(0.07, GAMBA * cos(gamba) + LABA * sin(gamba))
	return PODEA - global_position.y + sub_sold - SOLD


func _pozitie() -> void:
	var g := clampf(_ghemuit.x, 0.0, 1.05)
	var r := _roaga.x
	_model.position.y = maxf(-CARLIG - 4.9 * _t_cadere * _t_cadere, _pe_podea()) if not _jos else _pe_podea()
	for l: String in ["D", "S"]:
		var coapsa := _model.get_node("Coapsa" + l) as Node3D
		var desfacut := 0.12 * g * (-1.0 if l == "D" else 1.0)
		coapsa.rotation = Vector3(-0.35 * g, 0.0, desfacut)
		(coapsa.get_node("Gamba" + l) as Node3D).rotation.x = 2.0 * g
	# spatele: se frânge în față la izbitură, apoi se îndreaptă cât să se uite la tine; tremură și gâfâie
	var viu := sin(_timp * 9.0) * 0.012 * g + sin(_timp * 31.0) * 0.004 * g
	_corp.rotation = Vector3(lerpf(0.62 * g, 0.1, r) + viu, 0.0, sin(_timp * 5.0) * 0.012 * g)
	var priveste := Vector3(0.45, 0.0, 0.0)
	var jucator := get_tree().get_first_node_in_group("jucator") as Node3D
	if jucator:
		var d := _corp.to_local(jucator.global_position + Vector3.UP * 1.6) - _cap.position
		priveste = priveste.lerp(Vector3(clampf(-atan2(d.y, Vector2(d.x, d.z).length()), -0.75, 0.4),
			clampf(atan2(d.x, d.z), -1.1, 1.1), 0.08), clampf(r, 0.0, 1.0))
	_cap.rotation = priveste + Vector3(viu, 0.0, 0.0)
	# mâinile legate, mereu una lângă alta: coboară pe un arc prin față, de deasupra capului în poală, apoi spre tine
	var m := clampf(_maini.x, 0.0, 1.0)
	var unghi := lerpf(PI / 2, lerpf(-0.95, -0.1, r), m)
	var raza := lerpf(0.55, lerpf(0.46, 0.42, r), m)
	var centru := Vector3(0.0, 0.49 + sin(unghi) * raza, cos(unghi) * raza)
	for l: String in ["D", "S"]:
		_du_mana(l, centru + Vector3(-0.05 if l == "D" else 0.05, sin(_timp * 23.0) * 0.004, 0.0), minf(m * 6.0, 1.0))


## Duce palma la `tinta` (în coordonatele corpului), cu cotul în jos și în afară; `w` = cât, față de poza spânzurată.
func _du_mana(l: String, tinta: Vector3, w: float) -> void:
	var brat := _corp.get_node("Brat" + l) as Node3D
	var ante := brat.get_node("Antebrat" + l) as Node3D
	var os1 := ante.position
	var os2 := Vector3.ZERO
	for c in ante.get_children():
		if String(c.name).begins_with("Mana"):
			os2 = (c as Node3D).position
	var a := os1.length()
	var b := os2.length()
	var d := tinta - brat.position
	var cat := clampf(d.length(), absf(a - b) + 0.05, a + b - 0.01)
	var dir := d.normalized()
	var pol := Vector3(0.6 if l == "S" else -0.6, -0.8, -0.2)
	pol = (pol - dir * pol.dot(dir)).normalized()
	var c := clampf((a * a + cat * cat - b * b) / (2.0 * a * cat), -1.0, 1.0)
	var cot := dir * c * a + pol * sqrt(1.0 - c * c) * a
	var q1 := Quaternion(os1.normalized(), cot.normalized())
	var q2 := Quaternion(os2.normalized(), (q1.inverse() * (dir * cat - cot)).normalized())
	brat.quaternion = Quaternion.IDENTITY.slerp(q1, w)
	ante.quaternion = Quaternion.IDENTITY.slerp(q2, w)


## Bucata de sus rămâne în cârlig și se leagănă; cea de jos rămâne legată de mâini. Nu te mai lovești de el.
func _taie_sfoara(directie: Vector3) -> void:
	var sus := _corp.get_node("FunieSus") as Node3D
	_capat = Node3D.new()
	_capat.name = "Capat" + String(name)
	add_sibling.call_deferred(_capat)
	_capat.position = position
	_capat_arc.x = Vector3(-directie.z, 0.0, directie.x) * 0.9
	sus.get_parent().remove_child(sus)
	_capat.add_child(sus)
	sus.transform = Transform3D.IDENTITY
	var jos := _corp.get_node("Funie") as Node3D
	jos.reparent.call_deferred(_corp.get_node("BratD/AntebratD"), true)
	var forma := get_node_or_null("../Corpuri/Forma" + String(name).right(1)) as CollisionShape3D
	if forma:
		forma.set_deferred("disabled", true)
	if _sfoara:
		_sfoara.queue_free()
		_sfoara = null


func _moare(impuls: Vector3) -> Ragdoll:
	_stare = MORT
	return Ragdoll.din_model(_model, impuls, LIPITE)


# ---------------------------------------------------------------- scena

## O armă a nimerit sfoara. Cât rulează altă scenă sau o conversație (racheta care a rupt deja alta), nu se întâmplă nimic.
func sfoara_lovita(directie: Vector3) -> void:
	if _stare != ATARNA or Dialog.activ or Tranzitie.activa or Stare.meniu_deschis \
			or get_tree().get_first_node_in_group(Cutscena.GRUP) != null:
		return
	_elibereaza(directie)


func _elibereaza(directie: Vector3) -> void:
	_stare = CADE
	var scena := Cutscena.porneste(self)
	Sunet.reda_la(SFOARA_RUPTA, global_position, Sunet.VOLUM_EFECTE, 0.05)
	_taie_sfoara(directie)
	var jucator := get_tree().get_first_node_in_group("jucator") as Node3D
	var grup := get_node("../../GrupTortura")
	var loc := Vector3(global_position.x, PODEA, global_position.z)
	var piept := loc + Vector3.UP * 0.8
	var ceilalti: Array[Vector3] = []
	for frate in get_parent().get_children():
		if frate != self and frate.get_script() == get_script() and frate.get("_stare") == ATARNA:
			ceilalti.append((frate as Node3D).global_position)
	var cine: int = grup.alege_ucigasa(loc, ceilalti)
	# formele se sting abia după un cadru de fizică: altfel el însuși ți-ar astupa vederea
	await get_tree().physics_frame
	await get_tree().physics_frame
	var de_unde := _loc_bun(jucator, loc, grup.vrajitoare(cine))
	# te uiți cum cade (și, dacă stai în calea vrăjii sau prea aproape, te dai înapoi)
	if de_unde.distance_to(jucator.global_position) > 0.05:
		jucator.seteaza_purtat(true)
		var pas := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		pas.tween_property(jucator, "global_position", de_unde, 0.7)
		await _priveste_de_la(scena, jucator, de_unde, piept, 0.7)
		jucator.seteaza_purtat(false)
	else:
		await scena.priveste(piept, 0.4)
	while not _jos:
		await get_tree().process_frame
	await get_tree().create_timer(0.15, false).timeout
	# e liber: își ridică ochii și mâinile spre tine
	_roaga_tinta = 1.0
	Sunet.reda_la(GAFAIT, _cap.global_position, Sunet.VOLUM_EFECTE - 4.0, 0.0, 0.85)
	await get_tree().create_timer(0.55, false).timeout
	# …și atât
	grup.tinteste(cine, loc)
	await get_tree().create_timer(0.12, false).timeout
	_apropie(jucator, 0.72, 0.45)
	await scena.priveste(grup.capul(cine) + Vector3.DOWN * 0.1, 0.3)
	await get_tree().create_timer(0.22, false).timeout
	var vraja: VrajaAtac = grup.trage_vraja(piept)
	_apropie(jucator, 1.0, 0.2)
	scena.priveste(piept, 0.2)
	await vraja.lovit
	Sunet.reda_la(TIPAT, _cap.global_position, Sunet.VOLUM_EFECTE, 0.0, 0.95)
	Zguduire.porneste(jucator.get_node("Cap/Camera3D"), 0.03, 0.4)
	var spre := loc - (grup.vrajitoare(cine) as Node3D).global_position
	spre.y = 0.0
	Stare.marcheaza(marcaj())
	var corp := _moare((spre.normalized() + Vector3.UP * 0.35) * 130.0)
	await get_tree().create_timer(0.45, false).timeout
	Sunet.reda_la(CORP_CAZUT, corp.centru(), Sunet.VOLUM_EFECTE, 0.05)
	await scena.priveste(corp.centru(), 0.3)
	await get_tree().create_timer(0.45, false).timeout
	grup.rade(jucator.global_position)
	_apropie(jucator, 0.6, 1.3)
	await scena.priveste(grup.capul(cine), 0.45)
	await get_tree().create_timer(1.15, false).timeout
	grup.linisteste()
	_apropie(jucator, 1.0, 0.5)
	scena.opreste()


## Apropie imaginea (obiectivul camerei): `cat` 1 = normal, mai mic = mai aproape.
func _apropie(jucator: Node3D, cat: float, durata: float) -> void:
	var camera := jucator.get_node("Cap/Camera3D") as Camera3D
	if _obiectiv <= 0.0:
		_obiectiv = camera.fov
	if _tween_obiectiv:
		_tween_obiectiv.kill()
	_tween_obiectiv = camera.create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_tween_obiectiv.tween_property(camera, "fov", _obiectiv * cat, durata)


func _priveste_de_la(scena: Cutscena, jucator: Node3D, loc: Vector3, punct: Vector3, durata: float) -> void:
	var d := punct - (loc + (jucator.get_node("Cap") as Node3D).global_position - jucator.global_position)
	await scena.roteste(atan2(-d.x, -d.z), atan2(d.y, Vector2(d.x, d.z).length()), durata)


## De unde se vede scena: unde ești, dacă îi vezi pe amândoi și nu stai în calea vrăjii; altfel cel mai apropiat loc bun
## din cameră.
func _loc_bun(jucator: Node3D, victima: Vector3, vrajitoare: Node3D) -> Vector3:
	var aici := jucator.global_position
	if aici.y < PODEA + 0.5 and _se_vede(jucator, aici, victima, vrajitoare, 6.5):
		return aici
	var spatiu := get_world_3d().direct_space_state
	var forma := PhysicsShapeQueryParameters3D.new()
	var capsula := CapsuleShape3D.new()
	capsula.radius = 0.36
	capsula.height = 1.6
	forma.shape = capsula
	forma.collision_mask = 1
	forma.exclude = [jucator.get_rid()]
	var bun := aici
	var scor := INF
	for i in 18:
		for j in 18:
			var p := Vector3(-4.2 + i * 0.34, PODEA + 0.02, -4.6 + j * 0.34)
			var cat := p.distance_to(aici)
			if cat >= scor or not _se_vede(jucator, p, victima, vrajitoare, 4.2):
				continue
			forma.transform = Transform3D(Basis.IDENTITY, p + Vector3.UP * 0.95)
			if not spatiu.intersect_shape(forma, 1).is_empty():
				continue
			var drum := PhysicsRayQueryParameters3D.create(aici + Vector3.UP * 1.3, p + Vector3.UP * 1.3, 1, [jucator.get_rid()])
			if not spatiu.intersect_ray(drum).is_empty():
				cat += 8.0  # ar trece prin ceva
			if cat < scor:
				scor = cat
				bun = p
	return bun


func _se_vede(jucator: Node3D, de_la: Vector3, victima: Vector3, vrajitoare: Node3D, departe: float) -> bool:
	var v := Vector2(victima.x, victima.z)
	var p := Vector2(de_la.x, de_la.z)
	var w := Vector2(vrajitoare.global_position.x, vrajitoare.global_position.z)
	if p.distance_to(v) < 1.5 or p.distance_to(v) > departe or p.distance_to(w) < 1.2:
		return false
	if Geometry2D.get_closest_point_to_segment(p, w, v).distance_to(p) < 0.9:
		return false
	var spatiu := get_world_3d().direct_space_state
	var ochi := de_la + Vector3.UP * 1.6
	for tinta: Vector3 in [victima + Vector3.UP * 0.8, vrajitoare.global_position + Vector3.UP * 1.5]:
		var r := PhysicsRayQueryParameters3D.create(ochi, tinta, 1, [jucator.get_rid(), (vrajitoare as CollisionObject3D).get_rid()])
		if not spatiu.intersect_ray(r).is_empty():
			return false
	return true
