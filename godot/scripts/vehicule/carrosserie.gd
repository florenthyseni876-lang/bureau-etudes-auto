class_name Carrosserie
extends Node3D
## Carrosserie d'une voiture du catalogue (les 66 modèles de la version web), générée par scripts/voitures/
## (FabriqueVoitures : caisse, capot, habitacle, compartiment moteur, dessous, roues, freins, niveau de détail lointain),
## instanciée ici avec la couleur de la voiture.
##
## Contrat avec Voiture (lot 3) et l'atelier :
##   construire_modele(modele_id, couleur)      (construire(couleur, …) reste pour l'ancienne compacte : modèle « golf7 »)
##   suspendu, roues [AvG, AvD, ArG, ArD], jantes, voie, rayon_roue, oeil_conducteur
##   animer(…), regler_compteurs(kmh, rpm), regler_capot(0..1)
##   points (repère de `suspendu`) : vidange, filtre, remplissage, jauge, capot
##   ancres : tous les points d'ancrage de MWCARS.anchor (hubFL, oilPlug, oilFilter, bay, hoodPivot, cabin, fuelCap…)
## Repère : +Z vers l'avant, +X vers la GAUCHE, +Y en haut, origine au sol AU MILIEU DES ESSIEUX.

const RAYON_ROUE := 0.31          ## ancienne constante (compacte) ; utiliser `rayon_roue`
const OUVERTURE_CAPOT := 78.0     ## angle du capot ouvert (degrés)
const MODELE_PAR_DEFAUT := "golf7"
const PORTEE_FERMEE := 0.05        ## portée d'affichage d'une pièce cachée par le capot fermé (« visible » reste à l'atelier)
const DISTANCE_LOD := 38.0        ## au-delà : niveau de détail lointain
const DISQUES := 10.0             ## disques et étriers derrière les jantes
const DISTANCE_LOD_EXPOSEE := 24.0  ## voitures de décor des concessions : une dizaine à l'image à la fois
const PORTEE_SIMPLE := 46.0       ## fin du corps simple, début du plus léger
const RECOUVREMENT := 0.15
const DISTANCE_LOD_BASSE := 13.0  ## même chose en réglage bas
static var portee_detail := DISTANCE_LOD
var _ombre_simple: MeshInstance3D        ## ombre de remplacement, tant que la voiture reste garée
var _ombres_d_avant: Array = []
var _exposee := false
var _portee := DISTANCE_LOD       ## celle de ses maillages
const DISTANCE_HABITACLE := 7.0   ## caméra plus proche : habitacle détaillé

var modele_id := ""
var modele: Dictionary = {}
var couleur := Color(0.13, 0.32, 0.62)
var fiche := {}                   ## fiche du modèle (graduations des compteurs, sélecteur, teinte de l'habitacle)
var L := 4.255
var W := 1.799
var WB := 2.637
var voie := 1.54
var rayon_roue := RAYON_ROUE
var oeil_conducteur := Vector3(0.36, 1.15, -0.3)

var roues: Array[Node3D] = []
var jantes: Array[Node3D] = []
var freins: Array[Node3D] = []
var volant: Node3D
var aiguille_vitesse: Node3D
var aiguille_regime: Node3D
var feux_stop: MeshInstance3D        ## la caisse (ses feux arrière ont un matériau propre à la voiture)
var feux_avant: MeshInstance3D
var capot: Node3D
const COUCHE_VOITURES := 2       ## couche d'affichage de tout ce qui est voiture : les phares du joueur la traitent à part
const TOUTES_COUCHES := 0xFFFFF
const ECLAIRAGE_VOITURES := 0.95
var phares: Array[SpotLight3D] = []      ## les deux projecteurs, puis la lumière réservée aux voitures
var interieur: Node3D
var suspendu: Node3D
var caisse: MeshInstance3D
var mat_caisse: ShaderMaterial
var mat_capot: ShaderMaterial
var hauteur_caisse := 0.0         ## décalage de la suspension (regler_hauteur)
var mat_phares: StandardMaterial3D
var mat_feux: StandardMaterial3D
var points := {}
var ancres := {}
var _baie: MeshInstance3D           ## compartiment moteur (un seul maillage, sauf voiture en réparation)
var _dessous: MeshInstance3D        ## châssis (un seul maillage, sauf voiture en réparation)
var _pieces_chassis := {}           ## pièces du châssis séparées : {"amort:0": {pivot, usee, neuve}} (separer_chassis)
var _retires_chassis: Array[String] = []   ## morceaux du châssis fixe déposés (retirer_du_chassis)
var _dessous_simple: ArrayMesh       ## châssis simple d'une voiture en réparation, sans ses pièces séparées
var _sans_sortie: MeshInstance3D    ## chromes et garnitures sans les sorties d'échappement (montrer_sortie)
var _sous_capot: Array = []         ## petites pièces dessinées seulement capot ouvert
var _baie_detaillee: BaieDetaillee
var bouchon_vidange: Node3D
var filtre_ancien: Node3D
var filtre_neuf: Node3D
var bouchon_remplissage: Node3D
var temps_construction_ms := 0.0
var capot_longueur := 1.0          ## longueur du capot (m, hoodLen de MWCARS)
var capot_bord := Vector3.ZERO     ## bord avant du capot (dessus), repère de « suspendu » (vue capot)
var detail_construction := {}       ## durée (ms) de chaque étape de l'instanciation

var _doublure: MeshInstance3D
var _interieur_leger: Node3D
var _habitacle_en_cours: Habitacle     ## en construction, encore caché
var _decalage := Vector3.ZERO


## Distance du maillage simple selon le réglage (0 basse … 3 ultra), pour toutes les voitures présentes et à venir.
static func regler_qualite(arbre: SceneTree, q: int) -> void:
	portee_detail = DISTANCE_LOD_BASSE if q == 0 else DISTANCE_LOD
	arbre.call_group(&"carrosseries", &"accorder_portee")
	MateriauxVoiture.regler_reflets(q > 0)


