class_name FabriqueVoitures
extends RefCounted
## Fabrique des 66 modèles (équivalent de buildGeo de js/44) : construit une fois par modèle tous les maillages
## (caisse, capot, habitacle, compartiment moteur, dessous, roues, freins, niveau de détail lointain) et les repères,
## puis les garde en cache : les voitures suivantes du même modèle ne coûtent que l'instanciation des nœuds.
##
##   FabriqueVoitures.modele(id) → Dictionary (voir _construire) ; FabriqueVoitures.est_en_cache(id) ; vider_cache()
##
## Repère : celui de la version web (+X à gauche, +Z vers l'avant, sol à y = 0, ORIGINE AU MILIEU DE LA LONGUEUR).
## La carrosserie (vehicule/carrosserie.gd) décale tout de `-centre_essieux` pour mettre l'origine entre les essieux.

## Version du générateur : à monter quand la géométrie change (invalide les caches).
const VERSION := 2

## Surfaces de la caisse, dans cet ordre.
const SURFACES := ["peinture", "garniture", "chrome", "verre", "optique", "phares", "feux", "orange", "miroir", "toit"]

static var _cache := {}               ## id → modèle prêt (maillages assemblés)
static var _calcules := {}            ## id → calcul terminé en tâche de fond, pas encore assemblé
static var _file: Array[Dictionary] = []      ## fiches des modèles à calculer, le plus pressé d'abord ; une tâche libre prend le premier
static var _demandes := {}            ## id des modèles en file, en calcul ou calculés, jusqu'à leur assemblage
static var _taches: Array[int] = []   ## tâches du WorkerThreadPool pas encore finies, une par modèle mis en file
static var _verrou := Mutex.new()     ## protège _file et _calcules, partagés avec les tâches
static var dernier_temps_ms := 0.0     ## durée du dernier calcul complet (sans cache)


## Modèles qu'une image a dû attendre, faute d'être déjà calculés : aucun ne doit s'y ajouter une fois la partie chargée.
static var attendus: Array[String] = []


static func est_en_cache(id: String) -> bool:
	return _cache.has(id)


## Vrai si une voiture de ce modèle peut être posée sans figer l'image ; sinon son calcul passe devant tous ceux qui n'ont pas
## commencé : redemander plus tard.
## (Un modèle inconnu donne la voiture par défaut : rien à attendre.)
static func demander(id: String) -> bool:
	if _cache.has(id) or Catalogues.voiture(id).is_empty():
		return true
	preparer(id, true)
	return false


static func vider_cache() -> void:
	attendre_tout()
	_cache.clear()
	_calcules.clear()


## Modèle prêt à instancier. S'il n'est pas encore calculé, le calcul est fait ici (ou on attend la tâche de fond en
## cours) : cela BLOQUE l'image ; en jeu, le préchauffage (PrechauffageVoitures) fait ce travail à l'avance.
static func modele(id: String) -> Dictionary:
	if _cache.has(id):
		return _cache[id]
	attendus.append(id)
	if OS.has_environment("VOITURES_ATTENDUES"):
		print("ATTENDUE ", id, " ", get_stack().slice(1, 7).map(func(f: Dictionary) -> String: return "%s:%s" % [str(f.source).get_file(), f.function]))
	if _demandes.has(id) and not _retirer_de_la_file(id):
		while not _est_calcule(id):          # une tâche s'en occupe déjà
			OS.delay_msec(1)
	_demandes.erase(id)
	_verrou.lock()
	var calc: Dictionary = _calcules.get(id, {})
	_calcules.erase(id)
	_verrou.unlock()
	if calc.is_empty():
		var car := Catalogues.voiture(id)
		if car.is_empty():
			push_error("Modèle de voiture inconnu : " + id)
			return {}
		calc = _calculer_chrono(car)
	var m := assembler(calc)
	_cache[id] = m
	return m


## Met un modèle en file pour être calculé en tâche de fond (sans rien bloquer), devant les autres s'il est pressé. Faux s'il est
## déjà prêt, en file (un modèle pressé y passe quand même devant) ou en calcul.
static func preparer(id: String, presse := false) -> bool:
	if _cache.has(id):
		return false
	if _demandes.has(id):
		if presse:
			_passer_devant(id)
		return false
	var car := Catalogues.voiture(id)
	if car.is_empty():
		return false
	FormeCaisse.donnees_carrosseries = Catalogues.donnees("carrosseries")   # lu sur le fil principal
	_demandes[id] = true
	_verrou.lock()
	_file.insert(0 if presse else _file.size(), car)
	_verrou.unlock()
	_taches.append(WorkerThreadPool.add_task(_calculer_le_premier, false, "voiture"))
	return true


