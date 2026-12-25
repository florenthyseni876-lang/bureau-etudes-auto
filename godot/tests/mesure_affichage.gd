extends Node
## Coût d'affichage par lieu et par réglage de qualité, compté et non chronométré (nous n'avons pas de vraie carte graphique) :
## objets, appels de dessin et triangles de l'image et de ses ombres, lumières et lumières à ombre qui touchent l'image, surfaces
## transparentes et part de l'écran qu'elles couvrent (100 % = une couche sur tout l'écran).
##   outils/mesure_affichage.sh plan…            plans de tests/plans/ ; --qualites=0,1,2 ; --detail : d'où viennent les triangles
## Une ligne « MESURE » par lieu et par réglage, champs séparés par « ; ».

const JEU := preload("res://scenes/jeu.tscn")
const VUES := 3            ## images comptées par mesure : la circulation bouge, on garde la médiane

var jeu: Jeu
var _triangles := {}       ## maillage → triangles
var _transparents := {}    ## matière → bool


func _ready() -> void:
	Partie.temps_fige = true
	var noms: Array[String] = []
	var qualites := [0, 1, 2]
	var detail := false
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--qualites="):
			qualites = Array(a.get_slice("=", 1).split(",")).map(func(s: String) -> int: return int(s))
		elif a == "--detail":
			detail = true
		elif not a.begins_with("--") and a != "":
			noms.append(a)
	Sauvegarde.fichier = "user://mesures_sauvegarde.json"
	jeu = JEU.instantiate()
	jeu.reprendre_sauvegarde = false
	add_child(jeu)
	jeu.atelier.prochain_client = INF
	await get_tree().process_frame
	var plans := {}
	for f in DirAccess.get_files_at("res://tests/plans/"):
		if f.ends_with(".gd"):
			var p: Node = load("res://tests/plans/" + f).new()
			p.set("jeu", jeu)
			add_child(p)
			plans.merge(p.call("plans"))
	print("MESURE lieu;qualite;objets;appels;triangles;objets_ombre;appels_ombre;triangles_ombre;lumieres;lumieres_ombre;transparents;couverture")
	for nom in noms:
		if not plans.has(nom):
			push_warning("Plan inconnu : " + nom)
			continue
		Partie.minute = plans[nom][0]
		if jeu.camera.mode == "libre":      # caméra posée par le plan précédent
			jeu.camera.changer_mode("pieton" if jeu.mode == "pieton" else "poursuite")
		await (plans[nom][1] as Callable).call()
		for q: int in qualites:
			Reglages.modifier("qualite", q)
			# l'image est calculée en petit : le rendu logiciel va plus vite et les comptes ne changent pas (la simplification des
			# maillages au loin dépend de la taille de la fenêtre, pas de l'échelle du rendu)
			get_viewport().scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
			get_viewport().scaling_3d_scale = 0.25
			await _attendre(7)
			var releves: Array = []
			for i in VUES:
				await _attendre(1)
				releves.append(_compteurs())
			var ligne: Array[String] = [nom, str(q)]
			for k in (releves[0] as Array).size():
				var l: Array = releves.map(func(r: Array) -> float: return r[k])
				l.sort()
				ligne.append(str(snappedf(l[VUES / 2], 0.1)))
			ligne.append_array(_lumieres_et_vitres().map(func(x: float) -> String: return str(snappedf(x, 0.1))))
			print("MESURE ", ";".join(ligne))
			if detail:
				_detailler(nom, q)
	Fermeture.quitter(get_tree())


func _attendre(images: int) -> void:
	for i in images:
		await get_tree().process_frame


func _compteurs() -> Array:
	var vp := get_viewport().get_viewport_rid()
	var r: Array = []
	for t in [RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW]:
		for i in [RenderingServer.VIEWPORT_RENDER_INFO_OBJECTS_IN_FRAME, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME]:
			r.append(float(RenderingServer.viewport_get_render_info(vp, t, i)))
	return r


