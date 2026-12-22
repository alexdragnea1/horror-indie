class_name Miscare
extends RefCounted
## Trusa de animație a personajelor (toate sunt bucăți rigide mișcate din cod, fără schelet). Regula: nimic nu sare. O mișcare
## pornește din poziția ȘI viteza în care e bucata acum, și se oprește lin.
##  - `du(nod, "rotation", la, durata, fel)`: duce o proprietate Vector3 (sau o axă, "rotation:x") la o valoare. Dacă o mișcare
##    nouă o întrerupe pe cea veche, preia și viteza ei (traiectorie „minimum jerk”). Întoarce un Tween, deci merge cu `await`.
##    `pas(tween, ...)` = același lucru, ca pas într-un tween care există deja.
##  - `Arc` / `ArcV`: arcuri amortizate, pentru ce urmărește ceva în fiecare cadru (capul după jucător); stabile la orice delta.
##  - `Topire`: când codul trece dintr-o poză în alta (stă → fuge), diferența se topește în câteva zecimi, fără salt.
##  - `leagan`: zgomot moale pentru viață (greutatea de pe un picior pe altul), diferit la fiecare om.
##  - `Mers`: pașii legați de viteza reală (tălpile nu patinează), cu bazinul la înălțimea piciorului de sprijin.
## `strat(nod, rotatie)` adună o rotație mică (respirație, inerție) peste ce face `du`, fără să se calce pe picioare.

## Cum ajunge la țintă: NETED = pleacă și se oprește lin; ARC = trece puțin peste (6%) și revine, ca un braț adevărat;
## LOVITURA = accelerează până la capăt (aruncă, lovește).
enum { NETED, ARC, LOVITURA }


## 0..1 → 0..1, cu viteza și accelerația zero la capete.
static func neted(s: float) -> float:
	s = clampf(s, 0.0, 1.0)
	return s * s * s * (s * (s * 6.0 - 15.0) + 10.0)


static func _curba(fel: int, s: float) -> float:
	match fel:
		ARC:
			# urcă lin până la 1,06 (în 60% din timp), apoi se așază la 1
			const VARF := 0.6
			if s < VARF:
				return 1.06 * neted(s / VARF)
			return 1.06 - 0.06 * neted((s - VARF) / (1.0 - VARF))
		LOVITURA:
			return s * s * (1.6 - 0.6 * s)
	return neted(s)


## Starea unei proprietăți Vector3 mișcate cu `du`: valoarea fără strat, viteza (pe secundă), a cui e fiecare axă.
class Canal:
	var nod: Node3D
	var prop: StringName
	var x := Vector3.ZERO
	var v := Vector3.ZERO
	var strat := Vector3.ZERO
	var scris := Vector3.INF
	var al_cui := [0, 0, 0]
	var cadru := 0

	func citeste() -> void:
		var acum: Vector3 = nod.get(prop)
		if not acum.is_equal_approx(scris):
			# a scris-o altcineva direct: de acolo pornim
			x = acum - (strat if scris != Vector3.INF else Vector3.ZERO)
			v = Vector3.ZERO
		elif Engine.get_process_frames() - cadru > 2:
			v = Vector3.ZERO

	func scrie() -> void:
		nod.set(prop, x + strat)
		scris = nod.get(prop)


static var _urmatorul := 1


static func canal(nod: Node3D, prop: StringName) -> Canal:
	var cheie := StringName("misc_" + prop)
	if nod.has_meta(cheie):
		return nod.get_meta(cheie)
	var c := Canal.new()
	c.nod = nod
	c.prop = prop
	c.x = nod.get(prop)
	c.scris = c.x
	nod.set_meta(cheie, c)
	return c


static func du(nod: Node3D, ce: String, la: Variant, durata: float, fel := NETED) -> Tween:
	var t := nod.create_tween()
	pas(t, nod, ce, la, durata, fel)
	return t


