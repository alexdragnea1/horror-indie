class_name ExercitiuSala
extends Interactabil
## Un aparat din sala „Salsafit Gym” (sala.tscn, lângă Gun Store) pe care faci un set, la persoana întâi, ca o mică cutscenă
## (Cutscena: benzi negre, nu te miști): îți vezi pumnii (pumn_sala.glb) pe bară / pe gantere.
##  - `bench`: te culci pe bancă (capul spre suporturi), scoți bara de pe suporturi, `repetari` împinse, o pui la loc.
##  - `squat`: intri sub bara din cușcă, o iei pe spate (nu o vezi), un pas în față, `repetari` genuflexiuni, o pui la loc.
##  - `biceps`: iei perechea de gantere de pe rastel (`gantere`), ridici pe rând cu fiecare mână, le pui la loc.
## Coordonatele sunt ale nodului: originea la podea; la bancă în capul ei (perna merge spre +Z, spre tălpi), la cușcă
## între montanții din față (te uiți spre +Z, spre hol), la rastel în dreptul perechii (stai la +Z, te uiți spre -Z).
## După primul set gata dispare sarcina „Work out.” (`sarcina`) și se pune `marcaj_antrenat`.
## Quick time events (owner 14.12, QteSala): la bench o cobori singur și o împingi tu cu click stânga / dreapta pe rând,
## la squat cobori singur și te ridici apăsând repede Ctrl (tasta scutului), apoi un click ca s-o pui pe cârlige, la
## biceps dai click (stânga = mâna stângă, dreapta = dreapta) când cercul ajunge în inel. Fiecare repetare are
## `LIMITA_REPETARE` secunde; ratat = bara îți cade pe piept / o arunci în spate / ratezi cârligele, sau la biceps
## de `MAX_RATARI` ori „MISS”. Atunci setul se termină cu `replici_esuat` și nu se pune `marcaj_antrenat`.

@export_enum("bench", "squat", "biceps") var fel := "bench"
## Bara (bench, squat): stă pe suporturi la `loc_bara` (coordonatele nodului).
@export var bara: Node3D
## Biceps: cele două gantere de pe rastel (stânga, dreapta).
@export var gantere: Array[Node3D] = []
@export var repetari := 5
@export var indiciu_aparat := "[E] Bench press"
## Ce spui după set (scrise de Claude; owner-ul le poate schimba).
@export_multiline var replici_gata: PackedStringArray = []
## Ce spui când ai ratat QTE-ul (scrise de Claude; owner-ul le poate schimba).
@export_multiline var replici_esuat: PackedStringArray = []
@export var marcaj_antrenat := "s_a_antrenat"
@export var sarcina := "Work out."
## Fără day pass (`Sala.are_pass()` fals) aparatul nu merge (n-ai cum ajunge la el oricum; e doar o plasă de siguranță).
@export var cere_pass := true

const PUMN := preload("res://models/pumn_sala.glb")
const SCRIPT_MODEL := preload("res://scripts/model_ps2.gd")
const MATERIAL := preload("res://shaders/material_model.tres")
const SUNET_ICNET := preload("res://sunete/jucator_icnet.ogg")
const SUNET_BARA := preload("res://sunete/bara_pusa.ogg")
const SUNET_GANTERA := preload("res://sunete/gantera_pusa.ogg")
## Bench: unde stă bara pe suporturi, sus deasupra pieptului (brațele întinse) și jos, aproape de piept.
const BENCH_SUPORT := Vector3(0.0, 1.04, -0.09)
const BENCH_SUS := Vector3(0.0, 1.12, 0.3)
const BENCH_JOS := Vector3(0.0, 0.78, 0.34)
## Bench: ochii tăi culcat, cât te uiți în sus (radiani) și umerii (spre ei merg antebrațele).
const BENCH_OCHI := Vector3(0.0, 0.58, 0.12)
const BENCH_PRIVIRE := 1.13
const BENCH_UMAR := Vector3(0.2, 0.51, 0.32)
## Squat: bara pe cârlige, unde stă pe spatele tău (față de ochi: puțin mai jos, în spate) și cât de jos cobori.
const SQUAT_SUPORT := Vector3(0.0, 1.42, 0.36)
const SQUAT_PE_SPATE := Vector3(0.0, -0.14, 0.12)
const SQUAT_ADANC := 0.6
## Lățimea prizei (de la mijlocul barei).
const PRIZA := 0.42
## Biceps: unde stai, cotul (față de cameră) și lungimea antebrațului.
const BICEPS_LOC := Vector3(0.0, 0.0, 1.15)
const BICEPS_COT := Vector3(0.2, -0.5, -0.04)
const ANTEBRAT := 0.3
## Squat: unde cade bara când ratezi cârligele (pe barele de siguranță ale cuștii) și când renunți (pe podea, la gura
## cuștii); coordonatele nodului.
const SQUAT_SIGURANTA := Vector3(0.0, 0.89, 0.3)
const SQUAT_PE_JOS := Vector3(0.0, 0.225, 0.46)
## QTE: secunde pentru o repetare; cât umple o apăsare și cât se golește bara pe secundă (x = prima repetare, y =
## ultima: tot mai greu). La ~6 apăsări pe secundă prima repetare ține ~1,2 s, ultima ~2,5 s.
const LIMITA_REPETARE := 6.0
const PUTERE := Vector2(0.16, 0.125)
const DECADERE := Vector2(0.15, 0.35)
## Squat: cât ai ca să pui bara pe cârlige; biceps: câte „MISS” până pici setul.
const TIMP_CARLIGE := 3.5
const MAX_RATARI := 3

