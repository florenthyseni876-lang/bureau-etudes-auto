class_name DecorRegion
extends RefCounted
## Décor d'une unité des régions (js/45rd, js/45ra : lamps, shell, station ; js/45rt : tree) : arbres (MultiMesh),
## lampadaires et candélabres, panneaux d'autoroute, îlots des giratoires, bâtiments (Batiments : façades fusionnées),
## stations-service, haies. Tout est rassemblé puis posé d'un coup par terminer() : peu d'appels de rendu par unité.

var racine: Node3D
var batiments: Batiments
var corps: StaticBody3D
var fixe: Node3D                 ## petits objets fusionnés à la fin (Outils3D.fusionner)
var places: Array[Dictionary] = []   ## bancs, terrasses et abribus de l'unité (Trottoir) : Circulation les remplit de gens
var terrasses := Terrasses.new()
var _rng := RandomNumberGenerator.new()
var _arbres := {}                ## essence (Arbres.Essence) → [[Transform3D, teinte]…]
var feuillus: Array = [Arbres.Essence.CHENE, Arbres.Essence.TILLEUL, Arbres.Essence.BOULEAU, Arbres.Essence.PEUPLIER]   ## essences du lieu
var conifere: int = Arbres.Essence.SAPIN
var _masses: Array = []          ## rochers et fleurs
var _buttes: Array = []
var _halls: Array[Dictionary] = []   ## lieux à façade vitrée, bâtis par tranches dans terminer()
var _garees: Array = []
var _lourds: Array = []          ## camions garés : [genre de remorque, pose du tracteur, couleur, couleur de la remorque]
var _haies: Array = []
var _fleurs: Array = []
var _seuils: Array = []
var _appliques: Array = []       ## lampes de porche
var _tetes: Array = []           ## têtes lumineuses des lampadaires (MultiMesh émissif)
var _mats: Array = []
var carre := CARRE              ## côté des carrés de regroupement, et leur origine
var origine := Vector2.ZERO
var portee_arbres := 300.0       ## distance de vue des feuillages et des sapins
var portee_fixe := 300.0         ## distance de vue des petits objets fixes

static var materiau_halo: ShaderMaterial
static var materiau_seuil: ShaderMaterial
static var materiau_allee: ShaderMaterial
static var materiau_garees: ShaderMaterial
static var materiau_roues: StandardMaterial3D
static var materiau_haie: ShaderMaterial
static var materiau_feuillage: StandardMaterial3D
static var feuillages: Array[ArrayMesh] = []



func _init(p_racine: Node3D, graine: int) -> void:
	racine = p_racine
	_rng.seed = graine
	batiments = Batiments.new()
	# les façades de la ville et des régions partagent leur matière : fenêtres allumées ensemble la nuit
	var ville := (Regions.instance.get_parent() as Jeu).ville
	batiments.materiau_facade = ville.batiments.materiau_facade
	batiments.materiau_tuiles = ville.batiments.materiau_tuiles
	corps = StaticBody3D.new()
	corps.collision_layer = Outils3D.COUCHE_MURS
	corps.collision_mask = 0
	fixe = Node3D.new()
	fixe.name = "Fixe"
	fixe.visible = false      # montré une fois regroupé : d'ici là, des centaines d'objets à dessiner un par un
	racine.add_child(fixe)


## Construction abandonnée (partie fermée entre deux tranches) : le bloc de collisions n'est encore dans aucune scène.
func _notification(quoi: int) -> void:
	if quoi == NOTIFICATION_PREDELETE and is_instance_valid(corps) and corps.get_parent() == null:
		corps.free()


func collision(p: Vector3, taille: Vector3, rot_y: float = 0.0) -> void:
	var f := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = taille
	f.shape = b
	f.transform = Transform3D(Basis(Vector3.UP, rot_y), p)
	corps.add_child(f)