## Pasul se leagă de valoarea și viteza din clipa în care începe el (nu când e creat).
static func pas(t: Tween, nod: Node3D, ce: String, la: Variant, durata: float, fel := NETED) -> MethodTweener:
	var bucati := ce.split(":")
	var c := canal(nod, bucati[0])
	var axe := [0, 1, 2]
	var tinta := Vector3.ZERO
	if bucati.size() > 1:
		axe = ["xyz".find(bucati[1])]
		tinta[axe[0]] = la
	else:
		tinta = la
	var s := {"id": 0, "x0": Vector3.ZERO, "v0": Vector3.ZERO, "u": 0.0}
	durata = maxf(durata, 0.001)
	return t.tween_method(func(u: float) -> void:
		if not is_instance_valid(c.nod):
			return
		if s.id == 0:
			c.citeste()
			s.id = _urmatorul
			_urmatorul += 1
			s.x0 = c.x
			s.v0 = c.v
			for a in axe:
				c.al_cui[a] = s.id
		elif not (c.nod.get(c.prop) as Vector3).is_equal_approx(c.scris):
			c.citeste()
		var h := _curba(fel, u)
		var hv := u * (1.0 + u * u * (-6.0 + u * (8.0 - 3.0 * u))) * durata
		var trecut: float = (u - s.u) * durata
		for a in axe:
			if c.al_cui[a] != s.id:
				continue
			var nou: float = s.x0[a] + (tinta[a] - s.x0[a]) * h + s.v0[a] * hv
			if trecut > 0.0001:
				c.v[a] = (nou - c.x[a]) / trecut if u < 1.0 or fel == LOVITURA else 0.0
			c.x[a] = nou
		s.u = u
		c.cadru = Engine.get_process_frames()
		c.scrie(), 0.0, 1.0, durata)


## Pune valoarea pe loc (poza de pornire), fără drum.
static func pune(nod: Node3D, prop: StringName, val: Vector3) -> void:
	var c := canal(nod, prop)
	c.al_cui = [0, 0, 0]
	c.x = val
	c.v = Vector3.ZERO
	c.scrie()


## Adună `rot` (radiani, mic) peste rotația ținută de `du`. Se cheamă în fiecare cadru.
static func strat(nod: Node3D, rot: Vector3) -> void:
	var c := canal(nod, &"rotation")
	if not (nod.rotation as Vector3).is_equal_approx(c.scris):
		c.citeste()
	c.strat = rot
	c.scrie()


## Zgomot moale -1..1 (sinusuri care nu se repetă vizibil); `saminta` = alt om, altă axă.
static func leagan(t: float, saminta: float) -> float:
	return sin(t * 0.73 + saminta * 5.1) * 0.5 + sin(t * 1.19 + saminta * 9.7) * 0.3 + sin(t * 0.41 + saminta * 3.3) * 0.2


## Cât se întinde un braț din două oase spre ceva aflat la `d`: aproape de limită (`maxim`) se întinde tot mai greu, deci cotul nu
## se îndreaptă dintr-odată (la limita tare, viteza lui ar fi infinită).
static func intins(d: float, maxim: float) -> float:
	var moale := maxim * 0.12
	var de_la := maxim - moale
	return d if d <= de_la else de_la + moale * (1.0 - exp(-(d - de_la) / moale))


## Axa de îndoire a cotului, dusă din `veche` spre `noua` cu pasul `k` (0..1), pe drumul scurt din jurul brațului (`dir`):
## cotul se rotește în jurul liniei umăr–mână, nu se răstoarnă, nici când cele două axe sunt opuse.
static func axa_lina(veche: Vector3, noua: Vector3, dir: Vector3, k: float) -> Vector3:
	var a := veche - dir * veche.dot(dir)
	var b := noua - dir * noua.dot(dir)
	if a.length() < 0.05 or b.length() < 0.001:
		return noua.normalized() if b.length() >= 0.001 else veche
	a = a.normalized()
	b = b.normalized()
	return a.rotated(dir, a.signed_angle_to(b, dir) * k).normalized()


