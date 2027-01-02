extends SuiteTests
## Rétroviseur intérieur dessiné (MiroirDessine) : le bon lieu, les bons véhicules, du bon côté et à la bonne distance, sans deuxième vue de la scène.


func tests() -> Array:
	return [
		["Un véhicule derrière paraît du bon côté et à la bonne distance, dans huit caps et pendant qu'on tourne", _test_cote],
		["Une voiture qui double par la gauche grandit à gauche, puis sort de la glace", _test_double],
		["Le lieu : rues de la ville, route, autoroute, garage ; immeubles vrais derrière la voiture", _test_lieu],
		["Bus, camions, semi-remorque de dos, patrouille : gabarit, feux et gyrophares", _test_gabarits],
		["Posé en vue intérieure seulement, sur la même glace : ni vue, ni maillage de plus", _test_pose],
		["Budget : mise à jour du miroir dans une ville pleine", _test_budget, MESURE],
	]


func _vide() -> Circulation:
	(jeu.get_node("Police") as Police).auto = false
	(jeu.get_node("Police") as Police).reinitialiser()
	var c := jeu.get_node("Circulation") as Circulation
	c.auto = false
	c.bus.impose = 0
	c.vider()
	c.imposer_densite(0, 0)
	return c


func _rendre(c: Circulation) -> void:
	c.vider()
	c.bus.impose = -1
	c.imposer_densite()
	c.auto = true


## Ce que le miroir doit montrer de la voiture `v`, calculé autrement : dans le repère de la voiture du joueur (+X à gauche, +Z devant).
func _attendu(v: Dictionary, p: Vector3, cap: float) -> Vector2:
	var l := Transform3D(Basis(Vector3.UP, cap), p).affine_inverse() * Vector3(v.x, 0, v.z)
	return Vector2(-l.x, -l.z)


func _test_cote() -> Array:
	var c := _vide()
	var v := c.poser_voiture(0, 1, 1, 0.0, 0.0)
	var pire := 0.0
	var vus := 0
	var fautes := 0
	for k in 8:
		var cap := TAU * k / 8.0
		var p := Vector3(60.0, 0, 75.0)
		for cote: float in [-3.5, 0.0, 3.5]:
			for recul: float in [9.0, 20.0, 60.0]:
				var w := Transform3D(Basis(Vector3.UP, cap), p) * Vector3(-cote, 0, -recul)      # à droite : −X
				v.x = w.x
				v.z = w.z
				v.ry = cap
				var l := MiroirDessine.vehicules(jeu, Vector2(p.x, p.z), cap).filter(func(q: Dictionary) -> bool: return q.couleur == v.couleur and absf(q.distance + v.L * 0.5 - recul) < 3.0)
				if l.is_empty():
					fautes += 1
					continue
				vus += 1
				pire = maxf(pire, maxf(absf(l[0].droite - cote), absf(l[0].distance - (recul - v.L * 0.5))))
				fautes += 0 if not l[0].dos else 1
	# on tourne à gauche : ce qui était droit derrière passe à droite… du côté où il est vraiment
	v.x = 60.0
	v.z = 45.0
	v.ry = 0.0
	for k in 12:
		var cap := 0.045 * k
		var l := MiroirDessine.vehicules(jeu, Vector2(60, 75), cap)
		var a := _attendu(v, Vector3(60, 0, 75), cap)
		if l.is_empty() or absf(l[0].droite - a.x) > 0.01 or (k > 0 and l[0].droite * a.x <= 0.0):
			fautes += 1
	_rendre(c)
	return [fautes == 0 and vus == 72 and pire < 0.02, "%d positions vues sur 72, écart au plus %.0f mm ; fautes : %d" % [vus, pire * 1000.0, fautes]]


