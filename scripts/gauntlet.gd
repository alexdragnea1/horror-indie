class_name Gauntlet
extends ArmaAlba
## Gauntlet-ul (felia portocalie a roții din pivnița lui Jean, owner 16.11): o mănușă de fier pe pumnul drept, cu
## țepi și o rună care arde. Click = combo de trei pumni grei (ArmaAlba): direct, croșeu, upercut. Atinge ce e la
## `bataie` metri: bossii iau `LuptaBoss.damage_gauntlet` (350) pe lovitură (`lovit_de("gauntlet")`), restul (oameni,
## vrăjitoare, obiecte) primesc `impuscat`, ca de la un glonț; cadavrele zboară; în perete sar scântei portocalii.
## Runa se aprinde la fiecare pumn. R (și când îl scoți) = strângi pumnul în fața ochilor și runa se încinge.

const ID := "gauntlet"
const NUME := "Gauntlet"
const PORTOCALIU := Color(1.0, 0.55, 0.2)

const DIRECT := {
	"gata": 0.6, "combo": 0.55,
	"chei": [
		[0.11, Vector3(0.05, -0.04, 0.15), Vector3(0.12, 0.12, -0.35), "out"],
		[0.17, Vector3(-0.1, 0.07, -0.34), Vector3(0.16, 0.12, 0.15), "in"],
		[0.26, Vector3(-0.105, 0.075, -0.38), Vector3(0.17, 0.13, 0.25), "out"],
		[0.56, Vector3.ZERO, Vector3.ZERO, "inout"],
	],
	"sunet": [0.05, 0], "urma": [0.11, 0.18], "loveste": 0.17, "camera": [0.12, 0.0, 6.0],
}
const CROSEU := {
	"gata": 0.6, "combo": 0.55,
	"chei": [
		[0.12, Vector3(0.16, 0.05, 0.08), Vector3(0.0, -0.55, -0.5), "out"],
		[0.165, Vector3(-0.02, 0.09, -0.24), Vector3(-0.1, 0.25, -0.9), "in"],
		[0.205, Vector3(-0.26, 0.09, -0.26), Vector3(-0.1, 0.95, -1.0), "lin"],
		[0.3, Vector3(-0.35, 0.06, -0.18), Vector3(-0.1, 1.2, -1.0), "out"],
		[0.6, Vector3.ZERO, Vector3.ZERO, "inout"],
	],
	"sunet": [0.05, 0], "urma": [0.12, 0.28], "loveste": 0.175, "camera": [0.13, -0.06, 5.0],
}
const UPERCUT := {
	"gata": 0.6, "combo": 0.55,
	"chei": [
		[0.13, Vector3(-0.05, -0.17, 0.05), Vector3(-0.45, 0.0, 0.1), "out"],
		[0.175, Vector3(-0.14, 0.02, -0.28), Vector3(0.25, -0.1, 0.2), "in"],
		[0.215, Vector3(-0.15, 0.2, -0.24), Vector3(0.95, -0.12, 0.2), "lin"],
		[0.32, Vector3(-0.15, 0.27, -0.17), Vector3(1.15, -0.12, 0.2), "out"],
		[0.62, Vector3.ZERO, Vector3.ZERO, "inout"],
	],
	"sunet": [0.06, 0], "urma": [0.13, 0.3], "loveste": 0.185, "camera": [0.14, 0.03, 8.0],
}

var _runa: GeometryInstance3D
var _lumina_runa: OmniLight3D


func _init() -> void:
	id = ID
	scena = preload("res://models/gauntlet.glb")
	pozitie = Vector3(0.17, -0.15, -0.36)
	rotatie = Vector3(0.18, 0.3, 0.1)
	pozitie_jos = Vector3(0.24, -0.62, -0.2)
	bataie = 1.8
	impuls = 25.0
	hit_stop = 0.065
	omega = 20.0
	inaltime_gest = 0.7
	lovituri = [DIRECT, CROSEU, UPERCUT]
	# sunete grave, doar fizice (owner 16.11: „mai deep, nu așa de magie”): tools/sunete.sh, secțiunea gauntlet
	sunete_atac = [preload("res://sunete/gauntlet_aer.ogg")]
	sunet_carne = preload("res://sunete/gauntlet_lovit.ogg")
	sunet_perete = preload("res://sunete/gauntlet_perete.ogg")
	volum_atac = -2.0
	culoare_scantei = Color(1.0, 0.6, 0.25)
	lama_de_la = Vector3(-0.05, 0, -0.06)
	lama_la = Vector3(0.05, 0.02, -0.07)
	culoare_urma = PORTOCALIU
	culoare_urma_alb = Color(1.0, 0.85, 0.6)
	urma_tarie = 0.55


func _pregateste() -> void:
	super()
	_runa = _model.find_child("Runa", true, false) as GeometryInstance3D
	_lumina_runa = OmniLight3D.new()
	_lumina_runa.light_color = PORTOCALIU
	_lumina_runa.light_energy = 0.0
	_lumina_runa.omni_range = 2.5
	_lumina_runa.light_volumetric_fog_energy = 0.0
	_lumina_runa.position = Vector3(0, 0.12, -0.05)
	_model.add_child(_lumina_runa)


func _actualizeaza(delta: float) -> void:
	super(delta)
	# runa arde și pulsează încet; la pumn (și cât strângi pumnul) se încinge
	if _runa:
		_runa.set_instance_shader_parameter("stralucire", 2.2 + 0.6 * sin(_timp * 3.1) + 5.0 * _aprins)
	_lumina_runa.light_energy = 2.0 * _aprins if visible else 0.0


func _impact(punct: Vector3, normala: Vector3, viu: bool) -> void:
	super(punct, normala, viu)
	_aprins = 1.0
	if viu:
		_scantei(punct, normala, 16, culoare_scantei)
	_lovitura_capului(0.05, 0.012)
	Zguduire.porneste(_camera, 0.018, 0.25)


## Pumnul ridicat în fața ochilor, strâns de două ori: metalul scârțâie, runa se încinge.
func _strange_pumnul(t: Tween) -> void:
	_poza(t, Vector3(-0.1, 0.07, 0.0), Vector3(0.75, 0.25, -0.35), 0.2)
	for k in 2:
		t.tween_callback(func() -> void:
			_aprins = 1.0
			_suna(SUNET_PRINS, -1.0, 0.6 + 0.12 * k)
			_izbeste(Vector3(0, 0.35, 0.3), Vector3(2.0, 0, 6.0 if k == 0 else -6.0)))
		t.tween_interval(0.15 if k == 0 else 0.28)


func _scoate() -> void:
	var t := _gest_nou()
	g_poz = Vector3(-0.05, -0.1, 0.05)
	_strange_pumnul(t)
	_poza(t, Vector3.ZERO, Vector3.ZERO, 0.22)


func _tasta_r() -> void:
	var t := _gest_nou()
	_strange_pumnul(t)
	# doi pumni scurți în aer, ca la încălzire
	for k in 2:
		t.tween_callback(_suna.bind(sunete_atac[0], -7.0, 1.2))
		_poza(t, Vector3(-0.1 - 0.05 * k, 0.07, -0.2), Vector3(0.12, 0.1, 0.1), 0.07)
		_poza(t, Vector3(-0.03, 0.02, 0.04), Vector3(0.1, 0.0, -0.15), 0.12)
	_poza(t, Vector3.ZERO, Vector3.ZERO, 0.2)
