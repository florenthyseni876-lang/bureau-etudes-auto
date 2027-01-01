class_name SemisVisible
extends RefCounted
## D'un MultiMesh qui couvre toute la ville, ne garder que ce qui est devant la caméra et assez près : arbres et mâts en réglage bas,
## petites pièces sans ombre (Mobilier.petite_piece) toujours.
## Le tri n'est refait que si la caméra a bougé ou tourné. Pas avec des ombres : celle d'un arbre hors champ peut se voir.

const MARGE_ANGLE := 0.3         ## rad de plus que le champ de vision : on peut tourner un peu avant de refaire le tri
const AUTOUR := 16.0             ## m : tout est gardé, même derrière (houppier au-dessus de la caméra)

var _mm: MultiMesh
var _tampon: PackedFloat32Array
var _lieux := PackedVector2Array()
var _pas := 0
var _oeil := Vector2.INF
var _cap := Vector2.ZERO
var _reduit := false


## Mêmes transformations et couleurs que celles données à Outils3D.multimesh (sans affichage, le moteur ne rend pas le tampon).
func _init(semis: MultiMeshInstance3D, transformations: Array, couleurs: Array = []) -> void:
	_mm = semis.multimesh
	_pas = 12 if couleurs.is_empty() else 16
	for i in transformations.size():
		var t: Transform3D = transformations[i]
		for ligne in 3:
			_tampon.append_array([t.basis.x[ligne], t.basis.y[ligne], t.basis.z[ligne], t.origin[ligne]])
		if _pas == 16:
			var c: Color = couleurs[i]
			_tampon.append_array([c.r, c.g, c.b, c.a])
		_lieux.append(Vector2(t.origin.x, t.origin.z))
	semis.custom_aabb = semis.get_aabb()      # ne pas la recalculer à chaque tri


func montrer_tout() -> void:
	if _reduit:
		_mm.buffer = _tampon
		_mm.visible_instance_count = -1
		_reduit = false
		_oeil = Vector2.INF


func trier(cam: Camera3D, portee: float) -> void:
	var avant := -cam.global_basis.z
	var cap := Vector2(avant.x, avant.z).normalized()
	var oeil := Vector2(cam.global_position.x, cam.global_position.z)
	if _reduit and oeil.distance_squared_to(_oeil) < 9.0 and cap.dot(_cap) > cos(MARGE_ANGLE * 0.5):
		return
	_oeil = oeil
	_cap = cap
	var ecran := cam.get_viewport().get_visible_rect().size
	# caméra penchée : le champ s'ouvre à l'horizontale, jusqu'à tout voir autour de soi
	var demi := atan(tan(deg_to_rad(cam.fov * 0.5)) * ecran.x / ecran.y / maxf(0.2, 1.0 - absf(avant.y))) + MARGE_ANGLE
	var seuil := cos(minf(demi, PI))
	var garde := PackedFloat32Array()
	var n := 0
	for i in _lieux.size():
		var v := _lieux[i] - oeil
		var d := v.length()
		if d < AUTOUR or d < portee and v.dot(cap) > d * seuil:
			garde.append_array(_tampon.slice(i * _pas, (i + 1) * _pas))
			n += 1
	garde.resize(_tampon.size())
	_mm.buffer = garde
	_mm.visible_instance_count = n
	_reduit = true
