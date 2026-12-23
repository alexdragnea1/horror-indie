class_name JackpotPacanea
extends Control
## Jackpot-ul de la păcănea (owner 24.12: „o animație super crazy”), peste tot ecranul, pornit de UIPacanea după ce s-au
## oprit cei 15 șeptari. Pe rând: fulgerul auriu, șeptarii țâșnesc din role și se învârt cu dâre de foc, literele JACKPOT
## cad una câte una (fiecare zguduie ecranul), „x50” trântit peste ele, suma care se numără, monede care plouă și umplu
## partea de jos a ecranului, apoi explozia de la final. Space / click: întâi sare la suma întreagă, apoi o iei.
## Banii sunt deja ai tăi (Jetoane) înainte să înceapă: aici doar se arată.
##   var j := JackpotPacanea.new(); j.suma = 2500; j.celule = [...]; add_child(j); await j.gata
##
## Tot ce se vede e o listă de comenzi (`_comenzi`), pe care `_draw` o desenează: poligoane și texturi pixel art.
## **Lumina: cel mult o sclipire la ~0,5 s și niciuna de tot ecranul în afară de cele două fulgere** (epilepsie).

signal gata
## Literele / x50 / finalul au izbit ecranul: aparatul din 3D zguduie camera și aruncă monede (PacaneaJoc).
signal izbitura(tare: float)

const ECRAN := Vector2(480, 270)
const AUR := Color("f2c14e")
const AUR_INCHIS := Color("a5662c")
const LUMINA := Color("fff1b8")
const FOC := Color("e8622c")
const ROSU := Color("a32a2a")
const NEGRU := Color("1c1418")

const T_LITERE := 0.95
const PAS_LITERE := 0.17
const T_X50 := 2.45
const T_NUMARA := 3.0
const T_FINAL := 5.6
const T_SINGUR := 14.0

const LITERE := {
	"J": ["..#####", "...###.", "...###.", "...###.", "...###.", "##.###.", "##.###.", "######.", ".####.."],
	"A": ["..###..", ".#####.", "###.###", "##...##", "##...##", "#######", "#######", "##...##", "##...##"],
	"C": [".#####.", "#######", "###..##", "##.....", "##.....", "##.....", "###..##", "#######", ".#####."],
	"K": ["##...##", "##..###", "##.###.", "#####..", "####...", "#####..", "##.###.", "##..###", "##...##"],
	"P": ["######.", "#######", "##...##", "##...##", "#######", "######.", "##.....", "##.....", "##....."],
	"O": [".#####.", "#######", "###.###", "##...##", "##...##", "##...##", "###.###", "#######", ".#####."],
	"T": ["#######", "#######", "..###..", "..###..", "..###..", "..###..", "..###..", "..###..", "..###.."],
	"x": [".......", ".......", "##...##", "###.###", ".#####.", "..###..", ".#####.", "###.###", "##...##"],
	"$": ["...#...", ".######", "###.#..", "###.#..", ".#####.", "..#.###", "..#.###", "######.", "...#..."],
	"0": [".#####.", "#######", "##...##", "##..###", "##.####", "####.##", "###..##", "#######", ".#####."],
	"1": ["..###..", ".####..", "#####..", "..###..", "..###..", "..###..", "..###..", "#######", "#######"],
	"2": [".#####.", "#######", "##...##", "....###", "..####.", ".####..", "###....", "#######", "#######"],
	"3": ["######.", "#######", "....###", "..####.", "..####.", "....###", "....###", "#######", "######."],
	"4": ["...###.", "..####.", ".##.##.", "##..##.", "#######", "#######", "....##.", "....##.", "....##."],
	"5": ["#######", "#######", "##.....", "######.", "#######", "....###", "##..###", "#######", ".#####."],
	"6": ["..####.", ".#####.", "###....", "######.", "#######", "##...##", "##...##", "#######", ".#####."],
	"7": ["#######", "#######", "....###", "...###.", "...###.", "..###..", "..###..", ".###...", ".###..."],
	"8": [".#####.", "#######", "##...##", ".#####.", ".#####.", "##...##", "##...##", "#######", ".#####."],
	"9": [".#####.", "#######", "##...##", "##...##", "#######", ".######", "....###", ".#####.", ".####.."],
	".": [".......", ".......", ".......", ".......", ".......", ".......", ".......", "..##...", "..##..."],
}
const MONEDA := ["..aaaa..", ".allaaA.", "alaAAaaA", "alAaaaaA", "alAaaaaA", "alaAAaaA", ".aaaaaA.", "..AAAA.."]
const LAT_COLOANA := 8.0
const GRAMADA_MAX := 74.0
const MONEDE_JOS := 460

