class_name GestesPieces
extends GestesTravail
## Gestes des autres pièces (portage de js/46-meca-gestes.js : SPECS + buildGeneric, buildPlugsBelt) :
##   pièces à fixations (filtre à air, batterie, alternateur, démarreur, injecteurs, sonde lambda, ampoules, balais
##   d'essuie-glace, filtre d'habitacle) : chaque fixation se dévisse (0,9 s) et part dans le bac magnétique ; la dernière
##   retirée libère la pièce (sinon « Déposer », 0,7 s) ; la pièce usée est posée au sol près de la voiture ; la neuve se
##   monte (0,8 s) ; les fixations se revissent.
##   pièces sous un couvercle (kit de distribution sous son carter, embrayage derrière la boîte de vitesses) : fixations,
##   couvercle déposé (0,6 s), pièce, couvercle reposé, fixations.
##   bougies : par cylindre, les étapes de js/46 (connecteur, bobine crayon, bougie, écartement des électrodes, couple) ;
##   bougies de préchauffage pour un diesel (cosse, bougie, couple).
##   courroie d'accessoires : repérer le passage, détendre et goupiller le tendeur, sortir la courroie, contrôler les
##   galets, passer la neuve, relâcher le tendeur, vérifier les gorges.
## Une pièce est déposée (atelier.demonter) quand tous ses exemplaires sont sortis, posée (atelier.monter) quand tous
## sont neufs. Note (js/46 MWG.malus) : une vis, un clip ou une cosse oubliés dans le bac −1 (au plus −3).
## Repère : celui de la carrosserie (+X à gauche, +Z vers l'avant), ancres du lot 1 (airbox, battery, alternator…) ;
## l'embrayage est sous le plancher de la baie (ancre « bellhousing ») : il se voit pont levé, par en dessous.

const BAC_NOMS := {"vis": "vis", "clip": "clip(s)", "cosse": "cosse(s) de bougie"}

## Pièces génériques : ancre, décalage, maillage (kind), fixations (décalages), libellés et durées de js/46 SPECS.
const SPECS := {
	"filtre_air": {"kind": "air", "ancre": "airbox", "dec": Vector3(0, 0.07, 0), "fix": [Vector3(-0.13, 0.03, -0.09), Vector3(0.13, 0.03, -0.09), Vector3(-0.13, 0.03, 0.09), Vector3(0.13, 0.03, 0.09)],
		"fix_outil": "tournevis", "fix_nom": "Clip du couvercle", "fix_lab": "Déclipser le couvercle", "fix_re": "Reclipser le couvercle", "bac": "clip",
		"dep_lab": "Sortir le filtre à air", "pose_lab": "Poser le filtre à air neuf"},
	"batterie": {"kind": "bat", "ancre": "battery", "dec": Vector3(0, -0.1, 0), "fix": [Vector3(0.08, 0.115, -0.04), Vector3(-0.08, 0.115, -0.04), Vector3(0.125, 0.0, 0.0)],
		"fix_nom": "Cosse ou bride de batterie", "fix_lab": "Desserrer la cosse / la bride", "fix_re": "Resserrer la cosse / la bride",
		"dep_lab": "Sortir la batterie", "pose_lab": "Poser la batterie neuve", "rayon": 0.12},
	"alternateur": {"kind": "alt", "ancre": "alternator", "fix": [Vector3(0.0, 0.07, 0.045), Vector3(0.0, 0.07, -0.045), Vector3(0.0, -0.06, 0.0)],
		"fix_nom": "Fixation de l'alternateur", "dep_lab": "Déposer l'alternateur", "pose_lab": "Monter l'alternateur neuf", "rayon": 0.1},
	"demarreur": {"kind": "start", "ancre": "starter", "fix": [Vector3(0.0, 0.05, 0.05), Vector3(0.0, 0.05, -0.05), Vector3(0.0, -0.04, 0.05)],
		"fix_nom": "Fixation du démarreur", "dep_lab": "Déposer le démarreur", "pose_lab": "Monter le démarreur neuf", "rayon": 0.1},
	"injecteurs": {"kind": "rail", "ancre": "inj", "fix": [Vector3(0.12, 0.02, 0.0), Vector3(-0.12, 0.02, 0.0)],
		"fix_nom": "Fixation de la rampe", "dep_lab": "Sortir la rampe et les injecteurs", "pose_lab": "Monter les injecteurs neufs", "rayon": 0.12},
	"courroie_dist": {"kind": "timing", "ancre": "timing", "fix": [Vector3(0.02, 0.09, 0.07), Vector3(0.02, 0.09, -0.07), Vector3(0.02, -0.09, 0.07), Vector3(0.02, -0.09, -0.07)],
		"fix_nom": "Vis du carter de distribution", "cover": {"nom": "Carter de distribution", "taille": Vector3(0.03, 0.24, 0.2)},
		"dep_lab": "Déposer la courroie, le galet et la pompe", "pose_lab": "Poser le kit de distribution neuf", "pose_hold": 0.8, "rayon": 0.12},
	"embrayage": {"kind": "clutch", "ancre": "bellhousing", "fix": [Vector3(0.0, -0.115, 0.12), Vector3(0.1, -0.115, 0.12), Vector3(0.0, -0.115, -0.12), Vector3(0.1, -0.115, -0.12), Vector3(-0.1, -0.115, 0.0)],
		"fix_nom": "Câbles, support, cardan et vis de cloche de la boîte", "fix_lab": "Déposer ou dévisser", "cover": {"nom": "Boîte de vitesses", "taille": Vector3(0.3, 0.22, 0.34)},
		"dep_lab": "Déposer l'embrayage", "pose_lab": "Poser l'embrayage neuf (centrage)", "rayon": 0.16},
	"sonde_lambda": {"kind": "lambda", "ancre": "lambda", "fix": [Vector3(0.0, 0.09, 0.0)], "fix_outil": "pinces", "fix_nom": "Connecteur de la sonde",
		"fix_lab": "Débrancher le connecteur", "fix_re": "Rebrancher le connecteur", "dep_outil": "cliquet",
		"dep_lab": "Dévisser la sonde lambda", "pose_lab": "Visser la sonde neuve", "rayon": 0.06},
	"ampoules": {"kind": "bulb", "ancre": "headL", "dec": Vector3(0, 0, -0.1), "fix": [Vector3(0.05, 0.06, -0.03), Vector3(-0.05, 0.06, -0.03)], "fix_outil": "tournevis",
		"fix_nom": "Clip du cache de phare", "fix_lab": "Déclipser le cache", "fix_re": "Reclipser le cache", "bac": "clip",
		"dep_lab": "Sortir l'ampoule grillée", "pose_lab": "Monter l'ampoule neuve", "rayon": 0.1},
	"essuie": {"kind": "wiper", "ancre": "wiperD", "dec": Vector3(0, 0.02, 0), "fix": [Vector3(0.0, 0.03, 0.0)], "fix_outil": "main", "fix_nom": "Bras d'essuie-glace",
		"fix_lab": "Relever le bras", "fix_re": "Rabaisser le bras", "dep_lab": "Déclipser et sortir le balai", "pose_lab": "Clipser le balai neuf", "rayon": 0.2},
	"filtre_hab": {"kind": "cab", "ancre": "cabin", "boite_a_gants": true, "fix": [Vector3(0.15, 0.0, -0.09), Vector3(-0.15, 0.0, -0.09)], "fix_outil": "main",
		"fix_nom": "Butée de la trappe de la boîte à gants", "fix_lab": "Libérer la butée : la trappe s'abaisse", "fix_re": "Remettre la butée : la trappe se referme",
		"dep_lab": "Sortir le filtre d'habitacle", "pose_lab": "Poser le filtre d'habitacle neuf", "rayon": 0.12},
}

