extends SuiteTests
## Tests du domaine « regions » (lot 11, étape 1) : réseau de la version web (autoroute, nationales, échangeurs),
## construction à l'approche, voies dégagées, limitations, région Les Pins, pire image en passant de la ville aux Pins.




func tests() -> Array:
	return [
		["Réseau de la version web : autoroute, nationales, échangeurs", _test_reseau],
		["Limitations et route sous la voiture", _test_limites],
		["Carrefours de rues : l'enrobé sans trou d'une bouche à l'autre", _test_carrefours],
		["Giratoires : ni trait, ni trottoir, ni muret d'une route sur l'anneau", _test_bouches_giratoires],
		["Les Pins construits à l'approche : garage, concessions, zones", _test_pins],
		["Parking des Pins : on y entre par les deux rues et on traverse chaque voie, haies garnies autour du joueur", _test_parking_pins],
		["Terre-pleins du port : rien sur une chaussée, un trottoir, un bâtiment ni devant un quai de chargement", _test_terre_pleins],
		["Cour de la longère et place de l'église : accès libre, rien de solide sur une rue ni contre un bâtiment", _test_places_valcombe],
		["Sortie sud, Quai du Mistral et pelouses des Pins : rien de solide sur une rue, contre un bâtiment ou devant un accès", _test_bords_habites],
		["Quartier qui arrive : rien de montré avant d'être regroupé", _test_arrivee],
		["Quartier qui arrive : bâti dans la brume, avant qu'on le voie", _test_surgissement],
		["Matières des régions éveillées d'avance, hors de vue", _test_eveil],
		["Voies dégagées sur toutes les routes des régions", _test_voies],
		["Port-Neuf : quai, conteneurs, lieux, mer infranchissable", _test_port],
		["Valcombe : village, garage, casse, occasions, champs", _test_valcombe],
		["Péage de l'A1 et aire de repos de l'A2", _test_peage_aire],
		["Corniche du Mistral : relief, routes à plat, garage, mer", _test_montagne],
		["Campagne entre les régions : champs, hameaux, limitations, horizon", _test_campagne],
		["Plan moyen : d'un point au hasard, l'horizon est coupé aux trois quarts avant 250 m ; aucune haie sur une route ni dans un bâtiment", _test_plan_moyen],
		["Caméra de poursuite : jamais dans une haie, pleine ou traversable", _test_camera_haies],
		["Haies, clôtures et bois : une voiture passe ou contourne partout, jamais enfermée", _test_enclos],
		["Massif de la Corniche fermé sur ses bords : du dehors, on ne voit jamais le ciel au travers", _test_massif_ferme],
		["Nuit au volant : marquages et catadioptres renvoient les phares ; éteints de jour et à pied", _test_retroreflexion],
		["Semer une case de campagne (herbes, feuilles des haies) ne fait pas d'image longue", _test_cases_campagne, MESURE],
		["Commerces, terrasses, bancs et abribus de chaque lieu, occupés à son approche", _test_commerces],
		["Abords des routes : herbes, talus et panneaux jamais sur une chaussée", _test_abords],
		["Enseignes des lieux : aucune coupée par le toit ni enfoncée dans le mur", _test_enseignes],
		["Voies de circulation des régions (police, trafic)", _test_voies_circulation],
		["Trafic sur l'autoroute et dans les régions : files, distances, accidents", _test_trafic],
		["Portes de la ville : aucune voiture n'apparaît ni ne disparaît à vue", _test_portes],
		["Autoroute : camions, dépassements, jamais de déboîtement sur le joueur", _test_depassements],
		["Trafic : arrêt derrière le joueur, choc, coût par image", _test_trafic_joueur, MESURE],
		["Ville → Les Pins à 130 km/h : pire image et mémoire", _test_passage, MESURE],
		["Autoroute A2 → Port-Neuf à 130 km/h : pire image et mémoire", _test_passage_port, MESURE],
		["Autoroute A4 → Corniche à 130 km/h : pire image et mémoire", _test_passage_montagne, MESURE],
		["Trafic : vrais modèles de près, chaque voiture une fois, ombres et phares ; roues au niveau de la route partout", _test_trafic_vrais],
		["Camions : vraies formes légères et fines, dans le gabarit, dessinés une fois, feux et ombres", _test_camions_vrais],
		["Camions garés du port : corps léger fixe, corps fin tout près, jamais les deux", _test_camions_gares],
		["Voitures garées : vrai modèle de près, une seule fois, caisse au loin et pour l'ombre ; rien de refait sans bouger", _test_garees],
		["Garage de région pas encore bâti : aucun client ne se gare en ville à sa place ; partie rechargée en ville : voiture, pont et client à leur place à l'arrivée du joueur", _test_garage_pas_bati],
	]


func _regions() -> Regions:
	return Regions.instance


func _test_reseau() -> Array:
	var r := _regions().reseau
	var ids: Array[String] = []
	for e in r.troncons:
		ids.append(String(e.id))
	var attendus: Array[String] = ["A1", "A2a", "A2b", "A3", "A4", "RN1", "RN2", "RN3", "RN4", "RN5"]
	var manque: Array[String] = []
	for a in attendus:
		var trouve := false
		for i in ids:
			if i == a or i.begins_with(a + "_") or i.begins_with(a + "."):
				trouve = true
		if not trouve:
			manque.append(a)
	var km := 0.0
	for e in r.troncons:
		if e.classe == "autoroute":
			km += (e.chemin as Chemin).longueur / 1000.0
	var ok := manque.is_empty() and r.giratoires.size() >= Reseau.ECHANGEURS.size()
	# chaque échangeur est un giratoire aux coordonnées web
	var ecarts: Array[String] = []
	for h: String in Reseau.ECHANGEURS:
		var g := r.giratoire(h)
		var d: Dictionary = Reseau.ECHANGEURS[h]
		if g.is_empty() or Vector2(g.cx - d.cx, g.cz - d.cz).length() > 0.5:
			ecarts.append(h)
	ok = ok and ecarts.is_empty()
	return [ok, "%d tronçons, %d giratoires ; autoroute %.1f km ; manquants : %s ; échangeurs mal placés : %s" % [
		r.troncons.size(), r.giratoires.size(), km, ", ".join(manque) if manque else "aucun", ", ".join(ecarts) if ecarts else "aucun"]]


## L'enrobé d'un carrefour de rues va sans trou d'une bouche à l'autre : pas d'herbe en travers de la chaussée.
func _test_carrefours() -> Array:
	var r := Reseau.principal()
	var vus := 0
	var trous := 0
	var exemple := ""
	for id: String in r.noeuds:
		var n: Dictionary = r.noeuds[id]
		if n.genre != "carrefour" or n.has("jonction") or (n.troncons as Array).size() < 3:
			continue
		var bras: Array = (n.troncons as Array).map(func(i: String) -> Dictionary: return r.troncon_id(i))
		if not bras.any(func(e: Dictionary) -> bool: return e.classe == "rue"):
			continue
		vus += 1
		var m := RouteMaillage.new()
		m.placette(n)
		for e: Dictionary in bras:
			m.surface(e)
		var sommets := m.st_route.commit_to_arrays()[Mesh.ARRAY_VERTEX] as PackedVector3Array
		for e: Dictionary in bras:
			var demi: float = RouteMaillage.DEMI_CHAUSSEE[e.classe]
			for k in 20:
				var s := 0.27 + k * 0.45
				for o: float in [-demi + 0.1, -1.0, 1.0, demi - 0.1]:
					var p := (e.chemin as Chemin).pos(s if e.a == n else float(e.longueur) - s, o)
					if not _couvert(sommets, p):
						trous += 1
						exemple = "%s %s" % [id, p]
	return [vus >= 13 and trous == 0, "%d carrefours de rues, %d points sans enrobé %s" % [vus, trous, exemple]]


## Rien d'une route (trait, trottoir, muret, glissière) ne mord sur l'anneau d'un giratoire ; chaque entrée a son « cédez le passage ».
func _test_bouches_giratoires() -> Array:
	var r := Reseau.principal()
	var vus := 0
	var dedans := 0
	var exemple := ""
	for g in r.giratoires:
		var c := Vector2(g.cx, g.cz)
		for b: Dictionary in g.branches:
			for id: String in r.noeuds[b.noeud].troncons:
				vus += 1
				var m := RouteMaillage.new()
				m.surface(r.troncon_id(id))
				for st: SurfaceTool in [m.st_route, m.st_metal, m.st_beton]:
					for v: Vector3 in st.commit_to_arrays()[Mesh.ARRAY_VERTEX] if st.commit_to_arrays()[Mesh.ARRAY_VERTEX] else PackedVector3Array():
						var base := RouteMaillage.Y_ROUTE + 0.005 if st == m.st_route else -1.0
						if v.y > base and c.distance_to(Vector2(v.x, v.z)) < float(g.ro) - 0.3:
							dedans += 1
							exemple = "%s %s" % [id, v]
	return [vus >= 15 and dedans == 0, "%d routes qui débouchent, %d points sur un anneau %s" % [vus, dedans, exemple]]


func _couvert(sommets: PackedVector3Array, p: Vector2) -> bool:
	for i in range(0, sommets.size(), 3):
		var a := sommets[i]
		if absf(a.y - RouteMaillage.Y_ROUTE) < 0.01 and Geometry2D.point_is_inside_triangle(p, Vector2(a.x, a.z), Vector2(sommets[i + 1].x, sommets[i + 1].z), Vector2(sommets[i + 2].x, sommets[i + 2].z)):
			return true
	return false


func _test_limites() -> Array:
	var r := _regions().reseau
	var l: Array[String] = []
	var ok := true
	var a1 := _premier("autoroute")
	var c: Chemin = a1.chemin
	var p := c.pos(c.longueur * 0.5, 4.35)
	var lim := r.limite(p.x, p.y)
	l.append("%s : %d km/h" % [a1.id, lim])
	ok = ok and lim == 130
	var n := _premier("nationale")
	if not n.is_empty():
		var pn := (n.chemin as Chemin).pos((n.chemin as Chemin).longueur * 0.5, 1.7)
		var ln := r.limite(pn.x, pn.y)
		l.append("%s : %d km/h" % [n.id, ln])
		ok = ok and ln == 80
	var g: Dictionary = r.giratoire("C")
	var lg := r.limite(g.cx + 32.0, g.cz)
	l.append("anneau de l'échangeur Centre : %d km/h" % lg)
	ok = ok and lg == 30
	var champ := r.limite(300.0, 800.0)
	l.append("en plein champ : %d" % champ)
	ok = ok and champ == -1
	# rue de Les Pins : trottoir à 0,13 m, chaussée à 0
	var ht := _regions().hauteur_sol(0.0 + 4.8, 1350.0)
	var hc := _regions().hauteur_sol(0.0 + 1.8, 1350.0)
	l.append("Les Pins : trottoir %.2f m, chaussée %.2f m" % [ht, hc])
	ok = ok and absf(ht - 0.13) < 0.01 and hc == 0.0
	# toutes les files de toutes les routes, et le bas-côté : la limite vue par la police est celle de la route
	var faux: Array[String] = []
	var essais := 0
	for e in r.troncons:
		if e.classe == "bretelle":
			continue
		var ch: Chemin = e.chemin
		var s := 50.0
		while s < ch.longueur - 50.0:
			for o: float in (Reseau.CLASSES[e.classe].voies as Array).map(func(v: Array) -> float: return v[0]) + [float(e.c.demi) + 5.0]:
				var q := ch.pos(s, o)
				# près d'une autre route ou d'un giratoire, une autre limite est normale
				var ici := r.plus_proche(q.x, q.y, Reseau.ACCOTEMENT)
				if not Limitations.rue(q, 9.0).is_empty() or ici.is_empty() or ici.classe == "anneau" or ici.troncon != e:
					continue
				essais += 1
				if Limitations.en(q) != int(e.limite):
					faux.append("%s à %.0f m, %.1f m de l'axe : %d au lieu de %d" % [e.id, s, o, Limitations.en(q), e.limite])
			s += 10.0
	l.append("%d points sur toutes les files et leurs bas-côtés, %d faux%s" % [essais, faux.size(), "" if faux.is_empty() else " : " + " | ".join(faux.slice(0, 6))])
	ok = ok and faux.is_empty() and essais > 2000
	return [ok, " ; ".join(l)]


func _premier(classe: String) -> Dictionary:
	var meilleur := {}
	for e in _regions().reseau.troncons:
		if e.classe == classe and (meilleur.is_empty() or (e.chemin as Chemin).longueur > (meilleur.chemin as Chemin).longueur):
			meilleur = e
	return meilleur


