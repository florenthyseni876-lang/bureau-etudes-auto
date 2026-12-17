class_name Outils3D
extends RefCounted
## Petites aides pour construire le décor en code : matériaux partagés, boîtes, cylindres, murs avec collision.
## Les matériaux sont mis en cache : deux objets de même couleur partagent le même matériau (moins d'appels de rendu).

const COUCHE_MURS := 1        ## couche physique 1 : murs, bâtiments, poteaux (bloquent voiture et piéton)
const COUCHE_VOITURES := 2    ## couche physique 2 : caisses des voitures (bloquent le piéton)
const COUCHE_PIETON := 4      ## couche physique 3 : le joueur à pied

static var _cache_materiaux := {}


## Matériau standard partagé (couleur, rugosité, métal, émission).
static func materiau(couleur: Color, rugosite: float = 0.8, metal: float = 0.0, emission: float = 0.0) -> StandardMaterial3D:
	var cle := "%s|%.2f|%.2f|%.2f" % [couleur.to_html(), rugosite, metal, emission]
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


## Boîte visible (sans collision), centrée en `pos`.
static func boite(parent: Node, taille: Vector3, pos: Vector3, mat: Material, nom: String = "") -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = taille
	mi.mesh = bm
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


## Fusionne tous les MeshInstance3D statiques sous `racine` en un maillage par matériau (beaucoup moins d'appels de rendu).
## Les sous-arbres listés dans `garder` (pièces animées ou modifiées en jeu) ne sont pas touchés. Les pièces ne sont réunies
## qu'avec celles qui ont la même distance d'affichage et la même ombre portée.
static func fusionner(racine: Node3D, garder: Array = []) -> int:
	var groupes := {}   # clé (matériau, distance, ombre) → [SurfaceTool, matériau, distance, ombre]
	var a_supprimer: Array[Node] = []
	var inverse := racine.global_transform.affine_inverse()
	for n in racine.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		var ignore := false
		for g: Node in garder:
			if g != null and (g == mi or g.is_ancestor_of(mi)):
				ignore = true
				break
		if ignore or mi.mesh == null or mi.material_override == null or not mi.visible:
			continue
		var mat := mi.material_override
		var cle := "%d|%.1f|%d" % [mat.get_instance_id(), mi.visibility_range_end, mi.cast_shadow]
		if not groupes.has(cle):
			var st0 := SurfaceTool.new()
			st0.begin(Mesh.PRIMITIVE_TRIANGLES)
			groupes[cle] = [st0, mat, mi.visibility_range_end, mi.cast_shadow]
		var st: SurfaceTool = groupes[cle][0]
		var t := inverse * mi.global_transform
		for s in mi.mesh.get_surface_count():
			st.append_from(mi.mesh, s, t)
		a_supprimer.append(mi)
	for cle: String in groupes:
		var g: Array = groupes[cle]
		var mi := MeshInstance3D.new()
		mi.name = "Fusion"
		mi.mesh = (g[0] as SurfaceTool).commit()
		mi.material_override = g[1]
		mi.visibility_range_end = g[2]
		mi.cast_shadow = g[3]
		racine.add_child(mi)
	for n in a_supprimer:
		n.get_parent().remove_child(n)
		n.free()
	return a_supprimer.size()
