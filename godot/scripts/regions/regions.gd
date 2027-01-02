class_name Regions
extends Node3D
## Le monde autour de la ville (js/45r : registre, chargement progressif ; js/45ra : unités de l'autoroute) :
## rien n'est construit au démarrage. Chaque UNITÉ (morceau de route de 260 m, échangeur, région) est construite quand
## la caméra s'en approche (à moins de 620 m), par TRANCHES de quelques millisecondes réparties sur plusieurs images
## (`await tranche()` dans le constructeur), puis affichée seulement dans la portée de vue (masquée au-delà de 700 m).
##
## API : Regions.instance, WORLD (limites du monde), regions (liste {id, nom, boite, ...}), region_en(x, z),
## preparer_autour(x, z, sync) (sync : tout de suite, pour les tests), pret(), stats() {unites, construites, en_cours,
## tranche_max_ms}, hauteur_sol(x, z) (trottoirs des rues des régions), reseau (Reseau.principal()).

const MONDE := Rect2(-1790.0, -1740.0, 4070.0, 3570.0)   ## js/45r : WORLD {x0 −1790, x1 2280, z0 −1740, z1 1830}
const CHARGE := 860.0          ## distance de préparation (m) : un quartier met cinq secondes à se bâtir, 180 m à 130 km/h, et doit l'être dans la brume
const VUE := 700.0             ## au-delà, l'unité est masquée
const VUE_VILLE := 600.0       ## portée de la caméra du jeu (m), en ville puis en dehors
const VUE_CAMPAGNE := 1600.0
const VUE_BASSE := 285.0       ## les mêmes en réglage bas (la brume de Ciel se ferme un peu avant)
const VUE_VILLE_BASSE := 270.0
const PART_BASSE := 0.6        ## part des distances de vue des arbres et des petits objets
const PRES_BASSE := 90.0       ## rien n'est raccourci en dessous (m)
const TRANCHE_MS := 4.0        ## budget de construction par image (ms)
const PAS_TRANCHE := 36.0      ## longueur de chaussée construite d'un trait (multiple de 4 et de 9 : poteaux, pointillés)
const MORCEAU := 260.0         ## longueur des morceaux de route (js/45ra : TILE)

signal _reprise                 ## une fois par image, et une dernière fois à la fermeture

static var instance: Regions

var reseau: Reseau
var unites: Array[Dictionary] = []
var batis: Array[Rect2] = []             ## bâtiments des régions construites (Verdure plante à leur pied)
var devants: Array[Rect2] = []           ## deux mètres devant les façades d'entrée
var haies: Array = []                    ## morceaux de haie que Verdure garnit de feuilles [place, angle, taille, sol, teinte]
var haies_hautes: Array[Array] = []      ## [pieds, (hauteur, largeur, r, v, b)…] d'un quartier : Verdure les garnit de feuilles de près
var rideaux := PackedVector2Array()      ## pieds des haies hautes et des lisières (Bocage), par paires
var cultures: Array[Rect2] = []          ## blés et labours : ni herbe folle ni fourré (les prés en ont)
var paves: Array[Rect2] = []             ## cours, allées, parvis et quais : rien n'y pousse
var regions: Array[Dictionary] = []
var _horizon: MeshInstance3D
var rotors: Array = []           ## pièces qui tournent sur leur axe z : [Node3D, rad/s] (éoliennes, moulin)
var sols: Array = []             ## surfaces en relief des régions : [Rect2, hauteur (m)]
var tranche_max_ms := 0.0
var _places: Array[Dictionary] = []   ## bancs, terrasses et abribus des unités construites (Trottoir.places)
var _file: Array[Dictionary] = []
var _en_cours: Dictionary = {}
var _debut_tranche := 0
var _budget_ms := TRANCHE_MS
var _minuterie := 0.0
var _ferme := false


func _ready() -> void:
	instance = self
	get_tree().process_frame.connect(_reprendre)
	Arbres.preparer()
	reseau = Reseau.principal()
	regions.append({"id": "centre", "nom": "Centre-ville", "court": "Centre-ville", "boite": Rect2(-310, -310, 620, 620), "limite": 50})
	_unites_routes()
	RegionPins.enregistrer(self)
	RegionPort.enregistrer(self)
	RegionValcombe.enregistrer(self)
	RegionMontagne.enregistrer(self)
	EquipementsAutoroute.enregistrer(self)
	Campagne.enregistrer(self)
	BordsHabites.enregistrer(self)
	Bocage.enregistrer(self)
	_horizon = Campagne.horizon()
	add_child(_horizon)
	_mer_lointaine()
	_portes()
	var eveil := EveilMatieres.new()
	eveil.name = "EveilMatieres"
	add_child(eveil)


