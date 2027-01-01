extends SuiteTests
## Les clients de chaque garage du jeu, ville et régions, arrivent et repartent par la route. À part de « regions » : à eux deux, ces essais
## duraient plus longtemps que tous les autres du domaine.

const GARAGES_DE_REGION := [["garage8", "garage9", "garage10", "garage11"]]
const GARAGES_DE_VILLE := [["garage2", "garage3", "garage5", "garage6", "garage7", "tune1", "tune2"], ["garage1", "garage4"]]


func tests() -> Array:
	return [
		["Dans chaque garage de région : les clients arrivent en roulant jusqu'à leur place et repartent par la route, sans jamais être posés d'un coup", _test_clients_en_region],
		["Dans chaque garage de la ville : les clients arrivent en roulant jusqu'à leur place et repartent par la rue, sans jamais être posés d'un coup", _test_clients_en_ville],
	]


## Les garages des régions avaient leur cour dans une rue de la ville : les voitures des clients s'arrêtaient à 300 ou 1 300 m.
func _test_clients_en_region() -> Array:
	return await _clients_par_la_route(GARAGES_DE_REGION)


func _test_clients_en_ville() -> Array:
	return await _clients_par_la_route(GARAGES_DE_VILLE)


## Par groupes de garages dont les voitures ne se croisent pas : ceux d'un groupe tournent ensemble (252 s, un par un).
func _clients_par_la_route(groupes: Array) -> Array:
	var a := jeu.atelier
	(jeu.get_node("Circulation") as Circulation).imposer_densite(0, 0)
	jeu.descendre()
	Partie.minute = 600.0
	Partie.temps_fige = true
	a.arrivees_automatiques = false
	var mal: Array[String] = []
	var dit := {}
	for groupe: Array in groupes:
		var reste := [groupe.size()]
		for z: String in groupe:
			var q := Monde.zone(z)
			if Garage.de_zone(z) == null:
				await Regions.instance.preparer_autour(q.entree.x, q.entree.y, true)
		await _images(3)
		for z: String in groupe:
			_clients_du_garage(z, mal, dit, reste)
		while reste[0] > 0:
			await get_tree().physics_frame
	var noms: Array = groupes.reduce(func(l: Array, g: Array) -> Array: return l + g, [])
	return [mal.is_empty() and dit.size() == noms.size(), "%s%s" % [", ".join(noms.map(func(z: String) -> String: return "%s %s s" % [z, dit.get(z, "?")])), "" if mal.is_empty() else " ; " + " | ".join(mal)]]


## Un garage : chaque client arrive et se gare, puis tous repartent, le premier arrivé d'abord. `reste[0]` baisse quand c'est fini.
func _clients_du_garage(z: String, mal: Array[String], dit: Dictionary, reste: Array) -> void:
	var a := jeu.atelier
	var g: GarageAtelier = a.garages.get(z)
	if g == null:
		mal.append("%s : pas pris par l'atelier" % z)
		reste[0] -= 1
		return
	var temps: Array[int] = []
	var venus: Array[Dictionary] = []
	for k in g.places.size():
		var o := a.faire_venir_client(false, {"travaux": ["ampoules"], "nom": "Ampoules", "mdl": "p208", "rend": false}, z)
		venus.append(o)
		var v := a.voiture_de(o)
		var avant := v.global_position
		var n := 0
		while o.etat == "arrivee" and n < 60 * 45:
			n += 1
			await get_tree().physics_frame
			if (v.global_position - avant).length() > 1.5:
				mal.append("%s, place %d : posée d'un coup après %d s, de %s à %s" % [z, k, n / 60, avant.round(), v.global_position.round()])
			avant = v.global_position
		temps.append(n / 60)
		var ecart := Vector2(v.global_position.x - g.places[k][0].x, v.global_position.z - g.places[k][0].z).length()
		if ecart > 1.6 or not g.dans_la_cour(v.global_position):
			mal.append("%s, place %d : garée à %.1f m de sa place" % [z, k, ecart])
	# ils repartent, le premier arrivé d'abord
	for o: Dictionary in venus:
		var v := a.voiture_de(o)
		var ici := v.global_position
		a._faire_partir(o)
		var n := 0
		var avant := ici
		while is_instance_valid(v) and a.ordres.has(o) and n < 60 * 70:
			n += 1
			await get_tree().physics_frame
			if not is_instance_valid(v):
				break
			if (v.global_position - avant).length() > 1.5:
				mal.append("%s : repartie d'un coup, de %s à %s" % [z, avant.round(), v.global_position.round()])
			avant = v.global_position
		if a.ordres.has(o):
			mal.append("%s : n'est jamais repartie (%s)" % [z, avant.round()])
	dit[z] = temps
	reste[0] -= 1
