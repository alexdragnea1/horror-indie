class_name LexyMasa
extends Interactabil
## Lexy la masa din bucătărie, după scena de pe canapea (`marcaj_canapea`), cât mănâncă pizza. Nodul stă pe scaunul
## ei (ScaunLexy) și are forma ei (o capsulă): pe el apeși E și în el intră gloanțele.
## La E apar butoanele (fără replică înainte):
##   - `optiune_jaf` („Rob her at gun point”), doar dacă ai pistolul la tine (în inventar) și n-ai jefuit-o deja:
##     scoți pistolul, ea ridică mâinile cu felia în mână (tremură), `replici_jaf`, apoi scoate din buzunarul
##     hanoracului o bancnotă de 5 dolari și ți-o întinde; o iei („$5” în inventar), ea lasă mâinile jos, pune felia
##     în cutie și nu mai mănâncă, doar se uită la tine (`marcaj_jaf`);
##   - `optiune_plecare` („Leave Lexy's House”): `replici_plecare`, sau `replici_plecare_dupa_jaf` după jaf.
## O poți împușca (owner 22.11): imediat după cearta pentru televizorul spart (și cât merge spre masă), altfel doar după
## jaf, după ce i-ai zis că pleci (`marcaj_a_zis_ca_pleaca`) sau, în ziua în oraș, după împrumut: cade de pe scaun ca un ragdoll (`marcaj_moarta`), iar apoi o iei în inventar cu E
## („Lexy”, `ID_CADAVRU`, `marcaj_luata`). O poți arunca peste gardul cimitirului (gard_cimitir.gd).
## Replicile sunt ale owner-ului: nu le corecta.

const ID_BANI := "bani_5"
const NUME_BANI := "$5"
## La împrumut (ziua în oraș) îți dă 20 de dolari, nu 5.
const ID_BANI_IMPRUMUT := "bani_20"
const NUME_BANI_IMPRUMUT := "$20"
const ID_CADAVRU := "cadavru_lexy"
const NUME_CADAVRU := "Lexy"

@export var lexy: Lexy
@export var marcaj_canapea := "a_fumat_cu_lexy"
@export var marcaj_jaf := "a_jefuit_lexy"
@export var marcaj_moarta := "lexy_moarta"
## Pus de canapea_lexy.gd când i-ai spart televizorul înainte de fumat: la masă ai doar `optiune_jaf` (fără plecare;
## autobuzul vine oricum), deci fără pistol nu mai ai ce vorbi cu ea.
@export var marcaj_suparata := "lexy_suparata_tv"
@export var marcaj_luata := "lexy_luata"
## Pus când alegi `optiune_plecare`: de acum o poți împușca.
@export var marcaj_a_zis_ca_pleaca := "i_a_zis_lexy_ca_pleaca"
## `SosireAutobuzAcasa`: după jaf autobuzul vine imediat (fără `intarziere`).
@export var sosire_acasa: Node
@export var optiune_jaf := "Rob her at gun point"
@export var optiune_plecare := "Leave Lexy's House"
@export var indiciu_cadavru := "[E] Pick up Lexy"
## Unde stai cât o jefuiești (față de nod, la podea): în diagonală, în fața ei, unde lampa de deasupra mesei
## nu-ți acoperă fața ei.
@export var loc_jaf := Vector3(1.55, 0.0, 0.9)
## Cât de tare o împinge glonțul (N·s).
@export var forta_glont := 140.0
## După „Leave Lexy's House” sau după ce o împuști: în 6 s vine autobuzul spre casă
## (nodul `AutobuzAcasa`) și primești `sarcina_plecare`.
@export var marcaj_plecare := "gata_la_lexy"
@export var sarcina_plecare := "Take the bus home."
@export var sunet_cadere: AudioStream = preload("res://sunete/corp_cazut.ogg")
@export var sunet_luat: AudioStream = preload("res://sunete/corp_luat.ogg")
@export var sunet_bancnota: AudioStream = preload("res://sunete/bancnota.ogg")
## Muzica din casă (muzica_loc.gd): se oprește când alegi jaful.
@export var muzica: Node

