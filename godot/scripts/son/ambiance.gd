class_name Ambiance
extends AudioStreamPlayer
## Ambiance sonore de rue synthétisée (comme js/40x-meca-ambiance.js, sans fichier son) :
##  · rumeur lointaine de la circulation (bruit brun, avec des passages de voitures qui enflent et retombent) ;
##  · le jour : oiseaux (gazouillis brefs en glissando) ; la nuit : grillons et rumeur plus calme ;
##  · à l'intérieur du garage, la rue est étouffée (filtrée, plus faible).

const FREQ := 16000.0

var nuit := 0.0
var dedans := false            ## dans le garage

var _lecture: AudioStreamGeneratorPlayback
var _graine := 987654
var _brun := 0.0
var _filtre := 0.0
var _passage := 0.0            ## enveloppe d'une voiture qui passe
var _passage_cible := 0.0
var _prochain_passage := 2.0
var _oiseau_t := -1.0          ## temps écoulé dans le gazouillis en cours (−1 = aucun)
var _oiseau_f := 3000.0
var _oiseau_phase := 0.0
var _prochain_oiseau := 1.0
var _grillon_phase := 0.0
var _etouffe := 0.0
var _t := 0.0


func _ready() -> void:
	var gen := AudioStreamGenerator.new()
	gen.mix_rate = FREQ
	gen.buffer_length = 0.2
	stream = gen
	volume_db = -6.0
	play()
	_lecture = get_stream_playback()


func _bruit() -> float:
	_graine = (_graine * 1103515245 + 12345) & 0x7fffffff
	return float(_graine) / 1073741824.0 - 1.0


func _process(_delta: float) -> void:
	if _lecture == null:
		return
	var n := _lecture.get_frames_available()
	if n <= 0:
		return
	var tampon := PackedVector2Array()
	tampon.resize(n)
	var dt := 1.0 / FREQ
	var jour := 1.0 - nuit
	for i in n:
		_t += dt
		_etouffe += ((1.0 if dedans else 0.0) - _etouffe) * 0.0005
		# rumeur : bruit brun (intégré), légèrement filtré
		var b := _bruit()
		_brun = clampf(_brun + b * 0.02, -1.0, 1.0) * 0.998
		# passages de voitures
		_prochain_passage -= dt
		if _prochain_passage <= 0.0:
			_passage_cible = 0.6 + 0.4 * absf(_bruit())
			_prochain_passage = lerpf(3.0, 9.0, absf(_bruit())) * (1.0 + 1.5 * nuit)
		_passage += (_passage_cible - _passage) * 0.00015
		_passage_cible *= 0.99997
		var rumeur := _brun * (0.35 + 0.25 * jour) + b * 0.05 * _passage * (0.5 + 0.5 * jour)
		rumeur *= 1.0 + 1.6 * _passage
		var x := rumeur * 0.5
		# oiseaux (le jour)
		_prochain_oiseau -= dt
		if _oiseau_t < 0.0 and _prochain_oiseau <= 0.0 and jour > 0.4:
			_oiseau_t = 0.0
			_oiseau_f = 2600.0 + 1600.0 * absf(_bruit())
			_prochain_oiseau = 0.4 + 3.5 * absf(_bruit())
		if _oiseau_t >= 0.0:
			_oiseau_t += dt
			var duree := 0.12
			var f := _oiseau_f * (1.0 + 0.35 * sin(_oiseau_t / duree * PI))
			_oiseau_phase += f * dt
			var env := sin(clampf(_oiseau_t / duree, 0.0, 1.0) * PI)
			x += sin(TAU * _oiseau_phase) * env * 0.06 * jour
			if _oiseau_t > duree:
				_oiseau_t = -1.0
		# grillons (la nuit) : porteuse aiguë hachée
		if nuit > 0.3:
			_grillon_phase += 4400.0 * dt
			var hache := 1.0 if fmod(_t * 28.0, 1.0) < 0.4 and fmod(_t * 0.7, 1.0) < 0.6 else 0.0
			x += sin(TAU * _grillon_phase) * hache * 0.012 * nuit
		# dans le garage : passe-bas et plus faible
		_filtre += 0.08 * (x - _filtre)
		x = lerpf(x, _filtre * 0.45, _etouffe)
		tampon[i] = Vector2(x, x)
	_lecture.push_buffer(tampon)
