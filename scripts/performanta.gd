class_name Performanta
extends RefCounted
## Ce ține jocul fluid (owner 23.12: „cam laghează”). Procesorul era liber; greu era ce se desena.
##  - `regleaza(scena)`, chemată de jucator.gd în fiecare scenă: umbra soarelui / lunii în 2 treceri, nu 4, și doar până
##    la `UMBRA_PANA_LA` m (mai departe e ceață); obiectele mici nu se mai desenează de la distanța la care ar avea sub
##    ~2 pixeli (jocul e la 480×270).
##  - `pe_bucati(...)`: multe plante ca MultiMesh, tăiate în pătrate, ca să se deseneze doar cele din fața ta (un singur
##    MultiMesh cât toată pădurea se desena întreg, oriunde te uitai).

const UMBRA_PANA_LA := 50.0
## De câte ori mărimea lui (m) se vede un obiect; cel puțin `MIN_VIZIBIL` m. Cele peste `MARE` m se văd mereu.
const VIZIBIL := 90.0
const MIN_VIZIBIL := 15.0
const MARE := 1.2


static func regleaza(jucator: Node) -> void:
	if not jucator.is_inside_tree() or jucator.get_tree().current_scene == null:
		return
	var scena := jucator.get_tree().current_scene
	for l: DirectionalLight3D in scena.find_children("*", "DirectionalLight3D", true, false):
		l.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
		l.directional_shadow_max_distance = minf(l.directional_shadow_max_distance, UMBRA_PANA_LA)
	for m: MeshInstance3D in scena.find_children("*", "MeshInstance3D", true, false):
		if m.mesh == null or m.visibility_range_end > 0.0 or jucator.is_ancestor_of(m):
			continue
		var cat := (m.global_basis.get_scale().abs() * m.get_aabb().size).length()
		if cat < MARE:
			m.visibility_range_end = maxf(cat * VIZIBIL, MIN_VIZIBIL)


## Pune `transformari` (față de `parinte`) ca MultiMesh-uri de `latura` m. `de_la` / `pana_la` = între ce distanțe se văd
## (0 = mereu), pentru variante cu mai puține detalii.
static func pe_bucati(parinte: Node3D, mesh: Mesh, transformari: Array, material: Material, latura: float, umbre: bool,
		de_la := 0.0, pana_la := 0.0) -> void:
	var bucati := {}
	for t: Transform3D in transformari:
		var cheie := Vector2i(floori(t.origin.x / latura), floori(t.origin.z / latura))
		if not bucati.has(cheie):
			bucati[cheie] = []
		bucati[cheie].append(t)
	for cheie: Vector2i in bucati:
		var lista: Array = bucati[cheie]
		var centru := Vector3((cheie.x + 0.5) * latura, (lista[0] as Transform3D).origin.y, (cheie.y + 0.5) * latura)
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = mesh
		mm.instance_count = lista.size()
		for i in lista.size():
			var t: Transform3D = lista[i]
			t.origin -= centru
			mm.set_instance_transform(i, t)
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.material_override = material
		if not umbre:
			mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mmi.visibility_range_begin = de_la
		mmi.visibility_range_end = pana_la
		parinte.add_child(mmi)
		mmi.position = centru