## Sunetele (tools/sunet_jackpot.py, owner 24.12: „mai șmechere, mai deep”): câte unul pentru fiecare moment, nu o bandă
## întreagă, ca să rămână legate de imagine și când sari cu Space. Pe canalul Interfata (au deja ecoul lor de sală).
const SUNET_LOVITURA := preload("res://sunete/jackpot_lovitura.ogg")
const SUNET_LITERA := preload("res://sunete/jackpot_litera.ogg")
const SUNET_X50 := preload("res://sunete/jackpot_x50.ogg")
const SUNET_NUMARARE := preload("res://sunete/jackpot_numarare.ogg")  # exact cât numără: T_FINAL - T_NUMARA
const SUNET_FINAL := preload("res://sunete/jackpot_final.ogg")
const SUNET_MONEDE := preload("res://sunete/jackpot_monede.ogg")  # buclă; urcă odată cu ploaia
const SUNET_IAU := preload("res://sunete/jackpot_iau.ogg")
## Literele urcă pe treptele gamei (Re major), de jos.
const NOTE_LITERE := [0.749, 0.841, 0.944, 1.0, 1.122, 1.26, 1.335]

var suma := 0
## De unde pleacă fiecare șeptar (mijlocul celulei lui, pe ecran).
var celule: Array[Vector2] = []

static var _texturi := {}

var _t := 0.0
var _aratat := 0
var _pas_litera := 0
var _a_batut_x50 := false
var _a_explodat := false
var _pleaca := -1.0
var _cutremur := 0.0
var _pana_la_artificii := 0.0
var _de_nascut := 0.0
var _monede: Array = []     # [poz, viteza, rotire, viteza rotirii, marime]
var _jos: Array = []        # [poz, latime]: cele căzute
var _inaltimi := PackedFloat32Array()
var _scantei: Array = []    # [poz, viteza, viata, viata maxima, culoare, marime]
var _ploaie: AudioStreamPlayer
var _numarare: AudioStreamPlayer


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_inaltimi.resize(int(ECRAN.x / LAT_COLOANA))
	_ploaie = _canal(SUNET_MONEDE, -50.0, true)
	_ploaie.play()
	_numarare = _canal(SUNET_NUMARARE, -6.0)
	Sunet.reda(SUNET_LOVITURA, Sunet.VOLUM_EFECTE - 2.0, 0.0, &"Interfata")
	_izbeste(1.0)
	for c in celule:
		_explozie(c, 5, 110.0)


func _canal(stream: AudioStreamOggVorbis, volum: float, bucla := false) -> AudioStreamPlayer:
	stream.loop = bucla
	var s := AudioStreamPlayer.new()
	s.stream = stream
	s.bus = &"Interfata"
	s.volume_db = Sunet.VOLUM_EFECTE + volum
	add_child(s)
	return s


func _input(event: InputEvent) -> void:
	var apasat: bool = (event is InputEventKey and event.pressed and not event.echo
		and (event as InputEventKey).keycode in [KEY_SPACE, KEY_ENTER, KEY_ESCAPE]) \
		or (event is InputEventMouseButton and event.pressed and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT)
	if not apasat:
		return
	get_viewport().set_input_as_handled()
	if _pleaca >= 0.0 or _t < T_X50 + 0.3:
		return
	if _t < T_FINAL:
		_t = T_FINAL
	elif _t > T_FINAL + 0.6:
		_ia()