## Bougies d'allumage (js/46 PLUG_E) et de préchauffage (PLUG_D) : étapes par cylindre.
const BOUGIES_E := [
	{"lab": "Débrancher le connecteur de la bobine", "hold": 0.5, "ph": "dep"},
	{"lab": "Dévisser la vis de la bobine et extraire la bobine crayon", "hold": 1.2, "ph": "dep", "bac": 1},
	{"lab": "Dévisser la bougie usée (douille à bougie et rallonge)", "hold": 1.3, "ph": "dep", "sortie": true},
	{"lab": "Visser la bougie neuve et la serrer au couple (25 N·m)", "hold": 1.6, "ph": "pose", "neuve": true, "ecart": true},
	{"lab": "Remettre la bobine et revisser sa vis", "hold": 1.0, "ph": "pose", "bac": -1},
	{"lab": "Rebrancher le connecteur (clic)", "hold": 0.4, "ph": "pose"},
]
const BOUGIES_D := [
	{"lab": "Dévisser l'écrou de la cosse et retirer la cosse d'alimentation", "hold": 1.0, "ph": "dep", "bac": 1, "bk": "cosse"},
	{"lab": "Dévisser la bougie de préchauffage (doucement : elle casse facilement)", "hold": 1.7, "ph": "dep", "sortie": true},
	{"lab": "Visser la bougie de préchauffage neuve et la serrer au couple (15 N·m)", "hold": 1.6, "ph": "pose", "neuve": true},
	{"lab": "Remettre la cosse et revisser son écrou", "hold": 1.0, "ph": "pose", "bac": -1, "bk": "cosse"},
]

var e := {}
var _v := {}            ## visuels par pièce : {base, usee, neuve, fix: [], cover}
var _bougies: Array = []
var _courroie := {}
var _au_sol := 0        ## nombre de pièces usées posées au sol (rangée près de la voiture)


static func pieces_prises() -> Array:
	return SPECS.keys() + ["bougies", "courroie_acc"]


func _init() -> void:
	e = {"phase": "aucun", "s": {}, "bp": {}, "cr": {}, "bac": {}}


# ═══════════ Ce que l'atelier appelle ═══════════

func commencer() -> void:
	name = "GestesPieces_" + str(ordre.id)
	e.phase = "travail"
	for id: String in SPECS:
		if _concerne(id):
			_construire(id)
	if _concerne("bougies"):
		_construire_bougies()
	if _concerne("courroie_acc"):
		_construire_courroie()
	if _v.has("embrayage") or _v.has("sonde_lambda"):
		_construire_baladeuse()
	# la batterie et la boîte d'origine sont dans la baie : on les sépare, la pièce des gestes les remplace
	var origine := {"batterie": "batterie", "embrayage": "boite"}
	for id: String in origine:
		if _v.has(id):
			var p: Dictionary = voiture.carrosserie.separer_baie()
			if p.has(origine[id]):
				_v[id].origine = p[origine[id]]
				(p[origine[id]] as Node3D).visible = id != "batterie"   # la boîte reste jusqu'à sa dépose
	_visuels()


func arreter() -> void:
	e.phase = "aucun"
	atelier.jeu.interactions.retirer_par_nom("pieces:%s:" % ordre.id)
	if voiture and is_instance_valid(voiture):
		voiture.carrosserie.reunir_baie()
	for id: String in _v:
		var v: Dictionary = _v[id]
		for n: Variant in [v.base, v.usee, v.get("cover")]:
			if n != null and is_instance_valid(n):
				(n as Node).queue_free()
	for u: Dictionary in _bougies:
		if is_instance_valid(u.base):
			(u.base as Node).queue_free()
		if is_instance_valid(u.usee):
			(u.usee as Node).queue_free()
	if _baladeuse and is_instance_valid(_baladeuse):
		_baladeuse.queue_free()
	for k: String in ["courroie", "tendeur", "usee"]:
		if _courroie.get(k) != null and is_instance_valid(_courroie[k]):
			(_courroie[k] as Node).queue_free()
	queue_free()


func manque() -> String:
	for id: String in SPECS:
		if not _concerne(id):
			continue
		var s: Dictionary = _etat(id)
		var sp: Dictionary = SPECS[id]
		var nom := _nom_piece(id)
		var r := atelier.acces(ordre, id)
		if _voulu(id) and int(s.x) == 0:
			if r != "":
				return "%s : %s" % [nom, r]
			if (s.f as Array).has(1):
				return "%s : %s." % [nom, str(sp.get("fix_lab", "Dévisser")).to_lower() if sp.has("fix_lab") else "dévissez les fixations"]
			if sp.has("cover") and int(s.cv) == 1:
				return "%s : déposez %s." % [nom, str(sp.cover.nom).to_lower()]
			return "%s : %s." % [nom, str(sp.dep_lab).to_lower()]
		if int(s.x) == 1:
			return "%s : %s." % [nom, str(sp.pose_lab).to_lower()]
		if sp.has("cover") and int(s.cv) == 0:
			return "%s : reposez %s." % [nom, str(sp.cover.nom).to_lower()]
		if (s.f as Array).has(0):
			return "%s : %s." % [nom, str(sp.get("fix_re", "revissez les fixations")).to_lower()]
	if _concerne("bougies"):
		var pas := _pas_bougies()
		for i in (e.bp.st as Array).size():
			var k := int(e.bp.st[i])
			if k < pas.size() and (_voulu("bougies") or k > 0):
				return "Bougie %d/%d : %s." % [i + 1, (e.bp.st as Array).size(), str(pas[k].lab).to_lower()]
	if _concerne("courroie_acc"):
		var k := int(e.cr.k)
		if k < 7 and (_voulu("courroie_acc") or k > 0):
			return "Courroie d'accessoires : %s." % _texte_courroie(k).to_lower()
	return ""


