class_name OrarAutobuz
extends Interactabil
## Orarul din stație (rama de pe stâlpul din dreapta, vezi `statie()` din autobuz.py), în ziua în care mergi prin oraș
## (după `marcaj_necesar`). E → butoanele cu locurile (`optiuni`) + `optiune_anulare`. Alegi un loc → în `intarziere` s
## vine autobuzul (`sosire`, un SosireAutobuz cu `marcaj` gol, chemat cu `cheama`), urci și te duce în `scene[i]`, cu
## `titluri[i]` jos în stânga. Un loc cu scena goală (încă nefăcut) spune doar `replici_indisponibil`.
## În scena în care cobori, `plecare_autobuz.gd` cu `doar_din_orar` te pune în stație și autobuzul pleacă.

## Adevărat de la urcarea într-un autobuz chemat de aici până te lasă scena următoare în stație.
static var cu_autobuzul := false

@export var marcaj_necesar := "vrea_in_oras"
## Nodul SosireAutobuz din scenă (cu `marcaj` gol: vine doar când îl chemi de aici).
@export var sosire: Node
@export var optiuni: PackedStringArray = []
## Scena fiecărui loc, în aceeași ordine (gol = încă nu se poate merge acolo).
@export var scene: PackedStringArray = []
## Ce scrie jos în stânga după drum (Enter = rând nou).
@export var titluri: PackedStringArray = []
## Marcajul după care locul dispare din orar, în aceeași ordine (gol = rămâne mereu; ex. Lexy's Place după
## `lexy_moarta`).
@export var ascunse_dupa: PackedStringArray = []
## Marcajul fără de care locul nu apare încă în orar, în aceeași ordine (gol = apare de la început; ex. Home abia
## după mesajul lui Head Witch, `a_primit_mesajul_sefei`).
@export var vizibile_dupa: PackedStringArray = []
## Marcajul până la care locul, cât timp se vede în orar, e singurul (în afară de `optiune_anulare`), în aceeași
## ordine (gol = nu). Ex. Town Hall: de când citești știrile (`a_citit_stirile`) până iei banii de la primar
## (`a_luat_banii_de_la_primar`).
@export var singur_pana_la: PackedStringArray = []
## Marcajul de la care locul, cât timp se vede în orar, e singurul (în afară de `optiune_anulare`), în aceeași ordine
## (gol = nu), până la `singur_dupa_pana_la`. Ex. Town Center după ce barmanul îți spune că vrăjitoarea e acolo
## (`barmanul_a_zis_de_centru`, owner 10.10: „după bar să poți merge doar la Town Center”), până o omori.
@export var singur_dupa: PackedStringArray = []
@export var singur_dupa_pana_la := "head_witch_moarta"
## Marcajul fără de care locul, deși se vede în orar, nu e încă gata de mers acolo, în aceeași ordine (gol = gata):
## alegându-l spui doar `replici_indisponibil`. (Town Center nu-l mai folosește: owner 10.10, mergi direct, și fără bar.)
@export var disponibile_dupa: PackedStringArray = []
@export var optiune_anulare := "Not now"
## Locurile fără scenă (scrise de Claude, owner-ul le poate schimba).
@export_multiline var replici_indisponibil: PackedStringArray = ["You: Nah, not today."]
## Sarcina după ce ai chemat autobuzul (gol = niciuna).
@export var sarcina_chemat := ""
## Sarcina care dispare când chemi autobuzul (dacă e cea curentă).
@export var sarcina_de_sters := "Check the bus schedule."
## Între `blocat_de_la` (pus) și `blocat_pana_la` (încă nepus) nu mai vine niciun autobuz: spui doar `replici_blocat`.
## Ex. la bloc, noaptea după Warlock (`warlock_absorbit`), până dormi (`ziua_primariei`).
@export var blocat_de_la := ""
@export var blocat_pana_la := ""
## Scrisă de Claude; owner-ul o poate schimba.
@export_multiline var replici_blocat: PackedStringArray = ["You: No more buses tonight. I need some sleep."]
@export_group("Alte titluri")
## Între `titluri_noi_de_la` (pus) și `titluri_noi_pana_la` (încă nepus), titlul locului `i` e `titluri_noi[i]` (gol =
## cel obișnuit). Ex.: după mesajul lui Head Witch, „Home” = „Block M7, Entrance B / 7:24 PM”, până înveți scutul.
@export var titluri_noi_de_la := ""
@export var titluri_noi_pana_la := ""
@export var titluri_noi: PackedStringArray = []
@export_group("După final")
## După `marcaj_liber` (jocul terminat; owner 17.10: free roam) orarul e același peste tot: doar `LIBER`, fără locul
## în care ești, și nimic nu mai e blocat.
@export var marcaj_liber := "jocul_terminat"
## Seara de după Head Witch (owner 24.11): până dormi prima dată după final (`marcaj_somn_final`) orarul are doar Home
## (`titlu_acasa_final`, noaptea); din stația de la bloc nu mai pleci nicăieri (`replici_acasa_final`, de la Claude).
@export var marcaj_somn_final := "nopti_dupa_final"
@export_multiline var titlu_acasa_final := "Block M7, Entrance B\n9:24 PM"
@export_multiline var replici_acasa_final: PackedStringArray = ["You: I'm already home. I need some fucking rest."]

