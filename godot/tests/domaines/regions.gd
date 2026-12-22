extends SuiteTests
## Tests du domaine « regions » (lot 11, étape 1) : réseau de la version web (autoroute, nationales, échangeurs),
## construction à l'approche, voies dégagées, limitations, région Les Pins, pire image en passant de la ville aux Pins.


func tests() -> Array:
	return [
		["Réseau de la version web : autoroute, nationales, échangeurs", _test_reseau],
		["Limitations et route sous la voiture", _test_limites],
		["Les Pins construits à l'approche : garage, concessions, zones", _test_pins],
		["Voies dégagées : autoroute, nationales, rues des Pins", _test_voies],
		["Ville → Les Pins à 130 km/h : pire image et mémoire", _test_passage],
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
		if not e.classe in ["autoroute", "nationale", "rue"]:
			continue
		var c: Chemin = e.chemin
		var voies: Array = Reseau.CLASSES[e.classe].voies
		var marge := 10.0 if e.classe == "rue" else 45.0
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
func _test_passage() -> Array:
	var r: Array = []
	for essai in 3:
		if essai > 0:
			await _nouveau_jeu()
		r = await _mesurer_passage()
		if r[0]:
			r[1] = "essai %d : %s" % [essai + 1, r[1]]
			break
	return r


func _mesurer_passage() -> Array:
	var reg := _regions()
	# caméra du test : le chargement par zones suit la caméra active
	var cam := Camera3D.new()
	jeu.add_child(cam)
	cam.current = true
	# itinéraire : sortie sud de la ville (x = 0) → échangeur Centre → Les Pins, sur la voie de droite
	var pts := PackedVector2Array([Vector2(1.8, 300.0), Vector2(1.8, 392.0), Vector2(1.8, 1012.0), Vector2(1.8, 1300.0)])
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
	var g8 := Garage.de_zone("garage8") != null
	# budgets : tranche de construction ≤ 12 ms (4 ms visés, une étape indivisible peut déborder), pire image ≤ 33 ms
	# (machine de test sans carte graphique ; mesure du temps du processeur par image)
	var ok: bool = st.tranche_max_ms <= 12.0 and pire <= 33.0 and g8 and memoire1 - memoire0 < 300.0
	return [ok, "%.2f km en %d images (%.0f s de jeu) ; pire image %.1f ms à %.0f m ; plus longue tranche de construction %.1f ms (visé 4 ms) ; %d/%d unités prêtes ; garage8 construit en route : %s ; mémoire +%.0f Mo, nœuds +%d" % [
		c.longueur / 1000.0, images, images / 60.0, pire, pire_a, st.tranche_max_ms, st.construites, st.unites, g8, memoire1 - memoire0, noeuds1 - noeuds0]]