func blocage() -> Array:
	var l := []
	for id: String in SPECS:
		if not e.s.has(id):
			continue
		var s: Dictionary = e.s[id]
		if int(s.x) == 1 or (s.f as Array).has(0) or int(s.get("cv", 1)) == 0:
			l.append("%s : pièce ou fixations à remonter" % _nom_piece(id).to_lower())
	if not e.bp.is_empty():
		var fin := _pas_bougies().size()
		if (e.bp.st as Array).any(func(x: int) -> bool: return x > 0 and x < fin):
			l.append("remontez toutes les bougies, bobines et connecteurs")
	if not e.cr.is_empty() and int(e.cr.k) > 0 and int(e.cr.k) < 7:
		l.append("remontez et tendez la courroie d'accessoires")
	return l


func raison_baisser() -> String:
	if e.s.has("embrayage"):
		var s: Dictionary = e.s.embrayage
		if int(s.cv) == 0 or int(s.x) == 1:
			return "La boîte de vitesses est déposée : remontez-la avant de baisser le pont."
	return ""


func malus() -> float:
	var m := 0.0
	for k: String in e.bac:
		m += float(e.bac[k])
	return minf(3.0, m)


func remarques() -> Array:
	var parts := []
	for k: String in e.bac:
		if int(e.bac[k]) > 0:
			parts.append("%d %s" % [int(e.bac[k]), BAC_NOMS.get(k, k)])
	return ["pièces oubliées dans le bac magnétique (%s)" % ", ".join(parts)] if not parts.is_empty() else []


func etapes() -> Array:
	var l := []
	for id: String in SPECS:
		if not (_voulu(id) or _fait(id)):
			continue
		var sp: Dictionary = SPECS[id]
		var s: Dictionary = _etat(id)
		var nom := _nom_piece(id)
		var zone := str(Catalogues.piece(id).zone)
		if zone == "capot" and not l.any(func(x: Array) -> bool: return x[0] == "Ouvrir le capot"):
			l.append(["Ouvrir le capot", int(ordre.st.capot) == 1 or _fait(id)])
		elif zone == "dessous":
			l.append(["Lever le pont", atelier.leve(ordre) or _fait(id)])
		l.append(["%s : pièce usée sortie (%s%s)" % [nom, str(sp.get("fix_nom", "fixations")).to_lower(), ", " + str(sp.cover.nom).to_lower() if sp.has("cover") else ""], int(s.x) >= 1 or _fait(id)])
		l.append(["%s, puis remonter et revisser" % str(sp.pose_lab), _fait(id) and not (s.f as Array).has(0) and int(s.get("cv", 1)) == 1])
	if _voulu("bougies") or _fait("bougies"):
		var n := (e.bp.get("st", []) as Array).size()
		if not l.any(func(x: Array) -> bool: return x[0] == "Ouvrir le capot"):
			l.append(["Ouvrir le capot", int(ordre.st.capot) == 1 or _fait("bougies")])
		l.append(["Bougies neuves (%d cylindres)" % n, _fait("bougies")])
	if _voulu("courroie_acc") or _fait("courroie_acc"):
		l.append(["Repérer le passage de la courroie", bool(e.cr.get("sch", false))])
		l.append(["Détendre et bloquer le tendeur", int(e.cr.get("k", 0)) >= 2])
		l.append(["Courroie neuve en place, tendeur relâché", _fait("courroie_acc")])
	var sous_capot := pieces_prises().any(func(id: String) -> bool: return (_voulu(id) or _fait(id)) and str(Catalogues.piece(id).zone) == "capot")
	if sous_capot:
		l.append(["Refermer le capot", int(ordre.st.capot) == 0])
	return l


## Travail automatique (js/55) : tout est fait proprement, d'un coup.
## Travail automatique : gestes finis. Les pièces, elles, sont échangées par Atelier.travail_auto (inventaire, temps, avance).
func faire_tout() -> void:
	for id: String in e.s:
		var s: Dictionary = e.s[id]
		s.f = (s.f as Array).map(func(_x: int) -> int: return 1)
		s.cv = 1
		s.x = 2 if _voulu(id) or _fait(id) else 0
	if not e.bp.is_empty():
		e.bp.st = (e.bp.st as Array).map(func(_x: int) -> int: return _pas_bougies().size())
	if not e.cr.is_empty():
		e.cr.k = 7
	e.bac = {}
	_visuels()


func ecrire() -> Dictionary:
	return e.duplicate(true)


func lire(d: Dictionary) -> void:
	if d.has("s"):
		e.merge(d, true)


# ═══════════ Règles ═══════════

func _voulu(id: String) -> bool:
	return (ordre.ordre as Array).has(id) and not ordre.done.has(id)


func _fait(id: String) -> bool:
	return (ordre.ordre as Array).has(id) and ordre.done.has(id)


## La pièce est dans l'ordre, ou déjà touchée (js/46 relevant).
func _concerne(id: String) -> bool:
	if not (ordre.ordre as Array).has(id) and not e.s.has(id):
		return false
	if not ordre.parts.has(id) or ordre.parts[id].has("na"):
		return false
	var c := voiture.carrosserie
	match id:
		"bougies":
			return not bool(c.modele.car.get("ev", false)) and c.ancres.get("coils") is Array
		"courroie_acc":
			return not bool(c.modele.car.get("ev", false)) and c.ancres.has("belt")
	return c.ancre(str(SPECS[id].ancre)) != Vector3.INF


func _nom_piece(id: String) -> String:
	return PiecesAuto.nom(str(ordre.mdl), id).split(" (")[0]