func _test_pins() -> Array:
	var reg := _regions()
	var avant := Garage.de_zone("garage8") != null
	var t0 := Time.get_ticks_msec()
	await reg.preparer_autour(0.0, 1400.0, true)
	await _images(4)
	var duree := Time.get_ticks_msec() - t0
	var g := Garage.de_zone("garage8")
	var erreurs: Array[String] = []
	if avant:
		erreurs.append("garage8 construit avant l'approche")
	if g == null:
		erreurs.append("garage8 absent après l'approche")
	else:
		var z := Monde.zone("garage8")
		if g.ponts.size() != z.ponts.size():
			erreurs.append("garage8 : %d ponts / %d" % [g.ponts.size(), z.ponts.size()])
	var zones := 0
	for z in Monde.zones():
		if z.get("region", "") == "banlieue":
			zones += 1
	if zones < 6:
		erreurs.append("%d zones de la région" % zones)
	# un vrai lotissement (≥ 80 pavillons), éclairé la nuit par la réserve de lumières de la ville
	var maisons := 0
	for u in reg.unites:
		maisons += int(u.get("maisons", 0))
	if maisons < 80:
		erreurs.append("%d pavillons" % maisons)
	var lampes := 0
	for l in jeu.ville.mobilier.lampadaires:
		if RegionPins.BOITE.has_point(Vector2(l.x, l.z)):
			lampes += 1
	if lampes < 60:
		erreurs.append("%d lampadaires éclairants" % lampes)
	var en := Monde.zone_en(0.0, 1440.0)
	var s := reg.stats()
	return [erreurs.is_empty(), "construit en %d ms (hors jeu, sans rendre la main) ; %d/%d unités prêtes ; garage8 : %s ; %d zones « banlieue », %d pavillons, %d lampadaires ; zone_en(0, 1440) : %s%s" % [
		duree, s.construites, s.unites, "%d ponts" % g.ponts.size() if g else "absent", zones, maisons, lampes, en.get("id", "rue") if en else "rue",
		"" if erreurs.is_empty() else " ; " + "; ".join(erreurs)]]


## Une voiture passe des deux rues à toutes les voies du parking, sans toucher arbre, mât, abri ni voiture garée.
func _test_parking_pins() -> Array:
	var reg := _regions()
	await reg.preparer_autour(0.0, 1400.0, true)
	await _images(4)
	var pk := RegionPins.PARKING
	var erreurs: Array[String] = []
	var forme := BoxShape3D.new()
	forme.size = Vector3(2.2, 1.0, 2.2)
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = forme
	q.collision_mask = Outils3D.COUCHE_MURS
	var espace := jeu.get_world_3d().direct_space_state
	var sols: Array[Rect2] = []
	for r in reg.paves:
		if r.size.x == ParkingPins.ENTREE and r.end.y > pk.end.y and r.position.y == pk.end.y or r.size.y == ParkingPins.ENTREE and r.end.x == pk.position.x:
			sols.append(r)
	if sols.size() != 2:
		return [false, "%d entrée(s) pour 2 rues" % sols.size()]
	var ouest := sols[0] if sols[0].end.x == pk.position.x else sols[1]
	var sud := sols[1] if ouest == sols[0] else sols[0]
	var trajets: Array = [[Vector2(4.0, ouest.get_center().y), Vector2(23.0, ouest.get_center().y)], [Vector2(sud.get_center().x, 1436.0), Vector2(sud.get_center().x, 1416.0)],
		[Vector2(23.0, 1349.0), Vector2(23.0, 1417.0)], [Vector2(88.0, 1349.0), Vector2(88.0, 1417.0)]]
	for z: float in [1349.0, 1371.75, 1394.25, 1417.0]:
		trajets.append([Vector2(23.0, z), Vector2(152.0, z)])
	var essais := 0
	for t: Array in trajets:
		var long: float = (t[0] as Vector2).distance_to(t[1])
		for i in ceili(long) + 1:
			var p: Vector2 = (t[0] as Vector2).move_toward(t[1], i)
			q.transform = Transform3D(Basis(), Vector3(p.x, 0.9, p.y))
			essais += 1
			if not espace.intersect_shape(q, 1).is_empty():
				erreurs.append("bloqué en (%.0f, %.0f)" % [p.x, p.y])
	# les haies : rien sur les chaussées, et des feuilles seulement autour du joueur
	for h: Array in reg.haies:
		if not reg.reseau.plus_proche(h[0].x, h[0].y, 0.3).is_empty():
			erreurs.append("haie sur la chaussée en %s" % h[0])
	var cam := Vector3(0.0, 1.7, 1400.0)
	var v: Verdure = jeu.ville.verdure
	for i in 200:
		v.suivre_camera(cam)
	var n := v._semis[0].multimesh.visible_instance_count
	if n < 20 or n > 1600:
		erreurs.append("%d morceaux de haie garnis" % n)
	return [erreurs.is_empty(), "%d positions sondées, %d morceaux de haie dont %d garnis autour du joueur%s" % [essais, reg.haies.size(), n,
		"" if erreurs.is_empty() else " ; " + "; ".join(erreurs.slice(0, 8))]]


func _test_terre_pleins() -> Array:
	var reg := _regions()
	await reg.preparer_autour(1760.0, 430.0, true)
	await _images(4)
	var erreurs: Array[String] = []
	var l := TerrePleinsPort.emprises()
	for i in l.size():
		var r := l[i]
		for j in range(i + 1, l.size()):
			if r.intersects(l[j]):
				erreurs.append("%s touche %s" % [r, l[j]])
		for c in TerrePleinsPort.CUVES:
			if r.intersects(c):
				erreurs.append("%s dans les cuves %s" % [r, c])
		for b: Array in RegionPort.ENTREPOTS:
			# le bâtiment, et treize mètres de manœuvre devant ses portes
			var f := 1.0 if float(b[0]) < 1760.0 else -1.0
			var e := Rect2(b[0] - b[2] * 0.5, b[1] - b[3] * 0.5, b[2], b[3])
			if r.intersects(e.merge(Rect2(e.position + Vector2(13.0 * f, 0), e.size))):
				erreurs.append("%s contre un entrepôt %s" % [r, e])
		for z in RegionPort.ZONES:
			if r.intersects(Rect2(z.x - z.w * 0.5, z.z - z.d * 0.5, z.w, z.d).grow(6.0)):
				erreurs.append("%s contre %s" % [r, z.id])
		for p in RegionPort.PARCS:
			if r.intersects(p.grow(3.0)):
				erreurs.append("%s dans un parc à conteneurs" % r)
		var x := r.position.x
		while x <= r.end.x:
			var y := r.position.y
			while y <= r.end.y:
				if not reg.reseau.plus_proche(x, y, 0.3).is_empty():
					erreurs.append("%s sur la rue en (%.0f, %.0f)" % [r, x, y])
				y += 1.0
			x += 1.0
	# les semi-remorques garées : rien d'autre dans leur gabarit, à trente centimètres près
	var forme := BoxShape3D.new()
	var long := PoidsLourds.QUEUE + 3.0
	forme.size = Vector3(3.0, 2.4, long + 0.6)
	var requete := PhysicsShapeQueryParameters3D.new()
	requete.shape = forme
	requete.collision_mask = Outils3D.COUCHE_MURS
	var camions := 0
	for v: Dictionary in (Regions.instance.get_node("Garees") as GareesRegions).voitures:
		if not v.get("lourd", false) or v.modele.id != "tracteur" or v.x < 1500.0:
			continue
		camions += 1
		var milieu := Vector3(v.x, 1.5, v.z) + Basis(Vector3.UP, v.ry) * Vector3(0, 0, 3.0 - long * 0.5)
		requete.transform = Transform3D(Basis(Vector3.UP, v.ry), milieu)
		for h: Dictionary in jeu.get_world_3d().direct_space_state.intersect_shape(requete, 16):
			var c: CollisionObject3D = h.collider
			var f := c.shape_owner_get_owner(c.shape_find_owner(h.shape)) as Node3D
			if f.global_position.distance_to(milieu) > 0.5:
				erreurs.append("camion en (%.0f, %.0f) touché par %s" % [v.x, v.z, f.global_position])
	if camions != 5:
		erreurs.append("%d semi-remorques" % camions)
	return [erreurs.is_empty(), "%d emprises, %d semi-remorques%s" % [l.size(), camions, "" if erreurs.is_empty() else " ; " + "; ".join(erreurs.slice(0, 8))]]


func _test_places_valcombe() -> Array:
	var reg := _regions()
	await reg.preparer_autour(-1450.0, 410.0, true)
	await _images(4)
	var erreurs: Array[String] = []
	for r in PlacesValcombe.solides():
		if Monde.gene_un_acces("campagne", r):
			erreurs.append("%s gêne un accès" % r)
		for b in reg.batis:
			if b.intersects(r):
				erreurs.append("%s contre un bâtiment %s" % [r, b])
		for p: Vector2 in [r.position, r.end, r.get_center()]:
			if not reg.reseau.plus_proche(p.x, p.y, 0.3).is_empty():
				erreurs.append("%s sur une rue" % r)
	for b in reg.batis:
		if b.intersects(PlacesValcombe.PLACE) or b.intersects(PlacesValcombe.COUR):
			erreurs.append("sol sous un bâtiment %s" % b)
	# une voiture entre dans la cour depuis la rue
	var forme := BoxShape3D.new()
	forme.size = Vector3(2.2, 1.0, 2.2)
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = forme
	q.collision_mask = Outils3D.COUCHE_MURS
	for i in 24:
		q.transform = Transform3D(Basis(), Vector3(-1480.0, 0.9, 428.0 - i))
		if not jeu.get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty():
			erreurs.append("cour bloquée à z = %.0f" % (428.0 - i))
	return [erreurs.is_empty(), "%d obstacles%s" % [PlacesValcombe.solides().size(), "" if erreurs.is_empty() else " ; " + "; ".join(erreurs.slice(0, 8))]]


func _test_bords_habites() -> Array:
	var reg := _regions()
	var erreurs: Array[String] = []
	var arbres := 0
	for z: Array in [[BordsHabites.SUD, ""], [Rect2(930.0, -1582.0, 66.0, 42.0), "montagne"], [Rect2(7.0, 1226.0, 32.0, 28.0), "banlieue"], [Rect2(64.0, 1266.0, 84.0, 12.0), "banlieue"]]:
		var zone: Rect2 = z[0]
		await reg.preparer_autour(zone.get_center().x, zone.get_center().y, true)
		await _images(3)
		var solides: Array[Rect2] = BordsHabites.solides().filter(func(r: Rect2) -> bool: return zone.intersects(r))
		# les troncs aussi, lus dans la scène
		for c: CollisionShape3D in reg.find_children("*", "CollisionShape3D", true, false):
			var p := Vector2(c.global_position.x, c.global_position.z)
			if zone.has_point(p) and c.shape is BoxShape3D and (c.shape as BoxShape3D).size.is_equal_approx(Vector3(0.5, 2.6, 0.5)):
				solides.append(Rect2(p, Vector2.ZERO).grow(0.25))
				arbres += 1
		for r in solides:
			for p: Vector2 in [r.position, r.end, Vector2(r.end.x, r.position.y), Vector2(r.position.x, r.end.y), r.get_center()]:
				if not reg.reseau.plus_proche(p.x, p.y, 0.3).is_empty():
					erreurs.append("%s sur une rue" % r)
					break
			for b in reg.batis:
				if b.intersects(r) and not BordsHabites.BOUTIQUE.intersects(b):
					erreurs.append("%s contre un bâtiment %s" % [r, b])
			if z[1] == "montagne" and Monde.gene_un_acces(z[1], r):
				erreurs.append("%s devant un accès" % r)
	return [erreurs.is_empty() and arbres > 40, "%d arbres%s" % [arbres, "" if erreurs.is_empty() else " ; " + "; ".join(erreurs.slice(0, 8))]]


func _test_voies() -> Array:
	var reg := _regions()
	var espace := jeu.get_world_3d().direct_space_state
	var forme := BoxShape3D.new()
	forme.size = Vector3(1.9, 1.0, 1.9)
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = forme
	q.collision_mask = Outils3D.COUCHE_MURS
	var bloques: Array[String] = []
	var essais := 0
	var km := 0.0
	# on avance par zones (la construction suit la caméra) : on prépare autour de chaque point, puis on sonde
	for e in reg.reseau.troncons:
		if e.classe == "bretelle":
			continue
		var c: Chemin = e.chemin
		var voies: Array = Reseau.CLASSES[e.classe].voies
		var marge := 45.0 if e.classe in ["autoroute", "nationale"] else 10.0
		var s0 := marge
		var s1 := c.longueur - marge   # les bouts entrent dans les giratoires ou la ville (testés ailleurs)
		var s := s0
		var derniere := Vector2(INF, INF)
		while s < s1:
			var m := c.point(s)
			if m.distance_to(derniere) > 400.0:
				await reg.preparer_autour(m.x, m.y, true)
				await _images(2)
				derniere = m
			for v: Array in voies:
				var p := c.pos(s, float(v[0]))
				if not Regions.MONDE.has_point(p) or (absf(p.x) < 312.0 and absf(p.y) < 312.0):
					continue
				q.transform = Transform3D(Basis(), Vector3(p.x, 0.9, p.y))
				essais += 1
				if not espace.intersect_shape(q, 1).is_empty():
					bloques.append("%s (%.0f, %.0f)" % [e.id, p.x, p.y])
			s += 4.0
		km += maxf(s1 - s0, 0.0) / 1000.0
	return [bloques.is_empty() and essais > 1000, "%d positions sondées sur %.1f km de voies : %d bloquée(s)%s" % [
		essais, km, bloques.size(), "" if bloques.is_empty() else " : " + ", ".join(bloques.slice(0, 8))]]


