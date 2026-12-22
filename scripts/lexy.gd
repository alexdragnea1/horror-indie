class_name Lexy
extends Node3D
## Lexy (models/lexy.glb, copilul `Model`), animată din cod. Nodul ăsta stă la podea, sub șoldurile ei; modelul privește
## spre +Z. Ce știe să facă (le folosește canapea_lexy.gd):
##  - `sezut` (0 = în picioare, 1 = așezată): coapsele în față, gambele în jos, modelul coboară;
##  - brațele ajung singure unde le spui (IK cu două oase: umăr → cot → mână), ex. `await du_mana("D", punct, 0.6)`;
##    `lasa_mana("D")` le duce înapoi în poală (sau pe lângă corp, în picioare);
##  - `privire` = spre ce se uită (un Node3D; null = drept înainte), doar cu capul;
##  - `fumeaza = true`: din când în când trage din joint (mâna la gură, jarul se aprinde, apoi suflă fumul);
##  - `ridica_te()`, `mergi(drum)`, `asaza_te(loc, unghi)`; `mananca = true` (la masă, cu felia de pizza);
##  - la jaf (lexy_masa.gd): `maini_sus()` / `maini_jos()` (tremură cât `frica` > 0), `scoate_bancnota(spre)`,
##    `lasa_felia()`; `omoara(impuls)` = ragdoll (vezi Ragdoll).
## Mâna dreaptă e `D` (spre -X), stânga `S`.

signal a_tras

const MODEL_JOINT := preload("res://models/joint.glb")
const MODEL_FELIE := preload("res://models/felie_pizza.glb")
const SCRIPT_MODEL := preload("res://scripts/model_ps2.gd")
const MATERIAL := preload("res://shaders/material_model.tres")
const SUNET_TRAS := preload("res://sunete/fum_tras.ogg")
const SUNET_SUFLAT := preload("res://sunete/fum_suflat.ogg")
const SUNET_MUSCATURA := preload("res://sunete/pizza_muscatura.ogg")
const MODEL_BANCNOTA := preload("res://models/bancnota.glb")
const SUNET_BANCNOTA := preload("res://sunete/bancnota.ogg")
const SUNET_MAINI_SUS := preload("res://sunete/maini_sus.ogg")
## Unde ajung palmele când ridică mâinile (față de umăr, în coordonatele corpului; x e în afară, spre mâna ei).
const MAINI_SUS := Vector3(0.21, 0.4, 0.07)
## Buzunarul mare din fața hanoracului (în coordonatele corpului; originea corpului e în bazin).
const BUZUNAR := Vector3(0.06, 0.09, 0.19)

## Punctul dintre degete (unde ține jointul / felia), în coordonatele antebrațului (originea în cot).
const MANA := {"D": Vector3(-0.011, -0.335, 0.082), "S": Vector3(0.011, -0.335, 0.082)}
## Gura, în coordonatele capului (originea în gât).
const GURA := Vector3(0.0, 0.1, 0.12)
## Încotro ies coatele (în coordonatele corpului).
const POL := {"D": Vector3(-1.0, -0.8, -0.6), "S": Vector3(1.0, -0.8, -0.6)}
## Cât coboară modelul când stă jos și cât de tare își îndoaie picioarele.
const COBORARE := 0.32
const UNGHI_COAPSA := 1.3

@export var fumeaza := false
@export var privire: Node3D
## Cât de departe te urmărește cu privirea (dacă `privire` e null).
@export var distanta_privire := 4.0

var sezut := 0.0
var mananca := false
var joint: Node3D
var felie: Node3D
## Cât de speriată e (0..1): mâinile ridicate tremură, respiră repede.
var frica := 0.0
## Moartă (ragdoll): nu se mai animă nimic.
var mort := false