## Pose tout. Les objets répétés sont regroupés par carrés de CARRE mètres : seuls ceux du champ et à portée sont dessinés.
## Coroutine : rend la main entre deux groupes quand la construction est progressive.
func terminer() -> void:
	var regions := Regions.instance
	regions.batis.append_array(batiments.pleins())
	regions.paves.append_array(batiments.plats)
	regions.devants.append_array(batiments.devants)
	for c: Dictionary in batiments.devantures.poses:
		if String(c.nom) in Devantures.CAFES:
			terrasses.terrasse(trottoir(Y_PARVIS), c)
			if not await regions.tranche():
				return
	if not places.is_empty():
		regions.ajouter_places(places)
	for q in _halls:
		await _hall(q)
		if Regions.ferme():
			return
	if not await regions.tranche():
		return
	for st: Array in batiments.a_poser():
		batiments.poser(racine, st)
		if not await regions.tranche():
			return
	if not _masses.is_empty():
		mat_feuillage()
		if not await regions.tranche():
			return
		await par_carres(null, _masses, mat_feuillage(), portee_arbres, true)
		if Regions.ferme():
			return
	for essence: int in _arbres:
		await par_carres(Arbres.maillage(essence), _arbres[essence], Arbres.materiau(), portee_arbres, false, null if essence == Arbres.Essence.BUISSON else Arbres.maillage(essence + Arbres.OMBRE))
		if Regions.ferme():
			return
	if not _fleurs.is_empty():
		await par_carres(Arbres.maillage(Arbres.HERBE), _fleurs, Arbres.materiau(), 120.0, false)
		if Regions.ferme():
			return
	if not _haies.is_empty():
		if materiau_haie == null:
			materiau_haie = ShaderMaterial.new()
			materiau_haie.shader = preload("res://scripts/regions/haie.gdshader")
		await par_carres(BoxMesh.new(), _haies, materiau_haie, portee_arbres, true)
		if Regions.ferme():
			return
	if not _garees.is_empty():
		await _poser_garees()
		if Regions.ferme():
			return
	if not _lourds.is_empty():
		_poser_lourds()
		if not await regions.tranche():
			return
	if not _buttes.is_empty():
		var dome := SphereMesh.new()
		dome.radius = 1.0
		dome.height = 1.0
		dome.is_hemisphere = true
		dome.radial_segments = 24
		dome.rings = 6
		await par_carres(dome, _buttes, Outils3D.materiau(Color("86ab55"), 0.97), portee_arbres, true)
		if Regions.ferme():
			return
	if not _appliques.is_empty():
		var globe := BoxMesh.new()
		globe.size = Vector3(0.45, 0.1, 1.0)
		var ampoule: Material = (regions.get_parent() as Jeu).ville.mobilier.materiau_ampoule
		await par_carres(globe, _appliques, ampoule, 200.0, false)
		if Regions.ferme():
			return
		var disque := PlaneMesh.new()
		disque.size = Vector2.ONE
		_mat_halo()
		await par_carres(disque, _seuils, materiau_seuil, 0.0, false)
		if Regions.ferme():
			return
	if not _tetes.is_empty():
		# la réserve de lumières du mobilier urbain suit aussi ces lampadaires (les plus proches de la caméra éclairent)
		var mobilier: Mobilier = (regions.get_parent() as Jeu).ville.mobilier
		var halos: Array = []
		for t: Transform3D in _tetes:
			var haut := t.origin.y > 14.0
			(mobilier.projecteurs if haut else mobilier.lampadaires).append(t.origin - Vector3(0, 0.45, 0))
			var r := 74.0 if haut else 24.0
			halos.append(Transform3D(Basis().scaled(Vector3(r, 1, r)), Vector3(t.origin.x, 0.16, t.origin.z)))
		var disque := PlaneMesh.new()
		disque.size = Vector2.ONE
		await par_carres(disque, halos, _mat_halo(), 0.0, false)
		if Regions.ferme():
			return
		var mat := CylinderMesh.new()
		mat.top_radius = 0.08
		mat.bottom_radius = 0.12
		mat.height = 1.0
		mat.radial_segments = 6
		await par_carres(mat, _mats, Outils3D.materiau(Color(0.21, 0.24, 0.26), 0.55, 0.6), 260.0, false)
		if Regions.ferme():
			return
		var tete := BoxMesh.new()
		tete.size = Vector3(0.45, 0.1, 1.0)
		await par_carres(tete, _tetes, mobilier.materiau_ampoule, 400.0, false)
		if Regions.ferme():
			return
	# petits objets : fusionnés par carré, sinon leur distance de vue se mesurerait depuis le centre de la région
	var carres := {}
	for n: Node in fixe.get_children():
		var p := (n as Node3D).position
		var cle := Vector2i(floori((p.x - origine.x) / carre), floori((p.z - origine.y) / carre))
		if not carres.has(cle):
			carres[cle] = Node3D.new()
			(carres[cle] as Node3D).visible = false
			racine.add_child(carres[cle])
		n.reparent(carres[cle], false)
	fixe.free()
	for c: Node3D in carres.values():
		if regions._budget_ms == INF:
			Outils3D.fusionner(c)
		else:
			await Outils3D.fusionner_par_tranches(c)
			if Regions.ferme():
				return
		for n: Node in c.find_children("*", "GeometryInstance3D", true, false):
			var gi := n as GeometryInstance3D
			gi.visibility_range_end = minf(gi.visibility_range_end, portee_fixe) if gi.visibility_range_end > 0.0 else portee_fixe
			if gi.visibility_range_end <= 300.0:          # assez près pour qu'on voie l'objet surgir : en fondu
				gi.visibility_range_end_margin = 20.0
				gi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
		c.visible = true
		if not await regions.tranche():
			return
	if corps.get_child_count() > 0 or not corps.get_shape_owners().is_empty():
		racine.add_child(corps)
	else:
		corps.free()


const CARRE := 160.0


static func mat_seuil() -> ShaderMaterial:
	_mat_halo()
	return materiau_seuil


## Petites lampes des allées : la vraie lumière ne porte qu'à une trentaine de mètres.
static func mat_allee() -> ShaderMaterial:
	_mat_halo()
	return materiau_allee


static func _mat_halo() -> ShaderMaterial:
	if materiau_halo == null:
		materiau_halo = ShaderMaterial.new()
		materiau_halo.shader = preload("res://scripts/regions/halo.gdshader")
		materiau_seuil = ShaderMaterial.new()
		materiau_seuil.shader = materiau_halo.shader
		materiau_allee = ShaderMaterial.new()
		materiau_allee.shader = materiau_halo.shader
		materiau_allee.set_shader_parameter("debut", 22.0)
		materiau_allee.set_shader_parameter("force", 0.16)
		materiau_seuil.set_shader_parameter("debut", -100.0)   # toujours là : aucune vraie lumière ne le remplace
	return materiau_halo


const HALOS_DE_NUIT := &"halos_de_nuit"
static var _halos_allumes := false


## Lueur au sol (halo.gdshader) : éteinte le jour, elle ne doit pas non plus être dessinée.
static func halo_de_nuit(g: GeometryInstance3D) -> void:
	g.add_to_group(HALOS_DE_NUIT)
	g.visible = _halos_allumes


## Où le rond au sol prend le relais des vraies lumières (Mobilier.suivre_camera) ; celles des allées portent moins loin.
static func regler_relais(debut: float, fondu: float) -> void:
	var part := Mobilier.PORTEE_ALLEES / Mobilier.PORTEE_LUMIERES
	_mat_halo().set_shader_parameter("debut", debut)
	materiau_halo.set_shader_parameter("fondu", fondu)
	materiau_allee.set_shader_parameter("debut", debut * part)
	materiau_allee.set_shader_parameter("fondu", fondu * part)