## Mesure de temps réel : un à-coup de la machine de test (autres domaines en parallèle) ne se répète pas, une vraie
## lenteur si. On refait donc la mesure, dans une partie neuve, avant de conclure à un échec (3 essais au plus).
## Itinéraire : sortie sud de la ville (x = 0) → échangeur Centre → Les Pins, sur la voie de droite.
func _test_passage() -> Array:
	return await _passage(PackedVector2Array([Vector2(1.8, 300.0), Vector2(1.8, 392.0), Vector2(1.8, 1012.0), Vector2(1.8, 1300.0)]), "garage8")


func _test_passage_port() -> Array:
	return await _passage(PackedVector2Array([Vector2(850.0, 434.35), Vector2(1450.0, 434.35), Vector2(1950.0, 431.8)]), "garage9")


## Le relief est recalculé (fil d'arrière-plan) : c'est le premier passage d'un joueur qui est mesuré.
func _test_passage_montagne() -> Array:
	RegionMontagne._relief = {}
	return await _passage(PackedVector2Array([Vector2(850.0, -350.0), Vector2(776.0, -900.0), Vector2(790.0, -1290.0)]), "garage11")


func _passage(pts: PackedVector2Array, garage: String) -> Array:
	var r: Array = []
	var rates := ""
	for essai in 3:
		if essai > 0:
			await _nouveau_jeu()
		r = await _mesurer_passage(pts, garage)
		if r[0]:
			r[1] = "essai %d : %s%s" % [essai + 1, r[1], rates]
			break
		rates += " ; essai %d raté : %s" % [essai + 1, r[1]]
	return r


func _mesurer_passage(pts: PackedVector2Array, garage: String) -> Array:
	var reg := _regions()
	# caméra du test : le chargement par zones suit la caméra active
	var cam := Camera3D.new()
	jeu.add_child(cam)
	cam.current = true
	var c := Chemin.new(pts)
	var memoire0 := Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0
	var noeuds0 := Performance.get_monitor(Performance.OBJECT_NODE_COUNT)
	reg.tranche_max_ms = 0.0
	var v := 130.0 / 3.6
	var s := 0.0
	var pire := 0.0
	var pire_a := 0.0
	var images := 0
	var dernier := Time.get_ticks_usec()
	while s < c.longueur:
		var p := c.point(s)
		var t := c.tangente(s)
		cam.global_position = Vector3(p.x - t.x * 7.0, 2.6, p.y - t.y * 7.0)
		cam.look_at(Vector3(p.x + t.x * 20.0, 1.0, p.y + t.y * 20.0))
		await get_tree().process_frame
		var maintenant := Time.get_ticks_usec()
		var ms := (maintenant - dernier) / 1000.0
		dernier = maintenant
		images += 1
		if images > 3 and ms > pire:
			pire = ms
			pire_a = s
		s += v / 60.0
	# laisser finir ce qui est lancé
	var attente := 0
	while not reg.pret() and attente < 600:
		await get_tree().process_frame
		attente += 1
	var memoire1 := Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0
	var noeuds1 := Performance.get_monitor(Performance.OBJECT_NODE_COUNT)
	var st := reg.stats()
	var construit := Garage.de_zone(garage) != null
	# budgets : tranche de construction ≤ 12 ms (4 ms visés, une étape indivisible peut déborder), pire image ≤ 33 ms
	# (machine de test sans carte graphique ; mesure du temps du processeur par image)
	var ok: bool = st.tranche_max_ms <= 12.0 and pire <= 33.0 and construit and memoire1 - memoire0 < 300.0
	return [ok, "%.2f km en %d images (%.0f s de jeu) ; pire image %.1f ms à %.0f m ; plus longue tranche de construction %.1f ms (visé 4 ms) ; %d/%d unités prêtes ; %s construit en route : %s ; mémoire +%.0f Mo, nœuds +%d" % [
		c.longueur / 1000.0, images, images / 60.0, pire, pire_a, st.tranche_max_ms, st.construites, st.unites, garage, construit, memoire1 - memoire0, noeuds1 - noeuds0]]


## Un quartier se construit en plusieurs images : ses centaines de petites pièces ne se dessinent jamais une par une.
func _test_arrivee() -> Array:
	await _nouveau_jeu()
	var reg := _regions()
	var cam := Camera3D.new()
	jeu.add_child(cam)
	cam.current = true
	cam.global_position = Vector3(0, 3, 1400)
	var pire := 0
	var images := 0
	var calmes := 0
	while calmes < 20 and images < 6000:
		await get_tree().process_frame
		images += 1
		calmes = calmes + 1 if reg.pret() else 0
		pire = maxi(pire, _pieces_montrees(reg))
	var fin := _pieces_montrees(reg)
	var construit := Garage.de_zone("garage8") != null and Garage.de_zone("garage8").is_visible_in_tree()
	for c: Concession in get_tree().get_nodes_in_group("concessions"):
		construit = construit and (c.is_visible_in_tree() or not c.construit or not c.progressif)      # celles de la ville sont masquées, au loin
	cam.queue_free()
	return [construit and calmes >= 20 and pire <= fin + 60, "Les Pins en %d images : %d maillages montrés au plus pendant l'arrivée, %d une fois finie ; garage et concessions montrés : %s" % [images, pire, fin, construit]]


## À 130 km/h, un quartier (283 images mesurées, 400 au pire) est bâti avant de sortir de la brume : il ne surgit pas d'un coup.
func _test_surgissement() -> Array:
	await _nouveau_jeu()
	_regions()
	jeu.ciel.regler_brume(1.0)
	var bati := Regions.CHARGE - 400.0 / 60.0 * 130.0 / 3.6
	var brume: float = jeu.ciel.brume_a(bati)
	return [brume > 0.93, "bâti à %.0f m au plus tard : la brume en cache %.0f %%" % [bati, brume * 100.0]]


## Une matière qui n'apparaît qu'en région fige l'image à sa première pièce : chacune doit être éveillée d'avance (EveilMatieres).
func _test_eveil() -> Array:
	await _nouveau_jeu()
	var reg := _regions()
	var eveil := reg.get_node("EveilMatieres") as EveilMatieres
	await _images(EveilMatieres.ATTENTE * (EveilMatieres.pieces().size() + 1) + 5)
	var connues := _matieres(jeu)
	var cachees := eveil.fini and eveil.get_child_count() == EveilMatieres.pieces().size() and eveil.global_position.y < -2000.0
	for p: Vector2 in [Vector2(0, 1400), Vector2(1800, 430), Vector2(-1420, 430), Vector2(780, -1300)]:
		await reg.preparer_autour(p.x, p.y, true)
	var oubliees: Array[String] = []
	for c: String in _matieres(reg):
		if not connues.has(c):
			oubliees.append(c)
	return [cachees and oubliees.is_empty(), "%d matières connues avant de partir ; oubliées : %s ; hors de vue : %s" % [connues.size(), oubliees, cachees]]


## Programmes des pièces visibles ou non sous `racine`, avec leur forme : {« programme seul/répété »}.
func _matieres(racine: Node) -> Dictionary:
	var r := {}
	for g: Node in racine.find_children("*", "GeometryInstance3D", true, false):
		var m := (g as GeometryInstance3D).material_override as ShaderMaterial
		if m and m.shader.resource_path.begins_with("res://scripts/regions/"):
			r[m.shader.resource_path.get_file() + (" répété" if g is MultiMeshInstance3D else " seul")] = true
	return r


func _pieces_montrees(reg: Regions) -> int:
	var n := 0
	for m: Node in reg.find_children("*", "MeshInstance3D", true, false):
		if (m as MeshInstance3D).is_visible_in_tree():
			n += 1
	return n


func _test_port() -> Array:
	var reg := _regions()
	var t0 := Time.get_ticks_msec()
	await reg.preparer_autour(1800.0, 430.0, true)
	await _images(4)
	var duree := Time.get_ticks_msec() - t0
	var erreurs: Array[String] = []
	var g := Garage.de_zone("garage9")
	if g == null or g.ponts.size() != 2:
		erreurs.append("Garage du Port absent ou sans ses 2 ponts")
	var conteneurs := 0
	for n in reg.find_children("*", "MultiMeshInstance3D", true, false):
		var mmi := n as MultiMeshInstance3D
		var mat := mmi.material_override as ShaderMaterial
		if mat and mat.shader.resource_path.ends_with("conteneur.gdshader"):
			conteneurs += mmi.multimesh.instance_count
	if conteneurs < 1000:
		erreurs.append("%d conteneurs" % conteneurs)
	var h := reg.hauteur_sol(2038.0, 300.0)
	if absf(h - RegionPort.H_QUAI) > 0.001:
		erreurs.append("quai à %.2f m" % h)
	# du quai vers l'eau : arrêté tous les 10 m par le chasse-roue ; accès des lieux libres depuis leur rue
	var espace := jeu.get_world_3d().direct_space_state
	var fuites := 0
	var z := 84.0
	while z < 798.0:
		var q := PhysicsRayQueryParameters3D.create(Vector3(2044.0, 0.6, z), Vector3(2056.0, 0.6, z), Outils3D.COUCHE_MURS)
		if espace.intersect_ray(q).is_empty():
			fuites += 1
		z += 10.0
	if fuites > 0:
		erreurs.append("%d passages vers la mer" % fuites)
	for id: String in ["garage9", "pieces2", "station_port", "loge7"]:
		var zone := Monde.zone(id)
		var p: Vector2 = zone.porte
		var n: Vector2 = zone.n
		var q := PhysicsRayQueryParameters3D.create(Vector3(p.x, 1.0, p.y), Vector3(p.x - n.x * 14.0, 1.0, p.y - n.y * 14.0), Outils3D.COUCHE_MURS)
		var choc := espace.intersect_ray(q)
		if not choc.is_empty():
			erreurs.append("%s : porte gênée en (%.0f, %.0f)" % [id, choc.position.x, choc.position.z])
	return [erreurs.is_empty(), "construit en %d ms ; %d conteneurs, garage à 2 ponts, quai à %.2f m, bord de l'eau fermé, portes dégagées%s" % [
		duree, conteneurs, h, "" if erreurs.is_empty() else " ; ERREURS : " + "; ".join(erreurs)]]


## Chaque voie continue quelque part, sans saut ni demi-tour brusque, et tout le réseau se rejoint.
func _test_voies_circulation() -> Array:
	var l := VoiesRegions.liste()
	var erreurs: Array[String] = []
	var rues := 0
	for i in l.size():
		var v: Dictionary = l[i]
		if v.genre == "rue":
			rues += 1
		var fin: Vector2 = v.pts[v.pts.size() - 1]
		var porte_ville := absf(absf(fin.x) - 300.0) < 6.0 and absf(fin.y) < 6.0 or absf(absf(fin.y) - 300.0) < 6.0 and absf(fin.x) < 6.0
		if (v.suivantes as Array).is_empty() and not porte_ville:
			erreurs.append("%s sans suite en (%.0f, %.0f)" % [v.troncon, fin.x, fin.y])
		for k: int in v.suivantes:
			if (l[k].pts[0] as Vector2).distance_to(fin) > 0.5:
				erreurs.append("saut de %.1f m après %s" % [(l[k].pts[0] as Vector2).distance_to(fin), v.troncon])
	# depuis la sortie sud de la ville, on atteint toutes les files (sauf rien)
	var depart := -1
	for i in l.size():
		if l[i].troncon == "RN1" and (l[i].pts[0] as Vector2).distance_to(Vector2(0, 300)) < 5.0:
			depart = i
	var vus := {depart: true}
	var pile: Array[int] = [depart]
	while depart >= 0 and not pile.is_empty():
		for k: int in l[pile.pop_back()].suivantes:
			if not vus.has(k):
				vus[k] = true
				pile.append(k)
	var atteintes := 0
	var manquantes := {}
	for i in l.size():
		if l[i].genre != "rue":
			continue
		var debut: Vector2 = l[i].pts[0]
		if vus.has(i):
			atteintes += 1
		elif not (absf(debut.x) < 301.0 and absf(debut.y) < 301.0):
			manquantes[l[i].troncon] = true
	if not manquantes.is_empty():
		erreurs.append("inaccessibles : " + ", ".join(manquantes.keys()))
	# branchées sur le graphe de la police : du centre-ville au Quai Est, sans modifier ce module
	var rp := RoutesPolice.new()
	rp.ajouter_voies(l)
	var a := rp.proche(Vector2(-60, 3.2), PI * 0.5, 30.0)
	var b := rp.proche(Vector2(2011.8, 560.0), 0.0, 30.0)
	var chemin: Array = [] if a.is_empty() or b.is_empty() else rp.itineraire(a.voie, a.s, b.voie, b.s)
	if chemin.is_empty():
		erreurs.append("pas d'itinéraire de police du centre à Port-Neuf")
	return [erreurs.is_empty(), "%d files et %d raccords ; %d files atteintes depuis la ville ; RoutesPolice : centre → Quai Est en %d voies%s" % [
		rues, l.size() - rues, atteintes, chemin.size(), "" if erreurs.is_empty() else " ; ERREURS : " + "; ".join(erreurs.slice(0, 8))]]


