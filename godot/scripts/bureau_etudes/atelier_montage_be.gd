class_name AtelierMontageBE
extends SubViewportContainer
## Le hall de montage en 3D (js/28) : moteur sur son support, pièces rangées sur les établis, ingénieur qui travaille, ou le joueur à sa
## place en vue première personne. Les règles sont dans `MontageBE` ; cette scène montre, déplace et vise.

signal change(msg: String)        ## l'état a changé : l'écran se met à jour
signal son(nom: String)

const HAUT_MOTEUR := 1.08
const ALLURE := 2.6
const JAUNE := Color(1.0, 0.72, 0.0)

var regles: MontageBE
var moteur: MoteurBE
var premiere := false             ## vrai : le joueur est à la place de l'ingénieur
var vitesse := 1.0
var erreur_debut := 0.0
var duree := 0.0                  ## temps passé en première personne
var vise := -1                    ## pièce regardée
var supports: Array[Node3D] = []  ## un nœud par pièce ; à l'origine = en place
var boites: Array[AABB] = []      ## encombrement de chaque pièce, en place
var _rangement: Array[Vector3] = []   ## décalage de chaque pièce sur son établi
var _posee: Array[bool] = []
var _vp: SubViewport
var _camera: Camera3D
var _m3d: Moteur3dBE
var _tache_fini := -1             ## moteur entier du premier démarrage, fabriqué d'avance dans un autre fil
var _fini := {}
var _ingenieur: Personnage
var _cible := Vector3(0, 0, 0.95)
var _phase := 0                   ## 0 va chercher, 1 prend, 2 rapporte, 3 pose, 4 serre
var _ph := 0.0
var _porte := -1
var _depart := {}                 ## transformations d'où glisse la pièce posée
var _pose_joueur := false
var _fantome: MeshInstance3D
var _balise: MeshInstance3D
var _vis: Array[Dictionary] = []  ## {pos, k, noeud}
var _tetes: Node3D
var _cle: Node3D
var _t := 0.0
var _tour := 0.0
var _pas := 0.0
var pos := Vector3(0, 1.65, 2.1)
var lacet := 0.0
var tangage := -0.16


func _init(p_moteur: MoteurBE, nom_marque: String) -> void:
	moteur = p_moteur
	stretch = true
	_vp = SubViewport.new()
	_vp.own_world_3d = true
	_vp.msaa_3d = Viewport.MSAA_4X
	add_child(_vp)
	_lumiere()
	_decor(nom_marque)
	_moteur()
	_ranger()
	_ingenieur = Personnage.new()
	var ap := ApparencePersonnage.de("ingenieur", false)
	ap.merge({"work": 0x1f4f8c, "skin": 0xe0b08a, "coiffe": "casquette", "casque": JAUNE.to_rgba32() >> 8}, true)
	_ingenieur.habiller(ap, "travail")
	_ingenieur.position = Vector3(0, 0, 0.95)
	_ingenieur.allure = 0.0
	_vp.add_child(_ingenieur)
	_camera = Camera3D.new()
	_camera.fov = 58.0
	_camera.near = 0.03
	_camera.far = 40.0
	_vp.add_child(_camera)
	_fantome = _translucide(BoxMesh.new(), 0.28)
	var c := CylinderMesh.new()
	c.top_radius = 0.06
	c.bottom_radius = 0.06
	c.height = 2.6
	_balise = _translucide(c, 0.35)
	_tetes = Node3D.new()
	_vp.add_child(_tetes)
	_cle = Node3D.new()
	var acier := Outils3D.materiau(Color(0.78, 0.8, 0.83), 0.3, 0.9)
	Outils3D.boite(_cle, Vector3(0.36, 0.02, 0.02), Vector3(-0.1, 0, 0), acier)
	Outils3D.boite(_cle, Vector3(0.05, 0.05, 0.05), Vector3(-0.28, -0.02, 0), acier)
	Outils3D.boite(_cle, Vector3(0.15, 0.035, 0.035), Vector3(0.13, 0, 0), Outils3D.materiau(Color(0.7, 0.13, 0.1), 0.6))
	Outils3D.boite(_cle, Vector3(0.09, 0.07, 0.1), Vector3(0.16, -0.01, 0.01), Outils3D.materiau(Color(0.16, 0.18, 0.21), 0.9))
	_cle.visible = false
	_vp.add_child(_cle)


func _translucide(m: Mesh, alpha: float) -> MeshInstance3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(JAUNE, alpha)
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.no_depth_test = m is BoxMesh      # la zone de pose se voit à travers le bloc
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visible = false
	_vp.add_child(mi)
	return mi


# ═══════════ Décor ═══════════

