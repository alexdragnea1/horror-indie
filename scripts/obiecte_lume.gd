class_name ObiecteLume
extends RefCounted
## Obiectele din inventar care pot sta și în lume: aruncate pe jos (click dreapta în inventar, vezi ObiectAruncat) sau
## puse pe raftul din camera ta (RaftDepozit). Pentru fiecare id: modelul, cum stă culcat pe jos (rotație și cât îl
## ridici ca să nu intre în podea) și cum stă în compartimentul raftului. Cadavrele au modelele în Cadavre (se aruncă,
## dar nu se pun pe raft); vrăjile (Fireball) nu se aruncă.
## Ca să adaugi un obiect nou: o intrare în `MODELE` cu id-ul lui din inventar.

const MODELE := {
	"pistol_roz": {
		"scena": "res://models/pistol_roz.glb",
		"material": "res://shaders/material_roz.tres",
		"jos": Vector3(0.0, 0.0, PI / 2.0),  # culcat pe o parte
		"ridicare": 0.025,
		"raft": Vector3(0.0, 0.0, PI / 2.0),
	},
	"pistol_aur": {  # easter egg-ul din spatele conacului (pistol_aur_masa.gd)
		"scena": "res://models/pistol_aur.glb",
		"material": "res://shaders/material_aur.tres",
		"stralucitoare": ["Luciu", "LuciuInchizator"],
		"jos": Vector3(0.0, 0.0, PI / 2.0),
		"ridicare": 0.02,
		"raft": Vector3(0.0, 0.0, PI / 2.0),
	},
	"matura": {
		"scena": "res://models/matura.glb",
		"jos": Vector3(PI / 2.0, 0.0, 0.0),  # culcată pe podea
		"ridicare": 0.12,
		"sprijinita": true,  # pe raft nu încape: stă rezemată de el, pe podea, în dreptul compartimentului
	},
	"bomboana": {
		"scena": "res://models/bomboana.glb",
		"jos": Vector3.ZERO,
		"ridicare": 0.02,
		"raft": Vector3(0.0, 0.4, 0.0),
		# are doar 6 cm și e roșu închis: fără puțin luciu, pe podeaua întunecată era doar un punct negru
		"stralucitoare": ["Ambalaj", "Bomboana"],
		"stralucire": 0.45,
		"marime": 1.5,
	},
	# armele de la Gun Store (magazin_arme.tscn): pe jos culcate pe o parte; pe raft cuțitul stă în compartiment, cele
	# lungi în picioare în fața lui, cu patul pe podea, rezemate
	"cutit": {
		"scena": "res://models/cutit.glb",
		"jos": Vector3(0.0, 0.0, PI / 2.0),
		"ridicare": 0.016,
		"raft": Vector3(0.0, 0.0, PI / 2.0),
	},
	# furca din spatele casei de lângă primărie (furca_jos.gd, owner 24.11): pe jos culcată pe spate (dinții în sus, puțin),
	# pe raft rezemată cu coada jos
	"furca": {
		"scena": "res://models/furca.glb",
		"jos": Vector3.ZERO,
		"ridicare": 0.02,
		"sprijinita": true,
		"sprijin": Vector3(PI / 2.0 - 0.2, 0.0, 0.0),
		"sprijin_y": 0.36,
	},
	# katana din parcarea barului URBAN (katana_jos.gd): pe jos pe o parte (garda o ridică), pe raft rezemată, cu mânerul jos
	"katana": {
		"scena": "res://models/katana.glb",
		"jos": Vector3(0.0, 0.0, PI / 2.0),
		"ridicare": 0.042,
		"sprijinita": true,
		"sprijin": Vector3(PI / 2.0 - 0.2, 0.0, 0.0),
		"sprijin_y": 0.16,
		"stralucitoare": ["Lama"],
		"stralucire": 0.35,
	},
	# sabia blestemată din piatra din curtea barului (sabie_piatra.gd): culcată pe o față (craniul în sus), pe raft
	# rezemată ca katana; runele și gema strălucesc
	"sabie_blestemata": {
		"scena": "res://models/sabie_blestemata.glb",
		"jos": Vector3(0.0, 0.0, PI / 2.0),
		"ridicare": 0.046,
		"sprijinita": true,
		"sprijin": Vector3(PI / 2.0 - 0.2, 0.0, 0.0),
		"sprijin_y": 0.18,
		"stralucitoare": ["Rune"],
		"stralucire": 1.0,
	},
	"shotgun": {
		"scena": "res://models/shotgun.glb",
		"jos": Vector3(0.0, 0.0, PI / 2.0),
		"ridicare": 0.026,
		"sprijinita": true,
		"sprijin": Vector3(PI / 2.0 - 0.2, 0.0, 0.0),
		"sprijin_y": 0.45,
	},
	"ak47": {
		"scena": "res://models/ak47.glb",
		"jos": Vector3(0.0, 0.0, PI / 2.0),
		"ridicare": 0.026,
		"sprijinita": true,
		"sprijin": Vector3(PI / 2.0 - 0.2, 0.0, 0.0),
		"sprijin_y": 0.47,
	},
	"bazooka": {
		"scena": "res://models/bazooka.glb",
		"jos": Vector3(0.0, 0.0, -PI / 2.0),
		"ridicare": 0.066,
		"sprijinita": true,
		"sprijin": Vector3(PI / 2.0 - 0.15, 0.0, 0.0),
		"sprijin_y": 0.92,
	},
	# de la Jean (owner 16.11): gauntlet-ul de la roata din pivniță, pe jos pe o parte; ghetele; cheia pivniței, culcată
	"gauntlet": {
		"scena": "res://models/gauntlet.glb",
		"jos": Vector3(0.0, 0.0, PI / 2.0),
		"ridicare": 0.06,
		"raft": Vector3(-PI / 2.0, 0.0, 0.0),
		"stralucitoare": ["Runa"],
		"stralucire": 2.0,
	},
	"swift_boots": {  # felia albastră a roții: stau în picioare, pe jos și pe raft
		"scena": "res://models/swift_boots.glb",
		"jos": Vector3.ZERO,
		"ridicare": 0.0,
	},
	"cheie_pivnita": {
		"scena": "res://models/cheie_pivnita.glb",
		"jos": Vector3.ZERO,
		"ridicare": 0.0,
	},
	# din magazinul satului (owner 17.11): berea culcată pe jos, în picioare pe raft; pachetul de țigări (roșu cu alb, ca
	# un Marlboro, fără scris) culcat pe spate, cu fața în sus, puțin mai mare (are doar 8,5 cm)
	"bere": {
		"scena": "res://models/bere_sticla.glb",
		"jos": Vector3(0.0, 0.0, PI / 2.0),
		"ridicare": 0.031,
		"raft": Vector3.ZERO,
	},
	"tigari": {
		"scena": "res://models/pachet_tigari.glb",
		"jos": Vector3(-PI / 2.0, 0.0, 0.0),
		"ridicare": 0.011,
		"raft": Vector3(0.0, 0.3, 0.0),
		"marime": 1.4,
	},
	# banii: cash-ul (Bani) e o bancnotă, jetoanele (Jetoane) un teanc făcut din cod; suma rămâne în obiectul de pe jos
	# (`valoare` din ObiectAruncat); pe raft nu se pun
	"cash": {
		"scena": "res://models/bancnota.glb",
		"jos": Vector3.ZERO,
		"ridicare": 0.002,
		"marime": 1.3,
	},
	"jetoane": {
		"cod": "jetoane",
		"jos": Vector3.ZERO,
		"ridicare": 0.0,
		"marime": 1.3,
	},
	"bani_5": {  # bancnota de 5 dolari de la Lexy (lexy_masa.gd); modelul e deja culcat
		"scena": "res://models/bancnota.glb",
		"jos": Vector3.ZERO,
		"ridicare": 0.002,
		"raft": Vector3(0.0, 0.3, 0.0),
	},
}
const SCRIPT_MODEL := preload("res://scripts/model_ps2.gd")
## De la ce sumă (cenți) cash-ul aruncat e un teanc legat (teanc_bani.tscn, ca la primar), nu o bancnotă.
const TEANC_DE_LA := 10000
const SCENA_TEANC := "res://scenes/teanc_bani.tscn"
const MATERIAL := preload("res://shaders/material_model.tres")


