class_name CompteAffichage
extends RefCounted
## Compte ce que la caméra du jeu fait dessiner, sans carte graphique (marche aussi sans affichage) : objets, surfaces et triangles dans
## le champ, sans simplification au loin. Sans affichage, le moteur ne donne pas la taille des MultiMesh (arbres, foule) : ils ne comptent pas. Sert à l'outil tests/mesure_affichage.gd et aux budgets de tests/domaines/cout_affichage.gd.

var jeu: Jeu
var _triangles := {}       ## maillage → triangles
var _transparents := {}    ## matière → bool


func _init(j: Jeu) -> void:
	jeu = j


## Les concessions posent leurs voitures une à une, quand les modèles sont calculés : à attendre avant de compter (au plus 60 s).
func attendre_les_vitrines() -> void:
	var v := jeu.get_node_or_null("Vitrines") as Vitrines
	var fin := Time.get_ticks_msec() + 60000
	while v and not v.tout_pose() and Time.get_ticks_msec() < fin:
		await jeu.get_tree().process_frame


## {objets, surfaces, triangles, morceaux : chemin (trois niveaux) → [triangles, surfaces, objets]}
func compter(cam: Camera3D) -> Dictionary:
	var r := {"objets": 0, "surfaces": 0, "triangles": 0, "morceaux": {}}
	for g in a_l_image(cam):
		var n := triangles(g)
		var s := maxi(1, matieres(g).size())
		var cle := "/".join(str(jeu.get_path_to(g)).split("/").slice(0, 3))
		if not r.morceaux.has(cle):
			r.morceaux[cle] = [0, 0, 0]
		var m: Array = r.morceaux[cle]
		m[0] += n
		m[1] += s
		m[2] += 1
		r.objets += 1
		r.surfaces += s
		r.triangles += n
	return r


func triangles(g: GeometryInstance3D) -> int:
	if g is MeshInstance3D:
		return nb_triangles((g as MeshInstance3D).mesh)
	if g is MultiMeshInstance3D and (g as MultiMeshInstance3D).multimesh:
		var mm := (g as MultiMeshInstance3D).multimesh
		return nb_triangles(mm.mesh) * (mm.visible_instance_count if mm.visible_instance_count >= 0 else mm.instance_count)
	return 0


## Objets dessinés d'après la caméra seule (rien n'est caché par un mur : le moteur non plus ne le sait pas).
func a_l_image(cam: Camera3D) -> Array[GeometryInstance3D]:
	var plans := cam.get_frustum()
	var l: Array[GeometryInstance3D] = []
	for g: GeometryInstance3D in jeu.find_children("*", "GeometryInstance3D", true, false):
		if not g.is_visible_in_tree() or g.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY:
			continue
		var b := g.global_transform * g.get_aabb()
		if b.size == Vector3.ZERO:
			continue
		var d := b.get_center().distance_to(cam.global_position)      # comme le moteur
		if g.visibility_range_end > 0.0 and d > g.visibility_range_end + g.visibility_range_end_margin or d < g.visibility_range_begin - g.visibility_range_begin_margin:
			continue
		if plans.any(func(p: Plane) -> bool: return p.distance_to(b.get_support(-p.normal)) > 0.0):
			continue
		l.append(g)
	return l


func matieres(g: GeometryInstance3D) -> Array:
	if g.material_override:
		return [g.material_override]
	var l: Array = []
	if g is MeshInstance3D and (g as MeshInstance3D).mesh:
		for i in (g as MeshInstance3D).mesh.get_surface_count():
			l.append((g as MeshInstance3D).get_active_material(i))
	elif g is MultiMeshInstance3D and (g as MultiMeshInstance3D).multimesh and (g as MultiMeshInstance3D).multimesh.mesh:
		for i in (g as MultiMeshInstance3D).multimesh.mesh.get_surface_count():
			l.append((g as MultiMeshInstance3D).multimesh.mesh.surface_get_material(i))
	elif g is Label3D:
		l.append(null)
	return l


func est_transparente(m: Material) -> bool:
	if m == null:
		return false
	if not _transparents.has(m):
		var t := false
		if m is BaseMaterial3D:
			t = (m as BaseMaterial3D).transparency in [BaseMaterial3D.TRANSPARENCY_ALPHA, BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS]
		elif m is ShaderMaterial and (m as ShaderMaterial).shader:
			var code := (m as ShaderMaterial).shader.code
			t = RegEx.create_from_string("\\bALPHA\\s*[-+*]?=").search(code) != null and not "ALPHA_SCISSOR_THRESHOLD" in code
		_transparents[m] = t
	return _transparents[m]


## Part de l'écran du rectangle qui entoure l'objet (majorant).
func part_de_l_ecran(cam: Camera3D, g: GeometryInstance3D) -> float:
	var b := g.global_transform * g.get_aabb()
	var ecran := cam.get_viewport().get_visible_rect()
	var r := Rect2()
	for i in 8:
		var p := b.get_endpoint(i)
		if cam.is_position_behind(p):
			return 1.0 if b.has_point(cam.global_position) else 0.5
		var s := cam.unproject_position(p)
		r = Rect2(s, Vector2.ZERO) if i == 0 else r.expand(s)
	return r.intersection(ecran).get_area() / ecran.get_area()


func nb_triangles(m: Mesh) -> int:
	if m == null:
		return 0
	if not _triangles.has(m):
		var n := 0
		for i in m.get_surface_count():
			if m is ArrayMesh:
				var k := (m as ArrayMesh).surface_get_array_index_len(i)
				n += (k if k > 0 else (m as ArrayMesh).surface_get_array_len(i)) / 3
			else:
				var a := m.surface_get_arrays(i)
				n += (a[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3 if a[Mesh.ARRAY_INDEX] != null else (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3
		_triangles[m] = n
	return _triangles[m]
