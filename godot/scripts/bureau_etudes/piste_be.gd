class_name PisteBE
extends SubViewportContainer
## Piste d'essai en 3D (js/25-essais-scene.js) : la voiture en conception reste sur place, la route et le décor défilent dessous. Cinq
## décors, quatre points de vue ; au poste de conduite, le capot, la planche de bord et ses compteurs.
##
##   var p := PisteBE.new()     p.preparer(conception, moteur, vehicule)     p.avancer(x, v_kmh, tr_min)

const DECORS := [["campagne", "Campagne"], ["ville", "Ville"], ["circuit", "Circuit"], ["montagne", "Montagne"], ["nuit", "Autoroute de nuit"]]
const VUES := [["cote", "Côté"], ["poursuite", "Poursuite"], ["cockpit", "Poste de conduite"], ["helico", "Hélicoptère"]]
const BANDE := 320.0              ## longueur du décor, répété trois fois
const COULEURS := {
	"campagne": {"haut": Color(0.27, 0.5, 0.82), "bas": Color(0.8, 0.88, 0.95), "route": Color(0.075, 0.08, 0.09), "terrain": Color(0.2, 0.36, 0.1), "bord": Color(0.5, 0.43, 0.29)},
	"ville": {"haut": Color(0.42, 0.55, 0.7), "bas": Color(0.85, 0.89, 0.93), "route": Color(0.06, 0.064, 0.072), "terrain": Color(0.32, 0.33, 0.34), "bord": Color(0.46, 0.46, 0.47)},
	"circuit": {"haut": Color(0.2, 0.46, 0.8), "bas": Color(0.78, 0.88, 0.97), "route": Color(0.05, 0.052, 0.058), "terrain": Color(0.16, 0.36, 0.09), "bord": Color(0.6, 0.05, 0.04)},
	"montagne": {"haut": Color(0.17, 0.4, 0.72), "bas": Color(0.82, 0.9, 0.97), "route": Color(0.08, 0.083, 0.09), "terrain": Color(0.17, 0.28, 0.12), "bord": Color(0.36, 0.34, 0.31)},
	"nuit": {"haut": Color(0.006, 0.011, 0.028), "bas": Color(0.035, 0.05, 0.09), "route": Color(0.035, 0.038, 0.045), "terrain": Color(0.02, 0.03, 0.028), "bord": Color(0.06, 0.065, 0.075)},
}

var decor := "campagne"
var vue := "poursuite"
var S: Dictionary
var E: MoteurBE
var C: VehiculeBE
var _x := 0.0
var _v := 0.0
var _rpm := 0.0
var _v_avant := 0.0
var _assiette := 0.0
var _vp: SubViewport
var _env: Environment
var _ciel: ProceduralSkyMaterial
var _soleil: DirectionalLight3D
var _camera: Camera3D
var _sol: ShaderMaterial
var _voiture: Node3D
var _roues: Array = []
var _bandes: Array[Node3D] = []
var _fond: Node3D
var _capot: MeshInstance3D
var _phares: Array[SpotLight3D] = []
var _planche: Control


func _init() -> void:
	stretch = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_vp = SubViewport.new()
	_vp.own_world_3d = true
	_vp.msaa_3d = Viewport.MSAA_4X
	add_child(_vp)
	_ciel = ProceduralSkyMaterial.new()
	_env = Environment.new()
	_env.background_mode = Environment.BG_SKY
	_env.sky = Sky.new()
	_env.sky.sky_material = _ciel
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	_env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	_env.fog_enabled = true
	_env.fog_mode = Environment.FOG_MODE_DEPTH
	_env.fog_sky_affect = 0.0
	var we := WorldEnvironment.new()
	we.environment = _env
	_vp.add_child(we)
	_soleil = DirectionalLight3D.new()
	_soleil.rotation = Vector3(-0.75, 2.5, 0)
	_soleil.shadow_enabled = true
	_soleil.directional_shadow_max_distance = 70.0
	_vp.add_child(_soleil)
	_camera = Camera3D.new()
	_camera.far = 900.0
	_vp.add_child(_camera)
	var sol := MeshInstance3D.new()
	var plan := PlaneMesh.new()
	plan.size = Vector2(900, 1300)
	sol.mesh = plan
	sol.position.z = 300.0
	_sol = ShaderMaterial.new()
	_sol.shader = preload("res://scripts/bureau_etudes/piste_sol.gdshader")
	sol.material_override = _sol
	_vp.add_child(sol)
	_capot = MeshInstance3D.new()
	var b := SphereMesh.new()
	b.radius = 1.0
	b.height = 2.0
	_capot.mesh = b
	_capot.visible = false
	_vp.add_child(_capot)
	_planche = Control.new()
	_planche.set_anchors_preset(Control.PRESET_FULL_RECT)
	_planche.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_planche.draw.connect(_dessiner_planche)


