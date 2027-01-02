extends "res://tests/domaines/circulation.gd"
## Tests des autobus de la ville (ajout accepté par le joueur le 1er janvier) : corps, nombre, service des arrêts, voies laissées libres, joueur, chocs, police.


func tests() -> Array:
	Circulation.graine_imposee = 2026
	return [
		["Corps du bus : trois finesses, dix-huit baies, feux et intérieur éclairé la nuit", _test_corps],
		["Portes avant et du milieu : vantaux dans les trois finesses, aux mêmes places que dans le shader ; le bus garde ses lots de rendu, portes ouvertes ou non", _test_portes],
		["Nombre de bus : réglage de qualité, heures de service, circulation coupée", _test_nombre],
		["Dix minutes à trois bus, 40 voitures et 60 piétons : tous les arrêts servis ; carrefours et entrées de garage libres, aucun contact", _test_service],
		["Les dix arrêts : porte du milieu devant l'abri, portes ouvertes au passage et fermées en roulant, rien dans la caisse du bus de l'approche au départ, les gens montent et partent avec lui", _test_montee],
		["Un bus à l'arrêt : chaque porte de garage garde sa sortie ; les voitures passent à sa gauche", _test_sorties],
		["Le joueur à pied devant un bus : il s'arrête sans le toucher, puis repart", _test_joueur_devant],
		["Voiture du joueur laissée vide dans la voie : le bus la contourne sans la toucher, lancé comme arrêté derrière elle ; en travers de la rue, il attend, et s'en va hors de vue", _test_laissee_la],
		["Choc du joueur contre un bus : comme contre un camion", _test_choc_bus],
		["Poursuite de police : elle passe un bus à l'arrêt et un bus qui roule", _test_police],
	]


func _fin(c: Circulation) -> void:
	c.bus.impose = -1
	c.controle_accidents = false
	c.vider()
	c.imposer_densite()
	c.auto = true
	c.joueur_fixe = Vector3.INF


func _ville(voitures: int, pietons: int, bus: int) -> Circulation:
	var c := _circ()
	(jeu.get_node("Police") as Police).auto = false
	c.auto = false
	c.vider()
	c.imposer_densite(pietons, voitures)
	c.bus.impose = bus
	return c


func _test_corps() -> Array:
	var n := CorpsVille.new()
	add_child(n)
	n.demander(["bus"])
	n.finir()
	n.free()
	var c := CorpsVille.corps("bus")
	var ok := true
	var bilan: Array[String] = []
	for f: Array in [["pres", 6500], ["moyen", 800], ["leger", 450]]:
		var m: ArrayMesh = c[f[0]]
		var tri := m.surface_get_array_index_len(0) / 3
		var b := m.get_aabb()
		var roles := {}
		for col: Color in m.surface_get_arrays(0)[Mesh.ARRAY_COLOR]:
			roles[roundi(col.a * 100.0)] = true
		# peinture ; vitre éclairée la nuit ; phare et feu
		var complet := roles.has(100) and (roles.has(69) or roles.has(64)) and roles.keys().any(func(r: int) -> bool: return r in [19, 25, 12]) and roles.keys().any(func(r: int) -> bool: return r in [44, 50, 33])
		ok = ok and tri <= f[1] and complet and absf(b.size.z - CorpsBus.L) < 0.3 and absf(b.size.y + b.position.y - CorpsBus.H) < 0.25 and b.size.x < 3.1 and b.position.y > 0.1
		bilan.append("%s %d triangles, %.2f × %.2f × %.2f m, rôles %s" % [f[0], tri, b.size.z, b.size.x, b.end.y, roles.keys()])
	return [ok, " ; ".join(bilan)]


