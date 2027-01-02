class_name Ambiance
extends AudioStreamPlayer
## Ambiance sonore selon le lieu (js/40x-meca-ambiance.js), synthétisée en code, en deux parties :
##
## 1. L'analyse du lieu (4 fois par seconde) : un poids (0..1) par lieu sonore — ville, pavillons, industrie (usines et
##    terrain industriel), atelier (dans un garage), concession (dans un hall) — avec des transitions douces, plus l'heure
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

const LIEUX := ["ville", "pavillons", "industrie", "atelier", "concession"]
const PAS_ANALYSE := 0.25
const FONDU := 1.4
const MAX_EVENEMENTS := 6
## Événements : [nom, lieu, cadence par minute, condition ("jour", "nuit", "travail", ""), volume (dB)].
const EVENEMENTS := [
	["oiseau", "ville", 5.0, "jour", -14.0], ["oiseau", "pavillons", 9.0, "jour", -12.0], ["pigeon", "ville", 2.0, "jour", -18.0],
	["klaxon", "ville", 1.5, "trafic", -22.0], ["passage", "ville", 4.0, "trafic", -16.0], ["passage", "pavillons", 1.5, "trafic", -18.0],
	["voix", "ville", 2.0, "jour", -22.0], ["chien", "pavillons", 0.8, "", -20.0], ["chien", "ville", 0.3, "", -24.0],
	["chouette", "pavillons", 1.2, "nuit", -18.0], ["chouette", "ville", 0.4, "nuit", -22.0],
	["compresseur", "atelier", 0.8, "travail", -14.0], ["cle_a_chocs", "atelier", 2.0, "travail", -12.0],
	["cliquet", "atelier", 2.5, "travail", -14.0], ["chute_outil", "atelier", 0.6, "travail", -12.0],
	["marteau", "industrie", 2.0, "travail", -14.0],
]
const COUCHES := ["rumeur_ville", "rumeur_nuit", "grillons", "industrie", "atelier", "radio", "hall", "vent"]
const VARIANTES := 3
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
static var _complet := false
static var _arret := false
static var _tache := -1


func _ready() -> void:
	_rng.seed = 40
	process_mode = Node.PROCESS_MODE_ALWAYS
	_creer_bus()
	if _complet:
		_installer_sons.call_deferred()
	elif _tache < 0:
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

static func _calculer_sons() -> void:
	if _synthe == null:
		_synthe = SyntheAmbiance.new(1977)
	for nom: String in ["rumeur_ville", "rumeur_nuit", "grillons", "industrie", "atelier", "radio", "hall", "vent"]:
		if not _cache.has(nom):
			if _arret:
				return
			_cache[nom] = SyntheAmbiance.wav(_synthe.call(nom), true)
	for e: Array in EVENEMENTS:
		for k in VARIANTES:
			var cle := "%s_%d" % [e[0], k]
			if not _cache.has(cle):
				if _arret:
					return
				_cache[cle] = SyntheAmbiance.wav(_synthe.call(e[0]))
	for nom: String in ["porte_bus_ouvre", "porte_bus_ferme"]:
		if not _cache.has(nom):
			if _arret:
				return
			_cache[nom] = SyntheAmbiance.wav(_synthe.porte_bus(nom == "porte_bus_ferme"))
	_complet = true


## Un son déjà calculé, pour un lecteur placé ailleurs que dans l'ambiance (portes du bus) ; null tant que le fil ne l'a pas fini.
static func son(nom: String) -> AudioStreamWAV:
	return _cache.get(nom) if _complet else null


func _installer_sons() -> void:
	_sons = _cache
	for nom: String in COUCHES:
		var l := AudioStreamPlayer.new()
		l.name = "Couche_" + nom
		l.stream = _sons[nom]
		l.bus = "AmbianceInterieur" if nom in ["atelier", "radio", "hall"] else ("Ambiance" if nom == "vent" else "AmbianceExterieur")
		l.volume_db = -80.0
		add_child(l)
		l.play(_rng.randf() * 5.0)
		_couches[nom] = {"lecteur": l, "cible": 0.0, "gain": 0.0}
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


