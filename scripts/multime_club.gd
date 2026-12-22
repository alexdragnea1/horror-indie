class_name MultimeClub
extends Node3D
## Oamenii din club (club.tscn, owner 22.12): dansează pe bătaia muzicii (`MuzicaClub.bataie`), fiecare în felul lui; cât
## ține lupta se întorc spre ring și sar; DJ-ul, barmanul și paznicii stau la locul lor. Puși din cod (`LOCURI`), mereu
## la fel (`saminta`). Au coliziune (un cilindru) și 20 HP: cine e lovit vine după tine (bataie_club.gd ține viața, drumul și
## pumnii; aici e doar cum arată: al șaptelea fel, `6` = se bate, cu pași adevărați și mâinile duse cu IK).

const MODELE := [preload("res://models/club_om_1.glb"), preload("res://models/club_om_2.glb"), preload("res://models/club_om_3.glb"),
	preload("res://models/club_om_4.glb"), preload("res://models/club_om_5.glb")]
const DJ := preload("res://models/club_dj.glb")
const PAZNIC := preload("res://models/club_paznic.glb")
const BARMAN := preload("res://models/club_barman.glb")
const SCRIPT_MODEL := preload("res://scripts/model_ps2.gd")
const MATERIAL := preload("res://shaders/material_model.tres")
## Ce face omul: dansează, vine după tine, se întoarce la locul lui.
enum { LINISTIT, VINE, ACASA }
const RING := Vector3(0.0, 0.0, -4.5)
const SCENA := Vector3(0.0, 1.0, -14.0)
const BALCON := 4.2
## Unde dansează: între ring și DJ, pe lângă ring (drumul de lângă scări rămâne liber), în fața barului, pe balcon.
const LOCURI := [
	Vector3(-7.4, 0, -10.6), Vector3(-5.8, 0, -11.6), Vector3(-4.3, 0, -10.3), Vector3(-2.9, 0, -11.5), Vector3(-1.2, 0, -10.4),
	Vector3(0.5, 0, -11.4), Vector3(1.9, 0, -10.3), Vector3(3.5, 0, -11.3), Vector3(5.0, 0, -10.4), Vector3(6.5, 0, -11.5), Vector3(7.7, 0, -10.2),
	Vector3(-5.7, 0, -8.6), Vector3(-6.4, 0, -7.0), Vector3(-5.6, 0, -5.4), Vector3(-6.5, 0, -3.7), Vector3(-5.7, 0, -1.9),
	Vector3(5.8, 0, -8.4), Vector3(6.4, 0, -6.6), Vector3(5.6, 0, -5.0), Vector3(6.5, 0, -3.4), Vector3(5.7, 0, -1.6),
	Vector3(-3.6, 0, 1.3), Vector3(-4.9, 0, 2.3), Vector3(3.7, 0, 1.4), Vector3(4.9, 0, 2.5), Vector3(-2.6, 0, 5.4), Vector3(2.7, 0, 5.5),
	Vector3(-3.0, BALCON, 3.75), Vector3(3.9, BALCON, 3.8), Vector3(-7.1, BALCON, 4.3), Vector3(6.1, BALCON, 4.4)]

@export var muzica: MuzicaClub
@export var saminta := 5

var bataie: BataieClub

## "club" = dansează; "lupta" = se uită la ring; "urale" = sar toți.
var mod := "club"
var _oameni: Array[Om] = []
var _bataie := INF
var _abatere := 0.0
var _ultimul_pas := 0


## Corpul de care te lovești; armele îi dau damage prin `lovit_de`, ca la boși.
class CorpOm extends StaticBody3D:
	var om: Om
	var multime: MultimeClub

	func lovit_de(arma: String, directie: Vector3, punct: Vector3) -> void:
		if multime.bataie:
			multime.bataie.loveste_om(om, arma, directie, punct if punct.distance_to(global_position) > 0.1 else punct + Vector3.UP * 1.2)