func _ready() -> void:
	# par-dessus la vue 3D : dans le conteneur, la planche serait étirée comme une vue
	_vp.add_child(_planche)


func preparer(p_S: Dictionary, moteur: MoteurBE, vehicule: VehiculeBE) -> void:
	S = p_S
	E = moteur
	C = vehicule
	_rpm = E.idle
	_voiture = Voiture3dBE.creer(S, true)
	_roues = _voiture.get_meta("roues")
	_vp.add_child(_voiture)
	var B := OutilsBE.t("BODY", S.body)
	for s: float in [-1.0, 1.0]:
		var l := SpotLight3D.new()
		l.position = Vector3(s * 0.62, 0.65, float(B.L) * 0.0005 + 0.05)
		l.rotation = Vector3(-0.06, PI, 0)
		l.spot_range = 70.0
		l.spot_angle = 32.0
		l.light_energy = 14.0
		l.light_color = Color(1.0, 0.93, 0.78)
		_vp.add_child(l)
		_phares.append(l)
	_capot.material_override = MateriauxVoiture.peinture(Color(str(S.paint)))
	choisir_decor(decor)
	choisir_vue(vue)


# ═══════════ Décors ═══════════

func choisir_decor(d: String) -> void:
	decor = d
	var c: Dictionary = COULEURS[d]
	var nuit := d == "nuit"
	_ciel.sky_top_color = c.haut
	_ciel.sky_horizon_color = c.bas
	_ciel.ground_bottom_color = (c.terrain as Color).darkened(0.3)
	_ciel.ground_horizon_color = c.bas
	_ciel.sun_angle_max = 3.0 if nuit else 12.0
	_env.ambient_light_energy = 0.9 if nuit else 0.75
	_env.fog_light_color = c.bas
	_env.fog_light_energy = 0.6 if nuit else 1.0
	_env.fog_depth_begin = 60.0
	_env.fog_depth_end = 1150.0 if d == "montagne" else 850.0
	_env.fog_density = 0.9
	_soleil.light_energy = 0.12 if nuit else 1.35
	_soleil.light_color = Color(0.7, 0.8, 1.0) if nuit else Color(1.0, 0.96, 0.88)
	for k: String in ["route", "terrain", "bord"]:
		_sol.set_shader_parameter(k, c[k])
	_sol.set_shader_parameter("vibreurs", d == "circuit")
	_sol.set_shader_parameter("pas_lampes", 32.0 if nuit else 0.0)
	for l in _phares:
		l.visible = nuit
	for n in _bandes + ([_fond] if _fond else []):
		(n as Node3D).queue_free()
	_bandes.clear()
	var modele := _bande()
	for i in 3:
		var n: Node3D = modele if i == 0 else modele.duplicate()
		_vp.add_child(n)
		_bandes.append(n)
	_fond = _lointain()
	_vp.add_child(_fond)
	_placer()


static func _uni(c: Color, rug := 0.9) -> StandardMaterial3D:
	return Outils3D.materiau(c, rug)


static func _teinte() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.roughness = 0.95
	return m


static func _cube() -> BoxMesh:
	return BoxMesh.new()


static func _tr(pos: Vector3, taille: Vector3, ry := 0.0) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, ry) * Basis.from_scale(taille), pos)