func _test_double() -> Array:
	var c := _vide()
	var v := c.poser_voiture(0, 1, 1, 0.0, 0.0)
	var avant := INF
	var ok := true
	var dernier := INF
	var vu := 0
	for k in 60:
		var recul := 40.0 - k * 0.75
		v.x = 60.0 - recul            # cap est : la gauche du conducteur est au nord (−z)
		v.z = 75.0 - 3.5
		v.ry = PI * 0.5
		var l := MiroirDessine.vehicules(jeu, Vector2(60, 75), PI * 0.5).filter(func(q: Dictionary) -> bool: return q.couleur == v.couleur and absf(q.droite + 3.5) < 1.0)
		if l.is_empty():
			dernier = minf(dernier, recul)
			continue
		vu += 1
		ok = ok and dernier == INF and l[0].droite < -3.0 and l[0].distance < avant
		avant = l[0].distance
	_rendre(c)
	return [ok and vu > 20 and avant < 8.0, "suivie sur %d pas, toujours à gauche et de plus en plus près ; sort de la glace à %.1f m" % [vu, avant]]


func _test_lieu() -> Array:
	var r := {}
	var lus: Array[String] = []
	for cas: Array in [["ville", Vector2(20, 3.2), PI * 0.5, MiroirDessine.VILLE], ["nationale", Vector2(-430, 2), -PI * 0.5, MiroirDessine.ROUTE], ["autoroute", Vector2(300, 437.85), PI * 0.5, MiroirDessine.AUTOROUTE], ["champ", Vector2(300, 620), 0.0, MiroirDessine.TERRAIN],
			["garage", Vector2(jeu.garage.W(0, 6.0).x, jeu.garage.W(0, 6.0).z), 0.0, MiroirDessine.GARAGE]]:
		var d := MiroirDessine.decor(jeu, cas[1], cas[2])
		r[cas[0]] = d.lieu == cas[3]
		if d.has("axe"):
			lus.append("%s : demi %.1f m, axe à %.1f m à droite, %.1f m à 60 m" % [cas[0], d.demi, d.axe[0], d.axe[4]])
	# sur l'autoroute vers l'est, voie de droite : l'axe est à gauche
	r.axe = MiroirDessine.decor(jeu, Vector2(300, 437.85), PI * 0.5).axe[0] < -5.0 and MiroirDessine.decor(jeu, Vector2(300, 437.85), -PI * 0.5).axe[0] > 5.0
	var im := MiroirDessine.immeubles(jeu.get_tree(), Vector2(20, 3.2), PI * 0.5)
	r.immeubles = im.size() >= 4 and im.all(func(a: AABB) -> bool: return a.position.x < 20.0 and absf(a.get_center().z) > 9.0)
	var devant := MiroirDessine.immeubles(jeu.get_tree(), Vector2(20, 3.2), -PI * 0.5)
	lus.append("devant : %d, dont %d communs" % [devant.size(), devant.filter(func(a: AABB) -> bool: return a in im).size()])
	r.autres = devant.size() >= 3 and devant.filter(func(a: AABB) -> bool: return a in im).size() <= 2      # ceux qu'on longe, un par trottoir, comptent des deux côtés
	return [r.values().all(func(b: bool) -> bool: return b), "%s ; %d immeubles derrière ; %s" % [r, im.size(), " ; ".join(lus)]]


