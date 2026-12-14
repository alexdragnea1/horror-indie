class_name QteSala
extends CanvasLayer
## Quick time event-urile de la aparatele din sala Salsafit (ExercitiuSala, owner 14.12): interfața de jos (tastele de
## apăsat, bara de efort, timpul rămas, repetarea) și citirea tastelor. Trei feluri de QTE, fiecare se așteaptă cu
## `await` și întoarce true (reușit) / false (ratat):
##  - `apasa_repede(fel, ...)`: apeși cât mai repede. „ctrl” = tasta scutului (Setari: „scut”, implicit Ctrl);
##    „alternant” = click stânga și click dreapta, pe rând (același buton de două ori nu contează). Fiecare apăsare
##    umple bara cu `putere`, iar ea se golește singură cu `decadere` pe secundă; plină = reușit, timpul expirat = ratat.
##    Cât ține, `la_progres` primește în fiecare cadru cât de plină e bara (0..1): aparatul mișcă bara/camera după ea.
##  - `apasa_o_data(titlu, limita)`: un singur click stânga înainte să se termine timpul.
##  - `la_timp(buton, durata)`: un cerc se strânge spre buton; apeși butonul cât e cercul în inelul țintă.
## Tastele apăsate în timpul QTE-ului nu mai ajung la joc (set_input_as_handled): scutul, arma, aruncatul.

signal _gata(reusit: bool)

const CUL_TEXT := Color("83b3b0")
const CUL_AUR := Color("a18463")
const CUL_ROSU := Color("7b383a")
const CUL_ROSU_DESCHIS := Color("a56850")
const CUL_TEAL := Color("61a19f")
const CUL_FOND := Color("262d2f")
const CUL_GRI := Color("7e8d87")
## Inelul țintă la `la_timp` (raza în pixeli, pe ecranul de 480 × 270): cercul pornește de la CERC_START și se strânge
## până la CERC_CAPAT; apăsarea e bună cât e între INEL_MIC și INEL_MARE.
const CERC_START := 46.0
const CERC_CAPAT := 7.0
const INEL_MIC := 13.0
const INEL_MARE := 21.0

## Cât de plină e bara la `apasa_repede` (0..1).
var progres := 0.0

var _fel := ""            # "" (nimic), "ctrl", "alternant", "o_data", "la_timp"
var _limita := 0.0
var _timp := 0.0
var _putere := 0.0
var _decadere := 0.0
var _la_progres := Callable()
var _ultimul := -1        # la „alternant”: ultimul buton apăsat
var _buton := MOUSE_BUTTON_LEFT
var _durata := 1.0
var _apasat_o_data := false

var _radacina: Control
var _panou: Control
var _titlu: Label
var _ajutor: Label
var _repetare: Label
var _mesaj: Label
var _taste: HBoxContainer
var _bara_fond: ColorRect
var _bara: ColorRect
var _timp_bara: ColorRect
var _iconite: Array[Tasta] = []
var _tremur := 0.0


