extends Interactabil
## Patul din camera jucătorului. După ce ai venit acasă noaptea (`marcaj_necesar`) și până dormi: „[E] Sleep”.
## Somnul: te așezi pe marginea patului, oftezi (`replici_somn`), te întinzi cu capul pe pernă, te uiți la tavan,
## pleoapele se lasă greu de câteva ori și se închid; sunetul se stinge, apoi `marcaj_dormit` + `marcaj_dimineata` și, pe negru,
## scena se reîncarcă dimineața (`scena_dupa`, `titlu_dupa`). Cu `marcaj_dormit` fără `marcaj_trezit` (dimineața, sau
## Continue de atunci) te trezești în pat: pleoapele se deschid greu și te ridici.
## După final (`marcaj_liber`, free roam) patul merge oricând și te trezești în pat a doua zi.
## Coordonatele sunt în spațiul patului (tăblia spre +X, partea liberă spre +Z).

@export var marcaj_necesar := "a_venit_acasa"
@export var marcaj_dormit := "a_dormit"
@export var marcaj_trezit := "s_a_trezit_in_pat"
@export_multiline var replici_somn: PackedStringArray = ["You: What a fucking night..."]
## Unde stai lângă pat, unde te așezi pe margine și unde îți sunt picioarele când ești întins.
@export var loc_langa := Vector3(0.1, 0.0, 1.0)
@export var loc_sezut := Vector3(0.1, 0.0, 0.5)
@export var loc_intins := Vector3(0.55, 0.0, 0.0)
## Înălțimea ochilor: așezat pe margine și întins cu capul pe pernă (față de podea).
@export var ochi_sezut := 1.0
@export var ochi_intins := 0.8
@export var sunet_scartait: AudioStream
@export var sunet_patura: AudioStream
## Unde te trezești (gol = „To be continued...” și meniul principal) și ce scrie jos în stânga.
@export_file("*.tscn") var scena_dupa := "res://scenes/nivel_test.tscn"
@export_multiline var titlu_dupa := "Home\nNext day, 12:24 PM"
@export var marcaj_dimineata := "e_dimineata"

@export_group("Începutul jocului")
## La joc nou te trezești în pat (aceeași trezire ca după somn) și, așezat pe margine, spui replica asta.
@export var marcaj_prima_trezire := "s_a_trezit_la_inceput"
@export_multiline var replici_prima_trezire: PackedStringArray = ["You: What time is it?"]

@export_group("A doua noapte")
## După atacul de la conac: același somn, cu marcajele astea (după primul somn, `marcaj_dormit`, se folosesc ele).
@export var marcaj_necesar_2 := "a_venit_acasa_dupa_atac"
@export var marcaj_dormit_2 := "a_dormit_dupa_atac"
@export var marcaj_trezit_2 := "s_a_trezit_ziua_orasului"
@export var marcaj_dimineata_2 := "ziua_orasului"
@export_multiline var titlu_dupa_2 := "Home\nNext day, 9:58 AM"
## Replica de pe marginea patului (scrisă de Claude, owner-ul o poate schimba).
@export_multiline var replici_somn_2: PackedStringArray = ["You: What a fucking day..."]

@export_group("A treia noapte")
## După Warlock (te-ai întors de la motel la 11:20 PM): același somn. Când te ridici din pat dimineața vine pe telefon
## știrea cu vrăjitoarea (`StiriDimineata`, stiri_telefon.gd, după `marcaj_trezit_3`).
@export var marcaj_necesar_3 := "a_venit_acasa_dupa_motel"
@export var marcaj_dormit_3 := "a_dormit_dupa_motel"
@export var marcaj_trezit_3 := "s_a_trezit_ziua_primariei"
@export var marcaj_dimineata_3 := "ziua_primariei"
@export_multiline var titlu_dupa_3 := "Home\nNext day, 10:31 AM"
## Replica de pe marginea patului (scrisă de Claude, owner-ul o poate schimba).
@export_multiline var replici_somn_3: PackedStringArray = ["You: I killed a warlock today and nobody even said thank you..."]

