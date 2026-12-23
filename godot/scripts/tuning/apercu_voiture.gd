class_name ApercuVoiture
extends SubViewportContainer
## Aperçu 3D d'une voiture personnalisée dans un panneau (js/58 makeViewer) : monde à part (sol, soleil, fond), caméra en
## orbite (glisser pour tourner, molette pour zoomer, boutons de vues). La voiture du joueur n'est pas touchée.

const VUES := {"3/4": [0.75, 0.24, 1.5], "Avant": [0.0, 0.14, 1.45], "Arrière": [PI - 0.35, 0.24, 1.5], "Côté": [PI * 0.5, 0.08, 1.5],
	"Roue": [PI * 0.5 - 0.4, 0.1, 0.62], "Dessus": [0.5, 1.2, 1.7]}

var carrosserie: Carrosserie
var vue: SubViewport
var _camera: Camera3D
var _but := Vector3(0.75, 0.24, 1.5)      ## azimut, élévation, distance (× longueur)
var _pos := Vector3(0.75, 0.24, 1.5)
var _cible := Vector3(0, 0.55, 0)
var _cible_but := Vector3(0, 0.55, 0)
var _glisse := false


static func creer(modele: String, teinte: Color) -> ApercuVoiture:
	var a := ApercuVoiture.new()
	a._construire(modele, teinte)
	return a


func _construire(modele: String, teinte: Color) -> void:
	stretch = true
	custom_minimum_size = Vector2(440, 245)
	tooltip_text = "Glisser ou stick droit pour tourner · molette pour zoomer"
	vue = SubViewport.new()
	vue.own_world_3d = true
	vue.msaa_3d = Viewport.MSAA_4X
	vue.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	add_child(vue)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.075, 0.12, 0.19)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.72, 0.8, 0.92)
	env.ambient_light_energy = 0.3
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var we := WorldEnvironment.new()
	we.environment = env
	vue.add_child(we)
	var soleil := DirectionalLight3D.new()
	soleil.rotation_degrees = Vector3(-48, 38, 0)
	soleil.light_energy = 0.8
	soleil.shadow_enabled = true
	soleil.directional_shadow_max_distance = 20.0
	vue.add_child(soleil)
	var contre := DirectionalLight3D.new()
	contre.rotation_degrees = Vector3(-25, -140, 0)
	contre.light_energy = 0.2
	contre.light_color = Color(0.75, 0.85, 1.0)
	vue.add_child(contre)
	var disque := CylinderMesh.new()
	disque.top_radius = 3.6
	disque.bottom_radius = 3.7
	disque.height = 0.08
	disque.radial_segments = 64
	var sol := MeshInstance3D.new()
	sol.mesh = disque
	sol.position.y = -0.04
	sol.material_override = MateriauxVoiture.uni(Color(0.16, 0.175, 0.2), 0.9)
	vue.add_child(sol)
	carrosserie = Carrosserie.new()
	vue.add_child(carrosserie)
	carrosserie.construire_modele(modele, teinte)
	_camera = Camera3D.new()
	_camera.fov = 32.0
	vue.add_child(_camera)
	_placer()


func montrer(cfg: Dictionary) -> void:
	RenduTuning.appliquer(carrosserie, cfg)


func regarder(nom: String) -> void:
	var v: Array = VUES.get(nom, VUES["3/4"])
	_but = Vector3(v[0], v[1], v[2])
	_cible_but = carrosserie.ancre("hubFL") if nom == "Roue" else Vector3(0, 0.55, 0)


func _process(delta: float) -> void:
	var tour := Reglages.axe(JOY_AXIS_RIGHT_X)      # manette : le stick droit tourne autour de la voiture
	if absf(tour) > 0.2 and is_visible_in_tree():
		_but.x += tour * 2.2 * delta
	var k := 1.0 - exp(-7.0 * delta)
	_pos = _pos.lerp(_but, k)
	_cible = _cible.lerp(_cible_but, k)
	_placer()


func _placer() -> void:
	var d := _pos.z * carrosserie.L
	_camera.position = _cible + Vector3(sin(_pos.x) * cos(_pos.y), sin(_pos.y), cos(_pos.x) * cos(_pos.y)) * d
	_camera.look_at_from_position(_camera.position, _cible)


func _gui_input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton:
		var b := ev as InputEventMouseButton
		if b.button_index == MOUSE_BUTTON_LEFT:
			_glisse = b.pressed
		elif b.pressed and b.button_index == MOUSE_BUTTON_WHEEL_UP:
			_but.z = maxf(0.5, _but.z * 0.9)
		elif b.pressed and b.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_but.z = minf(2.4, _but.z * 1.1)
		else:
			return
		accept_event()
	elif ev is InputEventMouseMotion and _glisse:
		var m := (ev as InputEventMouseMotion).relative
		_but.x -= m.x * 0.009
		_but.y = clampf(_but.y + m.y * 0.006, 0.02, 1.35)
		accept_event()