func _enter_tree() -> void:
	add_to_group(&"carrosseries")
	accorder_portee()


## Au-delà (m), une voiture fait moins de 6 pixels et une roue moins de 2 : plus dessinées. Vues de l'autoroute, les six voitures garées du
## centre-ville coûtaient 60 appels de rendu.
const FIN_VOITURE := 450.0
const FIN_ROUES := 250.0
## Jusqu'où va le corps simple ; au-delà, un corps plus léger encore (TresLoin).
static func _portee_simple(portee: float) -> float:
	return minf(PORTEE_SIMPLE, portee * 2.0)


func accorder_portee() -> void:
	var voulue := minf(portee_detail, DISTANCE_LOD_EXPOSEE) if _exposee else portee_detail
	if is_equal_approx(_portee, voulue):
		return
	for g: GeometryInstance3D in find_children("*", "GeometryInstance3D", true, false):
		if is_equal_approx(g.visibility_range_begin, _portee - RECOUVREMENT):
			g.visibility_range_begin = voulue - RECOUVREMENT
		if g.name == &"Lointain":
			g.visibility_range_end = _portee_simple(voulue)
		elif g.name == &"TresLoin":
			g.visibility_range_begin = _portee_simple(voulue) - RECOUVREMENT
		if g.name == &"Disque":
			g.visibility_range_end = minf(DISQUES, voulue)
		elif g.visibility_range_begin == 0.0 and g.visibility_range_end >= _portee and g.visibility_range_end <= _portee + 4.0 and g.visibility_range_end != 14.0:
			g.visibility_range_end += voulue - _portee
	_portee = voulue
	if caisse:                 # pas encore bâtie
		caisse.set_instance_shader_parameter(&"portee", _portee)


## Ancienne interface (compacte générique) : on prend le modèle par défaut.
func construire(p_couleur: Color, _p_L: float = 4.255, _p_W: float = 1.799, _p_WB: float = 2.637, p_fiche: Dictionary = {}) -> void:
	construire_modele(MODELE_PAR_DEFAUT, p_couleur, p_fiche)


func construire_modele(p_modele_id: String, p_couleur: Color, p_fiche: Dictionary = {}) -> void:
	var t0 := Time.get_ticks_usec()
	modele_id = p_modele_id if Catalogues.voiture(p_modele_id).size() > 0 else MODELE_PAR_DEFAUT
	couleur = p_couleur
	modele = FabriqueVoitures.modele(modele_id)
	_portee = portee_detail
	fiche = p_fiche if not p_fiche.is_empty() else Catalogues.fiche_physique(modele_id)
	var car: Dictionary = modele.car
	L = float(car.L)
	W = float(car.W)
	WB = float(car.WB)
	voie = float(modele.voie_av)
	rayon_roue = float(modele.roues.av.rt)
	_decalage = Vector3(0, 0, -float(modele.centre_essieux))
	for k: String in modele.ancres:
		var a: Variant = modele.ancres[k]
		if a is Array:   # repères multiples (bougies : un par cylindre)
			ancres[k] = (a as Array).map(func(p: Vector3) -> Vector3: return p + _decalage)
		else:
			ancres[k] = (a as Vector3) + _decalage
	oeil_conducteur = (modele.habitacle.oeil as Vector3) + _decalage
	mat_caisse = MateriauxVoiture.peinture(couleur)
	mat_capot = mat_caisse
	mat_phares = MateriauxVoiture.feux(false)
	mat_feux = MateriauxVoiture.feux(true)

	suspendu = Node3D.new()
	suspendu.name = "Suspendu"
	add_child(suspendu)
	var corps := Node3D.new()
	corps.name = "Modele"
	corps.position = _decalage
	suspendu.add_child(corps)
	var etapes := {}
	var t := Time.get_ticks_usec()
	for e: Array in [["caisse", _caisse.bind(corps)], ["capot", _capot.bind(corps)], ["habitacle", _habitacle.bind(corps)],
			["mecanique", _mecanique.bind(corps)], ["plaques", _plaques.bind(corps)], ["roues", _roues], ["points", _points_atelier]]:
		(e[1] as Callable).call()
		var t2 := Time.get_ticks_usec()
		etapes[e[0]] = (t2 - t) / 1000.0
		t = t2
	sur_la_couche(self)
	detail_construction = etapes
	temps_construction_ms = (Time.get_ticks_usec() - t0) / 1000.0


## Maillage d'une voiture, sur la couche d'éclairage des voitures (voir les projecteurs).
static func maille() -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.layers = COUCHE_VOITURES
	return mi


static func sur_la_couche(n: Node) -> void:
	for g: GeometryInstance3D in n.find_children("*", "GeometryInstance3D", true, false):
		g.layers = COUCHE_VOITURES


func _instance(parent: Node3D, mesh: Mesh, nom: String, fin: float = 0.0, debut: float = 0.0) -> MeshInstance3D:
	var mi := maille()
	mi.name = nom
	mi.mesh = mesh
	mi.visibility_range_end = fin
	# Pas de marge : une voiture apparue dans la marge n'aurait ni son corps détaillé ni son corps simple. Un léger recouvrement
	# évite le trou entre les deux, dont les centres ne sont pas tout à fait au même endroit.
	mi.visibility_range_begin = maxf(0.0, debut - RECOUVREMENT)
	parent.add_child(mi)
	return mi


