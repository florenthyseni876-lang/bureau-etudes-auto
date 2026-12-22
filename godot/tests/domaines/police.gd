extends SuiteTests
## Tests du domaine « police » (lot 12). Étape a : graphe routier, présence comparée à la version web, patrouilles, regard.
## Étape b : barème, limitations, infractions, dossier.


func tests() -> Array:
	return [
		["Graphe routier : voies, raccords, itinéraires", _test_routes],
		["Présence : la même que la version web sur 10 minutes", _test_presence],
		["Patrouilles : feux, voie, aucune collision avec la circulation", _test_patrouille],
		["Voiture abandonnée sur la voie : la patrouille la contourne", _test_contourner],
		["Regard : portée jour et nuit, bâtiments", _test_regard],
		["Barème des amendes : identique à la version web", _test_bareme],
		["Limitations : rues de la ville, autoroute, panneaux à droite", _test_limitations],
		["Infractions : excès et feu rouge, vus ou non", _test_infractions],
		["Accrochage et piéton : témoin, appel, choc contre la police", _test_chocs],
		["Dossier du conducteur : sauvegarde", _test_dossier],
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
		# demande du joueur : jamais plus de police que sur le web (tirage fixe : la marge couvre la taille de l'échantillon)
		ok = ok and a < m.presence + 0.03 and a > m.presence - 0.12 and b < m.patrouilles + 0.05 and v < float(m.voit_joueur) * 1.05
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


# ═══════════ Étape b ═══════════

func _test_bareme() -> Array:
	var ref: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tests/domaines/police_references.json"))
	var ecarts: Array[String] = []
	for c: Dictionary in ref.bareme:
		var b := BaremePolice.calculer(c.inf)
		if b.montant != c.attendu.montant or b.points != int(c.attendu.points) or b.texte != c.attendu.texte:
			ecarts.append("%s : %s au lieu de %s" % [c.inf, b, c.attendu])
	return [ecarts.is_empty() and ref.bareme.size() >= 25, "%d cas ; écarts : %s" % [ref.bareme.size(), ecarts]]


func _test_limitations() -> Array:
	var l := [Limitations.en(Vector2(60, -150)), Limitations.en(Vector2(60, 3)), Limitations.en(Vector2(153, 60)), Limitations.en(Vector2(40, 40))]
	var t: Dictionary = Reseau.principal().troncons.filter(func(e: Dictionary) -> bool: return e.classe == "autoroute")[0]
	var pts := (t.chemin as Chemin).pts
	var q := pts[pts.size() / 2]
	var autoroute := Limitations.en(q)
	# chaque panneau est au bord droit d'une voie, et sa face regarde les voitures qui y roulent
	var p := _police()
	var n := 0
	var mal := 0
	var places := Limitations.emplacements()
	for limite: int in places:
		for tr: Transform3D in places[limite]:
			n += 1
			var pos := Vector2(tr.origin.x, tr.origin.z)
			var face := Vector2(tr.basis.z.x, tr.basis.z.z)
			var v := p.routes.proche(pos, atan2(-face.x, -face.y), 8.0)
			if v.is_empty():
				mal += 1
				continue
			var a: Array = p.routes.at(v.voie, v.s)
			var droite := Vector2(-a[1].y, a[1].x)
			if (pos - a[0]).dot(droite) < 4.0 or Limitations.en(a[0]) != limite:
				mal += 1
	var ok: bool = l == [30, 50, 70, 50] and autoroute == 130 and n == 36 and mal == 0
	return [ok, "rue des Ateliers, Principale, Esplanade, hors rue : %s ; autoroute : %d ; %d panneaux, mal placés : %d" % [l, autoroute, n, mal]]


## Roule à `kmh` pendant `duree` depuis p : la voiture est déplacée à la main (sans physique). Renvoie le dernier constat.
func _rouler(p: Police, de: Vector2, ry: float, kmh: float, duree: float) -> Dictionary:
	var ph := jeu.voiture.physique
	jeu.voiture.set_physics_process(false)
	p.infractions.derniere = {}
	var sens := Vector2(sin(ry), cos(ry))
	var t := 0.0
	while t < duree and p.infractions.derniere.is_empty():
		var q := de + sens * kmh / 3.6 * t
		ph.x = q.x
		ph.z = q.y
		ph.ry = ry
		ph.u = kmh / 3.6
		p.infractions.etape(0.05)
		t += 0.05
	ph.u = 0.0
	return p.infractions.derniere


func _test_infractions() -> Array:
	var p := _police()
	p.circulation.auto = false
	p.nuit_imposee = 0
	p.infractions.scenes = false
	var feux := p.circulation.feux
	var r := {}
	feux.horloge = 5.0
	feux.avancer(0.0)          # vert est-ouest, rouge nord-sud
	r.non_vu = _rouler(p, Vector2(20, 3.2), PI * 0.5, 80.0, 4.0).is_empty()
	var u := p.nouvelle(Vector2(75, -3.2), -PI * 0.5, "patrouille")
	r.tolerance = _rouler(p, Vector2(20, 3.2), PI * 0.5, 59.0, 5.0).is_empty()
	r.bref = _rouler(p, Vector2(20, 3.2), PI * 0.5, 80.0, 0.8).is_empty()
	var vu := _rouler(p, Vector2(20, 3.2), PI * 0.5, 80.0, 4.0)
	r.vitesse = not vu.is_empty() and vu.unite == u and vu.infraction.type == "vitesse" and absf(vu.infraction.exces - 30.0) < 0.1 and vu.origine == "temoin"
	# le carrefour central, dans les deux sens de circulation
	u.x = 25.0
	r.vert = _rouler(p, Vector2(-20, 3.2), PI * 0.5, 40.0, 4.0).is_empty()
	var grille := _rouler(p, Vector2(-3.2, -20), 0.0, 40.0, 4.0)
	r.feu = not grille.is_empty() and grille.infraction.type == "feu"
	feux.horloge = 21.0
	feux.avancer(0.0)
	r.orange = _rouler(p, Vector2(-20, 3.2), PI * 0.5, 40.0, 4.0).is_empty()
	p.reinitialiser()
	r.feu_non_vu = _rouler(p, Vector2(-3.2, -20), 0.0, 40.0, 4.0).is_empty()
	# mise en scène : la première infraction à coup sûr (patrouille derrière, dans le même sens), les suivantes rarement
	p.infractions.scenes = true
	var scene := _rouler(p, Vector2(20, 3.2), PI * 0.5, 80.0, 4.0)
	var venue: UnitePolice = scene.get("unite")
	r.scene = venue != null and scene.origine == "scene" and venue.x < jeu.voiture.physique.x - 30.0 and p.unites.size() == 1
	p.dossier.scenes = 1
	var venues := 0
	for i in 400:
		p.reinitialiser()
		if not _rouler(p, Vector2(20, 3.2), PI * 0.5, 80.0, 1.5).is_empty():
			venues += 1
	r.rares = venues >= 10 and venues <= 42       # 10 % × 0,6 = 6 % attendus : 24 ± 3 écarts types
	p.dossier.scenes = 0
	p.reinitialiser()
	return [r.values().all(func(b: bool) -> bool: return b), "%s ; mises en scène suivantes : %.1f %% (6 %% attendus)" % [r, venues / 4.0]]


func _test_chocs() -> Array:
	var p := _police()
	var c := p.circulation
	c.auto = false
	p.nuit_imposee = 0
	var ph := jeu.voiture.physique
	var r := {}
	# vrai choc à 30 km/h contre une voiture de la ville, sans police : un témoin appelle au bout de 4 à 7 s
	c.poser_voiture(0, 1, 1, 40.0, 0.0)
	c.etape(0.02)
	var cible: Dictionary = c.voitures.filter(func(o: Dictionary) -> bool: return o.on)[0]
	var essai := func(kmh: float) -> void:
		p.infractions.reinitialiser()
		jeu.voiture.placer(Vector3(cible.x - 9.0, 0, cible.z), PI * 0.5)
		ph.u = kmh / 3.6
	essai.call(6.0)
	for i in 100:
		await _images(1)
		p.infractions.etape(1.0 / 60.0)
	r.doucement = p.infractions._appel.is_empty()
	essai.call(30.0)
	var t := 0.0
	var appel := -1.0
	while t < 12.0 and p.infractions.derniere.is_empty():
		await _images(1)
		p.infractions.etape(1.0 / 60.0)
		t += 1.0 / 60.0
		if appel < 0.0 and not p.infractions._appel.is_empty():
			appel = t
	var d := p.infractions.derniere
	r.appel = not d.is_empty() and d.origine == "appel" and d.infraction.type == "accident" and t - appel > 3.9 and t - appel < 7.2 and p.unites.has(d.unite)
	# même choc sous les yeux d'une patrouille
	p.reinitialiser()
	var u := p.nouvelle(Vector2(cible.x - 40.0, -3.2), PI * 0.5, "patrouille")
	essai.call(30.0)
	for i in 120:
		await _images(1)
		p.infractions.etape(1.0 / 60.0)
	d = p.infractions.derniere
	r.vu = not d.is_empty() and d.origine == "temoin" and d.unite == u
	c.vider()
	# piéton renversé devant la patrouille ; il ne compte qu'une fois
	p.infractions.reinitialiser()
	jeu.voiture.placer(Vector3(30, 0, 3.2), PI * 0.5)
	var q := c.poser_pieton(32.0, 3.2)
	q.x = 32.0
	q.z = 3.2
	ph.u = 1.0
	r.pieton_lent = not p.infractions.pieton_touche()
	ph.u = 8.0
	r.pieton = p.infractions.pieton_touche()
	q.z = 5.2
	r.pieton_a_cote = not p.infractions.pieton_touche()
	c.vider()
	# choc contre une voiture de police : par la faute du joueur (il roule), puis non (elle roule, il est arrêté)
	p.reinitialiser()
	u = p.nouvelle(Vector2(60, 3.2), PI * 0.5, "patrouille")
	jeu.voiture.placer(Vector3(52, 0, 3.2), PI * 0.5)
	ph.u = 10.0
	await _images(60)
	d = p.infractions.derniere
	r.police = not d.is_empty() and d.infraction.type == "police" and d.origine == "choc"
	p.infractions.derniere = {}
	var fixe := PhysiqueVoiture.creer(Catalogues.voiture("clio4"))
	fixe.x = 60.0
	fixe.z = 3.2
	u.v = 10.0
	u.x = 55.0
	p.choc(u, fixe, Vector3(1, 0, 0), Vector3(57.5, 0, 3.2), Vector3(60, 0, 3.2))
	r.sans_faute = p.infractions.derniere.is_empty()
	p.reinitialiser()
	return [r.values().all(func(b: bool) -> bool: return b), "%s ; appel du témoin %.1f s après le choc" % [r, t - appel]]


func _test_dossier() -> Array:
	var d := DossierPolice.new()
	d.points = 7
	d.seq = 3
	d.scenes = 2
	d.dettes = [{"montant": 202.0, "motifs": ["Feu rouge non respecté"], "points": 4, "jour": 2}]
	d.avis = [{"no": "PV-0003", "montant": 68.0}]
	var e := DossierPolice.new()
	e.lire(JSON.parse_string(JSON.stringify(d.ecrire())))
	var meme: bool = e.points == 7 and e.seq == 3 and e.scenes == 2 and e.dettes[0].montant == 202.0 and e.avis[0].no == "PV-0003"
	e.lire({})
	var neuf: bool = e.points == 12 and e.avis.is_empty() and e.dettes.is_empty() and e.scenes == 0
	var section: bool = Sauvegarde.vers_dictionnaire().sections.has("police")
	return [meme and neuf and section, "relu à l'identique : %s ; ancienne partie sans section : %s ; section présente : %s" % [meme, neuf, section]]