@export_group("După final")
## După `marcaj_liber` (jocul terminat; owner 17.10: free roam) patul merge mereu: același somn, te trezești în pat
## a doua zi. `marcaj_zile_liber` = câte nopți ai dormit așa, `marcaj_trezit_liber` = după a câta te-ai ridicat.
@export var marcaj_liber := "jocul_terminat"
@export var marcaj_zile_liber := "nopti_dupa_final"
@export var marcaj_trezit_liber := "trezit_dupa_final"
## Scrise de Claude; owner-ul le poate schimba.
@export_multiline var titlu_dupa_liber := "Home\nNext day, 10:15 AM"
@export_multiline var replici_somn_liber: PackedStringArray = ["You: No witches, no warlocks. Just sleep."]
## Prima noapte de după final (vii de la Head Witch, ai vorbit cu Mom pe bancă; owner 24.11).
@export_multiline var replici_somn_final: PackedStringArray = ["You: Can I catch a fucking break?"]
## Owner 25.11: nu mai dormi imediat după ce te-ai trezit. Patul merge abia după ce ai ieșit din casă de la ultima
## trezire: `marcaj_iesit_liber` = după a câta noapte ai ieșit (îl pune acasa_noaptea.gd când deschizi ușa de la
## intrare). Până atunci, la E: `replici_abia_trezit` (Claude).
@export var marcaj_iesit_liber := "iesit_dupa_noaptea"
@export_multiline var replici_abia_trezit: PackedStringArray = ["You: I literally just woke up."]

var _in_curs := false


## Al câtelea somn urmează (1, 2 sau 3): după fiecare somn, patul trece la marcajele grupului următor.
func _noaptea() -> int:
	if Stare.e_marcat(marcaj_dormit_2):
		return 3
	if Stare.e_marcat(marcaj_dormit):
		return 2
	return 1


## Ultimul somn făcut (0 = niciunul).
func _ultimul_somn() -> int:
	if Stare.e_marcat(marcaj_dormit_3):
		return 3
	return _noaptea() - 1


func _necesar() -> String:
	return [marcaj_necesar, marcaj_necesar_2, marcaj_necesar_3][_noaptea() - 1]


func _dormit() -> String:
	return [marcaj_dormit, marcaj_dormit_2, marcaj_dormit_3][_noaptea() - 1]


func _trezit() -> String:
	return [marcaj_trezit, marcaj_trezit_2, marcaj_trezit_3][maxi(_ultimul_somn(), 1) - 1]
var _pleoape: Array[ColorRect] = []
var _strat: CanvasLayer
var _cap: Node3D
## Capul: x = cât privești în sus, y = cât e întors într-o parte (în jurul gâtului, nu al trupului:
## întins pe spate, asta îl întoarce pe pernă spre cameră, ceea ce un simplu rotation.y n-ar face).
var _cap_poza := Vector2.ZERO:
	set(v):
		_cap_poza = v
		if _cap:
			_cap.basis = Basis(Vector3.RIGHT, v.x) * Basis(Vector3.UP, v.y)


func _ready() -> void:
	indiciu = "[E] Sleep"
	await get_tree().process_frame
	var jucator := get_tree().get_first_node_in_group("jucator") as Node3D
	if jucator == null:
		return
	var nopti := int(Stare.valoare_marcaj(marcaj_zile_liber, 0))
	if nopti > int(Stare.valoare_marcaj(marcaj_trezit_liber, 0)):
		_trezeste(jucator, marcaj_trezit_liber, [], nopti)
	elif _ultimul_somn() > 0:
		if not Stare.e_marcat(_trezit()):
			_trezeste(jucator, _trezit())
	elif Stare.marcaje.is_empty() and Stare.nume_jucator == "":
		# doar la un joc chiar nou: salvările vechi, făcute înainte de trezire, au deja marcaje/nume
		_trezeste(jucator, marcaj_prima_trezire, replici_prima_trezire)