func _caisse(corps: Node3D) -> void:
	caisse = _instance(corps, modele.caisse, "Caisse", portee_detail)
	# la tôle n'a qu'une face : sans ce réglage, le soleil entré par les vitres traverserait la portière d'en face
	caisse.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
	var s: Dictionary = modele.surfaces
	caisse.set_surface_override_material(s.peinture, mat_caisse)
	if s.has("phares"):
		caisse.set_surface_override_material(s.phares, mat_phares)
	if s.has("feux"):
		caisse.set_surface_override_material(s.feux, mat_feux)
	feux_stop = caisse
	feux_avant = caisse
	caisse.set_instance_shader_parameter(&"portee", _portee)      # les vitres s'assombrissent avant de passer au corps simple
	var loin := _instance(corps, modele.lointain, "Lointain", _portee_simple(portee_detail), portee_detail)
	loin.set_surface_override_material(0, mat_caisse)
	var tres_loin := _instance(corps, modele.tres_loin, "TresLoin", FIN_VOITURE, _portee_simple(portee_detail))
	tres_loin.set_surface_override_material(0, mat_caisse)
	# projecteurs (allumés la nuit) aux deux optiques
	var p: Vector3 = modele.phare
	for sg: float in [1.0, -1.0, 0.0]:
		var sp := SpotLight3D.new()
		sp.position = Vector3(sg * absf(p.x), p.y, p.z + 0.05)
		sp.rotation_degrees = Vector3(-3.0, 180, 0)   # le projecteur éclaire vers son −Z : on le retourne vers l'avant
		# feu de croisement : la route est lisible jusqu'à 60 m environ, le bord s'éteint en douceur
		sp.spot_range = 80.0
		sp.spot_attenuation = 0.75
		sp.spot_angle = 30.0
		sp.spot_angle_attenuation = 0.7
		sp.light_energy = 22.0
		# de quoi lire la route à 60 m brûlerait en blanc la voiture qui précède : les voitures ont leur propre lumière, douce et presque
		# constante avec la distance, qui laisse voir leur couleur et leurs feux
		sp.light_cull_mask = TOUTES_COUCHES & ~COUCHE_VOITURES
		if sg == 0.0:
			sp.light_cull_mask = COUCHE_VOITURES
			sp.spot_attenuation = 0.2
			sp.light_energy = ECLAIRAGE_VOITURES
		sp.light_color = Color(1.0, 0.96, 0.86)
		sp.shadow_enabled = false
		sp.visible = false
		corps.add_child(sp)
		phares.append(sp)


## Voiture garée ou exposée : son ombre est celle du maillage lointain (4 000 triangles au lieu de 35 000, à chaque découpe d'ombre).
## Capot, portes et roues n'y bougent pas : une voiture du jeu retrouve sa vraie ombre dès qu'on la conduit, qu'on s'en approche ou qu'on
## la touche (`exposee` : simple décor de concession, jamais en travaux).
func ombre_simplifiee(exposee := false) -> void:
	if _ombre_simple:
		return
	_exposee = exposee
	_ombres_d_avant.clear()
	for g: GeometryInstance3D in find_children("*", "GeometryInstance3D", true, false):
		if not g.name in [&"Lointain", &"TresLoin"] and g.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
			_ombres_d_avant.append([g, g.cast_shadow])
			g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ombre_simple = _instance(caisse.get_parent(), modele.ombre, "Ombre", portee_detail)
	_ombre_simple.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	accorder_portee()


func ombre_complete() -> void:
	if _ombre_simple == null or _exposee:
		return
	_ombre_simple.queue_free()
	_ombre_simple = null
	for x: Array in _ombres_d_avant:
		if is_instance_valid(x[0]):
			(x[0] as GeometryInstance3D).cast_shadow = x[1]
	_ombres_d_avant.clear()


func _capot(corps: Node3D) -> void:
	capot = Node3D.new()
	capot.name = "CapotPivot"
	var mi: MeshInstance3D
	if bool(modele.capot_arriere):
		# moteur arrière ou central : charnière côté habitacle, le capot s'ouvre vers l'arrière et laisse voir le moteur
		var S: FormeCaisse = modele.S
		var pivot: Vector3 = modele.capot_pivot
		var charniere := Node3D.new()
		charniere.name = "Charniere"
		charniere.position = Vector3(0, S.top(S.lid_hi), S.lid_hi)
		charniere.rotation.y = PI
		corps.add_child(charniere)
		charniere.add_child(capot)
		mi = _instance(capot, modele.capot, "Capot", portee_detail + 4.0)
		mi.rotation.y = PI
		mi.position = Basis(Vector3.UP, PI) * (pivot - charniere.position)
	else:
		capot.position = modele.capot_pivot
		corps.add_child(capot)
		mi = _instance(capot, modele.capot, "Capot", portee_detail + 4.0)
	mi.set_surface_override_material(0, mat_caisse)
	_doublure = mi


## Habitacle : un intérieur léger (un maillage, volant, deux aiguilles) pour toutes les voitures ; l'habitacle détaillé
## du lot Conduite (Habitacle, ≈ 35 ms à construire) seulement pour la voiture conduite ou vue de près (atelier).
func _habitacle(corps: Node3D) -> void:
	_habitacle_leger(corps)
	oeil_conducteur = (modele.habitacle.oeil as Vector3) + _decalage