func _lumiere() -> void:
	var ciel := ProceduralSkyMaterial.new()
	ciel.sky_top_color = Color(0.5, 0.53, 0.58)
	ciel.sky_horizon_color = Color(0.75, 0.76, 0.78)
	ciel.ground_bottom_color = Color(0.2, 0.2, 0.21)
	ciel.ground_horizon_color = Color(0.45, 0.45, 0.46)
	ciel.sun_angle_max = 0.0
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.1, 0.125, 0.16)
	env.sky = Sky.new()
	env.sky.sky_material = ciel
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.ambient_light_energy = 0.5
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_depth_begin = 7.0
	env.fog_depth_end = 26.0
	env.fog_light_color = Color(0.13, 0.155, 0.19)
	var we := WorldEnvironment.new()
	we.environment = env
	_vp.add_child(we)
	var s := DirectionalLight3D.new()
	s.rotation = Vector3(-1.05, 0.55, 0)
	s.light_energy = 0.75
	s.light_color = Color(1.0, 0.96, 0.88)
	s.shadow_enabled = true
	s.directional_shadow_max_distance = 12.0
	_vp.add_child(s)
	for p: Vector2 in [Vector2(0, 0.6), Vector2(-2.3, -0.3), Vector2(2.3, -0.3)]:
		var l := OmniLight3D.new()
		l.position = Vector3(p.x, 3.4, p.y)
		l.omni_range = 6.5
		l.light_energy = 1.1
		l.light_color = Color(1.0, 0.94, 0.82)
		_vp.add_child(l)


