class_name Ambiance
extends AudioStreamPlayer
## Ambiance sonore selon le lieu (js/40x-meca-ambiance.js), synthétisée en code, en deux parties :
##
## 1. L'analyse du lieu (4 fois par seconde) : un poids (0..1) par lieu sonore — ville, pavillons, industrie (usines et
##    terrain industriel, Port-Neuf), campagne (Valcombe, Corniche, entre les régions), autoroute (et nationales, à moitié), commissariat,
##    atelier (dans un garage ou une usine), concession (dans un hall), logement — avec des transitions douces, plus l'heure
##    (nuit, trafic, heures de travail) et la voiture (au volant, vitesse). Voir `analyser(x, z, o)`.
## 2. Le mélange : des COUCHES continues (rumeur de la ville, rumeur de nuit, grillons, industrie, fond d'atelier, radio,
##    hall, vent de la vitesse) dont le volume suit les poids en fondu (≈ 1,4 s) ; des ÉVÉNEMENTS tirés au hasard selon
##    le lieu et l'heure (processus de Poisson : oiseaux, pigeons, klaxons, voitures qui passent, voix, chien, chouette,
##    compresseur, clé à chocs, cliquet, outil qui tombe, marteau) ; des SOURCES SPATIALISÉES (portes des garages : outils
##    au loin ; chantier du terrain industriel).
##
## Bus audio (créés au lancement) : « Ambiance » → Master ; « AmbianceExterieur » (passe-bas : étouffé au volant et à
## l'intérieur) et « AmbianceInterieur » (réverbération des locaux) → Ambiance. Les sons sont calculés une fois, dans un
## fil d'arrière-plan (SyntheAmbiance) : le coût par image se limite à l'analyse et aux fondus.
##
## jeu.gd règle `nuit` et `dedans` à chaque image (compatibilité) ; tout le reste est calculé ici.
## API : niveau (0..1, réglage « Ambiance », 0,8 par défaut), pret, analyser(x, z, o), etat(), enregistrer(lieu, s, chemin).

signal sons_prets

const LIEUX := ["ville", "pavillons", "campagne", "autoroute", "industrie", "commissariat", "atelier", "concession", "logement"]
const DEHORS := ["ville", "pavillons", "campagne", "industrie", "commissariat"]      ## ce que couvre en partie le flot d'une route rapide
const PAS_ANALYSE := 0.25
const FONDU := 1.4
const MAX_EVENEMENTS := 8
## Événements : nom → [cadence par minute dans chaque lieu, [a, b, moment] : facteur a + b × moment (voir `_moments`), volume (dB)]. Cadences de js/40x.
const EVENEMENTS := {
	"oiseau": [{"ville": 2.5, "pavillons": 2.0}, [0.0, 1.0, "oiseaux"], -15.0], "pigeon": [{"ville": 2.0, "industrie": 0.6, "commissariat": 0.8}, [1.0, -1.0, "nuit"], -18.0],
	"moineau": [{"ville": 2.5, "pavillons": 4.0, "campagne": 3.0}, [0.0, 1.0, "oiseaux"], -19.0], "pinson": [{"ville": 0.5, "pavillons": 2.5, "campagne": 4.0}, [0.0, 1.0, "oiseaux"], -20.0],
	"merle": [{"ville": 0.8, "pavillons": 2.5, "campagne": 3.0}, [0.0, 1.0, "oiseaux"], -18.0], "mesange": [{"pavillons": 2.0, "campagne": 2.5}, [0.0, 1.0, "oiseaux"], -21.0],
	"rougegorge": [{"pavillons": 1.5, "campagne": 2.0}, [0.0, 1.0, "oiseaux"], -21.0],
	"klaxon": [{"ville": 0.9, "commissariat": 0.3}, [0.0, 1.0, "trafic"], -22.0], "passage": [{"ville": 4.0, "pavillons": 1.4, "industrie": 1.5, "commissariat": 3.0}, [0.0, 1.0, "trafic"], -16.0],
	"voiture_rapide": [{"autoroute": 16.0}, [0.2, 0.8, "trafic"], -12.0], "camion": [{"autoroute": 4.0, "industrie": 1.0}, [0.4, 0.6, "trafic"], -12.0],
	"voiture_route": [{"campagne": 0.8}, [0.0, 1.0, "trafic"], -17.0],
	"pas": [{"ville": 2.5, "pavillons": 0.5, "commissariat": 1.5}, [1.0, -0.75, "nuit"], -27.0], "voix": [{"ville": 2.0, "pavillons": 0.4, "commissariat": 1.0}, [1.0, -0.7, "nuit"], -22.0],
	"chien": [{"pavillons": 0.8, "campagne": 0.4, "ville": 0.25}, [0.6, 0.7, "nuit"], -22.0], "chouette": [{"pavillons": 0.4, "campagne": 0.7, "ville": 0.15}, [0.0, 1.0, "nuit"], -21.0],
	"tondeuse": [{"pavillons": 0.35}, [0.0, 1.0, "jardin"], -25.0], "vache": [{"campagne": 0.8}, [1.0, -0.7, "nuit"], -22.0], "tracteur": [{"campagne": 0.35}, [0.0, 1.0, "travail"], -22.0],
	"presse": [{"industrie": 1.0}, [0.25, 0.75, "travail"], -19.0], "metal": [{"industrie": 2.5, "atelier": 1.5}, [0.35, 0.65, "travail"], -24.0], "marteau": [{"industrie": 1.0}, [0.0, 1.0, "travail"], -16.0],
	"mouette": [{"industrie": 3.0}, [0.0, 1.0, "mer"], -21.0],
	"compresseur": [{"atelier": 0.8}, [0.0, 1.0, "travail"], -14.0], "cle_a_chocs": [{"atelier": 2.0}, [0.0, 1.0, "travail"], -12.0], "cliquet": [{"atelier": 2.5}, [0.0, 1.0, "travail"], -14.0],
	"chute_outil": [{"atelier": 0.6}, [0.0, 1.0, "travail"], -12.0],
	"pas_carrelage": [{"concession": 2.0}, [0.0, 1.0, "travail"], -28.0], "voix_hall": [{"concession": 1.2}, [0.0, 1.0, "travail"], -24.0], "voisin": [{"logement": 0.5}, [1.0, -0.6, "nuit"], -26.0],
	"radio_police": [{"commissariat": 2.0}, [1.0, 0.0, "nuit"], -23.0], "portiere": [{"commissariat": 1.0, "ville": 0.5, "pavillons": 0.4}, [0.3, 0.7, "trafic"], -23.0],
}
const SEULS := ["tondeuse", "tracteur", "compresseur", "presse"]      ## jamais deux à la fois : longs et reconnaissables
const INTERIEURS := ["atelier", "concession", "logement"]
## Couches : celles de la ville d'abord (calculées en premier, la partie commence en ville), puis celles des autres lieux.
const COUCHES := ["rumeur_ville", "rumeur_nuit", "grillons", "industrie", "atelier", "radio", "hall", "vent"]
const COUCHES_LIEUX := ["air", "feuillage", "flot", "frigo"]
const CONTINUES := ["eau", "terrasse"]      ## sources posées dans le monde : fontaines, terrasses de café
const DE_LA_VILLE := ["oiseau", "pigeon", "klaxon", "passage", "voix", "chien", "chouette", "compresseur", "cle_a_chocs", "cliquet", "chute_outil", "marteau"]      ## SyntheAmbiance ; les autres : SyntheLieux
const COTES := ["AmbianceExterieur", "AmbianceGauche", "AmbianceDroite"]
const FORCES_CONTINUES := {"eau": 0.4, "terrasse": 0.4}
const VARIANTES := 3
## Bruits qui reviennent le plus en dix minutes : six variantes, les autres trois.
const NOMBREUX := ["oiseau", "pigeon", "moineau", "pinson", "merle", "mesange", "rougegorge", "pas", "voix", "passage", "voiture_rapide", "cliquet", "cle_a_chocs"]
const VILLE := Rect2(-310, -310, 620, 620)
const REGIONS := {"banlieue": "pavillons", "campagne": "campagne", "montagne": "campagne", "port": "industrie"}
const BRUME_ROUTE := 300.0       ## m : au-delà, une route rapide ne s'entend plus
const EN_PAUSE := 0.4            ## menu ou panneau ouvert : la ville continue, plus bas (js/40x : volumeFinal)

