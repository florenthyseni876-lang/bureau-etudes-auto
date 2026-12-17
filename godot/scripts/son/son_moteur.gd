class_name SonMoteur
extends AudioStreamPlayer3D
## Son de la voiture synthétisé en direct (aucun fichier son), comme js/40w-meca-son-moteur.js :
##  · moteur 4 cylindres : fréquence d'allumage = régime / 60 × 2 (3 000 tr/min → 100 Hz) ; fondamentale, sous-harmonique
##    (grondement) et harmoniques, saturées puis filtrées ; le filtre s'ouvre avec le régime et la charge ;
##  · grain de combustion (bruit rythmé par les allumages), limiteur de régime haché ;
##  · vent (monte avec le carré de la vitesse) et roulement des pneus ; klaxon à deux tons.

const FREQ := 22050.0

var actif := false        ## moteur tournant (joueur au volant)
var rpm := 850.0
var charge := 0.0         ## 0..1 : pied sur l'accélérateur
var vitesse := 0.0        ## m/s
var limiteur := false
var klaxon := false

var _lecture: AudioStreamGeneratorPlayback
var _phase := 0.0
var _phase_k1 := 0.0
var _phase_k2 := 0.0
var _filtre := 0.0
var _vent := 0.0
var _roul := 0.0
var _graine := 12345
var _niveau := 0.0        ## volume moteur lissé (démarrage / arrêt)
var _charge_lisse := 0.0
var _rpm_lisse := 850.0
var _hache := 0.0


func _ready() -> void:
	var gen := AudioStreamGenerator.new()
	gen.mix_rate = FREQ
	gen.buffer_length = 0.12
	stream = gen
	unit_size = 8.0
	max_db = 3.0
	volume_db = -4.0
	attenuation_filter_cutoff_hz = 20500.0


func _bruit() -> float:
	# générateur pseudo-aléatoire très rapide (congruentiel) : −1..1
	_graine = (_graine * 1103515245 + 12345) & 0x7fffffff
	return float(_graine) / 1073741824.0 - 1.0


func _process(_delta: float) -> void:
	# voiture silencieuse (moteur coupé, à l'arrêt) : on n'occupe pas le processeur à fabriquer du silence
	var silencieux := not actif and vitesse < 0.1 and _niveau < 0.001 and not klaxon
	if silencieux:
		if playing:
			stop()
			_lecture = null
		return
	if not playing:
		play()
		_lecture = get_stream_playback()
	if _lecture == null:
		return
	var n := _lecture.get_frames_available()
	if n <= 0:
		return
	_lecture.push_buffer(generer(n))


## Fabrique n échantillons stéréo d'après l'état courant (aussi utilisé hors jeu pour enregistrer un WAV de démonstration).
func generer(n: int) -> PackedVector2Array:
	var tampon := PackedVector2Array()
	tampon.resize(n)
	var cible_niveau := 1.0 if actif else 0.0
	var dt := 1.0 / FREQ
	for i in n:
		_niveau += (cible_niveau - _niveau) * 0.0004
		_charge_lisse += (charge - _charge_lisse) * 0.002
		_rpm_lisse += (rpm - _rpm_lisse) * 0.004
		var f := _rpm_lisse / 60.0 * 2.0
		_phase += f * dt
		if _phase > 1000.0:
			_phase -= 1000.0
		var ph := _phase - floorf(_phase)
		var x := 0.0
		if _niveau > 0.001:
			x = 0.5 * sin(TAU * _phase) + 0.38 * sin(PI * _phase) + 0.2 * sin(2.0 * TAU * _phase) + 0.12 * sin(3.0 * TAU * _phase)
			# impulsion d'allumage : un petit claquement à chaque explosion, plus fort en charge
			var env := (1.0 - ph)
			env = env * env * env
			x += _bruit() * env * (0.18 + 0.5 * _charge_lisse)
			x = tanh(x * (1.2 + 1.8 * _charge_lisse))
			if limiteur:
				_hache += dt
				if fmod(_hache, 0.09) < 0.035:
					x *= 0.25
			# filtre passe-bas : s'ouvre avec le régime et la charge
			var fc := 260.0 + _rpm_lisse * 0.16 + 1400.0 * _charge_lisse
			var k := 1.0 - exp(-TAU * fc * dt)
			_filtre += k * (x - _filtre)
			x = _filtre * _niveau * (0.55 + 0.45 * _charge_lisse)
		# vent et roulement (même moteur coupé, tant que la voiture roule)
		var b := _bruit()
		_vent += 0.08 * (b - _vent)
		_roul += 0.012 * (b - _roul)
		var v := vitesse
		x += _vent * minf(1.0, (v / 45.0) * (v / 45.0)) * 0.35 + _roul * minf(1.0, v / 25.0) * 0.9
		if klaxon:
			_phase_k1 += 415.0 * dt
			_phase_k2 += 523.0 * dt
			x += 0.18 * (signf(sin(TAU * _phase_k1)) + signf(sin(TAU * _phase_k2)))
		x = clampf(x * 0.6, -1.0, 1.0)
		tampon[i] = Vector2(x, x)
	return tampon
