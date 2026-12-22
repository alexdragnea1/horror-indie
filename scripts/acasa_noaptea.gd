extends Node
## Casa, după ce te-ai trezit în fața blocului (`marcaj_trezit`, vezi intoarcere_acasa.gd):
##  - Mom nu mai e în bucătărie (`mama` dispare);
##  - ușa de la intrare nu te mai lasă afară (`replici_usa`);
##  - prima dată (fără `marcaj_venit`) intri pe ușa de la intrare (`loc_intrare`) și primești `sarcina_noua`.
##    Patul (pat.gd) face restul: te culci.
## La Continue nu te mai mută la ușă: rămâi unde te-a salvat jocul.
## Dimineața (`marcaj_dimineata`, după somn): ușa de la intrare se deschide abia după ce ai vorbit cu Head Witch în
## bucătărie (`marcaj_iesire_dimineata`; până atunci `replici_usa_dimineata`), iar afară e ziuă (`titlu_afara_dimineata`).

@export var marcaj_trezit := "s_a_trezit_la_bloc"
@export var marcaj_venit := "a_venit_acasa"
@export var sarcina_noua := "Go home and rest."
@export var mama: Node3D
@export var usa_intrare: Usa
## Marcajul care va deschide iar ușa de la intrare (încă nu-l pune nimic).
@export var marcaj_iesire := "poate_iesi_din_casa"
@export_multiline var replici_usa: PackedStringArray = ["You: I'm not going back out there. I need some sleep."]
## Unde stai după ce ai închis ușa în urma ta, și încotro te uiți (radiani; PI = spre bucătărie).
@export var loc_intrare := Vector3(0.0, 0.02, -13.35)
@export var unghi_intrare := PI

const USA_BLOC := preload("res://scripts/usa_bloc.gd")

@export_group("Dimineața")
@export var marcaj_dimineata := "e_dimineata"
@export var marcaj_iesire_dimineata := "a_vorbit_cu_sefa_acasa"
@export_multiline var replici_usa_dimineata: PackedStringArray = ["You: Hold up. Somebody's in the kitchen."]
@export_multiline var titlu_afara_dimineata := "Block M7, Entrance B\n12:41 PM"

@export_group("A doua noapte și ziua în oraș")
## După atacul de la conac (`marcaj_noapte_2`): intri pe ușă (`marcaj_venit_2`, aceeași `sarcina_noua`), casa e goală,
## ușa de la intrare nu te lasă afară până dormi (pat.gd pune `marcaj_zi_oras` dimineața, 9:58 AM).
@export var marcaj_noapte_2 := "a_ajuns_acasa_dupa_atac"
@export var marcaj_venit_2 := "a_venit_acasa_dupa_atac"
@export var marcaj_zi_oras := "ziua_orasului"
## Ce scrie afară prima dată în ziua aia (după `marcaj_oras`, fără oră: ai mai fost afară).
@export_multiline var titlu_afara_zi_oras := "Block M7, Entrance B\n10:04 AM"
@export_multiline var titlu_afara_zi_oras_dupa := "Block M7, Entrance B"
@export var marcaj_oras := "vrea_in_oras"

@export_group("A treia noapte și ziua primăriei")
## După Warlock (`marcaj_noapte_3`; te-ai întors cu autobuzul de la motel, 11:20 PM): intri pe ușă (`marcaj_venit_3`,
## aceeași `sarcina_noua`), ușa nu te lasă afară până dormi; dimineața (`marcaj_zi_3`) ieși oricând.
@export var marcaj_noapte_3 := "warlock_absorbit"
@export var marcaj_venit_3 := "a_venit_acasa_dupa_motel"
@export var marcaj_zi_3 := "ziua_primariei"
@export_multiline var titlu_afara_zi_3 := "Block M7, Entrance B\n10:48 AM"
## După prima ieșire din casă în ziua aia nu mai scrie ora.
@export var marcaj_iesit_zi_3 := "a_iesit_ziua_primariei"

@export_group("Seara de după final")
## După Head Witch (owner 24.11): vii acasă după ce ai vorbit cu Mom de pe bancă; intri pe ușă (`marcaj_venit_final`,
## aceeași `sarcina_noua`), ușa nu te lasă afară până dormi (pat.gd numără nopțile în `marcaj_somn_final`).
@export var marcaj_final := "jocul_terminat"
@export var marcaj_somn_final := "nopti_dupa_final"
@export var marcaj_venit_final := "a_venit_acasa_dupa_final"

@export_group("Dimineața de după final: noul tutore")
## Owner 25.11: după ce dormi prima dată după final (`marcaj_somn_final` ≥ 1), Mom e în bucătărie și nu ieși din casă
## până nu vorbești cu ea (`marcaj_mom_tutore`). Afară te așteaptă vrăjitorul (lupta_vrajitor.gd); după ce a apărut
## (`marcaj_vrajitor`), Mom nu mai e acasă.
@export var marcaj_mom_tutore := "a_vorbit_cu_mom_tutore"
@export var marcaj_vrajitor := "vrajitor_a_aparut"
## Replicile owner-ului (nu le corecta).
@export_multiline var replici_mom_tutore: PackedStringArray = ["Mom: Good news.", "Mom: I've found you a new tutor.",
	"You: Bitch, are you mentally ill?", "You: Do you think I need a tutor?", "Mom: He's already outside, waiting for you.",
	"Mom: Please at least try for only a session."]