@export_group("Replici")
@export_multiline var replici_jaf_inceput: PackedStringArray = ["You: Put your hands up bitch!"]
@export_multiline var replici_jaf: PackedStringArray = ["Lexy: What the fuck are you doing??", "You: Give me your money.",
	"Lexy: Are you seriously robbing me?", "You: Shut the fuck up and give me your money!"]
@export_multiline var replici_plecare: PackedStringArray = ["You: Imma head out..", "Lexy: Aight bitch, be careful out there."]
@export_multiline var replici_plecare_dupa_jaf: PackedStringArray = ["You: Imma head out..",
	"Lexy: Don't come here again you piece of shit.."]

@export_group("Ziua în oraș")
## Ziua de după atac (`marcaj_zi_oras`): dacă n-ai jefuit-o, E pornește direct împrumutul (`replici_imprumut`, apoi îți
## întinde o bancnotă de 20 de dolari și o iei, apoi `replici_dupa_bani`); `marcaj_imprumut` după. Ziua asta „Leave Lexy's
## House” nu mai cheamă autobuzul: pleci de la orarul din stație.
@export var marcaj_zi_oras := "ziua_orasului"
@export var marcaj_imprumut := "a_imprumutat_de_la_lexy"
@export var sarcina_dupa_imprumut := "Go to the casino."
@export_multiline var replici_imprumut: PackedStringArray = ["You: Hey bitch can you lend me some money?",
	"Lexy: What for?", "You: My mother lost the rent money and I need it ASAP.",
	"You: I promise I will give it back, you know me..", "Lexy: Ok bitch..Here's some money."]
@export_multiline var replici_dupa_bani: PackedStringArray = ["You: This is only 20 dollars bitch..",
	"Lexy: All I had.", "You: Kill yourself."]

var _in_curs := false
var _cadavru: Ragdoll
var _jucator: CharacterBody3D
var _cap: Node3D
var _camera: Camera3D
## Sfera de pe capul ei (CapTinta): capsula de pe scaun nu-l prinde când se apleacă peste masă.
var _forma_cap: CapTinta

@onready var _forma: CollisionShape3D = $Forma


func _ready() -> void:
	indiciu = "[E] Talk to Lexy"
	_forma_cap = CapTinta.adauga(self, lexy.find_child("Cap", true, false))
	_seteaza_forma()
	Stare.schimbat.connect(_seteaza_forma)
	await get_tree().process_frame
	_jucator = get_tree().get_first_node_in_group("jucator") as CharacterBody3D
	if _jucator:
		_cap = _jucator.get_node("Cap")
		_camera = _cap.get_node("Camera3D")
	# canapea_lexy.gd o pune pe scaun la primul cadru; abia apoi o lăsăm moartă / speriată
	await get_tree().process_frame
	# salvări de dinainte ca autobuzul să vină la împușcare
	if Stare.e_marcat(marcaj_moarta):
		pleaca(marcaj_plecare, sarcina_plecare)
	if Stare.e_marcat(marcaj_luata):
		lexy.hide()
		lexy.mort = true
		lexy.set_process(false)
	elif Stare.e_marcat(marcaj_moarta):
		_moare(Vector3.ZERO, 0.0)
	elif Stare.e_marcat(marcaj_jaf):
		_speriata()


## Capsula e acolo doar cât Lexy stă (sau ar trebui să stea) pe scaun, vie.
func _seteaza_forma() -> void:
	var la_masa := Stare.e_marcat(marcaj_canapea) and not Stare.e_marcat(marcaj_moarta)
	_forma.set_deferred("disabled", not la_masa)
	if _forma_cap:
		_forma_cap.set_deferred("disabled", not la_masa)


func poate_fi_folosit() -> bool:
	return not _in_curs and not lexy.mort and Stare.e_marcat(marcaj_canapea) and _sta_pe_scaun() \
		and (not _doar_jaf() or _poate_jefui())


