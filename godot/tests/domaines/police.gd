extends SuiteTests
## Tests du domaine « police » (lot 12). Étape a : graphe routier, présence comparée à la version web, patrouilles, regard.


func tests() -> Array:
	return [
		["Graphe routier : voies, raccords, itinéraires", _test_routes],
		["Présence : la même que la version web sur 10 minutes", _test_presence],
		["Patrouilles : feux, voie, aucune collision avec la circulation", _test_patrouille],
		["Voiture abandonnée sur la voie : la patrouille la contourne", _test_contourner],
		["Regard : portée jour et nuit, bâtiments", _test_regard],
	]


func _police() -> Police:
	var p := jeu.get_node("Police") as Police
	p.auto = false
	p.active = true
	p.regler_graine(12)
	return p


func _test_routes() -> Array:
	var r := RoutesPolice.new()
	var sauts := 0
	var angles := 0
	var perdues := 0
	for v in r.voies:
		if v.suivantes.is_empty() and not v.sortie:
			perdues += 1
		for id in v.suivantes:
			var a := r.at(v, v.longueur)
			var b := r.at(r.voies[id], 0.0)
			if (a[0] as Vector2).distance_to(b[0]) > 0.05:
				sauts += 1
			if (a[1] as Vector2).dot(b[1]) < 0.85:
				angles += 1
	# de l'ouest du centre vers l'est (tout droit), puis vers la file d'en face (il faut faire un détour)
	var de := r.proche(Vector2(-100, 3.2), PI * 0.5)
	var droit := r.proche(Vector2(100, 3.2), PI * 0.5)
	var face := r.proche(Vector2(-100, -3.2), -PI * 0.5)
	var c1 := r.itineraire(de.voie, de.s, droit.voie, droit.s)
	var c2 := r.itineraire(de.voie, de.s, face.voie, face.s)
	var l1 := RoutesPolice.longueur(c1, de.s, droit.s)
	var l2 := RoutesPolice.longueur(c2, de.s, face.s)
	var prevu := r.prevoir(Vector2(-100, 3.2), PI * 0.5, 20.0, 5.0)
	var sorties := r.fuites(Vector2(-60, 3.2), PI * 0.5, 120.0).size()
	var ok: bool = sauts == 0 and angles == 0 and perdues == 0 and absf(l1 - 200.0) < 1.0 and l2 > 300.0 and l2 < 1500.0 \
		and (prevu.p as Vector2).distance_to(Vector2(0, 3.2)) < 1.0 and sorties == 3
	return [ok, "%d voies ; discontinuités : %d ; angles vifs : %d ; voies sans suite : %d ; itinéraire droit %.0f m, vers la file d'en face %.0f m ; sorties du carrefour : %d" % [
		r.voies.size(), sauts, angles, perdues, l1, l2, sorties]]


const PARTIES := 30        ## moins de parties : la mesure de nuit varie de ± 0,1 d’un tirage à l’autre


## Même mesure que outils/mesurer_police_web.js : joueur immobile en ville, parties de 10 minutes ; part du temps avec une
## patrouille dans les environs, nombre moyen, part du temps où elle voit le joueur.
func _test_presence() -> Array:
	var ref: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tests/domaines/police_references.json"))
	var p := _police()
	p.circulation.auto = false
	jeu.voiture.placer(Vector3(-76, 0, 8), 0.0)
	var lignes: Array[String] = []
	var ok := true
	for m: Dictionary in ref.mesures:
		p.joueur_fixe = Vector2(m.joueur[0], m.joueur[1])
		p.niveau_impose = 1 if m.niveau == "moyenne" else 2
		p.nuit_imposee = 1 if m.nuit else 0
		var n := 0
		var presence := 0
		var somme := 0
		var vues := 0
		for partie in PARTIES:
			p.reinitialiser()
			for i in 6000:
				p.circulation.feux.avancer(0.1)
				if i % 5 == 0:
					p.circulation._construire_cercles()
				p.etape(0.1)
				if i % 5:
					continue
				n += 1
				somme += p.unites.size()
				if not p.unites.is_empty():
					presence += 1
					if p.unites.any(func(u: UnitePolice) -> bool: return p.voit(u, p.joueur_fixe)):
						vues += 1
		var a := float(presence) / n
		var b := float(somme) / n
		var v := float(vues) / n
		ok = ok and absf(a - m.presence) < 0.1 and absf(b - m.patrouilles) < 0.2 and v < float(m.voit_joueur) * 2.0
		lignes.append("%s %s %d %% (web %d %%), voit le joueur %.1f %% (web %.1f %%)" % [m.niveau, "nuit" if m.nuit else "jour",
			roundi(a * 100), roundi(m.presence * 100), v * 100, m.voit_joueur * 100])
	p.reinitialiser()
	return [ok, "patrouille dans les environs : " + " ; ".join(lignes)]


