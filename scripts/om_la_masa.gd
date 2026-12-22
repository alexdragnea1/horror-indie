class_name OmLaMasa
extends Node3D
## Un om așezat (jucătorii de la masa de poker, bătrâna de la casă), animat din cod. Copilul `Model` = un .glb din
## casino_oameni.py (`Corp` → `Cap`, `BratD/S` → `AntebratD/S` → `Mana`; fumătorii au `Tigara` cu `Jar`).
##  - respiră, își mută privirea (`privire` = un Node3D, sau `priveste_punct`), din când în când se uită în altă parte;
##  - `fumeaza`: la câteva secunde duce țigara la gură, jarul se aprinde, suflă fumul; firul de fum urcă din jar;
##  - `await du_mana("D", punct, durata)` / `lasa_mana("D")`: brațul ajunge singur acolo (IK cu două oase, cotul se îndoaie
##    spre partea în care era în model, deci în repaus brațul stă exact ca în model);
##  - gesturi pentru poker: `await gest(punct)` (întinde mâna până acolo și o retrage), `await bate_masa()` (check).
## Mișcarea (Miscare): capul, trunchiul și umerii sunt arcuri amortizate (pornesc și se opresc lin); mâinile merg pe arc, nu
## în linie dreaptă, și duc cu ele viteza pe care o aveau; trunchiul se lasă puțin după mâna întinsă și după cap, iar mâinile
## care nu fac nimic rămân unde sunt (pe masă, pe tejghea), nu alunecă odată cu el.
## D = mâna dreaptă a lui (spre -X; modelul privește spre +Z).

## Spre ce se uită (null = drept înainte, sau `priveste_punct`).
@export var privire: Node3D
@export var fumeaza := true
## Cât de des trage din țigară (secunde, între două fumuri).
@export var pauza_fum := Vector2(7.0, 13.0)
## Cât de repede își mută capul.
@export var viteza_cap := 3.0
## Cât de des se uită „în altă parte” singur (secunde); 0 = niciodată.
@export var pauza_privire := Vector2(3.0, 7.0)
## Spre unde se îndoaie coatele la IK, în coordonatele corpului (`Corp`), pentru brațul de pe partea +X; pe partea
## cealaltă x e oglindit. (0,0,0) = ca în model (cotul spre unde era, bun pentru cei în picioare / la masă).
## Gym Bro (culcat pe spate): (1, -0.25, -1) = coatele în jos spre podea și puțin în lateral (owner 07.12).
@export var pol_cot := Vector3.ZERO
## Unde se uită când se uită „în altă parte” (puncte globale; gol = doar drept înainte).
var puncte_privire: Array[Vector3] = []
var priveste_punct := Vector3.INF

const GURA := Vector3(0.0, 0.112, 0.11)  # în coordonatele capului (originea în gât)
const SUNET_TRAS := preload("res://sunete/fum_tras.ogg")
const SUNET_SUFLAT := preload("res://sunete/fum_suflat.ogg")