func _etat(id: String) -> Dictionary:
	if not e.s.has(id):
		var sp: Dictionary = SPECS[id]
		e.s[id] = {"f": (sp.fix as Array).map(func(_p: Vector3) -> int: return 1), "cv": 1, "x": 0}
	return e.s[id]


func _bac(k: String, n: int) -> void:
	e.bac[k] = maxi(0, int(e.bac.get(k, 0)) + n)
	if int(e.bac[k]) == 0:
		e.bac.erase(k)


func _neuve_dispo(id: String) -> bool:
	return atelier.inventaire.trouver_a_monter(ordre, id, atelier.ordres) >= 0


## Accès, niveau et outil (js/46 need / levelOK / toolGate).
func _porte(id: String) -> String:
	return atelier.raison_geste(ordre, id)


## La zone de la pièce se voit : capot ouvert, pont levé (dessous), ou tout de suite (cabine, phares, essuie-glace).
func _zone_visible(id: String) -> bool:
	match str(Catalogues.piece(id).zone):
		"capot":
			return id in ["ampoules", "essuie"] or int(ordre.st.capot) == 1
		"cabine":
			return true
	return atelier.leve(ordre)


func _deposer(id: String) -> bool:
	if ordre.rem.has(id) or ordre.done.has(id):
		return true
	var r := atelier.demonter(ordre, id)
	if r != "":
		Interface.notifier(r, "attention")
		return false
	return true


func _poser(id: String) -> bool:
	if ordre.done.has(id):
		return true
	var r := atelier.monter(ordre, id)
	if r != "":
		Interface.notifier(r, "attention")
		return false
	return true


func _pas_bougies() -> Array:
	return BOUGIES_D if str(voiture.carrosserie.modele.car.get("eng", {}).get("fuel", "")) == "diesel" else BOUGIES_E


# ═══════════ Visuels ═══════════

func _mat(c: Color, rug := 0.5, metal := 0.0) -> StandardMaterial3D:
	return MateriauxVoiture.uni(c, rug, metal)


func _boite(p: Node3D, t: Vector3, pos: Vector3, c: Color, rug := 0.6, metal := 0.0) -> MeshInstance3D:
	return Outils3D.boite(p, t, pos, _mat(c, rug, metal))


func _cyl(p: Node3D, r: float, h: float, pos: Vector3, c: Color, axe := "y", seg := 16, rug := 0.5, metal := 0.0) -> MeshInstance3D:
	var mi := Outils3D.cylindre(p, r, h, pos, _mat(c, rug, metal), seg)
	if axe == "x":
		mi.rotation.z = PI * 0.5
	elif axe == "z":
		mi.rotation.x = PI * 0.5
	return mi


func _vis(p: Node3D, pos: Vector3) -> MeshInstance3D:
	return _cyl(p, 0.012, 0.016, pos, Color(0.81, 0.83, 0.85), "y", 6, 0.3, 0.9)