var _model: Node3D
var _corp: Node3D
var _cap: Node3D
var _brat := {}
var _antebrat := {}
var _coapsa := {}
var _gamba := {}
var _jar: GeometryInstance3D
var _lumina_jar: OmniLight3D
var _fum_jar: Timer
## Pentru fiecare mână: unde stă în repaus (în coordonatele corpului), spre ce merge (Node3D sau punct global) și cât (0..1).
var _repaus := {}
var _spre := {"D": null, "S": null}
var _cat := {"D": 0.0, "S": 0.0}
var _ocupata := {"D": false, "S": false}
var _aplecare := 0.0
var _merge := false
## Pașii legați de viteza ei (tălpile nu patinează), întoarcerea, capul și trunchiul: arcuri (Miscare).
var _pasi := Miscare.Mers.new(0.82, 0.36, 0.95)
var _viteza := 0.0
var _unghi := Miscare.Arc.new()
var _cap_x := Miscare.Arc.new()
var _cap_y := Miscare.Arc.new()
var _cap_z := Miscare.Arc.new()
var _dupa := Miscare.ArcV.new()
var _aplecat := Miscare.Arc.new()
var _speriat := Miscare.Arc.new()
var _faza_aer := 0.0
var _faza := randf() * 20.0
## Săltul mâinii pe drum, viteza ei (ca la OmLaMasa).
var _salt := {"D": Vector3.ZERO, "S": Vector3.ZERO}
var _mana_v := {"D": Vector3.ZERO, "S": Vector3.ZERO}
var _mana_poz := {"D": Vector3.INF, "S": Vector3.INF}
## Trunchiul fără legănat: de el țin mâinile din poală.
var _corp_fix := Transform3D.IDENTITY
var _timp := 0.0
var _pana_la_fum := 4.0
var _pana_la_muscatura := 2.0
var _jar_aprins := 0.0
## Tween-ul care mișcă acum fiecare mână (unul nou îl oprește pe cel vechi).
var _tw := {"D": null, "S": null}
## Pusă când o întrerupe jaful: mușcatul din pizza nu mai continuă.
var _oprita := false
## Punctele spre care merg palmele când ridică mâinile (copii ai corpului).
var _sus := {}


func _ready() -> void:
	_model = $Model
	_corp = _model.find_child("Corp", true, false)
	_cap = _model.find_child("Cap", true, false)
	for l in ["D", "S"]:
		_brat[l] = _model.find_child("Brat" + l, true, false)
		_antebrat[l] = _model.find_child("Antebrat" + l, true, false)
		_coapsa[l] = _model.find_child("Coapsa" + l, true, false)
		_gamba[l] = _model.find_child("Gamba" + l, true, false)
	_actualizeaza_repaus()


func _actualizeaza_repaus() -> void:
	# în poală (așezată) sau pe lângă corp (în picioare), în coordonatele corpului
	var jos_d := Vector3(-0.06, -0.55, 0.03)
	var poala_d := Vector3(-0.12, -0.28, 0.24)
	_repaus["D"] = jos_d.lerp(poala_d, sezut)
	_repaus["S"] = Vector3(-jos_d.x, jos_d.y, jos_d.z).lerp(Vector3(0.1, -0.29, 0.22), sezut)


# ---------------------------------------------------------------- obiecte în mână

## Pune jointul aprins în mâna dreaptă (cu jarul și firul de fum).
func da_joint() -> Node3D:
	joint = MODEL_JOINT.instantiate()
	joint.set_script(SCRIPT_MODEL)
	joint.set("material", MATERIAL)
	joint.set("umbre", false)
	joint.set("stralucitoare", PackedStringArray(["Jar"]))
	joint.set("stralucire", 0.8)
	tine_in_mana(joint, "D")
	_pregateste_jar(joint)
	return joint


func _pregateste_jar(j: Node3D) -> void:
	await get_tree().process_frame
	_jar = j.find_child("Jar", true, false) as GeometryInstance3D
	_lumina_jar = OmniLight3D.new()
	_lumina_jar.light_color = Color(1.0, 0.5, 0.25)
	_lumina_jar.light_energy = 0.25
	_lumina_jar.omni_range = 0.7
	_lumina_jar.light_volumetric_fog_energy = 0.0  # o lumină atât de mică și de aproape face pătrate negre în ceață
	j.add_child(_lumina_jar)
	_lumina_jar.position = Vector3(0.105, 0, 0)
	_fum_jar = Lexy.fir_de_fum(j, Vector3(0.11, 0, 0))
	jar(0.0)


## Cât de tare arde jarul (0 = mocnește, 1 = tragi din el). Merge și pe jointul din mâna jucătorului.
func jar(cat: float) -> void:
	_jar_aprins = cat
	if is_instance_valid(_jar):
		_jar.set_instance_shader_parameter("stralucire", lerpf(0.8, 3.0, cat))
	if is_instance_valid(_lumina_jar):
		_lumina_jar.light_energy = lerpf(0.25, 1.4, cat)