class Om:
	var nod: Node3D
	var corp: Node3D
	var cap: Node3D
	var brat := {}
	var picior := {}
	## 0 = dă din cap, 1 = pumnul în aer, 2 = se leagănă, 3 = sare; 4 = DJ, 5 = stă (paznicul, barmanul)
	var fel := 0
	var faza := 0.0
	var unghi := 0.0
	var energie := 1.0
	## Tresăritul (arc cu impuls: x = pe spate, z = într-o parte), felul în care dansează acum (ponderi care trec lin una în
	## alta, deci la „lupta” / „urale” nimeni nu sare dintr-o poză în alta) și energia de acum.
	var lovit := Miscare.ArcV.new()
	var intors := Miscare.Arc.new()
	var pondere := PackedFloat32Array([0, 0, 0, 0, 0, 0, 0])
	var antebrat := {}
	var picior_loc := {}
	var saminta := randf() * 20.0
	var pornit := false
	var corp_y := 0.0
	# --- bătaia (bataie_club.gd)
	var numar := 0
	var model: Node3D
	var corp_fizic: CorpOm
	var viata := BataieClub.VIATA
	var stare := LINISTIT
	var damage := 8.0
	var viteza_max := 3.6
	var voce := 1.0
	var acasa := Vector3.ZERO
	var spre := 0.0
	var viteza := 0.0
	var viteza_vruta := 0.0
	var drum := PackedVector3Array()
	var ceas_drum := 0.0
	var abatut := Vector3.INF
	var pauza := 0.0
	## Secunde de la începutul pumnului (-1 = nu dă) și mâna cu care dă.
	var atac := -1.0
	var a_dat := false
	var mana_care := "S"
	## Săritura (0..1; -1 = nu sare).
	var sare := -1.0
	var sare_de := Vector3.ZERO
	var sare_la := Vector3.ZERO
	var palma := {}
	var mana := {}
	var mers := Miscare.Mers.new(0.86, 0.5)


func _ready() -> void:
	var r := RandomNumberGenerator.new()
	r.seed = saminta
	# cine a murit nu mai e aici (numerele vin din salvare ca float)
	var morti := (Stare.valoare_marcaj(BataieClub.MARCAJ, []) as Array).map(func(n: Variant) -> int: return int(n))
	for i in LOCURI.size():
		var p: Vector3 = LOCURI[i]
		var spre := (RING if p.y > 1.0 else SCENA) - p
		var o := _pune(MODELE[(i * 3 + i / 5) % MODELE.size()], p + Vector3(r.randf_range(-0.15, 0.15), 0, r.randf_range(-0.15, 0.15)),
			atan2(spre.x, spre.z) + r.randf_range(-0.5, 0.5))
		o.fel = r.randi_range(0, 3) if p.y < 1.0 else [0, 2][i % 2]
		o.faza = r.randf_range(-0.06, 0.06)
		o.energie = r.randf_range(0.7, 1.15)
		o.nod.scale = Vector3.ONE * r.randf_range(0.95, 1.05)
	var dj := _pune(DJ, Vector3(0, 1.0, -14.25), 0.0)
	dj.fel = 4
	dj.damage = 10.0
	for d in [[PAZNIC, Vector3(-1.75, 0, 1.25), 0.35], [PAZNIC, Vector3(1.4, BALCON, 9.2), PI + 0.3], [BARMAN, Vector3(0.4, 0, 8.05), PI]]:
		var o := _pune(d[0], d[1], d[2])
		o.fel = 5
		o.damage = 15.0 if d[0] == PAZNIC else 10.0
		o.voce = 0.8
	for o in _oameni.duplicate():
		if o.numar in morti:
			scoate(o)
			o.nod.queue_free()


## Lupta cu King (lupta_king.gd) îi dă sala, din care se face harta de mers.
func porneste_bataia(king: LuptaBoss, sala: Node3D) -> void:
	bataie = BataieClub.new()
	bataie.name = "Bataie"
	bataie.multime = self
	bataie.king = king
	bataie.sala = sala
	for o in _oameni:
		bataie.adauga_corp(o.corp_fizic)
	add_child(bataie)