## Maillage d'une pièce, usée (sale, foncée) ou neuve (js/46 mkProxy).
func _maillage(kind: String, usee: bool) -> Node3D:
	var g := Node3D.new()
	var acier := Color(0.78, 0.8, 0.83)
	match kind:
		"air":
			_boite(g, Vector3(0.26, 0.04, 0.18), Vector3.ZERO, Color(0.17, 0.16, 0.15) if usee else Color(0.91, 0.9, 0.85), 0.95)
			for i in range(-5, 6):
				_boite(g, Vector3(0.006, 0.045, 0.18), Vector3(i * 0.022, 0, 0), Color(0.09, 0.08, 0.07) if usee else Color(0.78, 0.77, 0.71), 0.95)
		"cab":
			_boite(g, Vector3(0.2, 0.03, 0.16), Vector3.ZERO, Color(0.29, 0.29, 0.27) if usee else Color(0.91, 0.9, 0.85), 0.95)
			for i in range(-4, 5):
				_boite(g, Vector3(0.005, 0.034, 0.16), Vector3(i * 0.02, 0, 0), Color(0.18, 0.18, 0.16) if usee else Color(0.78, 0.77, 0.71), 0.95)
		"bat":
			_boite(g, Vector3(0.25, 0.19, 0.175), Vector3(0, 0.0, 0), Color(0.1, 0.11, 0.12), 0.7)
			_boite(g, Vector3(0.25, 0.012, 0.175), Vector3(0, 0.1, 0), Color(0.16, 0.17, 0.19) if not usee else Color(0.42, 0.42, 0.36), 0.7)
			_cyl(g, 0.012, 0.025, Vector3(0.08, 0.115, -0.04), Color(0.75, 0.12, 0.1))
			_cyl(g, 0.012, 0.025, Vector3(-0.08, 0.115, -0.04), Color(0.1, 0.1, 0.1))
			if usee:   # sulfatation blanche sur les bornes
				_cyl(g, 0.017, 0.008, Vector3(0.08, 0.108, -0.04), Color(0.86, 0.88, 0.8), "y", 10, 1.0)
		"alt":
			_cyl(g, 0.065, 0.1, Vector3.ZERO, Color(0.42, 0.4, 0.37) if usee else Color(0.78, 0.8, 0.82), "x", 18, 0.5, 0.6)
			_cyl(g, 0.03, 0.03, Vector3(0.07, 0, 0), acier, "x", 12, 0.3, 0.9)
			for i in 6:
				_boite(g, Vector3(0.1, 0.006, 0.02), Vector3(0, cos(i * PI / 3.0) * 0.06, sin(i * PI / 3.0) * 0.06), Color(0.25, 0.25, 0.25))
		"start":
			_cyl(g, 0.045, 0.14, Vector3.ZERO, Color(0.23, 0.22, 0.2) if usee else Color(0.18, 0.19, 0.21), "x", 16, 0.6, 0.4)
			_cyl(g, 0.025, 0.1, Vector3(0.0, 0.06, 0), Color(0.35, 0.33, 0.3) if usee else acier, "x", 12, 0.4, 0.7)
		"rail":
			_cyl(g, 0.012, 0.3, Vector3.ZERO, acier, "x", 10, 0.3, 0.9)
			for i in 4:
				_cyl(g, 0.009, 0.07, Vector3(-0.105 + i * 0.07, -0.045, 0), Color(0.23, 0.19, 0.16) if usee else Color(0.7, 0.72, 0.75), "y", 10, 0.4, 0.6)
		"timing":
			_cyl(g, 0.07, 0.022, Vector3(0, 0.06, 0.03), Color(0.12, 0.12, 0.12), "x", 20)
			_cyl(g, 0.045, 0.022, Vector3(0, -0.07, -0.04), Color(0.12, 0.12, 0.12), "x", 20)
			_boite(g, Vector3(0.024, 0.15, 0.012), Vector3(0, 0.0, 0.085), Color(0.29, 0.27, 0.26) if usee else Color(0.05, 0.05, 0.05))
			_boite(g, Vector3(0.024, 0.15, 0.012), Vector3(0, -0.005, -0.075), Color(0.29, 0.27, 0.26) if usee else Color(0.05, 0.05, 0.05))
			_cyl(g, 0.025, 0.03, Vector3(0.01, 0.0, -0.01), acier if not usee else Color(0.45, 0.42, 0.38), "x", 12, 0.3, 0.8)
		"clutch":
			_cyl(g, 0.12, 0.02, Vector3.ZERO, Color(0.35, 0.29, 0.23) if usee else Color(0.54, 0.42, 0.23), "x", 24, 0.9)
			_cyl(g, 0.14, 0.03, Vector3(0.03, 0, 0), Color(0.3, 0.31, 0.33), "x", 24, 0.5, 0.6)
			_cyl(g, 0.03, 0.045, Vector3(0.0, 0, 0), acier, "x", 12, 0.3, 0.8)
		"lambda":
			_cyl(g, 0.008, 0.09, Vector3.ZERO, Color(0.3, 0.27, 0.24) if usee else acier, "y", 10, 0.4, 0.8)
			_cyl(g, 0.014, 0.016, Vector3(0, 0.02, 0), Color(0.72, 0.74, 0.77), "y", 6, 0.3, 0.9)
			_cyl(g, 0.004, 0.1, Vector3(0, 0.08, 0), Color(0.1, 0.1, 0.1))
		"bulb":
			var verre := MeshInstance3D.new()
			var sp := SphereMesh.new()
			sp.radius = 0.022
			sp.height = 0.044
			verre.mesh = sp
			verre.material_override = _mat(Color(0.23, 0.19, 0.13) if usee else Color(1.0, 0.95, 0.69), 0.2)
			g.add_child(verre)
			_cyl(g, 0.018, 0.03, Vector3(0, -0.03, 0), acier, "y", 12, 0.3, 0.9)
		"wiper":
			_boite(g, Vector3(0.5, 0.012, 0.02), Vector3.ZERO, Color(0.23, 0.23, 0.23) if usee else Color(0.05, 0.05, 0.05))
			_boite(g, Vector3(0.5, 0.008, 0.008), Vector3(0, 0.012, 0), acier, 0.3, 0.8)
			if usee:
				_boite(g, Vector3(0.12, 0.014, 0.022), Vector3(0.1, 0, 0), Color(0.54, 0.48, 0.42))
		"plug":
			_cyl(g, 0.007, 0.03, Vector3(0, -0.005, 0), Color(0.91, 0.9, 0.85) if usee else Color(0.98, 0.98, 0.98))
			_cyl(g, 0.011, 0.012, Vector3(0, -0.025, 0), Color(0.42, 0.35, 0.29) if usee else Color(0.85, 0.87, 0.9), "y", 6, 0.3, 0.9)
		"belt":
			var t := TorusMesh.new()
			t.inner_radius = 0.12
			t.outer_radius = 0.135
			t.rings = 32
			var mt := MeshInstance3D.new()
			mt.mesh = t
			mt.material_override = _mat(Color(0.29, 0.27, 0.26) if usee else Color(0.04, 0.04, 0.04), 0.9)
			mt.rotation.z = PI * 0.5
			mt.scale = Vector3(1.0, 1.0, 1.25)
			g.add_child(mt)
		_:
			_boite(g, Vector3(0.1, 0.06, 0.1), Vector3.ZERO, acier)
	return g


func _repere(id: String) -> Vector3:
	var sp: Dictionary = SPECS[id]
	var c := voiture.carrosserie
	var p := c.ancre(str(sp.ancre))
	if bool(sp.get("boite_a_gants", false)):
		# derrière la boîte à gants, côté passager (l'ancre « cabin » est le siège conducteur)
		p = Vector3(-p.x, p.y - 0.3, p.z + 0.62)
	return p + (sp.get("dec", Vector3.ZERO) as Vector3)


func _construire(id: String) -> void:
	var sp: Dictionary = SPECS[id]
	var c := voiture.carrosserie
	var s := _etat(id)
	var base := Node3D.new()
	base.name = "Piece_" + id
	base.position = _repere(id)
	c.add_child(base)
	var u := int(ordre.parts[id].get("u0", ordre.parts[id].get("u", 50)))
	var usee := _maillage(str(sp.kind), u > 60 or _voulu(id))
	var neuve := _maillage(str(sp.kind), false)
	base.add_child(usee)
	base.add_child(neuve)
	var fix := []
	for p: Vector3 in sp.fix:
		var m := _vis(base, p)
		m.name = "Fixation"
		fix.append(m)
	var cover: Node3D = null
	if sp.has("cover"):
		cover = Node3D.new()
		cover.name = "Couvercle_" + id
		base.add_child(cover)
		_boite(cover, sp.cover.taille, Vector3(0.0, 0.0, 0.0) if id == "embrayage" else Vector3(0.02, 0, 0), Color(0.46, 0.48, 0.5) if id == "embrayage" else Color(0.12, 0.12, 0.13), 0.5, 0.3)
	_v[id] = {"base": base, "usee": usee, "neuve": neuve, "fix": fix, "cover": cover, "sol": false}
	_interactions_piece(id)


## Pièce usée posée au sol, à côté de la voiture (repère du monde : le pont peut être levé) — js/46 floorSpot.
func _poser_au_sol(n: Node3D) -> void:
	var c := voiture.carrosserie
	var hw := float(c.modele.car.get("W", 1.75)) / 2.0
	var i := _au_sol
	_au_sol += 1
	var local := Vector3(-(hw + 0.6 + 0.45 * (i % 3)), 0, 1.2 - 0.45 * floori(i / 3.0))
	var p := c.global_transform * local
	p.y = float(atelier.jeu.ville.hauteur_sol(p.x, p.z)) + 0.05
	var t := n.global_transform
	n.get_parent().remove_child(n)
	atelier.add_child(n)
	n.global_transform = Transform3D(Basis(Vector3.UP, c.global_rotation.y), p)
	n.scale = t.basis.get_scale()