func _decor(nom_marque: String) -> void:
	var d := Node3D.new()
	_vp.add_child(d)
	var u := func(c: Color, r := 0.8, m := 0.0, e := 0.0) -> StandardMaterial3D: return Outils3D.materiau(c, r, m, e)
	var beton: Material = u.call(Color(0.4, 0.42, 0.44), 0.9)
	var mur: Material = u.call(Color(0.5, 0.53, 0.57), 0.9)
	var acier: Material = u.call(Color(0.23, 0.26, 0.31), 0.6, 0.5)
	var jaune: Material = u.call(Color(0.95, 0.72, 0.02), 0.7)
	var rouge: Material = u.call(Color(0.7, 0.15, 0.12), 0.5, 0.3)
	var clair: Material = u.call(Color(0.73, 0.76, 0.79), 0.35, 0.8)
	var noir: Material = u.call(Color(0.13, 0.15, 0.18), 0.7, 0.3)
	var bois: Material = u.call(Color(0.5, 0.37, 0.23), 0.8)
	var B := func(t: Vector3, p: Vector3, m: Material) -> void: Outils3D.boite(d, t, p, m)
	B.call(Vector3(14, 0.1, 12.6), Vector3(0, -0.05, 0.2), beton)
	for i in range(-6, 7, 2):                                    # joints de dalle
		B.call(Vector3(0.012, 0.003, 12.4), Vector3(i, 0.001, 0.2), noir)
		B.call(Vector3(13.8, 0.003, 0.012), Vector3(0, 0.001, i * 0.95), noir)
	for x: Array in [[5.2, 0.08, 0.0, 2.7], [5.2, 0.08, 0.0, -2.9], [0.08, 5.6, 2.6, -0.1], [0.08, 5.6, -2.6, -0.1]]:
		B.call(Vector3(x[0], 0.006, x[1]), Vector3(x[2], 0.003, x[3]), jaune)
	# murs, poteaux, poutres, baies vitrées
	B.call(Vector3(14, 5.2, 0.2), Vector3(0, 2.6, -6), mur)
	B.call(Vector3(14, 5.2, 0.2), Vector3(0, 2.6, 6.5), mur)
	for s: float in [-1.0, 1.0]:
		B.call(Vector3(0.2, 5.2, 12.6), Vector3(s * 7, 2.6, 0.2), mur)
		for x: float in [3.0, 6.0]:
			B.call(Vector3(0.22, 5.2, 0.22), Vector3(s * x, 2.6, -5.85), acier)
	for z: float in [-5.0, -2.5, 0.0, 2.5, 5.0]:
		B.call(Vector3(14, 0.18, 0.18), Vector3(0, 5.0, z), acier)
	for x: float in [-4.5, -1.5, 1.5, 4.5]:
		B.call(Vector3(1.8, 1.4, 0.04), Vector3(x, 3.95, -5.88), u.call(Color(0.75, 0.89, 1.0), 0.2, 0.0, 0.55))
		B.call(Vector3(0.05, 1.4, 0.06), Vector3(x, 3.95, -5.87), acier)
	# bannière de la marque
	B.call(Vector3(5.2, 0.8, 0.05), Vector3(0, 2.55, -5.86), u.call(Color(0.06, 0.14, 0.24), 0.6))
	for y: float in [2.17, 2.93]:
		B.call(Vector3(5.2, 0.05, 0.06), Vector3(0, y, -5.855), jaune)
	_ecrire(d, nom_marque.to_upper().left(26), Vector3(0, 2.55, -5.82), 0.4)
	B.call(Vector3(1.5, 0.75, 0.04), Vector3(-4.6, 2.2, -5.87), u.call(Color(0.12, 0.31, 0.55), 0.7))
	_ecrire(d, "LUNETTES ET GANTS\nOBLIGATOIRES", Vector3(-4.6, 2.2, -5.84), 0.15)
	# établis et panneaux d'outils
	for s: float in [-1.0, 1.0]:
		B.call(Vector3(0.9, 0.06, 3.6), Vector3(s * 2.3, 0.87, -0.3), bois)
		B.call(Vector3(0.9, 0.04, 3.6), Vector3(s * 2.3, 0.3, -0.3), noir)
		for z: float in [-1.9, 1.3]:
			for dx: float in [-0.38, 0.38]:
				B.call(Vector3(0.07, 0.84, 0.07), Vector3(s * 2.3 + dx, 0.42, z), noir)
		B.call(Vector3(0.06, 1.5, 3.6), Vector3(s * 2.78, 1.65, -0.3), u.call(Color(0.29, 0.33, 0.38), 0.7))
		for i in 9:                                               # clés plates, tournevis, marteau
			var h := 0.16 + i * 0.022
			B.call(Vector3(0.012, h, 0.018), Vector3(s * 2.742, 2.1 - h * 0.5, -1.9 + i * 0.13), clair)
			B.call(Vector3(0.014, 0.03, 0.04), Vector3(s * 2.742, 2.1, -1.9 + i * 0.13), clair)
		for i in 4:
			B.call(Vector3(0.025, 0.13, 0.03), Vector3(s * 2.74, 1.82, -0.5 + i * 0.16), rouge)
			B.call(Vector3(0.012, 0.13, 0.012), Vector3(s * 2.742, 1.95, -0.5 + i * 0.16), clair)
		B.call(Vector3(0.03, 0.28, 0.035), Vector3(s * 2.74, 1.88, 0.4), bois)
		B.call(Vector3(0.035, 0.06, 0.16), Vector3(s * 2.74, 2.04, 0.4), clair)
	for i in 5:
		B.call(Vector3(1.05, 0.14, 0.85), Vector3(-2.4 + i * 1.2, 0.07, -2.5), u.call(Color(0.55, 0.43, 0.29), 0.9))
	# bacs à vis, caisse à outils, desserte
	for i in 4:
		B.call(Vector3(0.15, 0.08, 0.2), Vector3(2.62, 0.94, 0.75 + i * 0.22), u.call([Color(0.75, 0.22, 0.17), Color(0.17, 0.48, 0.29), Color(0.17, 0.36, 0.54), Color(0.95, 0.72, 0.02)][i], 0.6))
	B.call(Vector3(0.7, 0.9, 0.45), Vector3(1.5, 0.45, 1.9), rouge)
	for i in 4:
		B.call(Vector3(0.64, 0.012, 0.02), Vector3(1.5, 0.2 + i * 0.2, 2.13), clair)
	# fûts et étagère de cartons
	for i in 3:
		Outils3D.cylindre(d, 0.29, 0.88, Vector3(-5.6 + i * 0.62, 0.44, -5.3), rouge if i == 2 else u.call(Color(0.12, 0.31, 0.55), 0.5, 0.3))
	for x: float in [-0.9, 0.0, 0.9]:
		for z: float in [-0.25, 0.25]:
			B.call(Vector3(0.06, 2.6, 0.06), Vector3(4.8 + x, 1.3, -5.3 + z), noir)
	for y: float in [0.5, 1.25, 2.0]:
		B.call(Vector3(1.9, 0.04, 0.56), Vector3(4.8, y, -5.3), acier)
		for i in 4:
			var h := 0.3 + (i * 37 + int(y * 1000)) % 160 * 0.001
			B.call(Vector3(0.38, h, 0.42), Vector3(4.12 + i * 0.45, y + 0.02 + h * 0.5, -5.3), u.call(Color(0.63, 0.49, 0.32), 0.95))
	# palan jaune
	B.call(Vector3(0.14, 2.3, 0.14), Vector3(3.9, 1.2, -3.6), jaune)
	B.call(Vector3(0.12, 0.12, 1.7), Vector3(3.9, 2.35, -2.8), jaune)
	for s: float in [-0.5, 0.5]:
		B.call(Vector3(0.16, 0.12, 1.9), Vector3(3.9 + s, 0.06, -2.8), jaune)
	B.call(Vector3(1.2, 0.12, 0.16), Vector3(3.9, 0.06, -3.6), jaune)
	Outils3D.cylindre(d, 0.01, 0.8, Vector3(3.9, 1.9, -2.05), noir)
	# suspensions
	for p: Vector2 in [Vector2(0, 0.6), Vector2(-2.3, -0.3), Vector2(2.3, -0.3)]:
		Outils3D.cylindre(d, 0.008, 1.4, Vector3(p.x, 4.4, p.y), noir)
		Outils3D.cylindre(d, 0.3, 0.12, Vector3(p.x, 3.72, p.y), acier)
		Outils3D.cylindre(d, 0.24, 0.02, Vector3(p.x, 3.65, p.y), u.call(Color(1.0, 0.95, 0.84), 0.5, 0.0, 2.0))
	# zone hachurée et support du moteur
	for i in 14:
		for s: float in [-1.0, 1.0]:
			B.call(Vector3(0.075, 0.004, 0.09), Vector3(-0.975 + i * 0.15, 0.003, s * 1.0), jaune if i % 2 else noir)
			B.call(Vector3(0.09, 0.004, 0.075), Vector3(s * 1.0, 0.003, -0.975 + i * 0.15), noir if i % 2 else jaune)
	B.call(Vector3(1.3, 0.08, 0.12), Vector3(0, 0.1, -0.52), rouge)
	for s: float in [-0.56, 0.56]:
		B.call(Vector3(0.12, 0.08, 1.1), Vector3(s, 0.1, 0), rouge)
		for z: float in [-0.5, 0.5]:
			B.call(Vector3(0.05, 0.1, 0.1), Vector3(s, 0.05, z), noir)
	B.call(Vector3(0.12, 0.9, 0.12), Vector3(0, 0.52, -0.52), rouge)
	B.call(Vector3(0.16, 0.16, 0.3), Vector3(0, 0.95, -0.42), acier)


