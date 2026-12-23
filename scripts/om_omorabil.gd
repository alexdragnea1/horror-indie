class_name OmOmorabil
extends Node
## Face un OmLaMasa omorâbil (owner 23.10: boschetarii de la grătarul de pe recepția motelului). Primul glonț
## (pistol, arme, Fireball, explozii; hitbox-ul TintaOm de pe trunchi și cap) îl omoară: cade moale (Ragdoll), ca
## Big Mike de la bar. Marcajul `marcaj` ține minte moartea: la Continue e iar cadavru, căzut pe loc.
##   OmOmorabil.adauga(om, "boschetarul_de_la_gratar_a_murit")
## Cadavrul nu se ia (pe acoperiș nu se ajunge).
## Și maimuțele de la Taxe (maimuta_taxe.gd) și primarul (primar.gd): `sunet` = țipătul de moarte, `a_murit` = ce mai
## urmează (`acum` fals = era deja mort, la Continue).

signal a_murit(acum: bool)

const SUNET_CADERE := preload("res://sunete/corp_cazut.ogg")

## Cât de tare îl împinge glonțul.
const FORTA_GLONT := 9.0

var om: OmLaMasa
var marcaj := ""
var mort := false
var sunet: AudioStream
## Zero = lovit, cade cum vine. Altfel viteza (m/s, în coordonatele omului) cu care cade de pe scaun, oriunde l-ai lovi.
## Cutiile mobilei de lângă el trebuie să fie doar pe `STRAT_JUCATOR`, altfel îl țin înțepenit (`mobila`).
var cadere := Vector3.ZERO

## Stratul 5: ce oprește doar jucătorul, nu gloanțele și cadavrele (doar unde `collision_mask`-ul lui îl are: primarie.tscn).
const STRAT_JUCATOR := 16
const MASA := 30.0

var _cadavru: Ragdoll


static func adauga(om_la_masa: OmLaMasa, marcaj_mort: String) -> OmOmorabil:
	var o := OmOmorabil.new()
	o.name = "Omorabil"
	o.om = om_la_masa
	o.marcaj = marcaj_mort
	om_la_masa.add_child(o)
	return o


func _ready() -> void:
	# după _ready-ul omului (îi trebuie bucata `Corp` din model)
	await get_tree().process_frame
	if Stare.e_marcat(marcaj):
		_moare(Vector3.ZERO, 0.0)
		return
	var tinta := TintaOm.adauga(om)
	if tinta:
		tinta.stapan = self


## Hitbox-ul (TintaOm.stapan): orice glonț îl omoară.
func lovit_om(directie: Vector3, punct: Vector3) -> bool:
	if mort:
		return true
	sange(om, punct if punct != Vector3.ZERO else om.global_position + Vector3.UP * 0.9, directie)
	if sunet:
		Sunet.reda_la(sunet, om.global_position + Vector3.UP * 1.1, Sunet.VOLUM_EFECTE, 0.1)
	_moare(directie, FORTA_GLONT)
	return true


func _moare(directie: Vector3, forta: float) -> void:
	mort = true
	Stare.marcheaza(marcaj)
	a_murit.emit(forta > 0.0)
	om.set_process(false)
	om.privire = null
	var hitbox := om.get_node_or_null("Hitbox")
	if hitbox:
		hitbox.queue_free()
	var spate := -om.global_basis.z  # modelele privesc spre +Z
	var orizontal := Vector3(directie.x, 0.0, directie.z).normalized()
	var impuls := (spate * 0.7 + orizontal * 0.3 + Vector3.UP * 0.15).normalized() * forta
	if cadere != Vector3.ZERO:
		impuls = om.global_basis * cadere * MASA
	_cadavru = Ragdoll.din_model(om.get_node("Model"), impuls, [], MASA)
	# nu se sprijină de tine: împușcat de aproape, din spate, rămânea în picioare, rezemat de jucător
	var jucator := get_tree().get_first_node_in_group("jucator") as PhysicsBody3D
	if jucator:
		for b in _cadavru.bucati:
			b.add_collision_exception_with(jucator)
	if forta > 0.0:
		await get_tree().create_timer(0.45, false).timeout
		if is_instance_valid(_cadavru):
			Sunet.reda_la(SUNET_CADERE, _cadavru.centru(), Sunet.VOLUM_EFECTE, 0.05)


## Un strop de sânge din rană (`nod` = lângă cine se pune; rămâne în scenă până se termină).
static func sange(nod: Node, punct: Vector3, directie: Vector3, cat := 1.0) -> void:
	var s := VrajaAtac.particule(nod.get_tree().current_scene, int(14 * cat), 0.5, 0.03 * cat, [Color(0.45, 0.06, 0.06), Color(0.25, 0.04, 0.05, 0.0)])
	s.global_position = punct
	s.one_shot = true
	s.explosiveness = 1.0
	s.direction = -directie + Vector3.UP * 0.5
	s.spread = 40.0
	s.initial_velocity_min = 0.8
	s.initial_velocity_max = 2.2
	s.gravity = Vector3(0, -9.8, 0)
	s.emitting = true
	nod.get_tree().create_timer(1.0, false).timeout.connect(s.queue_free)


## Cutii [centru, mărime] (în coordonatele lui `corp`) care te opresc doar pe tine: biroul și scaunul cuiva omorâbil.
static func mobila(corp: Node3D, cutii: Array) -> void:
	var b := StaticBody3D.new()
	b.name = "Mobila"
	b.collision_layer = STRAT_JUCATOR
	b.collision_mask = 0
	for c: Array in cutii:
		var forma := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = c[1]
		forma.shape = box
		forma.position = c[0]
		b.add_child(forma)
	corp.add_child(b)