## Arc amortizat critic (`amortizare` = 1: ajunge fără să treacă; sub 1 trece puțin peste). `omega` = cât de iute (rad/s).
class Arc:
	var x := 0.0
	var v := 0.0
	var _impuls := 0.0

	## O lovitură: îl duce la `cat` și revine. Intră în ~50 ms (3 cadre), nu într-unul singur.
	func loveste(cat: float, omega: float) -> void:
		_impuls = cat * omega * exp(1.0) * 1.25

	func _init(start := 0.0) -> void:
		x = start

	func spre(tinta: float, delta: float, omega: float, amortizare := 1.0) -> float:
		if _impuls != 0.0:
			var acum := _impuls * (1.0 - exp(-delta / 0.03))
			v += acum
			_impuls = _impuls - acum if absf(_impuls) > 0.001 else 0.0
		var r := _pas(Vector2(x - tinta, v), delta, omega, amortizare)
		x = r.x + tinta
		v = r.y
		return x

	## Ca `spre`, dar pentru unghiuri: o ia pe drumul scurt.
	func spre_unghi(tinta: float, delta: float, omega: float, amortizare := 1.0) -> float:
		return spre(x + angle_difference(x, tinta), delta, omega, amortizare)

	## Soluția exactă a arcului (nu o aproximare), deci nu tremură și nu explodează la cadre lungi.
	static func _pas(s: Vector2, dt: float, w: float, z: float) -> Vector2:
		if z >= 0.999:
			var j := (s.y + s.x * w) * dt
			var e := exp(-w * dt)
			return Vector2((s.x + j) * e, (s.y - j * w) * e)
		var wd := w * sqrt(1.0 - z * z)
		var ez := exp(-z * w * dt)
		var b := (s.y + z * w * s.x) / wd
		var co := cos(wd * dt)
		var si := sin(wd * dt)
		return Vector2(ez * (s.x * co + b * si), ez * (s.y * co - (z * w * b + wd * s.x) * si))


class ArcV:
	var x := Vector3.ZERO
	var v := Vector3.ZERO
	var _impuls := Vector3.ZERO

	func loveste(cat: Vector3, omega: float) -> void:
		_impuls = cat * omega * exp(1.0) * 1.25

	func _init(start := Vector3.ZERO) -> void:
		x = start

	func spre(tinta: Vector3, delta: float, omega: float, amortizare := 1.0) -> Vector3:
		if _impuls != Vector3.ZERO:
			var acum := _impuls * (1.0 - exp(-delta / 0.03))
			v += acum
			_impuls = _impuls - acum if _impuls.length() > 0.001 else Vector3.ZERO
		for a in 3:
			var r := Arc._pas(Vector2(x[a] - tinta[a], v[a]), delta, omega, amortizare)
			x[a] = r.x + tinta[a]
			v[a] = r.y
		return x


## Trecerea fără salt între două feluri de a poza corpul. `porneste(bucăți)` ține minte cum stau acum; după ce codul scrie poza
## nouă, `aplica(delta)` adaugă diferența, care se stinge în `durata`.
class Topire:
	var _bucati: Array[Node3D] = []
	var _vechi: Array[Transform3D] = []
	var _dif_q: Array[Quaternion] = []
	var _dif_p: Array[Vector3] = []
	var _t := 1.0
	var _durata := 0.3
	var _proaspat := false

	func porneste(bucati: Array, durata := 0.3) -> void:
		_bucati.assign(bucati.filter(func(b: Variant) -> bool: return b != null))
		_vechi.clear()
		for b in _bucati:
			_vechi.append(b.transform)
		_t = 0.0
		_durata = durata
		_proaspat = true

	func activa() -> bool:
		return _t < 1.0

	func aplica(delta: float) -> void:
		if _t >= 1.0:
			return
		if _proaspat:
			_proaspat = false
			_dif_q.clear()
			_dif_p.clear()
			for i in _bucati.size():
				var b := _bucati[i]
				var q := b.quaternion
				var d := _vechi[i].basis.get_rotation_quaternion() * q.inverse()
				_dif_q.append(-d if d.w < 0.0 else d)
				_dif_p.append(_vechi[i].origin - b.position)
		else:
			_t = minf(_t + delta / _durata, 1.0)
		var cat := 1.0 - Miscare.neted(_t)
		for i in _bucati.size():
			var b := _bucati[i]
			if is_instance_valid(b):
				b.quaternion = Quaternion.IDENTITY.slerp(_dif_q[i], cat) * b.quaternion
				b.position += _dif_p[i] * cat