var _in_curs := false
var _jucator: CharacterBody3D
var _cap: Node3D
var _camera: Camera3D
var _pumni: Array[Node3D] = []
## Unde „pleacă” antebrațele fiecărui pumn (global; actualizat în _process).
var _umeri: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
## Interfața QTE a setului în curs și dacă l-ai terminat fără să ratezi.
var _qte: QteSala
var _reusit := true


func _ready() -> void:
	indiciu = indiciu_aparat
	set_process(false)
	await get_tree().process_frame
	_jucator = get_tree().get_first_node_in_group("jucator") as CharacterBody3D
	if _jucator:
		_cap = _jucator.get_node("Cap")
		_camera = _cap.get_node("Camera3D")
	for g in gantere:
		g.set_meta("loc", g.global_position)
		g.set_meta("rot", g.global_rotation)


func poate_fi_folosit() -> bool:
	return activ and not _in_curs and _jucator != null and (not cere_pass or Sala.are_pass())


func interactioneaza() -> void:
	if not poate_fi_folosit():
		return
	_in_curs = true
	folosit.emit()
	var c := Cutscena.porneste(self)
	_jucator.velocity = Vector3.ZERO
	var poz := _jucator.global_position
	var rot := _jucator.rotation.y
	var cap_y := _cap.position.y
	var cap_x := _cap.rotation.x
	# întâi te întorci spre aparat, apoi te „pune” acolo (fără fizică)
	# ce ții în mână (arma, mătura) îl lași deoparte cât faci setul: ai nevoie de ambele mâini
	var in_mana := Stare.in_mana
	Stare.tine_in_mana("")
	await c.priveste(global_position + Vector3.UP * 0.9, 0.4)
	_jucator.seteaza_purtat(true)
	_reusit = true
	_qte = QteSala.new()
	get_tree().current_scene.add_child(_qte)
	match fel:
		"bench":
			await _bench()
		"squat":
			await _squat()
		_:
			await _biceps()
	# te ridici înapoi unde erai
	var t := _tween()
	t.tween_property(_jucator, "global_position", poz, 0.6)
	t.tween_property(_cap, "position:y", cap_y, 0.6)
	t.tween_property(_cap, "rotation:x", clampf(cap_x, -0.3, 0.3), 0.6)
	t.tween_method(func(v: float) -> void: _jucator.rotation.y = v, _jucator.rotation.y,
		_jucator.rotation.y + angle_difference(_jucator.rotation.y, rot), 0.6)
	await t.finished
	_jucator.seteaza_purtat(false)
	Stare.tine_in_mana(in_mana)
	var replici := replici_gata if _reusit else replici_esuat
	if not replici.is_empty():
		Dialog.spune(replici)
		if Dialog.activ:
			await Dialog.terminat
	await c.opreste()
	if is_instance_valid(_qte):
		_qte.queue_free()
	_qte = null
	if _reusit and not Stare.e_marcat(marcaj_antrenat):
		Stare.marcheaza(marcaj_antrenat)
		if Stare.sarcina == sarcina:
			Stare.seteaza_sarcina("")
	_in_curs = false