func _test_valcombe() -> Array:
	var reg := _regions()
	var t0 := Time.get_ticks_msec()
	await reg.preparer_autour(-1420.0, 430.0, true)
	await _images(4)
	var duree := Time.get_ticks_msec() - t0
	var erreurs: Array[String] = []
	var g := Garage.de_zone("garage10")
	if g == null or g.ponts.size() != 2:
		erreurs.append("Garage de Valcombe absent ou sans ses 2 ponts")
	var c := reg.find_child("Concession_concess_val", true, false) as Concession
	if c == null or c.places_occasions.size() < 5:
		erreurs.append("Occasions de Valcombe absentes")
	var champs := reg.get_node_or_null("reg-campagne/Champs") as MeshInstance3D
	var surface: int = (champs.mesh as ArrayMesh).surface_get_array_len(0) / 6 if champs else 0
	if surface < 8:
		erreurs.append("%d champs" % surface)
	# les ailes du moulin et des éoliennes tournent
	var r0: float = (reg.rotors[0][0] as Node3D).rotation.z if reg.rotors.size() == 4 else 0.0
	await _images(30)
	var tourne := reg.rotors.size() == 4 and absf((reg.rotors[0][0] as Node3D).rotation.z - r0) > 0.05
	if not tourne:
		erreurs.append("ailes immobiles (%d rotors)" % reg.rotors.size())
	var espace := jeu.get_world_3d().direct_space_state
	for id: String in ["garage10", "station_val", "casse", "loge8", "concess_val"]:
		var zone := Monde.zone(id)
		var p: Vector2 = zone.porte
		var n: Vector2 = zone.n
		var q := PhysicsRayQueryParameters3D.create(Vector3(p.x, 1.0, p.y), Vector3(p.x - n.x * 9.0, 1.0, p.y - n.y * 9.0), Outils3D.COUCHE_MURS)
		var choc := espace.intersect_ray(q)
		if not choc.is_empty():
			erreurs.append("%s : porte gênée en (%.0f, %.0f)" % [id, choc.position.x, choc.position.z])
	return [erreurs.is_empty(), "construit en %d ms ; garage à 2 ponts, %d champs, %d places d'occasions, 4 rotors qui tournent, portes dégagées%s" % [
		duree, surface, c.places_occasions.size() if c else 0, "" if erreurs.is_empty() else " ; ERREURS : " + "; ".join(erreurs)]]


## La voiture traverse le péage : la barrière de sa file se lève (pas les autres), 3,40 € une seule fois ; sans argent,
## on passe sans payer. L'aire de repos se rejoint et se quitte sans obstacle.
func _test_peage_aire() -> Array:
	var reg := _regions()
	await reg.preparer_autour(0.0, 560.0, true)
	await _images(3)
	var peage := reg.find_child("Peage", true, false) as Peage
	if peage == null:
		return [false, "péage absent"]
	var erreurs: Array[String] = []
	jeu.monter(jeu.voiture)
	var passer := func() -> Array:
		var ouverte := 0.0
		var autres := 0.0
		var z := 530.0
		while z < 590.0:
			jeu.voiture.placer(Vector3(-4.35, 0, z), 0.0)
			await get_tree().process_frame
			await get_tree().process_frame
			if z > 548.0 and z < 556.0:
				ouverte = maxf(ouverte, absf(peage.bras[0].rotation.z))
			for i: int in [1, 2, 3]:
				autres = maxf(autres, absf(peage.bras[i].rotation.z))
			z += 0.25
		return [ouverte, autres]
	Partie.argent = 100.0
	var b: Array = await passer.call()
	var paye := 100.0 - Partie.argent
	if absf(paye - Peage.PRIX) > 0.001:
		erreurs.append("payé %.2f €" % paye)
	if b[0] < 1.0 or b[1] > 0.01:
		erreurs.append("barrières : %.2f rad, autres %.2f" % b)
	Partie.argent = 1.0
	jeu.voiture.placer(Vector3(-4.35, 0, 480.0), 0.0)
	await _images(4)
	await passer.call()
	if Partie.argent != 1.0:
		erreurs.append("argent %.2f € après un passage sans le sou" % Partie.argent)
	# aire de repos : entrée, parking, sortie
	await reg.preparer_autour(490.0, 470.0, true)
	await _images(3)
	var espace := jeu.get_world_3d().direct_space_state
	var forme := BoxShape3D.new()
	forme.size = Vector3(2.2, 1.0, 2.2)
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = forme
	q.collision_mask = Outils3D.COUCHE_MURS
	var trajet := Chemin.new(PackedVector2Array([Vector2(360, 437.85), Vector2(383, 441.2), Vector2(402, 450), Vector2(424, 464), Vector2(440, 485), Vector2(540, 485),
		Vector2(556, 464), Vector2(578, 450), Vector2(597, 441.2), Vector2(625, 437.85)]))
	var s := 0.0
	while s < trajet.longueur:
		var p := trajet.point(s)
		q.transform = Transform3D(Basis(), Vector3(p.x, 0.9, p.y))
		if not espace.intersect_shape(q, 1).is_empty():
			erreurs.append("aire bloquée en (%.0f, %.0f)" % [p.x, p.y])
			break
		s += 2.0
	return [erreurs.is_empty(), "péage : %.2f € une fois, barrière levée à %.0f°, autres files fermées, passage sans argent accepté ; aire de repos : %.0f m d'entrée et de sortie dégagés%s" % [
		paye, rad_to_deg(b[0]), trajet.longueur, "" if erreurs.is_empty() else " ; ERREURS : " + "; ".join(erreurs)]]


func _test_campagne() -> Array:
	var reg := _regions()
	var erreurs: Array[String] = []
	for p: Vector2 in [Vector2(-150, 700), Vector2(-720, 0), Vector2(700, 700), Vector2(850, -400), Vector2(-700, -900)]:
		await reg.preparer_autour(p.x, p.y, true)
	await _images(2)
	var cases := 0
	var champs := 0
	var hameaux := 0
	var sur_route: Array[String] = []
	for u in reg.unites:
		if u.racine == null:
			continue
		if String(u.id).begins_with("hameau-"):
			hameaux += 1
			if (u.racine as Node3D).find_children("*", "MeshInstance3D", true, false).is_empty():
				erreurs.append("%s vide" % u.id)
		if not String(u.id).begins_with("campagne-"):
			continue
		cases += 1
		champs += int(u.champs)
		var mi := (u.racine as Node3D).get_node_or_null("Champs") as MeshInstance3D
		if mi == null:
			continue
		var pts: PackedVector3Array = mi.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		# un champ = 6 sommets (coins 0, 1, 2 et 5) : ses bords restent à plus de 5 m de toute chaussée
		for k in range(0, pts.size(), 6):
			for t in 9:
				for bord: Array in [[0, 1], [1, 2], [2, 5], [5, 0]]:
					var q := pts[k + int(bord[0])].lerp(pts[k + int(bord[1])], t / 8.0)
					if not reg.reseau.plus_proche(q.x, q.z, 5.0).is_empty():
						sur_route.append("(%.0f, %.0f)" % [q.x, q.z])
	if hameaux < 2:
		erreurs.append("%d hameau(x) construit(s)" % hameaux)
	if cases < 20 or champs < cases * 5:
		erreurs.append("%d champs dans %d cases" % [champs, cases])
	if not sur_route.is_empty():
		erreurs.append("champs sur la route : " + ", ".join(sur_route.slice(0, 5)))
	# limitations sur les voies photographiées, et collines visibles hors de la ville seulement
	var limites: Array[int] = []
	for v: Vector2 in [Vector2(180, 437), Vector2(-700, -2), Vector2(846, -240)]:
		limites.append(reg.reseau.limite(v.x, v.y))
	if limites != [130, 80, 130]:
		erreurs.append("limitations %s" % str(limites))
	var horizon: Array[bool] = []
	jeu.camera.set_process(false)
	jeu.camera.set_physics_process(false)
	for p: Vector3 in [Vector3(-700, 3, -2), Vector3(0, 3, 0)]:
		jeu.camera.global_position = p
		await _images(4)
		horizon.append(reg._horizon.visible)
	if horizon != [true, false]:
		erreurs.append("horizon %s" % str(horizon))
	return [erreurs.is_empty(), "%d champs dans %d cases, %d hameaux, limitations %s, horizon hors de la ville seulement%s" % [champs, cases, hameaux, str(limites),
		"" if erreurs.is_empty() else " ; ERREURS : " + "; ".join(erreurs)]]


func _test_montagne() -> Array:
	var reg := _regions()
	RegionMontagne._relief = {}
	var t0 := Time.get_ticks_msec()
	await reg.preparer_autour(780.0, -1300.0, true)
	await _images(4)
	var duree := Time.get_ticks_msec() - t0
	var erreurs: Array[String] = []
	var g := Garage.de_zone("garage11")
	if g == null or g.ponts.size() != 2:
		erreurs.append("Garage du Col absent ou sans ses 2 ponts")
	# les routes restent à plat, la montagne monte
	var h_route := 0.0
	for e in reg.reseau.troncons:
		if not String(e.id).begins_with("MI_"):
			continue
		var ch: Chemin = e.chemin
		for s in ch.stations(5.0):
			for o: float in [-float(e.c.demi), 0.0, float(e.c.demi)]:
				var p := ch.pos(s, o)
				h_route = maxf(h_route, RegionMontagne.hauteur(p.x, p.y))
	if h_route > 0.001:
		erreurs.append("relief de %.2f m sur une route" % h_route)
	var sommet := 0.0
	for x in range(400, 1000, 10):
		for z in range(-1700, -990, 10):
			sommet = maxf(sommet, RegionMontagne.hauteur(x, z))
	if sommet < 120.0 or sommet > 260.0:
		erreurs.append("sommet à %.0f m" % sommet)
	# partout où le sol dépasse 1,5 m, un obstacle ; la mer est fermée ; les portes sont dégagées
	var espace := jeu.get_world_3d().direct_space_state
	var point := PhysicsPointQueryParameters3D.new()
	point.collision_mask = Outils3D.COUCHE_MURS
	var creux := 0
	var sondes := 0
	for x in range(405, 1000, 30):
		for z in range(-1695, -990, 30):
			if minf(minf(RegionMontagne.hauteur(x - 5, z - 5), RegionMontagne.hauteur(x + 4.9, z - 5)), minf(RegionMontagne.hauteur(x - 5, z + 4.9), RegionMontagne.hauteur(x + 4.9, z + 4.9))) > 1.5:
				sondes += 1
				point.position = Vector3(x, 1.0, z)
				if espace.intersect_point(point, 1).is_empty():
					creux += 1
	if creux > 0 or sondes < 50:
		erreurs.append("%d cases hautes non solides sur %d" % [creux, sondes])
	var fuites := 0
	for z in range(-1735, -992, 9):
		var q := PhysicsRayQueryParameters3D.create(Vector3(1002, 0.6, z), Vector3(1016, 0.6, z), Outils3D.COUCHE_MURS)
		if espace.intersect_ray(q).is_empty():
			fuites += 1
	if fuites > 0:
		erreurs.append("%d passages vers la mer" % fuites)
	for id: String in ["garage11", "station_col", "loge9"]:
		var zone := Monde.zone(id)
		var p: Vector2 = zone.porte
		var n: Vector2 = zone.n
		var q := PhysicsRayQueryParameters3D.create(Vector3(p.x, 1.0, p.y), Vector3(p.x - n.x * 9.0, 1.0, p.y - n.y * 9.0), Outils3D.COUCHE_MURS)
		var choc := espace.intersect_ray(q)
		if not choc.is_empty():
			erreurs.append("%s : porte gênée en (%.0f, %.0f)" % [id, choc.position.x, choc.position.z])
	return [erreurs.is_empty(), "construit en %d ms, relief compris ; sommet à %.0f m, routes à %.2f m ; %d cases hautes sondées, toutes solides ; bord de mer fermé ; garage à 2 ponts%s" % [
		duree, sommet, h_route, sondes, "" if erreurs.is_empty() else " ; ERREURS : " + "; ".join(erreurs)]]


func _camera(p: Vector3, cible: Vector3) -> Camera3D:
	var cam := Camera3D.new()
	jeu.add_child(cam)
	cam.current = true
	cam.global_position = p
	cam.look_at(cible)
	return cam


