class_name CampuriSat
extends Node3D
## Lanurile din jurul satului primăriei (primarie.tscn, owner 17.11: „lanuri de porumb sau de floarea-soarelui să nu
## fie total gol”): fiecare dreptunghi din `lanuri` (x/z, în coordonatele lumii) se umple cu rânduri de `tipuri[i]`
## („porumb” / „floare”), modelele din tools/blender/sat_campuri.py. Rândurile merg pe X, plantele sunt puțin mișcate,
## rotite, mai mari / mai mici, din loc în loc lipsește una. Florile-soarelui se uită toate spre `spre` (satul), ca să
## le vezi fața. Totul e MultiMesh, pe bucăți de `BUCATA` m, în trei variante după distanță (`TREPTE`: modelul întreg, `_mediu`,
## `_departe`; owner 23.12, „cam laghează”: erau 11 milioane de triunghiuri), iar dincolo de ultima, în ceață, nimic.
## Fără coliziune: sunt dincolo de zidurile invizibile.

const MODELE := {
	"porumb": [preload("res://models/porumb.glb"), preload("res://models/porumb_mediu.glb"), preload("res://models/porumb_departe.glb")],
	"floare": [preload("res://models/floarea_soarelui.glb"), preload("res://models/floarea_soarelui_mediu.glb"),
		preload("res://models/floarea_soarelui_departe.glb")],
}
## Până la câți metri (de mijlocul bucății) se vede fiecare variantă.
const TREPTE := [16.0, 40.0, 85.0]
const MATERIAL := preload("res://shaders/material_model.tres")
## Distanța dintre rânduri și dintre plante pe rând (m).
const RANDURI := {"porumb": 1.0, "floare": 0.9}
const PE_RAND := {"porumb": 0.55, "floare": 0.6}
const BUCATA := 12.0

@export var lanuri: Array[Rect2] = []
@export var tipuri: PackedStringArray = []
## Spre ce punct (x, z) își întorc florile capul.
@export var spre := Vector2(0.0, 0.0)
@export var saminta := 3


func _ready() -> void:
	var r := RandomNumberGenerator.new()
	r.seed = saminta
	var plante := {}  # tip -> Array[Transform3D] (în coordonatele lumii)
	for i in lanuri.size():
		var lan := lanuri[i]
		var tip := tipuri[i] if i < tipuri.size() else "porumb"
		var z := lan.position.y + 0.5
		while z < lan.end.y:
			var x := lan.position.x + r.randf_range(0.0, 0.3)
			while x < lan.end.x:
				var px := x + r.randf_range(-0.1, 0.1)
				var pz := z + r.randf_range(-0.12, 0.12)
				x += PE_RAND[tip] * r.randf_range(0.85, 1.15)
				if r.randf() < 0.05:
					continue  # un gol în rând
				var unghi := r.randf_range(0.0, TAU)
				if tip == "floare":
					unghi = atan2(spre.x - px, spre.y - pz) + r.randf_range(-0.35, 0.35)
				var marime := r.randf_range(0.85, 1.15)
				var baza := Basis(Vector3.UP, unghi) * Basis(Vector3.RIGHT, r.randf_range(-0.06, 0.06)) \
					* Basis(Vector3.FORWARD, r.randf_range(-0.06, 0.06))
				baza = baza.scaled(Vector3(marime, marime * r.randf_range(0.9, 1.12), marime))
				if not plante.has(tip):
					plante[tip] = []
				plante[tip].append(Transform3D(baza, Vector3(px, 0.0, pz)))
			z += RANDURI[tip]
	for tip: String in plante:
		for k in TREPTE.size():
			Performanta.pe_bucati(self, _plasa(MODELE[tip][k]), plante[tip], MATERIAL, BUCATA, false, TREPTE[k - 1] if k > 0 else 0.0, TREPTE[k])


## Plasa din modelul .glb (un singur obiect lipit în Blender).
func _plasa(scena: PackedScene) -> Mesh:
	var nod := scena.instantiate()
	var mi := nod.find_children("*", "MeshInstance3D", true, false)
	var plasa: Mesh = (mi[0] as MeshInstance3D).mesh if not mi.is_empty() else null
	nod.free()
	return plasa