func _test_portes() -> Array:
	var n := CorpsVille.new()
	add_child(n)
	n.demander(["bus"])
	n.finir()
	n.free()
	var c := _ville(0, 0, 1)
	var code := (load("res://scripts/circulation/voiture_ville.gdshader") as Shader).code
	var r := {}
	for k in CorpsBus.OUVRANTES:
		r["shader %d" % k] = code.contains("vec2(%s, %s)" % [str(CorpsBus.PORTES[k][0]), str(CorpsBus.PORTES[k][1] * 0.5)])
	r.flanc = code.contains("FLANC = %s;" % str(CorpsBus.W * 0.5))
	for f: String in ["pres", "moyen", "leger"]:
		var t := (CorpsVille.corps("bus")[f] as ArrayMesh).surface_get_arrays(0)
		var vus := [0, 0]
		var ailleurs := 0
		for i in (t[Mesh.ARRAY_VERTEX] as PackedVector3Array).size():
			var role: float = t[Mesh.ARRAY_COLOR][i].a
			if role < 0.78 or role > 0.89:
				continue
			var p: Vector3 = t[Mesh.ARRAY_VERTEX][i]
			var k := 0 if p.z > 2.5 else 1
			if p.x < -1.1 and absf(p.z - CorpsBus.PORTES[k][0]) < CorpsBus.PORTES[k][1] * 0.5 + 0.01 and absf(p.z - CorpsBus.PORTES[k][0]) > 0.005:
				vus[k] += 1
			else:
				ailleurs += 1
		r[f] = vus[0] >= 8 and vus[1] >= 8 and ailleurs == 0
	# ce qui est écrit pour l'instance : freins et portes dans la même valeur ; aucun lot de plus
	var b := c.bus.poser(1, c.bus.lignes[1].projeter(Vector2(-10, 3.2), 3.0))
	var lots: LotsVrais = c.bus.lots
	var compte := []
	var ecrit := []
	for o: float in [0.0, 0.6, 1.0]:
		b.ouverture = o
		b.frein = true
		lots.ecrire([[5.0, b]], BusVille.NOMBRES[3])
		compte.append(c.bus.find_children("*", "GeometryInstance3D", true, false).filter(func(n: GeometryInstance3D) -> bool: return n.visible).size())
		ecrit.append(LotsVrais.etat(b))
	r.lots = compte[0] == compte[1] and compte[1] == compte[2]
	r.valeurs = is_equal_approx(ecrit[0], 1.0) and absf(ecrit[1] + 0.6) < 0.01 and absf(ecrit[2] + 1.0) < 0.01
	_fin(c)
	return [r.values().all(func(x: bool) -> bool: return x), "%s ; objets %s ; valeurs %s" % [r, compte, ecrit]]


func _test_nombre() -> Array:
	var c := _ville(30, 10, -1)
	var q0 := c.qualite
	var m0 := Partie.minute
	var vus := []
	c.joueur_fixe = Vector3(0, 0, 0)
	for cas: Array in [[0, 12.0, 30], [1, 12.0, 30], [2, 12.0, 30], [3, 12.0, 30], [3, 3.0, 30], [3, 23.8, 30], [3, 12.0, 0]]:
		c.qualite = cas[0]
		c.imposer_densite(10, cas[2])
		Partie.minute = cas[1] * 60.0
		c.vider()
		for i in 30:
			c.etape(0.05)
		vus.append(c.bus.bus.size())
	# la nuit tombe : un bus s'en va seulement hors de vue
	c.imposer_densite(10, 30)
	Partie.minute = 12.0 * 60.0
	c.vider()
	for i in 10:
		c.etape(0.05)
	var b := c.bus.bus[0]
	c.joueur_fixe = Vector3(b.x, 0, b.z + 15.0)          # la caméra des essais regarde vers −z
	Partie.minute = 23.8 * 60.0
	c.etape(0.05)
	var reste := c.bus.bus.any(func(x: Dictionary) -> bool: return is_same(x, b))
	c.qualite = q0
	Partie.minute = m0
	_fin(c)
	return [vus == [1, 2, 2, 3, 0, 0, 0] and reste, "qualités 0 à 3 à midi, puis 3 h, 23 h 48 et circulation coupée : %s ; celui qu'on regarde ne disparaît pas : %s" % [vus, reste]]