## Analyse d'un point : {poids: {lieu: 0..1}, int, nuit, trafic, travail, dominant, au_volant, vitesse, sources}.
## o : {heure (h décimale), nuit, au_volant, vitesse (km/h)} ; par défaut, l'état du jeu.
func analyser(x: float, z: float, o: Dictionary = {}) -> Dictionary:
	var h: float = o.get("heure", Partie.minute / 60.0)
	var p := Vector2(x, z)
	var w := {}
	for l: String in LIEUX:
		w[l] = 0.0
	# extérieurs : la ville, des pavillons vers les bords (rangées de maisons des îlots), l'industrie près des usines
	var bord := maxf(absf(x), absf(z))
	w.pavillons = 0.45 * _lisse(110.0, 175.0, bord)
	w.ville = 1.0 - w.pavillons
	for q in Monde.zones():
		if q.type == "usine" or q.type == "terrain":
			var ind := 0.8 * _lisse(-70.0, -15.0, _profondeur(p, Monde.emprise(q)))
			if ind > w.industrie:
				var k := (1.0 - ind) / maxf(1e-6, 1.0 - w.industrie)
				w.ville *= k
				w.pavillons *= k
				w.industrie = ind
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
	if lieu_int != "":
		for l: String in ["ville", "pavillons", "industrie"]:
			w[l] *= 1.0 - dedans_poids * 0.85
		w[lieu_int] = dedans_poids
	var n: float = o.get("nuit", nuit)
	var trafic := 0.35 + 0.65 * (_lisse(6.0, 8.0, h) * (1.0 - _lisse(20.0, 23.0, h))) + 0.2 * (exp(-pow((h - 8.3) / 1.2, 2.0)) + exp(-pow((h - 18.0) / 1.4, 2.0)))
	var travail := 1.0 if h >= 8.0 and h < 19.0 else 0.0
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
	return {"poids": w, "int": dedans_poids, "nuit": n, "trafic": clampf(trafic, 0.0, 1.2), "travail": travail, "dominant": dom,
		"radio": radio, "au_volant": bool(o.get("au_volant", false)), "vitesse": float(o.get("vitesse", 0.0)), "sources": sources}


# ═══════════ Mélange ═══════════

func _process(delta: float) -> void:
	var debut := Time.get_ticks_usec()
	if not pret:
		if _tache >= 0 and WorkerThreadPool.is_task_completed(_tache):
			WorkerThreadPool.wait_for_task_completion(_tache)
			_tache = -1
			_installer_sons()
		return
	var jeu := get_parent() as Jeu
	_minuterie -= delta
	if _minuterie <= 0.0:
		_minuterie = PAS_ANALYSE
		var oreille := _oreille(jeu)
		var v := jeu.voiture_conduite if jeu and jeu.mode == "volant" else null
		_etat_lieu = analyser(oreille.x, oreille.z, {"au_volant": v != null, "vitesse": v.vitesse_kmh() if v else 0.0})
		_appliquer(_etat_lieu)
		_tirer_evenements(_etat_lieu)
		_placer_sources(_etat_lieu)
	# fondus des couches (≈ 1,4 s)
	var k := 1.0 - exp(-delta / FONDU)
	for nom: String in _couches:
		var c: Dictionary = _couches[nom]
		c.gain = lerpf(float(c.gain), float(c.cible), k)
		var l: AudioStreamPlayer = c.lecteur
		l.volume_db = linear_to_db(maxf(float(c.gain), 0.0001))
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
	var ext: float = w.ville + w.pavillons
	_cible("rumeur_ville", (w.ville + w.pavillons * 0.5) * (0.25 + 0.55 * jour) * float(e.trafic))
	_cible("rumeur_nuit", ext * n * 0.45)
	_cible("grillons", n * (w.pavillons * 1.2 + w.ville * 0.25) * 0.5)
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
	AudioServer.set_bus_volume_db(bus_exterieur, -3.0 * float(e.int) - (4.0 if e.au_volant else 0.0))