func _ecrire(d: Node3D, t: String, p: Vector3, h: float) -> void:
	var l := Label3D.new()
	l.text = t
	l.font_size = 96
	l.pixel_size = h / 96.0
	l.position = p
	l.modulate = Color(0.96, 0.97, 0.98)
	l.shaded = true
	d.add_child(l)


# ═══════════ Pièces ═══════════

func _moteur() -> void:
	_m3d = Moteur3dBE.creer(moteur)
	_m3d.position.y = HAUT_MOTEUR
	_vp.add_child(_m3d)
	var base := _m3d.get_child(0) as Node3D
	var noms := []
	for p in _m3d.pieces:
		var n := Node3D.new()
		_m3d.add_child(n)
		for mi: MeshInstance3D in p.noeuds:
			var t := mi.transform
			var g := mi.get_parent() as Node3D
			while g != _m3d:
				t = g.transform * t
				g = g.get_parent() as Node3D
			mi.reparent(n, false)
			mi.transform = t
			mi.visible = true
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		noms.append(p.name)
		supports.append(n)
		boites.append(_boite(n))
	if moteur.rot <= 0.0:
		noms.append_array(_en_plus(noms, base.transform))
	regles = MontageBE.new(noms)
	for i in noms.size():
		_posee.append(regles.rangs[i] == 0.0)
	if not Panneau.immediat and DisplayServer.get_name() != "headless":
		var f := _fini
		_tache_fini = WorkerThreadPool.add_task(func() -> void: f["n"] = Moteur3dBE.creer(moteur, moteur.S.duplicate(true)), true, "Moteur monté")


## Le moteur entier : prêt depuis longtemps, sauf si le montage va plus vite que lui.
func _moteur_fini() -> Moteur3dBE:
	if _tache_fini < 0:
		return Moteur3dBE.creer(moteur)
	WorkerThreadPool.wait_for_task_completion(_tache_fini)
	_tache_fini = -1
	return _fini.n


## `_notification` et non `_exit_tree` : la scène peut être libérée sans être jamais entrée dans l'arbre.
func _notification(quoi: int) -> void:
	if quoi == NOTIFICATION_PREDELETE and _tache_fini >= 0:
		WorkerThreadPool.wait_for_task_completion(_tache_fini)
		_tache_fini = -1
		(_fini.n as Node3D).free()


static func _boite(n: Node3D) -> AABB:
	var bb := AABB()
	for mi: MeshInstance3D in n.get_children():
		var b := mi.transform * mi.get_aabb()
		bb = b if bb.size == Vector3.ZERO else bb.merge(b)
	return bb


## Pièces d'atelier que le moteur assemblé ne montre pas : coussinets, pompe à huile, joint de culasse. `base` : repère en millimètres.
func _en_plus(noms: Array, base: Transform3D) -> Array:
	var inv := base.affine_inverse()
	var trouver := func(debut: String) -> AABB:
		for i in noms.size():
			if str(noms[i]).begins_with(debut):
				return inv * boites[i]
		return AABB()
	var vil: AABB = trouver.call("Vilebrequin")
	var pan: AABB = trouver.call("Carter d'huile")
	var cul: AABB = trouver.call("Culasse")
	var G := GeoMoteurBE.new()
	if vil.size != Vector3.ZERO:
		var p := G.piece("Coussinets de paliers", "Demi-coquilles antifriction sur lesquelles tourne le vilebrequin, lubrifiées sous pression")
		var c := vil.get_center()
		var n := maxi(3, int(OutilsBE.rond(vil.size.x / 95.0)))
		for i in n:
			G.anneau(p, Moteur3dBE._m(0xc9a227, 0.3, 0.8), Vector3(c.x - vil.size.x * 0.42 + i * vil.size.x * 0.84 / (n - 1), c.y, c.z), Vector3.RIGHT, 34.0, 7.0)
	if pan.size != Vector3.ZERO:
		var p := G.piece("Pompe à huile et crépine", "Aspire l'huile au fond du carter et l'envoie sous pression dans tout le moteur")
		var m := Moteur3dBE._m(0x8c949c, 0.4, 0.7)
		var c := pan.get_center()
		var x := c.x - pan.size.x * 0.3
		G.boite(p, m, Vector3(x, c.y + pan.size.y * 0.3, c.z), Vector3(90, 60, 80))
		G.fut(p, m, Vector3(x + 70, c.y - pan.size.y * 0.35, c.z), Vector3(x + 70, c.y + pan.size.y * 0.35, c.z), 12)
		G.fut(p, m, Vector3(x + 70, c.y - pan.size.y * 0.32 - 7, c.z), Vector3(x + 70, c.y - pan.size.y * 0.32 + 7, c.z), 42)
	if cul.size != Vector3.ZERO and moteur.c.lay == "I":
		var p := G.piece("Joint de culasse", "Feuille multicouche qui assure l'étanchéité entre le bloc et la culasse : gaz, eau et huile")
		var c := Vector3(cul.get_center().x, cul.position.y, cul.get_center().z)
		G.boite(p, Moteur3dBE._m(0x2f5d50, 0.6, 0.3), c, Vector3(cul.size.x * 0.98, 5, cul.size.z * 0.9))
		for i in int(moteur.n):
			G.anneau(p, Moteur3dBE._m(0xb8bec6, 0.3, 0.9), c + Vector3(cul.size.x * (-0.42 + i * 0.84 / maxf(1.0, moteur.n - 1.0)), 3, 0), Vector3.UP, float(moteur.S.bore) / 2.0 + 3.0, 3.0)
	var ajout := []
	for p in G.pieces:
		var n := Node3D.new()
		_m3d.add_child(n)
		var mesh := ArrayMesh.new()
		for g: String in p.lots:
			for m: Material in p.lots[g]:
				var a := []
				a.resize(Mesh.ARRAY_MAX)
				a[Mesh.ARRAY_VERTEX] = p.lots[g][m].v
				a[Mesh.ARRAY_NORMAL] = p.lots[g][m].n
				mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
				mesh.surface_set_material(mesh.get_surface_count() - 1, m)
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		mi.transform = base
		n.add_child(mi)
		_m3d.pieces.append({"name": p.name, "desc": p.desc, "noeuds": [mi], "mats": [], "genre": "inner", "chaleur": "amb"})
		supports.append(n)
		boites.append(_boite(n))
		ajout.append(p.name)
	return ajout