## 90 s simulées à l'échangeur Centre, aux Pins et au port : les voitures roulent sur leur file, sous la limite, sans se
## toucher et sans bouchon.
func _test_trafic() -> Array:
	var t: TraficRegions = jeu.get_node("TraficRegions")
	t.set_process(false)
	var erreurs: Array[String] = []
	var details: Array[String] = []
	for lieu: Array in [["échangeur Centre", Vector3(0, 3, 470)], ["Les Pins", Vector3(0, 3, 1430)], ["Port-Neuf", Vector3(1760, 3, 440)]]:
		var cam := _camera(lieu[1], lieu[1] + Vector3(10, 0, 30))
		t.vider()
		t.imposer(TraficRegions.PAR_QUALITE[3])
		var chocs := {}
		var km := 0.0
		var depasse := 0
		var giratoires := {}
		var arret_max := 0.0
		var arrets := {}
		for i in 60 * 90:
			t.etape(1.0 / 60.0)
			if i % 6:
				continue
			var l := t.voitures
			for a in l.size():
				if not l[a].on:
					arrets[a] = 0.0
					continue
				km += float(l[a].v) * 0.1 / 1000.0
				arrets[a] = float(arrets.get(a, 0.0)) + 0.1 if l[a].v < 0.3 else 0.0
				arret_max = maxf(arret_max, arrets[a])
				if float(l[a].v) * 3.6 > float(t._voies[l[a].voie].limite) + 6.0 and t._voies[l[a].voie].genre == "rue":
					depasse += 1
				if t._voies[l[a].voie].cls == "bretelle":
					giratoires[l[a].i] = true
				for b in range(a + 1, l.size()):
					if l[b].on and Vector2(l[a].x, l[a].z).distance_to(Vector2(l[b].x, l[b].z)) < 1.75:
						chocs["%d-%d" % [a, b]] = true
		var n: int = t.stats().voitures
		details.append("%s : %d voitures, %.1f km, %d passages en giratoire, %d accrochage(s), plus long arrêt %.0f s" % [lieu[0], n, km, giratoires.size(), chocs.size(), arret_max])
		if n < 12 or km < 8.0:
			erreurs.append("%s : trafic trop faible" % lieu[0])
		if chocs.size() > 0:
			erreurs.append("%s : %d accrochages" % [lieu[0], chocs.size()])
		if depasse > 20:
			erreurs.append("%s : %d excès de vitesse" % [lieu[0], depasse])
		# densité maximale : une file se forme à l'entrée des giratoires, elle doit s'écouler
		if arret_max > 30.0:
			erreurs.append("%s : arrêt de %.0f s" % [lieu[0], arret_max])
		cam.queue_free()
		await _images(1)
	return [erreurs.is_empty(), "; ".join(details) + ("" if erreurs.is_empty() else " ; ERREURS : " + "; ".join(erreurs))]


## À chaque pas, toute voiture vue à moins de 145 m existait au pas précédent au même endroit (à 2 m près), et
## inversement : elle peut changer de module à la porte, pas apparaître ni disparaître.
func _test_portes() -> Array:
	var t: TraficRegions = jeu.get_node("TraficRegions")
	var ville := jeu.get_node("Circulation") as Circulation
	t.set_process(false)
	ville.auto = false
	Partie.minute = 8.0 * 60.0
	jeu.camera.set_process(false)
	jeu.camera.set_physics_process(false)
	jeu.descendre()
	var erreurs: Array[String] = []
	var details: Array[String] = []
	var accrochages := {}
	# [position, regard] : aux quatre portes, dehors vers la ville, dedans vers la nationale, au coin des rues sans suite
	for vue: Array in [[Vector3(9, 2, 345), Vector3(0, 0, -1)], [Vector3(9, 2, 230), Vector3(0, 0, 1)], [Vector3(340, 2, 9), Vector3(-1, 0, 0)],
			[Vector3(-250, 2, 9), Vector3(-1, 0, 0)], [Vector3(9, 2, -335), Vector3(0.3, 0, 1)], [Vector3(141, 2, 200), Vector3(0, 0, 1)]]:
		var p: Vector3 = vue[0]
		var regard := (vue[1] as Vector3).normalized()
		jeu.camera.global_position = p
		jeu.camera.look_at(p + regard)
		jeu.pieton.global_position = Vector3(p.x, 0, p.z)
		ville.vider()
		t.vider()
		ville.imposer_densite(0, 30)
		t.imposer(20)
		var passages := 0
		var avant: Array[Vector2] = []
		var vus := 0
		for i in 30 * 90:
			var hors := _nombre(t.voitures)
			ville.etape(1.0 / 30.0)
			passages += maxi(0, _nombre(t.voitures) - hors)
			hors = _nombre(ville.voitures)
			t.etape(1.0 / 30.0)
			passages += maxi(0, _nombre(ville.voitures) - hors)
			var ici: Array[Vector2] = []
			var aux_portes: Array[Dictionary] = []
			for c: Dictionary in ville.voitures + t.voitures:
				if c.on:
					ici.append(Vector2(c.x, c.z))
					if absf(maxf(absf(c.x), absf(c.z)) - Circulation.PORTE) < 45.0:
						aux_portes.append(c)
			for a in aux_portes.size():
				for b in range(a + 1, aux_portes.size()):
					var ca := aux_portes[a]
					var cb := aux_portes[b]
					if Vector2(ca.x - cb.x, ca.z - cb.z).length() < 6.0 and Circulation._chevauchent(ca, cb):
						var qui := "%d%s-%d%s" % [ca.i, "r" if ca.has("gab") else "v", cb.i, "r" if cb.has("gab") else "v"]
						if not accrochages.has(qui):
							accrochages[qui] = "accrochage %s en (%.0f, %.0f)" % [qui, ca.x, ca.z]
			if i > 30:
				var o := Vector2(p.x, p.z)
				for sens: Array in [[ici, avant, "apparaît"], [avant, ici, "disparaît"]]:
					for q: Vector2 in sens[0]:
						var d := q - o
						if d.length() > 145.0 or d.normalized().dot(Vector2(regard.x, regard.z)) < 0.45:
							continue
						vus += 1
						if not (sens[1] as Array).any(func(r: Vector2) -> bool: return r.distance_to(q) < 2.0):
							erreurs.append("%s en (%.0f, %.0f), à %.0f m" % [sens[2], q.x, q.y, d.length()])
			avant = ici
		details.append("%d" % passages)
		if vus < 1000 and p.x != 141.0:   # la rue sans suite est calme
			erreurs.append("presque personne à voir en (%.0f, %.0f)" % [p.x, p.z])
	erreurs.append_array(accrochages.values())
	if details.all(func(n: String) -> bool: return n == "0"):
		erreurs.append("aucune voiture n'a passé une porte")
	return [erreurs.is_empty(), "6 points de vue, 90 s chacun ; voitures passées d'un côté à l'autre : %s%s" % [", ".join(details),
		"" if erreurs.is_empty() else " ; %d ERREURS : " % erreurs.size() + "; ".join(erreurs.slice(0, 8))]]


## Le joueur roule sur l'A1 et l'A4 au milieu du trafic, à droite, à gauche ou à cheval, à des allures différentes ; il
## freine derrière plus lent que lui. Ni contact, ni voiture qui se rabat devant lui de trop près.
func _test_depassements() -> Array:
	var t: TraficRegions = jeu.get_node("TraficRegions")
	t.set_process(false)
	jeu.monter(jeu.voiture)
	jeu.set_process(false)
	jeu.voiture.set_physics_process(false)
	jeu.voiture.set_process(false)
	var ph := jeu.voiture.physique
	var erreurs := {}
	var doubles := 0
	var camions := 0
	var trajets := 0
	# [tronçon, file de gauche ?, écart à la file, allure m/s]
	for essai: Array in [["A1", false, 0.0, 30.0], ["A1", true, 0.0, 34.0], ["A4", false, 0.0, 22.0], ["A4", true, 0.0, 27.0], ["A4", false, -1.7, 25.0], ["A1", true, 0.0, 14.0],
			["A3", false, 0.0, 25.0], ["A3", true, 0.0, 36.0]]:
		var voie := -1
		for i: int in (t._file_droite if essai[1] else t._file_gauche):
			if String(t._voies[i].troncon).begins_with(essai[0]):
				voie = i
		trajets += 1
		t.vider()
		t.imposer(TraficRegions.PAR_QUALITE[3])
		var s := 60.0
		var v: float = essai[3]
		var cam := _camera(Vector3.ZERO, Vector3(0, 0, 10))
		var avant := t.depassements
		var i := 0
		while s < t._longueur(voie) - 60.0 and i < 60 * 80:
			i += 1
			var q := t._au(voie, s)
			var tg: Vector2 = q[1]
			var p: Vector2 = q[0] + Vector2(-tg.y, tg.x) * float(essai[2])
			# le joueur ne percute pas ce qui est devant lui
			var libre := INF
			for c in t.voitures:
				if c.on:
					var d := Vector2(c.x, c.z) - p
					if absf(d.dot(Vector2(-tg.y, tg.x))) < 2.4 and d.dot(tg) > 0.0:
						libre = minf(libre, d.dot(tg) - float(c.L) * 0.5 - maxf(0.0, float(c.queue) - 3.0) - 2.2)
			v = move_toward(v, clampf(sqrt(2.0 * 4.0 * maxf(0.0, libre - 6.0)), 0.0, essai[3]) if libre < 120.0 else float(essai[3]), 7.0 / 60.0)
			s += v / 60.0
			ph.ry = atan2(tg.x, tg.y)
			ph.u = v
			jeu.voiture.global_position = Vector3(p.x, 0, p.y)
			cam.global_position = Vector3(p.x, 3, p.y) - Vector3(tg.x, 0, tg.y) * 6.0
			cam.look_at(Vector3(p.x, 1, p.y) + Vector3(tg.x, 0, tg.y) * 20.0)
			var files := {}
			for c in t.voitures:
				files[c.i] = c.change if c.on else -1.0
			t.etape(1.0 / 60.0)
			var moi := {"x": p.x, "z": p.y, "ry": ph.ry, "L": 4.3, "W": 1.8}
			for c in t.voitures:
				if not c.on:
					continue
				var d := Vector2(c.x, c.z) - p
				if c.change != files[c.i] and c.change == t._temps and absf(d.dot(tg)) < 11.0 and absf(t._projeter(c.voie, p)[1]) < 3.2:
					erreurs["%s : déboîte à %.1f m du joueur" % [essai[0], d.length()]] = true
				if d.length() < 9.0 and Circulation._chevauchent(moi, c):
					erreurs["%s, file %s : contact avec %s (décalage %.1f, %.0f m/s, joueur %.0f)" % [essai[0], "gauche" if essai[1] else "droite", c.modele.id, c.decal, c.v, v]] = true
				if c.queue > 0.0 and Vector2(c.rx, c.rz).distance_to(p) < 12.0 and Circulation._chevauchent(moi, {"x": c.rx, "z": c.rz, "ry": c.rry, "L": PoidsLourds.L_REMORQUE, "W": 2.5}):
					erreurs["%s : contact avec une remorque" % essai[0]] = true
			if i % 10 == 0:
				var l := t.voitures.filter(func(c: Dictionary) -> bool: return c.on)
				camions = maxi(camions, l.filter(func(c: Dictionary) -> bool: return c.modele.body == "camion").size())
				for a in l.size():
					for k in range(a + 1, l.size()):
						if Vector2(l[a].x - l[k].x, l[a].z - l[k].z).length() < 9.0 and Circulation._chevauchent(l[a], l[k]):
							erreurs["%s : accrochage %s / %s (décalages %.1f, %.1f)" % [essai[0], l[a].modele.id, l[k].modele.id, l[a].decal, l[k].decal]] = true
		doubles += t.depassements - avant
		cam.queue_free()
		await _images(1)
	if doubles < 10:
		erreurs["seulement %d dépassements" % doubles] = true
	if camions < 2:
		erreurs["seulement %d camion(s) à la fois" % camions] = true
	return [erreurs.is_empty(), "%d trajets sur l'autoroute, %d dépassements autour du joueur, jusqu'à %d camions à la fois%s" % [trajets, doubles, camions,
		"" if erreurs.is_empty() else " ; %d ERREURS : " % erreurs.size() + "; ".join(erreurs.keys().slice(0, 8))]]


func _nombre(l: Array[Dictionary]) -> int:
	return l.reduce(func(n: int, c: Dictionary) -> int: return n + (1 if c.on else 0), 0)