## Coins d'un bus au plus loin de l'axe d'une rue (le trottoir commence à 7 m).
func _bord(b: Dictionary) -> float:
	var h := Vector2(sin(b.ry), cos(b.ry))
	var r := 0.0
	for e: Vector2 in [Vector2(6, 1.27), Vector2(6, -1.27), Vector2(-6, 1.27), Vector2(-6, -1.27)]:
		var p := Vector2(b.x, b.z) + h * e.x + Vector2(-h.y, h.x) * e.y
		var m := INF
		for k in 3:
			m = minf(m, minf(absf(p.x - Circulation.RX[k]), absf(p.y - Circulation.RZ[k])))
		r = maxf(r, m)
	return r


func _test_service() -> Array:
	var c := _ville(40, 60, 3)
	c.accidents = 0
	c.bloquees_max = 0.0
	c.controle_accidents = true
	var servis := {}
	var duree := Vector2(INF, 0.0)
	var arrete := {}
	var carrefour := {}
	var entree := {}
	var pire := {"bord": 0.0, "carrefour": 0.0, "entree": 0.0, "immobile": 0.0}
	var contacts := 0
	var clignote := true
	for k in 20 * 600:
		if k % 2400 == 0:
			c.joueur_fixe = [Vector3(60, 0, 75), Vector3(-60, 0, -75), Vector3(75, 0, -20), Vector3(-75, 0, 20), Vector3(0, 0, 0)][(k / 2400) % 5]
		c.etape(0.05)
		for b in c.bus.bus:
			if b.a_l_arret:
				if not arrete.has(b.i):
					servis[b.ligne.arrets[b.servi].nom] = true
				arrete[b.i] = arrete.get(b.i, 0.0) + 0.05
				clignote = clignote and b.cligne != 0
			elif arrete.has(b.i):
				duree = Vector2(minf(duree.x, arrete[b.i]), maxf(duree.y, arrete[b.i]))
				arrete.erase(b.i)
			pire.bord = maxf(pire.bord, _bord(b))
			pire.immobile = maxf(pire.immobile, b.immobile)
			var h := Vector2(sin(b.ry), cos(b.ry))
			if b.v >= 0.05:
				carrefour[b.i] = 0.0
				entree[b.i] = 0.0
			else:
				var dedans := false
				for rx: float in Circulation.RX:
					for rz: float in Circulation.RZ:
						for f: float in [-5.5, 0.0, 5.5]:
							dedans = dedans or maxf(absf(b.x + h.x * f - rx), absf(b.z + h.y * f - rz)) < 6.5
				var nez: float = b.s + BusVille.PORTE_A_FAUX
				var devant := (b.ligne as BusVille.Ligne).entrees.any(func(e: Vector2) -> bool: return b.ligne.jusqua(nez - 12.0, e.x, true) < 12.0 and b.ligne.jusqua(nez - 12.0, e.y, true) > 0.0)
				carrefour[b.i] = carrefour.get(b.i, 0.0) + (0.05 if dedans else 0.0)
				entree[b.i] = entree.get(b.i, 0.0) + (0.05 if devant else 0.0)
				pire.carrefour = maxf(pire.carrefour, carrefour[b.i])
				pire.entree = maxf(pire.entree, entree[b.i])
			for v in c.voitures:
				if v.on and v.fantome <= 0.0 and absf(v.x - b.x) < 9.0 and absf(v.z - b.z) < 9.0 and Circulation._chevauchent(v, b):
					contacts += 1
	var acc := c.accidents
	var bloc := c.bloquees_max
	_fin(c)
	var ok: bool = servis.size() == ArretsBus.ARRETS.size() and duree.x >= 7.9 and duree.y < 40.0 and clignote and pire.bord < 7.05 and pire.carrefour < 1.0 and pire.entree < 2.0 and pire.immobile < 90.0 \
		and contacts == 0 and acc == 0 and bloc < 40.0
	return [ok, "%d arrêts servis sur %d, de %.1f à %.1f s, clignotant mis : %s ; coin au plus loin à %.2f m de l'axe (trottoir à 7) ; arrêté dans un carrefour %.1f s, devant une entrée %.1f s, dans une file %.0f s au plus ; %d contacts, %d accidents, voiture bloquée %.0f s au plus" % [
		servis.size(), ArretsBus.ARRETS.size(), duree.x, duree.y, clignote, pire.bord, pire.carrefour, pire.entree, pire.immobile, contacts, acc, bloc]]