## Grosses pièces sur les palettes du fond, les autres sur les établis, dans l'ordre du montage.
func _ranger() -> void:
	_rangement.resize(supports.size())
	var gros := 0
	var rempli := [0.0, 0.0, 0.0, 0.0]
	for e in regles.etapes:
		for i: int in e.pieces:
			var t := boites[i].size
			var place: Vector3
			if regles.rangs[i] == 23.0:
				place = Vector3(1.5, 0.93 + t.y / 2.0, 1.9)
				supports[i].visible = false          # l'huile n'apparaît qu'au moment du plein
			else:
				var k := 0
				for q in 4:
					if rempli[q] < rempli[k]:
						k = q
				if maxf(t.x, t.z) > 0.62 or t.y > 0.52 or rempli[k] + t.z + 0.09 > 3.35:
					place = Vector3(-2.4 + (gros % 5) * 1.2, 0.15 + t.y / 2.0 + int(gros / 5.0) * 0.6, -2.5)
					gros += 1
				else:
					place = Vector3((-2.3 if k < 2 else 2.3) + (-0.215 if k % 2 else 0.215), 0.905 + t.y / 2.0, -1.9 + 0.12 + float(rempli[k]) + t.z / 2.0)
					rempli[k] += t.z + 0.09
			_rangement[i] = place - Vector3(0, HAUT_MOTEUR, 0) - boites[i].get_center()
			supports[i].position = _rangement[i]


## Centre d'une pièce dans le hall.
func centre(i: int) -> Vector3:
	return _m3d.position + supports[i].transform * boites[i].get_center()


func _boite_etape(e: int) -> AABB:
	var bb := AABB()
	for i: int in regles.etapes[e].pieces:
		bb = boites[i] if bb.size == Vector3.ZERO else bb.merge(boites[i])
	return bb


# ═══════════ Vis ═══════════

func _creer_vis() -> void:
	var e := regles.courante()
	var n := int(e.vis)
	var bb := _boite_etape(regles.etape)
	bb.position += _m3d.position
	var c := bb.get_center()
	var t := bb.size
	var pts := []
	var couronne: bool = e.rang == 20.0 or e.rang == 4.0
	if couronne:
		var r := minf(t.y, maxf(t.x, t.z)) * 0.3
		for i in n:
			var a := i * TAU / n
			pts.append(Vector3(c.x + (t.x / 2.0 + 0.02 if t.x < t.z else cos(a) * r), c.y + sin(a) * r, c.z + (cos(a) * r if t.x < t.z else t.z / 2.0 + 0.02)))
	elif e.rang == 5.0:
		for i in n:
			pts.append(Vector3(c.x + ((i + 0.5) / n - 0.5) * t.x * 0.92, bb.end.y - 0.018, bb.end.z + 0.016))
	else:
		var long_ := t.x >= t.z
		for j in 2:
			for i in int(n / 2.0):
				var u := (i + 0.5) / (n / 2.0) - 0.5
				var v := 0.32 if j else -0.32
				pts.append(Vector3(c.x + (u * t.x * 0.9 if long_ else v * t.x), bb.end.y + 0.014, c.z + (v * t.z if long_ else u * t.z * 0.9)))
	var ordre := MontageBE.ordre_serrage(pts, c, couronne)
	for k in n:
		var l := Label3D.new()
		l.text = str(k + 1)
		l.font_size = 64
		l.pixel_size = 0.0011
		l.outline_size = 34
		l.modulate = Color(0.06, 0.14, 0.24)
		l.outline_modulate = JAUNE
		l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		l.no_depth_test = true
		l.position = pts[ordre[k]]
		l.visible = premiere
		_vp.add_child(l)
		_vis.append({"pos": pts[ordre[k]], "k": k, "noeud": l})


