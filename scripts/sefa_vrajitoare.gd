extends Personaj
## Head Witch: șefa coven-ului din fundul văii (scenes/coven.tscn). Te așteaptă lângă cercul de vrăjitoare.
##  - Prima conversație: `replici` (ultima e „Here.”: își ridică brațul cu pistolul roz în mână), apoi pistolul
##    trece la tine (în inventar și în mâna ta, vezi Pistol) și urmează `replici_pistol`. Primești `sarcina_noua`
##    și marcajul `marcaj_dupa` (după el bețivul are altă conversație, vezi betiv.gd).
##  - Până faci vraja (cazan.gd) n-are ce să-ți spună: nu se poate vorbi cu ea.
##  - După vrajă (`marcaj_vraja`): `replici_acasa`, apoi scoate o mătură, se urcă pe ea, tu te urci în spatele ei
##    și decolați. La `dupa_decolare` secunde de la decolare: ecran negru și te trezești în fața blocului
##    (`scena_acasa`; marcajul `marcaj_zbor`, vezi intoarcere_acasa.gd).

@export_multiline var replici_pistol: PackedStringArray = []
@export var marcaj_vraja := "vraja_facuta"
@export_multiline var replici_acasa: PackedStringArray = []
@export var marcaj_zbor := "a_zburat_acasa"
## La câte secunde de la decolare se face negru.
@export var dupa_decolare := 3.0
@export_file("*.tscn") var scena_acasa := "res://scenes/afara_bloc.tscn"
@export_multiline var titlu_acasa := "Block M7, Entrance B\n1:13 AM"
## Brațul drept al modelului (originea în umăr): ține pistolul, scoate mătura.
@export var brat: Node3D
## Cât își ridică brațul ca să-ți dea pistolul (radiani pe X; minus = înainte).
@export var ridicare_brat := -1.35
@export var model_pistol: PackedScene
@export var model_matura: PackedScene
## La ce înălțime plutește mătura (cât șoldul ei) și unde stați pe ea, de la mijlocul cozii (metri): ea în față
## (`loc_ea` înainte), tu în spatele ei (`loc_tu` înapoi), puțin într-o parte, ca să vezi pe lângă ea.
@export var inaltime_matura := 0.88
@export var loc_ea := 0.35
@export var loc_tu := 0.5
## Încotro decolați (zero = dinspre tine spre ea). La bloc: spre stradă, ca să nu zburați în bloc.
@export var directie_zbor := Vector3.ZERO

const MATERIAL := preload("res://shaders/material_model.tres")
const MATERIAL_ROZ := preload("res://shaders/material_roz.tres")
const SCRIPT_MODEL := preload("res://scripts/model_ps2.gd")
const SUNET_PISTOL := preload("res://sunete/pistol_primit.ogg")
const SUNET_MATURA := preload("res://sunete/matura_scoasa.ogg")
const SUNET_DECOLARE := preload("res://sunete/zbor_decolare.ogg")
const SUNET_VANT := preload("res://sunete/vant.ogg")
const SUNET_ATERIZARE := preload("res://sunete/corp_cazut.ogg")
## Mâna dreaptă, față de umăr (brațul atârnă; vezi vrajitoare_sefa() în tools/blender/coven.py).
const MANA := Vector3(-0.025, -0.58, 0.05)

## Cât zburați, ea și tu stați pe mătură (poziția față de mătură e ținută aici).
var _matura: Node3D
var _pe_matura := false
var _ea_pe_matura := Vector3.ZERO
var _tu_pe_matura := Vector3.ZERO
var _tremur := 0.0


func poate_fi_folosit() -> bool:
	if not super():
		return false
	if Stare.e_marcat(marcaj_zbor):
		return false
	return not Stare.e_marcat(marcaj_dupa) or Stare.e_marcat(marcaj_vraja)


func interactioneaza() -> void:
	if not poate_fi_folosit():
		return
	_vorbeste = true
	folosit.emit()
	intoarce_spre(_jucator())
	if not Stare.e_marcat(marcaj_dupa):
		await _da_pistolul()
		_vorbeste = false
	else:
		await _zbor_acasa()