func _test_trafic_joueur() -> Array:
	var t: TraficRegions = jeu.get_node("TraficRegions")
	t.set_process(false)
	t.imposer(0)
	t.vider()
	var erreurs: Array[String] = []
	# sans file voisine, on ne peut pas doubler : on s'arrête derrière (les dépassements ont leur propre test)
	t._file_gauche.clear()
	t._file_droite.clear()
	# file de droite de l'A1 vers le sud ; la voiture du joueur y est arrêtée, une autre arrive à 120 km/h
	var voie := -1
	for i in t._voies.size():
		if t._voies[i].troncon == "A1" and t._voies[i].pts[0].y < 600.0 and voie < 0:
			voie = i
	var q := t._au(voie, 300.0)
	jeu.monter(jeu.voiture)
	jeu.voiture.placer(Vector3(q[0].x, 0, q[0].y), atan2(q[1].x, q[1].y))
	var cam := _camera(Vector3(q[0].x, 4, q[0].y - 20), Vector3(q[0].x, 1, q[0].y))
	var c := t.poser(voie, 130.0, 33.0)
	for i in 60 * 14:
		t.etape(1.0 / 60.0)
	var ecart := Vector2(c.x, c.z).distance_to(q[0])
	if c.v > 0.1 or ecart < 3.8 or ecart > 12.0:
		erreurs.append("arrêt à %.1f m, %.1f m/s" % [ecart, c.v])
	# choc : le joueur percute la voiture arrêtée, l'impulsion est rendue
	var p := jeu.voiture.physique
	var avant := p.u
	p.u = -8.0
	var vitesse := t.choc_joueur(c.i, p, Vector3(q[1].x, 0, q[1].y), Vector3(c.x, 0.5, c.z) + Vector3(q[1].x, 0, q[1].y) * 2.0, jeu.voiture.global_position)
	if vitesse < 2.0 or absf(p.u) > 7.0 or c.attente < 2.0:
		erreurs.append("choc %.1f m/s, joueur à %.1f m/s" % [vitesse, p.u])
	# qui est fautif ? elle fonce sur le joueur : pas lui ; il la percute à l'arrêt : lui ; la voiture d'un client : personne
	var fautes := []
	var lire := func(nom: String, d: Dictionary) -> void:
		if nom == "circulation:choc":
			fautes.append(d.faute)
	Partie.evenement.connect(lire)
	var sens := Vector2(sin(c.ry), cos(c.ry))
	var cap_avant := p.ry
	var attente: float = c.attente
	for cas: Array in [[12.0, 3.0], [0.0, 8.0]]:
		c.v = cas[0]
		p.ry = c.ry + PI
		p.u = cas[1]
		t.choc_joueur(c.i, p, Vector3(sens.x, 0, sens.y), Vector3(c.x + sens.x * 2.2, 0.5, c.z + sens.y * 2.2), Vector3(c.x + sens.x * 4.4, 0, c.z + sens.y * 4.4))
	var client := PhysiqueVoiture.new()
	client.ry = c.ry + PI
	client.u = 8.0
	t.choc_joueur(c.i, client, Vector3(sens.x, 0, sens.y), Vector3(c.x + sens.x * 2.2, 0.5, c.z + sens.y * 2.2), Vector3(c.x + sens.x * 4.4, 0, c.z + sens.y * 4.4))
	Partie.evenement.disconnect(lire)
	# police plus douce, en région aussi : un accrochage n'ouvre rien, un vrai choc si
	var inf := (jeu.get_node("Police") as Police).infractions
	var ouverts := []
	(jeu.get_node("Police") as Police).active = true
	for u: float in [3.0, 8.0]:
		inf._choc = {}
		c.v = 0.0
		p.ry = c.ry + PI
		p.u = u
		t.choc_joueur(c.i, p, Vector3(sens.x, 0, sens.y), Vector3(c.x + sens.x * 2.2, 0.5, c.z + sens.y * 2.2), Vector3(c.x + sens.x * 4.4, 0, c.z + sens.y * 4.4))
		ouverts.append(not inf._choc.is_empty())
	inf._choc = {}
	if ouverts != [false, true]:
		erreurs.append("accrochage puis vrai choc : %s" % [ouverts])
	if fautes != [false, true]:
		erreurs.append("fautes %s au lieu de [false, true]" % [fautes])
	p.ry = cap_avant
	p.w = 0.0
	p.r = 0.0
	c.v = 0.0
	c.attente = attente
	p.u = avant
	# le joueur s'en va : la voiture repart
	jeu.voiture.placer(Vector3(0, 0, 0), 0.0)
	for i in 60 * 8:
		t.etape(1.0 / 60.0)
	if c.on and c.v < 5.0:
		erreurs.append("ne repart pas (%.1f m/s)" % c.v)
	# coût avec le maximum de voitures
	t.imposer(TraficRegions.PAR_QUALITE[3])
	for i in 600:
		t.etape(1.0 / 60.0)
	var t0 := Time.get_ticks_usec()
	for i in 600:
		t.etape(1.0 / 60.0)
	var ms := (Time.get_ticks_usec() - t0) / 600000.0
	if ms > 2.0:
		erreurs.append("%.2f ms par image" % ms)
	var n: int = t.stats().voitures
	cam.queue_free()
	return [erreurs.is_empty(), "arrêt à %.1f m derrière le joueur ; choc à %.0f km/h rendu ; repart ensuite ; %.2f ms par image avec %d voitures%s" % [
		ecart, vitesse * 3.6, ms, n, "" if erreurs.is_empty() else " ; ERREURS : " + "; ".join(erreurs)]]


## Grille de 2 m, disque de 1,1 m de rayon (une voiture) : tout ce qui est libre près d'une haie communique avec le dehors.
func _test_enclos() -> Array:
	var reg := _regions()
	const PAS := 2.0
	const COTE := 400
	var libres := 0
	var fautes: Array[String] = []
	var espace := jeu.get_world_3d().direct_space_state
	var q := PhysicsShapeQueryParameters3D.new()
	var disque := CylinderShape3D.new()
	disque.radius = 1.1
	disque.height = 1.0
	q.shape = disque
	q.collision_mask = Outils3D.COUCHE_MURS
	for coin: Vector2 in [Vector2(-1790, 30), Vector2(-990, 260), Vector2(-400, 1030)]:
		for d: Vector2 in [Vector2(200, 200), Vector2(600, 200), Vector2(200, 600), Vector2(600, 600)]:
			await reg.preparer_autour(coin.x + d.x, coin.y + d.y, true)
		await get_tree().physics_frame
		await get_tree().physics_frame
		var grille := PackedByteArray()          # 0 libre, 1 plein, 2 déjà vu
		grille.resize(COTE * COTE)
		for k in COTE * COTE:
			q.transform.origin = Vector3(coin.x + (k % COTE + 0.5) * PAS, 0.9, coin.y + (k / COTE + 0.5) * PAS)
			if not espace.intersect_shape(q, 1).is_empty():
				grille[k] = 1
		for depart in COTE * COTE:
			if grille[depart] != 0:
				continue
			var pile := PackedInt32Array([depart])
			grille[depart] = 2
			var n := 0
			var somme := Vector2.ZERO
			var sortie := false
			while not pile.is_empty():
				var c := pile[pile.size() - 1]
				pile.resize(pile.size() - 1)
				var i := c % COTE
				var j := c / COTE
				n += 1
				somme += coin + Vector2(i, j) * PAS
				if i == 0 or j == 0 or i == COTE - 1 or j == COTE - 1:
					sortie = true
					continue
				for v: int in [c + 1, c - 1, c + COTE, c - COTE]:
					if grille[v] == 0:
						grille[v] = 2
						pile.append(v)
			libres += n
			var centre := somme / n
			if sortie or n < 5 or reg.reseau.giratoires.any(func(g: Dictionary) -> bool: return centre.distance_to(Vector2(g.cx, g.cz)) < 5.0):
				continue
			for lot: Array in reg.haies_hautes:
				for i in range(0, (lot[0] as PackedVector2Array).size(), 2):
					if centre.distance_to(Geometry2D.get_closest_point_to_segment(centre, lot[0][i], lot[0][i + 1])) < 20.0:
						fautes.append("%d m² fermés en %s" % [n * 4, centre])
						break
				if not fautes.is_empty() and fautes[-1].ends_with(str(centre)):
					break
	return [fautes.is_empty() and libres > 200000, "%.1f km² libres ; %d enclos %s" % [libres * 4 / 1e6, fautes.size(), fautes.slice(0, 5)]]


func _test_camera_haies() -> Array:
	var reg := _regions()
	await reg.preparer_autour(-1420.0, 430.0, true)
	await reg.preparer_autour(0.0, 300.0, true)
	await _images(3)
	var cam := jeu.camera
	var v := jeu.voiture
	cam.changer_mode("poursuite")
	var essais := [0, 0]
	var faux: Array[String] = []
	for lot: Array in reg.haies_hautes:
		for i in range(0, (lot[0] as PackedVector2Array).size(), 2):
			var a: Vector2 = lot[0][i]
			var b: Vector2 = lot[0][i + 1]
			var ville := maxf(absf(a.x), absf(a.y)) < 345.0
			if essais[int(ville)] >= 30 or a.distance_to(b) < 12.0:
				continue
			essais[int(ville)] += 1
			var larg: float = lot[1][i / 2 * 5 + 1]
			var n := (b - a).normalized().orthogonal()
			var p := (a + b) * 0.5 + n * (larg * 0.5 + 3.0)
			v.placer(Vector3(p.x, 0, p.y), atan2(n.x, n.y))          # la haie dans le dos
			cam._initialise = false
			await get_tree().physics_frame
			for k in 3:
				cam._poursuite(1.0 / 60.0)
			var c := Vector2(cam.global_position.x, cam.global_position.z)
			if c.distance_to(Geometry2D.get_closest_point_to_segment(c, a, b)) < larg * 0.4:
				faux.append("caméra en %s" % c)
	# un camion arrêté juste derrière : la caméra reste devant sa caisse
	var camion := StaticBody3D.new()
	camion.collision_layer = Outils3D.COUCHE_VOITURES
	var caisse := CollisionShape3D.new()
	caisse.shape = BoxShape3D.new()
	(caisse.shape as BoxShape3D).size = Vector3(2.5, 4.0, 12.0)
	camion.add_child(caisse)
	jeu.add_child(camion)
	camion.global_position = Vector3(900.0, 2.0, 700.0 - 2.5 - 1.5 - 6.0)
	v.placer(Vector3(900.0, 0, 700.0), 0.0)
	cam._initialise = false
	await get_tree().physics_frame
	await get_tree().physics_frame
	for k in 3:
		cam._poursuite(1.0 / 60.0)
	if cam.global_position.z < 700.0 - 4.0:
		faux.append("caméra dans le camion (%.1f m derrière)" % (700.0 - cam.global_position.z))
	camion.queue_free()
	v.placer(Vector3(0, 0, Ville.VOIE), 0.0)
	return [faux.is_empty() and essais[0] >= 20 and essais[1] >= 20, "%d haies de campagne, %d en bord de ville ; %d fautes %s" % [essais[0], essais[1], faux.size(), faux.slice(0, 4)]]


func _test_massif_ferme() -> Array:
	await _regions().preparer_autour(700.0, -1300.0, true)
	var r := RegionMontagne.RELIEF
	var pire := 0.0
	var sommet := 0.0
	for t in 101:
		var u := t / 100.0
		for p: Vector2 in [Vector2(r.position.x + 0.1, lerpf(r.position.y, r.end.y, u)), Vector2(lerpf(r.position.x, r.end.x, u), r.position.y + 0.1), Vector2(lerpf(r.position.x, r.end.x, u), r.end.y - 0.1)]:
			if r.has_point(p):
				pire = maxf(pire, RegionMontagne.hauteur(p.x, p.y))
		for v in 21:
			sommet = maxf(sommet, RegionMontagne.hauteur(lerpf(r.position.x + 1.0, r.end.x - 1.0, u), lerpf(r.position.y + 1.0, r.end.y - 1.0, v / 20.0)))
	return [pire < 0.6 and sommet > 90.0, "%.1f m au plus sur les bords, %.0f m au sommet" % [pire, sommet]]


func _test_retroreflexion() -> Array:
	var v := jeu.voiture
	var releves: Array[float] = []
	var avant := Partie.minute
	for cas: Array in [[1380.0, true], [1380.0, false], [720.0, true]]:
		Partie.minute = cas[0]
		jeu.ciel.regler_heure(cas[0])
		if cas[1] and jeu.mode != "volant":
			jeu.monter(v)
		elif not cas[1] and jeu.mode == "volant":
			v.placer(Vector3(0, 0, Ville.VOIE), 0.0)
			jeu.descendre()
		await _images(40)
		releves.append(float(RouteMaillage.materiau_route.get_shader_parameter("retro")))
	Partie.minute = avant
	jeu.ciel.regler_heure(avant)
	return [releves[0] > 0.9 and releves[1] == 0.0 and releves[2] < 0.05, "nuit au volant, nuit à pied, jour : %s" % [releves]]


## Le minimum de sept essais par case (une machine occupée ne l'est pas à chaque fois), routes cherchées à neuf comme à la première visite.
func _test_cases_campagne() -> Array:
	var reg := _regions()
	var v := jeu.ville.verdure
	var pire := 0.0
	var ou := Vector2i.ZERO
	var feuilles := 0
	var cases := 0
	for centre: Vector2 in [Vector2(-1420, 430), Vector2(0, 1300), Vector2(500, -900), Vector2(480, 480), Vector2(-700, 300)]:
		await reg.preparer_autour(centre.x, centre.y, true)
		v._lire_les_regions()
		var c := Verdure._case_de(centre)
		for i in range(-14, 15, 2):
			for j in range(-14, 15, 2):
				var k := c + Vector2i(i, j)
				var ms := INF
				var t: Array[PackedFloat32Array] = []
				for essai in 7:
					v._routes.erase(k)
					var debut := Time.get_ticks_usec()
					t = v._semer(k)
					ms = minf(ms, (Time.get_ticks_usec() - debut) / 1000.0)
					if ms < 0.5:
						break
				cases += 1
				feuilles += t[1].size() / 16
				if ms > pire:
					pire = ms
					ou = k
	return [pire < 4.0 and feuilles > 1000, "%d cases, %d arbustes ; la plus longue %.2f ms en %s" % [cases, feuilles, pire, ou]]