## Locurile din free roam: [buton, scenă, titlu]. Sala („Salsafit Gym”, sala.tscn) nu e în orar: din 07.12 stă lângă Gun Store
## (instanțiată în magazin_arme.tscn), owner 06.12 / 07.12.
const LIBER := [
	["Home", "res://scenes/afara_bloc.tscn", "Block M7, Entrance B"],
	["Sketchy Laundromat", "res://scenes/casino.tscn", "Sketchy Laundromat"],
	["Gun Store", "res://scenes/magazin_arme.tscn", "Freedom Gun Store"],
	["Bar", "res://scenes/bar.tscn", "Urban Bar"],
]
## După mesajul lui Mom de după vrăjitor („Take a break.”, `marcaj_pauza`, owner 06.12) orarul e acesta, cu Run Away
## primul și evidențiat: urci în autobuz → negru → meniul principal.
@export var marcaj_pauza := "vrea_la_sala"
const RUN_AWAY := "Run Away"
const SCENA_MENIU := "res://scenes/meniu_principal.tscn"
const LIBER_PAUZA := [
	[RUN_AWAY, SCENA_MENIU, ""],
	["Home", "res://scenes/afara_bloc.tscn", "Block M7, Entrance B"],
	["Bar", "res://scenes/bar.tscn", "Urban Bar"],
	["Town Hall", "res://scenes/primarie.tscn", "Town Hall"],
	["Lexy's Place", "res://scenes/casa_lexy.tscn", "Lexy's place"],
	["Sketchy Laundromat", "res://scenes/casino.tscn", "Sketchy Laundromat"],
	["Gun Store", "res://scenes/magazin_arme.tscn", "Freedom Gun Store"],
]

var _in_curs := false


func _ready() -> void:
	indiciu = "[E] Check the bus schedule"


func poate_fi_folosit() -> bool:
	return activ and not _in_curs and Stare.e_marcat(marcaj_necesar) and sosire != null and sosire.poate_fi_chemat()