static func regler_nuit(n: float) -> void:
	if Regions.instance and (n > 0.15) != _halos_allumes:      # le seuil où halo.gdshader commence à luire
		_halos_allumes = n > 0.15
		Regions.instance.get_tree().set_group(HALOS_DE_NUIT, "visible", _halos_allumes)
	for m: ShaderMaterial in [_mat_halo(), materiau_seuil, materiau_allee]:
		m.set_shader_parameter("nuit", clampf((n - 0.15) / 0.6, 0.0, 1.0))
	if Regions.instance and Regions.instance.has_node("Garees"):
		(Regions.instance.get_node("Garees") as GareesRegions).regler_nuit(n)


## Lampe de porche à côté d'une porte : globe lumineux la nuit et rond de lumière sur le seuil (pas de vraie lumière).
func applique(p: Vector3, vers: Vector3) -> void:
	_appliques.append(Transform3D(Basis().scaled(Vector3(0.35, 2.2, 0.22)), p + vers * 0.12 + Vector3(0, 2.15, 0)))
	_seuils.append(Transform3D(Basis().scaled(Vector3(9.0, 1, 9.0)), p + vers * 1.6 + Vector3(0, 0.07, 0)))


## Voiture garée (trois modèles de la flotte de la ville par carré, une couleur par voiture), solide. De près : GareesRegions.
func voiture_garee(x: float, z: float, ry: float) -> void:
	_garees.append([Transform3D(Basis(Vector3.UP, ry), Vector3(x, 0.03, z)), Color(Circulation.COULEURS_VOITURES[_rng.randi() % Circulation.COULEURS_VOITURES.size()]).srgb_to_linear()])
	collision(Vector3(x, 0.75, z), Vector3(1.85, 1.5, 4.3), ry)


const MODELES_GARES: Array[String] = ["clio4", "p308", "golf7", "p3008", "bmw320d", "passat8sw"]


## Pour qui n'a que des voitures garées à poser (CoeursIlot) : pas de terminer(). Leurs collisions suivent.
func poser_garees_seules() -> void:
	racine.add_child(corps)
	await _poser_garees()


## Semi-remorque garée, avant du tracteur vers `ry` ; solide. `remorque` : une de CorpsLourds.
func camion_gare(tracteur: Vector3, ry: float, remorque: String, cabine: Color, toile: Color) -> void:
	_lourds.append([remorque, Transform3D(Basis(Vector3.UP, ry), tracteur), cabine.srgb_to_linear(), toile.srgb_to_linear()])
	var l := PoidsLourds.QUEUE + 3.0
	collision(tracteur + Basis(Vector3.UP, ry) * Vector3(0, 1.5, 3.0 - l * 0.5), Vector3(2.7, 3.0, l), ry)


## Un lot par élément pour tout le lieu (ils sont peu nombreux), un pour les roues : corps légers, avec leur ombre. De près : GareesRegions.
func _poser_lourds() -> void:
	_matieres_garees()
	var garees := GareesRegions.de(Regions.instance)
	var recul := -(PoidsLourds.QUEUE - PoidsLourds.L_REMORQUE * 0.5)
	var lots := {}
	for q: Array in _lourds:
		var t: Transform3D = q[1]
		lots.get_or_add("tracteur", []).append([t, q[2]])
		lots.get_or_add(q[0], []).append([t * Transform3D(Basis(), Vector3(0, 0, recul)), q[3]])
	var roues: Array = []
	var poses: Array[Dictionary] = []
	for id: String in lots:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.mesh = CorpsLourds.maillage_leger(id)
		mm.instance_count = lots[id].size()
		for i in lots[id].size():
			var t: Transform3D = lots[id][i][0]
			var c: Color = lots[id][i][1]
			mm.set_instance_transform(i, t)
			mm.set_instance_custom_data(i, Color(c.r, c.g, c.b, 0.0))
			var v := {"lourd": true, "x": t.origin.x, "y": t.origin.y, "z": t.origin.z, "ry": t.basis.get_euler().y, "L": 6.0 if id == "tracteur" else PoidsLourds.L_REMORQUE,
				"W": 2.5, "modele": {"id": id}, "couleur": c, "lot": mm, "rang": i, "rang_roue": roues.size(), "racine": racine}
			for e: Array in CorpsLourds.essieux(id):
				for sx: float in [-1.0, 1.0]:
					roues.append(t * Transform3D(Basis().scaled(Vector3.ONE * float(e[2])), Vector3(sx * float(e[1]), e[2], e[0])))
			v.poses_roues = roues.slice(v.rang_roue)
			poses.append(v)
		var mi := MultiMeshInstance3D.new()
		mi.name = "Camions_" + id
		mi.multimesh = mm
		mi.material_override = materiau_garees
		mi.layers = Carrosserie.COUCHE_VOITURES
		mi.visibility_range_end = 620.0
		racine.add_child(mi)
	var mr := Outils3D.multimesh(racine, CorpsLourds.roue_legere(), roues, materiau_roues, [], 300.0)
	mr.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mr.layers = Carrosserie.COUCHE_VOITURES
	for v in poses:
		v.roues = mr.multimesh
		garees.ajouter(v)


static func _matieres_garees() -> void:
	if materiau_garees == null:
		materiau_garees = ShaderMaterial.new()
		materiau_garees.shader = preload("res://scripts/circulation/voiture_ville.gdshader")   # sa propre matière : feux éteints
		materiau_roues = StandardMaterial3D.new()
		materiau_roues.vertex_color_use_as_albedo = true
		materiau_roues.roughness = 0.7
		materiau_roues.cull_mode = BaseMaterial3D.CULL_DISABLED


