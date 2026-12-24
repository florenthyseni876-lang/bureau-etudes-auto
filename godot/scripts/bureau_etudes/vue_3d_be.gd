class_name Vue3dBE
extends SubViewportContainer
## La voiture en conception sur un plateau, ou son moteur (`montrer_moteur`), en 3D : elle tourne lentement ; souris ou stick droit pour la faire pivoter, molette pour
## s'approcher. Le modèle n'est refait que si l'aspect a changé.

const CLES := ["body", "style", "paint", "gc", "rim", "tireW", "profile", "bumper", "lights", "mirrors", "wing", "splitter", "rimType", "brakeF", "brakeR", "brakeFd", "brakeRd"]
## Angles de vue (js/24 CVIEWS). Hors « 3d », la caméra est droite, sans perspective, et les cotes sont portées sur le dessin.
const ANGLES := {"3d": "3D", "profil": "Profil", "face": "Face", "arriere": "Arrière", "dessus": "Dessus"}
const JAUNE := Color(1.0, 0.722, 0.0)
const MARGE := Vector2(64, 40)    ## place des cotes autour de la voiture, en pixels
const CLES_MOTEUR := ["config", "vAngle", "bore", "stroke", "blockMat", "headMat", "valvetrain", "timing", "turboType", "sump", "liner", "intake", "scType", "fuelSys", "fuel", "aspiration", "turboStage", "turboBearing", "intercooler", "manifold", "cat", "internals", "vvt", "oilFill", "boost"]

var _vue: SubViewport
var _camera: Camera3D
var _plateau: Node3D
var _modele: Node3D
var _signature := ""
signal moteur_pret(m: Moteur3dBE)  ## moteur demandé « en fond » : il est posé

var _tache := -1                  ## voiture ou moteur en cours de fabrication dans un autre fil
var _fabrique := {}               ## {n: Node3D} rempli par ce fil
var _voulu := Callable()          ## ce qu'il faudra fabriquer ensuite : demandé entre-temps
var _angle := -0.75
var _haut := 0.2
var _zoom := 1.5
var _attente := 0.0
var _sol: MeshInstance3D
var _ciel: Environment
var _soleil: DirectionalLight3D
var _projecteur: SpotLight3D
var _recul := 13.0                ## distance de la caméra au zoom 1
var _hauteur := 0.62              ## point visé
var vue := "3d"                   ## clé d'ANGLES
var repere := ""                  ## élément repéré (clé de Voiture3dBE.ELEMENTS), ou rien
var _cotes: Control


func _init() -> void:
	stretch = true
	_vue = SubViewport.new()
	_vue.own_world_3d = true
	_vue.msaa_3d = Viewport.MSAA_4X
	_vue.transparent_bg = false
	add_child(_vue)
	var ciel := ProceduralSkyMaterial.new()
	ciel.sky_top_color = Color(0.62, 0.68, 0.76)
	ciel.sky_horizon_color = Color(0.95, 0.96, 0.98)
	ciel.ground_bottom_color = Color(0.12, 0.13, 0.15)
	ciel.ground_horizon_color = Color(0.5, 0.52, 0.55)
	ciel.sun_angle_max = 0.0
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.13, 0.145, 0.17)
	env.sky = Sky.new()
	env.sky.sky_material = ciel
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.ambient_light_energy = 0.7
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var we := WorldEnvironment.new()
	we.environment = env
	_vue.add_child(we)
	_ciel = env
	var soleil := DirectionalLight3D.new()
	_soleil = soleil
	soleil.rotation = Vector3(-0.95, 0.6, 0)
	soleil.light_energy = 1.3
	soleil.shadow_enabled = true
	soleil.directional_shadow_max_distance = 20.0
	_vue.add_child(soleil)
	_camera = Camera3D.new()
	_camera.fov = 28.0
	_camera.near = 1.0
	_camera.far = 60.0
	_vue.add_child(_camera)
	_plateau = Node3D.new()
	_vue.add_child(_plateau)
	var sol := MeshInstance3D.new()
	var disque := CylinderMesh.new()
	disque.top_radius = 3.4
	disque.bottom_radius = 3.4
	disque.height = 0.06
	disque.radial_segments = 64
	sol.mesh = disque
	sol.position.y = -0.03
	sol.material_override = MateriauxVoiture.uni(Color(0.24, 0.26, 0.3), 0.45, 0.1)
	_plateau.add_child(sol)
	_sol = sol
	_cotes = Control.new()
	_cotes.name = "Cotes"
	_cotes.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cotes.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_cotes.draw.connect(_dessiner_cotes)
	_cotes.visible = false
	add_child(_cotes)