func interactioneaza() -> void:
	if not poate_fi_folosit():
		return
	_in_curs = true
	folosit.emit()
	if Stare.e_marcat(marcaj_liber):
		await _orar_liber()
		_in_curs = false
		return
	if blocat_de_la != "" and Stare.e_marcat(blocat_de_la) and (blocat_pana_la == "" or not Stare.e_marcat(blocat_pana_la)):
		Dialog.spune(replici_blocat)
		if Dialog.activ:
			await Dialog.terminat
		_in_curs = false
		return
	# doar locurile care se mai văd: `locuri[k]` = indexul din `optiuni` al butonului k
	var locuri: Array[int] = []
	var butoane := PackedStringArray()
	for i in optiuni.size():
		if i < ascunse_dupa.size() and ascunse_dupa[i] != "" and Stare.e_marcat(ascunse_dupa[i]):
			continue
		if i < vizibile_dupa.size() and vizibile_dupa[i] != "" and not Stare.e_marcat(vizibile_dupa[i]):
			continue
		if i < singur_pana_la.size() and singur_pana_la[i] != "" and not Stare.e_marcat(singur_pana_la[i]):
			# doar el (ex. Town Hall în ziua primăriei)
			locuri = [i]
			butoane = PackedStringArray([optiuni[i]])
			break
		if i < singur_dupa.size() and singur_dupa[i] != "" and Stare.e_marcat(singur_dupa[i]) \
				and (singur_dupa_pana_la == "" or not Stare.e_marcat(singur_dupa_pana_la)):
			# doar el (ex. Town Center după bar)
			locuri = [i]
			butoane = PackedStringArray([optiuni[i]])
			break
		locuri.append(i)
		butoane.append(optiuni[i])
	butoane.append(optiune_anulare)
	var buton := await Dialog.intreaba("", butoane)
	var ales := locuri[buton] if buton >= 0 and buton < locuri.size() else -1
	if ales >= 0:
		var scena := scene[ales] if ales < scene.size() else ""
		if ales < disponibile_dupa.size() and disponibile_dupa[ales] != "" and not Stare.e_marcat(disponibile_dupa[ales]):
			scena = ""
		if scena == "":
			Dialog.spune(replici_indisponibil)
			if Dialog.activ:
				await Dialog.terminat
		else:
			var titlu := titluri[ales] if ales < titluri.size() else optiuni[ales]
			if titluri_noi_de_la != "" and Stare.e_marcat(titluri_noi_de_la) \
					and (titluri_noi_pana_la == "" or not Stare.e_marcat(titluri_noi_pana_la)) \
					and ales < titluri_noi.size() and titluri_noi[ales] != "":
				titlu = titluri_noi[ales]
			sosire.cheama(scena, titlu)
			if sarcina_chemat != "":
				Stare.seteaza_sarcina(sarcina_chemat)
			elif Stare.sarcina == sarcina_de_sters:
				# ai făcut ce zicea („Check the bus schedule.”): dispare, fără mesaj nou
				Stare.sarcina = ""
				Stare.schimbat.emit()
	_in_curs = false


## Free roam: butoanele din `LIBER` (fără scena în care ești) + `optiune_anulare`.
func _orar_liber() -> void:
	var aici := get_tree().current_scene.scene_file_path
	var locuri := []
	var butoane := PackedStringArray()
	var doar_acasa := not Stare.e_marcat(marcaj_somn_final)
	if doar_acasa and aici == LIBER[0][1]:
		Dialog.spune(replici_acasa_final)
		if Dialog.activ:
			await Dialog.terminat
		return
	var lista: Array = LIBER_PAUZA if Stare.e_marcat(marcaj_pauza) else LIBER
	for loc in lista:
		if loc[1] == aici:
			continue
		if doar_acasa:
			if loc[0] != "Home":
				continue
			loc = [loc[0], loc[1], titlu_acasa_final]
		locuri.append(loc)
		butoane.append(loc[0])
	butoane.append(optiune_anulare)
	var evidentiate := [0] if not locuri.is_empty() and locuri[0][0] == RUN_AWAY else []
	var buton := await Dialog.intreaba("", butoane, [], evidentiate)
	if buton < 0 or buton >= locuri.size():
		return
	sosire.cheama(locuri[buton][1], locuri[buton][2])
	if Stare.sarcina == sarcina_de_sters:
		Stare.sarcina = ""
		Stare.schimbat.emit()