func _poser_garees() -> void:
	_matieres_garees()
	var garees := GareesRegions.de(Regions.instance)
	# les modèles de la ville : leur vrai corps est déjà préparé
	var modeles: Array[Dictionary] = []
	var ville := Regions.instance.get_parent().get_node_or_null("Circulation") as Circulation
	if ville:
		modeles.assign(ville._flotte)
	if modeles.is_empty():
		for f: Dictionary in Catalogues.voitures():
			if str(f.id) in MODELES_GARES:
				modeles.append(CarrosseriesVille.gabarit(f))
	var lots := {}                   # carré et modèle → voitures
	var carres := {}                 # carré → roues
	for i in _garees.size():
		var o: Vector3 = _garees[i][0].origin
		var cle := Vector3i(floori(o.x / CARRE), floori(o.z / CARRE), i % 3)
		if not lots.has(cle):
			lots[cle] = []
		lots[cle].append(_garees[i])
		carres[Vector2i(cle.x, cle.y)] = []
	var posees: Array[Dictionary] = []
	for cle: Vector3i in lots:
		var g: Dictionary = modeles[posmod(cle.x * 3 + cle.y * 5 + cle.z, modeles.size())]
		var lot: Array = lots[cle]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.mesh = CarrosseriesVille.maillage(g)
		mm.instance_count = lot.size()
		var roues: Array = carres[Vector2i(cle.x, cle.y)]
		for i in lot.size():
			var t: Transform3D = lot[i][0]
			var c: Color = lot[i][1]
			mm.set_instance_transform(i, t)
			mm.set_instance_custom_data(i, Color(c.r, c.g, c.b, 0.0))
			var r: float = g.rayon_roue
			var v := {"x": t.origin.x, "y": t.origin.y, "z": t.origin.z, "ry": t.basis.get_euler().y, "L": g.L, "W": g.W, "modele": g, "couleur": c,
				"lot": mm, "rang": i, "carre": Vector2i(cle.x, cle.y), "rang_roue": roues.size(), "racine": racine}
			for sx: float in [-1.0, 1.0]:
				for sz: float in [-1.0, 1.0]:
					roues.append(t * Transform3D(Basis().scaled(Vector3(r * 0.7, r, r)), Vector3(sx * (float(g.W) * 0.5 - 0.13), r, sz * float(g.WB) * 0.5)))
			v.poses_roues = roues.slice(-4)
			posees.append(v)
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.material_override = materiau_garees
		mi.layers = Carrosserie.COUCHE_VOITURES
		mi.visibility_range_end = 260.0
		mi.visibility_range_end_margin = 20.0
		mi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
		racine.add_child(mi)
		if not await Regions.instance.tranche():
			return
	for c: Vector2i in carres:
		var mi := Outils3D.multimesh(racine, CarrosseriesVille.roue(), carres[c], materiau_roues, [], 110.0)
		mi.layers = Carrosserie.COUCHE_VOITURES
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		carres[c] = mi.multimesh
	for v in posees:
		v.roues = carres[v.carre]
		garees.ajouter(v)


## Matière des rochers et des fleurs : couleur par instance ; maillages irréguliers partagés.
func mat_feuillage() -> StandardMaterial3D:
	if materiau_feuillage == null:
		materiau_feuillage = StandardMaterial3D.new()
		materiau_feuillage.vertex_color_use_as_albedo = true
		materiau_feuillage.vertex_color_is_srgb = true
		materiau_feuillage.roughness = 0.95
		for k in 3:
			feuillages.append(Mobilier.maillage_feuillage(31 + k * 17))
	return materiau_feuillage


## Tête lumineuse seule (projecteur en haut d'un mât), éclairée par la réserve de lumières comme un lampadaire.
func tete(p: Vector3, echelle: Vector3) -> void:
	_tetes.append(Transform3D(Basis().scaled(echelle), p))


## Un MultiMesh par carré ; `objets` : Transform3D, ou [Transform3D, Color] (maillage null : une des trois masses
## irrégulières, choisie par carré).
func par_carres(maillage: Mesh, objets: Array, mat: Material, portee: float, ombre: bool, maillage_ombre: Mesh = null) -> void:
	var carres := {}
	for o: Variant in objets:
		var t: Transform3D = o[0] if o is Array else o
		var cle := Vector2i(floori((t.origin.x - origine.x) / carre), floori((t.origin.z - origine.y) / carre))
		if not carres.has(cle):
			carres[cle] = [[], []]
		carres[cle][0].append(t)
		if o is Array:
			carres[cle][1].append(o[1])
		if not await Regions.instance.tranche():
			return
	for cle: Vector2i in carres:
		var m := maillage if maillage else feuillages[posmod(cle.x + cle.y * 2, 3)]
		var mmi := Outils3D.multimesh(racine, m, carres[cle][0], mat, carres[cle][1], portee)
		if mat == materiau_halo or mat == materiau_seuil:
			halo_de_nuit(mmi)
		if not ombre:
			mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if maillage_ombre:          # l'ombre a son propre semis, plus léger (Arbres.semer)
			Outils3D.multimesh(racine, maillage_ombre, carres[cle][0], mat, carres[cle][1], minf(portee, 220.0)).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		if not await Regions.instance.tranche():
			return


# ═══════════ Arbres (js/45rt : tree) ═══════════

## `essence` : Arbres.Essence, ou −1 : une de celles du lieu (`feuillus`, ou `conifere`), toujours la même au même endroit.
func arbre(x: float, z: float, s: float = 1.0, resineux: bool = false, avec_collision: bool = true, essence: int = -1) -> void:
	if avec_collision and Monde.entree_de_garage(Vector2(x, z)):
		return
	if essence < 0:
		essence = conifere if resineux else int(feuillus[absi(hash(Vector2i(roundi(x), roundi(z)))) % feuillus.size()])
	if avec_collision:
		collision(Vector3(x, 1.3, z), Vector3(0.5, 2.6, 0.5))
	_planter(essence, Vector3(x, 0.0, z), Vector3(s, s * _rng.randf_range(0.92, 1.12), s))


func _planter(essence: int, p: Vector3, taille: Vector3) -> void:
	if not _arbres.has(essence):
		_arbres[essence] = []
	_arbres[essence].append([Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(taille), p), Arbres.teinte(essence, _rng)])