## Pose un bus juste avant son arrêt et le laisse s'y ranger.
func _au_bord(c: Circulation, ligne: int, nom: String) -> Dictionary:
	c.bus.vider()
	if not c.bus._pret:
		c.bus._preparer()
	var g := c.bus.lignes[ligne]
	var s := 0.0
	for a in g.arrets:
		if a.nom == nom:
			s = a.s
	var b := c.bus.poser(ligne, s - BusVille.PORTE_A_FAUX - 28.0)
	for i in 20 * 30:
		if b.a_l_arret:
			break
		c.etape(0.05)
	return b


func _test_sorties() -> Array:
	var c := _ville(0, 0, 1)
	var marge := INF
	var ou := ""
	var portes := 0
	var ranges := 0
	var ecart := 0.0
	for a in ArretsBus.ARRETS:
		c.joueur_fixe = Vector3(a.x * 0.9, 0, a.z * 0.9)
		var b := _au_bord(c, a.ligne, a.nom)
		ranges += 1 if b.a_l_arret else 0
		ecart = maxf(ecart, Vector2(b.x, b.z).distance_to(Vector2(a.x, a.z) - a.sens * 6.0))
		portes = 0
		for g: Garage in jeu.ville.garages.values() + [jeu.garage]:
			for u in g.portes_u:
				portes += 1
				# couloir d'une voiture qui sort tout droit, de la porte au milieu de la rue
				for v in 30:
					var p := g.W(u, -float(v))
					if [-150.0, 0.0, 150.0].any(func(k: float) -> bool: return minf(absf(p.x - k), absf(p.z - k)) < 1.0):
						break
					var rel := Vector2(p.x - b.x, p.z - b.z)
					var h := Vector2(sin(b.ry), cos(b.ry))
					var d := Vector2(maxf(0.0, absf(rel.dot(h)) - 6.0), maxf(0.0, absf(rel.dot(h.orthogonal())) - 1.28)).length() - 1.0
					if d < marge:
						marge = d
						ou = a.nom
	# une voiture de la ville arrive derrière le bus rangé : elle le longe sans s'arrêter ni le toucher
	c.joueur_fixe = Vector3(44, 0, 20)
	var b := _au_bord(c, 1, "Rue Principale")
	b.t = 30.0
	var q := c.poser_voiture(0, 1, 1, 0.0, 10.0)
	var mini_v := INF
	var touche := false
	for i in 20 * 15:
		c.etape(0.05)
		if absf(q.x - b.x) < 20.0:
			mini_v = minf(mini_v, q.v)
			touche = touche or Circulation._chevauchent(q, b)
	var passee: bool = q.x > 50.0 or not q.on
	_fin(c)
	return [ranges == ArretsBus.ARRETS.size() and ecart < 0.35 and portes > 5 and marge > 1.0 and passee and not touche and mini_v > 2.0,
		"%d arrêts ; bus à %.2f m au plus de sa place ; %d portes, il reste au moins %.1f m à une voiture qui sort (arrêt %s) ; une voiture le longe à %.0f km/h au moins, sans le toucher : %s" % [ranges, ecart, portes, marge, ou, mini_v * 3.6, not touche]]