func _ia() -> void:
	_pleaca = 0.0
	Sunet.reda(SUNET_IAU, Sunet.VOLUM_EFECTE - 3.0, 0.0, &"Interfata")


func _process(delta: float) -> void:
	delta = minf(delta, 0.05)
	_t += delta
	_cutremur = move_toward(_cutremur, 0.0, delta * 2.2)
	if _pleaca >= 0.0:
		_pleaca += delta
		if _pleaca > 0.9:
			gata.emit()
			queue_free()
			return
	# literele
	while _pas_litera < 7 and _t >= T_LITERE + _pas_litera * PAS_LITERE + 0.12:
		_explozie(_loc_litera(_pas_litera), 10, 150.0)
		Sunet.reda(SUNET_LITERA, Sunet.VOLUM_EFECTE - 7.0 + _pas_litera * 0.4, 0.0, &"Interfata", NOTE_LITERE[_pas_litera])
		_izbeste(0.35)
		_pas_litera += 1
	if not _a_batut_x50 and _t >= T_X50 + 0.14:
		_a_batut_x50 = true
		_explozie(Vector2(240, 146), 60, 260.0)
		Sunet.reda(SUNET_X50, Sunet.VOLUM_EFECTE - 4.0, 0.0, &"Interfata")
		_izbeste(1.0)
	# suma
	var k := clampf((_t - T_NUMARA) / (T_FINAL - T_NUMARA), 0.0, 1.0)
	var nou := int(suma * k * k) if k < 1.0 else suma
	if k > 0.0 and _aratat == 0 and k < 1.0 and not _numarare.playing:
		_numarare.play((_t - T_NUMARA))
	# ploaia de monede urcă încet; se dă la o parte la lovituri și se stinge când iei banii
	var ploaie := -11.0 + 5.0 * smoothstep(T_X50, T_FINAL + 1.0, _t) - 7.0 * _cutremur
	if _t < 1.6:
		ploaie -= (1.6 - _t) * 22.0
	if _pleaca >= 0.0:
		ploaie -= _pleaca * 60.0
	_ploaie.volume_db = Sunet.VOLUM_EFECTE + ploaie
	_aratat = nou
	if not _a_explodat and _t >= T_FINAL:
		_a_explodat = true
		_explozie(Vector2(240, 205), 90, 320.0)
		_numarare.stop()
		Sunet.reda(SUNET_FINAL, Sunet.VOLUM_EFECTE - 2.5, 0.0, &"Interfata")
		_izbeste(1.0)
	if _a_explodat and _pleaca < 0.0:
		_pana_la_artificii -= delta
		if _pana_la_artificii <= 0.0:
			_pana_la_artificii = randf_range(0.3, 0.55)
			_explozie(Vector2(randf_range(40, 440), randf_range(25, 120)), 26, 150.0)
		if _t > T_SINGUR:
			_ia()
	_misca_monede(delta)
	for s: Array in _scantei:
		s[2] -= delta
		s[1] = (s[1] as Vector2) * (1.0 - delta * 1.6) + Vector2(0, 160.0 * delta)
		s[0] = (s[0] as Vector2) + (s[1] as Vector2) * delta
	_scantei = _scantei.filter(func(s: Array) -> bool: return s[2] > 0.0)
	queue_redraw()


func _izbeste(tare: float) -> void:
	_cutremur = maxf(_cutremur, tare)
	izbitura.emit(tare)


func _explozie(unde: Vector2, cate: int, putere: float) -> void:
	for i in cate:
		var v := Vector2.from_angle(randf() * TAU) * putere * randf_range(0.25, 1.0)
		var viata := randf_range(0.35, 0.9)
		_scantei.append([unde, v, viata, viata, [AUR, LUMINA, FOC, ROSU].pick_random(), randf_range(1.5, 3.5)])