## Buisson de haie.
func buisson(x: float, z: float, r: float, h: float) -> void:
	_planter(Arbres.Essence.BUISSON, Vector3(x, h * 0.45, z), Vector3(r, h, r))


## Touffe d'un massif de fleurs (BordsHabites.massif) : la même que dans les jardins de la ville, en semis par carré.
func fleurs_basses(p: Vector2, couleur: Color, y: float = 0.0, taille: float = 0.42) -> void:
	var c := couleur
	c.a = 0.0
	_fleurs.append([Transform3D(Basis(Vector3.UP, float(absi(hash(p)) % 628) * 0.01).scaled(Vector3.ONE * taille), Vector3(p.x, y - 0.02, p.y)), c])


func rocher(p: Vector3, taille: Vector3) -> void:
	_masses.append([Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(taille), p), Color("8a8478")])


## Butte herbeuse d'un pré : demi-ellipsoïde ; un cylindre bas arrête les voitures là où elle dépasse.
func butte(p: Vector2, r: float, h: float) -> void:
	_buttes.append(Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3(r, h, r * _rng.randf_range(0.85, 1.05))), Vector3(p.x, 0, p.y)))
	var f := CollisionShape3D.new()
	var cy := CylinderShape3D.new()
	cy.radius = r * 0.8 * sqrt(maxf(0.05, 1.0 - pow(0.8 / h, 2.0)))
	cy.height = 2.4
	f.shape = cy
	f.position = Vector3(p.x, 1.2, p.y)
	corps.add_child(f)


## Sapin posé à la hauteur y (flancs de montagne) ; solide seulement là où l'on peut rouler.
func sapin(x: float, y: float, z: float, s: float, solide: bool) -> void:
	_planter(Arbres.Essence.SAPIN, Vector3(x, y, z), Vector3(s, s * 1.05, s))
	if solide:
		collision(Vector3(x, 1.5, z), Vector3(0.7, 3, 0.7))


## Arbres le long d'un tronçon, hors chaussée et hors de la ville (js/45ra).
func arbres_bord(e: Dictionary, s0: float, s1: float, reseau: Reseau) -> void:
	var ch: Chemin = e.chemin
	var s := s0 + 20.0
	while s < s1 - 10.0:
		var cote := -1.0 if _rng.randf() < 0.5 else 1.0
		var o: float = (float(e.c.demi) + 5.0 + _rng.randf() * 14.0) * cote
		var q := ch.pos(s, o)
		s += 22.0 + _rng.randf() * 26.0
		if absf(q.x) < 340.0 and absf(q.y) < 340.0:
			continue
		var reserve := false
		for r in Campagne._reserves:
			reserve = reserve or r.has_point(q)
		if reserve:
			continue
		var pr := reseau.plus_proche(q.x, q.y, 8.0)
		if not pr.is_empty():
			continue
		arbre(q.x, q.y, 0.9 + _rng.randf() * 0.7, _rng.randf() < 0.35)


# ═══════════ Lampadaires ═══════════

func lampadaire(p: Vector2, vers: Vector2, h: float = 7.0) -> void:
	if Monde.entree_de_garage(p):
		return
	_mats.append(Transform3D(Basis().scaled(Vector3(1, h, 1)), Vector3(p.x, h * 0.5, p.y)))
	var b := Basis.looking_at(Vector3(vers.x, 0, vers.y).normalized(), Vector3.UP)
	_tetes.append(Transform3D(b, Vector3(p.x, h + 0.05, p.y) + Vector3(vers.x, 0, vers.y).normalized() * 0.5))
	collision(Vector3(p.x, h * 0.5, p.y), Vector3(0.25, h, 0.25))


## Lampadaires des deux côtés d'un tronçon, en quinconce, tous les `pas` mètres (js/45ra : lamps).
func lampadaires_troncon(e: Dictionary, pas: float, off: float = -1.0) -> void:
	var ch: Chemin = e.chemin
	if off < 0.0:
		off = float(e.c.demi) + 1.2
	var s: float = float(e.coupe_a) + 12.0
	var k := 0
	while s < float(e.longueur) - float(e.coupe_b) - 8.0:
		var sd := 1.0 if k % 2 else -1.0
		var q := ch.pos(s, sd * off)
		lampadaire(q, ch.pos(s, 0.0) - q)
		s += pas
		k += 1


## Candélabres du terre-plein central de l'autoroute (doubles), tous les 60 m.
func candelabres_autoroute(e: Dictionary, s0: float, s1: float) -> void:
	var ch: Chemin = e.chemin
	var s := s0 + fmod(60.0 - fmod(s0, 60.0), 60.0)
	# jamais au ras d'un giratoire, où le muret commence à peine : on les prenait pour un poteau au milieu de la voie
	var libre := Vector2(maxf(float(e.coupe_a), float(e.surface_a)) + 14.0, float(e.longueur) - float(e.coupe_b) - 14.0)
	while s < s1:
		if s < libre.x or s > libre.y:
			s += 60.0
			continue
		var q := ch.pos(s, 0.0)
		var t := ch.tangente(s)
		var n := Vector2(-t.y, t.x)
		_mats.append(Transform3D(Basis().scaled(Vector3(1, 10.0, 1)), Vector3(q.x, 5.0, q.y)))
		for sd: float in [1.0, -1.0]:
			var b := Basis.looking_at(Vector3(n.x * sd, 0, n.y * sd), Vector3.UP)
			_tetes.append(Transform3D(b, Vector3(q.x, 10.0, q.y) + Vector3(n.x, 0, n.y) * sd * 1.2))
		s += 60.0


func lampadaires_giratoire(h: Dictionary) -> void:
	var c := Vector2(h.cx, h.cz)
	for i in 8:
		var a := TAU * i / 8.0 + 0.4
		var genant := false
		for br: Dictionary in h.branches:
			var d := absf(wrapf(a - float(br.ang), -PI, PI))
			if d < 0.5:
				genant = true
		if genant:
			continue
		var p := c + Vector2(cos(a), sin(a)) * (float(h.ro) + 1.8)
		lampadaire(p, c - p, 8.0)