var nuit := 0.0
var dedans := false
var niveau := 0.8                ## réglage « Ambiance » (js/40x : bea.meca.ambiance)
var pret := false                ## les sons sont calculés
var poids := {}                  ## dernière analyse : lieu → 0..1
var interieur := 0.0             ## 0 dehors … 1 dedans
var dominant := "ville"
var cout_ms := 0.0               ## temps moyen de _process (ms)
var bus_ambiance := -1
var bus_exterieur := -1
var bus_interieur := -1

var _sons := {}                  ## nom → AudioStreamWAV (événements : nom_0, nom_1…)
var _couches := {}               ## nom → {lecteur, cible, gain}
var _lecteurs: Array[AudioStreamPlayer] = []
var _sources: Array[AudioStreamPlayer3D] = []
var _continues := {}             ## « eau », « terrasse » → lecteur posé sur la plus proche
var _routes := {}                ## case de 100 m → points des routes rapides [x, z, 1 autoroute ou 2 nationale]…
var _hameaux: Array[Rect2] = []
var _fontaines: Array[Vector2] = []
var _dernieres := {}             ## dernière variante jouée de chaque événement : jamais deux fois la même de suite
var _minuterie := 0.0
var _etat_lieu := {}
var _rng := RandomNumberGenerator.new()
var _passe_bas: AudioEffectLowPassFilter
var _cout_cumule := 0.0
var _images := 0
var _pause := 1.0


## Calcul des sons : statique, car le fil ne doit toucher à aucun nœud (la partie peut se fermer pendant le calcul).
## Une partie fermée l'interrompt entre deux sons ; la suivante le reprend où il en était.
static var _cache := {}          ## sons déjà calculés (une nouvelle partie n'a pas à les recalculer)
static var _synthe: SyntheAmbiance
static var _cache_lieux := {}    ## second lot : sons des autres lieux ; lu par la partie une fois `_complet_lieux` vrai
static var _complet := false
static var _complet_lieux := false
static var _arret := false
static var _tache := -1
static var calcul := true        ## faux dans les essais qui n'écoutent rien : douze secondes de calcul par partie lancée


func _ready() -> void:
	_rng.seed = 40
	process_mode = Node.PROCESS_MODE_ALWAYS
	_creer_bus()
	_lire_le_monde.call_deferred()
	if _complet:
		_installer_sons.call_deferred()
	if calcul and not _complet_lieux and _tache < 0:
		_arret = false
		_tache = WorkerThreadPool.add_task(_calculer_sons, false, "Sons d'ambiance")


## Le fil d'arrière-plan s'arrête avec la partie (au plus la durée d'un son).
func _exit_tree() -> void:
	if _tache >= 0:
		_arret = true
		WorkerThreadPool.wait_for_task_completion(_tache)
		_tache = -1


# ═══════════ Bus ═══════════