var _model: Node3D
var _corp: Node3D
var _cap: Node3D
var _brat := {}
var _antebrat := {}
var _mana := {}
var _v1 := {}
var _v2 := {}
var _pol := {}
var _repaus := {}
var _spre := {"D": null, "S": null}
var _cat := {"D": 0.0, "S": 0.0}
var _ocupata := {"D": false, "S": false}
var _tw := {"D": null, "S": null}
var _jar: GeometryInstance3D
var _lumina_jar: OmniLight3D
var _timp := 0.0
var _pana_la_fum := 4.0
var _pana_la_privire := 2.0
var _privire_temp := Vector3.INF
var _corp_baza := Vector3.ONE
var _faza := 0.0
var _corp_rotatie := Vector3.ZERO
## Tresăritul: trunchiul lovit de un glonț (arc cu impuls), x = înainte / înapoi, z = într-o parte.
var _tresarire := Miscare.ArcV.new()
var _cap_x := Miscare.Arc.new()
var _cap_y := Miscare.Arc.new()
var _cap_z := Miscare.Arc.new()
## Cât se lasă trunchiul după mâini și după cap (radiani).
var _dupa := Miscare.ArcV.new()
var _aplecat := Miscare.Arc.new()
## Săltul mâinii pe drum (drumul e un arc) și viteza cu care a plecat, în coordonate globale.
var _salt := {"D": Vector3.ZERO, "S": Vector3.ZERO}
## Ultimul loc al țintei: dacă obiectul dispare (queue_free) cât mâna e încă pe drum, ea merge mai departe de acolo, nu sare.
var _ultim := {"D": Vector3.INF, "S": Vector3.INF}
var _mana_v := {"D": Vector3.ZERO, "S": Vector3.ZERO}
var _mana_poz := {"D": Vector3.INF, "S": Vector3.INF}
## Diferența dintre brațul din IK în repaus și cel din model (la brațele aproape întinse), ca repausul să fie exact modelul.
var _corectie := {}
## Axa în jurul căreia se îndoaie cotul acum: se mută lin, deci cotul nu se răstoarnă când mâna trece prin dreptul lui.
var _axa := {"D": Vector3.ZERO, "S": Vector3.ZERO}
## Unde ar fi trunchiul fără viață (respirație, lăsat după mâini): de el țin mâinile în repaus.
var _corp_fix := Transform3D.IDENTITY
## Legănatul pașilor (`mergi`).
var _pas_mers := 0.0
var _legan_mers := Miscare.Arc.new()
## Cât de vii sunt mișcările mici, de stat (0 = deloc).
@export var viata := 1.0
## Cât e aplecat în față trunchiul (radiani; biliardul).
var aplecare := 0.0


func _ready() -> void:
	_model = $Model
	_corp = _model.find_child("Corp", true, false)
	_cap = _model.find_child("Cap", true, false)
	_faza = randf() * TAU
	_corp_baza = _corp.scale
	_corp_rotatie = _corp.rotation
	for l in ["D", "S"]:
		_brat[l] = _model.find_child("Brat" + l, true, false)
		_antebrat[l] = _model.find_child("Antebrat" + l, true, false)
		# „Mana” (în Blender a doua se numește „Mana.001”, deci aici „Mana_001”)
		for c in (_antebrat[l] as Node3D).get_children():
			if c.name.begins_with("Mana"):
				_mana[l] = c
		_v1[l] = (_antebrat[l] as Node3D).position
		_v2[l] = (_mana[l] as Node3D).position
		# cotul se îndoaie spre unde era în model (în coordonatele corpului)
		_pol[l] = (_brat[l] as Node3D).basis * (_v1[l] as Vector3)
		if pol_cot != Vector3.ZERO:
			var semn := 1.0 if (_brat[l] as Node3D).position.x >= 0.0 else -1.0
			_pol[l] = Vector3(pol_cot.x * semn, pol_cot.y, pol_cot.z)
		# repausul mâinii, în coordonatele corpului
		_repaus[l] = (_brat[l] as Node3D).position + (_brat[l] as Node3D).basis * ((_v1[l] as Vector3) + (_v2[l] as Vector3))
	for l in ["D", "S"]:
		var b := _baze_ik(l, _repaus[l], _axa_cot(l, _repaus[l], _pol_model(l)))
		_corectie[l] = [b[0].inverse().get_rotation_quaternion(), b[1].inverse().get_rotation_quaternion()]
	_corp_fix = _corp.transform
	var tigara := _model.find_child("Tigara", true, false)
	if tigara == null:
		fumeaza = false
	else:
		_pregateste_jar.call_deferred()
	_pana_la_fum = randf_range(1.0, pauza_fum.y)
	_pana_la_privire = randf_range(0.5, 3.0)