func _test_patrouille() -> Array:
	var p := _police()
	var c := p.circulation
	jeu.voiture.placer(Vector3(-76, 0, 8), 0.0)
	c.auto = false
	c.joueur_fixe = Vector3.ZERO
	c.regler_graine(2026)
	c.imposer_densite(0, 24)
	p.joueur_fixe = Vector2.ZERO
	p.niveau_impose = 2
	p.nuit_imposee = 0
	var chocs := 0
	var au_rouge := 0
	var immobile := {}
	var blocage := 0.0
	var voies := {}
	for i in 12000:
		c.etape(0.05)
		p.etape(0.05)
		for u in p.unites:
			if u.voie == null:
				continue
			# franchissement : passage d'une rue à un raccord
			var cle: Array = voies.get(u.id, [u.voie.genre, u.voie.o])
			if cle[0] == "rue" and u.voie.genre == "raccord" and c.feux.etat(cle[1]) == FeuxVille.ROUGE:
				au_rouge += 1
			voies[u.id] = [u.voie.genre, u.voie.o]
			immobile[u.id] = immobile.get(u.id, 0.0) + 0.05 if u.v < 0.3 and c.feux.etat(u.voie.o) == FeuxVille.VERT else 0.0
			blocage = maxf(blocage, immobile[u.id])
			for o in c.voitures:
				if o.on and absf(o.x - u.x) < 6.0 and absf(o.z - u.z) < 6.0 and Circulation._chevauchent(o, u.obstacle):
					chocs += 1
					if OS.has_environment("DIAG_POLICE"):
						print("CHOC %.1f police %s v%.1f (%.1f %.1f) ry%.2f suite %s | ville %s plan%s v%.1f (%.1f %.1f) ry%.2f %s" % [i * 0.05, u.voie.genre, u.v,
							u.x, u.z, u.ry, u.suivante.genre if u.suivante else "-", o.etat, o.plan, o.v, o.x, o.z, o.ry, o.pourquoi])
	var vues := voies.size()
	p.reinitialiser()
	var ok := chocs == 0 and au_rouge == 0 and blocage < 30.0 and vues >= 2
	return [ok, "10 minutes avec 24 voitures : %d patrouilles vues ; chevauchements : %d ; feux rouges grillés : %d ; plus long arrêt au vert %.1f s" % [
		vues, chocs, au_rouge, blocage]]


func _test_contourner() -> Array:
	var p := _police()
	var c := p.circulation
	c.auto = false
	c.joueur_fixe = Vector3(60, 0, 20)
	p.joueur_fixe = Vector2(60, 20)
	p.niveau_impose = 0
	jeu.voiture.placer(Vector3(60, 0, 3.2), PI * 0.5)
	var q := p.routes.proche(Vector2(25, 3.2), PI * 0.5)
	var u := p.nouvelle(Vector2(25, 3.2), PI * 0.5, "patrouille")
	u.voie = q.voie
	u.s = q.s
	u.suivante = p._choisir(u.voie)
	var mini_ := INF
	var t := 0.0
	while t < 40.0 and u.x < 108.0 and u.voie == q.voie:
		c.etape(0.05)
		p.etape(0.05)
		t += 0.05
		if absf(u.x - 60.0) < 4.0:
			mini_ = minf(mini_, absf(u.z - 3.2))
	var ok: bool = u.x >= 108.0 and mini_ > 2.2 and absf(u.z - 3.2) < 0.8
	return [ok, "passée en %.0f s, à %.1f m de côté au plus près ; revenue à %.1f m de l'axe de sa voie" % [t, mini_, absf(u.z - 3.2)]]


func _test_regard() -> Array:
	var p := _police()
	p.nuit_imposee = 0
	var u := p.nouvelle(Vector2(0, 3.2), PI * 0.5, "patrouille")
	var pres := p.voit(u, Vector2(90, 3.2))
	var loin := p.voit(u, Vector2(100, 3.2))
	p.nuit_imposee = 1
	var nuit := p.voit(u, Vector2(90, 3.2))
	p.nuit_imposee = 0
	# derrière un bâtiment : de part et d'autre de l'emprise du Garage du Coin
	var g := Monde.emprise(Monde.zone("garage1"))
	u.x = g.position.x - 6.0
	u.z = g.get_center().y
	var cache := not p.voit(u, Vector2(g.end.x + 6.0, g.get_center().y))
	var temoin := p.temoin(Vector2(u.x - 10.0, u.z)) == u
	p.reinitialiser()
	var ok := pres and not loin and not nuit and cache and temoin
	return [ok, "voit à 90 m : %s ; à 100 m : %s ; à 90 m la nuit : %s ; caché par un bâtiment : %s ; témoin trouvé : %s" % [pres, loin, nuit, cache, temoin]]