## Stinge jarul de tot (în scrumieră): fără lumină, fără fum.
func stinge_jar() -> void:
	if is_instance_valid(_jar):
		_jar.set_instance_shader_parameter("stralucire", 0.0)
	if is_instance_valid(_lumina_jar):
		_lumina_jar.queue_free()
	if is_instance_valid(_fum_jar):
		_fum_jar.stop()


## Pune `obiect` între degetele mâinii `l` (îl mută din locul unde era).
func tine_in_mana(obiect: Node3D, l: String) -> void:
	if obiect.get_parent():
		obiect.get_parent().remove_child(obiect)
	_antebrat[l].add_child(obiect)
	obiect.position = MANA[l]
	# jointul / felia ies înainte dintre degete, puțin în afară
	obiect.basis = Basis(Vector3.UP, -PI / 2.0 + (0.4 if l == "D" else -0.4)) * Basis(Vector3.FORWARD, 0.3)


## Unde e acum punctul dintre degete (global).
func punct_mana(l: String) -> Vector3:
	return _antebrat[l].global_transform * MANA[l]


func gura() -> Vector3:
	return _cap.global_transform * GURA


# ---------------------------------------------------------------- brațe (IK)

## Duce mâna `l` la `tinta` (un Node3D urmărit sau un punct global) în `durata` secunde. Dacă mâna era deja
## întinsă spre altceva, alunecă de acolo până la noua țintă (nu sare).
func du_mana(l: String, tinta: Variant, durata: float) -> void:
	_ocupata[l] = true
	var v0: Vector3 = _mana_v[l]
	var t := _tween_mana(l)
	if _cat[l] > 0.01:
		var de_la := _tinta_globala(l)
		_cat[l] = 1.0
		_salt[l] = Vector3.ZERO
		_spre[l] = de_la
		t.tween_method(func(v: float) -> void:
			_spre[l] = de_la.lerp(_punct(tinta), Miscare.neted(v))
			_pe_drum(l, v, v0, durata, (_punct(tinta) - de_la).length()), 0.0, 1.0, durata)
		await t.finished
		_spre[l] = tinta
		_salt[l] = Vector3.ZERO
		return
	_spre[l] = tinta
	t.tween_method(func(v: float) -> void:
		_cat[l] = Miscare.neted(v)
		_pe_drum(l, v, v0, durata, (_punct(tinta) - _repaus_global(l)).length()), 0.0, 1.0, durata)
	await t.finished


## Lasă mâna `l` înapoi în repaus.
func lasa_mana(l: String, durata := 0.6) -> void:
	var v0: Vector3 = _mana_v[l]
	var spre: Variant = _spre[l]
	var de_la: float = _cat[l]
	var salt: Vector3 = _salt[l]
	var departe := 0.0
	if spre != null and not (spre is Object and not is_instance_valid(spre)):
		departe = (_punct(spre) - _repaus_global(l)).length() * de_la
	var t := _tween_mana(l)
	t.tween_method(func(v: float) -> void:
		_cat[l] = de_la * (1.0 - Miscare.neted(v))
		_pe_drum(l, v, v0, durata, departe)
		_salt[l] += salt * (1.0 - Miscare.neted(v)), 0.0, 1.0, durata)
	await t.finished
	_ocupata[l] = false


## Arcul de pe drum (mâna se ridică puțin la mijloc) și viteza cu care a plecat, care se stinge lin.
func _pe_drum(l: String, v: float, v0: Vector3, durata: float, lungime: float) -> void:
	var sus := 16.0 * v * v * (1.0 - v) * (1.0 - v) * minf(lungime * 0.16, 0.06)
	var hv := v * (1.0 + v * v * (-6.0 + v * (8.0 - 3.0 * v))) * durata
	_salt[l] = Vector3.UP * sus + v0.limit_length(1.5) * hv


## Un tween nou pentru mâna `l`; îl oprește pe cel de dinainte (altfel s-ar trage de mână în două părți).
func _tween_mana(l: String) -> Tween:
	var vechi: Tween = _tw[l]
	if vechi and vechi.is_valid():
		vechi.kill()
	var t := create_tween()
	_tw[l] = t
	return t


func _punct(tinta: Variant) -> Vector3:
	return (tinta as Node3D).global_position if tinta is Node3D else tinta