func poate_fi_folosit() -> bool:
	if Stare.e_marcat(marcaj_liber):
		return not _in_curs
	return not _in_curs and Stare.e_marcat(_necesar()) and not Stare.e_marcat(_dormit())


## După final: ai ieșit din casă de când te-ai trezit ultima dată (sau n-ai dormit încă de la final)?
func _poate_dormi_liber() -> bool:
	return int(Stare.valoare_marcaj(marcaj_iesit_liber, 0)) >= int(Stare.valoare_marcaj(marcaj_zile_liber, 0))


func interactioneaza() -> void:
	if not poate_fi_folosit():
		return
	if Stare.e_marcat(marcaj_liber) and not _poate_dormi_liber():
		_in_curs = true
		Dialog.spune(replici_abia_trezit)
		if Dialog.activ:
			await Dialog.terminat
		_in_curs = false
		return
	_in_curs = true
	var n := _noaptea()
	var liber := Stare.e_marcat(marcaj_liber)
	folosit.emit()
	var jucator := get_tree().get_first_node_in_group("jucator") as Node3D
	var cap: Node3D = jucator.get_node("Cap")
	var inaltime_ochi := cap.position.y
	_cap = cap
	_cap_poza = Vector2(cap.rotation.x, 0.0)
	var c := Cutscena.porneste(self)
	jucator.seteaza_purtat(true)
	# te duci lângă pat, cu fața spre el
	await c.priveste(to_global(Vector3(0.4, 0.5, 0.0)), 0.6)
	var tween := _tween()
	tween.tween_property(jucator, "global_position", to_global(loc_langa), 0.7)
	await tween.finished
	# te așezi pe margine, cu spatele la perete
	tween = _tween()
	tween.tween_property(jucator, "global_position", to_global(loc_sezut), 0.8)
	tween.tween_property(cap, "position:y", ochi_sezut, 0.8)
	tween.tween_property(jucator, "rotation:y", _unghi_spre(Vector3(0, 0, 1)), 0.8)
	tween.tween_property(self, "_cap_poza", Vector2(-0.35, 0.0), 0.8)
	await get_tree().create_timer(0.55, false).timeout
	Sunet.reda_la(sunet_scartait, to_global(loc_sezut), Sunet.VOLUM_EFECTE, 0.05, 1.25)
	await tween.finished
	await get_tree().create_timer(0.5, false).timeout
	var replici: PackedStringArray = replici_somn_liber if liber else [replici_somn, replici_somn_2, replici_somn_3][n - 1]
	if liber and int(Stare.valoare_marcaj(marcaj_zile_liber, 0)) == 0:
		replici = replici_somn_final
	if not replici.is_empty():
		Dialog.spune(replici)
		if Dialog.activ:
			await Dialog.terminat
	await get_tree().create_timer(0.4, false).timeout
	# te întinzi: capul pe pernă (+X), picioarele spre -X, privirea spre tavan, capul puțin într-o parte
	Sunet.reda_la(sunet_patura, to_global(loc_intins), Sunet.VOLUM_EFECTE, 0.05, 0.7)
	tween = _tween()
	tween.tween_property(jucator, "global_position", to_global(loc_intins), 1.3)
	tween.tween_property(jucator, "rotation:y", jucator.rotation.y + angle_difference(jucator.rotation.y, _unghi_spre(Vector3(-1, 0, 0))), 1.3)
	tween.tween_property(cap, "position:y", ochi_intins, 1.3)
	tween.tween_property(self, "_cap_poza", Vector2(1.32, 0.0), 1.3)
	await get_tree().create_timer(0.7, false).timeout
	Sunet.reda_la(sunet_scartait, to_global(loc_intins), Sunet.VOLUM_EFECTE, 0.05, 0.9)
	await tween.finished
	var lanterna: SpotLight3D = cap.get_node("Camera3D/Lanterna")
	if lanterna.visible:
		await get_tree().create_timer(0.4, false).timeout
		lanterna.visible = false
		Stare.lanterna = false
		Sunet.reda(jucator.lanterna_oprita, Sunet.VOLUM_EFECTE, 0.05)
	await c.opreste()
	Stare.meniu_deschis = true
	await get_tree().create_timer(1.5, false).timeout
	# capul alunecă pe pernă spre cameră, pleoapele se lasă
	_tween().tween_property(self, "_cap_poza", Vector2(0.6, 1.1), 6.0)
	_fa_pleoape(0.0)
	var t := create_tween().set_trans(Tween.TRANS_SINE)
	t.tween_method(_pleoape_la, 0.0, 0.6, 1.6)
	t.tween_method(_pleoape_la, 0.6, 0.15, 0.5)
	t.tween_interval(0.6)
	t.tween_method(_pleoape_la, 0.15, 0.85, 1.4)
	t.tween_method(_pleoape_la, 0.85, 0.5, 0.7)
	t.tween_interval(0.4)
	t.tween_method(_pleoape_la, 0.5, 1.0, 2.0)
	t.parallel().tween_method(func(db: float) -> void: AudioServer.set_bus_volume_db(0, db), 0.0, -40.0, 3.0)
	await t.finished
	await get_tree().create_timer(1.5, false).timeout
	# pe negru: te pune lângă pat, ca salvarea să nu te lase înțepenit în saltea
	jucator.global_position = to_global(loc_langa)
	jucator.rotation.y = _unghi_spre(Vector3(0, 0, -1))
	cap.position.y = inaltime_ochi
	cap.rotation = Vector3.ZERO
	jucator.seteaza_purtat(false)
	Stare.seteaza_sarcina("")
	if liber:
		Stare.marcheaza(marcaj_zile_liber, int(Stare.valoare_marcaj(marcaj_zile_liber, 0)) + 1)
		Tranzitie.mergi_la(scena_dupa, titlu_dupa_liber)
		return
	Stare.marcheaza([marcaj_dimineata, marcaj_dimineata_2, marcaj_dimineata_3][n - 1])
	Stare.marcheaza([marcaj_dormit, marcaj_dormit_2, marcaj_dormit_3][n - 1])
	if scena_dupa != "":
		Tranzitie.mergi_la(scena_dupa, [titlu_dupa, titlu_dupa_2, titlu_dupa_3][n - 1])
	else:
		await _de_continuat()


