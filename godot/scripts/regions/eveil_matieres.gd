class_name EveilMatieres
extends Node3D
## Matières propres à une région (quai, conteneurs, relief, haies) : la carte graphique ne traduit un programme qu'à la première pièce
## qui s'en sert, et l'image se figeait en arrivant. Une minuscule pièce de chacune est posée peu après le départ, hors de toute
## vue (elle n'est jamais dessinée) : la traduction se fait en arrière-plan, une matière à la fois.

const SOUS_TERRE := -5000.0        ## plus loin que la portée de toute caméra
const ATTENTE := 40                ## images entre deux matières

var fini := false
var _images := 0


func _ready() -> void:
	position.y = SOUS_TERRE


func _process(_delta: float) -> void:
	_images += 1
	if _images % ATTENTE > 0:
		return
	var liste := pieces()
	var rang := get_child_count()
	if rang < liste.size():
		add_child((liste[rang] as Callable).call() as Node)
	else:
		fini = true
		set_process(false)


## Une pièce par matière, de la même forme que dans la région (mêmes données par sommet, seule ou répétée) : sinon le programme
## préparé ne serait pas celui dont elle a besoin.
static func pieces() -> Array[Callable]:
	return [_quai, _conteneur, _relief, _haie]


static func _matiere(programme: Shader) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = programme
	return m


static func _quai() -> GeometryInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = PlaneMesh.new()
	mi.material_override = _matiere(load("res://scripts/regions/quai_sol.gdshader") as Shader)
	return mi


static func _conteneur() -> GeometryInstance3D:
	return _paves(preload("res://scripts/regions/conteneur.gdshader"))


static func _haie() -> GeometryInstance3D:
	return _paves(preload("res://scripts/regions/haie.gdshader"))


## Pavés répétés, chacun de sa couleur.
static func _paves(programme: Shader) -> GeometryInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = BoxMesh.new()
	mm.instance_count = 1
	mm.set_instance_transform(0, Transform3D.IDENTITY)
	mm.set_instance_color(0, Color.WHITE)
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = _matiere(programme)
	return mmi


static func _relief() -> GeometryInstance3D:
	var t := []
	t.resize(Mesh.ARRAY_MAX)
	t[Mesh.ARRAY_VERTEX] = PackedVector3Array([Vector3.ZERO, Vector3.RIGHT, Vector3.BACK])
	t[Mesh.ARRAY_NORMAL] = PackedVector3Array([Vector3.UP, Vector3.UP, Vector3.UP])
	t[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 1, 2])
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, t)
	var mi := MeshInstance3D.new()
	mi.mesh = am
	mi.material_override = _matiere(load("res://scripts/regions/relief.gdshader") as Shader)
	return mi