## Scrise de Claude; owner-ul le poate schimba.
@export_multiline var replici_mom_tutore_dupa: PackedStringArray = ["Mom: He's waiting outside. Go!"]
@export var sarcina_mom_tutore := "Meet your new tutor outside."
@export_multiline var replici_usa_tutore: PackedStringArray = ["You: Mom's in the kitchen. She'll lose her shit if I leave without talking to her."]
@export_multiline var titlu_afara_tutore := "Block M7, Entrance B\n10:46 AM"


func _ready() -> void:
	# ieși pe ușă (oricând, și prima dată): afară te pune lângă ușa blocului, cu fața spre stradă (vezi zi_bloc.gd)
	if usa_intrare:
		usa_intrare.deschisa.connect(func() -> void:
			ZiBloc.din_casa = true
			# după final: ai ieșit din casă după a câta noapte (pat.gd: abia apoi poți dormi iar; owner 25.11)
			if Stare.e_marcat(marcaj_final):
				Stare.marcheaza("iesit_dupa_noaptea", int(Stare.valoare_marcaj(marcaj_somn_final, 0))))
	if not Stare.e_marcat(marcaj_trezit):
		return
	var tutore := Stare.e_marcat(marcaj_final) and int(Stare.valoare_marcaj(marcaj_somn_final, 0)) >= 1 \
		and not Stare.e_marcat(marcaj_vrajitor)
	if is_instance_valid(mama):
		if tutore:
			# Mom în bucătărie, cu vestea cu tutorele (Personaj: prima dată `replici`, apoi `replici_dupa`)
			mama.set("replici", replici_mom_tutore)
			mama.set("replici_dupa", replici_mom_tutore_dupa)
			mama.set("marcaj_dupa", marcaj_mom_tutore)
			mama.set("sarcina_noua", sarcina_mom_tutore)
			if Stare.e_marcat(marcaj_mom_tutore):
				mama.set("_a_vorbit", true)
		else:
			mama.queue_free()
	var noaptea_3 := Stare.e_marcat(marcaj_noapte_3) and not Stare.e_marcat(marcaj_zi_3)
	var noaptea_2 := Stare.e_marcat(marcaj_noapte_2) and not Stare.e_marcat(marcaj_zi_oras)
	var noaptea_final := Stare.e_marcat(marcaj_final) and not Stare.e_marcat(marcaj_somn_final)
	if usa_intrare:
		usa_intrare.marcaj_necesar = marcaj_iesire
		usa_intrare.replici_fara_marcaj = replici_usa
		if tutore:
			usa_intrare.marcaj_necesar = marcaj_mom_tutore
			usa_intrare.replici_fara_marcaj = replici_usa_tutore
			usa_intrare.titlu_locatie = titlu_afara_tutore
		elif noaptea_final:
			usa_intrare.marcaj_necesar = marcaj_somn_final
		elif noaptea_3:
			usa_intrare.marcaj_necesar = marcaj_zi_3
		elif Stare.e_marcat(marcaj_zi_3):
			usa_intrare.marcaj_necesar = ""
			if Stare.e_marcat(marcaj_iesit_zi_3):
				usa_intrare.titlu_locatie = titlu_afara_zi_oras_dupa
			else:
				usa_intrare.titlu_locatie = titlu_afara_zi_3
				usa_intrare.deschisa.connect(func() -> void: Stare.marcheaza(marcaj_iesit_zi_3))
		elif Stare.e_marcat(marcaj_zi_oras):
			usa_intrare.marcaj_necesar = ""
			usa_intrare.titlu_locatie = titlu_afara_zi_oras_dupa if Stare.e_marcat(marcaj_oras) else titlu_afara_zi_oras
		elif noaptea_2:
			usa_intrare.marcaj_necesar = marcaj_zi_oras
		elif Stare.e_marcat(marcaj_dimineata):
			usa_intrare.marcaj_necesar = marcaj_iesire_dimineata
			usa_intrare.replici_fara_marcaj = replici_usa_dimineata
			usa_intrare.titlu_locatie = titlu_afara_dimineata
	await get_tree().process_frame
	var jucator := get_tree().get_first_node_in_group("jucator") as Node3D
	var pe_usa: bool = USA_BLOC.intrat_pe_usa
	USA_BLOC.intrat_pe_usa = false
	var venit := marcaj_venit_3 if noaptea_3 else (marcaj_venit_2 if noaptea_2 else marcaj_venit)
	if noaptea_final:
		venit = marcaj_venit_final
	if jucator == null or (Stare.e_marcat(venit) and not pe_usa):
		return
	jucator.global_position = loc_intrare
	jucator.rotation.y = unghi_intrare
	jucator.get_node("Cap").rotation.x = 0.0
	if Stare.e_marcat(venit):
		return
	Stare.marcheaza(venit)
	while Tranzitie.activa:
		await get_tree().process_frame
	await get_tree().create_timer(0.8, false).timeout
	# de obicei o ai deja de afară („Go home and rest.”): atunci nu o mai anunță o dată
	if sarcina_noua != "" and Stare.sarcina != sarcina_noua:
		Stare.seteaza_sarcina(sarcina_noua)
