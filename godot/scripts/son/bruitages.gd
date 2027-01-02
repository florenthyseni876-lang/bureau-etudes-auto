class_name Bruitages
extends AudioStreamPlayer
## Petits bruits de l'atelier, synthétisés (aucun fichier) :
##  · ponctuels : "fait" (petit déclic de validation), "portiere" (claquement sourd), "caisse" (tiroir-caisse : deux tintements),
##    "goutte" (goutte d'huile), "clic" (clé dynamométrique qui déclenche) ;
##  · continus (tant qu'on maintient E) : "cliquet" (clé à cliquet), "vis" (vissage à la main), "verse" (huile qui coule),
##    "pont" (moteur hydraulique du pont élévateur).

const FREQ := 22050.0
const DUREES := {"fait": 0.05, "clic": 0.04, "portiere": 0.25, "caisse": 0.9, "goutte": 0.06}

var _lecture: AudioStreamGeneratorPlayback
var _graine := 4242
var _continu := ""
var _dosage := 0.0            ## 0..1 : un bruit continu s'établit et retombe en 20 ms
var _en_cours := ""           ## celui qu'on entend, tant qu'il n'est pas retombé
var _grave := 0.0
var _t := 0.0
var _evenements: Array = []   ## [nom, temps écoulé]
var _filtre := 0.0
var _phase := 0.0


func _ready() -> void:
	stream = FluxGenere.obtenir(FREQ, 0.08)
	volume_db = -3.0
	play()
	_lecture = get_stream_playback()


func jouer(nom: String) -> void:
	_evenements.append([nom, 0.0])


func continu(nom: String) -> void:
	_continu = nom


func _bruit() -> float:
	_graine = (_graine * 1103515245 + 12345) & 0x7fffffff
	return float(_graine) / 1073741824.0 - 1.0


func _process(_delta: float) -> void:
	if _lecture == null:
		return
	var n := _lecture.get_frames_available()
	if n <= 0:
		return
	if _continu == "" and _dosage < 0.001 and _evenements.is_empty():
		# silence : on remplit vite sans calcul
		var vide := PackedVector2Array()
		vide.resize(n)
		_lecture.push_buffer(vide)
		return
	var tampon := PackedVector2Array()
	tampon.resize(n)
	var dt := 1.0 / FREQ
	for i in n:
		_t += dt
		var x := 0.0
		if _dosage < 0.001:
			_en_cours = _continu
		_dosage = move_toward(_dosage, 1.0 if _continu != "" and _continu == _en_cours else 0.0, dt * 50.0)
		match _en_cours:
			"cliquet":
				# un cran toutes les 70 ms : claquement métallique bref
				var ph := fmod(_t, 0.07)
				if ph < 0.006:
					x += _bruit() * (1.0 - ph / 0.006) * 0.6 + sin(TAU * 3200.0 * ph) * 0.3 * (1.0 - ph / 0.006)
			"vis":
				var ph2 := fmod(_t, 0.11)
				x += _bruit() * 0.05 + (sin(TAU * 900.0 * ph2) * 0.12 * exp(-ph2 * 60.0))
			"verse":
				# glouglou : bruit entre 250 et 900 Hz (de l'huile qui coule, pas un grondement), modulé
				var b := _bruit()
				_filtre += 0.23 * (b - _filtre)
				_grave += 0.07 * (_filtre - _grave)
				x += (_filtre - _grave) * (0.75 + 0.4 * sin(TAU * 7.0 * _t) * sin(TAU * 2.3 * _t))
			"pont":
				_phase += 118.0 * dt
				x += (sin(TAU * _phase) * 0.18 + sin(TAU * _phase * 2.0) * 0.08 + _bruit() * 0.03)
		x *= _dosage
		for ev: Array in _evenements:
			var t: float = ev[1]
			match ev[0]:
				"fait":
					x += sin(TAU * 1800.0 * t) * exp(-t * 90.0) * 0.35
				"clic":
					x += (_bruit() * 0.5 + sin(TAU * 2500.0 * t) * 0.5) * exp(-t * 150.0)
				"portiere":
					x += (sin(TAU * 70.0 * t) * 0.65 + _bruit() * 0.3) * exp(-t * 25.0)
				"caisse":
					x += sin(TAU * 1568.0 * t) * exp(-t * 6.0) * 0.25
					if t > 0.15:
						x += sin(TAU * 2093.0 * (t - 0.15)) * exp(-(t - 0.15) * 5.0) * 0.25
				"goutte":
					x += sin(TAU * (900.0 + 2500.0 * t) * t) * exp(-t * 70.0) * 0.3
			ev[1] = t + dt
		x = clampf(x, -1.0, 1.0)
		tampon[i] = Vector2(x, x)
	_lecture.push_buffer(tampon)
	# on oublie les bruits terminés
	_evenements = _evenements.filter(func(ev: Array) -> bool: return float(ev[1]) < float(DUREES.get(ev[0], 0.3)))
