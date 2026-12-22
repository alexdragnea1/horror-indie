class_name Tigari
extends RefCounted
## Pachetul de țigări din magazinul satului (casiera_magazin.gd, owner 17.11): $10, 20 de folosiri. Fiecare click cu
## țigara în mână (o aprinzi, apoi tragi din ea, ObiectInMana „fumat”) e o folosire; după a 20-a pachetul dispare din
## inventar. Câte ai folosit stă în marcajul `MARCAJ` (deci intră în salvare), iar numele din inventar arată câte au
## rămas: „Cigarettes (17)”. Berea (`ID_BERE`, $3) se bea o dată și dispare.

const ID := "tigari"
const ID_BERE := "bere"
const NUME_BERE := "Beer"
const MARCAJ := "tigari_folosite"
const FOLOSIRI := 20


static func ramase() -> int:
	return FOLOSIRI - int(Stare.valoare_marcaj(MARCAJ, 0)) if Stare.are_obiect(ID) else 0


static func nume(ramase_: int) -> String:
	return "Cigarettes (%d)" % ramase_


## Un pachet nou (cumpărat): 20 de folosiri.
static func pachet_nou() -> bool:
	Stare.marcheaza(MARCAJ, 0)
	return Stare.adauga_obiect(ID, nume(FOLOSIRI))


## O folosire. Întoarce true dacă a fost ultima (pachetul a dispărut din inventar).
static func foloseste() -> bool:
	var folosite := int(Stare.valoare_marcaj(MARCAJ, 0)) + 1
	Stare.marcaje[MARCAJ] = folosite
	if folosite >= FOLOSIRI:
		Stare.scoate_obiect(ID)
		return true
	Stare.obiecte[ID] = nume(FOLOSIRI - folosite)
	Stare.schimbat.emit()
	return false


## Ai luat înapoi un pachet (de pe jos, de pe raft): câte au rămas scrie în numele lui, deci două pachete începute nu se
## încurcă între ele (marcajul e al celui din inventar).
static func citeste_numele(id: String, nume_: String) -> void:
	if id == ID and "(" in nume_:
		Stare.marcaje[MARCAJ] = clampi(FOLOSIRI - int(nume_.get_slice("(", 1)), 0, FOLOSIRI - 1)


# ---------------------------------------------------------------- boost-ul de la fumat (owner 18.11)
## Când tragi dintr-o țigară, un minut mergi și fugi cu 10% mai repede (jucator.gd). Nu se adună: fiecare fum doar
## repornește minutul de la capăt. Ține și când schimbi scena (e static), dar nu intră în salvare.
const BONUS_VITEZA := 1.1
const DURATA_BONUS_MS := 60000
static var _bonus_pana_la := -1


static func porneste_bonus() -> void:
	_bonus_pana_la = Time.get_ticks_msec() + DURATA_BONUS_MS


static func opreste_bonus() -> void:
	_bonus_pana_la = -1


static func bonus_viteza() -> float:
	return BONUS_VITEZA if _bonus_pana_la >= 0 and Time.get_ticks_msec() < _bonus_pana_la else 1.0