func _cible(nom: String, v: float) -> void:
	if _couches.has(nom):
		_couches[nom].cible = clampf(v, 0.0, 1.0)


## Processus de Poisson : sur une étape de 0,25 s, chaque événement a une chance cadence × poids × 0,25 / 60.
func _tirer_evenements(e: Dictionary) -> void:
	var w: Dictionary = e.poids
	for ev: Array in EVENEMENTS:
		var cond: String = ev[3]
		var f := 1.0
		match cond:
			"jour":
				f = 1.0 - float(e.nuit)
			"nuit":
				f = float(e.nuit)
			"travail":
				f = float(e.travail)
			"trafic":
				f = float(e.trafic)
		var lieu: String = ev[1]
		var p := float(ev[2]) / 60.0 * PAS_ANALYSE * float(w.get(lieu, 0.0)) * f
		if _rng.randf() < p:
			jouer(ev[0], float(ev[4]), "AmbianceInterieur" if lieu == "atelier" else "AmbianceExterieur")


## Joue un événement (une variante au hasard) sur un lecteur libre.
func jouer(nom: String, db: float = -14.0, bus_nom: String = "AmbianceExterieur") -> bool:
	for l in _lecteurs:
		if not l.playing:
			l.stream = _sons.get("%s_%d" % [nom, _rng.randi() % VARIANTES])
			l.bus = bus_nom
			l.volume_db = db + _rng.randf_range(-3.0, 2.0)
			l.pitch_scale = _rng.randf_range(0.9, 1.1)
			l.play()
			return true
	return false


func _placer_sources(e: Dictionary) -> void:
	var liste: Array = e.sources
	for i in _sources.size():
		var s := _sources[i]
		if not s.is_inside_tree():
			continue
		if i >= liste.size() or float(e.travail) < 0.5:
			continue
		var src: Dictionary = liste[i]
		s.global_position = Vector3(src.x, 1.5, src.z)
		if not s.playing and _rng.randf() < (0.12 if src.type == "atelier" else 0.08):
			var choix: String = ["cle_a_chocs", "cliquet", "chute_outil", "compresseur"][_rng.randi() % 4] if src.type == "atelier" else "marteau"
			s.stream = _sons.get("%s_%d" % [choix, _rng.randi() % VARIANTES])
			s.volume_db = -6.0
			s.play()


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
	for nom: String in COUCHES:
		var g: float = _couches[nom].cible
		if g <= 0.001:
			continue
		var s := _echantillons(_sons[nom])
		var lp := 0.0
		var exterieure := nom in ["rumeur_ville", "rumeur_nuit", "grillons", "industrie"]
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
		for ev: Array in EVENEMENTS:
			var f := 1.0
			match String(ev[3]):
				"jour":
					f = 1.0 - float(e.nuit)
				"nuit":
					f = float(e.nuit)
				"travail":
					f = float(e.travail)
				"trafic":
					f = float(e.trafic)
			if rng.randf() < float(ev[2]) / 60.0 * PAS_ANALYSE * float(e.poids.get(ev[1], 0.0)) * f:
				var s := _echantillons(_sons["%s_%d" % [ev[0], rng.randi() % VARIANTES]])
				var g := db_to_linear(float(ev[4]) + rng.randf_range(-3.0, 2.0))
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
	var w := {"ville": 0.0, "pavillons": 0.0, "industrie": 0.0, "atelier": 0.0, "concession": 0.0}
	var e := {"poids": w, "int": 0.0, "nuit": 0.0, "trafic": 0.9, "travail": 1.0, "dominant": lieu, "radio": false, "au_volant": false, "vitesse": 0.0, "sources": []}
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
		"concession":
			w.concession = 1.0
			w.ville = 0.15
			e.int = 1.0
		"au_volant":
			w.ville = 1.0
			e.au_volant = true
			e.vitesse = 90.0
	return e


static func _echantillons(w: AudioStreamWAV) -> PackedFloat32Array:
	var d := w.data
	var s := PackedFloat32Array()
	s.resize(d.size() / 2)
	for i in s.size():
		s[i] = d.decode_s16(i * 2) / 32000.0
	return s