func oameni() -> Array[Om]:
	return _oameni


func scoate(o: Om) -> void:
	_oameni.erase(o)
	o.corp_fizic.collision_layer = 0


## Toți înapoi la locurile lor, pe loc (Retry, pe negru).
func linisteste() -> void:
	for o in _oameni:
		if o.stare != LINISTIT:
			o.nod.position = o.acasa
			o.intors.x = o.unghi
			o.intors.v = 0.0
		o.stare = LINISTIT
		o.viata = BataieClub.VIATA
		o.atac = -1.0
		o.sare = -1.0
		o.viteza = 0.0
		o.viteza_vruta = 0.0


func _pune(scena: PackedScene, p: Vector3, unghi: float) -> Om:
	var o := Om.new()
	o.nod = Node3D.new()
	add_child(o.nod)
	o.nod.position = p
	o.nod.rotation.y = unghi
	o.unghi = unghi
	o.intors.x = unghi
	o.acasa = p
	o.spre = unghi
	o.numar = _oameni.size()
	o.mers.faza = o.numar * 2.4  # nu calcă toți deodată
	o.viteza_max = 3.2 + 0.25 * (o.numar % 5)
	o.voce = 0.92 + 0.08 * (o.numar % 4)
	var m := scena.instantiate() as Node3D
	o.model = m
	m.set_script(SCRIPT_MODEL)
	m.set("material", MATERIAL)
	m.set("umbre", false)
	o.nod.add_child(m)
	o.corp = m.find_child("Corp", true, false)
	o.corp_y = o.corp.position.y
	o.cap = m.find_child("Cap", true, false)
	for l in ["D", "S"]:
		o.brat[l] = m.find_child("Brat" + l, true, false)
		o.antebrat[l] = m.find_child("Antebrat" + l, true, false)
		o.picior[l] = m.find_child("Picior" + l, true, false)
		o.palma[l] = (o.antebrat[l] as Node3D).get_child(0) if o.antebrat[l] else null
		o.mana[l] = Miscare.ArcV.new(GARDA[l])
		if o.picior[l]:
			o.picior_loc[l] = (o.picior[l] as Node3D).position
	var c := CorpOm.new()
	c.om = o
	c.multime = self
	o.corp_fizic = c
	var forma := CollisionShape3D.new()
	var cil := CylinderShape3D.new()
	cil.radius = 0.27
	cil.height = 1.75
	forma.shape = cil
	forma.position.y = 0.875
	c.add_child(forma)
	o.nod.add_child(c)
	_oameni.append(o)
	return o


func schimba(nou: String) -> void:
	mod = nou


func _process(delta: float) -> void:
	if muzica == null:
		return
	# bătaia netedă: ceasul merge singur la tempo-ul piesei și se potrivește încet după boxe (poziția audio vine în trepte, iar la
	# schimbarea piesei sare); se corectează cel mult o bătaie, deci stânga rămâne stânga
	var bpm := MuzicaClub.BPM_CLUB if muzica.piesa == "club" else MuzicaClub.BPM_BOSS
	var auzit := muzica.bataie()
	if _bataie == INF:
		_bataie = auzit
	_bataie += delta * bpm / 60.0
	var abatere := fposmod(auzit - _bataie + 1.0, 2.0) - 1.0
	_abatere = lerpf(_abatere, clampf(abatere, -0.35, 0.35), 1.0 - exp(-delta * 8.0))
	_bataie += _abatere * (1.0 - exp(-delta * 4.0))
	var b0 := _bataie
	for o in _oameni:
		_danseaza(o, b0 + o.faza, delta)