func _creer_bus() -> void:
	bus_ambiance = _bus("Ambiance", "Master")
	bus_exterieur = _bus("AmbianceExterieur", "Ambiance")
	bus_interieur = _bus("AmbianceInterieur", "Ambiance")
	if AudioServer.get_bus_effect_count(bus_exterieur) == 0:
		_passe_bas = AudioEffectLowPassFilter.new()
		_passe_bas.cutoff_hz = 18000.0
		AudioServer.add_bus_effect(bus_exterieur, _passe_bas)
	else:
		_passe_bas = AudioServer.get_bus_effect(bus_exterieur, 0) as AudioEffectLowPassFilter
	if AudioServer.get_bus_effect_count(bus_interieur) == 0:
		var r := AudioEffectReverb.new()
		r.room_size = 0.55
		r.damping = 0.6
		r.wet = 0.22
		r.dry = 0.9
		AudioServer.add_bus_effect(bus_interieur, r)
	for q: Array in [["AmbianceGauche", -0.55], ["AmbianceDroite", 0.55]]:
		var i := _bus(q[0], "AmbianceExterieur")
		if AudioServer.get_bus_effect_count(i) == 0:
			var pan := AudioEffectPanner.new()
			pan.pan = q[1]
			AudioServer.add_bus_effect(i, pan)
	_limiter()


## Limiteur de la sortie : plusieurs sons forts ensemble (moteur, klaxon, sirène) ne saturent pas, à n'importe quel volume.
func _limiter() -> void:
	for i in AudioServer.get_bus_effect_count(0):
		if AudioServer.get_bus_effect(0, i) is AudioEffectHardLimiter:
			return
	var l := AudioEffectHardLimiter.new()
	l.ceiling_db = -0.5
	AudioServer.add_bus_effect(0, l, 0)


func _bus(nom: String, vers: String) -> int:
	var i := AudioServer.get_bus_index(nom)
	if i < 0:
		AudioServer.add_bus()
		i = AudioServer.bus_count - 1
		AudioServer.set_bus_name(i, nom)
	AudioServer.set_bus_send(i, vers)
	return i


# ═══════════ Calcul des sons (fil d'arrière-plan) ═══════════

## Un petit lot de sons par tâche, le reste au tour suivant (_process). D'un seul bloc (5 s, trois fois plus sur un petit ordinateur), il
## occupait le seul fil d'arrière-plan d'une machine à deux cœurs : les modèles de voitures attendaient derrière, clients compris.
const LOT_MS := 120
static var _lieux: SyntheLieux

static func _calculer_sons() -> void:
	var debut := Time.get_ticks_msec()
	if _synthe == null:
		_synthe = SyntheAmbiance.new(1977)
	if not _complet:
		for x: Array in _sons_de_la_ville():
			if _cache.has(x[0]):
				continue
			if Time.get_ticks_msec() - debut >= LOT_MS or not _un_son(_cache, x[0], x[1]):
				return
		_complet = true
		return
	if _lieux == null or _cache_lieux.is_empty():
		_lieux = SyntheLieux.new(2027)
	for x: Array in _sons_des_lieux():
		if _cache_lieux.has(x[0]):
			continue
		if Time.get_ticks_msec() - debut >= LOT_MS or not _un_son(_cache_lieux, x[0], x[1]):
			return
	_lieux = null
	_complet_lieux = true


static func _sons_de_la_ville() -> Array:
	var l := []
	for nom: String in COUCHES:
		l.append([nom, func() -> AudioStreamWAV: return SyntheAmbiance.wav(_synthe.call(nom), true)])
	for nom: String in DE_LA_VILLE:
		for k in variantes(nom):
			l.append(["%s_%d" % [nom, k], func() -> AudioStreamWAV: return SyntheAmbiance.wav(_synthe.call(nom))])
	for nom: String in ["porte_bus_ouvre", "porte_bus_ferme"]:
		l.append([nom, func() -> AudioStreamWAV: return SyntheAmbiance.wav(_synthe.porte_bus(nom == "porte_bus_ferme"))])
	return l


static func _sons_des_lieux() -> Array:
	var l := []
	for genre: String in SonsTrafic.VOLUMES:
		l.append(["trafic_" + genre, func() -> AudioStreamWAV: return SyntheAmbiance.wav(_lieux.moteur_trafic(genre), true)])
	for sol: String in PasJoueur.SOLS:
		for k in PasJoueur.PAR_SOL:
			l.append(["pas_%s_%d" % [sol, k], func() -> AudioStreamWAV: return SyntheAmbiance.wav(_lieux.pas_sur(sol))])
	for nom: String in COUCHES_LIEUX + CONTINUES:
		l.append([nom, func() -> AudioStreamWAV: return SyntheAmbiance.wav(_lieux.call(nom), true)])
	for nom: String in EVENEMENTS:
		if nom not in DE_LA_VILLE:
			for k in variantes(nom):
				l.append(["%s_%d" % [nom, k], func() -> AudioStreamWAV: return SyntheAmbiance.wav(_lieux.call(nom))])
	return l


## Calcule un son s'il manque ; faux si la partie se ferme.
static func _un_son(lot: Dictionary, cle: String, calcul: Callable) -> bool:
	if _arret:
		return false
	if not lot.has(cle):
		lot[cle] = calcul.call()
	return true


## Un son déjà calculé, pour un lecteur placé ailleurs que dans l'ambiance (portes du bus, circulation, pas) ; null tant que le fil ne l'a pas fini.
static func son(nom: String) -> AudioStreamWAV:
	if _complet and _cache.has(nom):
		return _cache[nom]
	return _cache_lieux.get(nom) if _complet_lieux else null