## Une longueur de décor, de z = 0 à BANDE ; tout ce qui la compose est en multimaillages.
func _bande() -> Node3D:
	var n := Node3D.new()
	var r := RandomNumberGenerator.new()
	r.seed = hash(decor)
	var boites: Array = []
	var teintes: Array = []
	var poser := func(pos: Vector3, taille: Vector3, c: Color) -> void:
		boites.append(_tr(pos, taille))
		teintes.append(c)
	match decor:
		"campagne", "montagne":
			var pin := decor == "montagne"
			var troncs := []
			var cimes := []
			var tc := []
			for i in 90 if pin else 60:
				var s := -1.0 if i % 2 == 0 else 1.0
				var d := 5.0 + pow(r.randf(), 1.6) * 60.0
				var p := Vector3(1.75 + s * (4.5 + d), 0, r.randf() * BANDE)
				var h := r.randf_range(0.75, 1.35)
				var vert := Color(0.07, 0.17, 0.09) if pin else Color(0.17, 0.32, 0.08)
				vert = vert.lightened(r.randf() * 0.12).lerp(Color(0.3, 0.33, 0.08), r.randf() * (0.1 if pin else 0.3))
				troncs.append(_tr(p + Vector3(0, 1.3 * h, 0), Vector3(1, 2.6 * h, 1)))
				if pin:
					for k in 3:
						cimes.append(_tr(p + Vector3(0, (2.6 + k * 2.0) * h, 0), Vector3(3.6 - k * 0.95, 3.4, 3.6 - k * 0.95) * h, r.randf() * TAU))
						tc.append(vert.lightened(k * 0.04))
				else:
					for k in 4:
						var o := Vector3(r.randf_range(-1.1, 1.1), r.randf_range(-0.5, 1.1), r.randf_range(-1.1, 1.1)) * h
						cimes.append(_tr(p + Vector3(0, 4.3 * h, 0) + o, Vector3.ONE * r.randf_range(2.6, 4.0) * h, r.randf() * TAU))
						tc.append(vert.lightened(r.randf() * 0.07))
			var tronc := CylinderMesh.new()
			tronc.top_radius = 0.13
			tronc.bottom_radius = 0.2
			tronc.height = 1.0
			tronc.radial_segments = 7
			tronc.rings = 1
			Outils3D.multimesh(n, tronc, troncs, _uni(Color(0.16, 0.11, 0.07)))
			var cime: PrimitiveMesh
			if pin:
				var cone := CylinderMesh.new()
				cone.top_radius = 0.0
				cone.bottom_radius = 0.5
				cone.height = 1.0
				cone.radial_segments = 9
				cone.rings = 1
				cime = cone
			else:
				var boule := SphereMesh.new()
				boule.radial_segments = 9
				boule.rings = 5
				cime = boule
			Outils3D.multimesh(n, cime, cimes, _teinte(), tc)
			for i in int(BANDE / 20.0):                # balises blanches à bande rouge
				for x: float in [-3.1, 6.6]:
					poser.call(Vector3(x, 0.5, i * 20.0), Vector3(0.11, 1.0, 0.11), Color(0.85, 0.85, 0.82))
					poser.call(Vector3(x, 0.86, i * 20.0), Vector3(0.12, 0.12, 0.12), Color(0.6, 0.05, 0.03))
			if pin:
				_glissiere(poser)
				for i in 26:
					var t := r.randf_range(0.6, 2.4)
					poser.call(Vector3(7.8 + r.randf() * 16.0, t * 0.2, r.randf() * BANDE), Vector3(t * 1.3, t, t), Color(0.33, 0.32, 0.31).lightened(r.randf() * 0.12))
			else:
				for i in int(BANDE / 4.0):              # clôture d'un pré
					poser.call(Vector3(9.6, 0.55, i * 4.0), Vector3(0.1, 1.1, 0.1), Color(0.3, 0.22, 0.14))
				for y: float in [0.45, 0.9]:
					poser.call(Vector3(9.6, y, BANDE * 0.5), Vector3(0.04, 0.09, BANDE), Color(0.36, 0.27, 0.18))
		"ville":
			var im := []
			var ti := []
			for s: float in [-1.0, 1.0]:
				var z := 0.0
				while z < BANDE - 9.0:
					var l := minf(r.randf_range(11.0, 22.0), BANDE - z)
					var h := 3.1 * r.randi_range(3, 8) + 0.6
					var p := r.randf_range(10.0, 14.0)
					im.append(_tr(Vector3(1.75 + s * (8.3 + p * 0.5), h * 0.5, z + l * 0.5), Vector3(p, h, l - 0.4)))
					ti.append(([Color(0.33, 0.27, 0.19), Color(0.22, 0.09, 0.055), Color(0.25, 0.26, 0.27), Color(0.38, 0.33, 0.25), Color(0.15, 0.165, 0.19)] as Array)[r.randi() % 5])
					z += l
				poser.call(Vector3(1.75 + s * 6.3, 0.08, BANDE * 0.5), Vector3(4.0, 0.16, BANDE), Color(0.19, 0.19, 0.19))
			var f := ShaderMaterial.new()
			f.shader = preload("res://scripts/bureau_etudes/piste_facade.gdshader")
			Outils3D.multimesh(n, _cube(), im, f, ti)
			_lampadaires(n, poser, 25.0, false)
		"circuit":
			_glissiere(poser)
			for i in 4:                             # tribunes, tous les 80 m, en gradins occupés
				var z := i * 80.0 + 30.0
				for g in 6:
					poser.call(Vector3(-10.0 - g * 1.5, 0.5 + g * 0.5, z), Vector3(1.5, 1.0 + g, 34.0), Color(0.27, 0.28, 0.3))
					for k in 34:
						if r.randf() < 0.72:
							poser.call(Vector3(-10.0 - g * 1.5, 1.4 + g, z - 16.5 + k), Vector3(0.4, 0.8, 0.5), Color.from_hsv(r.randf(), r.randf_range(0.3, 0.85), r.randf_range(0.12, 0.6)))
				poser.call(Vector3(-15.0, 11.0, z), Vector3(12.0, 0.25, 36.0), Color(0.55, 0.1, 0.07))
				for s: float in [-16.0, 0.0, 16.0]:
					poser.call(Vector3(-20.0, 5.5, z + s), Vector3(0.3, 11.0, 0.3), Color(0.4, 0.42, 0.45))
			for i in 16:                            # panneaux de couleur, sans aucune marque
				poser.call(Vector3(-5.0, 0.6, i * 20.0 + 5.0), Vector3(0.12, 1.1, 9.0), Color.from_hsv(fmod(i * 0.29, 1.0), 0.85, 0.3))
			for i in 60:
				poser.call(Vector3(10.6, 0.35, i * 1.0 + 200.0), Vector3(0.8, 0.7, 0.9), Color(0.03, 0.03, 0.035) if i % 6 else Color(0.8, 0.8, 0.8))
		"nuit":
			_glissiere(poser)
			_lampadaires(n, poser, 32.0, true)
			for i in 40:
				var h := r.randf_range(4.0, 9.0)
				poser.call(Vector3(1.75 + (-1.0 if i % 2 else 1.0) * r.randf_range(14.0, 45.0), h * 0.5, r.randf() * BANDE), Vector3(r.randf_range(4.0, 9.0), h, 6.0), Color(0.02, 0.035, 0.03))
	Outils3D.multimesh(n, _cube(), boites, _teinte(), teintes)
	return n