## Îlot de giratoire : arbres et buissons (js/45rn : hubSurface, js/45rd : hubExtras).
func ilot(h: Dictionary) -> void:
	var ri: float = h.ri
	for i in 7:
		var a := TAU * i / 7.0 + _rng.randf()
		var d := ri * 0.45 * _rng.randf()
		arbre(float(h.cx) + cos(a) * d, float(h.cz) + sin(a) * d, 0.9 + _rng.randf() * 0.5, _rng.randf() < 0.4, false)


# ═══════════ Panneaux d'autoroute (js/45ra : signsOf, RT.sign) ═══════════

const DIRECTIONS := {
	"A1": ["Les Pins", "Centre · Est · Ouest"], "A2a": ["Est · Port-Neuf", "Centre · Ouest"], "A2b": ["Port-Neuf", "Est · Centre"],
	"A3": ["Valcombe", "Centre · Les Pins"], "A4": ["Corniche du Mistral", "Est · Centre"],
}


func panneau_autoroute(e: Dictionary, s: float, inverse: bool) -> void:
	var d: Array = DIRECTIONS.get(e.id, [])
	if d.is_empty():
		return
	var ch: Chemin = e.chemin
	var sd := -1.0 if inverse else 1.0
	var q := ch.pos(s, sd * 14.2)
	var t := ch.tangente(s) * (-1.0 if inverse else 1.0)
	var n := Node3D.new()
	n.position = Vector3(q.x, 0, q.y)
	# le panneau regarde les voitures qui arrivent
	n.rotation.y = atan2(-t.x, -t.y)
	fixe.add_child(n)
	var gris := Outils3D.materiau(Color(0.55, 0.57, 0.6), 0.4, 0.7)
	for x: float in [-2.4, 2.4]:
		Outils3D.cylindre(n, 0.1, 5.6, Vector3(x, 2.8, -0.2), gris, 8)      # derrière le caisson, pas à travers
	var km := roundf((s if inverse else float(e.longueur) - s) / 100.0) / 10.0
	var p := Enseigne.creer(n, "%s · %s" % [e.nom, d[1] if inverse else d[0]], "%s km" % String.num(km, 1).replace(".", ","), Color("1d3f7a"), Color.WHITE, 5.2, 2.0, false, 260.0)
	p.position = Vector3(0, 4.6, 0.06)
	collision(Vector3(q.x, 2.8, q.y), Vector3(5.2, 5.6, 0.4), n.rotation.y)


# ═══════════ Commerces, bancs, abribus ═══════════

const Y_PARVIS := 0.04

## Le trottoir de cette unité, à la hauteur `sol`.
func trottoir(sol: float) -> Trottoir:
	return Trottoir.new(fixe, places, collision, func(x: float, z: float, r: float) -> bool:
		return Regions.instance.reseau.plus_proche(x, z, r).is_empty(), sol)


## Immeuble commerçant (options de Batiments.batiment ; `lieu` : clé de Devantures.LIEUX) : logement au-dessus, parvis dallé
## de `parvis` mètres jusqu'au trottoir. Les cafés ont leur terrasse (posée par terminer()).
func commerce(o: Dictionary, lieu: String, parvis: float) -> void:
	o.boutique = true
	o.commerces = lieu
	o.H = maxf(float(o.H), 7.6)
	batiments.batiment(o)
	collision(Vector3(o.x, 3.0, o.z), Vector3(o.w, 6.0, o.d))
	var n := Batiments._normale(o.devant)
	var en_z := absf(n.z) > 0.5
	var p := Vector3(o.x, Y_PARVIS * 0.5, o.z) + n * ((float(o.d) if en_z else float(o.w)) * 0.5 + parvis * 0.5)
	uni(p, Vector3(o.w, Y_PARVIS, parvis) if en_z else Vector3(parvis, Y_PARVIS, o.d), Color("b9b2a4"))
	uni(p + n * (parvis * 0.5 - 0.1), (Vector3(o.w, Y_PARVIS + 0.02, 0.2) if en_z else Vector3(0.2, Y_PARVIS + 0.02, o.d)), Color("8f897d"))


## Banc ou abribus sur le trottoir d'une rue, face à la chaussée ; sd : côté (1 droite, −1 gauche) ; recul depuis l'axe.
func mobilier_rue(e: Dictionary, s: float, sd: float, genre: String, recul: float = 5.5, sol: float = 0.13) -> void:
	var ch: Chemin = e.chemin
	var q := ch.pos(s, sd * recul)
	if Monde.entree_de_garage(q):
		return
	var d := ch.pos(s, 0.0) - q
	if genre == "abribus":
		trottoir(sol).abribus(q, atan2(d.x, d.y))
	else:
		trottoir(sol).banc(q, atan2(d.x, d.y))


## L'endroit est-il dégagé ? (ni route, ni lieu et son accès, ni bloc solide déjà posé par cette unité)
func degage(r: Rect2, region: String, marge: float = 1.0) -> bool:
	for a: float in [0.0, 0.5, 1.0]:
		for b: float in [0.0, 0.5, 1.0]:
			var p := r.position + r.size * Vector2(a, b)
			if not Regions.instance.reseau.plus_proche(p.x, p.y, marge).is_empty():
				return false
			if RegionMontagne.RELIEF.has_point(p) and RegionMontagne.hauteur(p.x, p.y) > 0.01:
				return false
	for g in Regions.instance.reseau.giratoires:
		if r.get_center().distance_to(Vector2(g.cx, g.cz)) < float(g.ro) + 12.0:
			return false
	for q in Monde.zones():
		if q.region == region and Monde.emprise(q).grow(marge + 1.0).intersects(r):
			return false
	if Monde.gene_un_acces(region, r):
		return false
	for f: CollisionShape3D in corps.get_children():
		var boite := f.shape as BoxShape3D
		if boite == null:
			continue
		var t := Vector2(boite.size.x, boite.size.z)
		if absf(sin(f.rotation.y)) > 0.7:
			t = Vector2(t.y, t.x)
		if Rect2(Vector2(f.position.x, f.position.z) - t * 0.5, t).grow(marge).intersects(r):
			return false
	return true