func _couche(nom: String, flux: AudioStreamWAV) -> void:
	var l := AudioStreamPlayer.new()
	l.name = "Couche_" + nom
	l.stream = flux
	l.bus = "AmbianceInterieur" if nom in ["atelier", "radio", "hall", "frigo"] else ("Ambiance" if nom == "vent" else "AmbianceExterieur")
	l.volume_db = -80.0
	add_child(l)
	l.play(_rng.randf() * 5.0)
	_couches[nom] = {"lecteur": l, "cible": 0.0, "gain": 0.0, "derive": 1.0, "vers": 1.0}


## Les autres lieux, dès que le fil les a finis (quelques secondes après la ville).
func _installer_lieux() -> void:
	_sons.merge(_cache_lieux)
	for nom: String in COUCHES_LIEUX:
		_couche(nom, _sons[nom])
	for nom: String in CONTINUES:
		var l := AudioStreamPlayer3D.new()
		l.name = "Continue_" + nom
		l.stream = _sons[nom]
		l.bus = "AmbianceExterieur"
		l.unit_size = 5.0
		l.max_distance = 45.0
		l.volume_db = -80.0
		get_parent().add_child.call_deferred(l)
		_continues[nom] = l
	var jeu := get_parent() as Jeu
	if jeu:
		jeu.add_child.call_deferred(SonsTrafic.new(jeu))
		jeu.add_child.call_deferred(PasJoueur.new(jeu))


func _installer_sons() -> void:
	_sons = _cache.duplicate()
	for nom: String in COUCHES:
		_couche(nom, _sons[nom])
	for i in MAX_EVENEMENTS:
		var l := AudioStreamPlayer.new()
		l.name = "Evenement%d" % i
		add_child(l)
		_lecteurs.append(l)
	for i in 2:
		var l := AudioStreamPlayer3D.new()
		l.name = "Source%d" % i
		l.bus = "AmbianceExterieur"
		l.unit_size = 8.0
		l.max_distance = 60.0
		l.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
		get_parent().add_child.call_deferred(l)
		_sources.append(l)
	pret = true
	sons_prets.emit()


# ═══════════ Analyse du lieu (js/40x : analyser) ═══════════

static func _lisse(a: float, b: float, x: float) -> float:
	var t := clampf((x - a) / (b - a), 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)


## Profondeur signée du point dans un rectangle (> 0 dedans, < 0 dehors : distance au bord).
static func _profondeur(p: Vector2, r: Rect2) -> float:
	var dx := minf(p.x - r.position.x, r.end.x - p.x)
	var dz := minf(p.y - r.position.y, r.end.y - p.y)
	if dx >= 0.0 and dz >= 0.0:
		return minf(dx, dz)
	var ex := maxf(0.0, maxf(r.position.x - p.x, p.x - r.end.x))
	var ez := maxf(0.0, maxf(r.position.y - p.y, p.y - r.end.y))
	return -Vector2(ex, ez).length()


## Routes rapides, hameaux et fontaines, relevés une fois.
func _lire_le_monde() -> void:
	if Regions.instance == null:
		return
	var reseau := Regions.instance.reseau
	for e in reseau.troncons:
		if e.classe not in ["autoroute", "nationale"]:
			continue
		var s := 0.0
		while s <= float(e.longueur):
			var q := (e.chemin as Chemin).point(s)
			var cle := Vector2i(floori(q.x / 100.0), floori(q.y / 100.0))
			if not _routes.has(cle):
				_routes[cle] = []
			(_routes[cle] as Array).append(Vector3(q.x, q.y, 1.0 if e.classe == "autoroute" else 2.0))
			s += 15.0
	for h in Campagne.HAMEAUX:
		var e := reseau.troncon_id(h.e)
		_hameaux.append(Campagne._boite_hameau(reseau, h))
		_fontaines.append((e.chemin as Chemin).pos(h.place, float(e.c.demi) + 12.0))
	_fontaines.append(PlacesValcombe.FONTAINE)


## Distances à l'autoroute (x) et à la nationale (y) les plus proches, BRUME_ROUTE au plus.
func _distances_routes(p: Vector2) -> Vector2:
	var r := Vector2(BRUME_ROUTE, BRUME_ROUTE)
	var c := Vector2i(floori(p.x / 100.0), floori(p.y / 100.0))
	for i in range(-3, 4):
		for j in range(-3, 4):
			for q: Vector3 in _routes.get(c + Vector2i(i, j), []):
				var d := p.distance_to(Vector2(q.x, q.y))
				if q.z < 1.5:
					r.x = minf(r.x, d)
				else:
					r.y = minf(r.y, d)
	return r


## Dans un logement ou une usine visités : « logement », « atelier », sinon "".
static func _salle(jeu: Jeu) -> String:
	var car := jeu.get_meta("carriere", null) as Carriere if jeu else null
	if car == null:
		return ""
	return "logement" if car.logis and car.logis.dedans != "" else ("atelier" if car.usines and car.usines.dedans != "" else "")


## Facteurs selon l'heure (js/40x : horaires) : 0 à 1 environ.
static func _moments(h: float, nuit_: float, mer: float) -> Dictionary:
	var aube := _lisse(5.3, 6.5, h) * (1.0 - _lisse(7.5, 9.0, h)) + 0.5 * _lisse(18.5, 19.5, h) * (1.0 - _lisse(20.3, 21.3, h))
	var travail := _lisse(7.5, 8.2, h) * (1.0 - _lisse(18.5, 19.3, h))
	return {"nuit": nuit_, "oiseaux": (1.0 - nuit_) * (0.7 + 1.3 * aube), "travail": travail, "jardin": _lisse(9.0, 9.8, h) * (1.0 - _lisse(18.5, 19.5, h)), "mer": mer * (1.0 - 0.8 * nuit_)}