## Quitter ou « nouvelle partie » pendant une construction : elle est réveillée une dernière fois, tant que ses nœuds
## existent encore, et sort. Aucune coroutine ne reste suspendue après la partie.
func _exit_tree() -> void:
	_ferme = true
	get_tree().process_frame.disconnect(_reprendre)
	RegionMontagne.arreter()
	_file.clear()
	_reprise.emit()
	if instance == self:
		instance = null


## Ajoute une région (js/45r : addRegion) : d = {id, nom, court, boite (Rect2), limite, construire (Callable(unite))}.
func ajouter_region(d: Dictionary) -> void:
	regions.append(d)
	if d.has("construire"):
		ajouter_unite("reg-" + String(d.id), d.boite, d.construire, true)


## Ajoute une unité de construction : construire = Callable(unite: Dictionary) (coroutine : `await Regions.instance.tranche()`).
func ajouter_unite(id: String, boite: Rect2, construire: Callable, grande: bool = false) -> Dictionary:
	var u := {"id": id, "boite": boite, "construire": construire, "etat": "attente", "racine": null, "grande": grande}
	unites.append(u)
	return u


func ajouter_places(p: Array[Dictionary]) -> void:
	_places.append_array(p)


## Bancs, terrasses et abribus des régions déjà construites.
func places() -> Array[Dictionary]:
	return _places


func region_en(x: float, z: float) -> Dictionary:
	for r in regions:
		if (r.boite as Rect2).has_point(Vector2(x, z)):
			return r
	return {"id": "route", "nom": "En route", "court": "En route", "limite": 80}


# ═══════════ Unités de l'autoroute et des nationales (js/45ra) ═══════════

func _unites_routes() -> void:
	for e in reseau.troncons:
		if not String(e.id).begins_with("A") and not String(e.id).begins_with("RN"):
			continue
		var n := maxi(1, ceili(float(e.longueur) / MORCEAU))
		for k in n:
			var s0: float = k * float(e.longueur) / n
			var s1: float = (k + 1) * float(e.longueur) / n
			var ch := (e.chemin as Chemin).sous_chemin(s0, s1)
			var b := Rect2(ch.pts[0], Vector2.ZERO)
			for p in ch.pts:
				b = b.expand(p)
			var troncon := e
			ajouter_unite("route-%s-%d" % [e.id, k], b.grow(20.0), func(u: Dictionary) -> void: await _construire_morceau(u, troncon, s0, s1))
	for g in reseau.giratoires:
		var h := g
		ajouter_unite("echangeur-" + String(g.id), Rect2(g.cx - 70.0, g.cz - 70.0, 140.0, 140.0), func(u: Dictionary) -> void: await _construire_echangeur(u, h))


func _construire_morceau(u: Dictionary, e: Dictionary, s0: float, s1: float) -> void:
	var r: Node3D = u.racine
	var m := RouteMaillage.new()
	var s := s0
	while s < s1:
		var fin := s + PAS_TRANCHE if s1 - s > PAS_TRANCHE * 1.5 else s1
		m.surface(e, s, fin)
		if not await tranche():
			return
		s = fin
	if s0 == 0.0 and float(e.surface_a) > 0.0:
		m.raccord_ville(e)
	if not await tranche():
		return
	var dec := DecorRegion.new(r, hash(u.id))
	if e.classe == "autoroute":
		# portiques et panneaux 160 m avant chaque échangeur, dans les deux sens (js/45ra : signsOf)
		# (A2 : 90 m, la sortie de l'aire de repos passe là où il serait)
		var avant := float(e.longueur) - (90.0 if e.id == "A2a" else 160.0)
		if avant >= s0 and avant < s1:
			dec.panneau_autoroute(e, avant, false)
		if 160.0 >= s0 and 160.0 < s1:
			dec.panneau_autoroute(e, 160.0, true)
		dec.candelabres_autoroute(e, s0, s1)
	# arbres le long de la route, hors chaussée et hors ville
	if not await tranche():
		return
	dec.arbres_bord(e, s0, s1, reseau)
	if not await tranche():
		return
	await Campagne.abords(e, s0, s1, m, dec, r, self)
	if Regions.ferme():
		return
	await AbordsRoute.border(e, s0, s1, m, dec, r, self)
	if Regions.ferme():
		return
	if not await tranche():
		return
	m.terminer(r, VUE)
	if not await tranche():
		return
	await dec.terminer()