func _poser_vis(k: int) -> void:
	var v := _vis[k]
	(v.noeud as Node3D).visible = false
	var acier := Outils3D.materiau(Color(0.83, 0.85, 0.88), 0.3, 0.9)
	Outils3D.cylindre(_tetes, 0.015, 0.014, v.pos, acier, 6)
	Outils3D.cylindre(_tetes, 0.021, 0.004, (v.pos as Vector3) - Vector3(0, 0.008, 0), acier, 12)
	_tour = 0.3
	son.emit("vis")


func _retirer_vis() -> void:
	for v in _vis:
		(v.noeud as Node3D).queue_free()
	_vis.clear()


# ═══════════ Première personne ═══════════

func prendre_la_place() -> void:
	if regles.fini():
		return
	_rendre_pieces()
	if regles.fini():
		_terminer()
		change.emit("")
		return
	premiere = true
	_ingenieur.visible = false
	pos = Vector3(0, 1.65, 2.1)
	lacet = 0.0
	tangage = -0.16
	duree = 0.0
	regles.erreurs = 0.0
	_montrer_en_main()
	change.emit("À vous : visez une pièce sur un établi et saisissez-la. Six pièces au plus dans l'inventaire.")


func rendre_la_main() -> void:
	if not premiere:
		return
	_rendre_pieces()
	premiere = false
	duree = 0.0
	_ingenieur.visible = true
	if regles.fini():
		_terminer()
	change.emit("")


func _rendre_pieces() -> void:
	for e in regles.rendre():
		_reposer(e)
	if _porte >= 0:
		_reposer(_porte)
	if _pose_joueur or _phase == 3:
		_reposer(regles.etape)
	if regles.serrage:                 # la pièce est posée, ses vis se finissent toutes seules
		regles.serrage = false
		_retirer_vis()
		regles.suivante()
	elif _phase == 4:
		_retirer_vis()
		regles.suivante()
	regles.vis_posees = 0
	_porte = -1
	_pose_joueur = false
	_depart.clear()
	_phase = 0
	_ph = 0.0
	_fantome.visible = false
	_balise.visible = false
	_cle.visible = false


func _reposer(e: int) -> void:
	for i: int in regles.etapes[e].pieces:
		supports[i].transform = Transform3D(Basis.IDENTITY, _rangement[i])
		supports[i].visible = regles.rangs[i] != 23.0 or e == regles.etape


func _montrer_en_main() -> void:
	for k in regles.inventaire.size():
		for i: int in regles.etapes[regles.inventaire[k]].pieces:
			supports[i].visible = k == regles.choisi
	var e := regles.en_main()
	_fantome.visible = e >= 0 and e == regles.etape and premiere
	if _fantome.visible:
		var bb := _boite_etape(e)
		_fantome.scale = bb.size + Vector3.ONE * 0.03
		_fantome.position = _m3d.position + bb.get_center()
	if premiere and not regles.fini() and regles.courante().rang == 23.0 and not regles.inventaire.has(regles.etape):
		for i: int in regles.courante().pieces:
			supports[i].visible = true


## Boîte de visée d'une pièce, jamais plus petite que 6 cm.
func _boite_visee(i: int) -> AABB:
	var b := boites[i]
	var t := b.size.max(Vector3.ONE * 0.06)
	return AABB(b.get_center() - t / 2.0, t)


## Pièce visée au centre de l'écran : [n° ou −1, distance]. Parmi celles que traverse le regard, la mieux centrée.
func viser(posees: bool) -> Array:
	var o := _camera.global_position
	var d := -_camera.global_basis.z
	var r := [-1, INF]
	var mieux := INF
	for i in supports.size():
		if _posee[i] != posees or not supports[i].visible or regles.inventaire.has(regles.etape_de(i)):
			continue
		var t := (Transform3D(Basis.IDENTITY, _m3d.position) * supports[i].transform).affine_inverse()
		var p: Variant = _boite_visee(i).intersects_ray(t * o, t.basis * d)
		if p == null:
			continue
		var dist := (t * o).distance_to(p)
		var c := centre(i)
		var demi := maxf(0.06, maxf(boites[i].size.x, maxf(boites[i].size.y, boites[i].size.z)) / 2.0)
		var note := (c - o).cross(d).length() / demi + dist * 0.1 - (0.25 if regles.etape_de(i) == regles.etape else 0.0)
		if note < mieux:
			mieux = note
			r = [i, dist]
	return r


