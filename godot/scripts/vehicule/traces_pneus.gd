class_name TracesPneus
extends MultiMeshInstance3D
## Traces de pneus au sol quand la voiture glisse (js/40s) : marques noires derrière les roues arrière,
## 160 marques au plus (les plus anciennes sont réutilisées), un seul appel de dessin.

const NB := 160

var posees := 0           ## nombre de traces posées depuis le début de la partie (tests)
var _prochaine := 0
var _temps := 0.0


func _ready() -> void:
	name = "TracesPneus"
	var quad := QuadMesh.new()
	quad.size = Vector2(0.2, 0.8)
	quad.orientation = PlaneMesh.FACE_Y
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.047, 0.047, 0.055, 0.5)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.render_priority = -1
	quad.material = mat
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = quad
	mm.instance_count = NB
	for i in NB:
		mm.set_instance_transform(i, Transform3D(Basis().scaled(Vector3.ZERO), Vector3.ZERO))
	multimesh = mm
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	custom_aabb = AABB(Vector3(-2000, -50, -2000), Vector3(4000, 100, 4000))


## À chaque image : pose deux marques (roues arrière) toutes les 0,05 s si la voiture glisse (slip > 0,9, > 3 m/s).
func suivre(v: Voiture, dt: float) -> void:
	_temps += dt
	if v == null:
		return
	var p := v.physique
	if p.slip < 0.9 or absf(p.u) < 3.0 or _temps < 0.05:
		return
	_temps = 0.0
	var demi_voie := p.W * 0.5 - 0.14
	var b := Basis(Vector3.UP, p.ry)
	for cote: float in [-1.0, 1.0]:
		var pos := Vector3(p.x, 0, p.z) + b * Vector3(cote * demi_voie, 0, -p.WB * 0.5)
		pos.y = (float(v.sol.call(pos.x, pos.z)) if v.sol.is_valid() else 0.0) + 0.02
		multimesh.set_instance_transform(_prochaine, Transform3D(b, pos))
		_prochaine = (_prochaine + 1) % NB
		posees += 1