## La Continue după somn (și la joc nou): ești întins, deschizi ochii greu și te ridici lângă pat; dacă sunt
## `replici`, le spui așezat pe margine. La sfârșit pune `marcaj` (cu `valoare`).
func _trezeste(jucator: Node3D, marcaj: String, replici: PackedStringArray = [], valoare: Variant = true) -> void:
	_in_curs = true
	var cap: Node3D = jucator.get_node("Cap")
	var inaltime_ochi := cap.position.y
	_cap = cap
	_cap_poza = Vector2(cap.rotation.x, 0.0)
	jucator.seteaza_purtat(true)
	jucator.global_position = to_global(loc_intins)
	jucator.rotation.y = _unghi_spre(Vector3(-1, 0, 0))
	cap.position.y = ochi_intins
	_cap_poza = Vector2(0.6, 1.1)
	Stare.meniu_deschis = true
	_fa_pleoape(1.0)
	while Tranzitie.activa:
		await get_tree().process_frame
	await get_tree().create_timer(1.0, false).timeout
	var t := create_tween().set_trans(Tween.TRANS_SINE)
	t.tween_method(_pleoape_la, 1.0, 0.55, 0.9)
	t.tween_method(_pleoape_la, 0.55, 0.95, 0.4)
	t.tween_interval(0.5)
	t.tween_method(_pleoape_la, 0.95, 0.0, 1.2)
	t.parallel().tween_property(self, "_cap_poza", Vector2(1.32, 0.0), 1.2)
	await t.finished
	await get_tree().create_timer(0.8, false).timeout
	Sunet.reda_la(sunet_patura, to_global(loc_intins), Sunet.VOLUM_EFECTE, 0.05, 0.8)
	var tween := _tween()
	tween.tween_property(jucator, "global_position", to_global(loc_sezut), 1.2)
	tween.tween_property(jucator, "rotation:y", jucator.rotation.y + angle_difference(jucator.rotation.y, _unghi_spre(Vector3(0, 0, 1))), 1.2)
	tween.tween_property(cap, "position:y", ochi_sezut, 1.2)
	tween.tween_property(self, "_cap_poza", Vector2(-0.2, 0.0), 1.2)
	await tween.finished
	Sunet.reda_la(sunet_scartait, to_global(loc_sezut), Sunet.VOLUM_EFECTE, 0.05, 1.1)
	if not replici.is_empty():
		await get_tree().create_timer(0.6, false).timeout
		Dialog.spune(replici)
		if Dialog.activ:
			await Dialog.terminat
		await get_tree().create_timer(0.3, false).timeout
	tween = _tween()
	tween.tween_property(jucator, "global_position", to_global(loc_langa), 0.9)
	tween.tween_property(cap, "position:y", inaltime_ochi, 0.9)
	tween.tween_property(self, "_cap_poza", Vector2.ZERO, 0.9)
	await tween.finished
	_strat.queue_free()
	_pleoape.clear()
	jucator.seteaza_purtat(false)
	Stare.meniu_deschis = false
	Stare.marcheaza(marcaj, valoare)
	_in_curs = false