static func _rang_en_file(id: String) -> int:
	return _file.find_custom(func(car: Dictionary) -> bool: return str(car.id) == id)


## D'un seul geste : une tâche qui trouverait la file vide entre-temps s'arrêterait, et ce modèle ne serait jamais calculé.
static func _passer_devant(id: String) -> void:
	_verrou.lock()
	var rang := _rang_en_file(id)
	if rang > 0:
		_file.push_front(_file.pop_at(rang))
	_verrou.unlock()


## Vrai si le modèle attendait encore : aucune tâche ne le calculera.
static func _retirer_de_la_file(id: String) -> bool:
	_verrou.lock()
	var rang := _rang_en_file(id)
	if rang >= 0:
		_file.remove_at(rang)
	_verrou.unlock()
	return rang >= 0


static func _est_calcule(id: String) -> bool:
	_verrou.lock()
	var oui := _calcules.has(id)
	_verrou.unlock()
	return oui


## Tâche de fond : le modèle le plus pressé à cet instant (aucun si le fil principal l'a retiré entre-temps).
static func _calculer_le_premier() -> void:
	_verrou.lock()
	var car: Dictionary = {} if _file.is_empty() else _file.pop_front()
	_verrou.unlock()
	if car.is_empty():
		return
	var c := _calculer_chrono(car)
	_verrou.lock()
	_calcules[str(car.id)] = c
	_verrou.unlock()


## Modèles calculés en attente d'assemblage.
static func nb_calcules() -> int:
	_verrou.lock()
	var n := _calcules.size()
	_verrou.unlock()
	return n


## Nombre de tâches de fond en cours.
static func en_cours() -> int:
	return _taches.size()


## Fil principal : range les tâches terminées et assemble au plus `nb` modèles calculés (≈ quelques ms chacun).
## Renvoie les identifiants devenus prêts.
static func avancer(nb: int = 1) -> Array:
	for tache: int in _taches.duplicate():
		if WorkerThreadPool.is_task_completed(tache):
			WorkerThreadPool.wait_for_task_completion(tache)
			_taches.erase(tache)
	var prets := []
	_verrou.lock()
	var ids := _calcules.keys()
	_verrou.unlock()
	for id: String in ids:
		if prets.size() >= nb:
			break
		_verrou.lock()
		var calc: Dictionary = _calcules[id]
		_calcules.erase(id)
		_verrou.unlock()
		_demandes.erase(id)
		_cache[id] = assembler(calc)
		prets.append(id)
	return prets


## Fin d'une partie, sans rien attendre : les modèles qui n'ont pas commencé ne seront pas calculés (leurs tâches trouvent la file vide) ;
## ceux en calcul ou déjà calculés servent à la partie suivante. Quitter le jeu passe par attendre_tout() (Fermeture.quitter).
static func abandonner_la_file() -> void:
	_verrou.lock()
	for car: Dictionary in _file:
		_demandes.erase(str(car.id))
	_file.clear()
	_verrou.unlock()


## Fin du jeu : abandonne la file, attend les calculs commencés et oublie ceux qui ne sont pas assemblés (leurs MaillageDiffere gardent
## des Callable de matériaux : rien de tel ne doit rester en statique après le jeu).
static func attendre_tout() -> void:
	_verrou.lock()
	_file.clear()
	_verrou.unlock()
	for tache in _taches:
		WorkerThreadPool.wait_for_task_completion(tache)
	_taches.clear()
	_verrou.lock()
	_calcules.clear()
	_verrou.unlock()
	_demandes.clear()


static func _calculer_chrono(car: Dictionary) -> Dictionary:
	var t0 := Time.get_ticks_usec()
	var calc := _construire(car)
	(calc.S as FormeCaisse).oublier_mesures()
	calc.temps_ms = (Time.get_ticks_usec() - t0) / 1000.0
	dernier_temps_ms = calc.temps_ms
	return calc