## Glissières de sécurité : lisse continue sur poteaux.
func _glissiere(poser: Callable) -> void:
	for x: float in [-3.6, 7.1]:
		for y: float in [0.5, 0.68]:
			poser.call(Vector3(x, y, BANDE * 0.5), Vector3(0.08, 0.12, BANDE), Color(0.3, 0.315, 0.335))
		for i in int(BANDE / 4.0):
			poser.call(Vector3(x - signf(x) * -0.1, 0.35, i * 4.0), Vector3(0.1, 0.7, 0.12), Color(0.2, 0.21, 0.23))


func _lampadaires(n: Node3D, poser: Callable, pas: float, allumes: bool) -> void:
	var tetes := []
	for i in int(BANDE / pas):
		var z := i * pas
		poser.call(Vector3(-4.2, 3.6, z), Vector3(0.13, 7.2, 0.13), Color(0.2, 0.21, 0.23))
		poser.call(Vector3(-3.3, 7.2, z), Vector3(1.9, 0.09, 0.09), Color(0.2, 0.21, 0.23))
		tetes.append(_tr(Vector3(-2.6, 7.12, z), Vector3(0.8, 0.12, 0.3)))
	var m: StandardMaterial3D = _uni(Color(0.85, 0.85, 0.8), 0.4).duplicate()   # copie : l'original est partagé avec la ville
	if allumes:
		m.emission_enabled = true
		m.emission = Color(1.0, 0.72, 0.36)
		m.emission_energy_multiplier = 5.0
	Outils3D.multimesh(n, _cube(), tetes, m)