func _test_gabarits() -> Array:
	var c := _vide()
	var r := {}
	var p := Vector2(20, 3.2)
	c.bus.impose = 1
	c.bus.poser(1, c.bus.lignes[1].projeter(Vector2(-10, 3.2), 3.0))
	var l := MiroirDessine.vehicules(jeu, p, PI * 0.5)
	r.bus = l.any(func(q: Dictionary) -> bool: return q.genre == 2 and q.hauteur > 2.9 and q.largeur > 2.5 and absf(q.droite) < 0.2 and not q.dos)
	c.bus.impose = 0
	c.bus.vider()
	var po := jeu.get_node("Police") as Police
	var u := po.nouvelle(Vector2(5, 3.2), PI * 0.5, "patrouille")
	r.patrouille = MiroirDessine.vehicules(jeu, p, PI * 0.5).any(func(q: Dictionary) -> bool: return q.feux < 2 and q.distance < 15.0)
	u.lumieres = true
	r.gyrophares = MiroirDessine.vehicules(jeu, p, PI * 0.5).any(func(q: Dictionary) -> bool: return q.feux == 2 and q.distance < 15.0)
	po.reinitialiser()
	var t := jeu.get_node("TraficRegions") as TraficRegions
	t.set_process(false)
	t.vider()
	for g in range(t._legers, t._modeles.size()):
		var v := t.poser(0, 200.0, 0.0, g)
		v.x = 280.0
		v.z = 437.85
		v.ry = PI * 0.5
		r["camion %d de face" % (g - t._legers)] = MiroirDessine.vehicules(jeu, Vector2(300, 437.85), PI * 0.5).any(func(q: Dictionary) -> bool: return q.genre == 1 and q.hauteur > 3.0 and not q.dos)
		v.ry = -PI * 0.5
		v.rx = 280.0 + PoidsLourds.EMPATTEMENT
		v.rz = 437.85
		v.rry = -PI * 0.5
		r["camion %d de dos" % (g - t._legers)] = MiroirDessine.vehicules(jeu, Vector2(300, 437.85), PI * 0.5).any(func(q: Dictionary) -> bool: return q.genre == 1 and q.dos)
		t.vider()
	t.set_process(true)
	_rendre(c)
	return [r.size() >= 7 and r.values().all(func(b: bool) -> bool: return b), str(r)]


func _test_pose() -> Array:
	var r := {}
	if jeu.mode != "volant":
		jeu.monter(jeu.voiture)
	jeu.camera.changer_mode("poursuite")
	await _images(5)
	var h := jeu.voiture.carrosserie.interieur as Habitacle
	var glace := h.find_child("Glace", true, false) as MeshInstance3D
	var nue := glace.material_override
	var compte := func() -> int: return h.find_children("*", "GeometryInstance3D", true, false).filter(func(n: Node) -> bool: return n.name != "Doublure").size()      # la doublure a sa propre règle
	var objets: int = compte.call()
	r.rien_dehors = h.get_node_or_null("MiroirDessine") == null
	jeu.camera.changer_mode("interieur")
	await _images(5)
	var m := h.get_node_or_null("MiroirDessine") as MiroirDessine
	r.pose = m != null and glace.material_override == m.materiau
	r.meme_nombre = compte.call() == objets
	r.aucune_vue = h.find_children("*", "Viewport", true, false).is_empty() and h.find_children("*", "Camera3D", true, false).is_empty()
	r.rempli = m != null and m.materiau.get_shader_parameter("nb_blocs") != null
	jeu.camera.changer_mode("poursuite")
	await _images(5)
	r.ote = h.get_node_or_null("MiroirDessine") == null and glace.material_override == nue
	return [r.values().all(func(b: bool) -> bool: return b), str(r)]


func _test_budget() -> Array:
	var c := jeu.get_node("Circulation") as Circulation
	c.imposer_densite(Circulation.DENSITES[3][0], Circulation.DENSITES[3][1])
	jeu.voiture.placer(Vector3(-20, 0, 3.2), PI * 0.5)
	if jeu.mode != "volant":
		jeu.monter(jeu.voiture)
	jeu.camera.changer_mode("interieur")
	for i in 400:
		c.etape(0.05)
	await _images(5)
	var m := jeu.voiture.carrosserie.interieur.get_node("MiroirDessine") as MiroirDessine
	var courant := 1e9
	var decor := 1e9
	for k in 200:
		m._t = 1.0
		var t0 := Time.get_ticks_usec()
		m._process(0.0)
		courant = minf(courant, (Time.get_ticks_usec() - t0) / 1000.0)
		m._t = 0.0
		t0 = Time.get_ticks_usec()
		m._process(0.0)
		decor = minf(decor, (Time.get_ticks_usec() - t0) / 1000.0)
	jeu.camera.changer_mode("poursuite")
	_rendre(c)
	return [courant < 0.5 and decor < 2.0, "%.2f ms par image ; %.2f ms cinq fois par seconde, quand il cherche les immeubles" % [courant, decor]]