## Fil principal : crée les ArrayMesh des surfaces préparées (les MaillageDiffere deviennent des ArrayMesh).
static func assembler(calc: Dictionary) -> Dictionary:
	var t0 := Time.get_ticks_usec()
	var m := calc.duplicate()
	for k: String in ["caisse", "capot", "interieur", "dessous", "baie", "lointain", "tres_loin", "ombre"]:
		m[k] = (calc[k] as MaillageDiffere).construire()
	var roues := {}
	for cote: String in calc.roues:
		var r: Dictionary = (calc.roues[cote] as Dictionary).duplicate()
		for k: String in ["roue", "roue_nue", "frein", "loin"]:
			r[k] = (r[k] as MaillageDiffere).construire()
		roues[cote] = r
	m.roues = roues
	m.assemblage_ms = (Time.get_ticks_usec() - t0) / 1000.0
	return m


static func _sorties() -> Dictionary:
	var o := {}
	for k: String in ["paint", "dark", "trim", "chrome", "glass", "lens", "head", "tail", "amber", "mirror", "wiper", "blade_d"]:
		o[k] = []
	return o


## Plancher sombre, sous celui de l'habitacle et au-dessus du châssis : il arrête le soleil entré par les vitres, qui dessinait des taches
## claires sous la voiture (le châssis ne porte pas d'ombre). Pas sous le moteur, qu'on répare par en dessous.
static func plancher_d_ombre(S: FormeCaisse) -> GeoVoiture:
	var g := GeoVoiture.new()
	var arche_av := S.afz - S.arch_r(S.tF.rt) - 0.02
	var arche_ar := S.arz + S.arch_r(S.tR.rt) + 0.02
	var avant := minf(S.zc, S.zf - 0.35)
	var arriere := S.lid_hi + 0.02 if S.rear_lid else S.zr + 0.35
	for bande: Array in [[maxf(arriere, arche_ar), minf(avant, arche_av), 0.88], [arriere, maxf(arriere, arche_ar), 0.5], [minf(avant, arche_av), avant, 0.5]]:
		if float(bande[1]) - float(bande[0]) < 0.03:
			continue
		g.ajouter(GeoVoiture.nappe(4, 1, func(s: float, t: float) -> Vector3:
			var z := lerpf(bande[0], bande[1], s)
			return Vector3((2.0 * t - 1.0) * S.hw * float(bande[2]), minf(0.262, S.yfl(z) + 0.125), z), Vector3.DOWN))
	if not S.rear_lid:   # cloison du moteur : vue du compartiment, transparente depuis le poste de conduite (une seule face)
		var zm := S.zc + 0.01
		var haut := S.top(zm) - 0.07
		var bas := minf(0.262, S.yfl(zm) + 0.125)
		var large := minf(S.half_w(zm) * 0.88, S.hw * 0.5 if zm > arche_av else S.hw)
		g.ajouter(GeoVoiture.nappe(2, 2, func(s: float, t: float) -> Vector3:
			return Vector3((2.0 * s - 1.0) * large, lerpf(bas, haut, t), zm), Vector3.BACK))
	return g


