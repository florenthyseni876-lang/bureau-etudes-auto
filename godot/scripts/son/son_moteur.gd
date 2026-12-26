class_name SonMoteur
extends AudioStreamPlayer3D
## Son de la voiture synthétisé en direct (aucun fichier son), comme js/40w-meca-son-moteur.js :
##  · moteur thermique : fréquence d'allumage = régime / 60 × cylindres / 2 (un 4 cylindres à 3 000 tr/min → 100 Hz) ;
##    fondamentale, sous-harmonique (grondement) et harmoniques, saturées puis filtrées ; le filtre s'ouvre avec le régime
##    et la charge ; grain de combustion (bruit rythmé par les allumages), limiteur de régime haché ;
##  · diesel : claquement plus fort, filtre plus fermé ; échappement sport : plus grave, plus fort ;
##  · électrique : sifflement de l'onduleur proportionnel à la vitesse (180 Hz + 38 Hz par m/s), pas de moteur thermique ;
##  · claquement d'échappement au passage d'une boîte rapide ;
##  · crissement des pneus au-delà de la limite d'adhérence (js/40s) ;
##  · panne en mode dégradé (js/63b) : ratés du moteur (huile, surchauffe, batterie), vapeur qui siffle (surchauffe),
##    pneu crevé qui bat ;
##  · vent (monte avec le carré de la vitesse) et roulement des pneus ; klaxon à deux tons.

const FREQ := 22050.0
const PORTEE := 200.0     ## m : au-delà, le moteur est 28 dB plus bas qu'à côté, couvert par la ville ; on ne le fabrique pas
const VOIX := 4           ## moteurs fabriqués à la fois, les plus proches de l'oreille : les autres sont couverts par eux (2 à 3 ms chacun par bloc de son)

const VOLUME := -4.0       ## dB
const FONDU := 0.04        ## s : un moteur évincé s'éteint, un élu s'allume, sans claquement
# élus de l'image (identifiants seulement, aucun nœud retenu) : chacun se présente, les VOIX plus proches jouent à l'image suivante
static var _image := -1
static var _presents: Array = []
static var _elus := {}

var du_joueur := false    ## voiture conduite par le joueur : toujours entendue, où que soit la caméra
var actif := false        ## moteur tournant (joueur au volant)
var rpm := 850.0
var charge := 0.0         ## 0..1 : pied sur l'accélérateur
var vitesse := 0.0        ## m/s
var limiteur := false
var klaxon := false
var carburant := "essence"  ## « essence », « diesel » ou « electrique » (voir regler_moteur)
var cylindres := 4
var sport := 0.0          ## 0..1 : échappement sport (tuning)
var passage := false      ## un rapport est en train de passer (claquement d'une boîte rapide)
var glissement := 0.0     ## glissement des pneus (PhysiqueVoiture.slip) : crissement au-delà de 0,72 (js/40s)
var panne := ""           ## cause du mode dégradé entendue : « huile », « surchauffe », « crevaison », « batterie » ou ""

var _lecture: AudioStreamGeneratorPlayback
var _phase := 0.0
var _phase_k1 := 0.0
var _phase_k2 := 0.0
var _filtre := 0.0
var _vent := 0.0
var _roul := 0.0
var _graine := 12345
var _fondu := 0.0         ## 0..1 : entrée et sortie parmi les moteurs entendus
var _niveau := 0.0        ## volume moteur lissé (démarrage / arrêt)
var _charge_lisse := 0.0
var _rpm_lisse := 850.0
var _hache := 0.0
var _phase_ev := 0.0
var _rates := 0.0         ## < 0 : raté d'allumage en cours (js/40w)
var _tour_roue := 0.0
var _claque := 0.0
var _passage_avant := false
var _aigu := 0.0          ## bruit passe-haut (claquement diesel, vapeur)
var _bruit_avant := 0.0
var crissement := 0.0     ## volume du crissement (0..1), lissé à chaque image comme js/40s
var _crisse := 0.0        ## même volume, lissé à l'échelle de l'échantillon
var _bp1 := 0.0           ## état du filtre passe-bande du crissement
var _bp2 := 0.0