## Haies, lisières et petits bois (Bocage) : ils ferment la vue partout à la campagne, sans rien barrer.
func _test_plan_moyen() -> Array:
	var reg := _regions()
	for x: float in [-1600.0, -800.0, 0.0, 800.0, 1600.0]:
		for z: float in [-700.0, 0.0, 700.0, 1400.0]:
			await reg.preparer_autour(x, z, true)
			await _images(2)
	var batis: Array[Rect2] = reg.batis.duplicate()
	batis.append_array(jeu.ville.emprises)
	var rng := RandomNumberGenerator.new()
	rng.seed = 250
	var bons := 0
	var total := 0
	var somme := 0.0
	while total < 120:
		var p := Vector2(rng.randf_range(-1700.0, 1500.0), rng.randf_range(-600.0, 1700.0))
		if not reg.reseau.plus_proche(p.x, p.y, 2.0).is_empty() or batis.any(func(r: Rect2) -> bool: return r.has_point(p)):
			continue
		var c := Bocage.horizon_coupe(p, batis)
		total += 1
		somme += c
		bons += 1 if c >= 0.75 else 0
	var fautes: Array[String] = []
	var l := reg.rideaux
	for i in range(0, l.size(), 2):
		for t: float in [0.0, 0.25, 0.5, 0.75, 1.0]:
			var p := l[i].lerp(l[i + 1], t)
			if not reg.reseau.plus_proche(p.x, p.y, 1.0).is_empty():
				fautes.append("haie sur une route en %s" % p)
			elif batis.any(func(r: Rect2) -> bool: return r.has_point(p)):
				fautes.append("haie dans un bâtiment en %s" % p)
	# plus près en Moyenne et en Basse ; revenu en Haute, tout revient, d'où que l'on vienne
	var portees: Array[float] = []
	var haie := get_tree().get_first_node_in_group(&"bocage") as MeshInstance3D
	var ou := haie.get_aabb().get_center()
	jeu.camera.global_position = Vector3(ou.x, 2.0, ou.z)
	for q: int in [2, 1, 0, 2, 0, 1, 2]:
		Reglages.modifier("qualite", q)
		await _images(40)
		portees.append(haie.visibility_range_end)
	if portees[1] >= portees[0] or portees[2] >= portees[1] or portees[3] != portees[0] or portees[4] != portees[2] or portees[5] != portees[1] or portees[6] != portees[0]:
		fautes.append("portées %s" % [portees])
	# Regions raccourcit aussi les haies en Basse, morceau par morceau : deux allers et retours les laissent comme au départ
	var u: Dictionary = Regions.instance.unites.filter(func(x: Dictionary) -> bool: return x.etat == "pret" and (x.racine as Node).find_child("Bocage", true, false) != null)[0]
	var haies := (u.racine as Node).find_child("Bocage", true, false) as MeshInstance3D
	var portee := haies.visibility_range_end
	for q: int in [0, 1, 0, 2]:
		Bocage.regler_qualite(get_tree(), q)
		Regions.instance._alleger(u, q == 0)
		if q > 0 and not is_equal_approx(haies.visibility_range_end, portee * Bocage.PORTEES[q]):
			fautes.append("haies à %.0f m en qualité %d, au lieu de %.0f" % [haies.visibility_range_end, q, portee * Bocage.PORTEES[q]])
	return [bons >= total * 0.9 and fautes.is_empty(), "%d points sur %d au moins aux trois quarts, %.0f %% en moyenne ; %d haies, %d mal placées%s" % [
		bons, total, somme / total * 100.0, l.size() / 2, fautes.size(), "" if fautes.is_empty() else " : " + ", ".join(fautes.slice(0, 6))]]


## Port, corniche, montagne, banlieue, villages : leurs propres commerces, tournés vers une rue ; aucune table, aucun banc sur une
## chaussée ; des gens assis quand le joueur est là (les mêmes que ceux de la ville, qui s'est vidée).
func _test_commerces() -> Array:
	var reg := _regions()
	var c := jeu.get_node("Circulation") as Circulation
	c.auto = false
	c.imposer_densite(5, 0)
	Partie.minute = 11.0 * 60.0
	var erreurs: Array[String] = []
	var bilan: Array[String] = []
	for lieu: Array in [["Port-Neuf", Vector2(1660, 430)], ["Les Pins", Vector2(0, 1350)], ["Valcombe", Vector2(-1420, 430)], ["Port-Mistral", Vector2(985, -1610)],
			["le col", Vector2(780, -1020)], ["Les Tilleuls", Vector2(-660, 0)], ["Saint-Aubin", Vector2(-150, 690)]]:
		var ici: Vector2 = lieu[1]
		await reg.preparer_autour(ici.x, ici.y, true)
		var genres := {}
		for q in reg.places():
			if Vector2(q.pos.x, q.pos.z).distance_to(ici) < 260.0:
				genres[q.genre] = int(genres.get(q.genre, 0)) + 1
				var pr := reg.reseau.plus_proche(q.pos.x, q.pos.z)
				if not pr.is_empty() and absf(float(pr.get("o", 0.0))) < (3.6 if pr.classe == "rue" else float(pr.demi)):
					erreurs.append("%s : %s sur la chaussée" % [lieu[0], q.genre])
		if int(genres.get("terrasse", 0)) < 2 or genres.size() < 2:
			erreurs.append("%s : places %s" % [lieu[0], genres])
		var foyer := Vector2.INF
		for q in reg.places():
			if q.genre == "terrasse" and (foyer == Vector2.INF or Vector2(q.pos.x, q.pos.z).distance_to(ici) < foyer.distance_to(ici)):
				foyer = Vector2(q.pos.x, q.pos.z)
		c.joueur_fixe = Vector3(foyer.x, 0, foyer.y)
		for k in 20:
			c.etape(0.05)
		var assis := c.habitues.assis()
		if assis < 1:
			erreurs.append("%s : personne" % lieu[0])
		bilan.append("%s %s, %d présents" % [lieu[0], genres, assis])
	var ids := {}
	for q in reg.places():
		if ids.has(q.id):
			erreurs.append("deux places au même endroit : %s" % q.pos)
		ids[q.id] = true
	c.joueur_fixe = Vector3.INF
	c.vider()
	c.auto = true
	return [erreurs.is_empty(), "%s%s" % [" ; ".join(bilan), "" if erreurs.is_empty() else " ; ERREURS : " + "; ".join(erreurs)]]


## Herbes, talus et panneaux restent hors de toutes les chaussées et accotements ; les talus retombent à zéro aux échangeurs et
## aux ouvertures des glissières ; ils n'ajoutent aucun bloc solide.
func _test_abords() -> Array:
	var reg := _regions()
	var erreurs: Array[String] = []
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var touffes := 0
	var talus_m := 0.0
	var haut := 0.0
	for e in reg.reseau.troncons:
		if not e.classe in ["autoroute", "nationale", "dep"]:
			continue
		var mal := 0
		var s := 0.0
		while s < float(e.longueur):
			for t: Transform3D in AbordsRoute.touffes_de(e, s, minf(s + 45.0, e.longueur), rng, reg)[0]:
				touffes += 1
				if not reg.reseau.plus_proche(t.origin.x, t.origin.z).is_empty():
					mal += 1
			s += 45.0
		if mal > 0:
			erreurs.append("%s : %d touffes sur une route" % [e.id, mal])
		if e.classe != "autoroute":
			continue
		for sd: float in [-1.0, 1.0]:
			s = 0.0
			while s <= float(e.longueur):
				var h := AbordsRoute.hauteur_talus(e, s, sd, reg)
				haut = maxf(haut, h)
				if h > 0.0:
					talus_m += 10.0
					var bouts := minf(s, float(e.longueur) - s)
					if bouts < 50.0:
						erreurs.append("%s : talus à %.0f m d'un échangeur" % [e.id, bouts])
					for o: float in [14.0, 16.6, 19.3]:
						var p: Vector2 = (e.chemin as Chemin).pos(s, sd * o)
						if not reg.reseau.plus_proche(p.x, p.y).is_empty():
							erreurs.append("%s : talus sur une route à %.0f m" % [e.id, s])
				s += 10.0
	if touffes < 4000 or talus_m < 2000.0 or haut > 3.01:
		erreurs.append("%d touffes, %.0f m de talus, %.1f m de haut" % [touffes, talus_m, haut])
	return [erreurs.is_empty(), "%d touffes d'herbe ; %.1f km de talus, %.1f m au plus haut%s" % [touffes, talus_m / 1000.0, haut,
		"" if erreurs.is_empty() else " ; ERREURS : " + "; ".join(erreurs.slice(0, 8))]]


## Des rayons balaient le volume de chaque enseigne (faces avant et arrière, montants et diagonales) : aucun toit ne le traverse.
func _test_enseignes() -> Array:
	var reg := _regions()
	var vues: Array[String] = []
	var erreurs: Array[String] = []
	for q in Monde.zones():
		if q.region in ["", "centre"] or q.type in ["garage", "station"] or q.has("concession"):
			continue
		await reg.preparer_autour(q.x, q.z, true)
		await _images(2)
		var e := reg.find_child("Enseigne_" + String(q.id), true, false) as Node3D
		if e == null:
			erreurs.append("%s : pas d'enseigne" % q.id)
			continue
		vues.append(q.id)
		var t: Vector3 = ((e.get_child(0) as MeshInstance3D).mesh as BoxMesh).size * 0.5
		var toits: Array[TriangleMesh] = []
		for mi: MeshInstance3D in e.get_parent().find_children("Toits_*", "MeshInstance3D", true, false):
			toits.append(mi.mesh.generate_triangle_mesh())
		var segments: Array = []
		for z: float in [-0.16, 0.04]:
			for k in 9:
				var x := t.x * (k / 4.0 - 1.0)
				segments.append([Vector3(x, -t.y, z), Vector3(x, t.y, z)])
			segments.append([Vector3(-t.x, t.y, z), Vector3(t.x, t.y, z)])
		for s: Array in segments:
			if toits.any(func(m: TriangleMesh) -> bool: return not m.intersect_segment(e.to_global(s[0]), e.to_global(s[1])).is_empty()):
				erreurs.append("%s : enseigne traversée par le toit" % q.id)
				break
	return [erreurs.is_empty() and vues.size() >= 6, "%d enseignes (%s) ; erreurs : %s" % [vues.size(), ", ".join(vues), ", ".join(erreurs) if erreurs else "aucune"]]


func _test_garees() -> Array:
	var r := {}
	await Regions.instance.preparer_autour(1590.0, 425.0, true)
	var c := jeu.get_node("Circulation") as Circulation
	c.corps.finir()
	var g := Regions.instance.get_node("Garees") as GareesRegions
	var cam := Camera3D.new()
	add_child(cam)
	cam.global_position = Vector3(1560.0, 1.7, 425.0)
	cam.look_at(Vector3(1625.0, 0.9, 418.0))
	var avant := get_viewport().get_camera_3d()
	cam.make_current()
	g.set_process(false)
	var flotte := c._flotte.map(func(m: Dictionary) -> String: return m.id)
	r.flotte = g.voitures.size() > 40 and g.voitures.all(func(v: Dictionary) -> bool: return v.get("lourd", false) or v.modele.id in flotte)
	for q in 4:
		for v in g.voitures:
			v.attend = false
		g.mettre_a_jour(cam, q)
		var vraies := g.voitures.filter(func(v: Dictionary) -> bool: return int(v.get("corps", 0)) > 0)
		var l: Array = GareesRegions.NOMBRES[q]
		r["limites_%d" % q] = range(3).all(func(f: int) -> bool: return g.lots.vraies[f] <= int(l[f][0])) and (q > 0) == (vraies.size() > 0)
		# la caisse n'est cachée que là où le vrai modèle est dessiné
		r["une_fois_%d" % q] = g.voitures.all(func(v: Dictionary) -> bool: return bool(v.get("cachee", false)) == (int(v.get("corps", 0)) > 0))
	# pas prêt : la caisse reste, même une fois le modèle prêt, tant qu'on la regarde
	var prets := CorpsVille._prets.duplicate()
	CorpsVille._prets.clear()
	g.mettre_a_jour(cam, 2)
	r.pas_prets = g.lots.vraies == [0, 0, 0] and g.voitures.all(func(v: Dictionary) -> bool: return not v.get("cachee", false))
	CorpsVille._prets.merge(prets)
	g.mettre_a_jour(cam, 2)
	r.pas_sous_les_yeux = g.lots.vraies == [0, 0, 0]
	cam.rotate_y(PI)
	g.mettre_a_jour(cam, 2)
	cam.rotate_y(PI)
	g.mettre_a_jour(cam, 2)
	r.au_retour = g.lots.vraies[2] > 0
	# caméra immobile : aucune mise à jour
	g._process(0.0)
	g.cout_ms = -1.0
	g._process(0.0)
	r.immobile = g.cout_ms == -1.0
	g.set_process(true)
	if avant:
		avant.make_current()
	cam.queue_free()
	return [r.values().all(func(x: bool) -> bool: return x), "%s ; %d voitures garées" % [r, g.voitures.size()]]