func _tween() -> Tween:
	return create_tween().set_parallel().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


## Duce camera (ochii) în punctul global `ochi`, cu privirea spre unghiul `unghi` (în jurul lui Y; 0 = spre -Z) și
## `sus` (radiani), în `durata` secunde.
func _du_camera(ochi: Vector3, unghi: float, sus: float, durata: float) -> void:
	var t := _tween()
	t.tween_property(_jucator, "global_position", Vector3(ochi.x, global_position.y, ochi.z), durata)
	t.tween_property(_cap, "position:y", ochi.y - global_position.y, durata)
	t.tween_property(_cap, "rotation:x", sus, durata)
	t.tween_method(func(v: float) -> void: _jucator.rotation.y = v, _jucator.rotation.y,
		_jucator.rotation.y + angle_difference(_jucator.rotation.y, unghi), durata)
	await t.finished


## Unghiul (în jurul lui Y) cu care te uiți spre direcția locală `d` a nodului.
func _unghi_spre(d: Vector3) -> float:
	var g := global_basis * d
	return atan2(-g.x, -g.z)


# ---------------------------------------------------------------- pumnii

func _pumn() -> Node3D:
	var p := PUMN.instantiate() as Node3D
	p.set_script(SCRIPT_MODEL)
	p.set("material", MATERIAL)
	p.set("umbre", false)
	return p


func _pune_pumni(pe: Node3D, priza: float) -> void:
	for s in [-1.0, 1.0]:
		var p := _pumn()
		pe.add_child(p)
		p.position = Vector3(s * priza, 0.0, 0.0)
		_pumni.append(p)
	set_process(true)


func _scoate_pumni() -> void:
	set_process(false)
	for p in _pumni:
		if is_instance_valid(p):
			p.queue_free()
	_pumni.clear()


func _process(_delta: float) -> void:
	# fiecare pumn: antebrațul (+Y al modelului) spre umărul lui, dosul palmei (+Z) spre cameră (bench, squat) sau
	# dinspre ea (biceps: palma spre tine); axa barei (X) rămâne a barei / a ganterei
	var ochi := _camera.global_position
	for i in _pumni.size():
		var p := _pumni[i]
		if not is_instance_valid(p):
			continue
		var y := (_umeri[i] - p.global_position).normalized()
		var spre := (ochi - p.global_position).normalized() * (-1.0 if fel == "biceps" else 1.0)
		var z := (spre - y * y.dot(spre)).normalized()
		var x := y.cross(z)
		p.global_basis = Basis(x, y, z)


func _actualizeaza_umeri_bench() -> void:
	for i in 2:
		var s := -1.0 if i == 0 else 1.0
		_umeri[i] = to_global(Vector3(BENCH_UMAR.x * s, BENCH_UMAR.y, BENCH_UMAR.z))


func _umeri_camera(cot: Vector3) -> void:
	for i in 2:
		var s := -1.0 if i == 0 else 1.0
		_umeri[i] = _camera.global_transform * Vector3(cot.x * s, cot.y, cot.z)


# ---------------------------------------------------------------- bench