func _test_montee() -> Array:
	var c := _ville(0, 1, 1)
	var heure := Partie.minute
	Partie.minute = 8.5 * 60.0
	var fautes: Array[String] = []
	var montes := 0
	var longs := 0.0
	var au_seuil := 1.0
	var ouvertes := 0.0
	var boite := BoxShape3D.new()
	boite.size = Vector3(2.9, 2.3, CorpsBus.L)            # rétroviseurs compris
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = boite
	q.collision_mask = Outils3D.COUCHE_MURS
	for a in ArretsBus.ARRETS:
		c.bus.vider()
		c.habitues.vider()
		c.joueur_fixe = Vector3(a.x * 0.97, 0, a.z * 0.97)
		var g := c.bus.lignes[a.ligne]
		var nez := g.projeter(Vector2(a.x, a.z) - ArretsBus.droite(a) * (Ville.STATIONNEMENT - Circulation.VOIE), 3.0)
		var b := c.bus.poser(a.ligne, nez - BusVille.PORTE_A_FAUX - 32.0)
		var attendaient := -1
		var t := 0.0
		var arret_t := 0.0
		while t < 60.0:
			c.etape(0.05)
			c.habitues.ecrire(0.05)
			t += 0.05
			var pose := Transform3D(Basis(Vector3.UP, b.ry), Vector3(b.x, 1.65, b.z))
			q.transform = pose
			for x in jeu.get_world_3d().direct_space_state.intersect_shape(q, 4):
				if fautes.size() < 6:
					fautes.append("%s : %s dans la caisse" % [a.nom, (x.collider as Node).name])
			var a_bord := 0
			for p in c.habitues.gens:
				if p.on and p.place.genre == "abribus":
					var l := c.habitues._dans_le_bus(b, p)
					a_bord += 1 if not p.route.is_empty() else 0
					# dans la tôle, ailleurs qu'à la porte du milieu
					if absf(l.x) < 1.5 and absf(l.y) < 6.0 and (absf(l.x) > 1.05 and absf(l.y - Habitues.PORTE) > 0.1 or p.route.is_empty()) and fautes.size() < 6:
						fautes.append("%s : quelqu'un dans la tôle en %s" % [a.nom, l])
					if not p.route.is_empty() and l.x > -1.7 and l.x < -0.6:      # dans la porte
						au_seuil = minf(au_seuil, b.ouverture)
			if b.ouverture > 0.0 and (b.v > 0.0 or not b.frein or not b.a_l_arret) and fautes.size() < 6:
				fautes.append("%s : roule les portes ouvertes" % a.nom)
			ouvertes += 0.05 if b.ouverture >= 1.0 else 0.0
			if b.a_l_arret:
				arret_t += 0.05
				if attendaient < 0:
					attendaient = c.habitues.gens.filter(func(p: Dictionary) -> bool: return p.on and p.place.genre == "abribus" and Vector2(p.x - a.x, p.z - a.z).length() < 12.0).size()
					var abri := ArretsBus.point(a, ArretsBus.ABRI, ArretsBus.RECUL_ABRI)
					var d := absf(c.habitues._dans_le_bus(b, {"x": abri.x, "z": abri.y}).y - float(CorpsBus.PORTES[1][0]))
					if d > 1.0:
						fautes.append("%s : porte à %.1f m du milieu de l'abri" % [a.nom, d])
			elif attendaient >= 0 and arret_t > 0.0 and Vector2(b.x - a.x, b.z - a.z).length() > 12.0:
				var dedans := c.habitues.gens.filter(func(p: Dictionary) -> bool: return p.on and is_same(p.bord, b) and absf(c.habitues._dans_le_bus(b, p).x) < 0.1).size()
				if a_bord > dedans or dedans > attendaient:
					fautes.append("%s : %d attendaient, %d dans l'allée" % [a.nom, attendaient, dedans])
				montes += attendaient
				break
		longs = maxf(longs, arret_t)
		if arret_t <= 0.0 or t >= 60.0:
			fautes.append("%s : pas servi" % a.nom)
	Partie.minute = heure
	_fin(c)
	return [fautes.is_empty() and montes >= 10 and longs < 16.0 and au_seuil > 0.85 and ouvertes > 50.0, "%d voyageurs attendaient aux %d arrêts ; arrêt le plus long %.0f s ; portes ouvertes à %.0f %% au moins quand on les passe ; %s" % [montes, ArretsBus.ARRETS.size(), longs, au_seuil * 100.0, "rien à redire" if fautes.is_empty() else " | ".join(fautes)]]