## În ziua în oraș, după împrumut, n-are ce să-i mai iei („All I had.”).
func _poate_jefui() -> bool:
	return Stare.are_obiect(Pistol.ID) and not Stare.e_marcat(marcaj_jaf) and not Stare.e_marcat(marcaj_imprumut)


## I-ai spart televizorul: nu te mai lasă decât să o jefuiești (în ziua în oraș merge ca de obicei).
func _doar_jaf() -> bool:
	return Stare.e_marcat(marcaj_suparata) and not Stare.e_marcat(marcaj_zi_oras)


func _sta_pe_scaun() -> bool:
	var d := lexy.global_position - global_position
	return Vector2(d.x, d.z).length() < 0.3 and lexy.sezut > 0.95


func interactioneaza() -> void:
	if not poate_fi_folosit():
		return
	var zi_oras := Stare.e_marcat(marcaj_zi_oras)
	if zi_oras and not Stare.e_marcat(marcaj_jaf) and not Stare.e_marcat(marcaj_imprumut):
		# bancnota trebuie să încapă în inventar (altfel nici nu începe conversația, ca la Helga)
		if Stare.obiecte.size() >= Stare.LOCURI_INVENTAR and not Stare.are_obiect(Bani.ID):
			Stare.adauga_obiect(ID_BANI_IMPRUMUT, NUME_BANI_IMPRUMUT)
			return
		_in_curs = true
		folosit.emit()
		await _imprumuta()
		_in_curs = false
		return
	_in_curs = true
	folosit.emit()
	var optiuni: PackedStringArray = []
	var poate_jefui := _poate_jefui()
	if poate_jefui:
		optiuni.append(optiune_jaf)
	if not _doar_jaf():
		optiuni.append(optiune_plecare)
	var ales := await Dialog.intreaba("", optiuni)
	if poate_jefui and ales == 0 and Stare.obiecte.size() >= Stare.LOCURI_INVENTAR and not Stare.are_obiect(Bani.ID):
		# bancnota n-ar avea unde să intre: doar scrie „Inventory full” (ca la împrumut)
		Stare.adauga_obiect(ID_BANI, NUME_BANI)
	elif poate_jefui and ales == 0:
		await _jefuieste()
	else:
		await _spune(replici_plecare_dupa_jaf if Stare.e_marcat(marcaj_jaf) else replici_plecare)
		Stare.marcheaza(marcaj_a_zis_ca_pleaca)
		if not zi_oras:
			pleaca(marcaj_plecare, sarcina_plecare)
	_in_curs = false


func _spune(replici: PackedStringArray) -> void:
	if replici.is_empty():
		return
	Dialog.spune(replici)
	if Dialog.activ:
		await Dialog.terminat


# ---------------------------------------------------------------- jaful

func _jefuieste() -> void:
	# muzica din casă se oprește brusc: de aici e serios
	if muzica:
		muzica.opreste(0.3)
	var c := Cutscena.porneste(self)
	_jucator.seteaza_purtat(true)
	# scoți pistolul și o ții la țintă (rămâne la vedere cât ține scena); faci un pas în fața ei
	Stare.tine_in_mana(Pistol.ID)
	Pistol.in_scena = true
	lexy.privire = _cap
	var loc := to_global(loc_jaf)
	loc.y = _jucator.global_position.y
	var pas := _tween()
	pas.tween_property(_jucator, "global_position", loc, 0.7)
	c.priveste(_la_ea(), 0.7)
	await pas.finished
	await c.priveste(_la_ea(), 0.2)
	# se sperie la jumătatea replicii și ridică mâinile
	Dialog.spune(replici_jaf_inceput)
	await get_tree().create_timer(0.45, false).timeout
	lexy.maini_sus()
	if Dialog.activ:
		await Dialog.terminat
	await _spune(replici_jaf)
	# scoate bancnota din buzunar și ți-o întinde (te uiți la mâna ei)
	var predare := _predare()
	c.priveste(lexy.global_position + Vector3.UP * 0.75, 0.8)
	var bancnota := await lexy.scoate_bancnota(predare)
	await c.priveste(predare + Vector3.UP * 0.05, 0.35)
	await get_tree().create_timer(0.3, false).timeout
	lexy.du_mana("S", lexy.global_position + Vector3.UP * 0.35 + (predare - lexy.global_position) * 0.3, 0.6)
	await _ia_bancnota(bancnota)
	Stare.marcheaza(marcaj_jaf)
	# lasă mâinile jos, încet, și pune felia înapoi în cutie; de acum doar se uită la tine
	await c.priveste(_la_ea(), 0.5)
	await lexy.maini_jos(1.3)
	lexy.frica = 0.6
	lexy.lasa_felia()
	Pistol.in_scena = false
	_jucator.seteaza_purtat(false)
	await c.opreste()
	# după jaf vine autobuzul imediat (owner 22.11)
	if not Stare.e_marcat(marcaj_zi_oras):
		if sosire_acasa:
			sosire_acasa.intarziere = 0.0
		pleaca(marcaj_plecare, sarcina_plecare)