## Horizon immobile : collines, sommets enneigés ou toits de la ville, fondus dans la brume.
func _lointain() -> Node3D:
	var n := Node3D.new()
	var r := RandomNumberGenerator.new()
	r.seed = hash(decor) + 1
	var l := []
	var t := []
	var neige := []
	for i in 46:
		var a := i * TAU / 46.0
		var d := r.randf_range(380.0, 470.0)
		var p := Vector3(sin(a) * d, 0, cos(a) * d)
		match decor:
			"montagne":
				var h := r.randf_range(90.0, 210.0)
				l.append(_tr(p + Vector3(0, h * 0.5 - 6.0, 0), Vector3(h * 1.7, h, h * 1.7), r.randf() * TAU))
				t.append(Color(0.085, 0.1, 0.125).lightened(r.randf() * 0.08))
				neige.append(_tr(p + Vector3(0, h * 0.86 - 6.0, 0), Vector3(h * 0.485, h * 0.285, h * 0.485), r.randf() * TAU))
			"ville", "nuit":
				var h := r.randf_range(25.0, 95.0)
				l.append(_tr(p + Vector3(0, h * 0.5, 0), Vector3(r.randf_range(24.0, 46.0), h, r.randf_range(24.0, 46.0)), a))
				t.append(Color(0.2, 0.23, 0.27) if decor == "ville" else Color(0.012, 0.016, 0.026))
			_:
				var h := r.randf_range(12.0, 34.0)
				l.append(_tr(p, Vector3(r.randf_range(260.0, 420.0), h * 2.0, 170.0), a))
				t.append(Color(0.08, 0.16, 0.05).lerp(Color(0.12, 0.17, 0.2), r.randf() * 0.6))
	var m: Mesh = BoxMesh.new()
	var mat: Material = _teinte()
	if decor == "montagne":
		var c := CylinderMesh.new()
		c.top_radius = 0.0
		c.bottom_radius = 0.5
		c.height = 1.0
		c.radial_segments = 7
		c.rings = 1
		m = c
		Outils3D.multimesh(n, c, neige, _uni(Color(0.85, 0.89, 0.95)))
	elif decor == "campagne" or decor == "circuit":
		m = SphereMesh.new()
	else:
		var f := ShaderMaterial.new()
		f.shader = preload("res://scripts/bureau_etudes/piste_facade.gdshader")
		f.set_shader_parameter("nuit", 1.0 if decor == "nuit" else 0.0)
		mat = f
	Outils3D.multimesh(n, m, l, mat, t)
	return n


# ═══════════ Points de vue ═══════════

func choisir_vue(v: String) -> void:
	vue = v
	var B := OutilsBE.t("BODY", S.body)
	var L := float(B.L) * 0.001             # longueur et hauteur en mètres
	var H := (float(B.H) + float(S.gc) - float(B.gc0)) * 0.001
	var bord := v == "cockpit"
	_voiture.visible = not bord
	_capot.visible = bord
	_planche.visible = bord
	_camera.near = 0.1
	match v:
		"cote":
			_camera.fov = 40.0                     # du bord opposé de la route, devant la glissière
			_camera.look_at_from_position(Vector3(6.4, 1.3, 0.5), Vector3(0, H * 0.62, 0.3))
		"poursuite":
			_camera.fov = 52.0
			_camera.look_at_from_position(Vector3(0.0, H + 0.95, -L * 0.5 - 4.2), Vector3(0, H * 0.55, 4.0))
		"cockpit":
			_camera.fov = 62.0
			_camera.look_at_from_position(Vector3(0.0, H * 0.82, 0.0), Vector3(0, H * 0.82 - 0.75, 9.0))
			_capot.position = Vector3(0, H * 0.82 - 0.72, 0.9)
			_capot.scale = Vector3(float(B.W) * 0.00052, 0.34, maxf(1.0, float(B.FO) * 0.001 + 0.9))
		"helico":
			_camera.fov = 45.0
			_camera.look_at_from_position(Vector3(5.0, 15.0, -11.0), Vector3(0.6, 0, 4.5))
	_planche.queue_redraw()