func _ready() -> void:
	stream = FluxGenere.obtenir(FREQ, 0.12)
	unit_size = 8.0
	max_db = 3.0
	volume_db = VOLUME
	attenuation_filter_cutoff_hz = 20500.0


## Règle le type de moteur d'après le groupe motopropulseur et la fiche (eng.n = nombre de cylindres, 4 par défaut).
func regler_moteur(gmp: GroupeMotopropulseur, fiche: Dictionary) -> void:
	carburant = "electrique" if gmp.ev else ("diesel" if gmp.diesel else "essence")
	cylindres = int(fiche.get("eng", {}).get("n", 4))


func _bruit() -> float:
	# générateur pseudo-aléatoire très rapide (congruentiel) : −1..1
	_graine = (_graine * 1103515245 + 12345) & 0x7fffffff
	return float(_graine) / 1073741824.0 - 1.0


func _process(delta: float) -> void:
	var cible := clampf((glissement - 0.72) / 0.5, 0.0, 1.0) if vitesse > 2.5 else 0.0
	crissement += (cible - crissement) * (1.0 - exp(-10.0 * delta))
	# voiture silencieuse (moteur coupé, à l'arrêt) : on n'occupe pas le processeur à fabriquer du silence
	var silencieux := not actif and vitesse < 0.1 and _niveau < 0.001 and not klaxon
	var entendu := not silencieux and _entendu()
	_fondu = move_toward(_fondu, 1.0 if entendu else 0.0, delta / FONDU)
	volume_db = VOLUME + linear_to_db(maxf(_fondu, 0.001))
	if not entendu:                # le temps du fondu, on écoute la fin du tampon déjà fabriqué
		if playing and (silencieux or _fondu <= 0.0):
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


## Ce moteur s'entend : à portée de la caméra, et parmi les VOIX plus proches. Une petite avance va à ceux qui jouent déjà, pour ne pas
## changer sans cesse à égalité.
func _entendu() -> bool:
	var image := Engine.get_process_frames()
	if image != _image:
		_image = image
		_presents.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
		_elus.clear()
		for x: Array in _presents.slice(0, VOIX):
			_elus[x[1]] = true
		_presents.clear()
	var oreille := get_viewport().get_camera_3d()
	if du_joueur:
		_presents.append([-INF, get_instance_id()])
		return true
	var d := (oreille.global_position.distance_to(global_position) if oreille else 0.0) - (10.0 if playing else 0.0)
	if d > PORTEE:
		return false
	_presents.append([d, get_instance_id()])
	return _elus.has(get_instance_id())