## Agit sur ce qui est visé : saisir, poser, ou serrer une vis.
func utiliser() -> void:
	if not premiere or regles.fini() or _pose_joueur:
		return
	var r := {}
	if regles.serrage:
		var o := _camera.global_position
		var d := -_camera.global_basis.z
		var k := -1
		var mieux := 0.055
		for v in _vis:
			if int(v.k) >= regles.vis_posees:
				var e := ((v.pos as Vector3) - o).cross(d).length()
				if e < mieux and ((v.pos as Vector3) - o).dot(d) > 0.0:
					mieux = e
					k = v.k
		if k < 0:
			return
		r = regles.serrer(k)
		if r.ok:
			_poser_vis(k)
			if not regles.serrage:
				_retirer_vis()
				_apres_etape()
		else:
			son.emit("erreur")
		if r.msg != "" or r.ok:
			change.emit(r.msg)
		return
	var piece := viser(false)
	var pose := viser(true)
	var sur_moteur := float(pose[1])
	if _fantome.visible:
		var b := AABB(_fantome.position - _fantome.scale / 2.0, _fantome.scale)
		var p: Variant = b.intersects_ray(_camera.global_position, -_camera.global_basis.z)
		if p != null:
			sur_moteur = minf(sur_moteur, _camera.global_position.distance_to(p))
	if piece[0] >= 0 and float(piece[1]) < sur_moteur:
		var e := regles.etape_de(piece[0])
		r = regles.saisir(e)
		if r.ok:
			_balise.visible = false
			_montrer_en_main()
		son.emit("saisir" if r.ok else "erreur")
	elif is_inf(sur_moteur):
		r = {"msg": "Visez le moteur pour poser la pièce, ou une autre pièce pour la saisir." if regles.en_main() >= 0 else "Visez une pièce sur un établi pour la saisir."}
	else:
		var e := regles.en_main()
		r = regles.poser()
		if r.ok:
			_glisser(e)
			_pose_joueur = true
			_ph = 0.0
			_montrer_en_main()
		elif e >= 0:
			son.emit("erreur")
	change.emit(r.msg)


func choisir(k: int) -> void:
	var r := regles.choisir(k)
	if r.ok:
		_montrer_en_main()
		change.emit(r.msg)


func reposer() -> void:
	var r := regles.reposer()
	if r.ok:
		_reposer(r.etape)
		_montrer_en_main()
		son.emit("poser")
	change.emit(r.msg)


func indice() -> void:
	if not premiere or _pose_joueur:
		return
	var r := regles.indice()
	if not r.ok:
		return
	_montrer_en_main()
	_balise.visible = r.balise
	if r.balise:
		var c := centre(regles.courante().pieces[0])
		_balise.position = Vector3(c.x, 1.3, c.z)
	change.emit(r.msg)


func _glisser(e: int) -> void:
	_depart.clear()
	for i: int in regles.etapes[e].pieces:
		supports[i].visible = true
		_depart[i] = supports[i].transform


## Avance le glissement vers la place définitive ; vrai quand la pièce est posée.
func _avancer_pose(k: float) -> bool:
	var u := k * k * (3.0 - 2.0 * k)
	for i: int in _depart:
		supports[i].transform = (_depart[i] as Transform3D).interpolate_with(Transform3D.IDENTITY, u)
	if k < 1.0:
		return false
	for i: int in _depart:
		supports[i].transform = Transform3D.IDENTITY
		_posee[i] = true
	_depart.clear()
	son.emit("poser")
	return true


func _apres_etape() -> void:
	_balise.visible = false
	_cle.visible = false
	if regles.fini():
		_terminer()
	else:
		_montrer_en_main()


# ═══════════ Fin : premier démarrage ═══════════

func _terminer() -> void:
	# le moteur assemblé remplace les pièces : son vilebrequin, ses poulies et son volant tournent
	var neuf := _moteur_fini()
	neuf.position = _m3d.position
	_m3d.visible = false
	_vp.add_child(neuf)
	_m3d = neuf
	_tetes.visible = false
	_fantome.visible = false
	_ingenieur.visible = true
	_cible = Vector3(1.35, 0, -0.35)      # à côté du moteur, sans le cacher
	_ingenieur.pose = "idle"
	premiere = false
	son.emit("fini")


# ═══════════ Images ═══════════

func avancer(dt: float, marche := Vector2.ZERO) -> void:
	_t += dt
	if regles.fini():
		_m3d.poser(_t * TAU * 2.0)
		_m3d.position.y = HAUT_MOTEUR + sin(_t * 60.0) * 0.0008
	elif premiere:
		_joueur(dt, marche)
		return
	else:
		_ph += dt * vitesse
		_travailler()
	_deplacer(dt)
	var a := sin(_t * 0.16) * 0.62
	var r := 2.5 if regles.fini() else 3.1
	var p := Vector3(sin(a) * r, (1.65 if regles.fini() else 1.95) + sin(_t * 0.11) * 0.15, cos(a) * r + 0.25)
	_camera.fov = 40.0
	_camera.look_at_from_position(p, Vector3(_ingenieur.position.x * 0.3, 1.12, _ingenieur.position.z * 0.3))


func _arrive() -> bool:
	return Vector2(_ingenieur.position.x - _cible.x, _ingenieur.position.z - _cible.z).length() < 0.06


func _travailler() -> void:
	var e := regles.etape
	var p0: int = regles.etapes[e].pieces[0]
	match _phase:
		0:
			for i: int in regles.etapes[e].pieces:
				supports[i].visible = true
			var c := centre(p0)
			var d := Vector3(-c.x, 0, -c.z).normalized()
			_cible = Vector3(c.x, 0, c.z) + d * 0.62
			if _arrive():
				_phase = 1
				_ph = 0.0
				_porte = e
				son.emit("saisir")
		1:
			if _ph > 0.35:
				_cible = Vector3(0, 0, 0.93)
				_phase = 2
		2:
			if _arrive():
				_phase = 3
				_ph = 0.0
				_porte = -1
				_glisser(e)
		3:
			if _avancer_pose(clampf(_ph / 0.45, 0.0, 1.0)):
				_phase = 4
				_ph = 0.0
				if int(regles.etapes[e].vis) > 0:
					_creer_vis()
		4:
			while regles.vis_posees < mini(_vis.size(), int(_ph / 0.16)):
				_poser_vis(regles.vis_posees)
				regles.vis_posees += 1
			if _ph > _vis.size() * 0.16 + 0.3:
				_retirer_vis()
				regles.vis_posees = 0
				regles.suivante()
				_phase = 0
				_ph = 0.0
				_apres_etape()
				change.emit("")
	if _porte >= 0:                       # portée devant le torse
		var f := Vector3(sin(_ingenieur.rotation.y), 0, cos(_ingenieur.rotation.y))
		for i: int in regles.etapes[_porte].pieces:
			var voulu := _ingenieur.position + f * 0.36 + Vector3(0, 1.15, 0)
			supports[i].position += (voulu - centre(i)) * 0.35


