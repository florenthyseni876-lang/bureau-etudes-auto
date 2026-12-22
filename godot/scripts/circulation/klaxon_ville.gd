class_name KlaxonVille
extends AudioStreamPlayer3D
## Klaxon des voitures de la ville (js/53 : honk) : deux tons en dents de scie (405 et ≈ 515 Hz) filtrés, 0,3 s,
## synthétisés à la demande ; au plus un coup toutes les 1,3 s (0,4 s s'il est fort).

const FREQ := 22050.0

var _restant := 0
var _p1 := 0.0
var _p2 := 0.0
var _f2 := 510.0
var _filtre := 0.0
var _volume := 0.0
var _dernier := -9.0
var _lecture: AudioStreamGeneratorPlayback


func _ready() -> void:
	var g := AudioStreamGenerator.new()
	g.mix_rate = FREQ
	g.buffer_length = 0.15
	stream = g
	unit_size = 12.0
	max_db = 2.0


## Klaxonne à cet endroit ; faux si un klaxon vient de retentir.
func jouer(pos: Vector3, fort: bool) -> bool:
	var t := Time.get_ticks_msec() / 1000.0
	if t - _dernier < (0.4 if fort else 1.3):
		return false
	_dernier = t
	global_position = pos
	_restant = int(FREQ * 0.3)
	_f2 = 510.0 + randf() * 20.0
	_volume = 0.5 if fort else 0.35
	if not playing:
		play()
		_lecture = get_stream_playback()
	return true


func _process(_delta: float) -> void:
	if _lecture == null:
		return
	var n := _lecture.get_frames_available()
	if n <= 0:
		return
	var tampon := PackedVector2Array()
	tampon.resize(n)
	var dt := 1.0 / FREQ
	var total := int(FREQ * 0.3)
	for i in n:
		var x := 0.0
		if _restant > 0:
			var age := total - _restant
			var env := clampf(age / (FREQ * 0.02), 0.0, 1.0) * clampf(_restant / (FREQ * 0.06), 0.0, 1.0)
			_p1 = fmod(_p1 + 405.0 * dt, 1.0)
			_p2 = fmod(_p2 + _f2 * dt, 1.0)
			x = ((_p1 * 2.0 - 1.0) + (_p2 * 2.0 - 1.0)) * 0.5 * env * _volume
			_restant -= 1
		_filtre += (1.0 - exp(-TAU * 1700.0 * dt)) * (x - _filtre)
		tampon[i] = Vector2(_filtre, _filtre)
	_lecture.push_buffer(tampon)
