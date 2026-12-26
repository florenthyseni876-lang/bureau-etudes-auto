extends SuiteTests
## Accueils de tous les garages : le client passe par la porte, ne traverse ni le personnel ni les meubles, et rien ne dépasse du sol.

const COUDEES := 0.5            ## m entre l'axe du client et celui d'un employé


func tests() -> Array:
	return [
		["Chemin du client dans chaque garage : ni employé, ni comptoir, ni mur traversé", _test_chemins],
		["Devant chaque porte piétonne : aucun obstacle sur 4 m, un sol dur et non l'herbe", _test_seuils],
	]


func _garages() -> Array[Garage]:
	var l: Array[Garage] = []
	for q in Monde.zones():
		if String(q.id).begins_with("garage") or String(q.id).begins_with("tune"):
			if Garage.de_zone(q.id) == null:
				await Regions.instance.preparer_autour(q.x, q.z, true)
			var g := Garage.de_zone(q.id)
			if g and g.construit:
				l.append(g)
	return l


func _test_chemins() -> Array:
	var fautes: Array[String] = []
	var vus: Array[String] = []
	var espace := jeu.get_world_3d().direct_space_state
	var corps := SphereShape3D.new()
	corps.radius = 0.2
	for g in await _garages():
		vus.append(g.zone_id)
		await _images(2)
		var gens := {}
		if g.comptoir:
			(jeu.find_children("*", "PersonnelLieux", true, false)[0] as PersonnelLieux)._equipe(g.zone_id, g, gens)
		var etapes: Array = [["entrée", g.entree_client + ([g.place_client] as Array[Vector3])],
			["attente", ([g.place_client] as Array[Vector3]) + g.passage_attente + ([g.attente_client] as Array[Vector3])]]
		for e: Array in etapes:
			var pts: Array[Vector3] = e[1]
			for i in pts.size() - 1:
				var a := pts[i] * Vector3(1, 0, 1)
				var b := pts[i + 1] * Vector3(1, 0, 1)
				for cle: String in gens:
					for ou: String in ["ici", "ecart"]:
						var p: Vector3 = gens[cle][ou] * Vector3(1, 0, 1)
						var d := Geometry3D.get_closest_point_to_segment(p, a, b).distance_to(p)
						if d < COUDEES:
							fautes.append("%s, %s %d : à %.2f m de %s (%s)" % [g.zone_id, e[0], i, d, cle, ou])
				var n := ceili(a.distance_to(b) / 0.15)
				for k in n + 1:
					var q := PhysicsShapeQueryParameters3D.new()
					q.shape = corps
					q.transform.origin = a.lerp(b, float(k) / maxi(1, n)) + Vector3(0, 0.9, 0)
					q.collision_mask = Outils3D.COUCHE_MURS
					var h := espace.intersect_shape(q, 1)
					if not h.is_empty():
						fautes.append("%s, %s %d : dans un mur ou un meuble à %s (%s)" % [g.zone_id, e[0], i, g.to_local(q.transform.origin), (h[0].collider as Node).get_parent().name])
						break
	return [fautes.is_empty() and vus.size() >= 8, "%d garages %s ; fautes : %s" % [vus.size(), vus, "\n   ".join(fautes) if fautes else "aucune"]]


func _test_seuils() -> Array:
	var fautes: Array[String] = []
	var espace := jeu.get_world_3d().direct_space_state
	var corps := SphereShape3D.new()
	corps.radius = 0.4
	var n := 0
	for g in await _garages():
		n += 1
		await _images(2)
		var pp := Garage.porte_pietonne(g.zone)
		var porte := g.W(g.porte_pietonne_u, 0.0)
		if Vector2(porte.x, porte.z).distance_to(pp) > 0.05:
			fautes.append("%s : porte calculée à %s, réelle à %s" % [g.zone_id, pp, porte])
		for k in 9:
			var q := PhysicsShapeQueryParameters3D.new()
			q.shape = corps
			q.transform.origin = g.W(g.porte_pietonne_u, -0.7 - k * 0.4, 0.9)
			q.collision_mask = Outils3D.COUCHE_MURS
			var h := espace.intersect_shape(q, 1)
			if not h.is_empty():
				fautes.append("%s : obstacle à %.1f m de la porte (%s)" % [g.zone_id, 0.7 + k * 0.4, (h[0].collider as Node).get_parent().name])
				break
		# sol dur : dalle ou trottoir en ville ; cour goudronnée dans les régions (le port est tout entier en dur)
		var d := pp - (g.zone.n as Vector2) * 1.5
		if g.zone.region in ["banlieue", "campagne", "montagne"]:
			var cour := RouteMaillage.emprise_cour(g.zone, Regions.instance.reseau, [] as Array[AABB], [] as Array[Vector2])
			if not cour[0].has_point(d) or cour.size() < 2:
				fautes.append("%s : pas de cour jusqu'à la route" % g.zone_id)
		elif g.zone.region == "centre" and not (jeu.ville.dalles + jeu.ville.bateaux).any(func(r: Rect2) -> bool: return r.has_point(d)):
			fautes.append("%s : pas de dalle devant la porte" % g.zone_id)
	return [fautes.is_empty() and n >= 13, "%d garages ; fautes : %s" % [n, "\n   ".join(fautes) if fautes else "aucune"]]