func _visuels() -> void:
	if voiture == null or not is_instance_valid(voiture):
		return
	for id: String in _v:
		var v: Dictionary = _v[id]
		var s: Dictionary = e.s[id]
		var zone := _zone_visible(id)
		(v.base as Node3D).visible = zone or id in ["embrayage", "sonde_lambda", "demarreur"]
		var x := int(s.x)
		var cv := int(s.cv) == 1
		for i in (v.fix as Array).size():
			(v.fix[i] as Node3D).visible = int(s.f[i]) == 1
		if v.cover != null:
			(v.cover as Node3D).visible = cv
		if v.get("origine") != null and id == "embrayage" and is_instance_valid(v.origine):
			(v.origine as Node3D).visible = cv
		if x >= 1 and not v.sol:
			v.sol = true
			_poser_au_sol(v.usee)
		(v.usee as Node3D).visible = x >= 1 or not (v.cover != null and cv)
		(v.neuve as Node3D).visible = x == 2 and not (v.cover != null and cv)
		if x == 0 and v.cover != null:
			(v.usee as Node3D).visible = not cv
	for i in _bougies.size():
		var u: Dictionary = _bougies[i]
		var k := int(e.bp.st[i])
		var pas := _pas_bougies()
		var sortie := pas.find_custom(func(q: Dictionary) -> bool: return q.get("sortie", false)) + 1
		var coil: Array = [2, 5] if pas == BOUGIES_E else [1, 3]
		(u.base as Node3D).visible = int(ordre.st.capot) == 1
		var dehors: bool = k >= int(coil[0]) and k < int(coil[1])
		(u.bobine as Node3D).position = Vector3(0.07, 0.1, 0) if dehors else Vector3.ZERO
		(u.bobine as Node3D).rotation.z = 0.6 if dehors else 0.0
		(u.neuve as Node3D).visible = k >= sortie + 1
		if k >= sortie and not u.sol:
			u.sol = true
			_poser_au_sol(u.usee)
		(u.usee as Node3D).visible = true
	if not _courroie.is_empty():
		var k := int(e.cr.k)
		(_courroie.courroie as Node3D).visible = int(ordre.st.capot) == 1
		(_courroie.tendeur as Node3D).visible = int(ordre.st.capot) == 1
		(_courroie.neuve as Node3D).visible = k >= 5
		if k >= 3 and not _courroie.sol:
			_courroie.sol = true
			_poser_au_sol(_courroie.usee)
		(_courroie.usee as Node3D).visible = true
		(_courroie.bras as Node3D).rotation.x = 0.5 if k >= 1 and k < 6 else 0.0
		(_courroie.goupille as Node3D).visible = k >= 2 and k < 6


func _process(_delta: float) -> void:
	if e.phase == "travail":
		_visuels()
		if _baladeuse:
			var dessous := ["embrayage", "sonde_lambda"].any(func(id: String) -> bool: return _v.has(id) and (_voulu(id) or int(e.s[id].x) == 1 or int(e.s[id].get("cv", 1)) == 0))
			_baladeuse.visible = atelier.leve(ordre) and dessous


## Baladeuse accrochée sous la caisse (travail par en dessous, pont levé) : cage, ampoule, lumière chaude vers le haut.
var _baladeuse: Node3D


func _construire_baladeuse() -> void:
	var c := voiture.carrosserie
	var p := c.ancre("bellhousing")
	if p == Vector3.INF:
		p = c.ancre("under")
	var b := Node3D.new()
	b.name = "Baladeuse"
	b.position = Vector3(p.x * 0.3 - 0.25, float(c.modele.car.get("gc", 0.14)) - 0.3, p.z - 0.35)
	c.add_child(b)
	_cyl(b, 0.03, 0.16, Vector3.ZERO, Color(1.0, 0.95, 0.8), "x", 12, 0.2)
	var verre := b.get_child(0) as MeshInstance3D
	var m := StandardMaterial3D.new()   # matériau propre : ceux de MateriauxVoiture.uni sont partagés
	m.albedo_color = Color(1.0, 0.95, 0.8)
	verre.material_override = m
	m.emission_enabled = true
	m.emission = Color(1.0, 0.9, 0.7)
	m.emission_energy_multiplier = 3.0
	for k in 4:
		_boite(b, Vector3(0.18, 0.006, 0.006), Vector3(0, cos(k * PI / 2.0) * 0.036, sin(k * PI / 2.0) * 0.036), Color(0.9, 0.55, 0.1))
	_cyl(b, 0.004, 0.32, Vector3(0.09, 0.16, 0), Color(0.08, 0.08, 0.08))   # câble jusqu'à la caisse
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.88, 0.7)
	l.light_energy = 2.2
	l.omni_range = 2.6
	l.shadow_enabled = false
	l.position = Vector3(0, -0.05, 0)
	b.add_child(l)
	b.visible = false
	_baladeuse = b


# ═══════════ Points d'interaction ═══════════

func _nom(n: String) -> String:
	return "pieces:%s:%s" % [ordre.id, n]


func _ajouter(nom: String, noeud: Node3D, libelle: Callable, action: Callable, maintien: float,
		visible: Callable, raison: Callable, rayon: float = 0.04, son: String = "cliquet") -> void:
	var it := Interactif.creer(_nom(nom), noeud, libelle, action, maintien)
	it.visible = func() -> bool: return e.phase == "travail" and bool(visible.call())
	it.raison = raison
	it.rayon = rayon
	it.son = son
	atelier.jeu.interactions.ajouter(it)