## Analyse d'un point : {poids: {lieu: 0..1}, int, nuit, trafic, travail, montagne, dominant, au_volant, vitesse, moments, sources, continues}.
## o : {heure (h décimale), nuit, au_volant, vitesse (km/h), salle} ; par défaut, l'état du jeu.
func analyser(x: float, z: float, o: Dictionary = {}) -> Dictionary:
	var h: float = o.get("heure", Partie.minute / 60.0)
	var p := Vector2(x, z)
	var w := {}
	for l: String in LIEUX:
		w[l] = 0.0
	# extérieurs : la ville, des pavillons vers ses bords (rangées de maisons des îlots) ; les régions, fondues sur 60 m de part et d'autre de leur bord ;
	# la campagne entre elles
	var en_ville := _lisse(-60.0, 60.0, _profondeur(p, VILLE))
	w.pavillons = 0.45 * _lisse(110.0, 175.0, maxf(absf(x), absf(z))) * en_ville
	w.ville = en_ville - w.pavillons
	var somme := en_ville
	var montagne := 0.0
	var mer := 0.0
	if Regions.instance:
		for r in Regions.instance.regions:
			var k := _lisse(-60.0, 60.0, _profondeur(p, r.boite))
			if k <= 0.0 or not REGIONS.has(r.id):
				continue
			w[REGIONS[r.id]] += k
			somme += k
			montagne = maxf(montagne, k if r.id == "montagne" else 0.0)
			mer = maxf(mer, k if r.id == "port" else 0.0)
	w.campagne += maxf(0.0, 1.0 - somme)
	for b in _hameaux:
		var k := _lisse(-30.0, 20.0, _profondeur(p, b))
		w.pavillons += 0.5 * k * w.campagne
		w.campagne *= 1.0 - 0.4 * k
	# l'industrie près des usines de la ville
	for q in Monde.zones():
		if (q.type == "usine" or q.type == "terrain") and en_ville > 0.0:
			var ind := 0.8 * _lisse(-70.0, -15.0, _profondeur(p, Monde.emprise(q)))
			if ind > w.industrie:
				var k := (1.0 - ind) / maxf(1e-6, 1.0 - w.industrie)
				for l: String in ["ville", "pavillons", "campagne"]:
					w[l] *= k
				w.industrie = ind
	var poste := 0.7 * (1.0 - _lisse(15.0, 55.0, p.distance_to(Commissariat.CENTRE)))
	for l: String in DEHORS:
		w[l] *= 1.0 - poste
	w.commissariat = poste
	# autoroute, et nationales à moitié : le flot couvre en partie le reste
	var d_routes := _distances_routes(p)
	var flot := maxf(1.0 - _lisse(30.0, 230.0, d_routes.x), 0.45 * (1.0 - _lisse(12.0, 110.0, d_routes.y)))
	for l: String in DEHORS:
		w[l] *= 1.0 - 0.65 * flot
	w.autoroute = flot
	# intérieurs : garages (atelier), halls des concessions ; le poids se fond sur 2 m après la porte
	var dedans_poids := 0.0
	var lieu_int := ""
	var radio := false
	for q in Monde.zones():
		var r := Rect2()
		var lieu := ""
		if q.type == "garage":
			r = Monde.emprise(q).grow(-0.3)
			lieu = "atelier"
		elif q.has("concession"):
			var pl := Monde.plan_concession(q.concession)
			var a := Monde.local_concession(q.concession, pl.sx0, pl.zb0)
			var b := Monde.local_concession(q.concession, pl.sx1, pl.zb1)
			r = Rect2(Vector2(minf(a.x, b.x), minf(a.z, b.z)), Vector2(absf(b.x - a.x), absf(b.z - a.z)))
			lieu = "concession"
		else:
			continue
		var d := _lisse(-0.5, 2.0, _profondeur(p, r))
		if d > dedans_poids:
			dedans_poids = d
			lieu_int = lieu
			radio = q.type == "garage" and bool(GarageStyles.de(q.id).get("desordre", false))
	if o.get("salle", "") != "":      # loin sous la ville : ce qui entoure ce point n'y compte pas
		lieu_int = o.salle
		dedans_poids = 1.0
		radio = false
	if lieu_int != "":
		for l: String in DEHORS + ["autoroute"]:
			w[l] *= 1.0 - dedans_poids * 0.85
		w[lieu_int] = dedans_poids
	var n: float = o.get("nuit", nuit)
	var trafic := 0.35 + 0.65 * (_lisse(6.0, 8.0, h) * (1.0 - _lisse(20.0, 23.0, h))) + 0.2 * (exp(-pow((h - 8.3) / 1.2, 2.0)) + exp(-pow((h - 18.0) / 1.4, 2.0)))
	var moments := _moments(h, n, mer)
	var travail: float = moments.travail
	moments.trafic = clampf(trafic, 0.0, 1.0)
	var dom := "ville"
	for l: String in LIEUX:
		if w[l] > w[dom]:
			dom = l
	# sources ponctuelles : porte de garage la plus proche (outils au loin), chantier du terrain industriel
	var sources: Array = []
	if dedans_poids < 0.5:
		var meilleure := {}
		for q in Monde.zones_du_type("garage"):
			var porte: Vector2 = q.porte
			var dd := porte.distance_to(p)
			if dd < 40.0 and (meilleure.is_empty() or dd < float(meilleure.d)):
				meilleure = {"type": "atelier", "x": porte.x, "z": porte.y, "d": dd}
		if not meilleure.is_empty():
			sources.append(meilleure)
		var t := Monde.zone("terrain")
		var dt := Vector2(t.x, t.z).distance_to(p)
		if dt < 60.0:
			sources.append({"type": "chantier", "x": t.x, "z": t.z, "d": dt})
	var continues := {}
	if dedans_poids < 0.5:
		for f in _fontaines:
			if f.distance_to(p) < 40.0:
				continues.eau = f
		var mieux := 30.0
		for t in _terrasses():
			if t.distance_to(p) < mieux and n < 0.95:
				mieux = t.distance_to(p)
				continues.terrasse = t
		if poste > 0.0:
			sources.append({"type": "commissariat", "x": Commissariat.CENTRE.x, "z": Commissariat.CENTRE.y - 6.0, "d": p.distance_to(Commissariat.CENTRE)})
	return {"montagne": montagne, "moments": moments, "continues": continues, "poids": w, "int": dedans_poids, "nuit": n, "trafic": clampf(trafic, 0.0, 1.2), "travail": travail, "dominant": dom,
		"radio": radio, "au_volant": bool(o.get("au_volant", false)), "vitesse": float(o.get("vitesse", 0.0)), "sources": sources}