## Fabrique n échantillons stéréo d'après l'état courant (aussi utilisé hors jeu pour enregistrer un WAV de démonstration).
func generer(n: int) -> PackedVector2Array:
	var tampon := PackedVector2Array()
	tampon.resize(n)
	var cible_niveau := 1.0 if actif else 0.0
	var dt := 1.0 / FREQ
	var electrique := carburant == "electrique"
	var diesel := carburant == "diesel"
	var rates_possibles := panne == "huile" or panne == "surchauffe" or panne == "batterie"
	if passage and not _passage_avant and not electrique:
		_claque = 1.0
	_passage_avant = passage
	# crissement des pneus (js/40s) : bruit passe-bande 1 100 à 2 000 Hz, volume selon le glissement au-delà de 0,72
	var f_crisse := 1100.0 + 900.0 * minf(1.0, vitesse / 20.0)
	var w0 := TAU * f_crisse * dt
	var amort := exp(-w0 / (2.0 * 3.2))           # résonateur à deux pôles, Q ≈ 3,2
	var a1 := 2.0 * amort * cos(w0)
	var a2 := -amort * amort
	for i in n:
		_niveau += (cible_niveau - _niveau) * 0.0004
		_charge_lisse += (charge - _charge_lisse) * 0.002
		_rpm_lisse += (rpm - _rpm_lisse) * 0.004
		_claque *= 1.0 - 16.0 * dt
		var b := _bruit()
		_aigu = b - _bruit_avant
		_bruit_avant = b
		var x := 0.0
		if _niveau > 0.001 and electrique:
			# onduleur : sifflement suivant la vitesse, léger bourdonnement à l'octave, rien à l'arrêt complet
			_phase_ev += (180.0 + vitesse * 38.0) * dt
			if _phase_ev > 1000.0:
				_phase_ev -= 1000.0
			var fort := 0.07 + 0.24 * _charge_lisse * minf(1.0, vitesse / 6.0)
			x = (sin(TAU * _phase_ev) + 0.25 * sin(2.0 * TAU * _phase_ev)) * fort * _niveau
			x += _aigu * 0.02 * _charge_lisse * _niveau
		elif _niveau > 0.001:
			var f := _rpm_lisse / 60.0 * float(cylindres) * 0.5 * (1.0 - 0.18 * sport)
			_phase += f * dt
			if _phase > 1000.0:
				_phase -= 1000.0
			var ph := _phase - floorf(_phase)
			x = 0.5 * sin(TAU * _phase) + (0.38 + 0.3 * sport) * sin(PI * _phase) + 0.2 * sin(2.0 * TAU * _phase) + 0.12 * sin(3.0 * TAU * _phase)
			# impulsion d'allumage : un petit claquement à chaque explosion, plus fort en charge
			var env := (1.0 - ph)
			env = env * env * env
			x += b * env * (0.18 + 0.5 * _charge_lisse)
			x = tanh(x * (1.2 + 1.8 * _charge_lisse))
			if limiteur:
				_hache += dt
				if fmod(_hache, 0.09) < 0.035:
					x *= 0.25
			# filtre passe-bas : s'ouvre avec le régime et la charge (plus fermé en diesel)
			var fc := (220.0 + _rpm_lisse * 0.12 + 500.0 * _charge_lisse) if diesel else (320.0 + _rpm_lisse * 0.2 + 1300.0 * _charge_lisse)
			fc -= 160.0 * sport
			var k := 1.0 - exp(-TAU * fc * dt)
			_filtre += k * (x - _filtre)
			x = _filtre * (0.55 + 0.45 * _charge_lisse) * (1.0 + 0.7 * sport)
			# claquement du diesel : bruit aigu rythmé par les injections
			if diesel:
				x += _aigu * env * env * (0.12 + 0.18 * _charge_lisse)
			# ratés : le moteur tousse par moments (huile, surchauffe, batterie)
			if rates_possibles:
				_rates -= dt
				if _rates < -0.06:
					_rates = 0.12 + float(_graine % 1000) / 1000.0 * 0.35
				if _rates < 0.0:
					x *= 0.25
			# claquement d'échappement au passage d'un rapport
			x += b * _claque * (0.25 + 0.35 * sport)
			x *= _niveau
		_crisse += (crissement - _crisse) * 0.002
		if _crisse > 0.002:
			var y := (1.0 - amort) * b + a1 * _bp1 + a2 * _bp2
			_bp2 = _bp1
			_bp1 = y
			x += y * _crisse * 0.9
		# vapeur qui siffle sous le capot (surchauffe), même au ralenti
		if panne == "surchauffe":
			x += _aigu * 0.06
		# vent et roulement (même moteur coupé, tant que la voiture roule) ; un pneu crevé bat à chaque tour de roue
		_vent += 0.08 * (b - _vent)
		_roul += 0.012 * (b - _roul)
		var v := vitesse
		var battement := 1.0
		if panne == "crevaison":
			_tour_roue += dt * v / 1.95
			battement = 1.0 + 2.5 * pow(maxf(0.0, sin(_tour_roue * TAU)), 6.0)
		x += _vent * minf(1.0, (v / 45.0) * (v / 45.0)) * 0.35 + _roul * minf(1.0, v / 25.0) * 0.9 * battement
		if klaxon:
			_phase_k1 += 415.0 * dt
			_phase_k2 += 523.0 * dt
			x += 0.18 * (signf(sin(TAU * _phase_k1)) + signf(sin(TAU * _phase_k2)))
		x = clampf(x * 0.6, -1.0, 1.0)
		tampon[i] = Vector2(x, x)
	return tampon