## Construction complète d'un modèle (ordre de buildSteps de js/44b, puis buildGeo de js/44).
static func _construire(car: Dictionary) -> Dictionary:
	var S := FormeCaisse.creer(car)
	var o := _sorties()
	var g_coque := CaisseVoiture.coque(S)
	var g_hab := CaisseVoiture.habitacle(S)
	o.paint.append(g_coque)
	o.paint.append(g_hab)
	CaisseVoiture.vitres(S, o)
	var capot := CaisseVoiture.capot(S)
	FlancsVoiture.reperes_de_portes(S)
	var phare := VisageVoiture.visage(S, o)
	PoupeVoiture.feux_arriere(S, o)
	PoupeVoiture.echappement(S, o)
	PoupeVoiture.plaques(S, o)
	FlancsVoiture.joints_de_portes(S, o)
	FlancsVoiture.poignees(S, o)
	FlancsVoiture.retroviseurs(S, o)
	FlancsVoiture.bas_de_caisse(S, o)
	FlancsVoiture.airbumps(S, o)
	FlancsVoiture.ecopes(S, o)
	FlancsVoiture.baguette_de_porte(S, o)
	FlancsVoiture.ourlets_de_roue(S, o)
	FlancsVoiture.coquilles_de_roue(S, o)
	FlancsVoiture.trappe_carburant(S, o)
	FlancsVoiture.ligne_de_hayon(S, o)
	FlancsVoiture.flancs_toles(S, o)
	FlancsVoiture.becquet(S, o)
	FlancsVoiture.baguettes(S, o)
	FlancsVoiture.barres_de_toit(S, o)
	FlancsVoiture.essuie_glaces(S, o)

	o.plancher = [plancher_d_ombre(S)]      # à part : ni dans le corps simple ni dans le très lointain

	# ── caisse : une surface par matière ; les noirs (joints, cadres) et les garnitures partagent une surface colorée ──
	var sombre := Color(0.035, 0.036, 0.04)
	var gris := Color(0.12, 0.125, 0.135)
	var garn := GeoVoiture.new()
	for g: GeoVoiture in o.dark + o.plancher:
		garn.ajouter(g.colorer(sombre))
	for g: GeoVoiture in o.trim + o.wiper + o.blade_d:
		garn.ajouter(g.colorer(gris))
	# toit de couleur contrastée (passe « caractère », CaractereVoitures)
	var toit := []
	if S.sh.has("toit_contraste"):
		toit.append(CaractereVoitures.toit(S))
	var couleur_toit := Color.html(str(S.sh.get("toit_contraste", "#141518")))
	var listes := [o.paint, [garn], o.chrome, o.glass, o.lens, o.head, o.tail, o.amber, o.mirror, toit]
	var mats := [func() -> Material: return MateriauxVoiture.peinture(Color.GRAY), MateriauxVoiture.garniture, MateriauxVoiture.brillant,
		MateriauxVoiture.verre, MateriauxVoiture.verre_optique, func() -> Material: return MateriauxVoiture.feux(false),
		func() -> Material: return MateriauxVoiture.feux(true), MateriauxVoiture.orange, MateriauxVoiture.miroir,
		func() -> Material: return MateriauxVoiture.peinture(couleur_toit)]
	var caisse := MaillageDiffere.new()
	var triangles := 0
	var index_surfaces := {}
	for k in listes.size():
		var g := GeoVoiture.fusionner(listes[k])
		if g.nb_sommets() == 0:
			continue
		index_surfaces[SURFACES[k]] = caisse.nb_surfaces()
		triangles += g.nb_triangles()
		caisse.ajouter(g, mats[k], SURFACES[k])

	var capot_mesh := MaillageDiffere.new()
	capot_mesh.ajouter((capot[0] as GeoVoiture), mats[0], "peinture")
	capot_mesh.ajouter((capot[1] as GeoVoiture), func() -> Material: return MateriauxVoiture.dessous_capot(), "doublure")

	# ── dessous : plancher sombre et voûtes de roues ; il s'interrompt sous le compartiment moteur ──
	var hw := S.hw
	var ubel := GeoVoiture.new()
	var rangee := func(z0: float, de: int, a: int) -> Dictionary:
		var z := clampf(z0, S.zr + 0.06, S.zf - 0.06)      # il s'arrête derrière la tôle des boucliers, sans la percer
		var wf := S.end_f(z).x
		# aux deux bouts, le plancher se cache derrière le bas du pare-chocs
		var y := S.yb(z) + (0.02 if z > S.zf - 0.4 or z < S.zr + 0.4 else -0.002)
		var y_f := S.yfl(z) + 0.108
		var ax := 0.86 * hw * wf
		var mx := 0.62 * hw * wf
		var tout := [Vector2(-ax, y), Vector2(-mx, y), Vector2(-mx, y_f), Vector2(mx, y_f), Vector2(mx, y), Vector2(ax, y)]
		return {"z": z, "pts": PackedVector2Array(tout.slice(de, a)), "ferme": false}
	for sel: Array in [[0, 3], [3, 6]]:
		var anneaux := []
		for z in S.zs:
			anneaux.append(rangee.call(z, sel[0], sel[1]))
		ubel.ajouter(GeoVoiture.loft(anneaux, true))
	for course: Array in [Array(S.zs).filter(func(z: float) -> bool: return z <= S.lid_lo + 0.0005), Array(S.zs).filter(func(z: float) -> bool: return z >= S.lid_hi - 0.0005)]:
		if course.size() > 1:
			var anneaux := []
			for z: float in course:
				anneaux.append(rangee.call(z, 2, 4))
			ubel.ajouter(GeoVoiture.loft(anneaux, true))

	var tF := S.tF
	var tR := S.tR
	var wxF: float = hw - float(tF.w) / 2.0 - 0.015
	var wxR: float = hw - float(tR.w) / 2.0 - 0.015
	var hab := HabitacleVoiture.interieur(S)
	var bay_z := (S.lid_lo + S.lid_hi) / 2.0
	var front := str(car.get("loc", "front")) == "front"
	var trans := str(car.get("ori", "T")) == "T"
	var e_zc := (S.zc + 0.3 if trans else S.zc + 0.5) if front else bay_z
	var chassis_params := {
		"topF": maxf(S.top(S.afz), minf(S.top(S.afz) + 0.3, S.gdz(S.afz))), "gc": S.gc, "hw": hw, "W": S.W, "L": S.L,
		"tF": tF, "tR": tR, "afz": S.afz, "arz": S.arz, "zf": S.zf, "zr": S.zr, "wxF": wxF, "wxR": wxR, "eZ": e_zc,
		"exX": S.reperes.get("ex_x", hw * 0.42), "zc": S.zc, "y_sortie": S.yfl(S.zr + 0.04) - 0.05, "fuelZ": (S.reperes.carburant as Vector3).z, "ubel": ubel}
	var ch := ChassisVoiture.construire(car, chassis_params)

	# ── ancres (mêmes noms que MWCARS.anchor) : formule de js/44, puis châssis, puis compartiment moteur ──
	var e_z := (S.afz + S.zc) / 2.0 - 0.02 if front else bay_z
	var gc := S.gc
	var ancres := {
		"bay": Vector3(0, gc + 0.1, bay_z),
		"hubFL": Vector3(wxF, tF.rt, S.afz), "hubFR": Vector3(-wxF, tF.rt, S.afz),
		"hubRL": Vector3(wxR, tR.rt, S.arz), "hubRR": Vector3(-wxR, tR.rt, S.arz),
		"under": Vector3(0, gc, (S.afz + S.arz) / 2.0),
		"oilPlug": Vector3(0, gc - 0.02, e_z), "oilFilter": Vector3(0.2, gc, e_z),
		"battery": Vector3(0.55, 0.55, bay_z + (0.35 if front else 0.0)), "airbox": Vector3(-0.5, 0.62, bay_z + 0.3),
		"exhaust": Vector3(S.reperes.get("ex_x", hw * 0.42), 0.14, S.zr + 0.02), "fuelCap": S.reperes.carburant,
		"coolant": Vector3(0.3, 0.8, bay_z - 0.2), "washer": Vector3(-0.6, 0.55, bay_z + 0.35),
		"brakeFluid": Vector3(0.36, 0.78, S.lid_lo + 0.06), "radiator": Vector3(0, 0.5, S.lid_hi - 0.1),
		"oilCap": Vector3(0, 0.95, bay_z), "dipstick": Vector3(0.2, 0.8, bay_z), "alternator": Vector3(0.3, 0.4, bay_z + 0.1),
		"hoodPivot": Vector3(0, capot[3], S.lid_lo), "cabin": Vector3(hab.sx, 0.95, hab.z_siege),
		"headL": phare, "tailL": S.reperes.feu_arriere, "wiperD": S.reperes.essuie_glace,
	}
	ancres.merge(ch.ancres, true)
	var baie := HabitacleVoiture.baie(S, ancres)

	var interieur := MaillageDiffere.new()
	interieur.ajouter((hab.geo as GeoVoiture), func() -> Material: return MateriauxVoiture.couleurs_sommets(), "habitacle")
	var dessous := MaillageDiffere.new()
	dessous.ajouter(ChassisVoiture.assembler(ch, [], []), func() -> Material: return MateriauxVoiture.couleurs_sommets(), "dessous")
	var baie_mesh := MaillageDiffere.new()
	baie_mesh.ajouter((baie.geo as GeoVoiture), func() -> Material: return MateriauxVoiture.couleurs_sommets(), "baie")

	# ── roues et freins ──
	var cat := str(car.get("cat", ""))
	var nn := 4 if cat == "pop" and str(car.get("body", "")) != "sedan" and str(car.get("kind", "")) == "citadine" else 5
	var style := RouesVoiture.style_jante(car)
	var genre_jante := "steel" if str(car.get("rim", "")) == "steel" else ("graph" if str(car.get("rimC", "")) == "graph" else "alu")
	var roues := {}
	for av: bool in [true, false]:
		var t: Dictionary = tF if av else tR
		var r := RouesVoiture.roue(t, style, nn)
		var rm := MaillageDiffere.new()
		rm.ajouter((r.pneu as GeoVoiture), func() -> Material: return MateriauxVoiture.pneu(), "pneu")
		rm.ajouter((r.jante as GeoVoiture), func() -> Material: return MateriauxVoiture.jante(genre_jante), "jante")
		# même roue sans écrous : les gestes de l'atelier (lot 4b) posent leurs propres écrous
		var rn := MaillageDiffere.new()
		rn.ajouter((r.pneu as GeoVoiture), func() -> Material: return MateriauxVoiture.pneu(), "pneu")
		rn.ajouter((r.jante_nue as GeoVoiture), func() -> Material: return MateriauxVoiture.jante(genre_jante), "jante")
		var f := RouesVoiture.frein(car, av)
		var fm := MaillageDiffere.new()
		fm.ajouter((f.disque as GeoVoiture), func() -> Material: return MateriauxVoiture.disque(f.tambour), "disque")
		if f.etrier != null:
			fm.ajouter((f.etrier as GeoVoiture), func() -> Material: return MateriauxVoiture.etrier(cat), "etrier")
		var rl := RouesVoiture.roue_lointaine(t)
		var lm := MaillageDiffere.new()
		lm.ajouter((rl.pneu as GeoVoiture), func() -> Material: return MateriauxVoiture.pneu(), "pneu")
		lm.ajouter((rl.jante as GeoVoiture), func() -> Material: return MateriauxVoiture.jante(genre_jante), "jante")
		roues["av" if av else "ar"] = {"roue": rm, "roue_nue": rn, "frein": fm, "loin": lm, "rt": t.rt, "w": t.w, "rw": r.rw, "nn": nn}

	var loin := _lointain(S, o, (capot[0] as GeoVoiture).copie().tf(Vector3(0, capot[3], S.lid_lo)))
	return {
		"id": str(car.id), "car": car, "S": S,
		"caisse": caisse, "surfaces": index_surfaces, "capot": capot_mesh, "interieur": interieur, "dessous": dessous,
		"baie": baie_mesh, "baie_params": baie.params, "bloc_moteur": baie.bloc, "roues": roues, "lointain": loin.lointain, "tres_loin": loin.tres_loin, "ombre": loin.ombre,
		"triangles": triangles, "n_tranches": S.n_tranches,
		"geo_coque": g_coque, "geo_habitacle": g_hab, "pieces_caisse": o,
		"chassis": ch, "chassis_params": chassis_params, "ancres": ancres, "habitacle": hab,
		"capot_longueur": capot[2], "capot_pivot": Vector3(0, capot[3], S.lid_lo), "capot_arriere": S.rear_lid,
		"centre_essieux": (S.afz + S.arz) / 2.0, "voie_av": 2.0 * wxF, "voie_ar": 2.0 * wxR,
		"plaque_av": S.reperes.plaque_av, "plaque_ar": S.reperes.plaque_ar, "phare": phare,
		"temps_ms": 0.0,
	}


