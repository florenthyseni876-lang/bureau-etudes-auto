extends SuiteTests
## Tests du domaine « regions » (lot 11, étape 1) : réseau de la version web (autoroute, nationales, échangeurs),
## construction à l'approche, voies dégagées, limitations, région Les Pins, pire image en passant de la ville aux Pins.


func tests() -> Array:
	return [
		["Réseau de la version web : autoroute, nationales, échangeurs", _test_reseau],
		["Limitations et route sous la voiture", _test_limites],
		["Les Pins construits à l'approche : garage, concessions, zones", _test_pins],
		["Voies dégagées : autoroute, nationales, rues des régions", _test_voies],
		["Port-Neuf : quai, conteneurs, lieux, mer infranchissable", _test_port],
		["Voies de circulation des régions (police, trafic)", _test_voies_circulation],
		["Ville → Les Pins à 130 km/h : pire image et mémoire", _test_passage],
		["Autoroute A2 → Port-Neuf à 130 km/h : pire image et mémoire", _test_passage_port],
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
## Itinéraire : sortie sud de la ville (x = 0) → échangeur Centre → Les Pins, sur la voie de droite.
func _test_passage() -> Array:
	return await _passage(PackedVector2Array([Vector2(1.8, 300.0), Vector2(1.8, 392.0), Vector2(1.8, 1012.0), Vector2(1.8, 1300.0)]), "garage8")


func _test_passage_port() -> Array:
	return await _passage(PackedVector2Array([Vector2(850.0, 434.35), Vector2(1450.0, 434.35), Vector2(1950.0, 431.8)]), "garage9")


func _passage(pts: PackedVector2Array, garage: String) -> Array:
	var r: Array = []
	for essai in 3:
		if essai > 0:
			await _nouveau_jeu()
		r = await _mesurer_passage(pts, garage)
		if r[0]:
			r[1] = "essai %d : %s" % [essai + 1, r[1]]
			break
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