## Mâna în repaus: în poală ține de trunchiul fără legănat, în picioare atârnă de umăr.
func _repaus_global(l: String) -> Vector3:
	var loc: Vector3 = _brat[l].position + _repaus[l]
	return (_corp.get_parent() as Node3D).global_transform * (_corp_fix * loc).lerp(_corp.transform * loc, 1.0 - sezut)


func _tinta_globala(l: String) -> Vector3:
	var repaus := _repaus_global(l)
	var spre: Variant = _spre[l]
	if _cat[l] <= 0.0 or spre == null or (spre is Object and not is_instance_valid(spre)):
		return repaus
	return repaus.lerp(_punct(spre), _cat[l]) + (_salt[l] as Vector3)


## IK cu două oase: întoarce brațul și antebrațul ca mâna să ajungă în `tinta` (globală).
func _ik(l: String, tinta: Vector3) -> void:
	var brat: Node3D = _brat[l]
	var antebrat: Node3D = _antebrat[l]
	var t := _corp.global_transform.affine_inverse() * tinta - brat.position
	var v1 := antebrat.position
	var v2: Vector3 = MANA[l]
	var l1 := v1.length()
	var l2 := v2.length()
	var d := maxf(Miscare.intins(t.length(), l1 + l2 - 0.003), absf(l1 - l2) + 0.01)
	var dir := t.normalized() if t.length() > 0.001 else Vector3.DOWN
	var cos_a := (l1 * l1 + d * d - l2 * l2) / (2.0 * l1 * d)
	var a := acos(clampf(cos_a, -1.0, 1.0))
	var axa := dir.cross(POL[l]).normalized()
	if axa.length() < 0.5:
		axa = Vector3.RIGHT
	var u := dir.rotated(axa, a)
	var cot := u * l1
	var f := (dir * d - cot).normalized()
	var r1 := Basis(Quaternion(v1.normalized(), u))
	var r2 := Basis(Quaternion(v2.normalized(), f))
	brat.basis = r1
	antebrat.basis = r1.inverse() * r2


# ---------------------------------------------------------------- mers, așezat

## Se ridică în picioare: se apleacă în față, picioarele se îndreaptă, pasul înainte (`inainte`, metri).
func ridica_te(durata := 1.1, inainte := 0.32) -> void:
	var start := global_position
	var fata := global_basis.z
	var t := create_tween()
	t.tween_method(func(v: float) -> void:
		# întâi se apleacă, abia apoi se ridică (greutatea trece pe tălpi)
		var sus := Miscare.neted((v - 0.18) / 0.82)
		sezut = 1.0 - sus
		_aplecare = pow(sin(PI * clampf(v * 0.95, 0.0, 1.0)), 2.0) * 0.55
		global_position = start + fata * inainte * sus, 0.0, 1.0, durata)
	await t.finished
	_aplecare = 0.0
	_actualizeaza_repaus()


## Se așază pe scaunul de la `loc` (global, sub șolduri), cu fața spre `unghi` (rotation.y).
func asaza_te(loc: Vector3, unghi: float, durata := 1.1) -> void:
	var intors := angle_difference(rotation.y, unghi)
	var tw := Miscare.du(self, "rotation:y", rotation.y + intors, maxf(0.4, absf(intors) * 0.3))
	await tw.finished
	var start := global_position
	var t := create_tween()
	t.tween_method(func(v: float) -> void:
		var jos := Miscare.neted(v)
		sezut = jos
		_aplecare = pow(sin(PI * v), 2.0) * 0.42
		global_position = start.lerp(loc, jos), 0.0, 1.0, durata)
	await t.finished
	_aplecare = 0.0
	_actualizeaza_repaus()


