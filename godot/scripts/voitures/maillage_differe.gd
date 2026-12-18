class_name MaillageDiffere
extends RefCounted
## Maillage préparé hors du fil principal : les surfaces (tableaux de sommets) et leurs matériaux (Callable évalué plus
## tard) sont rangées ici par le calcul en tâche de fond ; `construire()` crée l'ArrayMesh sur le fil principal.

var _surfaces: Array = []   ## [[tableaux, Callable du matériau, nom], …]


func ajouter(g: GeoVoiture, materiau: Callable, nom: String) -> void:
	if g == null or g.nb_sommets() == 0:
		return
	_surfaces.append([g.vers_tableaux(), materiau, nom])


func nb_surfaces() -> int:
	return _surfaces.size()


func construire() -> ArrayMesh:
	var m := ArrayMesh.new()
	for s: Array in _surfaces:
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, s[0])
		var k := m.get_surface_count() - 1
		m.surface_set_material(k, (s[1] as Callable).call())
		m.surface_set_name(k, s[2])
	return m