func _pregateste_jar() -> void:
	await get_tree().process_frame
	_jar = _model.find_child("Jar", true, false) as GeometryInstance3D
	if _jar == null:
		return
	_lumina_jar = OmniLight3D.new()
	_lumina_jar.light_color = Color(1.0, 0.5, 0.25)
	_lumina_jar.light_energy = 0.2
	_lumina_jar.omni_range = 0.6
	_lumina_jar.light_volumetric_fog_energy = 0.0
	_jar.add_child(_lumina_jar)
	Lexy.fir_de_fum(_jar, Vector3.ZERO)
	jar(0.0)


## Cât de tare arde jarul (0 = mocnește, 1 = trage din țigară).
func jar(cat: float) -> void:
	if is_instance_valid(_jar):
		_jar.set_instance_shader_parameter("stralucire", lerpf(0.9, 3.2, cat))
	if is_instance_valid(_lumina_jar):
		_lumina_jar.light_energy = lerpf(0.2, 1.2, cat)


func _process(delta: float) -> void:
	_timp += delta
	# respirația: pieptul se umflă puțin
	var aer := sin(_timp * 1.7 + _faza)
	_corp.scale = _corp_baza * Vector3(1.0 + aer * 0.008, 1.0 + aer * 0.012, 1.0)
	_tresarire.spre(Vector3.ZERO, delta, 17.0)
	_aplecat.spre(aplecare, delta, 15.0)
	_legan_mers.spre(_pas_mers, delta, 14.0)
	var fix := _corp_rotatie + Vector3(_aplecat.x, 0.0, 0.0)
	_corp_fix = Transform3D(Basis.from_euler(fix), _corp.position)
	# trunchiul se lasă după mâna întinsă și după cap
	var dupa := Vector3(0.0, _cap_y.x * 0.13, 0.0)
	for l in ["D", "S"]:
		if _cat[l] > 0.0:
			var d: Vector3 = _corp_fix.affine_inverse() * (_model_corp().affine_inverse() * _tinta_globala(l)) - (_repaus[l] as Vector3)
			dupa += Vector3(clampf(d.z, -0.3, 0.5) * 0.16, clampf(d.z, -0.3, 0.5) * (0.16 if l == "D" else -0.16),
				clampf(-d.x, -0.4, 0.4) * 0.09)
	_dupa.spre(dupa * viata, delta, 6.5)
	# viața: greutatea trece încet dintr-o parte în alta (aproape deloc cât e aplecat peste ceva)
	var viu := viata * (1.0 - clampf(absf(_aplecat.x) * 2.0, 0.0, 0.8))
	var sta := Vector3(Miscare.leagan(_timp, _faza) * 0.011 - aer * 0.006, Miscare.leagan(_timp, _faza + 1.7) * 0.016,
		Miscare.leagan(_timp, _faza + 3.1) * 0.011) * viu
	_corp.rotation = fix + _dupa.x + sta + _tresarire.x + Vector3(0.0, _legan_mers.x * 1.4, _legan_mers.x)
	_priveste(delta)
	for l in ["D", "S"]:
		_ik(l, _tinta_globala(l))
		var acum := punct_mana(l)
		if _mana_poz[l] != Vector3.INF and delta > 0.0:
			_mana_v[l] = (acum - (_mana_poz[l] as Vector3)) / delta
		_mana_poz[l] = acum
	if fumeaza:
		_pana_la_fum -= delta
		if _pana_la_fum <= 0.0 and not _ocupata["D"]:
			_pana_la_fum = randf_range(pauza_fum.x, pauza_fum.y)
			trage_un_fum()
	if pauza_privire.x > 0.0 and not puncte_privire.is_empty():
		_pana_la_privire -= delta
		if _pana_la_privire <= 0.0:
			_pana_la_privire = randf_range(pauza_privire.x, pauza_privire.y)
			_privire_temp = puncte_privire.pick_random() if randf() < 0.75 else Vector3.INF