func _interactions_piece(id: String) -> void:
	var sp: Dictionary = SPECS[id]
	var s: Dictionary = e.s[id]
	var v: Dictionary = _v[id]
	var nom := _nom_piece(id)
	var cover := sp.has("cover")
	var outil_fix := str(sp.get("fix_outil", "cliquet"))
	var auto := not cover and (sp.fix as Array).size() > 0 and str(sp.get("dep_outil", outil_fix)) in ["main", outil_fix]
	var bac := str(sp.get("bac", "vis"))
	var voir := func() -> bool: return _zone_visible(id)
	var deposer := func() -> void:
		s.x = 1
		if not _deposer(id):
			s.x = 0
	# fixations
	for i in (sp.fix as Array).size():
		_ajouter("fix:%s:%d" % [id, i], v.fix[i],
			func() -> String: return "%s · %s" % [str(sp.get("fix_lab", "Dévisser")) if int(s.f[i]) == 1 else str(sp.get("fix_re", "Revisser")), str(sp.get("fix_nom", "Vis"))],
			func() -> void:
				if int(s.f[i]) == 1:
					s.f[i] = 0
					_bac(bac, 1)
					if auto and (s.f as Array).all(func(q: int) -> bool: return q == 0) and int(s.x) == 0:
						deposer.call()
				else:
					s.f[i] = 1
					_bac(bac, -1),
			0.9,
			func() -> bool: return voir.call() and (int(s.f[i]) == 0 or _voulu(id) or int(s.x) != 0),
			func() -> String:
				if int(s.f[i]) == 1:
					return _porte(id) if _voulu(id) else "Rien à faire sur cette pièce."
				if cover and int(s.cv) == 0:
					return "Remettez d'abord %s." % str(sp.cover.nom).to_lower()
				if int(s.x) == 1:
					return "Posez d'abord la pièce neuve."
				return "",
			0.035, "vis" if outil_fix in ["tournevis", "main"] else "cliquet")
	# couvercle
	if cover:
		_ajouter("cv:%s" % id, v.cover,
			func() -> String: return ("Déposer %s" if int(s.cv) == 1 else "Reposer %s") % str(sp.cover.nom).to_lower(),
			func() -> void: s.cv = 0 if int(s.cv) == 1 else 1,
			0.6,
			func() -> bool: return voir.call() and (_voulu(id) or int(s.cv) == 0),
			func() -> String:
				if int(s.cv) == 1:
					if (s.f as Array).has(1):
						return "Retirez d'abord les fixations."
					return _porte(id)
				if int(s.x) == 1:
					return "Posez d'abord la pièce neuve."
				if _voulu(id) and int(s.x) == 0:
					return "Changez d'abord la pièce avant de remonter."
				return "",
			float(sp.get("rayon", 0.1)), "vis")
	# la pièce
	_ajouter("piece:%s" % id, v.base,
		func() -> String: return "%s · %s" % [str(sp.dep_lab) if int(s.x) == 0 else str(sp.pose_lab), nom],
		func() -> void:
			if int(s.x) == 0:
				deposer.call()
			else:
				s.x = 2
				if not _poser(id):
					s.x = 1,
		float(sp.get("dep_hold", 0.7)),
		func() -> bool: return voir.call() and int(s.x) != 2 and (_voulu(id) or int(s.x) == 1) and (not cover or int(s.cv) == 0) and not (auto and int(s.x) == 0),
		func() -> String:
			var r := _porte(id)
			if r != "":
				return r
			if int(s.x) == 0:
				return "Retirez d'abord les fixations." if (s.f as Array).has(1) else ""
			return "" if _neuve_dispo(id) else "Il vous faut la pièce neuve : prenez-la à l'étagère ou commandez-la.",
		float(sp.get("rayon", 0.1)), "vis")
	# durée de pose propre (js/46 poseHold 0,8 s) : réglée à la visée
	for it: Interactif in atelier.jeu.interactions.liste:
		if it.nom == _nom("piece:%s" % id):
			var vis_avant: Callable = it.visible
			it.visible = func() -> bool:
				it.maintien = float(sp.get("pose_hold", 0.8)) if int(s.x) == 1 else float(sp.get("dep_hold", 0.7))
				return bool(vis_avant.call())


# ── bougies : étapes par cylindre (js/46 buildPlugsBelt) ──

func _construire_bougies() -> void:
	var c := voiture.carrosserie
	var pts: Array = c.ancres.coils
	var n := mini(pts.size(), 8)
	if e.bp.is_empty() or (e.bp.st as Array).size() != n:
		e.bp = {"st": [], "ecart": false}
		for i in n:
			e.bp.st.append(0)
	var diesel := _pas_bougies() == BOUGIES_D
	for i in n:
		var base := Node3D.new()
		base.name = "Bougie%d" % i
		base.position = pts[i]
		c.add_child(base)
		var bobine := Node3D.new()
		base.add_child(bobine)
		if diesel:
			_cyl(bobine, 0.009, 0.012, Vector3(0, 0.012, 0), Color(0.81, 0.83, 0.85), "y", 6, 0.3, 0.9)
			_cyl(bobine, 0.003, 0.05, Vector3(0.025, 0.014, 0), Color(0.75, 0.12, 0.1), "x")
		else:
			_cyl(bobine, 0.014, 0.09, Vector3(0, 0.03, 0), Color(0.12, 0.13, 0.15))
			_boite(bobine, Vector3(0.03, 0.022, 0.026), Vector3(0, 0.085, 0), Color(0.19, 0.2, 0.23))
			_boite(bobine, Vector3(0.012, 0.012, 0.03), Vector3(0, 0.09, 0.02), Color(0.9, 0.5, 0.1))
		var usee := _maillage("plug", true)
		var neuve := _maillage("plug", false)
		base.add_child(usee)
		base.add_child(neuve)
		var u := {"base": base, "bobine": bobine, "usee": usee, "neuve": neuve, "sol": false}
		_bougies.append(u)
		_interactions_bougie(i, n, diesel)


