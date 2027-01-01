class_name Outils3D
extends RefCounted
## Petites aides pour construire le décor en code : matériaux partagés, boîtes, cylindres, murs avec collision.
## Les matériaux sont mis en cache : deux objets de même couleur partagent le même matériau (moins d'appels de rendu).

const COUCHE_MURS := 1        ## couche physique 1 : murs, bâtiments, poteaux (bloquent voiture et piéton)
const COUCHE_VOITURES := 2    ## couche physique 2 : caisses des voitures (bloquent le piéton)
const COUCHE_PIETON := 4      ## couche physique 3 : le joueur à pied

static var _cache_materiaux := {}
static var _boites := {}          ## taille → BoxMesh


## Matériau standard partagé (couleur, rugosité, métal, émission).
static func materiau(couleur: Color, rugosite: float = 0.8, metal: float = 0.0, emission: float = 0.0) -> StandardMaterial3D:
	# couleur sur 32 bits, rugosité et métal au centième, émission au centième : un entier, bien plus rapide qu'un texte (des milliers d'appels au démarrage)
	var cle := (couleur.to_rgba32() << 30) | (clampi(roundi(rugosite * 100.0), 0, 100) << 23) | (clampi(roundi(metal * 100.0), 0, 100) << 16) | clampi(roundi(emission * 100.0), 0, 65535)
	if _cache_materiaux.has(cle):
		return _cache_materiaux[cle]
	var m := StandardMaterial3D.new()
	m.albedo_color = couleur
	m.roughness = rugosite
	m.metallic = metal
	if emission > 0.0:
		m.emission_enabled = true
		m.emission = couleur
		m.emission_energy_multiplier = emission
	_cache_materiaux[cle] = m
	return m


## Grand mur extérieur uni, de `haut` mètres : une fois fondu (fusionner), il porte coulures, joints et grilles (salissures.gdshaderinc).
static func mur_exterieur(couleur: Color, haut: float, rugosite: float = 0.8, metal: float = 0.0) -> StandardMaterial3D:
	var cle := "mur %s %.1f %.2f %.2f" % [couleur.to_html(), haut, rugosite, metal]
	if not _cache_materiaux.has(cle):
		var m := materiau(couleur, rugosite, metal).duplicate() as StandardMaterial3D
		m.set_meta("mur", haut)
		_cache_materiaux[cle] = m
	return _cache_materiaux[cle]


## Meubles d'une salle vitrée : au-delà de `portee` mètres, on ne distingue plus rien derrière la vitre. À appeler avant fusionner(), qui
## les réunit alors à part ; `deja` : enfants de `racine` à laisser (la coque).
static func limiter_la_portee(racine: Node3D, deja: int, portee: float) -> void:
	for i in range(deja, racine.get_child_count()):
		var n := racine.get_child(i)
		for g: Node in [n] + n.find_children("*", "GeometryInstance3D", true, false):
			if g is GeometryInstance3D and is_zero_approx((g as GeometryInstance3D).visibility_range_end):
				(g as GeometryInstance3D).visibility_range_end = portee


## Boîte visible (sans collision), centrée en `pos`. Maillage partagé entre les boîtes de même taille : ne pas le modifier.
static func boite(parent: Node, taille: Vector3, pos: Vector3, mat: Material, nom: String = "") -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = _boites.get(taille)
	if mi.mesh == null:
		var bm := BoxMesh.new()
		bm.size = taille
		mi.mesh = bm
		_boites[taille] = bm
	mi.material_override = mat
	mi.position = pos
	if nom != "":
		mi.name = nom
	parent.add_child(mi)
	return mi


## Cylindre vertical visible, centré en `pos`.
static func cylindre(parent: Node, rayon: float, hauteur: float, pos: Vector3, mat: Material, segments: int = 16) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = rayon
	cm.bottom_radius = rayon
	cm.height = hauteur
	cm.radial_segments = segments
	cm.rings = 1
	mi.mesh = cm
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)
	return mi


## Corps statique « mur » (boîte de collision seule) ; renvoie le corps pour y ajouter d'autres formes.
static func mur(parent: Node, taille: Vector3, pos: Vector3, rotation_y: float = 0.0) -> StaticBody3D:
	var corps := StaticBody3D.new()
	corps.collision_layer = COUCHE_MURS
	corps.collision_mask = 0
	var forme := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = taille
	forme.shape = bs
	corps.add_child(forme)
	corps.position = pos
	corps.rotation.y = rotation_y
	parent.add_child(corps)
	return corps