func _bench() -> void:
	# te așezi pe capătul băncii, apoi te culci (capul sub bară, tălpile spre +Z)
	var spre_talpi := _unghi_spre(Vector3.BACK)
	await _du_camera(to_global(Vector3(0.0, 1.2, 0.7)), spre_talpi, -0.3, 0.6)
	Sunet.reda_la(preload("res://sunete/canapea_asezat.ogg"), to_global(Vector3(0, 0.5, 0.6)), Sunet.VOLUM_EFECTE - 4.0, 0.1)
	await _du_camera(to_global(BENCH_OCHI), spre_talpi, BENCH_PRIVIRE, 0.9)
	_actualizeaza_umeri_bench()
	_pune_pumni(bara, PRIZA)
	await get_tree().create_timer(0.4, false).timeout
	# scoți bara de pe suporturi
	Sunet.reda_la(SUNET_BARA, bara.global_position, Sunet.VOLUM_EFECTE - 4.0, 0.1, 1.15)
	var sus := to_global(BENCH_SUS)
	var jos := to_global(BENCH_JOS)
	await _misca_bara(sus, 0.8)
	for i in repetari:
		var greu := float(i) / maxf(repetari - 1, 1)
		_qte.repetare("REP %d / %d" % [i + 1, repetari])
		# o cobori singur, controlat, apoi o împingi tu (QTE: click stânga / dreapta, pe rând): bara urcă după bară
		await _misca_bara(jos, 0.9 + greu * 0.3)
		var cat := 0.002 + greu * 0.005
		var urca := func(v: float) -> void:
			bara.global_position = jos.lerp(sus, ease(v, 0.7)) + Vector3(randf_range(-1, 1) * cat * 0.4,
				randf_range(-1, 1) * cat * 0.3, randf_range(-1, 1) * cat)
		var ok: bool = await _qte.apasa_repede("alternant", LIMITA_REPETARE, lerpf(PUTERE.x, PUTERE.y, greu),
			lerpf(DECADERE.x, DECADERE.y, greu), urca)
		if not ok:
			_reusit = false
			break
		Sunet.reda(SUNET_ICNET, Sunet.VOLUM_EFECTE - 8.0 + greu * 4.0, 0.1)
		await _misca_bara(sus, 0.2)
	_qte.ascunde()
	if _reusit:
		_qte.mesaj("SET COMPLETE", QteSala.CUL_TEAL)
	else:
		await _bench_ratat(jos, sus)
	# înapoi pe suporturi, cu zăngănit
	await _misca_bara(to_global(BENCH_SUPORT), 0.8)
	Sunet.reda_la(SUNET_BARA, bara.global_position, Sunet.VOLUM_EFECTE - 2.0, 0.1)
	_zguduie(0.25)
	_scoate_pumni()
	await get_tree().create_timer(0.5, false).timeout
	await _du_camera(to_global(Vector3(0.0, 1.2, 0.7)), spre_talpi, -0.2, 0.9)


## N-ai mai putut: bara îți cade pe piept, te chinui sub ea și o împingi înapoi încet, cu ultimele puteri.
func _bench_ratat(jos: Vector3, sus: Vector3) -> void:
	_qte.mesaj("FAILED", QteSala.CUL_ROSU_DESCHIS, 1.2)
	var piept := jos - Vector3.UP * 0.04
	var t := create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	t.tween_property(bara, "global_position", piept, 0.3)
	await t.finished
	Sunet.reda_la(SUNET_BARA, bara.global_position, Sunet.VOLUM_EFECTE, 0.1, 0.7)
	Sunet.reda(SUNET_ICNET, Sunet.VOLUM_EFECTE - 2.0, 0.1, &"Efecte", 0.8)
	_zguduie(0.9)
	_tremura(1.3, 0.012)
	await get_tree().create_timer(1.5, false).timeout
	Sunet.reda(SUNET_ICNET, Sunet.VOLUM_EFECTE - 4.0, 0.1, &"Efecte", 0.75)
	t = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	t.tween_method(func(a: float) -> void:
		bara.global_position = piept.lerp(sus, a) + Vector3(0.0, randf_range(-1, 1) * 0.006, randf_range(-1, 1) * 0.01),
		0.0, 1.0, 2.6)
	await t.finished


func _misca_bara(unde: Vector3, durata: float) -> void:
	var t := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	t.tween_property(bara, "global_position", unde, durata)
	await t.finished


## Bara (și pumnii) tremură puțin cât împingi (`cat` = cât de tare, în metri).
func _tremura(durata: float, cat: float) -> void:
	var baza := bara.position
	var t := create_tween()
	var n := int(durata / 0.05)
	for k in n:
		t.tween_property(bara, "position", baza + Vector3(randf_range(-1, 1) * cat * 0.4, randf_range(-1, 1) * cat * 0.3, randf_range(-1, 1) * cat), 0.05)
	t.tween_property(bara, "position", baza, 0.05)


func _zguduie(cat: float) -> void:
	var t := create_tween()
	t.tween_property(_camera, "rotation:z", 0.02 * cat * 4.0, 0.05)
	t.tween_property(_camera, "rotation:z", -0.015 * cat * 4.0, 0.06)
	t.tween_property(_camera, "rotation:z", 0.0, 0.08)


# ---------------------------------------------------------------- squat