## O tastă (CTRL) sau un mouse cu jumătatea stângă / dreaptă de apăsat, desenată din cod; `inel` > 0 = cercul de la
## `la_timp` în jurul ei.
class Tasta extends Control:
	var fel := "tasta"      # "tasta", "mouse_s", "mouse_d"
	var text := ""
	var aprinsa := false
	var apasata := 0.0      # 1 imediat după apăsare, scade spre 0
	var gresit := 0.0       # 1 la apăsarea greșită (tremură, roșu)
	var inel := 0.0
	var inel_bun := false

	func _init(f: String, t := "") -> void:
		fel = f
		text = t
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		var lat := 16.0
		if fel == "tasta":
			lat = maxf(24.0, text.length() * 6.0 + 10.0)
		custom_minimum_size = Vector2(lat, 24)

	func _process(delta: float) -> void:
		apasata = maxf(apasata - delta * 6.0, 0.0)
		gresit = maxf(gresit - delta * 3.0, 0.0)
		queue_redraw()

	func _draw() -> void:
		var dx := sin(Time.get_ticks_msec() * 0.06) * 1.5 * gresit
		var puls := 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.012)
		var margine := QteSala.CUL_TEXT
		if gresit > 0.0:
			margine = margine.lerp(QteSala.CUL_ROSU_DESCHIS, gresit)
		elif aprinsa:
			margine = QteSala.CUL_TEXT.lerp(QteSala.CUL_AUR, puls)
		var jos := 1.0 + apasata * 1.5
		if fel == "tasta":
			# tasta de tastatură, cu „grosime” jos; apăsată coboară
			var r := Rect2(Vector2(dx, 4.0 + jos), Vector2(size.x, 15.0))
			var umbra := StyleBoxFlat.new()
			umbra.bg_color = QteSala.CUL_FOND.darkened(0.3)
			umbra.set_corner_radius_all(3)
			umbra.draw(get_canvas_item(), Rect2(Vector2(dx, 7.0), Vector2(size.x, 15.0)))
			var s := StyleBoxFlat.new()
			s.bg_color = QteSala.CUL_FOND.lerp(QteSala.CUL_GRI, apasata * 0.5)
			s.border_color = margine
			s.set_border_width_all(1)
			s.set_corner_radius_all(3)
			s.draw(get_canvas_item(), r.grow_individual(0, -jos + 1.0, 0, 0))
			var font := get_theme_default_font()
			var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x
			draw_string(font, Vector2(dx + (size.x - w) / 2.0, 15.0 + jos), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 8,
				QteSala.CUL_AUR if aprinsa else QteSala.CUL_TEXT)
		else:
			# mouse-ul: corpul rotunjit, cele două butoane sus, jumătatea de apăsat aprinsă
			var c := Rect2(Vector2(dx, 0.0), Vector2(16.0, 24.0))
			var s := StyleBoxFlat.new()
			s.bg_color = QteSala.CUL_FOND
			s.border_color = margine
			s.set_border_width_all(1)
			s.set_corner_radius_all(7)
			s.draw(get_canvas_item(), c)
			var stanga := fel == "mouse_s"
			var umple := QteSala.CUL_ROSU_DESCHIS.lerp(QteSala.CUL_AUR, puls) if aprinsa else QteSala.CUL_GRI.darkened(0.4)
			if apasata > 0.0:
				umple = umple.lerp(QteSala.CUL_TEXT, apasata)
			if gresit > 0.0:
				umple = umple.lerp(QteSala.CUL_ROSU, gresit)
			var b := StyleBoxFlat.new()
			b.bg_color = umple
			if stanga:
				b.corner_radius_top_left = 6
			else:
				b.corner_radius_top_right = 6
			b.draw(get_canvas_item(), Rect2(Vector2(dx + (1.0 if stanga else 8.5), 1.0 + apasata), Vector2(6.5, 9.0)))
			draw_line(Vector2(dx + 8.0, 1.0), Vector2(dx + 8.0, 10.0), margine, 1.0)
			draw_line(Vector2(dx + 1.0, 10.5), Vector2(dx + 15.0, 10.5), margine, 1.0)
		if inel > 0.0:
			var centru := size / 2.0
			draw_arc(centru, (QteSala.INEL_MIC + QteSala.INEL_MARE) / 2.0, 0.0, TAU, 32, Color(QteSala.CUL_TEAL, 0.35),
				QteSala.INEL_MARE - QteSala.INEL_MIC)
			draw_arc(centru, inel, 0.0, TAU, 32, QteSala.CUL_AUR if inel_bun else QteSala.CUL_TEXT, 1.5)


func _ready() -> void:
	layer = 9  # peste benzile Cutscenei (tot 9, dar adăugat după ele), sub dialog (10)
	_radacina = Control.new()
	_radacina.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_radacina.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_radacina)
	# panoul de jos, deasupra benzii negre
	_panou = Control.new()
	_panou.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panou.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_panou.offset_left = -80
	_panou.offset_right = 80
	_panou.offset_top = -100
	_panou.offset_bottom = -34
	_radacina.add_child(_panou)
	_titlu = _eticheta(_panou, 11, CUL_AUR)
	_titlu.position = Vector2(0, 0)
	_titlu.size = Vector2(160, 14)
	_repetare = _eticheta(_panou, 8, CUL_GRI)
	_repetare.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_repetare.position = Vector2(100, 2)
	_repetare.size = Vector2(60, 10)
	_taste = HBoxContainer.new()
	_taste.alignment = BoxContainer.ALIGNMENT_CENTER
	_taste.add_theme_constant_override("separation", 10)
	_taste.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_taste.position = Vector2(0, 16)
	_taste.size = Vector2(160, 24)
	_panou.add_child(_taste)
	_bara_fond = ColorRect.new()
	_bara_fond.color = Color(CUL_FOND, 0.85)
	_bara_fond.position = Vector2(30, 45)
	_bara_fond.size = Vector2(100, 6)
	_bara_fond.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panou.add_child(_bara_fond)
	_bara = ColorRect.new()
	_bara.color = CUL_TEAL
	_bara.position = Vector2(1, 1)
	_bara.size = Vector2(0, 4)
	_bara.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bara_fond.add_child(_bara)
	_timp_bara = ColorRect.new()
	_timp_bara.color = CUL_ROSU
	_timp_bara.position = Vector2(30, 52)
	_timp_bara.size = Vector2(100, 1)
	_timp_bara.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panou.add_child(_timp_bara)
	_ajutor = _eticheta(_panou, 7, CUL_GRI)
	_ajutor.position = Vector2(0, 55)
	_ajutor.size = Vector2(160, 10)
	# mesajul mare din mijloc (GOOD, FAILED, SET COMPLETE)
	_mesaj = _eticheta(_radacina, 14, CUL_TEXT)
	_mesaj.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_mesaj.offset_left = -120
	_mesaj.offset_right = 120
	_mesaj.offset_top = -40
	_mesaj.offset_bottom = -20
	_mesaj.modulate.a = 0.0
	_panou.modulate.a = 0.0