const ECART_LOINTAIN := 0.018      ## m : ce dont le corps simple s'écarte du vrai
const ECART_TRES_LOIN := 0.06
const ECART_TOLE := 0.1            ## m : tôle du corps très lointain (un pixel et demi à 46 m) ; à 6 cm, le simplificateur s'arrêtait un palier trop tôt
const TRAIT := 0.06                ## m : pièce plus étroite (joint, filet, contour) absente de très loin

const LOIN_VITRE := Color(0.2, 0.22, 0.24)       ## teintes du corps simplifié, reconnues par CorpsVille
const LOIN_PHARE := Color(0.75, 0.78, 0.82)
const LOIN_FEU := Color(0.78, 0.07, 0.07)

## Niveau de détail lointain : tôle simplifiée, vitres sombres opaques ; deux surfaces. Rend lointain, tres_loin (plus léger
## encore, sans joints ni garnitures) et ombre (le même volume en une surface). Phares, feux, calandre, boucliers et joints sont dans la seconde, simplifiés : sans eux, la
## voiture changeait de visage quand on s'approchait.
static func _lointain(S: FormeCaisse, o: Dictionary, capot: GeoVoiture) -> Dictionary:
	var toles := GeoVoiture.fusionner(o.paint + [capot]).niveaux([ECART_LOINTAIN, ECART_TOLE])
	var reste := GeoVoiture.new()
	var ferme := toles[1].copie()        # l'ombre : tôle et vitres
	var peu := GeoVoiture.new()          # de très loin : sans les joints ni les traits fins
	for x: Array in [[o.dark, Color(0.09, 0.095, 0.1)], [o.trim, Color(0.15, 0.155, 0.165)], [o.glass, LOIN_VITRE],
			[o.chrome, Color(0.5, 0.52, 0.55)], [o.head, LOIN_PHARE], [o.tail, LOIN_FEU], [o.amber, Color(0.8, 0.4, 0.08)]]:
		var vues := []                  # [pièce, ses niveaux]
		for g: GeoVoiture in x[0]:      # une pièce à la fois : ensemble, les plus fines disparaissaient dans la tôle
			# la gauche et la droite sont souvent le reflet l'une de l'autre : une seule simplification
			var l: Array[GeoVoiture] = []
			for v: Array in vues:
				if g.reflet_de(v[0]):
					l = [(v[1][0] as GeoVoiture).reflet(), (v[1][1] as GeoVoiture).reflet()]
					break
			if l.is_empty():
				l = g.niveaux([ECART_LOINTAIN, ECART_TRES_LOIN])
				vues.append([g, l])
			var gros: bool = x[0] == o.glass or x[0] == o.head or x[0] == o.tail or _largeur(l[1]) > TRAIT
			if x[0] == o.glass:
				ferme.ajouter(l[1])
			_ajouter_teint(reste, l[0], x[1])
			if gros:
				_ajouter_teint(peu, l[1], x[1])
	# plaques blanches, sans numéro
	for av: bool in [true, false]:
		var pl: Array = S.reperes.plaque_av if av else S.reperes.plaque_ar
		var b := Basis(Vector3.UP, 0.0 if av else PI) * Basis(Vector3.RIGHT, -float(pl[1]) if av else float(pl[1]))
		var q := GeoVoiture.nappe(1, 1, func(u: float, v: float) -> Vector3:
			return (pl[0] as Vector3) + Vector3(0, 0, 0.004 if av else -0.004) + b * Vector3((u - 0.5) * 0.52, (v - 0.5) * 0.11, 0), Vector3(0, 0, 1 if av else -1))
		q.colorer(Color(0.93, 0.93, 0.9))
		reste.ajouter(q)
		peu.ajouter(q)
	var r := {}
	for x: Array in [["lointain", toles[0], reste], ["tres_loin", toles[1], peu]]:
		var m := MaillageDiffere.new()
		m.ajouter(x[1], func() -> Material: return MateriauxVoiture.peinture(Color.GRAY), "peinture")
		m.ajouter(x[2], func() -> Material: return MateriauxVoiture.lointain(), "vitrage")
		r[x[0]] = m
	r.ombre = MaillageDiffere.new()
	(r.ombre as MaillageDiffere).ajouter(ferme, func() -> Material: return null, "ombre")
	return r


## Largeur moyenne d'une pièce : sa surface divisée par sa longueur.
static func _largeur(g: GeoVoiture) -> float:
	var s := 0.0
	for k in range(0, g.i.size(), 3):
		var a := g.p[g.i[k]]
		s += (g.p[g.i[k + 1]] - a).cross(g.p[g.i[k + 2]] - a).length() * 0.5
	var t := g.boite_englobante().size
	return s / maxf(0.01, maxf(t.x, maxf(t.y, t.z)))


## Ajoute la pièce `g` sous cette teinte, sans changer `g` (elle sert aussi à la caisse détaillée).
static func _ajouter_teint(a: GeoVoiture, g: GeoVoiture, teinte: Color) -> void:
	var c := PackedColorArray()
	c.resize(g.p.size())
	c.fill(teinte)
	var gardees := g.c
	g.c = c
	a.ajouter(g)
	g.c = gardees
