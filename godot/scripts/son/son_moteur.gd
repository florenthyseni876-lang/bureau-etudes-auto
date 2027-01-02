class_name SonMoteur
extends AudioStreamPlayer3D
## Son de la voiture synthétisé en direct (aucun fichier son), comme js/40w-meca-son-moteur.js :
##  · moteur thermique : fréquence d'allumage = régime / 60 × cylindres / 2 (un 4 cylindres à 3 000 tr/min → 100 Hz) ;
##    dent de scie, triangle à l'octave en dessous (grondement) et carré à l'octave au-dessus, saturés puis filtrés : ce sont leurs
##    harmoniques qui font entendre un ralenti de 20 à 40 Hz ; le filtre s'ouvre avec le régime et la charge ; grain de combustion (bruit rythmé par les allumages), limiteur de régime haché ;
##  · diesel : claquement plus fort, filtre plus fermé ; échappement sport : plus grave, plus fort ;
##  · électrique : sifflement de l'onduleur proportionnel à la vitesse (180 Hz + 38 Hz par m/s), pas de moteur thermique ;
##  · claquement d'échappement au passage d'une boîte rapide ;
##  · crissement des pneus au-delà de la limite d'adhérence (js/40s) ;
##  · panne en mode dégradé (js/63b) : ratés du moteur (huile, surchauffe, batterie), vapeur qui siffle (surchauffe),
##    pneu crevé qui bat ;
##  · vent (monte avec le carré de la vitesse) et roulement des pneus ; klaxon à deux tons ; choc de tôle (`choquer`) ;
##  · vue intérieure (`a_bord`) : même force que dehors, étouffé par l'habitacle.

const FREQ := 22050.0
const PORTEE := 200.0     ## m : au-delà, le moteur est 28 dB plus bas qu'à côté, couvert par la ville ; on ne le fabrique pas
const VOIX := 4           ## moteurs fabriqués à la fois, les plus proches de l'oreille : les autres sont couverts par eux (2 à 3 ms chacun par bloc de son)

const VOLUME := -4.0       ## dB
const A_BORD := -6.0       ## dB : de si près, le son 3D est à son maximum ; sans cela la vue intérieure serait deux fois plus forte que la poursuite
const COUPURE_A_BORD := 1100.0   ## Hz : ce que l'habitacle laisse passer
const FONDU := 0.04        ## s : un moteur évincé s'éteint, un élu s'allume, sans claquement
# élus de l'image (identifiants seulement, aucun nœud retenu) : chacun se présente, les VOIX plus proches jouent à l'image suivante
static var _image := -1
static var _presents: Array = []
static var _elus := {}

var du_joueur := false    ## voiture conduite par le joueur : toujours entendue, où que soit la caméra
var a_bord := false       ## l'oreille est dans l'habitacle (réglé par la caméra)
var actif := false        ## moteur tournant (joueur au volant)
var rpm := 850.0
var charge := 0.0         ## 0..1 : pied sur l'accélérateur
var vitesse := 0.0        ## m/s
var limiteur := false
var frein := 0.0          ## 0..1 : pédale de frein ; plaquettes sur les disques, et pneus qui raclent quand on freine fort
var sol := "dur"          ## ce qu'il y a sous les roues : « dur », « herbe » ou « gravier » (réglé par PasJoueur pour la voiture conduite)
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
var _sous_grave := 0.0
var _bande := 0.0         ## second étage du filtre du moteur
var _habitacle := 0.0     ## filtres de l'habitacle, et leur dosage (0 dehors, 1 dedans)
var _habitacle2 := 0.0
var _dedans := 0.0
var _choc := 0.0          ## force du choc en cours, qui s'éteint
var _choc_t := 0.0
var _choc_f := 0.0
var _klaxon := 0.0        ## 0..1 : le klaxon s'établit et retombe en quelques millisecondes
var _vent := 0.0
var _roul := 0.0
var _pneu1 := 0.0
var _pneu2 := 0.0
var _trouble := 0.0
var _frein := 0.0
var _vite_au_frein := 0.0  ## allure au début du freinage : les pneus ne grincent qu'au bout d'un vrai freinage
var _bosse := 0.0         ## force du coup de trottoir en cours
var _bosse_t := 0.0
var _bosse_f := 0.0
var _levier_t := 9.0      ## s depuis le dernier geste sur le levier
var _levier_f := 0.0
var manuelle := false     ## boîte manuelle : on entend le levier, à bord
var _plaq1 := 0.0
var _plaq2 := 0.0
var _meuble := 0.0        ## 0 sur l'enrobé, 1 sur l'herbe ou le gravier
var _cailloux := 0.0
var _eclat := 0.0
var _eclat2 := 0.0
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
	manuelle = gmp.boite == "man"