func _test_joueur_devant() -> Array:
	var c := _ville(0, 0, 1)
	c.auto = true
	var bilan: Array[String] = []
	var bon := true
	if jeu.mode == "volant":
		jeu.descendre()
	var g := c.bus.lignes[1]
	for d: float in [30.0, 7.0]:
		c.feux.horloge = 0.0
		c.bus.vider()
		jeu.voiture.placer(Vector3(-76, 0, 8), 0.0)
		jeu.pieton.placer(Vector3(82.0, 0, 3.2), 0.0)
		await _images(2)
		var b := c.bus.poser(1, g.projeter(Vector2(82.0 - d - 2.7, 3.2), 3.0))
		b.v = 8.0
		var mini_d := INF
		for i in 60 * 6:
			await _images(1)
			mini_d = minf(mini_d, jeu.pieton.global_position.x - b.x - 6.0)
		var arrete: bool = b.v < 0.05
		var pousse := Vector2(jeu.pieton.global_position.x - 82.0, jeu.pieton.global_position.z - 3.2).length()
		jeu.pieton.placer(Vector3(70, 0, 20), 0.0)
		for i in 60 * 5:
			await _images(1)
		var repart: bool = b.v > 1.0
		bon = bon and arrete and mini_d > 0.3 and pousse < 0.1 and repart
		bilan.append("surgi à %.0f m : arrêté %s à %.1f m, déplacé de %.2f m, repart %s" % [d, arrete, mini_d, pousse, repart])
	_fin(c)
	return [bon, " ; ".join(bilan)]


## [z de la voiture, cap, distance du bus (m), sa vitesse, doit passer]
func _test_laissee_la() -> Array:
	var c := _ville(0, 0, 1)
	jeu.descendre()
	var g := c.bus.lignes[1]
	var bilan: Array[String] = []
	var bon := true
	for cas: Array in [[3.2, PI * 0.5, 45.0, 11.0, true], [1.9, PI * 0.5, 45.0, 11.0, true], [3.2, PI * 0.5, 9.0, 0.0, true], [1.9, PI * 0.5, 11.5, 0.0, true], [0.5, 0.0, 45.0, 11.0, false]]:
		c.bus.vider()
		c.feux.horloge = 0.0
		jeu.voiture.placer(Vector3(80.0, 0, cas[0]), cas[1])
		jeu.voiture.physique.u = 0.0
		jeu.pieton.placer(Vector3(80.0, 0, 9.5), PI if cas[4] else 0.0)
		await _images(3)
		var b := c.bus.poser(1, g.projeter(Vector2(80.0 - cas[2] - 2.3 - 2.7, 3.2), 3.0))
		b.v = cas[3]
		var ph := jeu.voiture.physique
		var moi := {"x": 80.0, "z": cas[0], "ry": cas[1], "L": ph.L, "W": ph.W}
		var touche := false
		var t := -1.0
		var gauche := INF
		for i in 60 * 110:
			c.etape(1.0 / 60.0)
			if i % 60 == 0:
				await get_tree().process_frame
			if not c.bus.bus.any(func(x: Dictionary) -> bool: return is_same(x, b)):
				break
			touche = touche or Circulation._chevauchent(moi, b)
			gauche = minf(gauche, b.z - 1.27)
			if b.x > 95.0:
				t = i / 60.0
				break
		var ok: bool = not touche and (t > 0.0) == cas[4] and (b.is_empty() or t > 0.0) and gauche > -2.0
		bon = bon and ok
		bilan.append("à %.1f m de l'axe%s, bus à %.0f m : %s, contact %s, côté gauche à %.1f m de l'axe" % [cas[0], "" if cas[4] else " en travers", cas[2], "passé en %.0f s" % t if t > 0.0 else ("parti hors de vue" if b.is_empty() else "BLOQUÉ"), touche, gauche])
	jeu.voiture.placer(Vector3(-76, 0, 8), 0.0)
	_fin(c)
	return [bon, " ; ".join(bilan)]


