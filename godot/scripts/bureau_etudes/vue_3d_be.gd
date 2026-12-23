class_name Vue3dBE
extends SubViewportContainer
## La voiture en conception sur un plateau, en 3D : elle tourne lentement ; souris ou stick droit pour la faire pivoter, molette pour
## s'approcher. Le modèle n'est refait que si l'aspect a changé.

const CLES := ["body", "style", "paint", "gc", "rim", "tireW", "profile", "bumper", "lights", "mirrors", "wing", "splitter", "rimType", "brakeF", "brakeR", "brakeFd", "brakeRd"]

var _vue: SubViewport
var _camera: Camera3D
var _plateau: Node3D
var _modele: Node3D
var _signature := ""
var _angle := -0.75
var _haut := 0.2
var _zoom := 1.5
var _attente := 0.0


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
	var soleil := DirectionalLight3D.new()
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


func montrer(s: Dictionary) -> void:
	var sig := "|".join(CLES.map(func(k: String) -> String: return str(s.get(k))))
	if sig == _signature:
		return
	_signature = sig
	if _modele:
		_modele.queue_free()
	_modele = Voiture3dBE.creer(s)
	_plateau.add_child(_modele)


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	var j := Vector2(Input.get_joy_axis(0, JOY_AXIS_RIGHT_X), Input.get_joy_axis(0, JOY_AXIS_RIGHT_Y))
	if j.length() > 0.2:
		_angle -= j.x * delta * 2.2
		_haut = clampf(_haut + j.y * delta * 1.2, 0.02, 1.2)
		_attente = 3.0
	_attente -= delta
	if _attente <= 0.0:
		_angle += delta * 0.25
	var d := 13.0 / _zoom
	_camera.position = Vector3(sin(_angle) * cos(_haut), sin(_haut), cos(_angle) * cos(_haut)) * d + Vector3(0, 0.6, 0)
	_camera.look_at(Vector3(0, 0.62, 0))


func _gui_input(ev: InputEvent) -> void:
	if ev is InputEventMouseMotion and (ev as InputEventMouseMotion).button_mask & MOUSE_BUTTON_MASK_LEFT:
		_angle -= (ev as InputEventMouseMotion).relative.x * 0.009
		_haut = clampf(_haut + (ev as InputEventMouseMotion).relative.y * 0.006, 0.02, 1.2)
		_attente = 3.0
	elif ev is InputEventMouseButton and (ev as InputEventMouseButton).pressed:
		var b := (ev as InputEventMouseButton).button_index
		if b == MOUSE_BUTTON_WHEEL_UP or b == MOUSE_BUTTON_WHEEL_DOWN:
			_zoom = clampf(_zoom * (1.1 if b == MOUSE_BUTTON_WHEEL_UP else 0.9), 0.9, 2.6)
			accept_event()
