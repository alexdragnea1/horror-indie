class_name MuzicaClub
extends Node
## Muzica din club (club.tscn, owner 22.12): „Club” merge în buclă, „Club boss” intră doar cât ești în ring cu King, iar
## trecerea dintre ele e ca la un DJ, nu o tăietură:
##  - `spre_boss()`: așteaptă următoarea bătaie a clubului (cel mult 0,46 s) și pornește melodia boss-ului exact pe ea; în
##    același timp clubul „intră sub apă” (filtrul trece-jos coboară) și se stinge sub intro-ul ei liniștit;
##  - `spre_club()`: invers, iar clubul revine din filtru, deschizându-se încet, de unde a rămas.
## Fiecare melodie are canalul ei (făcut din cod, spre „Muzica”, deci glisorul din setări le reglează pe amândouă).
## Buclele sunt tăiate pe măsură (tools/sunete.sh, `muzica_bucla`), iar bătăile sunt la PRIMA + n × 60 / BPM: de aici
## iau ritmul luminile (lumini_club.gd) și dansatorii (multime_club.gd), prin `bataie()`.

const CLUB := preload("res://sunete/muzica_club.ogg")
const BOSS := preload("res://sunete/muzica_club_boss.ogg")
const BPM_CLUB := 130.0
const BPM_BOSS := 110.0
const PRIMA := 0.012
## „Drop”-ul melodiei boss-ului (după 4 măsuri de intro): aici începe lupta, iar la Retry se reia direct de aici.
const DROP := 8.739
const DESCHIS := 20500.0
const INCHIS := 170.0
const JOS := -45.0

var _p := {}
var _filtru := {}
var _tw := {}
var _latenta := 0.0
## Ce se aude (sau intră) acum: "club" / "boss".
var piesa := "club"
var _ceas := 0.0


func _ready() -> void:
	_latenta = AudioServer.get_output_latency()
	for nume: String in ["club", "boss"]:
		var bus := "Muzica_" + nume
		var i := AudioServer.get_bus_index(bus)
		if i < 0:
			i = AudioServer.bus_count
			AudioServer.add_bus(i)
			AudioServer.set_bus_name(i, bus)
			AudioServer.set_bus_send(i, &"Muzica")
			AudioServer.add_bus_effect(i, AudioEffectLowPassFilter.new())
		var f := AudioServer.get_bus_effect(i, 0) as AudioEffectLowPassFilter
		f.cutoff_hz = DESCHIS
		f.resonance = 0.6
		_filtru[nume] = f
		var p := AudioStreamPlayer.new()
		p.name = nume.capitalize()
		p.stream = CLUB if nume == "club" else BOSS
		p.bus = bus
		p.volume_db = JOS
		add_child(p)
		_p[nume] = p
	# intri pe ușă: muzica era deja acolo, doar se deschide (nu urcă de la zero)
	_intra("club", 1.2, 2.5, 500.0)


func _exit_tree() -> void:
	for bus: String in ["Muzica_boss", "Muzica_club"]:
		var i := AudioServer.get_bus_index(bus)
		if i >= 0:
			AudioServer.remove_bus(i)


func _process(delta: float) -> void:
	_ceas += delta


## A câta bătaie e acum (cu zecimale: 12,5 = la jumătate între a 12-a și a 13-a), după ce se aude în boxe.
func bataie() -> float:
	var p: AudioStreamPlayer = _p[piesa]
	var bpm := BPM_CLUB if piesa == "club" else BPM_BOSS
	if not p.playing:
		return _ceas * bpm / 60.0
	return (p.get_playback_position() + AudioServer.get_time_since_last_mix() - _latenta - PRIMA) * bpm / 60.0


## Clubul → melodia boss-ului, pe bătaie. `de_la_drop` = fără intro (Retry). Se întoarce când a pornit.
func spre_boss(de_la_drop := false) -> void:
	if piesa == "boss":
		return
	var b := bataie()
	await get_tree().create_timer((1.0 - fposmod(b, 1.0)) * 60.0 / BPM_CLUB, false).timeout
	piesa = "boss"
	(_p["boss"] as AudioStreamPlayer).stream_paused = false
	(_p["boss"] as AudioStreamPlayer).play(DROP if de_la_drop else 0.0)
	_intra("boss", 0.05, 0.05, DESCHIS)
	_iese("club", 0.5 if de_la_drop else 4.0)


## Melodia boss-ului → clubul (l-ai învins, sau „YOU DIED”).
func spre_club(durata := 5.0) -> void:
	if piesa == "club":
		return
	piesa = "club"
	_iese("boss", durata * 0.8)
	_intra("club", durata * 0.5, durata, INCHIS)


## Cât mai e până la „drop” (0 dacă a trecut).
func pana_la_drop() -> float:
	var p: AudioStreamPlayer = _p["boss"]
	return maxf(DROP - p.get_playback_position(), 0.0) if piesa == "boss" and p.playing else 0.0


func _tween_nou(nume: String) -> Tween:
	if _tw.has(nume) and _tw[nume]:
		(_tw[nume] as Tween).kill()
	_tw[nume] = create_tween().set_parallel()
	return _tw[nume]


## Urcă la volumul întreg în `durata` s, iar filtrul se deschide de la `de_la_hz` în `deschidere` s.
func _intra(nume: String, durata: float, deschidere: float, de_la_hz: float) -> void:
	var p: AudioStreamPlayer = _p[nume]
	if p.stream_paused:
		p.stream_paused = false
	elif not p.playing:
		p.play()
	var f: AudioEffectLowPassFilter = _filtru[nume]
	if f.cutoff_hz >= DESCHIS or de_la_hz >= DESCHIS:
		f.cutoff_hz = de_la_hz
	var t := _tween_nou(nume)
	t.tween_property(p, "volume_db", Sunet.VOLUM_MUZICA, durata).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	# pe scara logaritmică (urechea aude octave, nu Hz)
	t.tween_method(func(v: float) -> void: f.cutoff_hz = exp(v), log(f.cutoff_hz), log(DESCHIS), deschidere)


## Se închide în filtru, apoi se stinge; rămâne pe pauză (la întoarcere continuă de unde era).
func _iese(nume: String, durata: float) -> void:
	var p: AudioStreamPlayer = _p[nume]
	var f: AudioEffectLowPassFilter = _filtru[nume]
	var t := _tween_nou(nume)
	t.tween_method(func(v: float) -> void: f.cutoff_hz = exp(v), log(f.cutoff_hz), log(INCHIS), durata * 0.7)
	t.tween_property(p, "volume_db", JOS, durata).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	t.chain().tween_callback(func() -> void: p.stream_paused = true)