## Tables de café de la ville et des villages déjà construits.
func _terrasses() -> Array[Vector2]:
	var l: Array[Vector2] = []
	var jeu := get_parent() as Jeu
	for liste: Array in [jeu.ville.mobilier.places if jeu and jeu.ville else [], Regions.instance.places() if Regions.instance else []]:
		for q: Dictionary in liste:
			if q.genre == "terrasse":
				l.append(Vector2(q.pos.x, q.pos.z))
	return l


# ═══════════ Mélange ═══════════

func _process(delta: float) -> void:
	var debut := Time.get_ticks_usec()
	if _tache >= 0 and WorkerThreadPool.is_task_completed(_tache):
		WorkerThreadPool.wait_for_task_completion(_tache)
		_tache = -1
		if not _complet_lieux:
			_tache = WorkerThreadPool.add_task(_calculer_sons, false, "Sons d'ambiance")
	if not pret:
		if _complet:
			_installer_sons()
		return
	if _complet_lieux and _continues.is_empty():
		_installer_lieux()
	var jeu := get_parent() as Jeu
	_minuterie -= delta
	if _minuterie <= 0.0:
		_minuterie = PAS_ANALYSE
		var oreille := _oreille(jeu)
		var v := jeu.voiture_conduite if jeu and jeu.mode == "volant" else null
		_etat_lieu = analyser(oreille.x, oreille.z, {"au_volant": v != null, "vitesse": v.vitesse_kmh() if v else 0.0, "salle": _salle(jeu)})
		_appliquer(_etat_lieu)
		_tirer_evenements(_etat_lieu)
		_placer_sources(_etat_lieu)
		_placer_continues(_etat_lieu)
	# fondus des couches (≈ 1,4 s)
	var k := 1.0 - exp(-delta / FONDU)
	for nom: String in _couches:
		var c: Dictionary = _couches[nom]
		c.gain = lerpf(float(c.gain), float(c.cible), k)
		var l: AudioStreamPlayer = c.lecteur
		# une dérive lente, propre à chaque couche : la boucle ne revient jamais tout à fait pareille
		if absf(float(c.derive) - float(c.vers)) < 0.01:
			c.vers = _rng.randf_range(0.68, 1.0)
		c.derive = move_toward(float(c.derive), float(c.vers), delta * 0.07)
		l.volume_db = linear_to_db(maxf(float(c.gain) * float(c.derive), 0.0001))
	_pause = move_toward(_pause, _niveau_pause(), delta * 3.0)
	AudioServer.set_bus_volume_db(bus_ambiance, linear_to_db(maxf(niveau * _pause, 0.0001)))
	_cout_cumule += (Time.get_ticks_usec() - debut) / 1000.0
	_images += 1
	if _images >= 60:
		cout_ms = _cout_cumule / _images
		_cout_cumule = 0.0
		_images = 0


## 1 en jeu, EN_PAUSE dans un menu, 0 dans le Bureau d'études, qui couvre la ville.
func _niveau_pause() -> float:
	if not get_tree().paused:
		return 1.0
	return 0.0 if get_tree().get_first_node_in_group("ecran_be") else EN_PAUSE


func _oreille(jeu: Jeu) -> Vector3:
	var cam := get_viewport().get_camera_3d()
	if cam:
		return cam.global_position
	if jeu:
		return jeu.pieton.global_position
	return Vector3.ZERO