static func are_model(id: String) -> bool:
	return MODELE.has(id)


## Se poate arunca pe jos: obiectele din `MODELE` și cadavrele (Cadavre). Vrăjile (Fireball) nu.
static func se_poate_arunca(id: String) -> bool:
	return MODELE.has(id) or Cadavre.e_cadavru(id)


## Modelul obiectului `id`, gata de pus în scenă (cu materialul PS2), sau null dacă n-are.
static func model(id: String) -> Node3D:
	if not MODELE.has(id):
		return null
	var date: Dictionary = MODELE[id]
	if date.get("cod", "") == "jetoane":
		return Jetoane.model_teanc()
	var nod := (load(date.scena) as PackedScene).instantiate() as Node3D
	nod.set_script(SCRIPT_MODEL)
	nod.set("material", load(date.material) if date.has("material") else MATERIAL)
	if date.has("stralucitoare"):
		nod.set("stralucitoare", PackedStringArray(date.stralucitoare))
		nod.set("stralucire", date.get("stralucire", 1.0))
	return nod


## Pune pe jos ce ai aruncat: `cheie` = locul lui în `Stare.aruncate`, `a` = intrarea de acolo (id, nume, poz, unghi,
## valoare). Cadavrele cad ca ragdoll (Cadavre, cu `impuls`), restul stă culcat și îl iei înapoi cu E (îl întoarce).
static func pune_jos(parinte: Node, cheie: String, a: Dictionary, impuls := Vector3.ZERO) -> ObiectAruncat:
	var id: String = a.get("id", cheie)
	var punct := Vector3(a.poz[0], a.poz[1], a.poz[2])
	if Cadavre.e_cadavru(id):
		Cadavre.pune_jos(parinte, cheie, id, a.nume, punct, a.unghi, impuls)
		return null
	var obiect := ObiectAruncat.new()
	obiect.id_obiect = id
	obiect.nume_obiect = a.nume
	obiect.cheie = cheie
	obiect.valoare = int(a.get("valoare", 0))
	obiect.indiciu = "[E] Pick up " + String(a.nume).to_lower()
	parinte.add_child(obiect)
	obiect.global_position = punct
	obiect.rotation.y = a.unghi
	var m := model(id)
	m.rotation = MODELE[id].jos
	# obiectele foarte mici sunt puțin mai mari pe jos (`marime`), altfel de la înălțimea ochilor nu le vezi
	var marime: float = MODELE[id].get("marime", 1.0)
	m.scale = Vector3.ONE * marime
	m.position.y = MODELE[id].ridicare * marime
	# multe parale (ex. banii de la primar) = un teanc legat, cu atât mai gros cu cât e suma mai mare (owner, 08.10: o
	# singură bancnotă pe jos nu se vedea)
	if id == Bani.ID and obiect.valoare >= TEANC_DE_LA:
		m.free()
		m = (load(SCENA_TEANC) as PackedScene).instantiate() as Node3D
		var grosime := clampf(0.3 + obiect.valoare / 100.0 / 1500.0, 0.3, 3.5)
		m.scale = Vector3(marime, marime * grosime, marime)
	obiect.add_child(m)
	# o cutie de prins cu privirea, puțin mai mare decât obiectul (nu te împiedici de ea: e pe alt strat)
	var cutie := ColiziuneModel.cutie_nod(obiect)
	cutie = cutie.grow(0.05)
	var forma := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = cutie.size
	forma.shape = box
	forma.position = cutie.get_center()
	obiect.add_child(forma)
	obiect.collision_layer = 8
	obiect.collision_mask = 0
	return obiect