## Iei bancnota din mâna ei: ți-o aduci în fața ochilor, te uiți la ea, o bagi în buzunar (intră în cash: 5 dolari la
## jaf, 20 la împrumut).
func _ia_bancnota(bancnota: Node3D, id := ID_BANI, nume := NUME_BANI) -> void:
	bancnota.reparent(_camera, true)
	# lipită de cameră n-o prinde nicio lumină: un pic de luciu, ca să se vadă desenul
	for m in bancnota.find_children("*", "MeshInstance3D", true, false):
		(m as MeshInstance3D).set_instance_shader_parameter("stralucire", 0.45)
	Sunet.reda(sunet_bancnota, Sunet.VOLUM_EFECTE - 2.0, 0.05)
	var t := _tween()
	t.tween_property(bancnota, "position", Vector3(-0.03, -0.06, -0.3), 0.55)
	t.tween_property(bancnota, "basis", Basis(Vector3.RIGHT, PI / 2.0 - 0.25) * Basis(Vector3.UP, 0.05), 0.55)
	await t.finished
	await get_tree().create_timer(0.7, false).timeout
	t = _tween()
	t.tween_property(bancnota, "position", Vector3(-0.2, -0.45, -0.18), 0.4)
	t.tween_property(bancnota, "basis", Basis(Vector3.RIGHT, 0.4) * Basis(Vector3.FORWARD, 0.6), 0.4)
	await t.finished
	bancnota.queue_free()
	Stare.adauga_obiect(id, nume)


# ---------------------------------------------------------------- împrumutul (ziua în oraș)

## Ziua de după atac: îi ceri bani. Se oprește din mâncat, te ascultă, scoate bancnota din buzunar și ți-o dă.
func _imprumuta() -> void:
	var c := Cutscena.porneste(self)
	_jucator.seteaza_purtat(true)
	lexy.mananca = false
	lexy.privire = _cap
	await c.priveste(lexy.global_position + Vector3.UP * 0.75, 0.6)
	await _spune(replici_imprumut)
	var predare := _predare()
	c.priveste(lexy.global_position + Vector3.UP * 0.6, 0.8)
	var bancnota := await lexy.scoate_bancnota(predare)
	await c.priveste(predare + Vector3.UP * 0.05, 0.35)
	await get_tree().create_timer(0.3, false).timeout
	lexy.lasa_mana("S", 0.8)
	await _ia_bancnota(bancnota, ID_BANI_IMPRUMUT, NUME_BANI_IMPRUMUT)
	Stare.marcheaza(marcaj_imprumut)
	await c.priveste(lexy.global_position + Vector3.UP * 0.75, 0.5)
	await _spune(replici_dupa_bani)
	# se apucă iar de pizza (dacă mai are felia în mână)
	if is_instance_valid(lexy.felie):
		lexy.mananca = true
	_jucator.seteaza_purtat(false)
	await c.opreste()
	if sarcina_dupa_imprumut != "":
		Stare.seteaza_sarcina(sarcina_dupa_imprumut)