func _priveste(delta: float) -> void:
	var tinta := Vector3.INF
	if is_instance_valid(privire):
		tinta = privire.global_position
	elif priveste_punct != Vector3.INF:
		tinta = priveste_punct
	elif _privire_temp != Vector3.INF:
		tinta = _privire_temp
	var dorit := Vector2.ZERO
	if tinta != Vector3.INF:
		var parinte := _cap.get_parent() as Node3D
		var d := parinte.global_basis.inverse() * (tinta - _cap.global_position)
		var orizontal := Vector2(d.x, d.z).length()
		dorit = Vector2(clampf(atan2(-d.y, orizontal), -0.5, 0.6), clampf(atan2(d.x, d.z), -1.1, 1.1))
	# capul: pornește lin, se oprește lin, se înclină puțin când se întoarce și nu stă niciodată țeapăn
	var omega := viteza_cap * 2.1
	_cap_y.spre(dorit.y + Miscare.leagan(_timp * 1.3, _faza + 5.0) * 0.02 * viata, delta, omega)
	_cap_x.spre(dorit.x + Miscare.leagan(_timp * 1.1, _faza + 7.0) * 0.016 * viata - _tresarire.x.x * 0.6, delta, omega)
	_cap_z.spre(clampf(-_cap_y.v * 0.05, -0.12, 0.12) - _cap_y.x * 0.05 - _tresarire.x.z * 0.5, delta, 7.0)
	_cap.rotation = Vector3(_cap_x.x, _cap_y.x, _cap_z.x)


# ---------------------------------------------------------------- brațele (IK)

## Duce mâna `l` la `tinta` (Node3D sau punct global) în `durata` secunde.
func du_mana(l: String, tinta: Variant, durata: float) -> void:
	_ocupata[l] = true
	_ultim[l] = _punct(tinta)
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


func lasa_mana(l: String, durata := 0.6) -> void:
	var v0: Vector3 = _mana_v[l]
	# de unde e mâna acum (și cu arcul întrerupt), înapoi la locul ei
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


## Arcul de pe drum: mâna se ridică puțin la mijloc (cât e drumul de lung), iar viteza cu care a plecat se stinge lin.
func _pe_drum(l: String, v: float, v0: Vector3, durata: float, lungime: float) -> void:
	var sus := 16.0 * v * v * (1.0 - v) * (1.0 - v) * minf(lungime * 0.16, 0.06)
	var hv := v * (1.0 + v * v * (-6.0 + v * (8.0 - 3.0 * v))) * durata
	_salt[l] = Vector3.UP * sus + v0.limit_length(1.5) * hv


func mana_ocupata(l: String) -> bool:
	return _ocupata[l]


## Unde e acum punctul dintre degete (global).
func punct_mana(l: String) -> Vector3:
	return (_mana[l] as Node3D).global_position


func nod_mana(l: String) -> Node3D:
	return _mana[l]


func gura() -> Vector3:
	return _cap.global_transform * GURA


func _tween_mana(l: String) -> Tween:
	var vechi: Tween = _tw[l]
	if vechi and vechi.is_valid():
		vechi.kill()
	var t := create_tween()  # liniar: curba (Miscare.neted) o pune cine o folosește
	_tw[l] = t
	return t


func _punct(tinta: Variant) -> Vector3:
	return (tinta as Node3D).global_position if tinta is Node3D else tinta


## Părintele trunchiului (de obicei Model), în lume.
func _model_corp() -> Transform3D:
	return (_corp.get_parent() as Node3D).global_transform


## Locul mâinii în repaus: ține de trunchiul fără legănat, deci mâna de pe masă nu alunecă.
func _repaus_global(l: String) -> Vector3:
	return _model_corp() * (_corp_fix * (_repaus[l] as Vector3))