## Vue de profil, de face, d'arrière ou de dessus avec ses cotes en millimètres, ou 3D libre.
func choisir_vue(v: String) -> void:
	vue = v
	_cotes.visible = v != "3d"
	_cotes.queue_redraw()


## Met un élément en jaune (« » : aucun) et, en 3D, tourne la voiture du côté où il se voit. Faux si cette voiture ne l'a pas.
func reperer(k: String) -> bool:
	repere = k
	var l := elements()
	for x: String in l:
		(l[x] as MeshInstance3D).material_override = _jaune() if x == k else null
	if k in ["phares", "calandre"]:
		_angle = 0.55
	elif k in ["feux", "echap"]:
		_angle = PI - 0.55
	if k != "":
		_attente = 3.0
	return l.has(k)


## Éléments de la voiture montrée : clé → maillage.
func elements() -> Dictionary:
	return _modele.get_meta("elements", {}) if _modele else {}


static func _jaune() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = JAUNE
	m.roughness = 0.4
	m.emission_enabled = true
	m.emission = Color(1.0, 0.58, 0.0)
	m.emission_energy_multiplier = 0.45
	return m


## Cotes de la vue droite en cours : [texte, départ, arrivée, sens où écarter le trait], en mètres.
func cotes() -> Array:
	if _modele == null or not _modele.has_meta("cotes"):
		return []
	var c: Dictionary = _modele.get_meta("cotes")
	var mm := func(nom: String, v: float) -> String: return "%s %s" % [nom, OutilsBE.nombre(roundf(v * 1000.0), 0)]
	var av := float(c.L) * 0.5
	var w := float(c.W) * 0.5
	var ess := av - float(c.FO)
	match vue:
		"profil":
			return [[mm.call("Longueur", c.L), Vector3(0, 0, av), Vector3(0, 0, -av), Vector2(0, 2)], [mm.call("Empattement", c.WB), Vector3(0, 0, ess), Vector3(0, 0, ess - float(c.WB)), Vector2(0, 1)],
				[mm.call("Hauteur", c.H), Vector3(0, 0, -av), Vector3(0, c.H, -av), Vector2(1, 0)], [mm.call("Garde au sol", c.gc), Vector3(0, 0, av), Vector3(0, c.gc, av), Vector2(-1, 0)]]
		"face", "arriere":
			var s := 1.0 if vue == "face" else -1.0
			return [[mm.call("Largeur", c.W), Vector3(-w * s, 0, 0), Vector3(w * s, 0, 0), Vector2(0, 2)], [mm.call("Voie", c.voie), Vector3(-float(c.voie) * 0.5 * s, 0, 0), Vector3(float(c.voie) * 0.5 * s, 0, 0), Vector2(0, 1)],
				[mm.call("Hauteur", c.H), Vector3(w * s, 0, 0), Vector3(w * s, c.H, 0), Vector2(1, 0)]]
		"dessus":
			return [[mm.call("Longueur", c.L), Vector3(w, 0, av), Vector3(w, 0, -av), Vector2(0, 1)], [mm.call("Largeur", c.W), Vector3(w, 0, -av), Vector3(-w, 0, -av), Vector2(1, 0)]]
	return []