func _habitacle_leger(corps: Node3D) -> void:
	interieur = Node3D.new()
	interieur.name = "HabitacleLeger"
	corps.add_child(interieur)
	_interieur_leger = interieur
	var mi := _instance(interieur, modele.interieur, "Interieur", 14.0)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var hab: Dictionary = modele.habitacle
	var noir := Outils3D.materiau(Color(0.05, 0.05, 0.055), 0.7)
	# volant : couronne, branches, moyeu ; colonne inclinée
	volant = Node3D.new()
	volant.name = "Volant"
	volant.position = hab.volant
	volant.rotation.x = deg_to_rad(-62)
	interieur.add_child(volant)
	var tore := TorusMesh.new()
	tore.inner_radius = 0.155
	tore.outer_radius = 0.18
	tore.rings = 32
	tore.ring_segments = 10
	var couronne := _instance(volant, tore, "Couronne", 14.0)
	couronne.material_override = noir
	Outils3D.boite(volant, Vector3(0.32, 0.02, 0.04), Vector3.ZERO, noir).name = "Branche"
	Outils3D.boite(volant, Vector3(0.04, 0.02, 0.16), Vector3(0, 0, 0.08), noir)
	Outils3D.cylindre(volant, 0.06, 0.05, Vector3(0, -0.01, 0), Outils3D.materiau(Color(0.13, 0.13, 0.14), 0.75), 16)
	Outils3D.fusionner(volant)
	# deux cadrans avec aiguilles, face au conducteur
	var cadran := Outils3D.materiau(Color(0.82, 0.84, 0.86), 0.5, 0.0, 0.25)
	var rouge := Outils3D.materiau(Color(1.0, 0.25, 0.1), 0.4, 0.0, 1.5)
	var c: Vector3 = hab.compteurs
	for k in 2:
		var centre := c + Vector3(0.085 if k == 0 else -0.085, 0, 0)
		var disque := Outils3D.cylindre(interieur, 0.052, 0.004, centre, cadran, 20)
		disque.rotation.x = PI * 0.5
		var pivot := Node3D.new()
		pivot.position = centre + Vector3(0, 0, -0.004)
		interieur.add_child(pivot)
		Outils3D.boite(pivot, Vector3(0.004, 0.042, 0.002), Vector3(0, 0.019, 0), rouge)
		if k == 0:
			aiguille_vitesse = pivot
		else:
			aiguille_regime = pivot
	Outils3D.fusionner(interieur, [volant, aiguille_vitesse, aiguille_regime])
	for g in interieur.find_children("*", "GeometryInstance3D", true, false):
		(g as GeometryInstance3D).visibility_range_end = 5.0 if aiguille_vitesse.is_ancestor_of(g) or aiguille_regime.is_ancestor_of(g) else 14.0




## Compartiment moteur détaillé, créé la première fois qu'on ouvre le capot, qu'on lève la voiture ou qu'on en démonte une pièce.
func _detail_baie() -> BaieDetaillee:
	if _baie_detaillee == null:
		_baie_detaillee = BaieDetaillee.new()
		_baie_detaillee.name = "BaieDetaillee"
		_baie_detaillee.carrosserie = self
		add_child(_baie_detaillee)
	return _baie_detaillee


## Voiture en réparation : la pièce d'origine `id` (CompartimentMoteur : « batterie », « boite », « alternateur »…) disparaît quand les
## gestes montrent la leur, et revient avec `oui`.
func montrer_piece_baie(id: String, oui: bool) -> void:
	if not oui or _baie_detaillee:
		_detail_baie().montrer_piece(id, oui)


## Ce qui peut cacher un point de travail (Visibilite), dans le repère du modèle : [mécanique, tôle] ; vide si la voiture est fermée et au sol, ou le calcul en cours.
func obstacles() -> Array:
	return _baie_detaillee.obstacles if _baie_detaillee else []


## Perce le compartiment et le dessous entre l'œil et ce point du monde, pour voir un geste enfermé entre des pièces (null : tout redevient plein).
func percer(point: Variant) -> void:
	var m: ShaderMaterial = null
	if point is Vector3:
		m = MateriauxVoiture.percee()
		m.set_shader_parameter("but", point)
		m.set_shader_parameter("rayon", MateriauxVoiture.OUVERTURE)
	for mi: MeshInstance3D in [_baie, _dessous]:
		if is_instance_valid(mi):
			mi.material_override = m


## Fin de réparation : toutes les pièces sont là.
func reunir_baie() -> void:
	if _baie_detaillee:
		_baie_detaillee.tout_remettre()


## Voiture sur le pont ou sur chandelles : on voit le moteur par en dessous.
func regler_levee(oui: bool) -> void:
	if oui:
		ombre_complete()
	if oui or _baie_detaillee:
		_detail_baie().levee = oui


## Maillage de la pièce `id` du compartiment détaillé, centré sur `o` (repère de la carrosserie) ; null tant qu'il n'est pas calculé.
func piece_baie(id: String, o: Vector3, usee: bool) -> ArrayMesh:
	var g := geo_piece_baie(id, o, usee)
	return _maillage_chassis(g) if g else null


func geo_piece_baie(id: String, o: Vector3, usee := false) -> GeoVoiture:
	if _baie_detaillee == null or not (_baie_detaillee.moteur.get("pieces", {}) as Dictionary).has(id):
		return null
	return CompartimentMoteur.piece(_baie_detaillee.moteur, id, o - (suspendu.get_node("Modele") as Node3D).position, usee)


## La voiture arrive sur un pont : son moteur et son dessous détaillés se calculent sans attendre qu'on l'ouvre ou qu'on la lève.
func preparer_mecanique() -> void:
	_detail_baie().attendue = true


## Maillage du compartiment : le détail, ou null pour le maillage simple d'une voiture fermée.
func poser_baie(mesh: ArrayMesh) -> void:
	if is_instance_valid(_baie):
		_baie.mesh = mesh if mesh else modele.baie