func _deplacer(dt: float) -> void:
	var d := _cible - _ingenieur.position
	d.y = 0.0
	var bouge := d.length() > 0.005
	_ingenieur.allure = 2.2 * minf(2.0, vitesse) if d.length() > 0.05 else 0.0
	var vers := d
	if bouge:
		_ingenieur.position += d.normalized() * minf(d.length(), ALLURE * vitesse * dt)
		var r := Vector2(_ingenieur.position.x, _ingenieur.position.z)
		if r.length() < 0.88 and r.length() > 0.001:     # il contourne le support
			r = r.normalized() * 0.88
			if d.length() > 1.0:                             # il va juste en face : il passe sur le côté
				r = r.rotated(ALLURE * vitesse * dt / 0.88 * (1.0 if r.cross(Vector2(d.x, d.z)) >= 0.0 else -1.0))
			_ingenieur.position = Vector3(r.x, 0, r.y)
	if d.length() < 0.05:
		vers = -_ingenieur.position
	_ingenieur.rotation.y = lerp_angle(_ingenieur.rotation.y, atan2(vers.x, vers.z), minf(1.0, dt * 9.0))
	_ingenieur.pose = "clavier" if _porte >= 0 or (_phase >= 3 and not regles.fini()) else "idle"
	_ingenieur.bras_tendus = _porte >= 0


func _joueur(dt: float, marche: Vector2) -> void:
	duree += dt
	if marche.length() > 0.05:
		var b := Basis(Vector3.UP, lacet)
		pos += b * Vector3(marche.x * 1.5, 0, marche.y * 1.7) * dt
		pos.x = clampf(pos.x, -1.78, 1.78)
		pos.z = clampf(pos.z, -1.95, 3.4)
		var r := Vector2(pos.x, pos.z)
		if r.length() < 0.76:
			r = (r if r.length() > 0.001 else Vector2(0, 1)).normalized() * 0.76
			pos.x = r.x
			pos.z = r.y
		pos.y = 1.65 + sin(_t * 9.0) * 0.01
		_pas += dt
		if _pas > 0.42:
			_pas = 0.0
			son.emit("pas")
	_camera.fov = 52.0
	_camera.position = pos
	_camera.basis = Basis.from_euler(Vector3(tangage, lacet, 0), EULER_ORDER_YXZ)
	((_fantome.material_override) as StandardMaterial3D).albedo_color.a = 0.2 + 0.12 * sin(_t * 5.0)
	if _pose_joueur:
		_ph += dt
		if _avancer_pose(clampf(_ph / 0.38, 0.0, 1.0)):
			_pose_joueur = false
			var r := regles.en_place()
			if regles.serrage:
				_creer_vis()
				_cle.visible = true
			else:
				_apres_etape()
			change.emit(r.msg)
			if regles.fini():
				return
	# pièce en main, en bas à droite du regard
	var e := regles.en_main()
	if e >= 0 and not _pose_joueur:
		var bb := _boite_etape(e)
		var k := minf(1.0, 0.33 / maxf(bb.size.x, maxf(bb.size.y, bb.size.z)))
		var main := _camera.global_transform * Transform3D(Basis.from_euler(Vector3(0.2, 0.5, 0)).scaled(Vector3.ONE * k), Vector3(0.29, -0.17 + sin(_t * 2.0) * 0.004, -0.82))
		for i: int in regles.etapes[e].pieces:
			supports[i].transform = Transform3D(Basis.IDENTITY, _m3d.position).affine_inverse() * main * Transform3D(Basis.IDENTITY, -bb.get_center())
	if _cle.visible:
		_tour = maxf(0.0, _tour - dt)
		_cle.global_transform = _camera.global_transform * Transform3D(Basis.from_euler(Vector3(0.2, 0.5, -0.5 - sin(_tour / 0.3 * PI) * 0.7)), Vector3(0.26, -0.25, -0.64))
	vise = int(viser(false)[0]) if not regles.serrage else -1
	var pm := viser(true)
	if vise < 0 or float(pm[1]) < float(viser(false)[1]):
		vise = int(pm[0])
	if regles.serrage:
		vise = -1


## Où en est la pièce visée : [nom, explication, état].
func legende() -> Array:
	if vise < 0 or not premiere or (_fantome.visible and _posee[vise]):
		return []
	return [regles.noms[vise], str(_m3d.pieces[vise].desc), "Déjà montée" if _posee[vise] else ("À monter maintenant" if regles.etape_de(vise) == regles.etape else "À monter plus tard")]