func _eticheta(parinte: Control, marime: int, cul: Color) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", marime)
	l.add_theme_color_override("font_color", cul)
	l.add_theme_color_override("font_outline_color", CUL_FOND)
	l.add_theme_constant_override("outline_size", 3)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parinte.add_child(l)
	return l


# ---------------------------------------------------------------- ce cheamă aparatul

## „REP 2 / 5” în colțul panoului (gol = ascuns).
func repetare(text: String) -> void:
	_repetare.text = text


## Un mesaj mare în mijlocul ecranului, care apare și se stinge.
func mesaj(text: String, cul: Color = CUL_TEXT, durata := 0.9) -> void:
	_mesaj.text = text
	_mesaj.add_theme_color_override("font_color", cul)
	_mesaj.scale = Vector2.ONE
	_mesaj.pivot_offset = _mesaj.size / 2.0
	var t := create_tween()
	t.tween_property(_mesaj, "modulate:a", 1.0, 0.08)
	t.parallel().tween_property(_mesaj, "scale", Vector2(1.15, 1.15), 0.08)
	t.tween_property(_mesaj, "scale", Vector2.ONE, 0.12)
	t.tween_interval(durata)
	t.tween_property(_mesaj, "modulate:a", 0.0, 0.3)


func apasa_repede(fel: String, limita: float, putere: float, decadere: float, la_progres: Callable) -> bool:
	_incepe(fel, limita)
	_putere = putere
	_decadere = decadere
	_la_progres = la_progres
	progres = 0.0
	_ultimul = -1
	if fel == "ctrl":
		_titlu.text = "STAND UP!"
		_ajutor.text = "Mash " + _nume_scut()
		_iconite = [Tasta.new("tasta", _nume_scut())]
	else:
		_titlu.text = "PUSH!"
		_ajutor.text = "Left and right click, one after the other"
		_iconite = [Tasta.new("mouse_s"), Tasta.new("mouse_d")]
	for i in _iconite:
		i.aprinsa = true
		_taste.add_child(i)
	_bara_fond.visible = true
	_bara.size.x = 0.0
	_arata_panou()
	var r: bool = await _gata
	return r


func apasa_o_data(titlu: String, limita: float) -> bool:
	_incepe("o_data", limita)
	_titlu.text = titlu
	_ajutor.text = "Left click"
	_iconite = [Tasta.new("mouse_s")]
	_iconite[0].aprinsa = true
	_taste.add_child(_iconite[0])
	_bara_fond.visible = false
	_arata_panou()
	var r: bool = await _gata
	return r


func la_timp(buton: MouseButton, durata: float) -> bool:
	_incepe("la_timp", durata)
	_buton = buton
	_durata = durata
	_titlu.text = "CURL!"
	_ajutor.text = "Click when the circle hits the ring"
	var stanga := buton == MOUSE_BUTTON_LEFT
	_iconite = [Tasta.new("mouse_s" if stanga else "mouse_d")]
	_iconite[0].aprinsa = true
	_iconite[0].inel = CERC_START
	_taste.add_child(_iconite[0])
	_bara_fond.visible = false
	_arata_panou()
	var r: bool = await _gata
	return r