## Voiture en réparation : les pièces du châssis `ids` (amort, rotule, roulement, cardan, catalyseur, fap, sonde_lambda,
## pompe_carburant) sortent du maillage « Dessous » et deviennent des nœuds à part, dessinés usés et neufs (ChassisVoiture),
## que les gestes montrent ou masquent. Renvoie {"id:i": {pivot: Node3D, usee, neuve}} ; i = 0 à gauche, 1 à droite.
func separer_chassis(ids: Array) -> Dictionary:
	var ch := _chassis()
	if _dessous == null or not ch.has("pieces"):
		return {}
	var nouvelles := (ch.pieces as Array).filter(func(pc: Dictionary) -> bool: return ids.has(pc.id) and not _pieces_chassis.has("%s:%d" % [pc.id, int(pc.i)]))
	if nouvelles.is_empty():
		return _pieces_chassis
	for pc: Dictionary in nouvelles:
		var pivot := Node3D.new()
		pivot.name = "Chassis_%s_%d" % [pc.id, int(pc.i)]
		_dessous.get_parent().add_child(pivot)
		pivot.position = _dessous.position + Vector3(pc.piv)
		var d := {"pivot": pivot}
		for etat: String in ["usee", "neuve"]:
			d[etat] = _instance(pivot, _maillage_chassis(pc["geo_" + etat]), etat, 14.0)
		(d.neuve as Node3D).visible = false
		_pieces_chassis["%s:%d" % [pc.id, int(pc.i)]] = d
	_refaire_dessous()
	return _pieces_chassis


## Enlève du châssis fixe une pièce étiquetée (ChassisVoiture : « silencieux », « suspension_ar:2 »…). Elle revient avec `reunir_chassis`.
func retirer_du_chassis(nom: String) -> void:
	if _dessous == null or not (_chassis().get("etiquettes", {}) as Dictionary).has(nom) or _retires_chassis.has(nom):
		return
	_retires_chassis.append(nom)
	_refaire_dessous()


## Le châssis affiché : version fine d'une voiture levée, dès qu'elle est calculée, sinon celle du modèle.
func _chassis() -> Dictionary:
	if _baie_detaillee and not _baie_detaillee.chassis.is_empty():
		return _baie_detaillee.chassis
	return modele.get("chassis", {})


func _maillage_chassis(g: GeoVoiture) -> ArrayMesh:
	var md := MaillageDiffere.new()
	md.ajouter(g, MateriauxVoiture.baie, "chassis")
	return md.construire()


## Pièces séparées et morceaux déposés, pour le calcul de la version fine.
func etat_chassis() -> Dictionary:
	return {"separees": _pieces_chassis.keys(), "retirees": _retires_chassis.duplicate()}


## Le maillage du châssis, sans les pièces séparées ni les morceaux déposés : le simple tout de suite, le fin dès qu'il est calculé.
func _refaire_dessous() -> void:
	if _baie_detaillee:
		_baie_detaillee.dessous_change()
	if _baie_detaillee == null or _baie_detaillee.dessous.mesh == null:
		_dessous_simple = _maillage_chassis(ChassisVoiture.assembler(modele.chassis, _pieces_chassis.keys(), _retires_chassis))
		_dessous.mesh = _dessous_simple


## Dessous d'une voiture levée : le maillage fin, ou null pour le simple.
func poser_dessous(mesh: ArrayMesh) -> void:
	if is_instance_valid(_dessous):
		_dessous.mesh = mesh if mesh else (_dessous_simple if _dessous_simple else modele.dessous)


## La version fine est prête : les pièces déjà séparées la prennent aussi.
func affiner_pieces_chassis(ch: Dictionary) -> void:
	for pc: Dictionary in ch.pieces:
		var d: Dictionary = _pieces_chassis.get("%s:%d" % [pc.id, int(pc.i)], {})
		for etat: String in ["usee", "neuve"]:
			if d.has(etat) and is_instance_valid(d[etat]):
				(d[etat] as MeshInstance3D).mesh = _maillage_chassis(pc["geo_" + etat])


## Sorties d'échappement : celles d'origine (dans la caisse) ou les embouts du tuning. Cachées quand la ligne ou l'embout est déposé.
func montrer_sortie(oui: bool) -> void:
	var embouts := suspendu.find_child("Embouts", true, false) as Node3D
	if embouts:
		embouts.visible = oui
	var sorties: Array = (modele.S as FormeCaisse).reperes.get("sorties", [])
	if sorties.is_empty() or oui == (_sans_sortie == null):
		return
	var s: Dictionary = modele.surfaces
	if oui:
		_sans_sortie.queue_free()
		_sans_sortie = null
		for nom: String in ["chrome", "garniture"]:
			caisse.set_surface_override_material(s[nom], null)
		return
	# la caisse est un seul maillage par modèle : on masque ses deux matières concernées et on les redessine sans les sorties
	var m := MaillageDiffere.new()
	var o: Dictionary = modele.pieces_caisse
	var hors := func(l: Array) -> GeoVoiture: return GeoVoiture.fusionner(l.filter(func(g: GeoVoiture) -> bool: return not sorties.has(g)))
	m.ajouter(hors.call(o.chrome), MateriauxVoiture.brillant, "chrome")
	m.ajouter(hors.call(o.dark + o.plancher + o.trim + o.wiper + o.blade_d), MateriauxVoiture.garniture, "garniture")
	_sans_sortie = _instance(caisse.get_parent(), m.construire(), "SansSortie", portee_detail)
	var invisible := StandardMaterial3D.new()
	invisible.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	invisible.albedo_color = Color(0, 0, 0, 0)
	invisible.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	for nom: String in ["chrome", "garniture"]:
		caisse.set_surface_override_material(s[nom], invisible)


func reunir_chassis() -> void:
	for d: Dictionary in _pieces_chassis.values():
		for k: String in ["pivot", "usee", "neuve"]:
			if is_instance_valid(d[k]):
				(d[k] as Node).queue_free()
	var change := not (_pieces_chassis.is_empty() and _retires_chassis.is_empty())
	_pieces_chassis.clear()
	_retires_chassis.clear()
	_dessous_simple = null
	if change and is_instance_valid(_dessous):
		if _baie_detaillee:
			_baie_detaillee.dessous_change()
		if _baie_detaillee == null or not _baie_detaillee.levee:
			_dessous.mesh = modele.dessous