## Vu en jouant au Garage du Col : la voiture d'une cliente attendait au Garage du Coin, à 1,3 km.
func _test_garage_pas_bati() -> Array:
	var a := jeu.atelier
	var z := "garage10"
	var q := Monde.zone(z)
	if a.garages.has(z):
		return [false, "garage déjà bâti : l'essai ne prouve rien"]
	jeu.descendre()
	Partie.minute = 600.0
	Partie.temps_fige = true
	var car := jeu.get_meta("carriere") as Carriere
	car.immo.s.owned[z] = {"mode": "achat", "since": 1, "paidTo": Partie.jour, "credit": false}
	car.c.soc[z] = Societe.creer(z, "Essai", 1, {})
	car.travailler_a(z)
	var magasin := a.magasin()               # l'aide nomme un magasin de la région, pas celui de la ville
	a.stats.rendues = 5
	a.arrivees_automatiques = true
	for i in 200:
		Partie.minute += 1.0
		a._minute()
	a.arrivees_automatiques = false
	var personne: bool = a.ordres.filter(func(o: Dictionary) -> bool: return o.zone == z).is_empty()
	# une voiture sur le pont levé, une autre garée en ville par une ancienne partie
	await _regions().preparer_autour(q.entree.x, q.entree.y, true)
	await _images(3)
	var g: GarageAtelier = a.garages[z]
	var o1 := a.faire_venir_client(true, {"travaux": ["batterie"], "nom": "Batterie", "mdl": "p208", "rend": false}, z)
	var o2 := a.faire_venir_client(true, {"travaux": ["batterie"], "nom": "Batterie", "mdl": "clio4", "rend": false}, z)
	a.accepter(o1)
	a.accepter(o2)
	var p := g.ponts[0]
	a.voiture_de(o1).placer(Vector3(p.global_position.x, 0, p.global_position.z), p.global_rotation.y)
	await _images(3)
	p.regler_hauteur(PontElevateur.HAUT, a.voiture_de(o1))
	await _images(3)
	var d := a.ecrire()
	var coin: Vector3 = (a.garages["garage1"] as GarageAtelier).places[0][0]
	d.scene[o2.id].x = coin.x
	d.scene[o2.id].z = coin.z
	a._vider()
	a.garages.erase(z)                       # comme au chargement en ville
	a.lire(d)
	await _images(2)
	var d2 := a.ecrire()                     # enregistrée de nouveau avant d'y retourner : le pont reste levé
	a.garages[z] = g
	a._sur_evenement("monde:garage_construit", {"zone": z})
	await _images(3)
	var n1 := a.ordre_par_id(o1.id)
	var n2 := a.ordre_par_id(o2.id)
	var leve: bool = p.voiture == a.voiture_de(n1) and p.hauteur > 1.0 and float(d2.scene[o1.id].pont) > 0.0
	var cour: bool = g.dans_la_cour(a.voiture_de(n2).global_position)
	var clients: bool = [n1, n2].all(func(o: Dictionary) -> bool: return (a._scene[o.id].client as Node3D).global_position.distance_to(g.attente_client) < 4.0)
	Partie.temps_fige = false
	return [personne and leve and cour and clients and magasin == str(Monde.zone("casse").nom), "magasin conseillé : " + magasin + " ; personne en ville %s ; pont levé %s, voiture de la cour revenue %s, clients à leur place %s" % [personne, leve, cour, clients]]


func _test_trafic_vrais() -> Array:
	var r := {}
	var t: TraficRegions = jeu.get_node("TraficRegions")
	var c := jeu.get_node("Circulation") as Circulation
	c.corps.finir()
	t.set_process(false)
	t.vider()
	t.imposer(0)
	# une file de voitures, de 5 à 200 m devant la caméra, sur l'A1
	var voie := -1
	for i in t._voies.size():
		if t._voies[i].troncon == "A1" and t._voies[i].pts[0].y < 600.0 and voie < 0:
			voie = i
	var q := t._au(voie, 100.0)
	var u := Vector3(q[1].x, 0, q[1].y)
	var ici := Vector3(q[0].x, 1.7, q[0].y)
	var cam := _camera(ici, ici + u * 50.0)
	for k in 14:
		t.poser(voie, 106.0 + k * 14.0, 20.0, k % t._legers)
	var camion := t.poser(voie, 330.0, 20.0, t._legers)
	var legeres := t.voitures.filter(func(v: Dictionary) -> bool: return v.on and v.i != camion.i)
	var prets := CorpsVille._prets.duplicate()
	for nuit: float in [0.0, 1.0]:
		t.vrais.regler_nuit(nuit)
		for n in 4:
			t.qualite = n
			for v in legeres:
				v.attend = false
			t._dessiner()
			var simples := 0
			for g in t._legers:
				simples += t._mm[g].visible_instance_count
			var vraies: int = t.vrais.vraies.reduce(func(a: int, b: int) -> int: return a + b, 0)
			var champ := cam.get_frustum()
			var vues := legeres.filter(func(v: Dictionary) -> bool: return GareesRegions.dans(champ, Vector3(v.x, 0.8, v.z))).size()
			var l: Array = TraficRegions.NOMBRES[n]
			r["q%d_%d" % [n, int(nuit)]] = simples + vraies == vues and vues > 8 and (vraies > 0) == (n > 0) \
				and range(3).all(func(f: int) -> bool: return t.vrais.vraies[f] <= int(l[f][0])) \
				and t.vrais._halos.multimesh.visible_instance_count == (vraies * 4 + t.vrais.ronds if nuit > 0.0 else 0) and (t.ombres.montrees > 0) == (n > 0)
	CorpsVille._prets.clear()
	t.qualite = 2
	t._dessiner()
	r.pas_prets = t.vrais.vraies == [0, 0, 0]
	CorpsVille._prets.merge(prets)
	t._dessiner()
	r.pas_sous_les_yeux = t.vrais.vraies == [0, 0, 0]
	t.vrais.regler_nuit(0.0)
	t.qualite = -1
	t.vider()
	t.imposer(-1)
	cam.queue_free()
	# les routes sont plates : partout où l'on roule, le relief reste sous les roues
	await Regions.instance.preparer_autour(740.0, -1250.0, true)
	var points := 0
	var haut := 0.0
	for i in t._voies.size():
		var s := 0.0
		while s < t._longueur(i):
			var p: Vector2 = t._au(i, s)[0]
			if RegionMontagne.RELIEF.has_point(p):
				points += 1
				haut = maxf(haut, RegionMontagne.hauteur(p.x, p.y))
			s += 5.0
	r.a_plat = points > 200 and haut <= TraficRegions.Y_ROUTE and Array(RegionMontagne._relief.get("H", [])).max() > 20.0
	return [r.values().all(func(x: bool) -> bool: return x), "%s ; %d points de route dans le relief, sol à %.3f m au plus" % [r, points, haut]]


func _test_camions_vrais() -> Array:
	var r := {}
	var c := jeu.get_node("Circulation") as Circulation
	c.corps.demander(CorpsLourds.IDS)
	c.corps.finir()
	var fautes: Array[String] = []
	var pire := [0, 0]
	for id: String in CorpsLourds.IDS:
		var remorque := id.begins_with("remorque")
		var l := PoidsLourds.L_REMORQUE
		var h := 4.0
		if not remorque:
			var g: Dictionary = PoidsLourds.gabarits().filter(func(x: Dictionary) -> bool: return x.id == id)[0]
			l = g.L
			h = g.H
		for k in 2:
			var m := CorpsVille.corps(id)["pres" if k == 0 else "leger"] as ArrayMesh
			var a := m.surface_get_arrays(0)
			var n: int = a[Mesh.ARRAY_INDEX].size() / 3
			pire[k] = maxi(pire[k], n)
			var b := AABB(a[Mesh.ARRAY_VERTEX][0], Vector3.ZERO)
			var roles := {}
			for i in a[Mesh.ARRAY_VERTEX].size():
				b = b.expand(a[Mesh.ARRAY_VERTEX][i])
				roles[snappedf(a[Mesh.ARRAY_COLOR][i].a, 0.01)] = true
			# le groupe froid déborde devant, au-dessus de la sellette ; les rétroviseurs sur les côtés
			if n > [6000, 1100][k] or b.end.y > h + 0.12 or b.position.y < 0.1 or b.end.x > 1.65 or b.end.z > l * 0.5 + (0.5 if remorque else 0.1) or b.position.z < -l * 0.5 - 0.1:
				fautes.append("%s %d : %d triangles, %s" % [id, k, n, b])
			if not remorque and not (roles.has(0.12) and roles.has(0.19)) or id != "tracteur" and not (roles.has(0.33) and roles.has(0.44)):
				fautes.append("%s %d : feux %s" % [id, k, roles.keys()])
	var t: TraficRegions = jeu.get_node("TraficRegions")
	t.set_process(false)
	t.vider()
	t.imposer(0)
	var voie := -1
	for i in t._voies.size():
		if t._voies[i].troncon == "A1" and t._voies[i].pts[0].y < 600.0 and voie < 0:
			voie = i
	var q := t._au(voie, 100.0)
	var ici := Vector3(q[0].x, 1.7, q[0].y)
	var cam := _camera(ici, ici + Vector3(q[1].x, 0, q[1].y) * 50.0)
	var genres := {}
	for k in 4:
		var v := t.poser(voie, 125.0 + 24.0 * k, 20.0, t._legers + (0 if k == 0 else 1))
		if v.queue > 0.0:
			genres[v.remorque.modele.id] = true
	r.genres = genres.size() == 3
	t.ombres.regler_nuit(0.0)
	Partie.minute = 12.0 * 60.0
	for n in 4:
		t.qualite = n
		t.lourds.regler_nuit(1.0)
		t._dessiner()
		var vrais: int = t.lourds.vraies[0] + t.lourds.vraies[2]
		var simples := t._mm[t._legers].visible_instance_count + t._mm[t._legers + 1].visible_instance_count + t._mm_remorques.visible_instance_count
		r["q%d" % n] = vrais + simples == 7 and (vrais == 0) == (n == 0) and t.lourds.vraies[0] <= int(TraficRegions.NOMBRES_LOURDS[n][0][0])
	r.roues = t.lourds._roues[0].multimesh.visible_instance_count + t.lourds._roues[1].multimesh.visible_instance_count == 7 * 6
	t.qualite = 2
	t._dessiner()
	r.ombre = t.ombres.boites > 0 and t.ombres.au_soleil == 0
	t.lourds.regler_nuit(0.0)
	t.qualite = -1
	t.vider()
	t.imposer(-1)
	cam.queue_free()
	return [fautes.is_empty() and r.values().all(func(x: bool) -> bool: return x), "%s ; au plus %d triangles (fin), %d (léger) ; %s" % [r, pire[0], pire[1], "aucune faute" if fautes.is_empty() else " · ".join(fautes)]]


func _test_camions_gares() -> Array:
	var r := {}
	await Regions.instance.preparer_autour(1735.0, 215.0, true)
	var c := jeu.get_node("Circulation") as Circulation
	c.corps.demander(CorpsLourds.IDS)
	c.corps.finir()
	var g := Regions.instance.get_node("Garees") as GareesRegions
	var l := g.voitures.filter(func(v: Dictionary) -> bool: return v.get("lourd", false) and v.x > 1500.0)          # ceux du port, pas ceux de l'aire de repos
	var genres := {}
	for v: Dictionary in l:
		genres[v.modele.id] = int(genres.get(v.modele.id, 0)) + 1
	r.cinq = l.size() == 10 and genres.get("tracteur") == 5 and genres.size() == 4
	r.attelees = range(l.size()).all(func(i: int) -> bool: return l[i].modele.id == "tracteur" or l.any(func(t: Dictionary) -> bool:
		return t.modele.id == "tracteur" and absf(Vector2(t.x - l[i].x, t.z - l[i].z).length() - (PoidsLourds.QUEUE - PoidsLourds.L_REMORQUE * 0.5)) < 0.01))
	g.set_process(false)
	var cam := _camera(Vector3(1748.0, 1.7, 224.0), Vector3(1736.0, 1.5, 215.0))
	for q in 4:
		for v: Dictionary in g.voitures:
			v.attend = false
		g.mettre_a_jour(cam, q)
		var fins: int = g.lourds.vraies[0]
		r["q%d" % q] = (fins > 0) == (q >= 2) and fins <= int(GareesRegions.NOMBRES_LOURDS[q][0][0]) and l.all(func(v: Dictionary) -> bool:
			return bool(v.get("cachee", false)) == (int(v.get("corps", 0)) > 0)) and l.filter(func(v: Dictionary) -> bool: return v.get("cachee", false)).size() == fins
	g.set_process(true)
	cam.queue_free()
	return [r.values().all(func(x: bool) -> bool: return x), "%s ; %s" % [r, genres]]