func _construire_echangeur(u: Dictionary, h: Dictionary) -> void:
	var r: Node3D = u.racine
	var m := RouteMaillage.new()
	m.giratoire(h)
	if not await tranche():
		return
	m.giratoire_marques(h)
	if not await tranche():
		return
	m.giratoire_ilot(h)
	if not await tranche():
		return
	var dec := DecorRegion.new(r, hash(u.id))
	Campagne.rond_point(h, dec)
	dec.lampadaires_giratoire(h)
	if not await tranche():
		return
	m.terminer(r, VUE)
	if not await tranche():
		return
	await dec.terminer()


# ═══════════ Chargement progressif ═══════════

## À appeler dans les constructeurs entre deux morceaux de travail : rend la main jusqu'à l'image suivante si le budget de
## la tranche est dépassé. Faux si la partie se ferme : le constructeur doit alors sortir tout de suite.
##
## Règle : une construction n'attend jamais autre chose que `tranche()`, `image_suivante()` ou une autre construction, et
## après chaque attente elle vérifie qu'elle peut continuer (`if not await regions.tranche(): return`, ou
## `if Regions.ferme(): return` après un appel). Sinon elle reprendrait sur une scène libérée.
func tranche() -> bool:
	if _ferme:
		return false
	var ms := (Time.get_ticks_usec() - _debut_tranche) / 1000.0
	if ms > _budget_ms:
		tranche_max_ms = maxf(tranche_max_ms, ms)
		await _reprise
		_debut_tranche = Time.get_ticks_usec()
	return not _ferme


## Attend l'image suivante, quel que soit le budget ; faux si la partie se ferme.
func image_suivante() -> bool:
	if _ferme:
		return false
	await _reprise
	_debut_tranche = Time.get_ticks_usec()
	return not _ferme


## La partie se ferme (ou il n'y en a pas) : les constructions en cours abandonnent.
static func ferme() -> bool:
	return instance == null or instance._ferme


func _reprendre() -> void:
	_reprise.emit()


## Distance au-delà de laquelle un morceau du monde n'est plus dessiné, selon le réglage (et, en réglage bas, selon la brume).
static func vue() -> float:
	if Reglages.qualite > 0:
		return VUE
	return VUE_BASSE if instance and instance._hors_ville else VUE_VILLE_BASSE - 70.0


func _distance(u: Dictionary, p: Vector2) -> float:
	var b: Rect2 = u.boite
	var dx := maxf(maxf(b.position.x - p.x, 0.0), p.x - b.end.x)
	var dz := maxf(maxf(b.position.y - p.y, 0.0), p.y - b.end.y)
	return Vector2(dx, dz).length()


var _hors_ville := false