## Rangée d'immeubles commerçants le long d'une rue droite (axe x ou z), là où la place est libre. Renvoie leur nombre.
func rangee(e: Dictionary, s0: float, s1: float, sd: float, region: String, lieu: String, o: Dictionary = {}) -> int:
	var ch: Chemin = e.chemin
	var regions := Regions.instance
	var parvis: float = o.get("parvis", 4.2)
	var nb := 0
	var s := s0
	while s < s1 and nb < int(o.get("nombre", 6)):
		var large := _rng.randf_range(12.0, 15.0)
		var prof := _rng.randf_range(8.0, 9.5)
		var q := ch.pos(s + large * 0.5, sd * (float(e.c.demi) + parvis + prof * 0.5))
		var vers := ch.pos(s + large * 0.5, 0.0) - q
		var en_z := absf(vers.y) > absf(vers.x)
		var w := large if en_z else prof
		var d := prof if en_z else large
		var devant := ("S" if vers.y > 0.0 else "N") if en_z else ("E" if vers.x > 0.0 else "W")
		if s + large > s1 or not degage(Rect2(q.x - w * 0.5, q.y - d * 0.5, w, d), region, 0.6):
			s += 3.0
		else:
			var teintes: Array = o.get("teintes", [0xe8dcc4, 0xd8c0a0, 0xc9d4d8, 0xe6cfc0])
			commerce({"x": q.x, "z": q.y, "w": w, "d": d, "H": 7.6 + 3.1 * (_rng.randi() % (int(o.get("etages", 1)) + 1)), "devant": devant,
				"style": o.get("style", Batiments.ENDUIT), "teinte": Monde.couleur(teintes[nb % teintes.size()]), "toit": o.get("toit", "pans"),
				"teinte_toit": o.get("teinte_toit", Color(0.62, 0.36, 0.28))}, lieu, parvis)
			nb += 1
			s += large + (0.4 if _rng.randf() < 0.6 else 4.0)
		if not await regions.tranche():
			return nb
	return nb


# ═══════════ Bâtiments ═══════════

## Bâtiment simple d'un lieu (js/45ra : shell) : volume, fenêtres, porte, toit, enseigne lumineuse au-dessus de la porte. À attendre.
func facade_lieu(q: Dictionary, o: Dictionary = {}) -> void:
	var n: Vector2 = q.n
	var devant := "N" if n.y > 0.5 else ("S" if n.y < -0.5 else ("E" if n.x < -0.5 else "W"))      # n va vers l'intérieur (Ville._devant)
	var d := {"x": q.x, "z": q.z, "w": q.w, "d": q.d, "H": float(o.get("H", q.H)), "devant": devant, "style": o.get("style", Batiments.ENDUIT),
		"teinte": Monde.couleur(q.mur), "boutique": bool(o.get("boutique", false)), "commerces": o.get("commerces", ""), "toit": o.get("toit", "plat"),
		"teinte_toit": Monde.couleur(q.toit if int(q.toit) >= 0 else 0x5a5a60), "couleur_porte": Monde.couleur(q.enseigne)}
	var largeur := minf(float(q.w) - 1.5, 9.0)
	var haut_enseigne := float(d.H) - 1.0
	if HallVitre.a_un_hall(q):
		d.merge({"hall": HallVitre.largeur(q), "boutique": false, "porte": false}, true)
		_halls.append(q)
		# l'enseigne tient au-dessus du vitrage
		largeur = minf(largeur, 4.0 * (float(d.H) + 0.3 - HallVitre.HAUT - 0.1))
		haut_enseigne = HallVitre.HAUT + 0.1 + largeur / 8.0
	await batiments.batiment(d, Regions.instance.tranche)
	if Regions.ferme():
		return
	collision(Vector3(q.x, float(d.H) * 0.5, q.z), Vector3(q.w, d.H, q.d))
	if not await Regions.instance.tranche():
		return
	var e := Enseigne.creer(racine, String(q.nom).to_upper(), "", Monde.couleur(q.enseigne), Monde.couleur(q.texte), largeur, largeur / 4.0, true, 200.0)
	e.name = "Enseigne_" + String(q.id)
	var en: Vector2 = q.entree
	# sous un toit en pente, l'enseigne passe devant le débord des tuiles, portée par deux potences
	var saillie := 0.35
	if d.toit == "pans":
		saillie = Batiments.DEBORD + 0.3
		var fer := Outils3D.materiau(Color(0.12, 0.13, 0.15), 0.6, 0.3)
		for s: float in [-1.0, 1.0]:
			Outils3D.boite(e, Vector3(0.08, 0.08, saillie - 0.1), Vector3(s * largeur * 0.38, -largeur * 0.09, -0.16 - (saillie - 0.1) * 0.5), fer).visibility_range_end = 120.0
	e.position = Vector3(en.x - n.x * saillie, haut_enseigne, en.y - n.y * saillie)
	e.rotation.y = atan2(-n.x, -n.y)