func _squat() -> void:
	# genuflexiuni cu bara pe spate (owner 25.11: „normal stă pe spate”): nu vezi nici bara, nici mâinile, doar
	# camera coboară și urcă; bara (în spatele capului) merge după tine
	var spre_hol := _unghi_spre(Vector3.BACK)
	var bara_sus := to_global(SQUAT_SUPORT)
	# te lași puțin sub bară, cu spatele la ea, și te ridici cu ea pe umeri
	var ochi_sub := to_global(Vector3(0.0, 1.55, SQUAT_SUPORT.z + 0.12))
	await _du_camera(ochi_sub - Vector3.UP * 0.12, spre_hol, -0.05, 0.8)
	await get_tree().create_timer(0.3, false).timeout
	Sunet.reda_la(SUNET_BARA, bara.global_position, Sunet.VOLUM_EFECTE - 4.0, 0.1, 1.15)
	var urmareste := func(_v: float) -> void:
		bara.global_position = _corp() * SQUAT_PE_SPATE
	var t := _tween()
	t.tween_property(_cap, "position:y", ochi_sub.y - global_position.y, 0.5)
	t.tween_method(urmareste, 0.0, 1.0, 0.5)
	await t.finished
	# un pas în față, afară din cușcă
	var ochi_afara := to_global(Vector3(0.0, 1.55, SQUAT_SUPORT.z + 0.55))
	t = _tween()
	t.tween_property(_jucator, "global_position", Vector3(ochi_afara.x, global_position.y, ochi_afara.z), 0.7)
	t.tween_method(urmareste, 0.0, 1.0, 0.7)
	await t.finished
	var sus := _cap.position.y
	var jos := sus - SQUAT_ADANC
	for i in repetari:
		var greu := float(i) / maxf(repetari - 1, 1)
		_qte.repetare("REP %d / %d" % [i + 1, repetari])
		# cobori singur; te ridici tu (QTE: apeși repede Ctrl), cât de sus ești = cât de plină e bara
		t = create_tween().set_parallel().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		t.tween_property(_cap, "position:y", jos, 0.9 + greu * 0.2)
		t.tween_property(_cap, "rotation:x", -0.2, 0.9 + greu * 0.2)
		t.tween_method(urmareste, 0.0, 1.0, 0.9 + greu * 0.2)
		await t.finished
		var cat := 0.002 + greu * 0.004
		var ridica := func(v: float) -> void:
			_cap.position.y = lerpf(jos, sus, ease(v, 0.7)) + randf_range(-1, 1) * cat
			_cap.rotation.x = lerpf(-0.2, -0.05, v)
			bara.global_position = _corp() * SQUAT_PE_SPATE
		var ok: bool = await _qte.apasa_repede("ctrl", LIMITA_REPETARE, lerpf(PUTERE.x, PUTERE.y, greu),
			lerpf(DECADERE.x, DECADERE.y, greu), ridica)
		if not ok:
			_reusit = false
			break
		Sunet.reda(SUNET_ICNET, Sunet.VOLUM_EFECTE - 8.0 + greu * 4.0, 0.1, &"Efecte", 0.9)
	if not _reusit:
		_qte.ascunde()
		await _squat_ratat(ochi_afara, bara_sus, sus)
		return
	# pasul înapoi, sub cârlige
	t = _tween()
	t.tween_property(_jucator, "global_position", Vector3(ochi_sub.x, global_position.y, ochi_sub.z), 0.7)
	t.tween_method(urmareste, 0.0, 1.0, 0.7)
	await t.finished
	# pui bara pe cârlige (QTE: un click la timp)
	_qte.repetare("")
	var pus: bool = await _qte.apasa_o_data("RACK IT!", TIMP_CARLIGE)
	_qte.ascunde()
	if pus:
		t = _tween()
		t.tween_property(_cap, "position:y", ochi_sub.y - 0.12 - global_position.y, 0.5)
		t.tween_property(bara, "global_position", bara_sus, 0.5)
		await t.finished
		Sunet.reda_la(SUNET_BARA, bara.global_position, Sunet.VOLUM_EFECTE - 2.0, 0.1)
		_zguduie(0.25)
		_qte.mesaj("SET COMPLETE", QteSala.CUL_TEAL)
		await get_tree().create_timer(0.4, false).timeout
		return
	# ai ratat cârligele: bara cade pe barele de siguranță ale cuștii, apoi o ridici și o pui cum trebuie
	_reusit = false
	_qte.mesaj("MISSED THE HOOKS", QteSala.CUL_ROSU_DESCHIS, 1.0)
	t = create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	t.tween_property(bara, "global_position", to_global(SQUAT_SIGURANTA), 0.3)
	await t.finished
	Sunet.reda_la(SUNET_BARA, bara.global_position, Sunet.VOLUM_EFECTE, 0.1, 0.75)
	_zguduie(1.0)
	await get_tree().create_timer(0.5, false).timeout
	await _du_camera(ochi_sub, _unghi_spre(Vector3.FORWARD), -0.6, 0.7)
	await _ridica_bara_de_jos(bara_sus, ochi_sub)