func _bruit() -> float:
	# générateur pseudo-aléatoire très rapide (congruentiel) : −1..1
	_graine = (_graine * 1103515245 + 12345) & 0x7fffffff
	return float(_graine) / 1073741824.0 - 1.0


func _process(delta: float) -> void:
	var cible := clampf((glissement - 0.72) / 0.5, 0.0, 1.0) if vitesse > 2.5 else 0.0
	# fin d'un freinage fort : un grincement léger entre 25 et 4 km/h, pas au ralenti d'un parking
	_vite_au_frein = maxf(_vite_au_frein, vitesse) if frein > 0.1 else 0.0
	if frein > 0.75 and _vite_au_frein > 14.0:
		cible = maxf(cible, 0.2 * smoothstep(8.0, 5.0, vitesse) * smoothstep(0.6, 1.6, vitesse))
	crissement += (cible - crissement) * (1.0 - exp(-10.0 * delta))
	# voiture silencieuse (moteur coupé, à l'arrêt) : on n'occupe pas le processeur à fabriquer du silence
	var silencieux := not actif and vitesse < 0.1 and _niveau < 0.001 and not klaxon and _klaxon < 0.001 and _choc < 0.001 and _bosse < 0.001
	var entendu := not silencieux and _entendu()
	_fondu = move_toward(_fondu, 1.0 if entendu else 0.0, delta / FONDU)
	volume_db = VOLUME + (A_BORD if a_bord else 0.0) + linear_to_db(maxf(_fondu, 0.001))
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


## Fin de pause : le tampon reprend au milieu d'une onde ; il revient en fondu, sans claquer.
func _notification(quoi: int) -> void:
	if quoi == NOTIFICATION_UNPAUSED and playing:
		_fondu = 0.0
		volume_db = -60.0


## Choc de tôle, à la vitesse `v` (m/s) où les deux corps se sont heurtés. Un choc plus fort remplace celui qui s'éteint.
func choquer(v: float) -> void:
	var force := clampf(v / 12.0, 0.15, 1.0)
	if force > _choc:
		_choc = force
		_choc_t = 0.0