func _appliquer(e: Dictionary) -> void:
	var w: Dictionary = e.poids
	var n: float = e.nuit
	var jour := 1.0 - n
	poids = w
	interieur = e.int
	dominant = e.dominant
	var ext: float = w.ville + w.pavillons + 0.5 * w.commissariat
	_cible("rumeur_ville", (w.ville + w.pavillons * 0.5) * (0.25 + 0.55 * jour) * float(e.trafic))
	_cible("rumeur_nuit", ext * n * 0.45)
	_cible("grillons", n * (w.campagne + w.pavillons * 0.9 + w.ville * 0.25) * 0.2)
	_cible("air", 0.16 * (0.5 * w.ville + w.pavillons + 1.2 * w.campagne + 0.5 * w.autoroute + 0.6 * w.industrie + 0.8 * w.commissariat) * (1.0 - 0.3 * n))
	_cible("feuillage", 0.26 * (w.campagne * (0.7 + 0.5 * float(e.montagne)) + 0.45 * w.pavillons + 0.1 * w.ville))
	_cible("flot", 0.5 * float(w.autoroute) * (0.3 + 0.7 * float(e.trafic)))
	_cible("frigo", 0.12 * float(w.logement))
	_cible("industrie", float(w.industrie) * 0.7)
	_cible("atelier", float(w.atelier) * 0.35)
	_cible("radio", float(w.atelier) * 0.16 * float(e.travail) if e.radio else 0.0)
	_cible("hall", float(w.concession) * 0.4)
	_cible("vent", _lisse(35.0, 130.0, float(e.vitesse)) * 0.45 if e.au_volant else 0.0)
	# étouffement du dehors : au volant, et plus encore à l'intérieur
	var coupure := 18000.0
	if e.au_volant:
		coupure = 1400.0
	coupure = lerpf(coupure, 650.0, float(e.int))
	if _passe_bas:
		_passe_bas.cutoff_hz = coupure
	# en roulant, le vent et les pneus couvrent l'ambiance : de moitié à 86 km/h (js/40x)
	var couvert := 1.0 / (1.0 + pow(float(e.vitesse) / 86.0, 2.0))
	AudioServer.set_bus_volume_db(bus_exterieur, -3.0 * float(e.int) - (4.0 if e.au_volant else 0.0) + linear_to_db(couvert))


func _cible(nom: String, v: float) -> void:
	if _couches.has(nom):
		_couches[nom].cible = clampf(v, 0.0, 1.0)


## Processus de Poisson : sur une étape de 0,25 s, chaque événement a une chance cadence × poids × 0,25 / 60.
func _tirer_evenements(e: Dictionary) -> void:
	for nom: String in EVENEMENTS:
		var d: Array = EVENEMENTS[nom]
		var f := _facteur(d, e)
		if f <= 0.0:
			continue
		for lieu: String in d[0]:
			# on entend moins les sons du dehors quand on est à l'intérieur
			var k := 1.0 if lieu in INTERIEURS else 1.0 - 0.5 * float(e.int)
			if _rng.randf() < float(d[0][lieu]) / 60.0 * PAS_ANALYSE * float(e.poids.get(lieu, 0.0)) * f * k:
				jouer(nom, float(d[2]), "AmbianceInterieur" if lieu in INTERIEURS else COTES[_rng.randi() % COTES.size()])


static func variantes(nom: String) -> int:
	return VARIANTES * 2 if nom in NOMBREUX else VARIANTES


static func _facteur(d: Array, e: Dictionary) -> float:
	return float(d[1][0]) + float(d[1][1]) * float(e.moments[d[1][2]])


## Joue un événement sur un lecteur libre, avec une autre variante que la dernière fois. Faux si rien n'est joué.
func jouer(nom: String, db: float = -14.0, bus_nom: String = "AmbianceExterieur") -> bool:
	var v := variantes(nom)
	var n: int = (int(_dernieres.get(nom, _rng.randi() % v)) + 1 + _rng.randi() % (v - 1)) % v
	var flux: AudioStreamWAV = _sons.get("%s_%d" % [nom, n])
	if flux == null or nom in SEULS and _lecteurs.any(func(l: AudioStreamPlayer) -> bool: return l.playing and range(v).any(func(k: int) -> bool: return l.stream == _sons.get("%s_%d" % [nom, k]))):
		return false
	for l in _lecteurs:
		if not l.playing:
			_dernieres[nom] = n
			l.stream = flux
			l.bus = bus_nom
			l.volume_db = db + _rng.randf_range(-3.0, 2.0)
			l.pitch_scale = _rng.randf_range(0.92, 1.08)
			l.play()
			return true
	return false


func _placer_sources(e: Dictionary) -> void:
	var liste: Array = e.sources
	for i in _sources.size():
		var s := _sources[i]
		if not s.is_inside_tree():
			continue
		if i >= liste.size() or float(e.travail) < 0.5 and liste[i].type != "commissariat":
			continue
		var src: Dictionary = liste[i]
		s.global_position = Vector3(src.x, 1.5, src.z)
		if not s.playing and _rng.randf() < {"atelier": 0.12, "chantier": 0.08}.get(src.type, 0.012):
			var choix: String = ["cle_a_chocs", "cliquet", "chute_outil", "compresseur"][_rng.randi() % 4] if src.type == "atelier" else ("marteau" if src.type == "chantier" else ["radio_police", "radio_police", "portiere"][_rng.randi() % 3])
			if not _sons.has(choix + "_0"):
				continue
			s.stream = _sons.get("%s_%d" % [choix, _rng.randi() % variantes(choix)])
			s.volume_db = -6.0
			s.play()


## Fontaine et terrasse les plus proches : le lecteur s'y pose et monte en fondu ; il ne change de place qu'une fois éteint.
func _placer_continues(e: Dictionary) -> void:
	for nom: String in _continues:
		var l: AudioStreamPlayer3D = _continues[nom]
		if not l.is_inside_tree():
			continue
		var q: Vector2 = e.continues.get(nom, Vector2.INF)
		var ici := Vector2(l.global_position.x, l.global_position.z)
		var bon := q.is_finite() and (ici.distance_to(q) < 6.0 or not l.playing)
		if bon and not l.playing:
			l.global_position = Vector3(q.x, 1.2, q.y)
			l.play(_rng.randf() * 4.0)
		var fort := FORCES_CONTINUES[nom] as float * (1.0 if nom == "eau" else 1.0 - float(e.nuit))
		l.volume_db = linear_to_db(move_toward(db_to_linear(l.volume_db), fort if bon else 0.0, PAS_ANALYSE * 0.35 * fort + 0.0001))
		if not bon and l.playing and l.volume_db < -55.0:
			l.stop()