## Merge pe `drum` (puncte globale), cu viteza dată; se întoarce spre fiecare punct.
func mergi(drum: Array[Vector3], viteza := 1.1) -> void:
	_merge = true
	var puncte: Array[Vector3] = [global_position]
	var lungimi: Array[float] = [0.0]
	for punct in drum:
		punct.y = global_position.y
		if punct.distance_to(puncte.back()) > 0.02:
			lungimi.append(lungimi.back() + punct.distance_to(puncte.back()))
			puncte.append(punct)
	var lung: float = lungimi.back()
	var s := 0.0
	_unghi.x = rotation.y
	_unghi.v = 0.0
	while s < lung - 0.004 and not mort:
		await get_tree().process_frame
		if not is_inside_tree():
			return
		var dt := get_process_delta_time()
		# pornește în ~0,4 s și încetinește spre capăt
		var dorita := minf(viteza, sqrt(2.0 * 2.2 * (lung - s)) + 0.04)
		_viteza = move_toward(_viteza, dorita, dt * 2.8)
		s = minf(s + _viteza * dt, lung)
		# colțurile drumului se taie rotund: media dintre puțin în urmă și puțin în față
		var r := minf(0.22, minf(s, lung - s))
		global_position = (_pe_linie(puncte, lungimi, s - r) + _pe_linie(puncte, lungimi, s) * 2.0 + _pe_linie(puncte, lungimi, s + r)) * 0.25
		var d := _pe_linie(puncte, lungimi, minf(s + 0.35, lung)) - _pe_linie(puncte, lungimi, maxf(minf(s, lung - 0.1) - 0.1, 0.0))
		if d.length() > 0.05:
			rotation.y = _unghi.spre_unghi(atan2(d.x, d.z), dt, 7.0)
	_viteza = 0.0
	_merge = false


func _pe_linie(puncte: Array[Vector3], lungimi: Array[float], s: float) -> Vector3:
	for i in range(1, puncte.size()):
		if s <= lungimi[i]:
			return puncte[i - 1].lerp(puncte[i], clampf((s - lungimi[i - 1]) / (lungimi[i] - lungimi[i - 1]), 0.0, 1.0))
	return puncte.back()


# ---------------------------------------------------------------- în fiecare cadru

func _process(delta: float) -> void:
	_timp += delta
	# picioarele: așezată (coapsele în față) + pașii, cât chiar merge
	_pasi.inainteaza(_viteza, delta)
	for i in 2:
		var l := "S" if i == 0 else "D"
		_coapsa[l].rotation.x = -UNGHI_COAPSA * sezut + _pasi.coapsa(i)
		_gamba[l].rotation.x = UNGHI_COAPSA * sezut + _pasi.gamba(i)
	_model.position.y = -COBORARE * sezut + _pasi.bazin()
	# corpul: respiră, se apleacă când se ridică / se așază, se lasă pe spătar când stă, umerii merg invers față de șolduri
	_speriat.spre(frica, delta, 7.0)
	_aplecat.spre(_aplecare, delta, 18.0)
	_faza_aer += delta * lerpf(1.6, 5.5, _speriat.x)
	var fix := Vector3(_aplecat.x - 0.12 * sezut * (1.0 - _aplecat.x * 2.0), 0.0, 0.0)
	_corp_fix = Transform3D(Basis.from_euler(fix), _corp.position)
	var dupa := Vector3(0.0, _cap_y.x * 0.13, 0.0)
	for l in ["D", "S"]:
		if _cat[l] > 0.0 and not _sus.has(l):
			var d: Vector3 = _corp_fix.affine_inverse() * ((_corp.get_parent() as Node3D).global_transform.affine_inverse() * _tinta_globala(l)) \
				- (_brat[l].position + _repaus[l])
			dupa += Vector3(clampf(d.z, -0.3, 0.5) * 0.16, clampf(d.z, -0.3, 0.5) * (0.16 if l == "D" else -0.16), 0.0)
	_dupa.spre(dupa, delta, 6.5)
	var pas := sin(_pasi.faza) * _pasi.cat
	_corp.rotation = fix + _dupa.x + Vector3(sin(_faza_aer) * lerpf(0.01, 0.018, _speriat.x) + _pasi.cat * 0.05,
		Miscare.leagan(_timp, _faza) * 0.02 + pas * 0.09, Miscare.leagan(_timp, _faza + 3.0) * 0.012 + cos(_pasi.faza) * 0.025 * _pasi.cat)
	_actualizeaza_repaus()
	# speriată, cu mâinile sus: palmele tremură puțin
	for l: String in _sus:
		var s := -1.0 if l == "D" else 1.0
		var tremur := Vector3(sin(_timp * 31.0 + s), sin(_timp * 26.0 + s * 2.0), sin(_timp * 23.0)) * 0.006 * _speriat.x
		(_sus[l] as Node3D).position = _brat[l].position + Vector3(MAINI_SUS.x * s, MAINI_SUS.y, MAINI_SUS.z) + tremur
	# brațele: legănate la mers, altfel spre ținta lor
	for l in ["D", "S"]:
		var tinta := _tinta_globala(l)
		if not _ocupata[l]:
			# la mers brațul vine în față cu piciorul celălalt
			var s := 1.0 if l == "D" else -1.0
			tinta += (global_basis.z * pas * s * 0.15 + Vector3.UP * pas * pas * 0.02) * (1.0 - sezut)
		_ik(l, tinta)
		var acum := punct_mana(l)
		if _mana_poz[l] != Vector3.INF and delta > 0.0:
			_mana_v[l] = (acum - (_mana_poz[l] as Vector3)) / delta
		_mana_poz[l] = acum
	_priveste(delta)
	if fumeaza and not _merge:
		_pana_la_fum -= delta
		if _pana_la_fum <= 0.0 and not _ocupata["D"] and is_instance_valid(joint) and joint.get_parent() == _antebrat["D"]:
			_pana_la_fum = randf_range(6.0, 9.0)
			trage_un_fum()
	if mananca and not _merge:
		_pana_la_muscatura -= delta
		if _pana_la_muscatura <= 0.0 and not _ocupata["D"]:
			_pana_la_muscatura = randf_range(2.5, 4.0)
			_musca()