## Ploaia: din colțurile de jos țâșnesc, de sus cad; se adună în grămadă, tot mai sus.
func _misca_monede(delta: float) -> void:
	if _t > 0.5 and _pleaca < 0.0:
		_de_nascut += delta * (34.0 if _t < T_X50 else (75.0 if _t < T_FINAL else 110.0))
	while _de_nascut >= 1.0:
		_de_nascut -= 1.0
		if _monede.size() > 170:
			continue
		var p := Vector2(randf_range(0, ECRAN.x), -10)
		var v := Vector2(randf_range(-25, 25), randf_range(20, 120))
		if randf() < 0.4:
			var stanga := randf() < 0.5
			p = Vector2(-6 if stanga else ECRAN.x + 6, ECRAN.y - randf_range(20, 70))
			v = Vector2(randf_range(60, 250) * (1 if stanga else -1), randf_range(-390, -230))
		_monede.append([p, v, randf() * TAU, randf_range(6, 15), randf_range(1.0, 1.6)])
	var raman: Array = []
	for m: Array in _monede:
		m[1] = (m[1] as Vector2) + Vector2(0, 430.0 * delta)
		m[0] = (m[0] as Vector2) + (m[1] as Vector2) * delta
		m[2] += m[3] * delta
		var p: Vector2 = m[0]
		var c := int(p.x / LAT_COLOANA)
		if c < 0 or c >= _inaltimi.size():
			if p.y < ECRAN.y + 20:
				raman.append(m)
			continue
		if (m[1] as Vector2).y > 0.0 and p.y >= ECRAN.y - _inaltimi[c] - 3.0:
			if _inaltimi[c] < GRAMADA_MAX and _jos.size() < MONEDE_JOS:
				# se rostogolește spre coloana mai joasă de lângă ea
				for alta: int in [c - 1, c + 1]:
					if alta >= 0 and alta < _inaltimi.size() and _inaltimi[alta] < _inaltimi[c] - 3.0:
						c = alta
				_jos.append([Vector2((c + randf()) * LAT_COLOANA, ECRAN.y - _inaltimi[c] - 2.0), randf_range(0.35, 1.0), randf() * 0.8 - 0.4])
				_inaltimi[c] += 8.0
			continue
		raman.append(m)
	_monede = raman


# ---------------------------------------------------------------- desenul

func _loc_litera(i: int) -> Vector2:
	return Vector2(240 + (i - 3) * 56, 66)