## Un salt pe bătaie: 38% din timp pe pământ (se lasă puțin, apoi împinge), restul în aer, pe o parabolă. -0,25..1.
static func _saritura(f: float) -> float:
	const JOS := 0.38
	if f < JOS:
		var p := sin(PI * f / JOS)
		return -0.25 * p * p
	var v := (f - JOS) / (1.0 - JOS)
	# parabola, cu plecarea și aterizarea rotunjite
	return 4.0 * v * (1.0 - v) * smoothstep(0.0, 0.22, v) * smoothstep(0.0, 0.22, 1.0 - v)


## Dansul: fiecare fel dă o poză (bazin, trunchi, cap, brațe), iar pozele se amestecă după ponderi. Mișcarea trece prin corp ca
## un val: bazinul pe bătaie, umerii, capul și mâinile puțin după el.
func _danseaza(o: Om, b: float, delta: float) -> void:
	var e := o.energie
	var fel := o.fel
	var unghi := o.unghi
	if fel < 4 and mod != "club":
		# lupta: toți spre ring; o parte sar cu pumnul sus
		var spre := RING - o.nod.position
		unghi = atan2(spre.x, spre.z)
		fel = 3 if mod == "urale" or fel % 2 == 1 else 1
	if o.stare != LINISTIT:
		unghi = o.spre
		fel = 6
	o.nod.rotation.y = o.intors.spre_unghi(unghi, delta, 5.0 if o.stare == LINISTIT else 11.0)
	var total := 0.0
	for i in 7:
		var spre := 1.0 if i == fel else 0.0
		o.pondere[i] = lerpf(o.pondere[i], spre, 1.0 - exp(-delta * 4.5)) if o.pornit else spre
		total += o.pondere[i]
	o.pornit = true
	var jos := 0.5 + 0.5 * cos(TAU * b)              # 1 pe bătaie, 0 între bătăi
	var jos_t := 0.5 + 0.5 * cos(TAU * (b - 0.1))    # umerii și capul, puțin după
	var jos_m := 0.5 + 0.5 * cos(TAU * (b - 0.2))    # mâinile, și mai târziu
	var legan := sin(PI * b)                         # stânga pe una, dreapta pe cealaltă
	var legan_t := sin(PI * (b - 0.16))
	var legan_m := sin(PI * (b - 0.3))
	var y := 0.0         # bazinul (picioarele nu se îndoaie: coboară foarte puțin)
	var salt := 0.0      # tot omul
	var sold := 0.0      # bazinul într-o parte (m), cu tălpile pe loc
	var trunchi := Vector3.ZERO
	var cap := Vector3.ZERO
	var brat := Vector3.ZERO   # x = dreptul, y = stângul (radiani pe X), z = amândouă în lături
	var cot := Vector2.ZERO    # antebrațele: dreptul, stângul
	for i in 7:
		var p := o.pondere[i] / maxf(total, 0.001)
		if p < 0.002:
			continue
		match i:
			0:  # dă din cap
				y += p * -0.022 * jos
				sold += p * 0.018 * legan
				trunchi += p * Vector3(0.06 * jos_t, 0.05 * legan_t, 0.02 * legan_t)
				cap += p * Vector3(0.28 * jos_t, 0.0, 0.05 * legan_m)
				brat += p * Vector3(0.12 * legan_m, -0.12 * legan_m, 0.03 * jos_m)
				cot += p * Vector2(-0.12 * jos_m, -0.12 * jos_m)
			1:  # pumnul în aer
				y += p * -0.026 * jos
				sold += p * 0.025 * legan
				trunchi += p * Vector3(0.03 * jos_t, 0.09 * jos_t - 0.04, 0.05 * legan_t)
				cap += p * Vector3(0.15 * jos_t, 0.05 * legan_t, -0.03 * legan_t)
				brat += p * Vector3(-0.45 * jos_m, 0.15 * legan_m, 0.0)
				cot += p * Vector2(0.28 * (1.0 - jos_m), -0.1 * jos_m)
			2:  # se leagănă
				y += p * -0.02 * jos
				sold += p * 0.055 * legan
				trunchi += p * Vector3(0.02 * jos_t, 0.12 * legan_t, 0.12 * legan_t)
				cap += p * Vector3(0.1 * jos_t, -0.06 * legan_t, -0.1 * legan_m)
				brat += p * Vector3(0.3 * legan_m, 0.3 * legan_m, 0.05 * jos_m)
				cot += p * Vector2(-0.15 * jos_m, -0.15 * jos_m)
			3:  # sare
				var s := _saritura(fposmod(b, 1.0))
				var s_m := _saritura(fposmod(b - 0.12, 1.0))
				salt += p * maxf(s, 0.0) * 0.17
				y += p * minf(s, 0.0) * 0.1
				trunchi += p * Vector3(0.05 - 0.05 * s, 0.03 * legan_t, 0.02 * legan_t)
				cap += p * Vector3(0.1 - 0.16 * s_m, 0.0, 0.03 * legan_m)
				brat += p * Vector3(-0.32 * s_m, -0.32 * s_m, 0.05 * s_m)
				cot += p * Vector2(0.2 * s_m, 0.2 * s_m)
			4:  # DJ: o mână pe platane, capul pe ritm
				trunchi += p * Vector3(0.12 + 0.05 * jos_t, 0.05 * sin(b * TAU / 8.0), 0.02 * legan_t)
				cap += p * Vector3(0.35 * jos_t, 0.12 * sin(b * TAU / 16.0), 0.04 * legan_m)
				brat += p * Vector3(0.08 * sin(b * TAU / 4.0), -0.08 * sin(b * TAU / 8.0), 0.0)
				cot += p * Vector2(0.06 * sin(b * TAU / 2.0), 0.05 * sin(b * TAU / 4.0 + 1.0))
			6:  # se bate: aplecat înainte cât fuge, umerii după pumn
				var fuge := clampf(o.viteza / 3.0, 0.0, 1.0)
				var rasuc := 0.0
				if o.atac >= 0.0:
					var s := 1.0 if o.mana_care == "D" else -1.0
					rasuc = s * (-0.35 * smoothstep(0.0, 0.26, o.atac) + 0.85 * smoothstep(0.28, 0.42, o.atac) - 0.5 * smoothstep(0.5, 0.85, o.atac))
				trunchi += p * Vector3(0.07 + 0.13 * fuge + 0.12 * absf(rasuc), rasuc + 0.09 * sin(o.mers.faza) * o.mers.cat, 0.0)
				cap += p * Vector3(-0.06 - 0.1 * fuge, -rasuc * 0.5, 0.0)
			_:  # stă: respiră, își mută greutatea, se uită încet în jur
				var t := b * 0.45 + o.saminta
				sold += p * 0.012 * Miscare.leagan(t, o.saminta)
				trunchi += p * Vector3(0.008 * sin(t * 2.0), 0.02 * Miscare.leagan(t, 2.0), 0.0)
				cap += p * Vector3(0.03 * sin(t * 0.9), 0.3 * Miscare.leagan(t * 0.6, o.saminta + 4.0), 0.0)
	o.lovit.spre(Vector3.ZERO, delta, 16.0)
	o.corp.position = Vector3(sold * e, o.corp_y + (salt + y) * e, o.corp.position.z)
	o.corp.rotation = trunchi * e + o.lovit.x
	o.cap.rotation = cap * e - Vector3(0.0, trunchi.y * 0.5, trunchi.z * 0.5) * e + o.lovit.x * 0.7
	(o.brat["D"] as Node3D).rotation = Vector3(brat.x, 0.0, -brat.z) * e
	(o.brat["S"] as Node3D).rotation = Vector3(brat.y, 0.0, brat.z) * e
	if o.antebrat["D"]:
		(o.antebrat["D"] as Node3D).rotation.x = cot.x * e
	if o.antebrat["S"]:
		(o.antebrat["S"] as Node3D).rotation.x = cot.y * e
	# picioarele: șoldul se duce într-o parte, talpa rămâne pe loc; la sărit urcă tot omul și se strâng puțin
	for l in ["D", "S"]:
		var p := o.picior[l] as Node3D
		if p:
			var loc: Vector3 = o.picior_loc[l]
			p.position = loc + Vector3(sold, salt, 0.0) * e
			p.rotation = Vector3(0.9 * salt * e, 0.0, -sold * e / maxf(loc.y, 0.1))
	var w: float = o.pondere[6] / maxf(total, 0.001)
	if w > 0.002:
		_se_bate(o, w, delta)


