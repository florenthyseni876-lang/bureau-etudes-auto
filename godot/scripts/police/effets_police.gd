class_name EffetsPolice
extends Node3D
## Gyrophares des voitures de police (js/62v : effets) : rampes, halos et reflets au sol, en trois MultiMesh. Chaque voiture
## a son rythme : éclats rouges à gauche, bleus à droite.

const MAX := 14
const ROUGE := Color(1, 0.06, 0.04)
const BLEU := Color(0.08, 0.22, 1)

var allumees := 0                ## rampes éclairées à la dernière image (tests)
var _rampes: MultiMesh
var _halos: MultiMesh
var _sol: MultiMesh
var _t := 0.0


func _ready() -> void:
	name = "EffetsPolice"
	var boite := BoxMesh.new()
	boite.size = Vector3(0.42, 0.13, 0.27)
	_rampes = _creer("Rampes", boite, _materiau(false, false))
	var carre := QuadMesh.new()
	_halos = _creer("Halos", carre, _materiau(true, true))
	var plan := PlaneMesh.new()
	plan.size = Vector2.ONE
	_sol = _creer("Reflets", plan, _materiau(true, false))


func _creer(nom: String, maillage: Mesh, materiau: Material) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = maillage
	mm.instance_count = MAX
	mm.visible_instance_count = 0
	var n := MultiMeshInstance3D.new()
	n.name = nom
	n.multimesh = mm
	n.material_override = materiau
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.custom_aabb = AABB(Vector3(-3000, -10, -3000), Vector3(6000, 60, 6000))
	add_child(n)
	return mm


static func _materiau(additif: bool, face_camera: bool) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.vertex_color_use_as_albedo = true
	m.disable_receive_shadows = true
	if additif:
		var d := Gradient.new()
		d.offsets = PackedFloat32Array([0.0, 0.25, 0.6, 1.0])
		d.colors = PackedColorArray([Color(1, 1, 1), Color(0.55, 0.55, 0.55), Color(0.12, 0.12, 0.12), Color(0, 0, 0)])
		var t := GradientTexture2D.new()
		t.gradient = d
		t.width = 64
		t.height = 64
		t.fill = GradientTexture2D.FILL_RADIAL
		t.fill_from = Vector2(0.5, 0.5)
		t.fill_to = Vector2(1.0, 0.5)
		m.albedo_texture = t
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		m.disable_fog = true
	if face_camera:
		m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		m.billboard_keep_scale = true
	return m


func afficher(unites: Array[UnitePolice], dt: float, nuit: bool) -> void:
	_t += dt
	var nr := 0
	var ns := 0
	for u in unites:
		if not u.lumieres or ns >= MAX:
			continue
		var phase := fmod(_t * 2.2 + u.id * 0.37, 1.0)
		var cote := 0 if phase < 0.5 else 1
		var eclat := int(phase * 12.0) % 2 == 0
		var base := ROUGE if cote == 0 else BLEU
		var repere := Transform3D(Basis(Vector3.UP, u.ry), Vector3(u.x, u.hauteur, u.z))
		if eclat:
			var p := repere * Vector3(-0.3 if cote == 0 else 0.3, u.H + 0.09, 0)
			_rampes.set_instance_transform(nr, Transform3D(repere.basis, p))
			_rampes.set_instance_color(nr, _teinte(base, 2.0))
			var taille := 4.6 if nuit else 3.2
			_halos.set_instance_transform(nr, Transform3D(Basis().scaled(Vector3.ONE * taille), p + Vector3(0, 0.05, 0)))
			_halos.set_instance_color(nr, _teinte(base, 1.0 if nuit else 0.75))
			nr += 1
		var force := (0.8 if nuit else 0.42) * (1.0 if eclat else 0.45)
		_sol.set_instance_transform(ns, Transform3D(repere.basis.scaled_local(Vector3(u.W + 6.5, 1, u.L + 6.5)), Vector3(u.x, u.hauteur + 0.06, u.z)))
		_sol.set_instance_color(ns, _teinte(base, force))
		ns += 1
	_rampes.visible_instance_count = nr
	_halos.visible_instance_count = nr
	_sol.visible_instance_count = ns
	allumees = ns


static func _teinte(c: Color, k: float) -> Color:
	return Color(c.r * k, c.g * k, c.b * k, 1.0)