## Lista a ce se desenează acum: ["poli", puncte, culoare] sau ["tex", textură, mijloc, scară, rotire, culoare].
func _comenzi() -> Array:
	var c: Array = []
	var iese := clampf(_pleaca / 0.9, 0.0, 1.0) if _pleaca >= 0.0 else 0.0
	var tare := 1.0 - iese
	var mijloc := Vector2(240, 125)
	c.append(["poli", PackedVector2Array([Vector2(-20, -20), Vector2(500, -20), Vector2(500, 290), Vector2(-20, 290)]),
		Color(NEGRU, 0.62 * smoothstep(0.0, 0.5, _t) * tare)])
	# razele care se învârt
	var raze := smoothstep(0.15, 0.9, _t) * tare
	if raze > 0.0:
		var bate := 1.0 + 0.06 * sin(_t * TAU * 2.0)
		for strat in 2:
			var cate := 12 if strat == 0 else 7
			for i in cate:
				var u := _t * (0.55 if strat == 0 else -0.8) + i * TAU / cate
				var lat := 0.13 if strat == 0 else 0.1
				var r := 330.0 * raze * bate
				c.append(["poli", PackedVector2Array([mijloc, mijloc + Vector2.from_angle(u - lat) * r, mijloc + Vector2.from_angle(u + lat) * r]),
					Color(AUR if strat == 0 else ROSU, 0.2 if strat == 0 else 0.34)])
	# inelul de șoc de la început și cel de la final
	for t0: float in [0.0, T_X50 + 0.14, T_FINAL]:
		var p := (_t - t0) / 0.7
		if p > 0.0 and p < 1.0:
			var r0 := 340.0 * ease(p, 0.4)
			var gros := 26.0 * (1.0 - p)
			for i in 28:
				var a := Vector2.from_angle(i * TAU / 28)
				var b := Vector2.from_angle((i + 1) * TAU / 28)
				c.append(["poli", PackedVector2Array([mijloc + a * r0, mijloc + b * r0, mijloc + b * (r0 + gros), mijloc + a * (r0 + gros)]),
					Color(LUMINA, 0.6 * (1.0 - p))])
	# șeptarii: din role, pe spirală, apoi orbită în jurul literelor, cu dâre de foc
	var sapte := Carti.simbol("sapte", 2)
	for i in celule.size():
		for urma in range(4, -1, -1):
			var tt := _t - urma * 0.045
			if tt < 0.0:
				continue
			var p := _loc_sapte(i, tt)
			var marime := lerpf(1.0, 1.35 + 0.35 * sin(tt * 3.0 + i), smoothstep(0.0, 0.8, tt)) * (1.0 - urma * 0.13)
			var cul := Color(1.35, 1.25, 1.1, tare) if urma == 0 else Color(1.7, 0.75, 0.3, 0.32 * (1.0 - urma * 0.2) * tare)
			c.append(["tex", sapte, p, Vector2.ONE * marime, sin(tt * 4.0 + i * 1.3) * 0.5 + (1.0 - smoothstep(0.0, 1.0, tt)) * 6.0, cul])
	# monedele
	var moneda := _textura("moneda")
	var jos := iese * iese * 120.0
	for m: Array in _jos:
		c.append(["tex", moneda, (m[0] as Vector2) + Vector2(0, jos), Vector2(1.35, 1.35 * m[1]), m[2], Color(0.86, 0.86, 0.86)])
	for m: Array in _monede:
		c.append(["tex", moneda, (m[0] as Vector2) + Vector2(0, jos), Vector2(maxf(absf(cos(m[2])), 0.15), 1.0) * m[4], 0.25, Color.WHITE])
	# JACKPOT
	for i in 7:
		var p := (_t - T_LITERE - i * PAS_LITERE) / 0.12
		if p <= 0.0:
			continue
		var cade := clampf(p, 0.0, 1.0)
		var dupa := maxf(p - 1.0, 0.0) * 0.12
		var turtita := exp(-dupa * 9.0) * sin(dupa * 34.0) * 0.35
		var val := sin(_t * 5.0 - i * 0.75) * 5.0 * smoothstep(0.5, 1.2, dupa)
		var s := lerpf(17.0, 5.0, cade * cade) * (1.0 + 0.5 * iese)
		var cul := Color.WHITE.lerp(Color(1.5, 1.4, 1.2), maxf(sin(_t * 4.0 - i * 0.6), 0.0) * 0.8)
		cul.a = cade * tare
		c.append(["tex", _textura("JACKPOT"[i]), _loc_litera(i) + Vector2(0, val), Vector2(s * (1.0 + turtita), s * (1.0 - turtita)), sin(_t * 2.6 + i) * 0.05, cul])
	# x50
	var q := (_t - T_X50) / 0.14
	if q > 0.0:
		var cade := clampf(q, 0.0, 1.0)
		var s := lerpf(20.0, 6.0 + 0.5 * sin(_t * TAU * 2.0), cade * cade)
		_scrie(c, "x50", Vector2(240, 146), s, Color(1.0, 0.55, 0.45, cade * tare), -0.08 + sin(_t * 3.0) * 0.05)
	# suma
	if _t > T_NUMARA:
		var bum := maxf(1.0 - (_t - T_FINAL) * 3.0, 0.0) if _t > T_FINAL else 0.0
		_scrie(c, Jetoane.bani(_aratat), Vector2(240, 216), 3.4 + bum * 2.4 + 0.12 * sin(_t * 9.0), Color(1.1, 1.1, 1.0, tare), 0.0)
	for s: Array in _scantei:
		var r: float = s[5] * clampf(s[2] / s[3] * 1.6, 0.2, 1.0)
		var p: Vector2 = s[0]
		c.append(["poli", PackedVector2Array([p + Vector2(0, -r), p + Vector2(r, 0), p + Vector2(0, r), p + Vector2(-r, 0)]),
			Color(s[4], tare * clampf(s[2] / s[3] * 2.0, 0.0, 1.0))])
	# cele două fulgere (la început și la final)
	var alb := maxf(0.75 * (1.0 - _t / 0.45), 0.4 * (1.0 - (_t - T_FINAL) / 0.4) if _t > T_FINAL else 0.0)
	if alb > 0.0:
		c.append(["poli", PackedVector2Array([Vector2(-20, -20), Vector2(500, -20), Vector2(500, 290), Vector2(-20, 290)]), Color(LUMINA, alb)])
	return c