func _tinta_globala(l: String) -> Vector3:
	var repaus := _repaus_global(l)
	var spre: Variant = _spre[l]
	if _cat[l] <= 0.0 or typeof(spre) == TYPE_NIL:
		return repaus
	# (un obiect șters e `== null`, de asta se uită la tip)
	if typeof(spre) == TYPE_OBJECT and not is_instance_valid(spre):
		if _ultim[l] == Vector3.INF:
			return repaus
	else:
		_ultim[l] = _punct(spre)
	return repaus.lerp(_ultim[l], _cat[l]) + (_salt[l] as Vector3)


## Încotro se îndoaie cotul în model.
func _pol_model(l: String) -> Vector3:
	return _v1[l]


func _ik(l: String, tinta: Vector3) -> void:
	var cat: float = clampf(_cat[l], 0.0, 1.0)
	# în repaus cotul stă ca în model; pe drum trece lin spre `pol_cot`
	var pol := _pol_model(l).normalized().slerp((_pol[l] as Vector3).normalized(), Miscare.neted(cat * 2.5)) \
		if pol_cot != Vector3.ZERO else (_pol[l] as Vector3)
	var loc := _corp.global_transform.affine_inverse() * tinta
	# mâna mai sus de umăr: cotul iese în lateral și în jos (altfel ar trebui să treacă prin corp)
	if pol_cot == Vector3.ZERO and cat > 0.0:
		var sus := smoothstep(-0.12, 0.2, loc.y - (_brat[l] as Node3D).position.y) * cat
		var afara := Vector3(signf((_brat[l] as Node3D).position.x), -0.55, -0.1).normalized()
		pol = pol.normalized().lerp(afara, sus)
	var axa := _axa_cot(l, loc, pol)
	if _axa[l] != Vector3.ZERO and cat > 0.0:
		var veche: Vector3 = _axa[l]
		axa = Miscare.axa_lina(veche, axa, (loc - (_brat[l] as Node3D).position).normalized(), 1.0 - exp(-get_process_delta_time() * 16.0))
	_axa[l] = axa
	var b := _baze_ik(l, loc, axa)
	var c: Array = _corectie[l]
	(_brat[l] as Node3D).basis = b[0] * Basis((c[0] as Quaternion).slerp(Quaternion.IDENTITY, cat))
	(_antebrat[l] as Node3D).basis = b[1] * Basis((c[1] as Quaternion).slerp(Quaternion.IDENTITY, cat))


## Axa de îndoire a cotului, ca el să iasă spre `pol`.
func _axa_cot(l: String, tinta: Vector3, pol: Vector3) -> Vector3:
	var t := tinta - (_brat[l] as Node3D).position
	var axa := t.cross(pol)
	return axa.normalized() if axa.length() > 0.001 else Vector3.RIGHT


## Brațul și antebrațul care duc mâna la `tinta` (în coordonatele trunchiului), cu cotul îndoit în jurul lui `axa_dorita`.
func _baze_ik(l: String, tinta: Vector3, axa_dorita: Vector3) -> Array[Basis]:
	var t := tinta - (_brat[l] as Node3D).position
	var v1: Vector3 = _v1[l]
	var v2: Vector3 = _v2[l]
	var l1 := v1.length()
	var l2 := v2.length()
	var d := maxf(Miscare.intins(t.length(), l1 + l2 - 0.003), absf(l1 - l2) + 0.01)
	var dir := t.normalized() if t.length() > 0.001 else Vector3.FORWARD
	var cos_a := (l1 * l1 + d * d - l2 * l2) / (2.0 * l1 * d)
	var a := acos(clampf(cos_a, -1.0, 1.0))
	# perpendiculară pe direcția brațului
	var axa := axa_dorita - dir * axa_dorita.dot(dir)
	axa = axa.normalized() if axa.length() > 0.001 else Vector3.RIGHT
	var u := dir.rotated(axa, a)
	var cot := u * l1
	var f := (dir * d - cot).normalized()
	var r1 := Basis(Quaternion(v1.normalized(), u))
	var r2 := Basis(Quaternion((r1 * v2).normalized(), f)) * r1
	return [r1, r1.inverse() * r2]