func _priveste(delta: float) -> void:
	var tinta := Vector2.ZERO  # (în sus, într-o parte), radiani
	var nod := privire
	if nod == null:
		var jucator := get_tree().get_first_node_in_group("jucator") as Node3D
		if jucator and jucator.global_position.distance_to(global_position) < distanta_privire:
			nod = jucator.get_node("Cap") as Node3D
	if nod:
		var local := _corp.global_transform.affine_inverse() * nod.global_position - _cap.position
		tinta.y = clampf(atan2(local.x, local.z), -1.2, 1.2)
		tinta.x = clampf(-atan2(local.y, Vector2(local.x, local.z).length()), -0.5, 0.6)
	_cap_y.spre(tinta.y + Miscare.leagan(_timp * 1.2, _faza + 5.0) * 0.025, delta, 8.0)
	_cap_x.spre(tinta.x + Miscare.leagan(_timp * 1.1, _faza + 7.0) * 0.018 - _aplecat.x * 0.4, delta, 8.0)
	_cap_z.spre(clampf(-_cap_y.v * 0.05, -0.12, 0.12) - _cap_y.x * 0.06 + Miscare.leagan(_timp, _faza + 9.0) * 0.02, delta, 6.0)
	_cap.rotation = Vector3(_cap_x.x, _cap_y.x, _cap_z.x)


# ---------------------------------------------------------------- fumatul, mâncatul

## Trage un fum: mâna la gură, jarul se aprinde, ține fumul, lasă mâna, suflă.
func trage_un_fum() -> void:
	var gura_nod := Node3D.new()
	_cap.add_child(gura_nod)
	gura_nod.position = GURA + Vector3(0.02, -0.01, 0.03)
	await du_mana("D", gura_nod, 0.8)
	Sunet.reda_la(SUNET_TRAS, gura(), Sunet.VOLUM_EFECTE - 8.0, 0.05)
	var t := create_tween()
	t.tween_method(jar, 0.0, 1.0, 0.5)
	t.tween_interval(0.6)
	t.tween_method(jar, 1.0, 0.0, 0.8)
	await get_tree().create_timer(1.1, false).timeout
	await lasa_mana("D", 0.8)
	gura_nod.queue_free()
	await get_tree().create_timer(0.3, false).timeout
	sufla()
	a_tras.emit()


## Suflă fumul pe gură (un nor care iese înainte și se ridică).
func sufla() -> void:
	Sunet.reda_la(SUNET_SUFLAT, gura(), Sunet.VOLUM_EFECTE - 8.0, 0.05)
	var p := Lexy.fum(get_tree().current_scene, 1.0)
	p.global_position = gura()
	p.direction = global_basis.z + Vector3.UP * 0.2
	p.emitting = true
	p.finished.connect(p.queue_free)