func _loc_sapte(i: int, t: float) -> Vector2:
	var p := smoothstep(0.1, 1.25, t)
	var u := i * TAU / maxi(celule.size(), 1) + t * 1.15 + (1.0 - p) * 5.0
	var raza := Vector2(214, 112) * (1.0 + 0.07 * sin(t * 2.3 + i * 2.0))
	if _pleaca >= 0.0:
		raza *= 1.0 + _pleaca * 2.0
	var orbita := Vector2(240, 128) + Vector2(cos(u), sin(u)) * raza
	return celule[i].lerp(orbita, p)


func _scrie(c: Array, text: String, mijloc: Vector2, s: float, cul: Color, rotire: float) -> void:
	for i in text.length():
		var x := (i - (text.length() - 1) / 2.0) * 9.0 * s
		c.append(["tex", _textura(text[i]), mijloc + Vector2(x, 0).rotated(rotire), Vector2.ONE * s, rotire, cul])


func _draw() -> void:
	var tremur := Vector2(sin(_t * 71.0), cos(_t * 59.0)) * 7.0 * _cutremur * _cutremur
	for k: Array in _comenzi():
		if k[0] == "poli":
			draw_set_transform(tremur)
			draw_colored_polygon(k[1], k[2])
		else:
			var tex: Texture2D = k[1]
			draw_set_transform((k[2] as Vector2) + tremur, k[4], k[3])
			draw_texture(tex, -tex.get_size() / 2.0, k[5])
	draw_set_transform(Vector2.ZERO)
	if _t > T_FINAL + 0.8 and _pleaca < 0.0 and fmod(_t, 1.2) < 0.85:
		draw_string_outline(get_theme_default_font(), Vector2(0, 262), "SPACE - Take the money", HORIZONTAL_ALIGNMENT_CENTER, 480, 11, 4, NEGRU)
		draw_string(get_theme_default_font(), Vector2(0, 262), "SPACE - Take the money", HORIZONTAL_ALIGNMENT_CENTER, 480, 11, LUMINA)


## O literă (9x11 cu contur): aur de sus în jos, conturul roșu închis; „moneda” = moneda de 8x8.
static func _textura(ce: String) -> ImageTexture:
	if _texturi.has(ce):
		return _texturi[ce]
	var img: Image
	if ce == "moneda":
		img = Image.create(8, 8, false, Image.FORMAT_RGBA8)
		for y in 8:
			for x in 8:
				match MONEDA[y][x]:
					"a": img.set_pixel(x, y, AUR)
					"A": img.set_pixel(x, y, AUR_INCHIS)
					"l": img.set_pixel(x, y, LUMINA)
	else:
		img = Image.create(9, 11, false, Image.FORMAT_RGBA8)
		var randuri: Array = LITERE[ce]
		for y in 9:
			for x in 7:
				if randuri[y][x] == "#":
					for dy in 3:
						for dx in 3:
							if img.get_pixel(x + dx, y + dy).a == 0.0:
								img.set_pixel(x + dx, y + dy, Color("5a1620"))
		for y in 9:
			for x in 7:
				if randuri[y][x] == "#":
					img.set_pixel(x + 1, y + 1, LUMINA if y < 2 else (AUR if y < 6 else Color("d8893a")))
	_texturi[ce] = ImageTexture.create_from_image(img)
	return _texturi[ce]