## Construit l'habitacle détaillé (une fois) et masque l'intérieur léger.
## `attendre` : la doublure est posée avant de rendre la main (tests, captures) ; sinon elle arrive quelques images plus tard.
## `progressif` : bâti caché, une étape par image, puis montré d'un coup ; l'intérieur léger reste en place jusque-là.
func detailler_habitacle(attendre := false, progressif := false) -> void:
	ombre_complete()
	if interieur is Habitacle:
		return
	if is_instance_valid(_habitacle_en_cours):
		if not progressif:
			_habitacle_en_cours.terminer()
			if attendre:
				(interieur.get_node("DoublureDifferee") as DoublureDifferee).finir()
		return
	var S: FormeCaisse = modele.S
	var dz := _decalage.z
	var mi_toit := S.gz((S.zRf + S.zRr) * 0.5)
	var h := Habitacle.new()
	h.name = "Habitacle"
	h.progressif = progressif
	h.visible = false
	suspendu.add_child(h)
	_habitacle_en_cours = h
	h.bati.connect(_poser_habitacle.bind(h), CONNECT_ONE_SHOT)
	h.construire({
		"W": W, "ceinture": S.top(S.zc), "toit": S.H - 0.03, "demi_toit": mi_toit.wt - 0.05,
		"z_pare_brise_bas": S.zc + dz, "z_pare_brise_haut": S.zRf + dz, "z_lunette": S.zRr + dz,
		"siege_x": 0.37 * W / 1.799,
		"passages": S.roues.map(func(r: Array) -> Vector3: return Vector3(float(r[0]) + dz, r[1], S.arch_r(r[1]))),   # z, hauteur d'axe, rayon
		# largeur utile entre les portes : la tôle peut être creusée sous l'arête du flanc
		"demi_porte": range(9).map(func(k: int) -> float:
			var z := lerpf(S.afz - S.arch_r(S.tF.rt) - 0.05, S.arz + S.arch_r(S.tR.rt) + 0.05, k / 8.0)
			return minf(S.x_flanc(z, S.gc + 0.2), minf(S.x_flanc(z, S.gc + 0.32), S.x_flanc(z, (S.gc + 0.2 + S.hb) * 0.5)))).min(),
		"demi_plancher": range(9).map(func(k: int) -> float:
			return S.x_flanc(lerpf(S.afz - S.arch_r(S.tF.rt) - 0.03, S.arz + S.arch_r(S.tR.rt) + 0.03, k / 8.0), 0.3)).min(),
		"arches": Vector2(S.afz - S.arch_r(S.tF.rt) - 0.02 + dz, S.arz + S.arch_r(S.tR.rt) + 0.02 + dz),
		# profil réel du modèle (pour que les montants de l'habitacle restent sous le pavillon)
		"z_montant_b": (S.pilier_z[0] if S.pilier_z.size() > 0 else (S.zS + S.zE) * 0.5) + dz,
		"z_custode": S.zE + dz,
		"doublure": true,      # montants et ciel de toit viennent de la doublure (DoublureDifferee)
		"dans_la_tole": func(p: Vector3) -> Vector3: return S.dans_l_habitacle(p - Vector3(0, 0, dz), 0.022) + Vector3(0, 0, dz),
		"hauteur_toit": func(z: float) -> float: return S.roof_y(z - dz) - 0.03,
		"demi_toit_a": func(z: float) -> float: return S.gz(z - dz).wt - 0.05,
		# demi-largeur intérieure au bas des vitres (la caisse rentre au-dessus de la ceinture) : le pied des montants
		# doit rester en deçà, sinon il ressort devant la tôle
		# paroi intérieure par tranche : [z, ceinture, haut des vitres, demi-largeur en bas, demi-largeur en haut, dessous du toit, bombé, arrondi d'arête]
		"paroi": range(49).map(func(k: int) -> PackedFloat32Array:
			var z := lerpf(S.zrb, S.zc, k / 48.0)
			var g := S.gz(z)
			return PackedFloat32Array([z + dz, g.y0, g.yW, g.wg, g.wt, S.roof_y(z) - 0.012, g.sag, g.cc])),
		"demi_ceinture": func(z: float) -> float: return S.gz(z - dz).wg - 0.035,
	}, fiche)
	if attendre:
		(h.get_node("DoublureDifferee") as DoublureDifferee).finir()


func _poser_habitacle(h: Habitacle) -> void:
	_habitacle_en_cours = null
	h.visible = true
	h.regler_portee(portee_detail)
	var d := DoublureDifferee.new()
	d.name = "DoublureDifferee"
	d.preparer(modele, h, _decalage, portee_detail)
	h.add_child(d)
	if _interieur_leger:
		_interieur_leger.queue_free()
		_interieur_leger = null
	interieur = h
	volant = h.volant
	aiguille_vitesse = h.aiguille_vitesse
	aiguille_regime = h.aiguille_regime
	oeil_conducteur = h.oeil_conducteur


## Habitacle détaillé à la demande : voiture conduite, ou caméra à moins de DISTANCE_HABITACLE m.
func _process(_delta: float) -> void:
	if interieur is Habitacle or modele.is_empty():
		set_process(false)
		return
	var v := get_parent()
	var conduite: bool = v != null and v.get("pilote") == true
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	var proche := cam != null and cam.global_position.distance_to(global_position) < DISTANCE_HABITACLE
	if conduite:
		detailler_habitacle()
	elif proche:
		detailler_habitacle(false, true)