func _dessiner_cotes() -> void:
	var police := get_theme_default_font()
	for x: Array in cotes():
		var a := _camera.unproject_position(x[1])
		var b := _camera.unproject_position(x[2])
		var sens: Vector2 = x[3]
		var e := sens.sign() * (14.0 + 21.0 * (sens.length() - 1.0))
		var t := sens.sign() * 5.0
		for q: Array in [[a + sens.sign() * 3.0, a + e + t], [b + sens.sign() * 3.0, b + e + t], [a + e, b + e]]:
			_cotes.draw_line(q[0], q[1], Color(0.75, 0.82, 0.9), 1.0, true)
		var l := police.get_string_size(x[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
		var m := (a + b) * 0.5 + e
		if sens.x == 0.0:
			_cotes.draw_string(police, m + Vector2(-l * 0.5, 16), x[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color.WHITE)
		else:                       # le long du trait, vers le haut
			var p := Vector2(m.x + (17.0 if sens.x > 0.0 else -6.0), clampf(minf(m.y + l * 0.5, a.y), l + 4.0, maxf(l + 4.0, size.y - 4.0)))
			_cotes.draw_set_transform(p, -PI * 0.5)
			_cotes.draw_string(police, Vector2.ZERO, x[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color.WHITE)
			_cotes.draw_set_transform(Vector2.ZERO)


## Caméra sans perspective, cadrée pour que la voiture et ses cotes tiennent.
func _cadrer_droit() -> void:
	if _modele == null or not _modele.has_meta("cotes") or size.x < 1.0 or size.y < 1.0:
		return
	var c: Dictionary = _modele.get_meta("cotes")
	var dessus := vue == "dessus"
	var large := float(c.W) + 0.3 if vue in ["face", "arriere"] else float(c.L) + 0.1
	var haut := float(c.W) + 0.3 if dessus else float(c.H) + 0.1
	var echelle := minf((size.x - 2.0 * MARGE.x) / large, (size.y - (1.0 if dessus else 1.4) * MARGE.y - 10.0) / haut)      # pixels par mètre
	_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	_camera.size = size.y / maxf(echelle, 1.0)
	var bas := (0.35 if dessus else 0.6) * MARGE.y / maxf(echelle, 1.0)
	if dessus:
		_camera.look_at_from_position(Vector3(bas, 12, 0), Vector3(bas, 0, 0), Vector3.LEFT)
		return
	var d: Vector3 = {"profil": Vector3.RIGHT, "face": Vector3.BACK, "arriere": Vector3.FORWARD}[vue]
	var p := Vector3(0, float(c.H) * 0.5 - bas, 0)
	_camera.look_at_from_position(p + d * 12.0, p)


## Présentation d'un modèle : pénombre et projecteur, réglés par `eclairer` (0 à 1).
func scene_de_nuit() -> void:
	_ciel.background_color = Color(0.015, 0.018, 0.026)
	_projecteur = SpotLight3D.new()
	_projecteur.position = Vector3(1.5, 6.5, 3.0)
	_projecteur.spot_range = 14.0
	_projecteur.spot_angle = 38.0
	_projecteur.shadow_enabled = true
	_vue.add_child(_projecteur)
	_projecteur.look_at_from_position(_projecteur.position, Vector3.ZERO)
	_haut = 0.12
	_hauteur = 0.35
	eclairer(0.0)


func eclairer(k: float) -> void:
	_ciel.ambient_light_energy = 0.55 * k
	_soleil.light_energy = 0.35 * k
	_projecteur.light_energy = 9.0 * k


func montrer(s: Dictionary) -> void:
	var sig := "|".join(CLES.map(func(k: String) -> String: return str(s.get(k))))
	if sig == _signature:
		return
	_signature = sig
	if Panneau.immediat or DisplayServer.get_name() == "headless":      # sans écran : pas de maillage créé hors du fil principal
		_poser(Voiture3dBE.creer(s, false, true))
		return
	# une centaine de millisecondes : dans un autre fil, la voiture d'avant reste à l'écran jusque-là
	MateriauxVoiture.peinture(Color(str(s.paint)))      # créée ici : ses réglages globaux se déclarent sur le fil principal
	_demander(Voiture3dBE.creer.bind(s.duplicate(true), false, true))


func _demander(fabrique: Callable) -> void:
	_voulu = fabrique
	if _tache < 0:
		_fabriquer()


func _fabriquer() -> void:
	var fabrique := _voulu
	var f := {}
	_voulu = Callable()
	_fabrique = f
	_tache = WorkerThreadPool.add_task(func() -> void: f["n"] = fabrique.call(), true, "Voiture ou moteur conçu")


func _recevoir() -> void:
	WorkerThreadPool.wait_for_task_completion(_tache)
	_tache = -1
	if not _voulu.is_valid():
		_poser(_fabrique.n)
		if _modele is Moteur3dBE:
			moteur_pret.emit(_modele)
	else:
		(_fabrique.n as Node3D).free()           # déjà dépassée
		_fabriquer()


func _exit_tree() -> void:
	if _tache >= 0:
		WorkerThreadPool.wait_for_task_completion(_tache)
		_tache = -1
		(_fabrique.n as Node3D).free()


func _poser(n: Node3D) -> void:
	if _modele:
		_modele.queue_free()
	_modele = n
	_plateau.add_child(n)
	if n is Moteur3dBE:
		_sol.visible = false
		_recul = (n as Moteur3dBE).rayon * 4.8
		_hauteur = 0.0
		_camera.near = 0.05
		return
	if repere != "":
		if elements().has(repere):
			(elements()[repere] as MeshInstance3D).material_override = _jaune()
	_cotes.queue_redraw()


## Montre le moteur ; refait seulement si une cote ou une pièce a changé.
## Le fil lit `moteur` sans le copier : un MoteurBE est figé dès sa création (ses champs ne changent que dans `_init`, un réglage en crée
## un autre) ; seuls ses réglages `S`, partagés avec l'écran, sont copiés.
## `en_fond` : fabriqué dans un autre fil (environ un dixième de seconde), le moteur d'avant reste à l'écran jusque-là, puis `moteur_pret`.
func montrer_moteur(moteur: MoteurBE, en_fond := false) -> Moteur3dBE:
	var sig := "moteur|" + "|".join(CLES_MOTEUR.map(func(k: String) -> String: return str(moteur.S.get(k))))
	if sig != _signature:
		_signature = sig
		if en_fond and not Panneau.immediat and DisplayServer.get_name() != "headless":
			_demander(Moteur3dBE.creer.bind(moteur, moteur.S.duplicate(true)))
		else:
			_poser(Moteur3dBE.creer(moteur))
	return _modele as Moteur3dBE


func _process(delta: float) -> void:
	if _tache >= 0 and WorkerThreadPool.is_task_completed(_tache):
		_recevoir()
	if not is_visible_in_tree():
		return
	if vue != "3d":
		_cadrer_droit()
		_cotes.queue_redraw()
		return
	_camera.projection = Camera3D.PROJECTION_PERSPECTIVE
	var j := Vector2(Reglages.axe(JOY_AXIS_RIGHT_X), Reglages.axe(JOY_AXIS_RIGHT_Y))
	if j.length() > 0.2:
		_angle -= j.x * delta * 2.2
		_haut = clampf(_haut + j.y * delta * 1.2, 0.02, 1.2)
		_attente = 3.0
	_attente -= delta
	if _attente <= 0.0:
		_angle += delta * 0.25
	if _modele is Moteur3dBE:             # l'écorché est plus petit : la caméra s'approche en douceur
		_recul = lerpf(_recul, (_modele as Moteur3dBE).rayon * 4.8, minf(1.0, delta * 6.0))
	var d := _recul / _zoom
	_camera.position = Vector3(sin(_angle) * cos(_haut), sin(_haut), cos(_angle) * cos(_haut)) * d + Vector3(0, _hauteur, 0)
	_camera.look_at(Vector3(0, _hauteur, 0))


func _gui_input(ev: InputEvent) -> void:
	if vue != "3d":
		return
	if ev is InputEventMouseMotion and (ev as InputEventMouseMotion).button_mask & MOUSE_BUTTON_MASK_LEFT:
		_angle -= (ev as InputEventMouseMotion).relative.x * 0.009
		_haut = clampf(_haut + (ev as InputEventMouseMotion).relative.y * 0.006, 0.02, 1.2)
		_attente = 3.0
	elif ev is InputEventMouseButton and (ev as InputEventMouseButton).pressed:
		var b := (ev as InputEventMouseButton).button_index
		if b == MOUSE_BUTTON_WHEEL_UP or b == MOUSE_BUTTON_WHEEL_DOWN:
			_zoom = clampf(_zoom * (1.1 if b == MOUSE_BUTTON_WHEEL_UP else 0.9), 0.9, 2.6)
			accept_event()