## Fumul: un nor de particule cenușii care iese dintr-o dată (0 = un pufuleț mic, ca firul de la jar; 1 = un fum
## suflat). Particulele pornesc toate odată (one_shot, explosiveness 1): emise treptat, cele care încă n-au ieșit
## se desenau ca un pătrat negru la sursă. Pune `emitting = true` când vrei să iasă.
static func fum(parinte: Node, putere: float) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * lerpf(0.03, 0.09, putere)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.vertex_color_use_as_albedo = true
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	quad.material = mat
	p.mesh = quad
	var gradient := Gradient.new()
	gradient.colors = PackedColorArray([Color(0.75, 0.78, 0.78, 0.0), Color(0.75, 0.78, 0.78, 0.35 + 0.2 * putere),
		Color(0.7, 0.72, 0.74, 0.0)])
	gradient.offsets = PackedFloat32Array([0.0, 0.15, 1.0])
	p.color_ramp = gradient
	p.local_coords = false
	p.one_shot = true
	p.explosiveness = 1.0
	p.lifetime_randomness = 0.5
	p.emitting = false
	if putere <= 0.0:
		p.amount = 2
		p.lifetime = 2.2
		p.direction = Vector3.UP
		p.spread = 10.0
		p.initial_velocity_min = 0.03
		p.initial_velocity_max = 0.07
		p.gravity = Vector3(0.02, 0.08, 0.0)
		p.scale_amount_min = 0.6
		p.scale_amount_max = 2.2
	else:
		p.amount = 36
		p.lifetime = 2.6
		p.spread = 20.0
		p.initial_velocity_min = 0.1
		p.initial_velocity_max = 0.6
		p.damping_min = 0.3
		p.damping_max = 0.5
		p.gravity = Vector3(0, 0.12, 0)
		p.scale_amount_min = 0.8
		p.scale_amount_max = 3.0
	var curba := Curve.new()
	curba.add_point(Vector2(0.0, 0.4))
	curba.add_point(Vector2(1.0, 1.0))
	p.scale_amount_curve = curba
	parinte.add_child(p)
	return p


## Firul subțire de fum care urcă din jar: un pufuleț la fiecare 0,3 s din punctul `decalaj` al lui `nod`.
## Îl oprești cu `.stop()` pe timerul întors.
static func fir_de_fum(nod: Node3D, decalaj: Vector3) -> Timer:
	var ceas := Timer.new()
	ceas.wait_time = 0.3
	ceas.autostart = true
	nod.add_child(ceas)
	ceas.timeout.connect(func() -> void:
		if not nod.is_inside_tree():
			return
		var p := Lexy.fum(nod.get_tree().current_scene, 0.0)
		p.global_position = nod.global_transform * decalaj
		p.emitting = true
		p.finished.connect(p.queue_free))
	return ceas


## Ia o felie de pizza (din cutia de la `cutie`, punct global) și o ține în mâna dreaptă.
func ia_felie(cutie: Vector3) -> void:
	await du_mana("D", cutie + Vector3.UP * 0.06, 0.7)
	if _oprita:
		return
	felie = MODEL_FELIE.instantiate()
	felie.set_script(SCRIPT_MODEL)
	felie.set("material", MATERIAL)
	felie.set("umbre", false)
	tine_in_mana(felie, "D")
	await lasa_mana("D", 0.6)


var _cutie_pizza := Vector3.ZERO
var _muscaturi := 0


## Începe să mănânce pizza de la masă (cutia la `cutie`, global).
func incepe_pizza(cutie: Vector3) -> void:
	if _oprita:
		return
	_cutie_pizza = cutie
	await ia_felie(cutie)
	if _oprita:
		return
	_muscaturi = 0
	mananca = true


func _musca() -> void:
	var gura_nod := Node3D.new()
	_cap.add_child(gura_nod)
	gura_nod.position = GURA + Vector3(0.0, -0.02, 0.05)
	await du_mana("D", gura_nod, 0.6)
	if _oprita:
		gura_nod.queue_free()
		return
	Sunet.reda_la(SUNET_MUSCATURA, gura(), Sunet.VOLUM_EFECTE - 6.0, 0.08)
	_muscaturi += 1
	if is_instance_valid(felie):
		felie.scale.x = maxf(1.0 - _muscaturi * 0.22, 0.1)
	await get_tree().create_timer(0.25, false).timeout
	if _oprita:
		gura_nod.queue_free()
		return
	await lasa_mana("D", 0.6)
	gura_nod.queue_free()
	if _oprita:
		return
	if _muscaturi >= 4 and is_instance_valid(felie):
		# a terminat felia: coaja o lasă în cutie și ia alta
		mananca = false
		var coaja := felie
		felie = null
		await du_mana("D", _cutie_pizza + Vector3(0.08, 0.04, 0.0), 0.7)
		coaja.queue_free()
		await lasa_mana("D", 0.5)
		await get_tree().create_timer(1.5, false).timeout
		await incepe_pizza(_cutie_pizza)