func _process(delta: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var p := Vector2(cam.global_position.x, cam.global_position.z)
	_minuterie -= delta
	if _minuterie <= 0.0:
		_minuterie = 0.25
		_mettre_a_jour(p)
		if RouteMaillage.materiau_route:
			RouteMaillage.materiau_route.set_shader_parameter("retro", Partie.nuit if (get_parent() as Jeu).mode == "volant" else 0.0)
	# hors de la ville, on voit plus loin (montagnes, mer) : le brouillard cache la coupure
	if cam is CameraJeu:
		var bord := maxf(absf(p.x), absf(p.y))
		_hors_ville = bord >= 330.0
		if Reglages.qualite == 0:
			cam.far = VUE_BASSE + 40.0 if _hors_ville else VUE_VILLE_BASSE      # les collines de l'horizon se placent juste avant
		else:
			cam.far = VUE_CAMPAGNE if _hors_ville else VUE_VILLE
		(get_parent() as Jeu).ciel.regler_brume(smoothstep(330.0, 450.0, bord))
	_suivre_horizon(cam)
	_regler_garages(cam.global_position)
	for r: Array in rotors:
		(r[0] as Node3D).rotation.z += float(r[1]) * delta
	_debut_tranche = Time.get_ticks_usec()
	if _en_cours.is_empty() and not _file.is_empty():
		_lancer(_file.pop_front())


func _mettre_a_jour(p: Vector2) -> void:
	var a_preparer: Array = []
	var regle := false          # un seul morceau par passage
	for u in unites:
		var d := _distance(u, p)
		if u.etat == "attente" and d < CHARGE and not _file.has(u):
			a_preparer.append([d, u])
		if u.racine:
			(u.racine as Node3D).visible = d < vue()
			if u.etat == "pret" and d < vue() and bool(u.get("allege", false)) != (Reglages.qualite == 0) and not regle:
				regle = true
				_alleger(u, Reglages.qualite == 0)
	a_preparer.sort_custom(func(x: Array, y: Array) -> bool: return x[0] < y[0])
	for x: Array in a_preparer:
		_file.append(x[1])


## Réglage bas : arbres, haies et petits objets d'un morceau s'arrêtent plus près. Garages, concessions et enseignes gardent leurs
## distances.
func _alleger(u: Dictionary, oui: bool) -> void:
	u.allege = oui
	for n: Node in (u.racine as Node).get_children():
		if n is Garage or n is Concession or String(n.name).begins_with("Enseigne") or n.is_in_group(&"bocage"):
			continue
		var l: Array = n.find_children("*", "GeometryInstance3D", true, false)
		l.append(n)
		for g: Node in l:
			if g is GeometryInstance3D and (g as GeometryInstance3D).visibility_range_end > PRES_BASSE:
				if oui:
					g.set_meta("portee", (g as GeometryInstance3D).visibility_range_end)
					(g as GeometryInstance3D).visibility_range_end = maxf(PRES_BASSE, (g as GeometryInstance3D).visibility_range_end * PART_BASSE)
			if not oui and g.has_meta("portee"):
				(g as GeometryInstance3D).visibility_range_end = g.get_meta("portee")
				g.remove_meta("portee")


func _lancer(u: Dictionary) -> void:
	_en_cours = u
	u.etat = "construction"
	var r := Node3D.new()
	r.name = String(u.id)
	add_child(r)
	u.racine = r
	await (u.construire as Callable).call(u)
	if _ferme:
		return
	u.etat = "pret"
	_en_cours = {}


## Prépare tout ce qui est à moins de CHARGE mètres du point ; sync : sans rendre la main (tests, téléportations).
func preparer_autour(x: float, z: float, sync: bool = false) -> void:
	_mettre_a_jour(Vector2(x, z))
	if not sync:
		return
	var budget := _budget_ms
	_budget_ms = INF
	while not _en_cours.is_empty():
		if not await image_suivante():
			return
	while not _file.is_empty():
		var u: Dictionary = _file.pop_front()
		_lancer(u)
	_budget_ms = budget


## Construction d'un trait demandée (preparer_autour(…, true)) : ne pas rendre la main.
func immediat() -> bool:
	return _budget_ms == INF


## Rien n'est en préparation (près de la caméra).
func pret() -> bool:
	return _file.is_empty() and _en_cours.is_empty()


func stats() -> Dictionary:
	var c := 0
	for u in unites:
		if u.etat == "pret":
			c += 1
	return {"unites": unites.size(), "construites": c, "en_cours": 0 if _en_cours.is_empty() else 1, "file": _file.size(), "tranche_max_ms": tranche_max_ms}


## Hauteur du sol hors de la ville : trottoirs des rues des régions (0,13 m), sinon 0.
func hauteur_sol(x: float, z: float) -> float:
	if RegionMontagne.RELIEF.has_point(Vector2(x, z)):
		var h := RegionMontagne.hauteur(x, z)
		if h > 0.0:
			return h
	for s: Array in sols:
		if (s[0] as Rect2).has_point(Vector2(x, z)):
			return s[1]
	var q := reseau.plus_proche(x, z)
	if not q.is_empty() and q.classe == "rue":
		var ao := absf(float(q.o))
		if ao > 3.6 and ao < 6.1:
			return 0.13
	return 0.0


## La mer borde le monde à l'est et au nord-est, jusqu'au-delà du brouillard : un seul maillage pour Port-Neuf, la
## Corniche et l'horizon.
func _mer_lointaine() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_normal(Vector3.UP)
	for r: Rect2 in [Rect2(2050, 80, 260, 720), Rect2(1010, -6000, 1300, 5010), Rect2(2310, -6000, 6000, 13000)]:
		var a := r.position
		var b := r.end
		for p: Vector2 in [a, Vector2(b.x, a.y), b, a, b, Vector2(a.x, b.y)]:
			st.add_vertex(Vector3(p.x, 0.02, p.y))
	var mi := MeshInstance3D.new()
	mi.name = "Mer"
	mi.mesh = st.commit()
	var m := ShaderMaterial.new()
	m.shader = preload("res://scripts/regions/mer.gdshader")
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


## Les collines suivent la caméra, juste avant sa limite de vue, à la couleur du brouillard ; invisibles en ville.
func _suivre_horizon(cam: Camera3D) -> void:
	# des abords de la ville, on voit déjà les collines : elles montent de derrière les toits entre 190 et 250 m du centre
	var dehors := smoothstep(190.0, 250.0, maxf(absf(cam.global_position.x), absf(cam.global_position.z)))
	_horizon.visible = dehors > 0.0
	if not _horizon.visible:
		return
	var r := cam.far * 0.93
	_horizon.global_position = Vector3(cam.global_position.x, minf(0.0, cam.global_position.y - 2.0), cam.global_position.z)
	_horizon.scale = Vector3(r, r, r)
	var env := (get_parent() as Jeu).ciel.environnement
	(_horizon.material_override as ShaderMaterial).set_shader_parameter("ampleur", dehors)
	# vers les vraies montagnes, pas de collines peintes : plus sombres que le relief dans la brume, elles flottaient devant le ciel
	var ici := Vector2(cam.global_position.x, cam.global_position.z)
	var vers := RegionMontagne.RELIEF.get_center() - ici
	var large := PI if vers.length() < 420.0 else asin(420.0 / vers.length())
	(_horizon.material_override as ShaderMaterial).set_shader_parameter("relief", Vector3(vers.angle(), large, smoothstep(cam.far + 100.0, cam.far - 300.0, vers.length())))
	(_horizon.material_override as ShaderMaterial).set_shader_parameter("teinte", env.fog_light_color.lerp(Color(0.435, 0.5, 0.565), 0.25 * (1.0 - Partie.nuit)) * lerpf(1.0, 0.35, Partie.nuit))


## Garages des régions : lumière du jour et ombres (ceux de la ville sont réglés par Ville).
func _regler_garages(cam: Vector3) -> void:
	var ville := (get_parent() as Jeu).ville
	for id: String in Garage.par_zone:
		if not ville.garages.has(id):
			var g := Garage.de_zone(id)
			if g and g.construit:
				g.regler_jour(1.0 - Partie.nuit, Reglages.qualite, cam)


# ═══════════ Portes des lieux (js/45ra : stationDoor, mallDoor) ═══════════

func _portes() -> void:
	for id: String in ["station_port", "station_pins", "station_val", "station_col", "station_aire"]:
		AccesMonde.definir_porte(id, func(z: Dictionary) -> void: _achats(z,
			"Pompes, lavage et petite boutique : de quoi faire une pause et soigner la voiture.",
			[["Faire le plein", 45.0, "Plein fait.", 0.0], ["Lavage de la voiture", 12.0, "Voiture lavée : elle brille.", 0.0],
				["Café et sandwich (15 min)", 5.0, "Une pause bien méritée.", 15.0]]))
	AccesMonde.definir_porte("cc_pins", func(z: Dictionary) -> void: _achats(z,
		"Supermarché, boutiques et café. Rien d'indispensable, mais on y trouve de tout.", [["Faire les courses", 35.0, "Courses faites.", 0.0]]))


## Panneau de petits achats : [libellé, prix, message, minutes].
func _achats(z: Dictionary, texte: String, liste: Array) -> void:
	var p := Panneau.creer(String(z.nom), String(z.court), 620.0, 420.0)
	p.texte(p.corps(), texte)
	for a: Array in liste:
		p.carte(p.corps(), a[0], Partie.euros(a[1]), [], [["Payer", func() -> void:
			if not Partie.depenser(a[1]):
				Interface.notifier("Pas assez d'argent.", "attention")
				return
			if a[3] > 0.0:
				Partie.minute += a[3]
			Interface.notifier(a[2], "bien")]])
	p.bouton_pied("Fermer", p.fermer, true)
	Interface.ouvrir(p)