## Nu te-ai mai putut ridica: arunci bara în spate (cade pe podea, la gura cuștii), te ridici gâfâind, te întorci și o
## pui la loc pe cârlige.
func _squat_ratat(ochi_afara: Vector3, bara_sus: Vector3, sus: float) -> void:
	_qte.mesaj("FAILED", QteSala.CUL_ROSU_DESCHIS, 1.2)
	var pe_jos := to_global(SQUAT_PE_JOS)
	var t := create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	t.tween_property(bara, "global_position", pe_jos, 0.35)
	await t.finished
	Sunet.reda_la(SUNET_BARA, bara.global_position, Sunet.VOLUM_EFECTE, 0.1, 0.65)
	Sunet.reda_la(SUNET_GANTERA, bara.global_position, Sunet.VOLUM_EFECTE - 2.0, 0.1, 0.7)
	_zguduie(1.2)
	Sunet.reda(SUNET_ICNET, Sunet.VOLUM_EFECTE - 4.0, 0.1, &"Efecte", 0.8)
	t = _tween()
	t.tween_property(_cap, "position:y", sus, 1.1)
	t.tween_property(_cap, "rotation:x", 0.0, 1.1)
	await t.finished
	await get_tree().create_timer(0.4, false).timeout
	# te întorci spre bară și te uiți în jos la ea
	await _du_camera(ochi_afara, _unghi_spre(Vector3.FORWARD), -0.75, 0.8)
	await _ridica_bara_de_jos(bara_sus, to_global(Vector3(0.0, 1.55, SQUAT_SUPORT.z + 0.4)))


## Te apleci după bara căzută, o ridici și o pui pe cârlige (cu privirea pe ea).
func _ridica_bara_de_jos(bara_sus: Vector3, ochi: Vector3) -> void:
	var t := _tween()
	t.tween_property(_cap, "position:y", ochi.y - global_position.y - 0.45, 0.6)
	t.tween_property(_cap, "rotation:x", -0.9, 0.6)
	await t.finished
	Sunet.reda(SUNET_ICNET, Sunet.VOLUM_EFECTE - 6.0, 0.1, &"Efecte", 0.85)
	t = _tween()
	t.tween_property(bara, "global_position", bara_sus, 1.2)
	t.tween_property(_cap, "position:y", ochi.y - global_position.y, 1.2)
	t.tween_property(_cap, "rotation:x", -0.1, 1.2)
	t.tween_property(_jucator, "global_position", Vector3(ochi.x, global_position.y, ochi.z), 1.2)
	await t.finished
	Sunet.reda_la(SUNET_BARA, bara.global_position, Sunet.VOLUM_EFECTE - 2.0, 0.1)
	_zguduie(0.3)
	await get_tree().create_timer(0.5, false).timeout


# ---------------------------------------------------------------- biceps