## Merge (picioarele nu se văd, sunt după tejghea) până la `unde` (coordonatele părintelui), întors spre `unghi`: pornește și se
## oprește lin, urcă și coboară la fiecare pas și trece greutatea de pe un picior pe altul.
func mergi(unde: Vector3, unghi: float, durata: float, pasi := 3) -> Tween:
	var de_la := position
	var unghi0 := rotation.y
	var intors := angle_difference(unghi0, unghi)
	var t := create_tween()
	t.tween_method(func(v: float) -> void:
		var plin := sin(PI * v)
		position = de_la.lerp(unde, Miscare.neted(v)) + Vector3.UP * (0.5 - 0.5 * cos(TAU * v * pasi)) * 0.022 * plin
		rotation.y = unghi0 + intors * Miscare.neted(v * 1.35)
		_pas_mers = sin(PI * v * pasi) * 0.035 * plin, 0.0, 1.0, durata)
	return t


# ---------------------------------------------------------------- gesturi

## Trage din țigară: mâna la gură, jarul se aprinde, apoi suflă un nor de fum.
func trage_un_fum() -> void:
	if not fumeaza or _ocupata["D"]:
		return
	var la_gura := Node3D.new()
	_cap.add_child(la_gura)
	la_gura.position = GURA + Vector3(-0.02, -0.02, 0.06)
	await du_mana("D", la_gura, 0.9)
	Sunet.reda_la(SUNET_TRAS, gura(), Sunet.VOLUM_EFECTE - 10.0, 0.1)
	var t := create_tween()
	t.tween_method(jar, 0.0, 1.0, 0.5)
	await get_tree().create_timer(1.1, false).timeout
	jar(0.4)
	await lasa_mana("D", 0.8)
	la_gura.queue_free()
	await get_tree().create_timer(0.3, false).timeout
	jar(0.0)
	Sunet.reda_la(SUNET_SUFLAT, gura(), Sunet.VOLUM_EFECTE - 12.0, 0.1)
	var nor := Node3D.new()
	get_tree().current_scene.add_child(nor)
	nor.global_position = gura() + global_basis.z * 0.06
	Lexy.fum(nor, 0.7)
	get_tree().create_timer(4.0, false).timeout.connect(nor.queue_free)


## Întinde mâna până la `punct` (ex. pune jetoane în pot) și o retrage. Folosește mâna liberă (fumătorii, stânga).
func gest(punct: Vector3, durata := 0.55) -> void:
	var l := "S" if (fumeaza or _ocupata["D"]) else "D"
	if _ocupata[l]:
		return
	await du_mana(l, punct, durata)
	await get_tree().create_timer(0.15, false).timeout
	await lasa_mana(l, durata)


## „Check”: bate de două ori cu degetele în masă.
func bate_masa() -> void:
	var l := "S" if (fumeaza or _ocupata["D"]) else "D"
	if _ocupata[l]:
		return
	var repaus: Vector3 = _corp.global_transform * (_repaus[l] as Vector3)
	for i in 2:
		await du_mana(l, repaus + Vector3.UP * 0.07, 0.16)
		await du_mana(l, repaus + Vector3.UP * 0.005, 0.09)
	await lasa_mana(l, 0.2)


## Un glonț (TintaOm): trunchiul e smucit în direcția lui, apoi revine. `putere` mică = doar se sperie.
func tresare(directie: Vector3, putere := 1.0) -> void:
	var local := global_basis.inverse() * directie
	local.y = 0.0
	local = local.normalized() if local.length() > 0.01 else Vector3.BACK
	_tresarire.loveste(Vector3(local.z * 0.22, 0.0, -local.x * 0.18) * putere, 17.0)