## Unde stau pumnii (în coordonatele trunchiului, față = +Z).
const GARDA := {"D": Vector3(-0.15, 0.4, 0.36), "S": Vector3(0.15, 0.44, 0.4)}


## Peste poza de mai sus: pașii și mâinile, cu ponderea `w` (deci dansul trece lin în fugă și înapoi).
func _se_bate(o: Om, w: float, delta: float) -> void:
	o.mers.inainteaza(o.viteza, delta)
	# (un pas la cel puțin 45 ms: treizeci de sunete pornite în același cadru sacadau jocul)
	var acum := Time.get_ticks_msec()
	if o.mers.pas_nou and o.viteza > 1.0 and acum - _ultimul_pas > 45:
		_ultimul_pas = acum
		Sunet.reda_la(BataieClub.PASI.pick_random(), o.nod.global_position, Sunet.VOLUM_EFECTE - 8.0, 0.1)
	var bazin := o.mers.bazin() * w
	o.corp.position.y += bazin
	for i in 2:
		var l: String = ["S", "D"][i]
		var p := o.picior[l] as Node3D
		if p:
			p.position.y += bazin
			p.rotation.x += (o.mers.picior(i) + (0.35 if o.sare >= 0.0 else 0.0) * (1.0 if i == 0 else -1.0)) * w
		if o.antebrat[l] == null or o.palma[l] == null:
			continue
		var tinta: Vector3 = GARDA[l]
		var iute := 13.0
		# în fugă mâinile se leagănă pe rând, invers față de picior
		tinta += Vector3(0.0, -0.12, 0.12 * sin(o.mers.faza + (0.0 if i == 0 else PI))) * o.mers.cat
		if o.atac >= 0.0 and l == o.mana_care:
			var s := 1.0 if l == "S" else -1.0
			if o.atac < 0.28:
				tinta = Vector3(0.3 * s, 0.4, 0.08)  # o trage înapoi
			elif o.atac < 0.52:
				tinta = Vector3(0.05 * s, 0.56, 0.62)
				iute = 42.0
		_du_mana(o, l, (o.mana[l] as Miscare.ArcV).spre(tinta, delta, iute), w)


## IK din două oase: brațul și antebrațul duc palma la `tinta` (în coordonatele trunchiului), cotul în jos și în afară.
func _du_mana(o: Om, l: String, tinta: Vector3, w: float) -> void:
	var brat := o.brat[l] as Node3D
	var ante := o.antebrat[l] as Node3D
	var os1 := ante.position
	var os2 := (o.palma[l] as Node3D).position
	var a := os1.length()
	var b := os2.length()
	var d := tinta - brat.position
	var cat := maxf(Miscare.intins(d.length(), a + b), absf(a - b) + 0.05)
	var dir := d.normalized()
	var pol := Vector3(0.6 if l == "S" else -0.6, -0.8, -0.2)
	pol = (pol - dir * pol.dot(dir)).normalized()
	var c := clampf((a * a + cat * cat - b * b) / (2.0 * a * cat), -1.0, 1.0)
	var cot := dir * c * a + pol * sqrt(1.0 - c * c) * a
	var q1 := Quaternion(os1.normalized(), cot.normalized())
	var q2 := Quaternion(os2.normalized(), (q1.inverse() * (dir * cat - cot)).normalized())
	brat.quaternion = brat.quaternion.slerp(q1, w)
	ante.quaternion = ante.quaternion.slerp(q2, w)