func _tween() -> Tween:
	return create_tween().set_parallel().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


## Unghiul (rotation.y) cu care jucătorul privește în direcția `directie`, dată în spațiul patului.
func _unghi_spre(directie: Vector3) -> float:
	var d := global_basis * directie
	return atan2(-d.x, -d.z)


## Două pleoape negre, sus și jos, pe stratul 19 (sub Tranzitie, peste HUD și dialog).
func _fa_pleoape(inchise: float) -> void:
	_strat = CanvasLayer.new()
	_strat.layer = 19
	add_child(_strat)
	for i in 2:
		var p := ColorRect.new()
		p.color = Color.BLACK
		p.mouse_filter = Control.MOUSE_FILTER_IGNORE
		p.anchor_left = 0.0
		p.anchor_right = 1.0
		_strat.add_child(p)
		_pleoape.append(p)
	_pleoape_la(inchise)


## 0 = ochii deschiși, 1 = închiși. Pleoapa de sus coboară mai mult decât urcă cea de jos.
func _pleoape_la(cat: float) -> void:
	if _pleoape.size() < 2:
		return
	_pleoape[0].anchor_top = 0.0
	_pleoape[0].anchor_bottom = 0.56 * cat
	_pleoape[1].anchor_top = 1.0 - 0.44 * cat
	_pleoape[1].anchor_bottom = 1.0
	for p in _pleoape:
		p.offset_top = 0.0
		p.offset_bottom = 0.0


func _de_continuat() -> void:
	var strat := CanvasLayer.new()
	strat.layer = 19
	add_child(strat)
	var negru := ColorRect.new()
	negru.color = Color.BLACK
	negru.set_anchors_preset(Control.PRESET_FULL_RECT)
	strat.add_child(negru)
	var text := Label.new()
	text.text = "To be continued..."
	text.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	text.add_theme_font_size_override("font_size", 16)
	text.add_theme_color_override("font_color", Color("a18463"))
	text.modulate.a = 0.0
	strat.add_child(text)
	var tween := create_tween()
	tween.tween_property(text, "modulate:a", 1.0, 1.2)
	tween.tween_interval(3.0)
	tween.tween_property(text, "modulate:a", 0.0, 1.0)
	await tween.finished
	Tranzitie.mergi_la("res://scenes/meniu_principal.tscn")