## Poteau (cylindre de collision vertical).
static func poteau(parent: Node, rayon: float, hauteur: float, pos: Vector3) -> StaticBody3D:
	var corps := StaticBody3D.new()
	corps.collision_layer = COUCHE_MURS
	corps.collision_mask = 0
	var forme := CollisionShape3D.new()
	var cs := CylinderShape3D.new()
	cs.radius = rayon
	cs.height = hauteur
	forme.shape = cs
	corps.add_child(forme)
	corps.position = pos
	parent.add_child(corps)
	return corps


## MultiMeshInstance3D prêt à remplir : `transformations` = liste de Transform3D, `couleurs` facultatives (par instance).
static func multimesh(parent: Node, mesh: Mesh, transformations: Array, mat: Material, couleurs: Array = [], fin_visibilite: float = 0.0) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = not couleurs.is_empty()
	mm.mesh = mesh
	mm.instance_count = transformations.size()
	for i in transformations.size():
		mm.set_instance_transform(i, transformations[i])
		if mm.use_colors:
			mm.set_instance_color(i, couleurs[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = mat
	if fin_visibilite > 0.0:
		mmi.visibility_range_end = fin_visibilite
		mmi.visibility_range_end_margin = 10.0
		mmi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	parent.add_child(mmi)
	return mmi


## Ombre d'une lampe, sans la régler deux fois à la même valeur : le moteur redessinerait toute son ombre à chaque image.
static func regler_ombre(l: Light3D, oui: bool) -> void:
	if l.shadow_enabled != oui:
		l.shadow_enabled = oui


## Ajoute à un SurfaceTool une boîte alignée sur les axes (6 faces, UV en mètres pour les matériaux procéduraux).
static func st_boite(st: SurfaceTool, centre: Vector3, taille: Vector3, couleur: Color = Color.WHITE) -> void:
	var h := taille * 0.5
	var faces := [
		[Vector3(1, 0, 0), Vector3(0, 0, -1), Vector3(0, 1, 0)],
		[Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 1, 0)],
		[Vector3(0, 0, 1), Vector3(1, 0, 0), Vector3(0, 1, 0)],
		[Vector3(0, 0, -1), Vector3(-1, 0, 0), Vector3(0, 1, 0)],
		[Vector3(0, 1, 0), Vector3(1, 0, 0), Vector3(0, 0, -1)],
		[Vector3(0, -1, 0), Vector3(1, 0, 0), Vector3(0, 0, 1)],
	]
	for f: Array in faces:
		var n: Vector3 = f[0]
		var tu: Vector3 = f[1]
		var tv: Vector3 = f[2]
		var c := centre + n * (h * n.abs()).length()
		var du := tu * (h * tu.abs()).length()
		var dv := tv * (h * tv.abs()).length()
		var lu := du.length() * 2.0
		var lv := dv.length() * 2.0
		# coins dans l'ordre : (−u,−v) (+u,−v) (+u,+v) (−u,+v) ; UV en mètres, origine en bas à gauche de la face
		var p := [c - du - dv, c + du - dv, c + du + dv, c - du + dv]
		var uv := [Vector2(0, lv), Vector2(lu, lv), Vector2(lu, 0), Vector2(0, 0)]
		for i: int in [0, 2, 1, 0, 3, 2]:
			st.set_color(couleur)
			st.set_normal(n)
			st.set_uv(uv[i])
			st.add_vertex(p[i])


## Fusionne tous les MeshInstance3D statiques sous `racine` en peu de maillages (beaucoup moins d'appels de rendu).
## · Les matériaux unis du cache (Outils3D.materiau) sont fondus ensemble : leur couleur passe dans les couleurs de
##   sommets, rugosité et métal dans la 2e coordonnée de texture (couleur_sommets.gdshader), l'émission avec le métal : un seul matériau.
## · Les autres (shaders, textures, transparence, matériaux propres à un objet) : un maillage par matériau.
## Les sous-arbres listés dans `garder` (pièces animées ou modifiées en jeu) ne sont pas touchés. Les pièces ne sont réunies
## qu'avec celles qui ont la même distance d'affichage et la même ombre portée. Renvoie le nombre de pièces fondues.
static var _ids_cache := {}
static var _formes := {}                   ## forme simple → ses sommets (données seules)
static var _couleur: ShaderMaterial        ## partagé par toutes les pièces fondues
static var _nuit := 0.0


static func fusionner(racine: Node3D, garder: Array = []) -> int:
	var groupes := {}
	var a_supprimer: Array[Node] = []
	var inverse := _dans_la_scene(racine).affine_inverse()
	_preparer_ids()
	for n in racine.find_children("*", "MeshInstance3D", true, false):
		_fusion_ajouter(n, inverse, garder, groupes, a_supprimer)
	for cle: String in groupes:
		_fusion_poser(racine, groupes[cle])
	_fusion_nettoyer(a_supprimer)
	return a_supprimer.size()


## Même fusion, étalée sur plusieurs images (constructions des régions).
static func fusionner_par_tranches(racine: Node3D, garder: Array = []) -> void:
	var groupes := {}
	var a_supprimer: Array[Node] = []
	var inverse := _dans_la_scene(racine).affine_inverse()
	_preparer_ids()
	for n in racine.find_children("*", "MeshInstance3D", true, false):
		_fusion_ajouter(n, inverse, garder, groupes, a_supprimer)
		if not await Regions.instance.tranche():
			return
	for cle: String in groupes:
		_fusion_poser(racine, groupes[cle])
		if not await Regions.instance.tranche():
			return
	# des centaines de nœuds à libérer prennent plusieurs images ; en partant de la fin : retirer le premier d'une longue liste
	# d'enfants oblige à renuméroter tous les autres
	while not a_supprimer.is_empty():
		_fusion_nettoyer([a_supprimer.pop_back()])
		if not await Regions.instance.tranche():
			return


## Murs extérieurs fondus : vieillis ou non (appelé par Ville.regler_usure).
static func regler_usure(oui: bool) -> void:
	_materiau_couleur().set_shader_parameter("usure", oui)


## 0 = jour, 1 = nuit : les enseignes et les fonds lumineux fusionnés s'éclairent (appelé par Ville.regler_nuit).
static func regler_nuit(n: float) -> void:
	_nuit = n
	if _couleur:
		_couleur.set_shader_parameter("nuit", n)


static func _materiau_couleur() -> ShaderMaterial:
	if _couleur == null:
		_couleur = ShaderMaterial.new()
		_couleur.shader = load("res://scripts/monde/couleur_sommets.gdshader") as Shader
		_couleur.set_shader_parameter("nuit", _nuit)
	return _couleur


static func _preparer_ids() -> void:
	if _ids_cache.size() != _cache_materiaux.size():
		_ids_cache.clear()
		for m: Material in _cache_materiaux.values():
			_ids_cache[m.get_instance_id()] = true


## Sommets d'une pièce. Relire une pièce depuis la carte graphique fait attendre le jeu, et il y en a quinze mille au démarrage :
## chaque forme simple n'est lue qu'une fois, et toutes les boîtes sont la même, mise à leur taille.
static func _tableaux(m: Mesh, surface: int) -> Array:
	var forme := m as PrimitiveMesh
	if forme == null or forme.flip_faces or forme.add_uv2:
		return m.surface_get_arrays(surface)
	var boite_ := m as BoxMesh
	if boite_ and boite_.subdivide_width + boite_.subdivide_height + boite_.subdivide_depth == 0:
		if not _formes.has(&"boite"):
			_formes[&"boite"] = BoxMesh.new().surface_get_arrays(0)
		var a: Array = (_formes[&"boite"] as Array).duplicate()
		a[Mesh.ARRAY_VERTEX] = Transform3D(Basis.from_scale(boite_.size), Vector3.ZERO) * (a[Mesh.ARRAY_VERTEX] as PackedVector3Array)
		return a
	var cle: Array = []
	if m is CylinderMesh:
		var c := m as CylinderMesh
		cle = [c.top_radius, c.bottom_radius, c.height, c.radial_segments, c.rings, c.cap_top, c.cap_bottom]
	elif m is SphereMesh:
		var b := m as SphereMesh
		cle = [b.radius, b.height, b.radial_segments, b.rings, b.is_hemisphere]
	else:
		return m.surface_get_arrays(surface)
	if not _formes.has(cle):
		_formes[cle] = m.surface_get_arrays(surface)
	return _formes[cle]


## Place d'un nœud ; aussi pour un décor pas encore posé dans la scène (aperçu de voiture), où `global_transform` rend l'origine.
static func _dans_la_scene(n: Node3D) -> Transform3D:
	if n.is_inside_tree():
		return n.global_transform
	var t := n.transform
	var p := n.get_parent() as Node3D
	while p:
		t = p.transform * t
		p = p.get_parent() as Node3D
	return t


## Ajoute un maillage à son groupe : clé → {mat, distance, ombre, v, n, uv, uv2, c, i}.
static func _fusion_ajouter(n: Node, inverse: Transform3D, garder: Array, groupes: Dictionary, a_supprimer: Array[Node]) -> void:
	var mi := n as MeshInstance3D
	var ignore := false
	for g: Node in garder:
		if g != null and (g == mi or g.is_ancestor_of(mi)):
			ignore = true
			break
	if ignore or mi.mesh == null or mi.material_override == null or not mi.visible:
		return
	var mat := mi.material_override
	var couleur := Color.WHITE
	var rugo_metal := Vector2(0.7, 0.0)
	var cle: String
	var sm := mat as StandardMaterial3D
	if sm and _ids_cache.has(sm.get_instance_id()) and sm.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED and sm.albedo_texture == null:
		var em := snappedf(sm.emission_energy_multiplier, 0.25) if sm.emission_enabled else 0.0
		couleur = sm.albedo_color
		rugo_metal = Vector2(sm.roughness, sm.metallic)
		rugo_metal.y = minf(sm.metallic, 1.0) + 2.0 * roundf(em * 4.0)
		if sm.has_meta("mur"):
			rugo_metal.x = minf(sm.roughness, 0.99) + 2.0 * roundf(float(sm.get_meta("mur")) * 10.0)
		mat = _materiau_couleur()
	var deja := mat == _couleur                 # maillage déjà fondu : il garde ses matières
	cle = "%d|%.1f|%d" % [mat.get_instance_id(), mi.visibility_range_end, mi.cast_shadow]
	if not groupes.has(cle):
		groupes[cle] = {"mat": mat, "distance": mi.visibility_range_end, "ombre": mi.cast_shadow,
			"v": PackedVector3Array(), "n": PackedVector3Array(), "uv": PackedVector2Array(), "uv2": PackedVector2Array(), "c": PackedColorArray(), "i": PackedInt32Array()}
	var gr: Dictionary = groupes[cle]
	var t := inverse * _dans_la_scene(mi)
	var tn := t.basis.inverse().transposed()
	var deforme := not tn.is_conformal() or absf(tn.x.length_squared() - 1.0) > 1e-4
	for s in mi.mesh.get_surface_count():
		var a := _tableaux(mi.mesh, s)
		var sv: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var snr = a[Mesh.ARRAY_NORMAL]
		var suv = a[Mesh.ARRAY_TEX_UV]
		var sc = a[Mesh.ARRAY_COLOR]
		var si = a[Mesh.ARRAY_INDEX]
		# tableaux entiers, sans boucle : la ville compte des centaines de milliers de sommets à fondre au démarrage
		var base: int = (gr.v as PackedVector3Array).size()
		var nb := sv.size()
		gr.v.append_array(t * sv)
		var normales := PackedVector3Array()
		if snr != null and (snr as PackedVector3Array).size() == nb:
			normales = Transform3D(tn, Vector3.ZERO) * (snr as PackedVector3Array)
			if deforme:
				for k in nb:
					normales[k] = normales[k].normalized()
		else:
			normales.resize(nb)
			normales.fill(Vector3.UP)
		gr.n.append_array(normales)
		var uv := PackedVector2Array()
		if suv != null and (suv as PackedVector2Array).size() == nb:
			uv = suv
		else:
			uv.resize(nb)
		gr.uv.append_array(uv)
		var uv2 := PackedVector2Array()
		uv2.resize(nb)
		uv2.fill(rugo_metal)
		if deja and a[Mesh.ARRAY_TEX_UV2] != null and sm == null:
			uv2 = a[Mesh.ARRAY_TEX_UV2]
		gr.uv2.append_array(uv2)
		var teintes := PackedColorArray()
		teintes.resize(nb)
		teintes.fill(couleur)
		if sc != null and (sc as PackedColorArray).size() == nb:
			for k in nb:
				teintes[k] = couleur * (sc[k] as Color)
		gr.c.append_array(teintes)
		var indices := PackedInt32Array(si if si != null else [])
		if indices.is_empty():
			indices = PackedInt32Array(range(nb))
		if base > 0:
			for k in indices.size():
				indices[k] += base
		gr.i.append_array(indices)
	a_supprimer.append(mi)


static func _fusion_poser(racine: Node3D, g: Dictionary) -> void:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = g.v
	arrays[Mesh.ARRAY_NORMAL] = g.n
	arrays[Mesh.ARRAY_TEX_UV] = g.uv
	arrays[Mesh.ARRAY_TEX_UV2] = g.uv2
	arrays[Mesh.ARRAY_COLOR] = g.c
	arrays[Mesh.ARRAY_INDEX] = g.i
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var mi := MeshInstance3D.new()
	mi.name = "Fusion"
	mi.mesh = am
	mi.material_override = g.mat
	mi.visibility_range_end = g.distance
	mi.cast_shadow = g.ombre
	racine.add_child(mi)


static func _fusion_nettoyer(a_supprimer: Array[Node]) -> void:
	for i in range(a_supprimer.size() - 1, -1, -1):
		var n := a_supprimer[i]
		n.get_parent().remove_child(n)
		n.free()