func _lumieres_et_vitres() -> Array:
	var cam := get_viewport().get_camera_3d()
	var plans := cam.get_frustum()
	var lumieres := 0
	var a_ombre := 0
	for l: Light3D in jeu.find_children("*", "Light3D", true, false):
		if not l.is_visible_in_tree() or l.light_energy <= 0.001 or l is DirectionalLight3D:
			continue
		var portee: float = (l as OmniLight3D).omni_range if l is OmniLight3D else (l as SpotLight3D).spot_range
		var d := l.global_position.distance_to(cam.global_position)
		if l.distance_fade_enabled and d > l.distance_fade_begin + l.distance_fade_length:
			continue
		if plans.any(func(p: Plane) -> bool: return p.distance_to(l.global_position) > portee):
			continue
		lumieres += 1
		if l.shadow_enabled and (not l.distance_fade_enabled or d < l.distance_fade_shadow + l.distance_fade_length):
			a_ombre += 1
	var transparents := 0
	var couverture := 0.0
	for g in _a_l_image(cam, plans):
		var part := 0
		for m in _matieres(g):
			if _est_transparente(m):
				part += 1
		if part > 0:
			transparents += part
			couverture += _part_de_l_ecran(cam, g) * 100.0
	return [float(lumieres), float(a_ombre), float(transparents), couverture]


## Objets dessinés d'après la caméra seule (rien n'est caché par un mur : le moteur non plus ne le sait pas).
func _a_l_image(cam: Camera3D, plans: Array[Plane]) -> Array[GeometryInstance3D]:
	var l: Array[GeometryInstance3D] = []
	for g: GeometryInstance3D in jeu.find_children("*", "GeometryInstance3D", true, false):
		if not g.is_visible_in_tree() or g.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY:
			continue
		var b := g.global_transform * g.get_aabb()
		if b.size == Vector3.ZERO:
			continue
		var d := g.global_position.distance_to(cam.global_position)
		if g.visibility_range_end > 0.0 and d > g.visibility_range_end + g.visibility_range_end_margin or d < g.visibility_range_begin - g.visibility_range_begin_margin:
			continue
		if plans.any(func(p: Plane) -> bool: return p.distance_to(b.get_support(-p.normal)) > 0.0):
			continue
		l.append(g)
	return l


func _matieres(g: GeometryInstance3D) -> Array:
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


func _est_transparente(m: Material) -> bool:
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
func _part_de_l_ecran(cam: Camera3D, g: GeometryInstance3D) -> float:
	var b := g.global_transform * g.get_aabb()
	var ecran := get_viewport().get_visible_rect()
	var r := Rect2()
	for i in 8:
		var p := b.get_endpoint(i)
		if cam.is_position_behind(p):
			return 1.0 if b.has_point(cam.global_position) else 0.5
		var s := cam.unproject_position(p)
		r = Rect2(s, Vector2.ZERO) if i == 0 else r.expand(s)
	return r.intersection(ecran).get_area() / ecran.get_area()


func _nb_triangles(m: Mesh) -> int:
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


## Triangles (sans simplification au loin) et surfaces par morceau de la scène : les vingt plus lourds.
func _detailler(nom: String, q: int) -> void:
	var cam := get_viewport().get_camera_3d()
	var par := {}
	for g in _a_l_image(cam, cam.get_frustum()):
		var n := 0
		if g is MeshInstance3D:
			n = _nb_triangles((g as MeshInstance3D).mesh)
		elif g is MultiMeshInstance3D and (g as MultiMeshInstance3D).multimesh:
			var mm := (g as MultiMeshInstance3D).multimesh
			n = _nb_triangles(mm.mesh) * (mm.visible_instance_count if mm.visible_instance_count >= 0 else mm.instance_count)
		var chemin := str(jeu.get_path_to(g)).split("/")
		var cle := "/".join(chemin.slice(0, 3))
		if not par.has(cle):
			par[cle] = [0, 0, 0]
		par[cle][0] += n
		par[cle][1] += maxi(1, _matieres(g).size())
		par[cle][2] += 1
	var cles := par.keys()
	cles.sort_custom(func(a: String, b: String) -> bool: return par[a][0] > par[b][0])
	for c: String in cles.slice(0, 20):
		print("DETAIL %s;%d;%s;%d triangles;%d surfaces;%d objets" % [nom, q, c, par[c][0], par[c][1], par[c][2]])