## État du moteur (tests, débogage) : {pret, dominant, poids, int, couches (volume visé), gains, coupure, cout_ms}.
func etat() -> Dictionary:
	var c := {}
	var g := {}
	for nom: String in _couches:
		c[nom] = _couches[nom].cible
		g[nom] = _couches[nom].gain
	return {"pret": pret, "dominant": dominant, "poids": poids, "int": interieur, "couches": c, "gains": g,
		"coupure": _passe_bas.cutoff_hz if _passe_bas else 0.0, "cout_ms": cout_ms,
		"evenements": _lecteurs.filter(func(l: AudioStreamPlayer) -> bool: return l.playing).size()}


# ═══════════ Enregistrement hors ligne (js/40x : MWAMB.enregistrer) ═══════════

## Mélange `secondes` d'une ambiance type dans un fichier WAV (mono 22 050 Hz, 16 bits) : lieu = "ville", "ville_nuit",
## "atelier", "industrie", "concession", "pavillons_nuit", "au_volant". Renvoie {rms, crete, secondes}.
func enregistrer(lieu: String, secondes: float, chemin: String, graine: int = 7) -> Dictionary:
	var e := _preset(lieu)
	var rng := RandomNumberGenerator.new()
	rng.seed = graine
	var sauve := _couches.duplicate(true)
	_appliquer(e)
	var n := int(secondes * SyntheAmbiance.FREQ)
	var mix := PackedFloat32Array()
	mix.resize(n)
	# couches (avec l'étouffement du dehors, approché par un passe-bas à un pôle)
	var coupure := _passe_bas.cutoff_hz if _passe_bas else 18000.0
	var a := 1.0 - exp(-TAU * coupure / SyntheAmbiance.FREQ)
	for nom: String in _couches:
		var g: float = _couches[nom].cible
		if g <= 0.001:
			continue
		var s := _echantillons(_sons[nom])
		var lp := 0.0
		var exterieure := nom in ["rumeur_ville", "rumeur_nuit", "grillons", "industrie", "air", "feuillage", "flot"]
		var decal := rng.randi() % s.size()
		for i in n:
			var v := s[(i + decal) % s.size()]
			if exterieure:
				lp += (v - lp) * a
				v = lp
			mix[i] += v * g
	# événements : mêmes cadences qu'en jeu, tirés sur des pas de 0,25 s
	var t := 0.0
	while t < secondes - 0.5:
		for nom: String in EVENEMENTS:
			var d: Array = EVENEMENTS[nom]
			for ou: String in d[0]:
				if rng.randf() < float(d[0][ou]) / 60.0 * PAS_ANALYSE * float(e.poids.get(ou, 0.0)) * _facteur(d, e) and _sons.has(nom + "_0"):
					var s := _echantillons(_sons["%s_%d" % [nom, rng.randi() % variantes(nom)]])
					var g := db_to_linear(float(d[2]) + rng.randf_range(-3.0, 2.0))
					var debut := int(t * SyntheAmbiance.FREQ)
					for i in mini(s.size(), n - debut):
						mix[debut + i] += s[i] * g
		t += PAS_ANALYSE
	_couches = sauve
	var crete := 0.0
	var somme := 0.0
	for v in mix:
		crete = maxf(crete, absf(v))
		somme += v * v
	if crete > 0.95:
		for i in n:
			mix[i] *= 0.95 / crete
	var w := SyntheAmbiance.wav(mix)
	w.save_to_wav(chemin)
	return {"rms": sqrt(somme / n), "crete": crete, "secondes": secondes}


func _preset(lieu: String) -> Dictionary:
	var w := {}
	for l: String in LIEUX:
		w[l] = 0.0
	var e := {"poids": w, "int": 0.0, "nuit": 0.0, "trafic": 0.9, "travail": 1.0, "dominant": lieu, "radio": false, "au_volant": false, "vitesse": 0.0, "sources": [], "montagne": 0.0}
	match lieu:
		"ville":
			w.ville = 1.0
		"ville_nuit":
			w.ville = 1.0
			e.nuit = 1.0
			e.trafic = 0.4
			e.travail = 0.0
		"pavillons_nuit":
			w.pavillons = 1.0
			e.nuit = 1.0
			e.trafic = 0.35
			e.travail = 0.0
		"atelier":
			w.atelier = 1.0
			w.ville = 0.15
			e.int = 1.0
			e.radio = true
		"industrie":
			w.industrie = 0.8
			w.ville = 0.2
		"campagne", "campagne_nuit":
			w.campagne = 1.0
			if lieu == "campagne_nuit":
				e.nuit = 1.0
				e.trafic = 0.35
				e.travail = 0.0
		"montagne":
			w.campagne = 1.0
			e.montagne = 1.0
		"autoroute":
			w.autoroute = 1.0
			w.campagne = 0.35
		"port":
			w.industrie = 1.0
		"commissariat":
			w.commissariat = 0.7
			w.ville = 0.3
		"logement":
			w.logement = 1.0
			e.int = 1.0
		"concession":
			w.concession = 1.0
			w.ville = 0.15
			e.int = 1.0
		"au_volant":
			w.ville = 1.0
			e.au_volant = true
			e.vitesse = 90.0
	e.moments = _moments(23.5 if float(e.nuit) > 0.5 else 11.0, e.nuit, 1.0 if lieu == "port" else 0.0)
	e.moments.trafic = e.trafic
	return e


static func _echantillons(w: AudioStreamWAV) -> PackedFloat32Array:
	var d := w.data
	var s := PackedFloat32Array()
	s.resize(d.size() / 2)
	for i in s.size():
		s[i] = d.decode_s16(i * 2) / 32000.0
	return s