func _test_choc_bus() -> Array:
	var c := _ville(0, 0, 1)
	c.auto = true
	c.joueur_fixe = Vector3.INF
	c.bus.vider()
	var b := c.bus.poser(1, c.bus.lignes[1].projeter(Vector2(60.0, 3.2), 3.0))
	b.attente = 30.0
	c._dernier_choc = -99.0
	var vj := jeu.voiture
	vj.placer(Vector3(35.0, 0, 3.2), PI * 0.5)
	await _images(3)
	vj.physique.u = 30.0 / 3.6
	vj.commande_externe = {"gaz": 0.0, "volant": 0.0}
	var k0 := c.klaxons
	var x0: float = b.x
	var u0 := 30.0 / 3.6
	for i in 60 * 4:
		u0 = vj.physique.u
		await _images(1)
		if c.klaxons > k0:
			break
	var v_max := u0 - vj.physique.u
	vj.commande_externe = {}
	await _images(5)
	var ecart: float = b.x - 6.0 - (vj.global_position.x + vj.physique.L * 0.5)
	var ok: bool = c.klaxons > k0 and v_max > 3.0 and absf(b.x - x0) < 0.05 and vj.physique.u < 2.0 and ecart > -0.35
	var u := vj.vitesse_kmh()
	vj.placer(Vector3(-76, 0, 8), 0.0)
	_fin(c)
	return [ok, "choc à 30 km/h par l'arrière : %.1f m/s encaissés, bus déplacé de %.2f m, klaxon %s, voiture à %.0f km/h ensuite, pare-chocs à %.2f m" % [v_max, absf(b.x - x0), c.klaxons > k0, u, ecart]]


func _test_police() -> Array:
	var c := _ville(0, 0, 1)
	c.auto = true
	var p := jeu.get_node("Police") as Police
	p.active = true
	p.regler_graine(12)
	var bilan: Array[String] = []
	var bon := true
	for roule: bool in [false, true]:
		c.feux.horloge = 0.0
		c.bus.vider()
		p.reinitialiser()
		p.dossier.lire({})
		p.infractions.scenes = false
		p.nuit_imposee = 0
		var b: Dictionary
		if roule:
			b = c.bus.poser(1, c.bus.lignes[1].projeter(Vector2(-108.0, 3.2), 3.0))
			b.v = 8.0
		else:
			c.auto = false
			c.joueur_fixe = Vector3(44, 0, 20)
			b = _au_bord(c, 1, "Rue Principale")
			b.t = 60.0
			c.joueur_fixe = Vector3.INF
			c.auto = true
		var allure := (65.0 if roule else 50.0) / 3.6
		var x0 := -125.0 if roule else -40.0
		jeu.voiture.placer(Vector3(x0, 0, 0.5), PI * 0.5)
		jeu.voiture.physique.u = allure
		jeu.voiture.choc_recent = 0.0
		p.auto = true
		var u := p.nouvelle(Vector2(x0 - 25.0, 3.2), PI * 0.5, "patrouille")
		var q := p.routes.proche(Vector2(x0 - 25.0, 3.2), PI * 0.5)
		u.voie = q.voie
		u.s = q.s
		u.suivante = p.routes.tout_droit(u.voie)
		u.v = allure
		p.lancer_affaire(u, {"type": "feu"}, "temoin", {"niveau": 2})
		p.affaire.poursuite.monter("essai")
		var touche := false
		var t := 0.0
		var t_passe := -1.0
		while t < 25.0 and t_passe < 0.0:
			# le joueur passe à gauche du bus
			var ph := jeu.voiture.physique
			var cap := wrapf(PI * 0.5 - ph.ry, -PI, PI) + clampf((ph.z + 0.6) * 0.05, -0.2, 0.2)
			jeu.voiture.commande_externe = {"gaz": clampf((allure - ph.u) * 0.5, -1.0, 1.0), "volant": clampf(-cap * 3.0, -1.0, 1.0), "frein": false, "aides": true}
			await _images(1)
			t += 1.0 / 60.0
			touche = touche or Circulation._chevauchent(u.obstacle, b)
			if u.x > b.x + 9.0:
				t_passe = t
		var loin := Vector2(u.x, u.z).distance_to(Vector2(jeu.voiture.global_position.x, jeu.voiture.global_position.z))
		jeu.voiture.commande_externe = {}
		p.auto = false
		p.reinitialiser()
		jeu.voiture.placer(Vector3(-76, 0, 8), 0.0)
		bon = bon and t_passe > 0.0 and not touche
		bilan.append("bus %s : la patrouille l'a passé en %.1f s, à %.0f m du joueur, sans le toucher : %s" % ["qui roule" if roule else "à l'arrêt", t_passe, loin, not touche])
	_fin(c)
	Interface.fermer_tout()
	return [bon, " ; ".join(bilan)]