## Unde te uiți la ea: între față și mâinile ridicate.
func _la_ea() -> Vector3:
	return lexy.global_position + Vector3.UP * 0.85


## Unde îți întinde bancnota: între voi, la înălțimea pieptului tău, mai aproape de tine.
func _predare() -> Vector3:
	var de_la := lexy.global_position + Vector3.UP * 0.55
	var la := _camera.global_position + Vector3.DOWN * 0.35
	return de_la.lerp(la, 0.55)


## După jaf (și la Continue): nu mai mănâncă, stă cu ochii pe tine.
func _speriata() -> void:
	lexy.frica = 0.6
	lexy.mananca = false
	lexy.privire = _cap


func _tween() -> Tween:
	return create_tween().set_parallel().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


# ---------------------------------------------------------------- moartea

## O lovește un glonț (orice armă). Vezi `_poate_muri`.
func impuscat(directie: Vector3, _punct := Vector3.ZERO) -> void:
	if not lexy.mort and _poate_muri() and (_sta_pe_scaun() or _cearta_tv()):
		_moare(directie, forta_glont)
		pleaca(marcaj_plecare, sarcina_plecare)


## Owner 22.11: cu televizorul spart, imediat după ceartă; altfel după jaf, după ce i-ai zis că pleci, sau după
## împrumut (ziua în oraș).
func _poate_muri() -> bool:
	return _cearta_tv() or Stare.e_marcat(marcaj_jaf) or Stare.e_marcat(marcaj_imprumut) \
		or Stare.e_marcat(marcaj_a_zis_ca_pleaca)


## Ați avut cearta pentru televizor (ziua întâi): o poți împușca și cât merge spre masă.
func _cearta_tv() -> bool:
	return Stare.e_marcat(marcaj_suparata) and not Stare.e_marcat(marcaj_zi_oras)


## Capsula o urmează cât nu stă pe scaun (merge spre masă după ceartă), ca gloanțele să o prindă și din mers.
func _physics_process(_delta: float) -> void:
	if lexy.mort or _forma.disabled:
		return
	if _sta_pe_scaun():
		_forma.position = Vector3(0.0, 0.65, 0.0)
	else:
		_forma.global_position = lexy.global_position + Vector3.UP * 0.8


## Cade de pe scaun ca un ragdoll, iar după ce se oprește o poți lua cu E. Ca Personaj.omoara.
func _moare(directie: Vector3, forta: float) -> void:
	Stare.marcheaza(marcaj_moarta)
	var spate := -lexy.global_basis.z  # modelul privește spre +Z (spre masă)
	var orizontal := Vector3(directie.x, 0.0, directie.z).normalized()
	var impuls := (spate * 0.6 + orizontal * 0.4 + Vector3.UP * 0.15).normalized() * forta
	_cadavru = lexy.omoara(impuls)
	if forta > 0.0:
		await get_tree().create_timer(0.45, false).timeout
		if is_instance_valid(_cadavru):
			Sunet.reda_la(sunet_cadere, _cadavru.centru(), Sunet.VOLUM_EFECTE, 0.05)
	var asteptat := 0.0
	while is_instance_valid(_cadavru) and asteptat < 3.0 and not (asteptat > 0.6 and _cadavru.s_a_oprit()):
		await get_tree().create_timer(0.2, false).timeout
		asteptat += 0.2
	if is_instance_valid(_cadavru):
		_cadavru.pune_ridicare(ID_CADAVRU, NUME_CADAVRU, indiciu_cadavru).folosit.connect(_luata)


func _luata() -> void:
	Stare.marcheaza(marcaj_luata)
	Sunet.reda(sunet_luat, Sunet.VOLUM_EFECTE, 0.05)
	_cadavru.queue_free()
	lexy.hide()


## Gata la Lexy: autobuzul spre casă vine în stație (o singură dată primești sarcina).
static func pleaca(marcaj: String, sarcina: String) -> void:
	if Stare.e_marcat(marcaj):
		return
	Stare.marcheaza(marcaj)
	if sarcina != "":
		Stare.seteaza_sarcina(sarcina)