## Se apleacă în față (0 = dreaptă) în `durata` secunde (ex. ca să ajungă la scrumieră).
func apleaca(cat: float, durata: float) -> void:
	var t := create_tween()
	t.tween_property(self, "_aplecare", cat, durata).set_custom_interpolator(Miscare.curba())
	await t.finished


## Adevărat cât mâna `l` face ceva (trage un fum, mușcă, ia ceva).
func mana_ocupata(l: String) -> bool:
	return _ocupata[l]


# ---------------------------------------------------------------- jaful (lexy_masa.gd)

## Se sperie și ridică mâinile, cu palmele lângă cap (felia rămâne în mâna dreaptă). Nu mai mănâncă.
func maini_sus(durata := 0.45) -> void:
	_oprita = true
	mananca = false
	frica = 1.0
	Sunet.reda_la(SUNET_MAINI_SUS, gura(), Sunet.VOLUM_EFECTE - 4.0, 0.05)
	for l in ["D", "S"]:
		if not _sus.has(l):
			var m := Node3D.new()
			m.name = "MainaSus" + l
			_corp.add_child(m)
			_sus[l] = m
		du_mana(l, _sus[l], durata)
	await get_tree().create_timer(durata, false).timeout


## Lasă mâinile jos, încet (încă speriată).
func maini_jos(durata := 1.2) -> void:
	for l in ["D", "S"]:
		lasa_mana(l, durata)
	await get_tree().create_timer(durata, false).timeout
	for l: String in _sus:
		(_sus[l] as Node3D).queue_free()
	_sus.clear()


## Bagă mâna stângă în buzunarul hanoracului, scoate o bancnotă de 5 dolari și ți-o întinde până la `spre`
## (punct global). Întoarce bancnota (încă în mâna ei).
func scoate_bancnota(spre: Vector3) -> Node3D:
	var buzunar := Node3D.new()
	_corp.add_child(buzunar)
	buzunar.position = BUZUNAR
	await du_mana("S", buzunar, 0.6)
	# scotocește puțin în buzunar
	for i in 2:
		await du_mana("S", _corp.global_transform * (BUZUNAR + Vector3(0.025, -0.02, -0.02)), 0.15)
		await du_mana("S", buzunar, 0.15)
	var b := MODEL_BANCNOTA.instantiate() as Node3D
	b.set_script(SCRIPT_MODEL)
	b.set("material", MATERIAL)
	b.set("umbre", false)
	tine_in_mana(b, "S")
	# o ține de un capăt, în picioare (bancnota e culcată în planul XZ al modelului)
	b.basis = Basis(Vector3.UP, 0.25) * Basis(Vector3.RIGHT, PI / 2.0)
	b.position = MANA["S"] + Vector3(0.0, -0.035, 0.0)
	Sunet.reda_la(SUNET_BANCNOTA, punct_mana("S"), Sunet.VOLUM_EFECTE - 4.0, 0.05)
	await get_tree().create_timer(0.15, false).timeout
	buzunar.queue_free()
	await du_mana("S", spre, 0.85)
	return b


## Pune felia de pizza (sau ce a rămas din ea) înapoi în cutie, cu mâna dreaptă.
func lasa_felia() -> void:
	var felii: Array[Node3D] = []
	for copil in _antebrat["D"].get_children():
		if copil is Node3D and copil.scene_file_path == MODEL_FELIE.resource_path:
			felii.append(copil)
	felie = null
	if felii.is_empty():
		return
	await du_mana("D", _cutie_pizza + Vector3(0.05, 0.04, 0.0), 0.8)
	for f in felii:
		# rămâne în cutie, culcată
		f.reparent(get_tree().current_scene, true)
		f.global_position = _cutie_pizza + Vector3(0.05, 0.015, 0.02)
		f.global_basis = Basis(Vector3.UP, randf() * TAU)
	await lasa_mana("D", 0.7)


## Moare: tot corpul devine ragdoll (bucățile modelului trec în corpuri fizice). Întoarce ragdoll-ul.
func omoara(impuls: Vector3) -> Ragdoll:
	mort = true
	mananca = false
	_oprita = true
	frica = 0.0
	set_process(false)
	for l in ["D", "S"]:
		var t: Tween = _tw[l]
		if t and t.is_valid():
			t.kill()
	return Ragdoll.din_model(_model, impuls, [])