func avancer(x: float, v: float, rpm: float, dt := 0.0) -> void:
	_x = x
	_rpm = rpm
	if dt > 0.0:                      # la caisse se cabre en accélérant, plonge en ralentissant
		_assiette = lerpf(_assiette, clampf((v - _v_avant) / dt / 3.6 * -0.0035, -0.022, 0.022), minf(1.0, dt * 6.0))
		_v_avant = v
	_v = v
	_placer()


func _placer() -> void:
	_sol.set_shader_parameter("avance", fmod(_x, 9600.0))
	for i in _bandes.size():
		_bandes[i].position.z = (i - 1) * BANDE - fmod(_x, BANDE)
	for n: Node3D in _roues:
		n.rotation.x = fmod(_x / C.r, TAU)
	if _voiture:
		(_voiture.get_child(0) as Node3D).rotation.z = _assiette
	if _planche.visible:
		_planche.queue_redraw()


## Planche de bord : compte-tours, compteur de vitesse et volant.
func _dessiner_planche() -> void:
	var t := _planche.size
	var y0 := t.y * 0.74
	var pts := PackedVector2Array()
	for i in 25:
		var u := i / 24.0
		pts.append(Vector2(u * t.x, y0 + t.y * 0.05 - sin(u * PI) * t.y * 0.045))
	pts.append(t)
	pts.append(Vector2(0, t.y))
	_planche.draw_colored_polygon(pts, Color(0.05, 0.055, 0.066))
	_planche.draw_polyline(pts.slice(0, 25), Color(0.2, 0.21, 0.24), 2.0, true)
	var r := minf(t.y * 0.115, t.x * 0.09)
	var cy := y0 + t.y * 0.03 + r + 4.0
	var haut := ceilf(E.limiter / 1000.0) * 1000.0
	_cadran(Vector2(t.x * 0.5 - r * 1.12, cy), r, _rpm, haut, OutilsBE.nombre(_rpm, -2), "tr/min", E.limiter / haut)
	_cadran(Vector2(t.x * 0.5 + r * 1.12, cy), r, _v, maxf(160.0, ceilf(C.vmax / 40.0) * 40.0), OutilsBE.nombre(_v), "km/h", 2.0)
	var e := maxf(9.0, r * 0.24)
	_planche.draw_arc(Vector2(t.x * 0.5, t.y + r * 2.2), r * 3.25, PI * 1.12, PI * 1.88, 48, Color(0.09, 0.095, 0.11), e, true)
	_planche.draw_arc(Vector2(t.x * 0.5, t.y + r * 2.2), r * 3.25 + e * 0.25, PI * 1.12, PI * 1.88, 48, Color(0.2, 0.21, 0.23), e * 0.2, true)


func _cadran(c: Vector2, r: float, val: float, maxi_: float, texte: String, unite: String, rouge: float) -> void:
	_planche.draw_circle(c, r, Color(0.02, 0.022, 0.028), true, -1.0, true)
	_planche.draw_arc(c, r, 0, TAU, 48, Color(0.24, 0.26, 0.3), 2.0, true)
	for i in 11:
		var d := Vector2.from_angle(PI * 0.75 + PI * 1.5 * i / 10.0)
		_planche.draw_line(c + d * r * 0.78, c + d * r * 0.9, Color(0.9, 0.3, 0.24) if i / 10.0 > rouge else Color(0.82, 0.85, 0.88), 1.0 if i % 2 else 2.0, true)
	var police := ThemeDB.fallback_font
	_planche.draw_string(police, c + Vector2(-r, r * 0.5), texte, HORIZONTAL_ALIGNMENT_CENTER, r * 2.0, int(r * 0.3), Color.WHITE)
	_planche.draw_string(police, c + Vector2(-r, r * 0.76), unite, HORIZONTAL_ALIGNMENT_CENTER, r * 2.0, int(r * 0.2), Color(1, 1, 1, 0.65))
	_planche.draw_line(c, c + Vector2.from_angle(PI * 0.75 + PI * 1.5 * clampf(val / maxi_, 0.0, 1.0)) * r * 0.82, Color(1.0, 0.48, 0.1), 2.5, true)