## Compartiment moteur, dessous de caisse et pièces que l'atelier manipule (bouchon, filtres, remplissage, jauge).
func _mecanique(corps: Node3D) -> void:
	var baie := _instance(corps, modele.baie, "Baie", 12.0)
	baie.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_baie = baie
	var dessous := _instance(corps, modele.dessous, "Dessous", 14.0)
	_dessous = dessous
	dessous.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var a: Dictionary = modele.ancres
	var diesel := str(modele.car.get("eng", {}).get("fuel", "")) == "diesel"
	bouchon_vidange = Outils3D.cylindre(corps, 0.018, 0.025, a.oilPlug, MateriauxVoiture.uni(Color(0.72, 0.74, 0.77), 0.3, 0.9), 6)
	bouchon_vidange.name = "BouchonVidange"
	var pf: Vector3 = a.oilFilter
	var mat_ancien := MateriauxVoiture.uni(Color(0.2, 0.21, 0.23) if diesel else Color(0.16, 0.14, 0.12), 0.6)
	filtre_ancien = Outils3D.cylindre(corps, 0.045, 0.11, pf + Vector3(0, -0.04, 0), mat_ancien, 14)
	filtre_ancien.name = "FiltreAncien"
	filtre_neuf = Outils3D.cylindre(corps, 0.045, 0.11, pf + Vector3(0, -0.04, 0), MateriauxVoiture.uni(Color(0.15, 0.35, 0.75), 0.4), 14)
	filtre_neuf.name = "FiltreNeuf"
	filtre_neuf.visible = false
	var jaune := MateriauxVoiture.uni(Color(0.95, 0.75, 0.1), 0.4)
	bouchon_remplissage = Outils3D.cylindre(corps, 0.035, 0.03, a.oilCap, jaune, 14)
	bouchon_remplissage.name = "BouchonRemplissage"
	var jauge := Outils3D.cylindre(corps, 0.022, 0.1, a.dipstick, jaune, 10)
	jauge.name = "Jauge"
	_sous_capot = [bouchon_remplissage, jauge]
	_portee_capot = []
	for n: Node3D in [bouchon_vidange, filtre_ancien, filtre_neuf, bouchon_remplissage, jauge]:
		(n as GeometryInstance3D).visibility_range_end = PORTEE_FERMEE if n in _sous_capot else 8.0
		(n as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if bool(modele.car.get("ev", false)):
		for n: Node3D in [bouchon_vidange, filtre_ancien, bouchon_remplissage, jauge]:
			n.visible = false


## Plaques blanches posées sur leur emplacement, avec un numéro (texte affiché de près).
func _plaques(corps: Node3D) -> void:
	var quad := QuadMesh.new()
	quad.size = Vector2(0.52, 0.11)
	var mat := MateriauxVoiture.uni(Color(0.93, 0.93, 0.9), 0.45)
	var voiture := get_parent() as Voiture
	var numero := voiture.plaque if voiture and voiture.plaque != "" else _numero()
	for av: bool in [true, false]:
		var pl: Array = modele.plaque_av if av else modele.plaque_ar
		var n := Node3D.new()
		n.name = "PlaqueAv" if av else "PlaqueAr"
		n.position = (pl[0] as Vector3) + Vector3(0, 0, 0.004 if av else -0.004)
		n.rotation = Vector3(-float(pl[1]) if av else float(pl[1]), 0.0 if av else PI, 0)
		corps.add_child(n)
		var mi := _instance(n, quad, "Plaque", portee_detail)      # le corps simple a la sienne
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var txt := Label3D.new()
		txt.text = numero
		txt.font_size = 64
		txt.pixel_size = 0.0011
		txt.modulate = Color(0.05, 0.05, 0.08)
		txt.outline_size = 0
		txt.position = Vector3(0, 0, 0.002)
		txt.visibility_range_end = 18.0
		txt.double_sided = false
		txt.name = "Numero"
		n.add_child(txt)


func _numero() -> String:
	var lettres := "ABCDEFGHJKLMNPRSTVWXYZ"
	var r := RandomNumberGenerator.new()
	r.seed = hash(str(get_instance_id()) + modele_id)
	var l := func() -> String: return lettres[r.randi() % lettres.length()]
	return "%s%s-%03d-%s%s" % [l.call(), l.call(), r.randi() % 1000, l.call(), l.call()]


func _roues() -> void:
	var a: Dictionary = ancres
	var noms := ["RoueAvG", "RoueAvD", "RoueArG", "RoueArD"]
	var hubs := ["hubFL", "hubFR", "hubRL", "hubRR"]
	for i in 4:
		var avant := i < 2
		var gauche := i % 2 == 0
		var r: Dictionary = modele.roues.av if avant else modele.roues.ar
		var pivot := Node3D.new()
		pivot.name = noms[i]
		pivot.position = a[hubs[i]]
		add_child(pivot)
		var tourne := Node3D.new()
		tourne.name = "Tourne"
		pivot.add_child(tourne)
		var cote := Node3D.new()
		cote.rotation.y = 0.0 if gauche else PI   # la face de la jante regarde vers l'extérieur
		tourne.add_child(cote)
		_instance(cote, r.roue, "Roue", portee_detail)
		var loin := _instance(cote, r.loin, "RoueLointaine", FIN_ROUES, portee_detail)
		loin.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var frein := Node3D.new()
		frein.name = "Frein"
		frein.rotation.y = 0.0 if gauche else PI
		pivot.add_child(frein)
		var fm := _instance(frein, r.frein, "Disque", minf(DISQUES, portee_detail))
		fm.position.x = -0.05
		fm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		roues.append(pivot)
		jantes.append(tourne)
		freins.append(frein)


func _points_atelier() -> void:
	var a: Dictionary = ancres
	var S: FormeCaisse = modele.S
	points["vidange"] = a.oilPlug
	points["filtre"] = (a.oilFilter as Vector3) + Vector3(0, -0.07, 0)
	points["remplissage"] = (a.oilCap as Vector3) + Vector3(0, 0.03, 0)
	points["jauge"] = (a.dipstick as Vector3) + Vector3(0, 0.06, 0)
	var z_bord := S.lid_hi if not S.rear_lid else S.lid_lo
	points["capot"] = Vector3(0, S.top(z_bord) + 0.02, z_bord) + _decalage
	capot_longueur = float(modele.capot_longueur)
	capot_bord = Vector3(0, S.top(S.lid_hi), S.lid_hi) + _decalage


## Repeint la carrosserie : couleur et finition (MateriauxVoiture.FINITIONS ; "" = finition d'usine).
func peindre(teinte: Color, finition: String = "") -> void:
	regler_peintures(MateriauxVoiture.peinture(teinte, finition), null)


## Matières de la caisse et du capot (personnalisation : capot en carbone, bandes…) ; capot null = comme la caisse.
func regler_peintures(m_caisse: ShaderMaterial, m_capot: ShaderMaterial) -> void:
	var anciennes := [mat_caisse, mat_capot]
	mat_caisse = m_caisse
	mat_capot = m_capot if m_capot else m_caisse
	for n in find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		for k in mi.get_surface_override_material_count():
			if mi.get_surface_override_material(k) in anciennes:
				mi.set_surface_override_material(k, mat_capot if capot.is_ancestor_of(mi) else mat_caisse)


## Hauteur de caisse par rapport à l'origine (m, suspension) : la caisse et ses points d'ancrage bougent, pas les roues.
func regler_hauteur(dy: float) -> void:
	var ecart := dy - hauteur_caisse
	if absf(ecart) < 0.0001:
		return
	hauteur_caisse = dy
	suspendu.position.y = dy


## Points de levage sous les longerons (repère de la voiture, au sol sous ses roues) : [avant gauche, arrière gauche, avant droit,
## arrière droit], juste en dedans du bas de caisse, à l'écart des roues et des portes. Vide si la voiture n'a pas de modèle.
func points_de_levage() -> Array[Vector3]:
	var l: Array[Vector3] = []
	if modele.is_empty():
		return l
	var S: FormeCaisse = modele.S
	var b: Vector2 = S.reperes.bas_de_caisse
	for sg: float in [1.0, -1.0]:
		for z: float in [b.x - 0.16, b.y + 0.16]:
			l.append(position + Vector3(sg * S.hw * 0.74, S.yb(z) + hauteur_caisse, z - float(modele.centre_essieux)))
	return l


## Point d'ancrage (repère de la carrosserie) ou Vector3.INF s'il n'existe pas (équivalent de MWCARS.anchor).
func ancre(nom: String) -> Vector3:
	var a: Variant = ancres.get(nom, Vector3.INF)
	return a if a is Vector3 else Vector3.INF


## Aiguilles des compteurs (vue intérieure) : graduations du modèle (Habitacle), sinon 0-240 km/h et 0-7 000 tr/min.
func regler_compteurs(kmh: float, rpm: float) -> void:
	if interieur is Habitacle:
		(interieur as Habitacle).regler_compteurs(kmh, rpm)
	elif aiguille_vitesse:
		aiguille_vitesse.rotation.z = deg_to_rad(120.0 - 240.0 * clampf(kmh / 240.0, 0.0, 1.0))
		aiguille_regime.rotation.z = deg_to_rad(120.0 - 240.0 * clampf(rpm / 7000.0, 0.0, 1.0))


## Ouvre (1) ou ferme (0) le capot (ou le capot arrière des moteurs arrière et central).
var _portee_capot := []

func regler_capot(ouverture: float) -> void:
	capot.rotation.x = -deg_to_rad(OUVERTURE_CAPOT) * ouverture
	if ouverture > 0.0:
		ombre_complete()
	if ouverture > 0.0 or _baie_detaillee:
		_detail_baie().ouverte = ouverture > 0.0
	var portee := 14.0 if ouverture > 0.01 else PORTEE_FERMEE
	if _portee_capot == [portee, _sous_capot.size()]:
		return                            # réglé à chaque image : rien n'a changé
	_portee_capot = [portee, _sous_capot.size()]
	for n: Node3D in _sous_capot:
		if is_instance_valid(n):
			(n as GeometryInstance3D).visibility_range_end = portee


var _pleins := false


## Pleins phares : deux fois plus loin, plus large et plus haut que le croisement. Les voitures, sur leur couche, ne reçoivent qu'un peu plus de
## leur lumière douce : celle qui précède reste lisible.
func regler_pleins_phares(oui: bool) -> void:
	_pleins = oui
	for i in phares.size():
		var sp := phares[i]
		sp.spot_range = 160.0 if oui else 80.0
		sp.spot_angle = 38.0 if oui else 30.0
		sp.rotation_degrees.x = -1.0 if oui else -3.0
		if i < 2:
			sp.light_energy = 34.0 if oui else 22.0
		else:
			sp.light_energy = ECLAIRAGE_VOITURES * (1.25 if oui else 1.0)
	if interieur is Habitacle:
		(interieur as Habitacle).temoin_pleins_phares(oui)


## Met à jour roues, volant et feux d'après l'état de la physique.
func animer(braquage: float, rotation_roues: float, volant_pos: float, freine: bool, phares_allumes: bool, pleins_phares := false) -> void:
	for i in 4:
		if i < 2:
			roues[i].rotation.y = braquage
		jantes[i].rotation.x = rotation_roues
	volant.transform.basis = Basis(Vector3.RIGHT, deg_to_rad(-62)) * Basis(Vector3.UP, volant_pos * 1.5 * PI * 0.5)
	mat_feux.emission_energy_multiplier = 3.5 if freine else (1.0 if phares_allumes else 0.15)
	mat_phares.emission_energy_multiplier = (7.0 if pleins_phares else 4.0) if phares_allumes else 0.06
	if pleins_phares != _pleins:
		regler_pleins_phares(pleins_phares)
	for p in phares:
		p.visible = phares_allumes