func _interactions_bougie(i: int, n: int, diesel: bool) -> void:
	var pas := _pas_bougies()
	var u: Dictionary = _bougies[i]
	var fin := pas.size()
	var sortie := pas.find_custom(func(q: Dictionary) -> bool: return q.get("sortie", false)) + 1
	var nom := "%s %d/%d" % ["Bougie de préchauffage" if diesel else "Bougie et bobine", i + 1, n]
	var pas_courant := func() -> Dictionary: return pas[mini(int(e.bp.st[i]), fin - 1)]
	var ecart_requis := func() -> bool: return bool((pas_courant.call() as Dictionary).get("ecart", false)) and not bool(e.bp.ecart)
	_ajouter("bougie:%d" % i, u.base,
		func() -> String:
			if ecart_requis.call():
				return "Contrôler l'écartement des électrodes de la bougie neuve (cale : 0,8 mm) · %s" % nom
			return "%s · %s" % [str((pas_courant.call() as Dictionary).lab), nom],
		func() -> void:
			if ecart_requis.call():
				e.bp.ecart = true
				Interface.notifier("Écartement contrôlé : 0,8 mm, conforme.", "info")
				return
			var k := int(e.bp.st[i])
			var q: Dictionary = pas[k]
			e.bp.st[i] = k + 1
			if int(q.get("bac", 0)) != 0:
				_bac(str(q.get("bk", "vis")), int(q.bac))
			if k + 1 == sortie and (e.bp.st as Array).all(func(x: int) -> bool: return x >= sortie) and not _deposer("bougies"):
				e.bp.st[i] = k   # inventaire plein : la bougie reste en place
			if k + 1 == fin and (e.bp.st as Array).all(func(x: int) -> bool: return x >= fin):
				_poser("bougies"),
		0.5,
		func() -> bool: return int(ordre.st.capot) == 1 and int(e.bp.st[i]) < fin and (_voulu("bougies") or int(e.bp.st[i]) > 0),
		func() -> String:
			var r := _porte("bougies")
			if r != "":
				return r
			var q: Dictionary = pas_courant.call()
			if bool(q.get("neuve", false)) and not _neuve_dispo("bougies") and not ordre.done.has("bougies"):
				return "Il vous faut des bougies neuves : prenez-les à l'étagère ou commandez-les."
			if bool(q.get("neuve", false)) and not ordre.rem.has("bougies"):
				return "Sortez d'abord toutes les bougies usées."
			return "",
		0.045, "cliquet")
	# durée de maintien de l'étape (js/46 hold)
	for it: Interactif in atelier.jeu.interactions.liste:
		if it.nom == _nom("bougie:%d" % i):
			var vis_avant: Callable = it.visible
			it.visible = func() -> bool:
				it.maintien = 0.6 if ecart_requis.call() else float((pas_courant.call() as Dictionary).hold)
				return bool(vis_avant.call())


# ── courroie d'accessoires (js/46 buildPlugsBelt, F.cr) ──

const COURROIE := [
	# [cible, libellé, maintien, depuis, vers]
	["tendeur", "Faire pivoter le tendeur pour détendre la courroie", 1.2, 0, 1],
	["tendeur", "Bloquer le tendeur avec une goupille", 0.6, 1, 2],
	["courroie", "Sortir la courroie usée des poulies", 0.9, 2, 3],
	["courroie", "Contrôler les galets et les poulies (rotation, jeu, bruit)", 0.8, 3, 4],
	["courroie", "Passer la courroie neuve, poulie de vilebrequin en premier", 1.2, 4, 5],
	["tendeur", "Reprendre le tendeur, retirer la goupille et le relâcher", 1.0, 5, 6],
	["courroie", "Vérifier que la courroie est bien dans toutes les gorges", 0.6, 6, 7],
]


func _texte_courroie(k: int) -> String:
	if k == 0 and not bool(e.cr.get("sch", false)):
		return "Repérer le passage de la courroie (schéma sous le capot)"
	return str(COURROIE[mini(k, 6)][1])


func _construire_courroie() -> void:
	var c := voiture.carrosserie
	if e.cr.is_empty():
		e.cr = {"k": 0, "sch": false}
	var courroie := Node3D.new()
	courroie.name = "CourroieAccessoires"
	courroie.position = c.ancre("belt")
	c.add_child(courroie)
	var u := int(ordre.parts.courroie_acc.get("u0", 60))
	var usee := _maillage("belt", u > 60 or _voulu("courroie_acc"))
	var neuve := _maillage("belt", false)
	courroie.add_child(usee)
	courroie.add_child(neuve)
	var tendeur := Node3D.new()
	tendeur.name = "Tendeur"
	tendeur.position = c.ancre("tens")
	c.add_child(tendeur)
	var bras := Node3D.new()
	tendeur.add_child(bras)
	_cyl(bras, 0.03, 0.025, Vector3.ZERO, Color(0.78, 0.8, 0.83), "x", 16, 0.3, 0.8)
	_cyl(bras, 0.013, 0.016, Vector3(0.015, 0, 0), Color(0.81, 0.83, 0.85), "x", 6, 0.3, 0.9)
	var goupille := _cyl(tendeur, 0.003, 0.05, Vector3(0.02, 0.02, 0), Color(0.95, 0.8, 0.1), "y")
	_courroie = {"courroie": courroie, "usee": usee, "neuve": neuve, "tendeur": tendeur, "bras": bras, "goupille": goupille, "sol": false}
	var faire := func(k: int) -> void:
		if k == 0 and not bool(e.cr.sch):
			e.cr.sch = true
			Interface.notifier("Passage repéré : vilebrequin, alternateur, pompe à eau, compresseur de climatisation, puis le galet tendeur.", "info")
			return
		var vers := int(COURROIE[k][4])
		e.cr.k = vers
		if vers == 3 and not _deposer("courroie_acc"):
			e.cr.k = k
		if vers == 7 and not _poser("courroie_acc"):
			e.cr.k = k
	var raison := func(cible: String) -> String:
		var r := _porte("courroie_acc")
		if r != "":
			return r
		var k := int(e.cr.k)
		if cible == "tendeur" and k == 0 and not bool(e.cr.sch):
			return "Repérez d'abord le passage de la courroie : sans schéma, impossible de la remonter."
		if k == 4 and not _neuve_dispo("courroie_acc"):
			return "Il vous faut une courroie neuve : prenez-la à l'étagère ou commandez-la."
		return ""
	for cible: String in ["courroie", "tendeur"]:
		var it_nom := "courroie:%s" % cible
		_ajouter(it_nom, courroie if cible == "courroie" else tendeur,
			func() -> String:
				var k := int(e.cr.k)
				if cible == "courroie" and k == 0:
					return _texte_courroie(0)
				return str(COURROIE[mini(k, 6)][1]),
			func() -> void: faire.call(int(e.cr.k)),
			0.6,
			func() -> bool:
				var k := int(e.cr.k)
				if int(ordre.st.capot) != 1 or k >= 7 or not (_voulu("courroie_acc") or k > 0):
					return false
				if k == 0 and not bool(e.cr.sch):
					return cible == "courroie"
				return str(COURROIE[k][0]) == cible,
			func() -> String: return raison.call(cible),
			0.14 if cible == "courroie" else 0.05, "cliquet" if cible == "tendeur" else "vis")
		for it: Interactif in atelier.jeu.interactions.liste:
			if it.nom == _nom(it_nom):
				var vis_avant: Callable = it.visible
				it.visible = func() -> bool:
					var k := int(e.cr.k)
					it.maintien = 0.6 if k == 0 and not bool(e.cr.sch) else float(COURROIE[mini(k, 6)][2])
					return bool(vis_avant.call())