## Ascunde panoul (la sfârșitul setului).
func ascunde() -> void:
	var t := create_tween()
	t.tween_property(_panou, "modulate:a", 0.0, 0.25)


# ---------------------------------------------------------------- în interior

func _incepe(fel: String, limita: float) -> void:
	_fel = fel
	_limita = limita
	_timp = 0.0
	_apasat_o_data = false
	for c in _taste.get_children():
		_taste.remove_child(c)
		c.queue_free()
	_iconite.clear()
	_timp_bara.size.x = 100.0


func _arata_panou() -> void:
	if _panou.modulate.a < 1.0:
		var t := create_tween()
		t.tween_property(_panou, "modulate:a", 1.0, 0.15)


func _nume_scut() -> String:
	var n := Setari.nume_tasta("scut")
	return n.to_upper() if n.length() <= 6 else n


func _termina(reusit: bool) -> void:
	if _fel == "":
		return
	_fel = ""
	_la_progres = Callable()
	for i in _iconite:
		i.aprinsa = false
		i.inel = 0.0
	_gata.emit(reusit)


func _process(delta: float) -> void:
	if _fel == "":
		return
	_timp += delta
	_timp_bara.size.x = 100.0 * clampf(1.0 - _timp / _limita, 0.0, 1.0)
	match _fel:
		"ctrl", "alternant":
			progres = maxf(progres - _decadere * delta, 0.0)
			_bara.size.x = 98.0 * progres
			# bara trece din teal în roșu când rămâi fără timp
			_bara.color = CUL_TEAL.lerp(CUL_ROSU_DESCHIS, clampf(_timp / _limita, 0.0, 1.0))
			_tremur = maxf(_tremur - delta * 4.0, 0.0)
			_bara_fond.position.x = 30.0 + randf_range(-1.0, 1.0) * _tremur
			if _la_progres.is_valid():
				_la_progres.call(progres)
			if _timp >= _limita:
				_termina(false)
		"o_data":
			if _timp >= _limita:
				_termina(false)
		"la_timp":
			var r := lerpf(CERC_START, CERC_CAPAT, clampf(_timp / _durata, 0.0, 1.0))
			if not _iconite.is_empty():
				_iconite[0].inel = r
				_iconite[0].inel_bun = r >= INEL_MIC and r <= INEL_MARE
			if _timp >= _durata:
				_termina(false)  # prea târziu


func _input(event: InputEvent) -> void:
	if _fel == "" or get_tree().paused:
		return
	match _fel:
		"ctrl":
			if event.is_action_pressed("scut", false):
				_adauga(0)
				get_viewport().set_input_as_handled()
		"alternant":
			var b := _buton_mouse(event)
			if b == 0:
				return
			get_viewport().set_input_as_handled()
			if b == _ultimul:
				# același buton de două ori: nu contează (și se vede)
				_iconite[0 if b == MOUSE_BUTTON_LEFT else 1].gresit = 1.0
				return
			_ultimul = b
			_adauga(0 if b == MOUSE_BUTTON_LEFT else 1)
			# de acum e aprins doar cel care urmează
			_iconite[0].aprinsa = b != MOUSE_BUTTON_LEFT
			_iconite[1].aprinsa = b == MOUSE_BUTTON_LEFT
		"o_data":
			var b := _buton_mouse(event)
			if b == 0:
				return
			get_viewport().set_input_as_handled()
			if b == MOUSE_BUTTON_LEFT:
				_iconite[0].apasata = 1.0
				_termina(true)
		"la_timp":
			var b := _buton_mouse(event)
			if b == 0:
				return
			get_viewport().set_input_as_handled()
			var ic := _iconite[0]
			ic.apasata = 1.0
			if b == _buton and ic.inel_bun:
				_termina(true)
			else:
				ic.gresit = 1.0
				_termina(false)


func _buton_mouse(event: InputEvent) -> int:
	var m := event as InputEventMouseButton
	if m and m.pressed and (m.button_index == MOUSE_BUTTON_LEFT or m.button_index == MOUSE_BUTTON_RIGHT):
		return m.button_index
	return 0


func _adauga(iconita: int) -> void:
	if iconita < _iconite.size():
		_iconite[iconita].apasata = 1.0
	progres = minf(progres + _putere, 1.0)
	_tremur = 1.5
	if progres >= 1.0:
		_bara.size.x = 98.0
		if _la_progres.is_valid():
			_la_progres.call(1.0)
		_termina(true)
