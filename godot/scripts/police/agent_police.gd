class_name AgentPolice
extends MultiMeshInstance3D
## Le policier qui va à la portière : même silhouette et même animation que les passants (MaillagePieton,
## pieton.gdshader), en tenue bleu marine, casquette, « POLICE » dans le dos.

const COULEURS := {0: "d9a67c", 7: "2a1c12", 18: "14203a", 23: "1b2a4a", 37: "161c2c", 46: "101010", 51: "101010"}

var _phase := 0.0
var _pose := 0.0
var _allure := 0.0
var _sol: Ville


func _init() -> void:
	name = "Policier"
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = MaillagePieton.maillage()
	mm.instance_count = 1
	mm.set_instance_transform(0, Transform3D.IDENTITY)
	mm.set_instance_color(0, Color(0, 0, 0, 1.05))       # première couleur de chaque liste ; carrure
	multimesh = mm
	var m := ShaderMaterial.new()
	m.shader = load("res://scripts/circulation/pieton.gdshader")
	var palette := PackedVector3Array()
	palette.resize(64)
	for i: int in COULEURS:
		var c := Color(COULEURS[i]).srgb_to_linear()
		palette[i] = Vector3(c.r, c.g, c.b)
	m.set_shader_parameter("palette", palette)
	material_override = m
	var dos := Label3D.new()
	dos.text = "POLICE"
	dos.font_size = 48
	dos.pixel_size = 0.0014
	dos.outline_size = 0
	dos.position = Vector3(0, 1.3, -0.125)
	dos.rotation.y = PI
	dos.double_sided = false
	dos.modulate = Color(0.75, 0.78, 0.8)       # réfléchissant : lisible la nuit
	add_child(dos)


func placer(p: Vector2, ry: float, ville: Ville) -> void:
	_sol = ville
	position = Vector3(p.x, ville.hauteur_sol(p.x, p.y), p.y)
	rotation.y = ry


## Avance vers `but` ; vrai quand il y est (à `pres` mètres).
func marcher(but: Vector2, vitesse: float, dt: float, pres := 0.4) -> bool:
	var ici := Vector2(position.x, position.z)
	var d := but - ici
	_pose = 0.0
	if d.length() < pres:
		_allure = 0.0
		return true
	ici += d.normalized() * minf(vitesse * dt, d.length())
	position = Vector3(ici.x, _sol.hauteur_sol(ici.x, ici.y), ici.y)
	rotation.y = lerp_angle(rotation.y, atan2(d.x, d.y), minf(1.0, dt * 9.0))
	_allure = vitesse
	_phase += vitesse * dt * 4.2
	return false


func parler(vers: Vector2) -> void:
	_allure = 0.0
	_pose = 1.0
	rotation.y = atan2(vers.x - position.x, vers.y - position.z)


func _process(delta: float) -> void:
	if _pose > 0.0:
		_phase += delta * 1.4
	var amp := minf(0.62, 0.16 + _allure * 0.24) if _allure > 0.15 else 0.0
	multimesh.set_instance_custom_data(0, Color(fmod(_phase, TAU), amp, _pose, 2.0 + 16.0))