func _biceps() -> void:
	var spre_rastel := _unghi_spre(Vector3.FORWARD)
	await _du_camera(to_global(BICEPS_LOC + Vector3.UP * 1.55), spre_rastel, -0.6, 0.6)
	# te apleci și iei ganterele: zboară din rastel în pumni
	var pumni: Array[Node3D] = []
	for i in 2:
		var s := -1.0 if i == 0 else 1.0
		var p := _pumn()
		add_child(p)
		p.global_position = _mana_biceps(s, 0.0)
		pumni.append(p)
		_pumni.append(p)
	for i in 2:
		_umeri[i] = _corp() * Vector3(BICEPS_COT.x * (-1.0 if i == 0 else 1.0), BICEPS_COT.y, BICEPS_COT.z)
	set_process(true)
	for i in 2:
		var g := gantere[i] if i < gantere.size() else null
		if g:
			g.reparent(pumni[i], true)
			var t := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
			t.tween_property(g, "position", Vector3.ZERO, 0.35)
			t.parallel().tween_property(g, "rotation", Vector3.ZERO, 0.35)
	Sunet.reda_la(SUNET_GANTERA, global_position + Vector3.UP * 0.6, Sunet.VOLUM_EFECTE - 6.0, 0.1)
	await get_tree().create_timer(0.45, false).timeout
	# QTE: pe rând, mâna stângă (click stânga) și dreaptă (click dreapta), apăsat când cercul ajunge în inel
	var n := repetari * 2
	var facute := 0
	var ratari := 0
	while facute < n:
		var s := -1.0 if facute % 2 == 0 else 1.0
		var p := pumni[0 if s < 0 else 1]
		var greu := float(facute) / maxf(n - 1, 1)
		_qte.repetare("CURL %d / %d" % [facute + 1, n])
		var ok: bool = await _qte.la_timp(MOUSE_BUTTON_LEFT if s < 0 else MOUSE_BUTTON_RIGHT, lerpf(1.35, 0.95, greu))
		if ok:
			facute += 1
			var t := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
			t.tween_method(func(a: float) -> void: p.global_position = _mana_biceps(s, a), 0.0, 1.0, 0.55 + greu * 0.25)
			await t.finished
			if facute >= n - 2:
				Sunet.reda(SUNET_ICNET, Sunet.VOLUM_EFECTE - 10.0 + greu * 3.0, 0.1, &"Efecte", 1.05)
			t = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
			t.tween_method(func(a: float) -> void: p.global_position = _mana_biceps(s, a), 1.0, 0.0, 0.45)
			await t.finished
		else:
			# ratat: brațul se oprește la jumătate, tremură și cade la loc
			ratari += 1
			_qte.mesaj("MISS", QteSala.CUL_ROSU_DESCHIS, 0.25)
			var t := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
			t.tween_method(func(a: float) -> void:
				p.global_position = _mana_biceps(s, a) + Vector3(0, randf_range(-1, 1) * 0.006, 0), 0.0, 0.35, 0.35)
			t.chain().set_ease(Tween.EASE_IN).tween_method(func(a: float) -> void: p.global_position = _mana_biceps(s, a),
				0.35, 0.0, 0.25)
			await t.finished
			Sunet.reda_la(SUNET_GANTERA, p.global_position, Sunet.VOLUM_EFECTE - 10.0, 0.1, 1.2)
			if ratari >= MAX_RATARI:
				_reusit = false
				break
	_qte.ascunde()
	if _reusit:
		_qte.mesaj("SET COMPLETE", QteSala.CUL_TEAL)
	else:
		_qte.mesaj("FAILED", QteSala.CUL_ROSU_DESCHIS, 1.2)
	# le pui la loc pe rastel
	for i in 2:
		var g := gantere[i] if i < gantere.size() else null
		if g:
			var loc: Vector3 = g.get_meta("loc", g.global_position)
			g.reparent(get_parent(), true)
			var t := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
			t.tween_property(g, "global_position", loc, 0.4)
			t.parallel().tween_property(g, "global_rotation", g.get_meta("rot", Vector3.ZERO), 0.4)
	await get_tree().create_timer(0.42, false).timeout
	Sunet.reda_la(SUNET_GANTERA, global_position + Vector3.UP * 0.6, Sunet.VOLUM_EFECTE - 4.0, 0.1)
	_scoate_pumni()


## Mâna (pumnul) de pe latura `s` la ridicarea `a` (0 = brațul în jos, 1 = sus, la umăr), global: antebrațul se rotește
## în jurul cotului, din jos spre înainte și în sus.
func _mana_biceps(s: float, a: float) -> Vector3:
	var u := lerpf(0.15, 2.6, a)
	var cot := Vector3(BICEPS_COT.x * s, BICEPS_COT.y, BICEPS_COT.z)
	var local := cot + (Vector3.FORWARD * sin(u) + Vector3.DOWN * cos(u)) * ANTEBRAT + Vector3(-0.04 * s * a, 0, 0)
	# camera e aplecată în jos: cotul și mâna le ții față de corp (privirea pe orizontală), nu față de cameră

	return _corp() * local


func _corp() -> Transform3D:
	return Transform3D(Basis(Vector3.UP, _jucator.rotation.y), _camera.global_position)
