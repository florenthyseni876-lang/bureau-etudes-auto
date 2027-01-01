class_name Trottoir
extends RefCounted
## Où poser le mobilier de la rue (terrasses, bancs, abribus), en ville comme dans les régions : `parent` reçoit les objets
## (fusionnés ensuite), `collision(position, taille, rotation)` les blocs solides, `libre(x, z, rayon)` dit si l'endroit est
## dégagé, `sol` est la hauteur du sol. Les places où s'asseoir ou attendre s'ajoutent à `places` (voir Habitues).

var parent: Node3D
var collision: Callable
var libre: Callable
var sol := 0.0
## {id, pos (au sol), ry (direction du regard), genre (Habitues.HEURES), assise (hauteur ; 0 : debout)}
var places: Array[Dictionary]


func _init(p_parent: Node3D, p_places: Array[Dictionary], p_collision: Callable, p_libre: Callable, p_sol: float) -> void:
	parent = p_parent
	places = p_places
	collision = p_collision
	libre = p_libre
	sol = p_sol


## Note une place ; son identifiant vient de l'endroit : le même retrouve les mêmes gens d'une partie à l'autre.
func ajouter_place(pos: Vector3, ry: float, genre: String, assise: float) -> void:
	places.append({"id": hash(Vector2i(roundi(pos.x * 20.0), roundi(pos.z * 20.0))), "pos": Vector3(pos.x, sol, pos.z), "ry": ry, "genre": genre, "assise": assise})


## Banc public (il regarde vers +z local) et sa poubelle.
func banc(p: Vector2, ry: float, poubelle: bool = true) -> void:
	var bois := Outils3D.materiau(Color(0.48, 0.31, 0.19), 0.7)
	var fonte := Outils3D.materiau(Color(0.17, 0.19, 0.21), 0.5, 0.6)
	var n := Node3D.new()
	n.position = Vector3(p.x, sol, p.y)
	n.rotation.y = ry
	parent.add_child(n)
	for dz: float in [-0.1, 0.12]:
		Outils3D.boite(n, Vector3(1.7, 0.06, 0.2), Vector3(0, 0.46, dz), bois)
	for y: float in [0.82, 0.7]:
		Outils3D.boite(n, Vector3(1.7, 0.07, 0.05), Vector3(0, y, -0.22), bois)
	for s: float in [-1.0, 1.0]:
		Outils3D.boite(n, Vector3(0.07, 0.46, 0.5), Vector3(s * 0.78, 0.23, 0), fonte)
		Outils3D.boite(n, Vector3(0.07, 0.5, 0.05), Vector3(s * 0.78, 0.65, -0.22), fonte)
	for s: float in [-0.42, 0.42]:
		ajouter_place(n.transform * Vector3(s, 0, 0), ry, "banc", 0.49)
	if not poubelle:
		return
	var pb := n.transform * Vector3(2.2, 0, 0)
	Outils3D.cylindre(parent, 0.25, 0.85, pb + Vector3(0, 0.43, 0), Outils3D.materiau(Color(0.18, 0.35, 0.23), 0.6, 0.3), 10)
	Outils3D.cylindre(parent, 0.28, 0.07, pb + Vector3(0, 0.88, 0), fonte, 10)
	collision.call(pb + Vector3(0, 0.45, 0), Vector3(0.5, 0.9, 0.5), 0.0)


## Abribus ouvert vers +z local : toit, vitres, banc, affiche ; deux places assises et trois debout.
func abribus(p: Vector2, ry: float, affiche: String = "VENTE PRIVÉE\n−50 %") -> Node3D:
	var fonte := Outils3D.materiau(Color(0.17, 0.19, 0.21), 0.5, 0.6)
	if _verre == null:
		_verre = StandardMaterial3D.new()
		_verre.albedo_color = Color(0.8, 0.9, 0.95, 0.22)
		_verre.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_verre.roughness = 0.05
		_verre.metallic = 0.2
	var n := Node3D.new()
	n.position = Vector3(p.x, sol, p.y)
	n.rotation.y = ry
	parent.add_child(n)
	for s: float in [-1.0, 1.0]:
		Outils3D.boite(n, Vector3(0.1, 2.6, 0.1), Vector3(s * 1.6, 1.3, -0.5), fonte)
		Outils3D.boite(n, Vector3(0.04, 2.3, 1.0), Vector3(s * 1.6, 1.3, 0), _verre).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	Outils3D.boite(n, Vector3(3.6, 0.12, 1.6), Vector3(0, 2.66, 0), fonte)
	Outils3D.boite(n, Vector3(3.2, 2.3, 0.04), Vector3(0, 1.3, -0.55), _verre).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	Outils3D.boite(n, Vector3(1.5, 0.06, 0.4), Vector3(-0.4, 0.46, -0.3), Outils3D.materiau(Color(0.42, 0.43, 0.46), 0.5, 0.4))
	Outils3D.boite(n, Vector3(1.0, 1.5, 0.03), Vector3(1.05, 1.3, -0.5), Outils3D.materiau(Color(0.95, 0.93, 0.85), 0.6, 0.0, 0.25))
	if affiche != "":          # sinon le panneau attend le plan d'une ligne (ArretsBus)
		Outils3D.boite(n, Vector3(1.0, 0.25, 0.035), Vector3(1.05, 1.9, -0.5), Outils3D.materiau(Color(0.75, 0.16, 0.1), 0.6, 0.0, 0.25))
		Enseigne.texte(n, affiche, Color(0.15, 0.15, 0.15), 0.12, 0.9, 40.0).position = Vector3(1.05, 1.35, -0.47)
	for s: float in [-0.78, -0.12]:
		ajouter_place(n.transform * Vector3(s, 0, -0.28), ry, "abribus", 0.49)
	for q: Array in [[0.75, 0.15, 0.4], [1.95, 0.35, -0.7], [-1.95, 0.3, 0.5]]:
		ajouter_place(n.transform * Vector3(q[0], 0, q[1]), ry + float(q[2]), "abribus", 0.0)
	collision.call(n.transform * Vector3(0, 1.3, -0.5), Vector3(3.6, 2.6, 0.3), ry)
	return n


var _verre: StandardMaterial3D