func _da_pistolul() -> void:
	var inainte := replici.slice(0, replici.size() - 1)
	Dialog.spune(inainte)
	if Dialog.activ:
		await Dialog.terminat
	# „Here.”: scoate pistolul și ți-l întinde
	var pistol := _pistol_in_mana()
	Miscare.du(brat, "rotation:x", ridicare_brat, 0.65, Miscare.ARC)
	Dialog.spune(replici.slice(replici.size() - 1))
	if Dialog.activ:
		await Dialog.terminat
	# îl iei: zboară din mâna ei în a ta, iar replicile merg mai departe
	_ia_pistolul(pistol)
	Dialog.spune(replici_pistol)
	if Dialog.activ:
		await Dialog.terminat
	_a_vorbit = true
	Stare.marcheaza(marcaj_dupa)
	if sarcina_noua != "":
		Stare.seteaza_sarcina(sarcina_noua)


## Pistolul în mâna ei, culcat, cu țeava spre stânga ei (în dreapta ta), ca să-l vezi bine când îl întinde.
func _pistol_in_mana() -> Node3D:
	var pistol := model_pistol.instantiate() as Node3D
	pistol.set_script(SCRIPT_MODEL)
	pistol.set("material", MATERIAL_ROZ)
	pistol.set("stralucitoare", PackedStringArray(["Strasuri"]))
	brat.add_child(pistol)
	# orientarea dorită când brațul e ridicat (în coordonatele modelului), adusă în coordonatele brațului
	var ridicat := Basis(Vector3.RIGHT, ridicare_brat)
	pistol.basis = ridicat.inverse() * Basis(Vector3.UP, -PI / 2.0)
	pistol.position = MANA + Vector3(0.0, -0.02, 0.03)
	pistol.scale = Vector3.ONE * 0.01
	create_tween().tween_property(pistol, "scale", Vector3.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	return pistol


func _ia_pistolul(pistol: Node3D) -> void:
	var jucator := _jucator()
	Sunet.reda(SUNET_PISTOL, Sunet.VOLUM_EFECTE, 0.03)
	var camera: Camera3D = jucator.get_node("Cap/Camera3D")
	var start := pistol.global_position
	var tween := create_tween()
	tween.tween_method(func(t: float) -> void:
		var tinta := camera.global_position - camera.global_basis.z * 0.35 + camera.global_basis.x * 0.15 - camera.global_basis.y * 0.15
		pistol.global_position = start.lerp(tinta, t), 0.0, 1.0, 0.35).set_trans(Tween.TRANS_SINE)
	await tween.finished
	pistol.queue_free()
	Stare.da_obiect(Pistol.ID, "Pink pistol")
	Stare.tine_in_mana(Pistol.ID)
	Miscare.du(brat, "rotation:x", 0.0, 0.8)


func _zbor_acasa() -> void:
	Dialog.spune(replici_acasa)
	if Dialog.activ:
		await Dialog.terminat
	var sunete: Array[AudioStream] = [SUNET_ATERIZARE]
	await _zboara_cu_tine(scena_acasa, titlu_acasa, sunete, marcaj_zbor)


## Scoate mătura, se urcă pe ea, tu te urci în spatele ei, decolați, iar la `dupa_decolare` s după decolare: negru,
## `marcaj` și `Tranzitie` spre `scena_noua` (cu `titlu` și `sunete` pe negru). Folosit și de sefa_seara.gd.
func _zboara_cu_tine(scena_noua: String, titlu: String, sunete: Array[AudioStream], marcaj: String) -> void:
	var jucator := _jucator() as CharacterBody3D
	var c := Cutscena.porneste(self)
	var cap: Node3D = jucator.get_node("Cap")
	var camera: Camera3D = cap.get_node("Camera3D")
	# direcția zborului: dinspre tine spre ea (tu stai în spatele ei)
	var d := global_position - jucator.global_position
	d.y = 0.0
	d = d.normalized() if d.length() > 0.01 else global_transform.basis.z
	if directie_zbor != Vector3.ZERO:
		d = Vector3(directie_zbor.x, 0.0, directie_zbor.z).normalized()
	var mijloc := await _urcati_pe_matura(c, d)

	# 4. plutește o clipă, apoi decolați
	var tween := create_tween().set_trans(Tween.TRANS_SINE)
	tween.tween_property(_matura, "global_position:y", mijloc.y + 0.12, 0.45)
	tween.tween_property(_matura, "global_position:y", mijloc.y - 0.05, 0.4)
	await tween.finished
	await _decolare(c, d, camera, scena_noua, titlu, sunete, marcaj)


## Pașii 1–3 ai zborului: scoate mătura (fum mov), o culcă în aer pe direcția `d` cât șoldul ei, se urcă pe ea, apoi tu
## în spatele ei (`seteaza_purtat`), cu privirea pe lângă umărul ei. Întoarce mijlocul măturii. După asta `_pe_matura`
## vă ține pe amândoi pe ea oriunde o muți (îl folosește și zborul lung de la conacul distrus, sefa_ruine.gd).
func _urcati_pe_matura(c: Cutscena, d: Vector3) -> Vector3:
	var jucator := _jucator() as CharacterBody3D
	var cap: Node3D = jucator.get_node("Cap")
	var sol := global_position.y

	# 1. scoate mătura: îi apare în mână, în picioare, cu un fum mov
	var bratul := Miscare.du(brat, "rotation", Vector3(-0.5, 0.0, -0.6), 0.5, Miscare.ARC)
	await bratul.finished
	_matura = model_matura.instantiate() as Node3D
	_matura.set_script(SCRIPT_MODEL)
	_matura.set("material", MATERIAL)
	get_tree().current_scene.add_child(_matura)
	var mana := brat.global_transform * MANA
	_matura.global_position = mana + Vector3.UP * 0.25
	_matura.global_basis = Basis(Vector3.RIGHT, PI / 2.0).rotated(Vector3.UP, rotation.y)  # coada în sus, paiele jos
	_matura.scale = Vector3.ONE * 0.05
	Sunet.reda_la(SUNET_MATURA, mana, Sunet.VOLUM_EFECTE, 0.05)
	_fum(mana)
	var tween := create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(_matura, "scale", Vector3.ONE, 0.35)
	await get_tree().create_timer(0.6, false).timeout

	# 2. se întoarce cu spatele la tine; mătura se culcă în aer, de-a lungul zborului, cât șoldul ei
	var unghi := atan2(d.x, d.z)
	var mijloc := Vector3(global_position.x, sol + inaltime_matura, global_position.z) - d * loc_ea
	var culcata := Basis.looking_at(d, Vector3.UP)  # coada (-Z a măturii) înainte
	tween = create_tween().set_parallel().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	Miscare.pas(tween, self, "rotation:y", rotation.y + angle_difference(rotation.y, unghi), 0.8)
	tween.tween_property(_matura, "global_position", mijloc, 0.8)
	var q_start := _matura.global_basis.get_rotation_quaternion()
	var q_culcata := culcata.get_rotation_quaternion()
	tween.tween_method(func(t: float) -> void: _matura.global_basis = Basis(q_start.slerp(q_culcata, t)), 0.0, 1.0, 0.8)
	Miscare.pas(tween, brat, "rotation", Vector3(-0.45, 0.0, 0.0), 0.8)
	await tween.finished

	# 3. se urcă pe ea (sare puțin), apoi tu te așezi în spatele ei
	tween = create_tween()
	tween.tween_method(_pe_coada.bind(sol), 0.0, 1.0, 0.55)
	await tween.finished
	jucator.seteaza_purtat(true)
	var loc := mijloc - d * loc_tu + d.cross(Vector3.UP) * 0.28
	var ochi := 0.68  # cât de sus îți sunt ochii deasupra cozii, așezat (te uiți pe lângă umărul ei)
	var tinta_jucator := Vector3(loc.x, loc.y + ochi - cap.position.y, loc.z)
	tween = create_tween().set_parallel().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(jucator, "global_position", tinta_jucator, 1.0)
	# te uiți puțin în dreapta și în jos: o vezi pe ea într-o parte, coada măturii și pământul de sub voi
	c.roteste(atan2(-d.x, -d.z) - 0.4, -0.55, 1.0)
	await tween.finished
	_ea_pe_matura = _matura.to_local(global_position)
	_tu_pe_matura = _matura.to_local(jucator.global_position)
	_pe_matura = true
	return mijloc


## Direcția și înclinarea măturii pe un drum lung, trecute prin arcuri (Miscare): în punctele prin care trece curba, virajul
## se schimbă dintr-odată, iar mătura s-ar smuci cu tot cu tine.
var _drum_dir := Miscare.ArcV.new()
var _drum_banc := Miscare.Arc.new()


## Mătura la distanța `s` pe `curba`: poziția, nasul pe direcția drumului, aplecată în viraje. Aplecarea e și în `_drum_banc.x`.
func _matura_pe_curba(curba: Curve3D, s: float, lungime: float, cat_se_apleaca: float, maxim: float, la_capat: Vector3) -> Transform3D:
	var poz := curba.sample_baked(s, true)
	var inainte := curba.sample_baked(minf(s + 2.5, lungime), true) - poz
	var inapoi := poz - curba.sample_baked(maxf(s - 2.5, 0.0), true)
	if inainte.length() < 0.01:
		inainte = la_capat if la_capat != Vector3.ZERO else inapoi
	var cotitura := 0.0
	if inapoi.length() > 0.01:
		cotitura = Vector2(inapoi.x, inapoi.z).angle_to(Vector2(inainte.x, inainte.z))
	var banc := clampf(cotitura * cat_se_apleaca, -maxim, maxim)
	if _drum_dir.x == Vector3.ZERO:
		_drum_dir.x = inainte.normalized()
		_drum_dir.v = Vector3.ZERO
		_drum_banc.x = banc
		_drum_banc.v = 0.0
	else:
		var delta := get_process_delta_time()
		_drum_dir.spre(inainte.normalized(), delta, 7.0)
		_drum_banc.spre(banc, delta, 4.0)
	return Transform3D(Basis.looking_at(_drum_dir.x.normalized(), Vector3.UP) * Basis(Vector3.FORWARD, _drum_banc.x), poz)


## Săltul pe coada măturii: se lasă puțin pe vine, sare și se așază (`v` 0..1), fără opriri în aer.
func _pe_coada(v: float, sol: float) -> void:
	var asezat := 0.12 * Miscare.neted((v - 0.25) / 0.75)
	global_position.y = sol + asezat + 0.2 * pow(sin(PI * clampf((v - 0.12) / 0.88, 0.0, 1.0)), 2.0) - 0.03 * pow(sin(PI * clampf(v / 0.3, 0.0, 1.0)), 2.0)


## Pașii 4–5: decolați (sus, apoi înainte și tot mai sus), iar la `dupa_decolare` s: negru și scena următoare.
func _decolare(c: Cutscena, d: Vector3, camera: Camera3D, scena_noua: String, titlu: String, sunete: Array[AudioStream],
		marcaj: String) -> void:
	Sunet.reda(SUNET_DECOLARE, Sunet.VOLUM_EFECTE)
	var vant := AudioStreamPlayer.new()
	vant.stream = SUNET_VANT
	vant.bus = &"Efecte"
	vant.volume_db = -30.0
	add_child(vant)
	vant.play()
	create_tween().tween_property(vant, "volume_db", Sunet.VOLUM_EFECTE, 2.0)
	var fov := camera.fov
	create_tween().set_trans(Tween.TRANS_SINE).tween_property(camera, "fov", fov + 12.0, 2.5)
	# ieșiți din ceața văii: se rărește și apar stelele (atmosfera pădurii se oprește cât zburați)
	var scena := get_tree().current_scene
	var atmosfera := scena.find_child("Atmosfera", false)
	if atmosfera:
		atmosfera.set_process(false)
	for mediu: WorldEnvironment in scena.find_children("*", "WorldEnvironment", false):
		var cer := create_tween().set_parallel().set_trans(Tween.TRANS_SINE)
		cer.tween_property(mediu.environment, "fog_density", 0.012, 2.5).set_delay(0.6)
		cer.tween_property(mediu.environment, "fog_sky_affect", 0.0, 2.5).set_delay(0.6)
		cer.tween_property(mediu.environment, "ambient_light_energy", 0.4, 2.5).set_delay(0.6)
	# la decolare ridici privirea: vezi cum urcați peste copaci, spre cer
	c.roteste(atan2(-d.x, -d.z) - 0.25, 0.1, 2.5)
	var start := _matura.global_position
	var baza := _matura.global_basis
	var tween := create_tween()
	tween.tween_method(func(t: float) -> void:
		# întâi sare drept în sus, apoi o ia înainte și tot mai sus, tot mai repede
		# (urcarea de 3 m/s se adună treptat, în 0,5 s, nu dintr-odată)
		var u := maxf(t - 0.35, 0.0)
		var sus := 1.6 * Miscare.neted(t / 0.9) + maxf(t - 0.5, 0.0) * maxf(t - 0.5, 0.0) * 3.5 + 3.0 * (u * u if u < 0.5 else u - 0.25)
		var inainte := maxf(t - 0.4, 0.0) * maxf(t - 0.4, 0.0) * 3.0
		_matura.global_position = start + Vector3.UP * sus + d * inainte
		# vârful cozii se ridică la decolare
		_matura.global_basis = baza * Basis(Vector3.RIGHT, minf(t * 0.25, 0.3))
		_tremur = clampf(t * 0.6, 0.0, 1.0), 0.0, dupa_decolare + 2.0, dupa_decolare + 2.0)
	await get_tree().create_timer(dupa_decolare, false).timeout

	# 5. ecran negru și scena următoare (de la coven: te trezești în fața blocului, cu o bufnitură pe negru)
	Stare.marcheaza(marcaj)
	Stare.meniu_deschis = false
	Tranzitie.mergi_la(scena_noua, titlu, sunete)


func _process(delta: float) -> void:
	super(delta)
	if not _pe_matura or not is_instance_valid(_matura):
		return
	# ea și tu stați pe mătură oriunde ar zbura; capul ți se zgâlțâie puțin în vânt
	global_position = _matura.to_global(_ea_pe_matura)
	var jucator := _jucator()
	if jucator:
		jucator.global_position = _matura.to_global(_tu_pe_matura)
		var camera: Camera3D = jucator.get_node("Cap/Camera3D")
		var ms := Time.get_ticks_msec() * 0.001
		camera.position = Vector3(sin(ms * 41.0) + sin(ms * 27.0), sin(ms * 37.0) + sin(ms * 23.0), 0.0) * 0.003 * _tremur
		camera.rotation.z = sin(Time.get_ticks_msec() * 0.003) * 0.03 * _tremur


## Un fum mov când îi apare mătura în mână.
func _fum(unde: Vector3) -> void:
	var p := CPUParticles3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * 0.12
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.vertex_color_use_as_albedo = true
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	quad.material = mat
	p.mesh = quad
	var gradient := Gradient.new()
	gradient.colors = PackedColorArray([Color(0.75, 0.5, 0.95, 0.9), Color(0.4, 0.3, 0.5, 0.0)])
	p.color_ramp = gradient
	p.one_shot = true
	p.amount = 24
	p.lifetime = 0.9
	p.explosiveness = 1.0
	p.spread = 180.0
	p.initial_velocity_min = 0.3
	p.initial_velocity_max = 1.0
	p.gravity = Vector3(0, 0.4, 0)
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.2
	get_tree().current_scene.add_child(p)
	p.global_position = unde
	p.emitting = true
	get_tree().create_timer(1.5, false).timeout.connect(p.queue_free)


# ---------------------------------------------------------------------------------------------------------------
# Căzută și ridicată (atacul de la conac, sefa_ruine.gd; lupta de la motel, lupta_warlock.gd)
# ---------------------------------------------------------------------------------------------------------------

## Cât stă culcată mai sus de pământ (spatele robei), ca să nu intre în pietriș.
@export var inaltime_culcata := 0.24

const SUNET_RIDICARE := preload("res://sunete/scut.ogg")

var _culcata := false
var _privire_normala := 0.0


## Întinde brațul (scutul) sau îl lasă jos.
func brat_scut(sus: bool, durata := 0.5) -> Tween:
	return Miscare.du(brat, "rotation", Vector3(-1.55, 0.0, 0.25) if sus else Vector3.ZERO, durata, Miscare.ARC if sus else Miscare.NETED)


## Suflul o aruncă pe spate, `departe` metri pe direcția `spre` (orizontal): zboară puțin și cade culcată.
func cade(spre: Vector3, departe := 2.2) -> void:
	if distanta_privire > 0.0:
		_privire_normala = distanta_privire  # cât se uita după tine înainte, pentru ridica_te
	distanta_privire = 0.0
	var d := Vector3(spre.x, 0.0, spre.z).normalized()
	# cade pe spate = cu fața în sus, cu capul pe direcția în care a fost aruncată
	var start := global_position
	var t := create_tween().set_parallel()
	Miscare.pas(t, self, "rotation:y", rotation.y + angle_difference(rotation.y, atan2(-d.x, -d.z)), 0.18)
	t.tween_method(func(k: float) -> void:
		global_position = start + d * departe * k + Vector3.UP * 0.9 * 4.0 * k * (1.0 - k), 0.0, 1.0, 0.7)
	t.tween_property(_model, "rotation:x", -PI / 2.0, 0.6).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	t.tween_property(_model, "position:y", inaltime_culcata, 0.6)
	Miscare.pas(t, brat, "rotation", Vector3(0.25, 0.0, 0.55), 0.6, Miscare.ARC)
	await t.finished
	Sunet.reda_la(SUNET_ATERIZARE, global_position, Sunet.VOLUM_EFECTE, 0.05)
	_culcata = true


## Culcată pe spate, pe loc (după atac, cât ești leșinat; la Continue).
func culca_te() -> void:
	show()
	if distanta_privire > 0.0:
		_privire_normala = distanta_privire
	distanta_privire = 0.0
	_model.rotation.x = -PI / 2.0
	_model.position.y = inaltime_culcata
	Miscare.pune(brat, &"rotation", Vector3(0.25, 0.0, 0.55))
	_culcata = true


## Se ridică: plutește în sus, se îndreaptă (cu scântei mov), coboară în picioare, se clatină puțin și se întoarce spre tine.
func ridica_te() -> void:
	if not _culcata:
		return
	var inainte := global_transform.basis.z * -1.0  # culcată, capul e spre -Z-ul nodului
	inainte.y = 0.0
	inainte = inainte.normalized()
	var start := global_position
	var unde := start + inainte * 0.9  # se ridică cam din dreptul șoldurilor
	Sunet.reda_la(SUNET_RIDICARE, start + Vector3.UP * 0.5, Sunet.VOLUM_EFECTE - 6.0, 0.05, 0.7)
	for k in 3:
		_fum(start + inainte * (0.4 + k * 0.5) + Vector3.UP * 0.3)
	var t := create_tween().set_parallel().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	t.tween_method(func(k: float) -> void:
		global_position = start.lerp(unde, k) + Vector3.UP * 0.35 * sin(k * PI), 0.0, 1.0, 2.2)
	Miscare.pas(t, _model, "rotation:x", 0.0, 2.2)
	t.tween_property(_model, "position:y", 0.0, 2.2)
	Miscare.pas(t, brat, "rotation", Vector3.ZERO, 1.6)
	await t.finished
	_culcata = false
	# se clatină puțin, încă amețită
	var clatina := create_tween()
	for c in [[0.08, 0.4], [-0.05, 0.45], [0.0, 0.45]]:
		Miscare.pas(clatina, _model, "rotation:z", c[0], c[1])
	await clatina.finished
	distanta_privire = _privire_normala
	var jucator := _jucator()
	if jucator:
		await intoarce_spre(jucator).finished