## Hall vitré d'un magasin, comme en ville (HallVitre) ; son guichet rejoint ceux de la ville (PersonnelLieux).
func _hall(q: Dictionary) -> void:
	var h := Node3D.new()
	h.name = "Hall_" + String(q.id)
	h.position = Vector3(q.entree.x, 0, q.entree.y)
	h.rotation.y = atan2(-q.n.x, -q.n.y)
	h.visible = false      # montré une fois fondu : d'ici là, des centaines d'objets à dessiner un par un
	racine.add_child(h)
	# parvis dallé devant la vitrine
	HallVitre.bloc(h, Vector3(HallVitre.largeur(q) + 1.4, 0.05, 3.4), Vector3(0, 0.03, 1.7), Color(0.62, 0.6, 0.56), 0.0, 0.9)
	var g := await HallVitre.construire(h, q, Regions.instance.tranche)
	if g.is_empty():
		return
	(Regions.instance.get_parent() as Jeu).ville.guichets[q.id] = HallVitre.guichet_monde(h, g)
	await Outils3D.fusionner_par_tranches(h)
	if not Regions.ferme():
		HallVitre.inscrire(h)
		h.visible = true


## Station-service (js/45ra : station) : boutique, auvent sur quatre poteaux, deux îlots de pompes.
func station(q: Dictionary) -> void:
	await facade_lieu(q, {"H": 4.2})
	if Regions.ferme():
		return
	var n: Vector2 = q.n
	var out := -n
	var c := Vector2(q.x, q.z) + out * (float(q.d) * 0.5 + 9.0) if absf(out.y) > 0.5 else Vector2(q.x, q.z) + out * (float(q.w) * 0.5 + 9.0)
	var horizontal := absf(out.y) > 0.5
	var lx := 20.0 if horizontal else 10.0
	var lz := 10.0 if horizontal else 20.0
	batiments.uni(Vector3(c.x, 5.6, c.y), Vector3(lx, 0.5, lz), Monde.couleur(q.enseigne))
	batiments.uni(Vector3(c.x, 5.25, c.y), Vector3(lx + 0.4, 0.2, lz + 0.4), Color(0.9, 0.9, 0.88))
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			var p := c + Vector2(sx * (8.0 if horizontal else 3.5), sz * (3.5 if horizontal else 8.0))
			Outils3D.cylindre(fixe, 0.25, 5.2, Vector3(p.x, 2.6, p.y), Outils3D.materiau(Color(0.85, 0.85, 0.82), 0.5), 8)
			collision(Vector3(p.x, 2.6, p.y), Vector3(0.5, 5.2, 0.5))
	for k: float in [-1.0, 1.0]:
		var p := c + (Vector2(k * 4.0, 0) if horizontal else Vector2(0, k * 4.0))
		Outils3D.boite(fixe, Vector3(0.9, 0.16, 0.9), Vector3(p.x, 0.15, p.y), Outils3D.materiau(Color(0.72, 0.72, 0.7), 0.7))
		Outils3D.boite(fixe, Vector3(0.7, 1.5, 0.45), Vector3(p.x, 0.9, p.y), Outils3D.materiau(Color(0.82, 0.16, 0.16), 0.4))
		collision(Vector3(p.x, 0.75, p.y), Vector3(1.0, 1.5, 1.0))
	var l := OmniLight3D.new()
	l.position = Vector3(c.x, 5.0, c.y)
	l.omni_range = 14.0
	l.light_energy = 1.2
	l.distance_fade_enabled = true
	l.distance_fade_begin = 80.0
	l.distance_fade_length = 20.0
	racine.add_child(l)


## Volume uni ; la matière des bâtiments attend des couleurs linéaires, celles d'ici sont en sRGB (comme le web).
func uni(centre: Vector3, taille: Vector3, couleur: Color) -> void:
	batiments.uni(centre, taille, couleur.srgb_to_linear())


## Tous les lieux d'une région : garages, stations, concessions, façades ; `o` : options de facade_lieu.
func lieux(region: String, regions: Regions, o: Dictionary = {}) -> void:
	for q in Monde.zones():
		if q.region != region:
			continue
		if q.has("concession"):
			await EquipementsAutoroute._concession({"racine": racine}, q.id)
			if Regions.ferme():
				return
		elif q.type == "garage":
			var g := Garage.new()
			g.zone_id = q.id
			g.progressif = true
			g.name = "Garage_" + String(q.id)
			racine.add_child(g)
			if not g.construit:
				await g.fini
				if Regions.ferme():
					return
		elif q.type == "station":
			await station(q)
		else:
			await facade_lieu(q, o.merged({"H": float(q.H)}))
		if not await regions.tranche():
			return


## Haie taillée (js/45b : hedge) de a à b : un corps (haie.gdshader) vu de loin, et de vraies feuilles que Verdure pose autour du joueur.
func haie(a: Vector2, b: Vector2, haut: float, large: float, sol: float = 0.0, teinte := Color(0.0, 0.0, 0.0, 0.0)) -> void:
	var long := a.distance_to(b)
	if long < 0.3:
		return
	var c := Color(0.27, 0.42, 0.17) if teinte.a == 0.0 else teinte
	c.a = 1.0
	var sens := (b - a) / long
	var angle := atan2(-sens.y, sens.x)
	var m := (a + b) * 0.5
	_haies.append([Transform3D(Basis(Vector3.UP, angle).scaled_local(Vector3(long, haut, large)), Vector3(m.x, sol + haut * 0.5, m.y)), c])
	var nb := maxi(1, roundi(long / 1.7))
	for i in nb:
		var ton := c * (0.94 + 0.04 * (i % 4))
		ton.a = 1.0
		Regions.instance.haies.append([a + sens * (i + 0.5) * long / nb, angle + (PI if (i + roundi(m.x)) % 2 else 0.0), Vector3(long / nb / 1.5, haut / 0.76, large / 0.52), sol, ton])


## Où sont les troncs, poteaux et petits obstacles.
func pieds() -> Array[Vector2]:
	var l: Array[Vector2] = []
	for x: Array in _arbres.values():
		for a: Array in x:
			l.append(Vector2((a[0] as Transform3D).origin.x, (a[0] as Transform3D).origin.z))
	if is_instance_valid(corps):
		for c in corps.get_children():
			l.append(Vector2((c as Node3D).position.x, (c as Node3D).position.z))
	return l