## Pașii: `inainteaza(viteza, delta)` mută faza cât s-a mers cu adevărat; `pas_nou` e true în cadrul în care calcă un picior.
## Picioare din două bucăți: `coapsa(i)` / `gamba(i)`; dintr-una: `picior(i)`. i = 0 stânga, 1 dreapta. Unghiurile sunt pe X
## (minus = în față). `bazin()` = cât coboară bazinul, ca talpa de sprijin să rămână pe pământ.
class Mers:
	var faza := 0.0
	var lungime := 0.8
	## Cât de mare e pasul (radiani în față și în spate) și cât se îndoaie genunchiul în aer.
	var pas := 0.42
	var genunchi := 0.9
	## 0 = stă, 1 = merge (crește și scade lin).
	var cat := 0.0
	var pas_nou := false
	var _nr := 0

	func _init(lungime_picior := 0.8, unghi_pas := 0.42, indoire := 0.9) -> void:
		lungime = lungime_picior
		pas = unghi_pas
		genunchi = indoire

	func inainteaza(viteza: float, delta: float) -> void:
		cat = lerpf(cat, clampf(viteza / 0.5, 0.0, 1.0), 1.0 - exp(-delta * 9.0))
		# un ciclu (doi pași) acoperă de patru ori sin(pas) * lungimea piciorului
		faza += viteza * delta / (4.0 * sin(pas) * lungime) * TAU
		var nr := int(floor(faza / PI))
		pas_nou = nr != _nr and cat > 0.3
		_nr = nr

	func _f(i: int) -> float:
		return faza + (0.0 if i == 0 else PI)

	func picior(i: int) -> float:
		return -sin(_f(i)) * pas * cat

	func coapsa(i: int) -> float:
		# în aer (cos > 0: piciorul vine în față) coapsa urcă puțin mai mult
		return (-sin(_f(i)) * pas - maxf(cos(_f(i)), 0.0) * genunchi * 0.32) * cat

	func gamba(i: int) -> float:
		var aer := maxf(cos(_f(i)), 0.0)
		return (aer * aer * genunchi + 0.06) * cat

	func bazin() -> float:
		# piciorul de sprijin e cel care merge în spate
		var i := 0 if cos(_f(0)) <= 0.0 else 1
		return -(1.0 - cos(sin(_f(i)) * pas * cat)) * lungime


## Curba ca funcție, pentru `set_custom_interpolator` (proprietăți care nu sunt Vector3).
static func curba(fel := NETED) -> Callable:
	return func(s: float) -> float: return _curba(fel, s)


## Un drum cu opriri ([unde, durată, fel], ...), fără Tween: `porneste` îl schimbă din mers și pleacă din poziția și viteza de
## acum. Se cheamă `spre(delta)` în fiecare cadru. Pentru un singur număr se folosește `x.x` (`unu` face pasul mai scurt de scris).
class Drum:
	var x := Vector3.ZERO
	var v := Vector3.ZERO
	var _pasi: Array = []
	var _t := 0.0
	var _x0 := Vector3.ZERO
	var _v0 := Vector3.ZERO

	func _init(start := Vector3.ZERO) -> void:
		x = start

	func porneste(pasi: Array) -> void:
		_pasi = pasi.duplicate()
		_t = 0.0
		_x0 = x
		_v0 = v

	## Pentru un număr: [valoare, durată, fel].
	func unu(pasi: Array) -> void:
		var p := []
		for q in pasi:
			p.append([Vector3(q[0], 0.0, 0.0)] + (q as Array).slice(1))
		porneste(p)

	func merge() -> bool:
		return not _pasi.is_empty()

	func opreste() -> void:
		_pasi.clear()

	func spre(delta: float) -> Vector3:
		if _pasi.is_empty():
			v = v.lerp(Vector3.ZERO, 1.0 - exp(-delta * 20.0))
			return x
		if delta <= 0.0:
			return x
		var inainte := x
		_t += delta
		while not _pasi.is_empty() and _t >= float(_pasi[0][1]):
			var gata: Array = _pasi.pop_front()
			_t -= float(gata[1])
			x = gata[0]
			# o lovitură ajunge la capăt cu viteză; restul se opresc
			_v0 = (x - _x0) * 1.4 / maxf(float(gata[1]), 0.01) if gata.size() > 2 and gata[2] == LOVITURA else Vector3.ZERO
			_x0 = x
		if not _pasi.is_empty():
			var p: Array = _pasi[0]
			var u := _t / maxf(float(p[1]), 0.001)
			var hv := u * (1.0 + u * u * (-6.0 + u * (8.0 - 3.0 * u))) * float(p[1])
			var s := Miscare._curba(p[2] if p.size() > 2 else NETED, u)
			x = _x0 + ((p[0] as Vector3) - _x0) * s + _v0 * hv
			# al patrulea: cât ocolește la mijlocul drumului (o mână trece pe lângă umăr, nu prin el)
			if p.size() > 3:
				var c := clampf(s, 0.0, 1.0)
				x += (p[3] as Vector3) * 16.0 * c * c * (1.0 - c) * (1.0 - c)
		v = (x - inainte) / delta
		return x