## Une roue monte sur un trottoir, ou en descend : `marche` (m), à la vitesse `v` (m/s). Rien au pas.
func cogner(marche: float, v: float) -> void:
	if v < 2.2:
		return
	var force := clampf((v - 1.5) / 11.0, 0.08, 1.0) * clampf(marche / 0.15, 0.4, 1.2)
	if force > _bosse * exp(-_bosse_t * 16.0):
		_bosse = force
		_bosse_t = 0.0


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
	if passage and not _passage_avant and manuelle and a_bord:
		_levier_t = 0.0
	_passage_avant = passage
	# crissement des pneus (js/40s) : bruit passe-bande 1 100 à 2 000 Hz, volume selon le glissement au-delà de 0,72
	var f_crisse := 1100.0 + 900.0 * minf(1.0, vitesse / 20.0)
	var w0 := TAU * f_crisse * dt
	var amort := exp(-w0 / (2.0 * 3.2))           # résonateur à deux pôles, Q ≈ 3,2
	var a1 := 2.0 * amort * cos(w0)
	var a2 := -amort * amort
	var cible_frein := frein * minf(1.0, vitesse / 9.0)
	var cible_meuble := 0.0 if sol == "dur" else 1.0
	var cible_cailloux := 1.0 if sol == "gravier" else 0.0
	var allure := minf(1.0, vitesse / 11.0)
	var pneus := 0.34 * minf(1.3, pow(vitesse / 30.0, 1.5))
	var k_grave := 1.0 - exp(-TAU * 70.0 * dt)
	var k_habitacle := 1.0 - exp(-TAU * COUPURE_A_BORD * dt)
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
			# plus il monte, plus il s'efface derrière les pneus : un son presque pur à 1 500 Hz fatigue vite
			var fort := (0.05 + 0.15 * _charge_lisse * minf(1.0, vitesse / 6.0)) / (1.0 + vitesse / 28.0)
			_trouble += 0.0008 * (b - _trouble)
			x = (sin(TAU * _phase_ev + 9.0 * _trouble) + 0.3 * sin(0.5 * TAU * _phase_ev) + 0.15 * sin(2.0 * TAU * _phase_ev)) * fort * _niveau
			x += _aigu * 0.02 * _charge_lisse * _niveau
		elif _niveau > 0.001:
			var f := _rpm_lisse / 60.0 * float(cylindres) * 0.5 * (1.0 - 0.18 * sport)
			_phase += f * dt
			if _phase > 1000.0:
				_phase -= 1000.0
			var ph := _phase - floorf(_phase)
			var ph_grave := _phase * 0.5 - floorf(_phase * 0.5)
			x = 0.5 * (2.0 * ph - 1.0) + (0.55 + 0.4 * sport) * (4.0 * absf(ph_grave - 0.5) - 1.0) + (0.12 if ph < 0.25 or ph >= 0.5 and ph < 0.75 else -0.12)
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
			# deux pôles, peu résonants : 12 dB par octave, un moteur qui monte haut ne devient pas strident
			var k := 2.0 * sin(PI * minf(fc, 2600.0) * dt)
			_filtre += k * _bande
			_bande += k * (x - _filtre - 1.1 * _bande)
			# sous 70 Hz, aucun petit haut-parleur ne rend rien : ce grave-là prendrait toute la place et le ralenti ne s'entendrait pas
			_sous_grave += k_grave * (_filtre - _sous_grave)
			x = (_filtre - _sous_grave) * (0.95 - 0.05 * _charge_lisse) * (1.0 + 0.7 * sport)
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
		# les pneus sur la chaussée, entre 200 et 700 Hz : ce qu'on entend d'abord à 90 km/h
		_pneu1 += 0.18 * (b - _pneu1)
		_pneu2 += 0.055 * (_pneu1 - _pneu2)
		x += (_pneu1 - _pneu2) * pneus * battement * (1.0 - 0.6 * _meuble)
		_frein += (cible_frein - _frein) * 0.0015
		if _frein > 0.002:      # souffle des plaquettes, 1 à 3 kHz ; au-delà des trois quarts de la pédale, la gomme racle
			_plaq1 += 0.5 * (b - _plaq1)
			_plaq2 += 0.22 * (_plaq1 - _plaq2)
			x += (_plaq1 - _plaq2) * _frein * 0.055 + (_pneu1 - _pneu2) * maxf(0.0, _frein - 0.7) * 0.9
		_meuble += (cible_meuble - _meuble) * 0.0004
		_cailloux += (cible_cailloux - _cailloux) * 0.0004
		if _meuble > 0.002 and allure > 0.01:
			# sol meuble : roulement sourd ; herbe qui frotte sous la caisse, ou cailloux projetés
			var pierre := b if absf(b) > lerpf(0.94, 0.965, _cailloux) else 0.0
			_eclat += lerpf(0.3, 0.55, _cailloux) * (pierre - _eclat)
			_eclat2 += 0.12 * (_eclat - _eclat2)
			x += _meuble * allure * (_roul * 1.6 + _vent * 0.5 + (_eclat - _eclat2) * lerpf(0.3, 1.0, _cailloux))
		# l'habitacle étouffe moteur, vent et pneus ; pas le klaxon ni les chocs
		if a_bord or _dedans > 0.001:
			_dedans += ((1.0 if a_bord else 0.0) - _dedans) * 0.001
			_habitacle += k_habitacle * (x - _habitacle)
			_habitacle2 += k_habitacle * (_habitacle - _habitacle2)
			x = lerpf(x, _habitacle2 * 1.1, _dedans)
		if klaxon or _klaxon > 0.001:
			_klaxon += ((1.0 if klaxon else 0.0) - _klaxon) * 0.006
			_phase_k1 += 415.0 * dt
			_phase_k2 += 523.0 * dt
			x += 0.18 * _klaxon * (signf(sin(TAU * _phase_k1)) + signf(sin(TAU * _phase_k2)))
		if _bosse > 0.001:      # coup de trottoir : suspension et pneu, sans tôle
			_bosse_t += dt
			_bosse_f += 0.09 * (b - _bosse_f)
			x += _bosse * minf(1.0, _bosse_t * 500.0) * (1.1 * sin(TAU * (78.0 + 40.0 * exp(-_bosse_t * 40.0)) * _bosse_t) * exp(-_bosse_t * 19.0) + 3.0 * _bosse_f * exp(-_bosse_t * 24.0))
			if _bosse_t > 0.4:
				_bosse = 0.0
		if _levier_t < 0.3:     # levier : sortie du rapport, puis verrouillage du suivant
			_levier_t += dt
			var u := _levier_t if _levier_t < 0.15 else _levier_t - 0.15
			_levier_f += 0.4 * (b - _levier_f)
			x += (_levier_f * 0.5 + 0.12 * sin(TAU * 240.0 * u)) * minf(1.0, u * 900.0) * exp(-u * 95.0) * (2.0 if _levier_t < 0.15 else 2.8)
		# choc : coup sourd, tôle qui se froisse, éclats
		if _choc > 0.001:
			_choc_t += dt
			_choc_f += 0.22 * (b - _choc_f)
			x += _choc * minf(1.0, _choc_t * 900.0) * (1.1 * sin(TAU * (62.0 + 50.0 * exp(-_choc_t * 30.0)) * _choc_t) * exp(-_choc_t * 14.0) + 3.2 * _choc_f * exp(-_choc_t * 10.0) + 0.5 * _aigu * exp(-_choc_t * 16.0))
			if _choc_t > 0.6:
				_choc = 0.0
		x = clampf(x * 0.6, -1.0, 1.0)
		tampon[i] = Vector2(x, x)
	return tampon
