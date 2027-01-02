extends SuiteTests
## Tests du domaine « police » (lot 12). Étape a : graphe routier, présence comparée à la version web, patrouilles, regard.
## Étape b : barème, limitations, infractions, dossier. Étape c : contrôle, refus, police semée, réponses.


func tests() -> Array:
	return [
		["Graphe routier : voies, raccords, itinéraires", _test_routes],
		["Présence : la même que la version web sur 10 minutes", _test_presence],
		["Patrouilles : feux, voie, aucune collision avec la circulation", _test_patrouille],
		["Voiture abandonnée sur la voie : la patrouille la contourne", _test_contourner],
		["Deux patrouilles face à face tournent à gauche : aucun blocage", _test_face_a_face],
		["Regard : portée jour et nuit, bâtiments", _test_regard],
		["Barème des amendes : identique à la version web", _test_bareme],
		["Limitations : rues de la ville, autoroute, panneaux à droite", _test_limitations],
		["Infractions : excès et feu rouge, vus ou non", _test_infractions],
		["Accrochage et piéton : témoin, appel, choc contre la police", _test_chocs],
		["Dossier du conducteur : sauvegarde", _test_dossier],
		["Contrôle : sommation, arrêt, policier, dialogue, amende, départ", _test_controle],
		["Journée au volant, écran plein de messages du garage : contrôle de police puis panne de sa voiture ; chaque alerte paraît dans la demi-seconde, trois messages au plus, rien d'important perdu", _test_alertes_du_jour],
		["La voiture d'un client touche une patrouille ou une voiture de la ville : le joueur n'y est pour rien", _test_choc_client],
		["Une voiture de la ville fonce sur le joueur : il n'est pas fautif ; il en percute une à l'arrêt : il l'est", _test_choc_faute],
		["Pendant une affaire aussi : un contact au pas, devant le garage, n'est pas un refus de s'arrêter", _test_manoeuvre_affaire],
		["Police plus douce : accrochages mesurés en jouant sans suite, petit choc avec une patrouille à 135 €, vrai choc inchangé, la nuit ferme une affaire à une étoile", _test_douce],
		["Refus de s'arrêter, choc, fuite pendant le contrôle", _test_refus],
		["Gyrophares en rentrant au pas dans son garage : le compte à rebours attend 20 s en tout ; ni ailleurs, ni plus vite, ni en repartant", _test_rentrer_au_pas],
		["Police semée : zone de recherche, avis dû par courrier", _test_semee],
		["Arrêté hors des rues, hors d'atteinte : la police abandonne au bout de 45 s, amende par courrier ; sur la route, le contrôle arrive", _test_abandon],
		["Un renfort libéré avant d'avoir bougé, le nez contre une voiture arrêtée : il recule et repart", _test_renfort_libere],
		["Réponses au policier : payer, contester, s'excuser", _test_reponses],
		["Poursuite : niveaux 1 à 5, renforts, rôles, barrages", _test_niveaux],
		["Interception : la police rejoint et arrête un joueur qui se laisse prendre", _test_poursuite_reelle],
		["On sème toujours la police en coupant par une pelouse ou un îlot : un joueur qui ne s'arrête pas, neuf fuites", _test_semer],
		["Poursuite et fenêtre ouverte : l'heure s'arrête, la police non ; rien ne la fige", _test_poursuite_fenetre],
		["Poursuite à travers un cœur d'îlot meublé : la police suit ou contourne, ne reste jamais coincée", _test_poursuite_ilot],
		["Fin de poursuite : amende avec frais, jamais de voiture prise, rétroviseur", _test_fin_poursuite],
		["Radars : fixes (courrier, patrouille), contrôle au bord de la route", _test_radars],
		["Régions : patrouilles hors de la ville, présence, relief", _test_regions],
		["Commissariat de la Porte Est : voitures garées, renfort, porte", _test_commissariat],
		["Conformité : seulement vue de près et arrêtée, rare, jamais par courrier", _test_conformite],
		["Courrier, points récupérés, onglet « Amendes », limitation au compteur", _test_courrier],
		["Carrosseries : rien de calculé pendant le jeu, vrai modèle près du joueur, caisse simple au loin, roues et feux", _test_carrosseries],
	]


const SEMEES_AU_MOINS := 1          ## sur 9 ; une sur quatre en moyenne, relevé sur 108 : 27 avec l'ancienne conduite, 37 avec celle-ci


func _police() -> Police:
	var p := jeu.get_node("Police") as Police
	p.auto = false
	p.active = true
	p.regler_graine(12)
	return p


## Étape b seule : les constats sont relevés, sans lancer d'affaire.
func _sans_affaire(p: Police) -> void:
	p.infractions.constatee = Callable()
	p.infractions.occupee = Callable()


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
	if OS.has_environment("GRAINE"):
		p.regler_graine(int(OS.get_environment("GRAINE")))
	p.circulation.auto = false
	jeu.voiture.placer(Vector3(-76, 0, 8), 0.0)
	var lignes: Array[String] = []
	var ok := true
	var vue_totale := 0.0
	var vue_web := 0.0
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
				# patrouilles seulement, comme la mesure web (les rares contrôles radar sont à part)
				var patrouilles := p.unites.filter(func(u: UnitePolice) -> bool: return u.etat == "patrouille")
				somme += patrouilles.size()
				if not patrouilles.is_empty():
					presence += 1
					if patrouilles.any(func(u: UnitePolice) -> bool: return p.voit(u, p.joueur_fixe)):
						vues += 1
		var a := float(presence) / n
		var b := float(somme) / n
		var v := float(vues) / n
		# demande du joueur : jamais plus de police que sur le web. Une mesure seule varie de ± 0,6 point (30 parties) : elle est
		# bornée à + 30 % ; le total des quatre, bien plus stable, ne doit pas dépasser celui du web.
		ok = ok and a < m.presence + 0.05 and a > m.presence - 0.15 and b < m.patrouilles + 0.07 and v < float(m.voit_joueur) * 1.3
		vue_totale += v
		vue_web += float(m.voit_joueur)
		lignes.append("%s %s %d %% (web %d %%), voit le joueur %.1f %% (web %.1f %%)" % [m.niveau, "nuit" if m.nuit else "jour",
			roundi(a * 100), roundi(m.presence * 100), v * 100, m.voit_joueur * 100])
	p.reinitialiser()
	ok = ok and vue_totale <= vue_web
	return [ok, "patrouille dans les environs : %s ; vue totale %.1f %% (web %.1f %%)" % [" ; ".join(lignes), vue_totale * 100.0, vue_web * 100.0]]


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
			var cle: Array = voies.get(u.id, [u.voie.genre, u.voie.o, u.voie.carrefour])
			if cle[0] == "rue" and cle[2] != Vector2.INF and u.voie.genre == "raccord" and c.feux.etat(cle[1]) == FeuxVille.ROUGE:
				au_rouge += 1
			voies[u.id] = [u.voie.genre, u.voie.o, u.voie.carrefour]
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


func _test_face_a_face() -> Array:
	var p := _police()
	var c := p.circulation
	c.auto = false
	p.verbalise = false
	p.joueur_fixe = Vector2(-60, 30)
	p.niveau_impose = 0
	var pire := 0.0
	var chocs := 0
	for decalage: float in [0.0, 2.0, 5.0, 9.0]:
		p.reinitialiser()
		p._chrono = 1e9
		c.feux.horloge = 0.0
		var paire: Array[UnitePolice] = []
		for k: Array in [[Vector2(-45.0 - decalage, 3.2), PI * 0.5], [Vector2(45.0, -3.2), -PI * 0.5]]:
			var q := p.routes.proche(k[0], k[1])
			var u := p.nouvelle(k[0], k[1], "patrouille")
			u.voie = q.voie
			u.s = q.s
			u.v = 10.0
			var t: Vector2 = p.routes.at(u.voie, u.voie.longueur)[1]
			for id: int in u.voie.suivantes:
				if t.cross(p.routes.at(p.routes.voies[id], p.routes.voies[id].longueur)[1]) < -0.5:
					u.suivante = p.routes.voies[id]
			paire.append(u)
		var t := 0.0
		while t < 60.0 and paire.any(func(u: UnitePolice) -> bool: return u.voie and u.voie.o == 0 and u.voie.carrefour == Vector2.ZERO or (u.voie and u.voie.genre == "raccord")):
			c.etape(0.05)
			p.etape(0.05)
			t += 0.05
			if Circulation._chevauchent(paire[0].obstacle, paire[1].obstacle):
				chocs += 1
		pire = maxf(pire, t)
	p.reinitialiser()
	return [pire < 30.0 and chocs == 0, "quatre écarts d'arrivée : carrefour dégagé en %.0f s au plus ; chevauchements : %d" % [pire, chocs]]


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
		if b.montant != c.attendu.montant or b.points != int(c.attendu.points) or b.texte != _texte_du_jeu(c.attendu.texte):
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


# ═══════════ Étape c ═══════════

## Partie de rue sans circulation, une voiture de police 25 m derrière le joueur qui roule vers l'est à `kmh`.
func _derriere(p: Police, kmh: float, x := -130.0) -> UnitePolice:
	p.reinitialiser()
	p.dossier.lire({})
	p.dossier.scenes = 1
	p.infractions.scenes = false
	p.nuit_imposee = 0
	p.auto = true
	jeu.voiture.placer(Vector3(x, 0, 3.2), PI * 0.5)
	jeu.voiture.physique.u = kmh / 3.6
	var u := p.nouvelle(Vector2(x - 25.0, 3.2), PI * 0.5, "patrouille")
	var q := p.routes.proche(Vector2(x - 25.0, 3.2), PI * 0.5)
	u.voie = q.voie
	u.s = q.s
	u.suivante = p.routes.tout_droit(u.voie)
	u.v = kmh / 3.6
	return u


## Conduit tout droit à `kmh` (0 : freine) pendant au plus `duree` s, tant que `fin` n'est pas vraie. Renvoie le temps.
func _piloter_a(kmh: float, duree: float, fin: Callable) -> float:
	var v := jeu.voiture
	var t := 0.0
	while t < duree and not fin.call():
		var ph := v.physique
		var cap := wrapf(PI * 0.5 - ph.ry, -PI, PI) + clampf((ph.z - 3.2) * 0.05, -0.2, 0.2)
		var gaz := clampf((kmh / 3.6 - ph.u) * 0.5, -1.0, 1.0)
		v.commande_externe = {"gaz": gaz if kmh > 0.0 or ph.u > 0.5 else 0.0, "volant": clampf(-cap * 3.0, -1.0, 1.0), "frein": kmh <= 0.0 and ph.u < 0.5, "aides": true}
		await _images(1)
		t += 1.0 / 60.0
	return t


func _phase(p: Police, nom: String) -> Callable:
	return func() -> bool: return p.affaire != null and p.affaire.phase == nom


func _test_alertes_du_jour() -> Array:
	var p := _police()
	var a := jeu.atelier
	var ma := MaVoiture.de(jeu)
	var r := {}
	var garde := JSON.stringify(ma.etat())
	Interface.fermer_tout()
	Interface.effacer_notifications()
	var vus := {}                       # message → image où il paraît
	var stats := [0, 0]                 # image courante, plus grand nombre de messages à la fois
	var regarder := func() -> void:
		stats[0] += 1
		var l := Interface.notifications_visibles()
		stats[1] = maxi(stats[1], l.size())
		for x: String in l:
			if not vus.has(x):
				vus[x] = stats[0]
	get_tree().process_frame.connect(regarder)
	# le garage parle sans arrêt : arrivées, file, et trois clients qui s'impatientent au même moment
	var bruit := func(k: int) -> void:
		for i in 3:
			a._annoncer("Client %d.%d s'impatiente à l'accueil : libérez un pont rapidement." % [k, i], "attention")
			Interface.notifier("Mme Rey arrive au Garage du Coin : Vidange %d.%d." % [k, i], "info")
			Interface.notifier("Livraison reçue (Garage du Coin) : %d.%d filtre à huile." % [k, i], "bien")
	_derriere(p, 70.0)
	bruit.call(1)
	await _images(2)
	r.plein = Interface.notifications_visibles().size() == 3
	var debut := [0]
	Partie.evenement.connect(func(nom: String, _d: Dictionary) -> void:
		if nom == "ma_voiture:panne":
			debut[0] = stats[0])
	await _piloter_a(70.0, 6.0, func() -> bool: return p.affaire != null)
	r.controle = p.affaire != null
	var police_a: int = stats[0]
	await _piloter_a(70.0, 0.5, func() -> bool: return false)
	var de_police := vus.keys().filter(func(x: String) -> bool: return x.begins_with("Police :"))
	var d1: float = (int(vus[de_police[0]]) - police_a) / 60.0 if not de_police.is_empty() else 99.0
	r.police_vite = d1 <= 0.5
	# il s'arrête, l'affaire est close ; plus loin dans la journée, la batterie le lâche, l'écran de nouveau plein
	jeu.voiture.commande_externe = {}
	p.reinitialiser()
	Interface.fermer_tout()
	Partie.minute += 120.0
	bruit.call(2)
	await _images(2)
	r.plein_encore = Interface.notifications_visibles().size() == 3
	ma.regler({"batt": 1.5})
	ma.verifier()
	await _images(30)
	var de_panne := vus.keys().filter(func(x: String) -> bool: return x.begins_with("Panne :"))
	var d2: float = (int(vus[de_panne[0]]) - int(debut[0])) / 60.0 if not de_panne.is_empty() else 99.0
	r.panne_vite = d2 <= 0.5
	r.trois_au_plus = stats[1] == 3
	for i in 60 * 120:                  # tout ce qui est important finit par être lu
		if Interface._en_attente.is_empty() and Interface.notifications_visibles().is_empty():
			break
		await _images(1)
	r.rien_perdu = range(1, 3).all(func(k: int) -> bool: return range(3).all(func(i: int) -> bool: return vus.keys().any(func(x: String) -> bool: return x.begins_with("Client %d.%d " % [k, i]))))
	get_tree().process_frame.disconnect(regarder)
	ma.regler(JSON.parse_string(garde))
	return [r.values().all(func(b: bool) -> bool: return b), "%s ; police en %.2f s, panne en %.2f s" % [r, d1, d2]]


func _test_controle() -> Array:
	var p := _police()
	var r := {}
	var u := _derriere(p, 70.0)
	# 70 km/h dans une rue à 50 : vu par la patrouille qui suit
	await _piloter_a(70.0, 4.0, func() -> bool: return p.affaire != null)
	r.sommation = p.affaire != null and p.affaire.phase == "sommation" and u.lumieres and p.hud.titre_alerte() == "REPÉRÉ" and p.affaire.infractions[0].type == "vitesse"
	if not r.sommation:
		return [false, "pas de sommation : %s" % [p.affaire]]
	await _piloter_a(70.0, 1.5, func() -> bool: return false)
	r.gyrophares = p.effets.allumees == 1 and p.hud.liseret.visible and p.hud.ligne.visible
	var t1 := await _piloter_a(0.0, 25.0, _phase(p, "marche"))
	var ecart := Vector2(u.x, u.z).distance_to(p.joueur().p)
	var recul := (Vector2(u.x, u.z) - (p.joueur().p as Vector2)).dot(Vector2(sin(jeu.voiture.physique.ry), cos(jeu.voiture.physique.ry)))
	r.rangee = p.affaire != null and p.affaire.phase == "marche" and recul < -5.0 and ecart < 12.0 and jeu.voiture.choc_recent < 0.5
	var t2 := await _piloter_a(0.0, 20.0, _phase(p, "dialogue"))
	var a := p.affaire
	r.portiere = a.agent != null and Vector2(a.agent.position.x, a.agent.position.z).distance_to(p.joueur().p) < 2.2
	r.panneau = Interface.panneau_actif() == a.panneau and a.panneau != null
	# le contrôle va à son terme : un panneau fermé sans réponse se rouvre
	a.panneau.fermer()
	await _images(4)
	r.rouvre = Interface.panneau_actif() == a.panneau and a.resultat.is_empty()
	var avant := Partie.argent
	a.panneau.appuyer("Coopérer : « Vous avez raison, je paie. »")
	await _images(2)
	var du: Dictionary = BaremePolice.calculer(a.infractions[0])
	r.amende = is_equal_approx(avant - Partie.argent, du.montant) and p.dossier.points == 12 - int(du.points) and p.dossier.avis.size() == 1 and p.dossier.avis[0].lieu == "Rue Principale"
	r.avis = a.panneau.appuyer("Prendre l'avis")
	var t3 := await _piloter_a(0.0, 20.0, func() -> bool: return p.affaire == null)
	r.fin = p.affaire == null and not u.lumieres and not Interface.bloque_le_jeu() and jeu.voiture_conduite == jeu.voiture
	var t4 := await _piloter_a(0.0, 30.0, func() -> bool: return u.etat == "patrouille" or not p.unites.has(u))
	r.repart = p.unites.has(u) and u.etat == "patrouille" and u.phys == null
	if OS.has_environment("DIAG_POLICE"):
		print("DIAG ", [u.x, u.z, u.ry, u.v, u.etat, u.devant, u.depasse, u.recul, u.chemin.size(), p.joueur()])
	jeu.voiture.commande_externe = {}
	p.reinitialiser()
	return [r.values().all(func(b: bool) -> bool: return b), "%s ; rangée à %.1f m en %.1f s, policier à la portière %.1f s, reparti %.1f s, patrouille reprise %.1f s ; amende %s" % [
		r, ecart, t1, t2, t3, t4, Partie.euros(du.montant)]]


func _test_refus() -> Array:
	var p := _police()
	var r := {}
	var u := _derriere(p, 40.0)
	p.lancer_affaire(u, {"type": "feu"}, "temoin")
	var t := await _piloter_a(40.0, 16.0, _phase(p, "poursuite"))
	var a := p.affaire
	r.refus = a.niveau == 2 and a.infractions.size() == 2 and a.infractions[1].type == "fuite" and absf(t - 12.0) < 0.6
	var ecart := Vector2(u.x, u.z).distance_to(p.joueur().p)
	r.suit = ecart < 30.0 and u.phys.u > 6.0
	# elle ne se gare pas dans le joueur : jamais de contact pendant la filature
	r.sans_choc = not u.heurt and jeu.voiture.choc_recent < 0.5
	# arrêt, puis fuite quand la police s'approche
	await _piloter_a(0.0, 20.0, func() -> bool: return p.affaire.phase != "poursuite")
	r.arret = a.phase == "arret" or a.phase == "marche"
	jeu.voiture.placer(Vector3(u.x + 24.0, 0, 3.2), PI * 0.5)
	jeu.voiture.physique.u = 9.0
	await _piloter_a(40.0, 1.0, _phase(p, "poursuite"))
	r.reparti = a.phase == "poursuite" and a.agent == null
	# choc par la faute du joueur, hors affaire : poursuite immédiate
	u = _derriere(p, 0.0, -25.0)
	u.s = p.routes.proche(Vector2(-11.0, 3.2), PI * 0.5).s
	u.voie = p.routes.proche(Vector2(-11.0, 3.2), PI * 0.5).voie
	u.x = -11.0
	u.v = 0.0
	u.attente = 5.0
	u.poser()
	jeu.voiture.physique.u = 9.0
	await _piloter_a(35.0, 3.0, func() -> bool: return p.affaire != null)
	a = p.affaire
	r.choc = a != null and a.niveau == 2 and a.infractions[0].type == "police" and a.origine == "choc"
	jeu.voiture.commande_externe = {}
	p.reinitialiser()
	return [r.values().all(func(b: bool) -> bool: return b), "%s ; refus après %.1f s ; suivi à %.1f m" % [r, t, ecart]]


## La voiture de police ne bouge pas de `ici`. Sa fiche, sa physique et son corps ensemble : sinon l'écart double à chaque pas, jusqu'à l'infini.
func _clouer(u: UnitePolice, ici: Vector2) -> void:
	u.x = ici.x
	u.z = ici.y
	if u.phys:
		u.phys.x = ici.x
		u.phys.z = ici.y
	u.poser()


## Arrêté au point `o`, la police à 60 m : {fin, t}. `mur` : sa voiture reste où elle est, comme derrière un mur.
func _attendre_police(p: Police, o: Vector2, niveau: int, mur: bool) -> Dictionary:
	_derriere(p, 0.0, -130.0)
	p.auto = false
	jeu.voiture.placer(Vector3(o.x, 0, o.y), 0.0)
	var u: UnitePolice = p.unites[0]
	if mur:
		_clouer(u, o + Vector2(30.0, 0.0))
	p.lancer_affaire(u, {"type": "feu"}, "temoin", {"niveau": niveau})
	var t := 0.0
	while p.affaire and p.affaire.phase in ["sommation", "poursuite"] and t < 80.0:
		if int(t * 30.0) % 10 == 0:
			await _images(1)
		p.etape(1.0 / 30.0)
		t += 1.0 / 30.0
		if mur and p.affaire:
			for v: UnitePolice in p.affaire.engagees:
				_clouer(v, o + Vector2(30.0, 0.0))
	var r := {"fin": "contrôle" if p.affaire and not p.affaire.phase in ["sommation", "poursuite"] else ("toujours là" if p.affaire else "abandon"), "t": t, "dettes": p.dossier.dettes.size()}
	r.lu = " ".join(Interface.notifications_visibles() + Interface._en_attente.map(func(m: Dictionary) -> String: return m.texte))
	Interface.fermer_tout()
	p.finir_affaire()
	return r


func _test_abandon() -> Array:
	var p := _police()
	var r := {}
	var argent := Partie.argent
	for niveau: int in [1, 2]:
		Interface.effacer_notifications()
		var x: Dictionary = await _attendre_police(p, Vector2(30, 49.5), niveau, true)
		r["abandon_%d" % niveau] = x.fin == "abandon" and absf(x.t - 45.0) < 1.0 and x.dettes == 1 and Partie.argent == argent
		r["dit_%d" % niveau] = "n'arrive jusqu'à vous" in x.lu and "50 % plus chère" in x.lu and not "semé" in x.lu
	# sur la route, la même voiture bloquée n'abandonne pas
	var rue: Dictionary = await _attendre_police(p, Vector2(40, 3.2), 1, true)
	r.pas_sur_la_route = rue.fin == "toujours là"
	# en vrai : ou la police arrive, ou elle abandonne ; jamais d'attente sans fin
	var vus := []
	for o: Vector2 in [Vector2(40, 3.2), Vector2(86, 47), Vector2(30, 49.5), Vector2(-93, 38), Vector2(-72, 60), Vector2(62, -72)]:
		var x: Dictionary = await _attendre_police(p, o, 1, false)
		vus.append("%s %s %.0f s" % [o, x.fin, x.t])
		r["fini_%s" % o] = x.fin != "toujours là" and x.t < 80.0
	p.reinitialiser()
	return [r.values().all(func(b: bool) -> bool: return b), "%s ; %s" % [r.keys().filter(func(k: String) -> bool: return not r[k]), ", ".join(vus)]]


func _test_semee() -> Array:
	var p := _police()
	var r := {}
	var u := _derriere(p, 40.0, -130.0)
	p.auto = false
	p.lancer_affaire(u, {"type": "feu"}, "temoin")
	p.etape(0.05)
	# le joueur disparaît de l'autre côté de la ville
	jeu.voiture.placer(Vector3(140, 0, 153.2), PI * 0.5)
	var t := 0.0
	var zone_max := 0.0
	while p.affaire and t < 90.0:
		await _images(1)
		p.etape(1.0 / 60.0)
		t += 1.0 / 60.0
		if p.affaire and not p.affaire.zone.is_empty():
			zone_max = maxf(zone_max, p.affaire.zone.r)
	r.semee = p.affaire == null and t > 13.5 and t < 40.0
	r.zone = zone_max > 80.0
	r.dette = p.dossier.dettes.size() == 1 and p.dossier.dettes[0].montant == roundf(135 * 1.5) and p.dossier.dettes[0].points == 4
	r.solde = p.dossier.points == 12 and p.dossier.avis.is_empty()
	# répit : une minute sans nouvelle affaire
	r.repit = p.infractions.occupee.call()
	p.infractions.temps += 61.0
	r.fin_repit = not p.infractions.occupee.call()
	p.reinitialiser()
	return [r.values().all(func(b: bool) -> bool: return b), "%s ; semée en %.1f s, zone jusqu'à %.0f m" % [r, t, zone_max]]


func _test_reponses() -> Array:
	var p := _police()
	var r := {}
	var repondre := func(infs: Array, niveau: int, choix: String, points: int) -> Dictionary:
		var u := _derriere(p, 0.0)
		p.auto = false
		p.dossier.points = points
		p.lancer_affaire(u, infs[0], "temoin", {"niveau": niveau})
		var a := p.affaire
		for i in range(1, infs.size()):
			a.ajouter(infs[i])
		a.phase = "dialogue"
		a._ouvrir_dialogue()
		a.repondre(choix)
		var res := a.resultat
		Interface.fermer_tout()
		p.reinitialiser()
		return res
	Partie.argent = 100.0
	var petit := {"type": "vitesse", "exces": 12.0, "limite": 50, "vitesse": 62.0}
	var gros := {"type": "vitesse", "exces": 35.0, "limite": 50, "vitesse": 85.0}
	var x: Dictionary = repondre.call([gros, {"type": "feu"}], 1, "excuser", 12)
	r.excuse = x.montant == roundf(315 * 0.9) and x.points == 7
	x = repondre.call([{"type": "feu"}], 1, "excuser", 12)
	r.excuse_legere = x.montant == 108.0 and x.points == 3
	x = repondre.call([gros], 2, "excuser", 12)
	r.excuse_fuite = x.montant == 1680.0 and x.points == 9
	r.dette_permise = Partie.argent < 0.0
	x = repondre.call([petit], 1, "cooperer", 0)
	r.sans_permis = x.montant == 568.0 and x.motifs.size() == 2
	var gagnes := {"petit": 0, "gros": 0, "fuite": 0}
	for i in 200:
		gagnes.petit += 1 if repondre.call([petit], 1, "contester", 12).montant == 0.0 else 0
		gagnes.gros += 1 if repondre.call([gros], 1, "contester", 12).montant == 0.0 else 0
	for i in 40:
		x = repondre.call([gros], 2, "contester", 12)
		gagnes.fuite += 1 if x.montant == 0.0 else 0
	r.contester = absi(gagnes.petit - 80) < 22 and absi(gagnes.gros - 30) < 16 and gagnes.fuite == 0 and x.montant == roundf(1680 * 1.3)
	return [r.values().all(func(b: bool) -> bool: return b), "%s ; contestations acceptées sur 200 : léger %d (40 %%), sérieux %d (15 %%) ; après une fuite %d" % [r, gagnes.petit, gagnes.gros, gagnes.fuite]]


# ═══════════ Étape d ═══════════

## Le joueur glisse sur les rues (sans physique) à `v` m/s en suivant les voies ; la police avance d'un pas.
func _glisser(p: Police, etat: Dictionary, v: float, dt: float) -> void:
	var q := p.routes.avancer(etat.voie, etat.s, v * dt)
	if q.voie != etat.voie and q.voie.genre == "rue" and etat.voie.genre != "rue":
		etat.tours += 1
	# tourne à droite à chaque carrefour (l'avance « tout droit » finirait au bord de la ville)
	var reste: float = etat.voie.longueur - etat.s
	if v * dt >= reste and etat.voie.suivantes.size() > 1:
		var t: Vector2 = p.routes.at(etat.voie, etat.voie.longueur)[1]
		var choix: RoutesPolice.Voie = null
		for id: int in etat.voie.suivantes:
			var w := p.routes.voies[id]
			var fin: Vector2 = p.routes.at(w, w.longueur)[1]
			if w.genre == "raccord" and t.cross(fin) > 0.5:
				choix = w
		if choix:
			q = {"voie": choix, "s": v * dt - reste, "p": p.routes.at(choix, v * dt - reste)[0], "t": p.routes.at(choix, v * dt - reste)[1]}
	etat.voie = q.voie
	etat.s = q.s
	jeu.voiture.placer(Vector3(q.p.x, 0, q.p.y), atan2(q.t.x, q.t.y))
	jeu.voiture.physique.u = v


func _test_niveaux() -> Array:
	var p := _police()
	var r := {}
	var u := _derriere(p, 40.0, -120.0)
	p.auto = false
	p.niveau_impose = 1
	jeu.voiture.set_physics_process(false)
	var q := p.routes.proche(Vector2(-120, 3.2), PI * 0.5)
	var etat := {"voie": q.voie, "s": q.s, "tours": 0}
	p.lancer_affaire(u, {"type": "vitesse", "exces": 30.0, "limite": 50, "vitesse": 80.0}, "temoin")
	var instants := {}
	var maxi_ := {}
	var barrages := 0
	var roles := {}
	var unites_max := 0
	var chevauchements := 0
	var retro := false
	var t := 0.0
	var temps: Array[int] = []
	while t < 330.0 and p.affaire and p.affaire.phase in ["sommation", "poursuite"]:
		_glisser(p, etat, 12.0, 1.0 / 30.0)
		var debut := Time.get_ticks_usec()
		p.etape(1.0 / 30.0)
		temps.append(Time.get_ticks_usec() - debut)
		t += 1.0 / 30.0
		var a := p.affaire
		if a == null:
			break
		if not instants.has(a.niveau):
			instants[a.niveau] = t
		maxi_[a.niveau] = maxi(maxi_.get(a.niveau, 0), a.engagees.size())
		barrages = maxi(barrages, a.poursuite.barrages.size())
		unites_max = maxi(unites_max, p.unites.size())
		retro = retro or p._suivi_de_pres()
		for v in a.engagees:
			roles[v.role] = roles.get(v.role, 0) + 1
		if int(t * 30.0) % 10 == 0:
			p.circulation._construire_cercles()
			await _images(1)
			for i in p.unites.size():
				for k in range(i + 1, p.unites.size()):
					if Circulation._chevauchent(p.unites[i].obstacle, p.unites[k].obstacle):
						chevauchements += 1
	temps.sort()
	var moyen: float = temps.reduce(func(a: int, b: int) -> int: return a + b) / 1000.0 / temps.size()
	var p99 := temps[temps.size() * 99 / 100] / 1000.0
	var pire := temps[-1] / 1000.0
	r.niveau_5 = instants.has(5)
	r.durees = r.niveau_5 and instants[2] > 11.5 and instants[3] - instants[2] >= 44.5 and instants[4] - instants[3] >= 59.5 and instants[5] - instants[4] >= 74.5
	r.renforts = maxi_.get(1, 0) == 1 and maxi_.get(3, 0) >= 2 and maxi_.get(5, 0) >= 3 and maxi_.values().max() <= 5
	r.barrages = barrages >= 1 and barrages <= 2
	r.roles = roles.has("suiveur") and roles.has("intercepteur")
	r.pas_trop = unites_max <= 7 + 5
	r.retro = retro
	r.chevauchements = chevauchements <= 3
	jeu.voiture.set_physics_process(true)
	if OS.has_environment("DIAG_POLICE"):
		print("DIAG ", [t, p.affaire, p.dossier.dettes, instants, maxi_, roles])
	p.reinitialiser()
	r.rangees = p.unites.is_empty()
	return [r.values().all(func(b: bool) -> bool: return b), "%s ; niveaux atteints à %s s ; voitures engagées par niveau %s ; %d voitures de police au plus, %d barrage(s) ; rôles %s ; chevauchements %d ; pas moyen %.2f ms, 99 %% sous %.2f ms, le plus long %.1f ms" % [
		r, instants, maxi_, unites_max, barrages, roles, chevauchements, moyen, p99, pire]]


## Physique réelle : le joueur roule à 45 km/h, la police (niveau 3) le rattrape par l'arrière et par l'avant ; il s'arrête.
func _test_poursuite_reelle() -> Array:
	var p := _police()
	var r := {}
	var u := _derriere(p, 45.0, -140.0)
	jeu.voiture.choc_recent = 0.0
	p.lancer_affaire(u, {"type": "feu"}, "temoin", {"niveau": 2})
	p.affaire.poursuite.monter("essai")
	r.renfort = false
	var t := 0.0
	var ecart_max := 0.0
	while t < 15.0 and p.affaire.phase == "poursuite" and jeu.voiture.physique.x < 130.0:
		await _piloter_a(45.0, 0.1, func() -> bool: return false)
		t += 0.1
		r.renfort = r.renfort or p.affaire.engagees.size() >= 2
		if t > 5.0:
			ecart_max = maxf(ecart_max, Vector2(u.x, u.z).distance_to(p.joueur().p))
	r.colle = ecart_max < 35.0
	r.sans_choc = jeu.voiture.choc_recent < 3.0
	var t2 := await _piloter_a(0.0, 25.0, _phase(p, "dialogue"))
	r.arrete = p.affaire != null and p.affaire.phase == "dialogue"
	var choc := jeu.voiture.choc_recent
	Interface.fermer_tout()
	jeu.voiture.commande_externe = {}
	p.reinitialiser()
	return [r.values().all(func(b: bool) -> bool: return b), "%s ; écart au plus %.0f m ; dialogue %.1f s après l'arrêt ; plus fort contact %.1f m/s" % [r, ecart_max, t2, choc]]


## Neuf fuites d'un joueur simulé (tests/fuite_police.gd). La part de réussites avait été relevée sur 108 fuites, avant et après la
## conduite qui dégage la police des murs. Hors de vue, aucune voiture ne le suit : elles cherchent.
func _test_semer() -> Array:
	var f := (load("res://tests/fuite_police.gd") as GDScript).new() as Node
	f.jeu = jeu
	jeu.add_child(f)
	f.preparer()
	var semees := 0
	var mur := 0.0
	var triche := 0.0
	var piste := 0.0
	var bilan: Array[String] = []
	for trajet in 3:
		for niveau: int in [1, 2, 3]:
			var r: Dictionary = await f.fuir(trajet, niveau, niveau + trajet * 3)
			semees += 1 if r.fin == "semée" else 0
			mur = maxf(mur, r.mur)
			triche = maxf(triche, r.triche)
			piste = maxf(piste, r.piste)
			bilan.append("%s %d %s %.0f s" % [r.trajet, niveau, r.fin, r.t])
	f.queue_free()
	return [semees >= SEMEES_AU_MOINS and mur < 10.0 and triche < 0.1 and piste < ConduitePolice.ALLURE_PISTE + 2.0,
		"%d semées sur 9 ; arrêt contre un mur au plus %.1f s ; sur la trace du joueur au plus à %.1f m/s ; suivi sans être vu %.1f s ; %s" % [semees, mur, piste, triche, bilan]]


## Fuites par les cœurs d'îlot (CoeursIlot), dont trois par celui de Pièces Auto Express : de part en part jusqu'à la rue d'à côté, arrêt sur le parking,
## arrêt derrière les jardinets. Coincée : hors des rues, plus de 10 s sans avancer, à plus de 20 m d'un joueur en vue. Le joueur qui
## s'arrête est contrôlé, ou perdu de vue.
func _test_poursuite_fenetre() -> Array:
	var p := _police()
	var u := _derriere(p, 30.0, 30.0)
	p.lancer_affaire(u, {"type": "feu"}, "temoin", {"niveau": 2})
	p.affaire.poursuite.monter("essai")
	await _images(60)
	var r := {}
	r.poursuite = p.affaire != null and p.affaire.phase == "poursuite"
	Partie.temps_fige = false
	Interface.ouvrir(Panneau.creer("Essai", ""))
	var m := Partie.minute
	var change := 0.0
	for i in 60 * 30:
		await _images(1)
		change += 1.0 / 60.0
		if p.affaire == null or p.affaire.phase != "poursuite":
			break
	r.heure = absf(Partie.minute - m) < 0.01
	r.la_police_continue = p.affaire == null or p.affaire.phase != "poursuite"
	Interface.fermer_tout()
	p.reinitialiser()
	return [r.values().all(func(x: bool) -> bool: return x), "%s ; la poursuite passe à la suite au bout de %.1f s, fenêtre ouverte" % [r, change]]


func _test_poursuite_ilot() -> Array:
	var p := _police()
	var bilan: Array[String] = []
	var bon := true
	# [nom, départ (x), x où il tourne, chemin]
	for cas: Array in [["traverse", 30.0, 76.0, [Vector2(86.5, 30), Vector2(86.0, 47), Vector2(78, 53), Vector2(58, 52), Vector2(30, 49.5), Vector2(12, 49.5), Vector2(3, 58), Vector2(3, 90)]],
			["parking", 30.0, 76.0, [Vector2(86.5, 30), Vector2(86.0, 47), Vector2(96, 52.7), Vector2(104, 52.7)]],
			["jardinets", 30.0, 76.0, [Vector2(86.5, 30), Vector2(86.0, 47), Vector2(78, 53), Vector2(59, 55), Vector2(45.5, 62), Vector2(45.3, 78)]],
			["école", -145.0, -103.0, [Vector2(-93, 16), Vector2(-93, 38), Vector2(-94, 60), Vector2(-94, 81), Vector2(-101, 88), Vector2(-104, 98)]],
			["artisans", -145.0, -114.0, [Vector2(-103.0, -11), Vector2(-102.0, -24), Vector2(-101.8, -52), Vector2(-96, -64), Vector2(-86, -71), Vector2(-66, -71)]],
			["jardin", 30.0, 80.0, [Vector2(90, -12), Vector2(90, -44), Vector2(87, -62), Vector2(84.5, -72), Vector2(91, -87), Vector2(89, -100)]]]:
		var u := _derriere(p, 30.0, cas[1])
		p._rng.seed = 7          # mêmes renforts et mêmes détours à chaque essai
		p.lancer_affaire(u, {"type": "feu"}, "temoin", {"niveau": 2})
		p.affaire.poursuite.monter("essai")
		await _piloter_a(35.0, 8.0, func() -> bool: return jeu.voiture.physique.x > float(cas[2]))
		var v := jeu.voiture
		var immobile := {}
		var pire := 0.0
		var qui := ""
		var t := 0.0
		var chemin: Array = cas[3]
		var k := 0
		while t < 60.0 and p.affaire and p.affaire.phase != "dialogue":
			var ph := v.physique
			var ici := Vector2(ph.x, ph.z)
			while k < chemin.size() and ici.distance_to(chemin[k]) < 4.5:
				k += 1
			if k < chemin.size():
				var d: Vector2 = chemin[k] - ici
				var ecart := wrapf(atan2(d.x, d.y) - ph.ry, -PI, PI)
				v.commande_externe = {"gaz": clampf((minf(9.0, 4.0 + 6.0 * maxf(0.0, cos(ecart))) - ph.u) * 0.5, -1.0, 1.0), "volant": clampf(-ecart * 2.5, -1.0, 1.0), "frein": false, "aides": true}
			else:
				v.commande_externe = {"gaz": -0.6 if ph.u > 0.5 else 0.0, "volant": 0.0, "frein": ph.u < 0.5, "aides": true}
			await _images(1)
			t += 1.0 / 60.0
			for e: UnitePolice in p.affaire.engagees if p.affaire else []:
				var loin: bool = Vector2(e.x, e.z).distance_to(ici) > 20.0 and p.affaire.vu and p.routes.proche(Vector2(e.x, e.z), NAN, 9.0, true).is_empty()
				immobile[e] = float(immobile.get(e, 0.0)) + 1.0 / 60.0 if absf(e.v) < 0.6 and loin else 0.0
				if immobile[e] > pire:
					pire = immobile[e]
					qui = "%s en (%.0f, %.0f)" % [e.role, e.x, e.z]
		var arrete: bool = p.affaire != null and p.affaire.phase == "dialogue"
		# au bout d'une minute : contrôlé, perdu de vue, ou rejoint par une voiture qui roule
		var suivi: bool = p.affaire != null and p.affaire.engagees.any(func(e: UnitePolice) -> bool: return e.role == "suiveur" and absf(e.v) > 2.0)
		bon = bon and (arrete or p.affaire == null or not p.affaire.vu or suivi) and pire < 10.0
		var fin: Array[String] = []
		for e: UnitePolice in p.affaire.engagees if p.affaire else []:
			fin.append("%s à %.0f m en (%.0f, %.0f) à %.0f m/s" % [e.role, Vector2(e.x, e.z).distance_to(Vector2(v.physique.x, v.physique.z)), e.x, e.z, e.v])
		bilan.append("%s : trajet %d/%d, arrêté %s en %.0f s, immobile au plus %.1f s (%s)%s" % [cas[0], k, chemin.size(), arrete, t, pire, qui, "" if arrete else " (%s ; %s)" % [p.affaire.phase if p.affaire else "affaire close", fin]])
		Interface.fermer_tout()
		v.commande_externe = {}
		p.reinitialiser()
	return [bon, " ; ".join(bilan)]


func _test_fin_poursuite() -> Array:
	var p := _police()
	var r := {}
	var u := _derriere(p, 0.0, -60.0)
	p.auto = false
	p.lancer_affaire(u, {"type": "feu"}, "temoin", {"niveau": 2})
	for i in 5:
		p.affaire.poursuite.monter("essai")
	r.niveau_maxi = p.affaire.niveau == 5
	var a := p.affaire
	a.phase = "dialogue"
	a._ouvrir_dialogue()
	a.repondre("cooperer")
	r.frais = a.resultat.montant == 135.0 + 1500.0 + 150.0 and a.resultat.points == 10
	Interface.fermer_tout()
	p.finir_affaire()
	# à deux, chez l'hôte : les deux fenêtres disent que rien n'est pris dans sa partie à lui, et c'est vrai ; seul, elles n'en parlent pas
	for invite: bool in [true, false]:
		Partie.invite = invite
		jeu.atelier.nom_ami = "Léa" if invite else ""
		p.lancer_affaire(_derriere(p, 0.0, -60.0), {"type": "feu"}, "temoin")
		a = p.affaire
		a.phase = "dialogue"
		a._ouvrir_dialogue()
		var argent := Partie.argent
		var dit := [MotsBE.lu(a.panneau)]
		a.repondre("cooperer")
		dit.append(MotsBE.lu(a.panneau))
		r["chez_ami_%s" % invite] = dit.all(func(t: String) -> bool: return ("dans la partie de Léa" in t and "rien n'est pris dans la vôtre" in t) == invite) and (Partie.argent == argent) == invite
		Interface.fermer_tout()
		p.finir_affaire()
		# flashé, puis semé : mêmes mots
		for quoi: String in ["flashe", "seme"]:
			var derriere := _derriere(p, 0.0, -60.0)
			Interface.effacer_notifications()
			var dettes := p.dossier.dettes.size()
			if quoi == "flashe":
				p.flasher({"type": "vitesse", "exces": 12.0, "limite": 50, "vitesse": 62.0})
			else:
				p.lancer_affaire(derriere, {"type": "feu"}, "temoin")
				p.affaire._echapper()
			var lu := " ".join(Interface.notifications_visibles() + Interface._en_attente.map(func(m: Dictionary) -> String: return m.texte))
			r["%s_%s" % [quoi, invite]] = ("dans la partie de Léa" in lu) == invite and ("par courrier" in lu) != invite and p.dossier.dettes.size() == dettes + 1
		p.dossier.dettes.clear()
	# le joueur garde sa voiture, qui roule, et n'est ni déplacé ni immobilisé
	var avant := jeu.voiture.global_position
	r.voiture = jeu.voiture_conduite == jeu.voiture and jeu.voitures.has(jeu.voiture) and jeu.voiture.reglages.is_empty()
	await _piloter_a(30.0, 3.0, func() -> bool: return false)
	r.roule = jeu.voiture.global_position.distance_to(avant) > 8.0
	jeu.voiture.commande_externe = {}
	# rétroviseur : affiché quand une voiture allumée suit de près, notifications décalées, puis tout revient
	u = _derriere(p, 0.0, -60.0)
	p.auto = false
	p.lancer_affaire(u, {"type": "feu"}, "temoin")
	await get_tree().process_frame
	await get_tree().process_frame
	r.retro = p.retro.visible and p.retro.images > 0 and Interface._notifications.offset_top > 100.0
	# réglage : rien en qualité Basse, 4 vues par seconde en Moyenne, 8 au-dessus, ou le choix du joueur
	var qualite := Reglages.qualite
	var choix := []
	for q in 4:
		Reglages.qualite = q
		choix.append(Reglages.vues_retroviseur())
	Reglages.qualite = 0
	await get_tree().process_frame
	await get_tree().process_frame
	r.retro_basse = not p.retro.visible and choix == [0, 4, 8, 8]
	Reglages.retroviseur = 2
	r.retro_choix = Reglages.vues_retroviseur() == 4
	Reglages.retroviseur = 0
	Reglages.qualite = 2
	await get_tree().process_frame
	r.retro_revient = p.retro.visible
	Reglages.qualite = qualite
	p.reinitialiser()
	await get_tree().process_frame
	await get_tree().process_frame
	r.retro_cache = not p.retro.visible and Interface._notifications.offset_top == 16.0
	return [r.values().all(func(b: bool) -> bool: return b), str(r)]


# ═══════════ Étape e ═══════════

func _test_radars() -> Array:
	var p := _police()
	var r := {}
	p.infractions.scenes = false
	var liste := p.radars.radars
	var trop_pres := 0
	var mal := 0
	for i in liste.size():
		var q := Reseau.principal().plus_proche(liste[i].p.x, liste[i].p.y, 2.0)
		if q.is_empty() or not q.classe in ["autoroute", "nationale"] or absf(q.o) < q.demi:
			mal += 1
		for k in range(i + 1, liste.size()):
			if liste[i].p.distance_to(liste[k].p) < 500.0:
				trop_pres += 1
	r.places = liste.size() >= 5 and liste.size() <= 10 and trop_pres == 0 and mal == 0
	# passage devant le premier radar, à sa gauche, dans le sens de la voie : trop vite, dans la tolérance, puis à contresens
	var rad: Dictionary = liste[0]
	var sens := Vector2(sin(rad.ry), cos(rad.ry))
	var gauche := Vector2(sens.y, -sens.x)
	var limite: int = rad.limite
	var passer := func(kmh: float, dir: float) -> int:
		p.dossier.dettes.clear()
		rad.flash = 0.0
		for i in 80:
			p.radars.etape(0.02, {"p": rad.p + gauche * 5.0 - sens * dir * (40.0 - i), "ry": rad.ry if dir > 0.0 else rad.ry + PI, "v": kmh / 3.6, "au_volant": true})
		return p.dossier.dettes.size()
	r.tolerance = passer.call(limite + 4.0, 1.0) == 0
	r.contresens = passer.call(limite + 25.0, -1.0) == 0
	var avant := p.hud.flashs
	r.flash = passer.call(limite + 25.0, 1.0) == 1 and p.hud.flashs == avant + 1
	r.dette = p.dossier.dettes[0].montant == 135.0 and p.dossier.dettes[0].points == 2
	# gros excès près de la ville : une patrouille part à la recherche du joueur
	p.dossier.dettes.clear()
	jeu.voiture.placer(Vector3(0, 0, 60), 0.0)
	p.etape(0.01)
	p.flasher({"type": "vitesse", "exces": 42.0, "limite": 50, "vitesse": 92.0})
	r.patrouille = p.affaire != null and p.affaire.origine == "radar" and p.affaire.zone.r == 110.0 and p.dossier.dettes.is_empty()
	p.reinitialiser()
	# contrôle au bord de la route : hors de la voie, il voit l'excès et flashe
	p.nuit_imposee = 0
	jeu.voiture.placer(Vector3(0, 0, 3.2), PI * 0.5)
	p._lire_joueur()
	var c: UnitePolice = null
	for i in 20:
		if c == null:
			c = p.poser_controle_radar()
	r.controle = c != null and p.routes.proche(Vector2(c.x, c.z), c.ry, 6.0).d > 2.3 and p.poser_controle_radar() == null
	if c:
		var pos := Vector2(c.x, c.z) - Vector2(sin(c.ry), cos(c.ry)) * 40.0 + Vector2(cos(c.ry), -sin(c.ry)) * 2.5
		avant = p.hud.flashs
		_sans_affaire(p)
		var constat := _rouler(p, pos, c.ry, 110.0, 2.0)
		r.constat = not constat.is_empty() and constat.unite == c and p.hud.flashs == avant + 1
	p.reinitialiser()
	return [r.values().all(func(b: bool) -> bool: return b), "%s ; %d radars fixes, le premier sur une route à %d km/h" % [r, liste.size(), limite]]


func _test_regions() -> Array:
	var p := _police()
	var c := p.circulation
	var r := {}
	c.auto = false
	p.verbalise = false
	p.nuit_imposee = 0
	p.niveau_impose = 1
	# une patrouille sort de la ville par l'est et continue sur la nationale
	p.joueur_fixe = Vector2(330, 60)
	var q := p.routes.proche(Vector2(250, 3.2), PI * 0.5)
	var u := p.nouvelle(Vector2(250, 3.2), PI * 0.5, "patrouille")
	u.voie = q.voie
	u.s = q.s
	u.suivante = p._choisir(u.voie, u)
	var suites := [u.voie.suivantes.size(), u.voie.longueur]
	var saut := 0.0
	var avant := Vector2(u.x, u.z)
	for i in 1200:
		p.etape(0.05)
		if not p.unites.has(u):
			break
		saut = maxf(saut, avant.distance_to(Vector2(u.x, u.z)))
		avant = Vector2(u.x, u.z)
	r.sort = avant.x > 400.0 and saut < 2.5
	# patrouilles voulues : moins sur les routes qu'en ville, presque jamais en campagne ni en montagne
	var part := {}
	for lieu: Array in [["ville", Vector2(-40, 8)], ["route", Vector2(400, 60)], ["campagne", Vector2(-1300, 450)], ["montagne", Vector2(700, -1300)]]:
		p.joueur_fixe = lieu[1]
		p._lire_joueur()
		var n := 0
		for i in 1000:
			p.nouveau_tirage()
			n += p.voulues()
		part[lieu[0]] = n / 10.0
	r.presence = absf(part.ville - 60.0) < 6.0 and absf(part.route - 40.0) < 6.0 and part.campagne < 14.0 and part.montagne < 14.0
	# elles apparaissent et roulent partout, sur la route, dans le relief compris
	var vues := {}
	var hors_route := 0
	var pire := 0
	for lieu: Array in [["port", Vector2(1900, 500)], ["pins", Vector2(0, 1250)], ["autoroute", Vector2(400, 440)], ["montagne", Vector2(700, -1300)]]:
		p.reinitialiser()
		p.joueur_fixe = lieu[1]
		p._lire_joueur()
		for essai in 10:
			if p.unites.size() < 2:
				p._lancer_patrouille()
		vues[lieu[0]] = p.unites.size()
		for i in 600:
			var debut := Time.get_ticks_usec()
			p.etape(0.05)
			pire = maxi(pire, Time.get_ticks_usec() - debut)
			for w in p.unites:
				if w.etat == "patrouille" and p.routes.proche(Vector2(w.x, w.z), NAN, 6.0).is_empty():
					hors_route += 1
	r.partout = vues.values().all(func(n: int) -> bool: return n >= 1) and hors_route == 0
	# regard hors de la ville : le bâtiment du commissariat cache la vue
	await _images(2)
	r.regard = not p.vue_degagee(Vector2(345, 10), Vector2(345, 40)) and p.vue_degagee(Vector2(320, 0), Vector2(400, 0))
	p.reinitialiser()
	return [r.values().all(func(b: bool) -> bool: return b), "%s ; %d voies ; patrouilles voulues pour 100 : %s ; posées : %s ; pas le plus long %.1f ms" % [
		r, p.routes.voies.size(), part, vues, pire / 1000.0] + (" ; sortie : %s en %s" % [suites, avant] if not r.sort else "")]


func _test_commissariat() -> Array:
	var p := _police()
	var r := {}
	p.verbalise = false
	p.niveau_impose = 1
	p.joueur_fixe = Vector2(100, 3)      # à 246 m : assez loin pour ne pas les voir arriver
	p.etape(0.05)
	var garees := p.unites.filter(func(u: UnitePolice) -> bool: return u.etat == "garee")
	r.garees = garees.size() == 2
	# renfort : une voiture garée part (elle n'en ajoute pas)
	var n := p.unites.size()
	var u := p.envoyer(Vector2(200, 3), false, true)
	r.renfort = garees.has(u) and p.unites.size() == n
	p.lancer_affaire(u, {"type": "accident"}, "appel", {"recherche": {"p": Vector2(200, 3), "r": 90.0}})
	var de := Vector2(u.x, u.z)
	for i in 600:
		await _images(1)
		p.etape(1.0 / 60.0)
	r.roule = Vector2(u.x, u.z).distance_to(de) > 60.0
	p.finir_affaire()
	p.reinitialiser()
	# loin : plus de voitures garées
	p.etape(0.05)
	p._chrono = 0.0
	p.joueur_fixe = Vector2(-280, 0)
	p.etape(0.05)
	r.loin = not p.unites.any(func(v: UnitePolice) -> bool: return v.etat == "garee")
	# porte : le carnet s'ouvre sur les amendes
	var porte: Array = jeu.interactions.liste.filter(func(i: Interactif) -> bool: return i.nom == "police:commissariat")
	porte[0].action.call()
	var c := Interface.panneau_actif() as Panneau
	r.porte = c != null and c._onglets.get_tab_title(c.onglet_courant()) == "Amendes"
	c.fermer()
	p.reinitialiser()
	return [r.values().all(func(b: bool) -> bool: return b), str(r)]


func _test_conformite() -> Array:
	var p := _police()
	var r := {}
	p.infractions.scenes = false
	p.nuit_imposee = 0
	var etat := {"inf": [{"txt": "vitres avant trop teintées", "fix": "Retirez le film des vitres avant.", "g": 1}], "ct_jours": 0}
	var croiser := func(distance: float) -> Dictionary:
		var u := p.nouvelle(Vector2(30 + distance, -3.2), -PI * 0.5, "patrouille")
		var d := _rouler(p, Vector2(30, 3.2), PI * 0.5, 0.5, 1.5)
		if p.unites.has(u):
			p.retirer(u)
		return d
	r.non_branchee = croiser.call(12.0).is_empty()
	p.infractions.conformite = func(_v: Voiture) -> Dictionary: return etat
	_sans_affaire(p)
	r.trop_loin = croiser.call(32.0).is_empty()
	# part des contrôles, sans puis avec contrôle technique ; délai de quatre minutes après chacun
	var n := {false: 0, true: 0}
	for ct: bool in [false, true]:
		etat.ct_jours = 100 if ct else 0
		for i in 200:
			p.infractions.temps += 241.0
			if not croiser.call(12.0).is_empty():
				n[ct] += 1
	r.frequence = absi(n[false] - 160) < 20 and absi(n[true] - 50) < 22
	var de_suite := 0
	etat.ct_jours = 0
	p.infractions.temps += 241.0
	for i in 20:
		if not croiser.call(12.0).is_empty():
			de_suite += 1
	r.espaces = de_suite <= 1
	# arrêté : amende ; semé : rien pour la conformité, et rien du tout si c'était le seul motif
	p.infractions.constatee = p.lancer_affaire
	var inf := {"type": "modifie", "motifs": ["vitres avant trop teintées"], "conseils": ["Retirez le film."], "ct": false, "grave": false}
	p.lancer_affaire(p.nouvelle(Vector2(20, 3.2), PI * 0.5, "patrouille"), inf, "controle")
	r.motif = p.hud.titre_alerte() == "CONTRÔLE" and p.affaire.texte_etat().contains("vitres avant trop teintées")
	p.affaire._echapper()
	r.semee = p.affaire == null and p.dossier.dettes.is_empty()
	p.lancer_affaire(p.nouvelle(Vector2(20, 3.2), PI * 0.5, "patrouille"), inf, "controle", {"niveau": 2})
	p.affaire._echapper()
	r.fuite_seule = p.dossier.dettes.size() == 1 and p.dossier.dettes[0].montant == 2250.0 and p.dossier.dettes[0].motifs.size() == 1
	p.reinitialiser()
	return [r.values().all(func(b: bool) -> bool: return b), "%s ; contrôles sur 200 rencontres : %d sans contrôle technique (80 %%), %d avec (25 %%)" % [r, n[false], n[true]]]


func _test_courrier() -> Array:
	var p := _police()
	var r := {}
	var d := p.dossier
	Partie.argent = 1000.0
	d.dettes = [{"montant": 203.0, "points": 4, "jour": 1, "motifs": ["Feu rouge non respecté"]}, {"montant": 68.0, "points": 1, "jour": 1, "motifs": ["Excès"]}]
	Partie.jour = 2
	Partie.nouveau_jour.emit(2)
	r.preleve = Partie.argent == 729.0 and d.points == 7 and d.dettes.is_empty() and d.avis.size() == 2 and d.avis[0].jour == 2
	for j in range(3, 9):
		Partie.jour = j
		Partie.nouveau_jour.emit(j)
	r.pas_encore = d.points == 7
	Partie.jour = 9
	Partie.nouveau_jour.emit(9)
	r.recupere = d.points == 8 and d.derniere == 9
	d.dettes = [{"montant": 135.0, "points": 2, "jour": 9, "motifs": ["Excès"]}]
	var c := Carnet.ouvrir(jeu)
	var textes: Array[String] = []
	for n in c.find_children("*", "", true, false):
		if n is RichTextLabel or n is Label:
			textes.append(n.text)
	var tout := "\n".join(textes)
	r.onglet = tout.contains("8/12") and tout.contains("1 amende à recevoir") and tout.contains("PV-0002") and tout.contains("Feu rouge non respecté")
	c.fermer()
	# limitation au compteur
	jeu.voiture.placer(Vector3(150 - 3.2, 0, 60), 0.0)
	p._t_limite = 0.0
	p._process(0.02)
	r.compteur = jeu.hud.compteur.limite == 70
	Partie.jour = 1
	return [r.values().all(func(b: bool) -> bool: return b), str(r)]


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
	_sans_affaire(p)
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
	# mise en scène : 10 % × 0,6 = 6 %, y compris la toute première infraction d'une partie neuve (écart voulu : à coup sûr
	# sur le web) ; la patrouille arrive derrière, dans le même sens
	p.infractions.scenes = true
	var venues := 0
	var devant := 0
	for i in 800:
		p.reinitialiser()
		p.dossier.lire({})
		var scene := _rouler(p, Vector2(20, 3.2), PI * 0.5, 80.0, 1.5)
		if not scene.is_empty():
			venues += 1
			if scene.origine != "scene" or scene.unite.x > jeu.voiture.physique.x - 30.0:
				devant += 1
	r.derriere = venues > 0 and devant == 0
	# un seul tirage toutes les deux minutes, même si l'excès continue
	p.reinitialiser()
	_rouler(p, Vector2(-140, 3.2), PI * 0.5, 80.0, 1.5)
	r.delai = absf(p.infractions._prochaine_scene - p.infractions.temps - 120.0) < 1.0
	r.rares = venues >= 28 and venues <= 68       # 48 attendues ± 3 écarts types
	p.dossier.scenes = 0
	p.reinitialiser()
	return [r.values().all(func(b: bool) -> bool: return b), "%s ; première infraction non vue : patrouille dans %.1f %% de 800 parties (6 %% attendus)" % [r, venues / 8.0]]


func _test_chocs() -> Array:
	var p := _police()
	var c := p.circulation
	c.auto = false
	p.nuit_imposee = 0
	_sans_affaire(p)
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
	# au garage : au pas devant la porte, un passant frôlé n'amène pas la police ; à pied dedans, jamais d'étoile
	var cap := jeu.garage.portes_u[0]
	var devant := jeu.garage.W(cap, -2.0)
	p.infractions.reinitialiser()
	jeu.voiture.placer(devant, 0.0)
	ph.u = 4.0
	q = c.poser_pieton(devant.x, devant.z)
	q.x = devant.x
	q.z = devant.z
	p.infractions.etape(0.02)
	p.infractions.choc_ville({"allure": 4.0})
	p.infractions.etape(0.02)
	p.infractions.choc_police(p.nouvelle(Vector2(devant.x, 1.9), PI * 0.5, "patrouille"))
	r.garage = p.infractions._appel.is_empty() and p.infractions.derniere.is_empty()
	p.infractions._appel = {"infraction": {"type": "pieton"}, "t": 0.01, "p": Vector2(devant.x, devant.z)}
	ph.u = 0.0
	jeu.descendre()
	jeu.pieton.placer(jeu.garage.W(cap, 4.0), 0.0)
	for i in 600:                          # dix secondes de travail à pied, une patrouille devant la porte
		p.infractions.etape(0.02)
	r.a_pied_au_garage = p.infractions.derniere.is_empty() and p.infractions._appel.is_empty()
	jeu.monter(jeu.voiture)
	# il laisse passer, ou s'écarte
	jeu.voiture.placer(Vector3(20, 0, 3.2), PI * 0.5)
	ph.u = 4.0
	q.on = true
	q.x = 26.0
	q.z = 3.6
	c._lire_joueur()
	for i in 40:
		c._maj_pieton(q, 1.0 / 60.0)
	r.s_ecarte = absf(q.z - 3.2) > ph.W * 0.5 + 0.5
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


func _test_choc_client() -> Array:
	var p := _police()
	var r := {}
	var cl := jeu.ajouter_voiture(Color.WHITE, Vector3(-60.0, 0, 3.2), PI * 0.5, "golf7")
	var chocs := []
	var suivre := func(nom: String, d: Dictionary) -> void:
		if nom in ["police:choc", "circulation:choc"]:
			chocs.append([nom, d.get("faute", true)])
	Partie.evenement.connect(suivre)
	for a_pied: bool in [true, false]:
		var u := _derriere(p, 0.0)
		p.auto = false
		if a_pied:
			jeu.descendre()
		elif jeu.mode != "volant":
			jeu.monter(jeu.voiture)
		cl.placer(Vector3(u.x - 12.0, 0, u.z), PI * 0.5)
		chocs.clear()
		cl.commande_externe = {"gaz": 1.0, "volant": 0.0, "frein": false}
		cl.physique.u = 8.0
		await _images(150)
		cl.commande_externe = {}
		r["touchee_%s" % a_pied] = chocs.size() >= 1
		r["innocent_%s" % a_pied] = p.affaire == null and not chocs.any(func(c: Array) -> bool: return c[1])
	Partie.evenement.disconnect(suivre)
	if jeu.mode != "volant":
		jeu.monter(jeu.voiture)
	return [r.values().all(func(b: bool) -> bool: return b), "%s ; %s" % [r, chocs]]


func _test_choc_faute() -> Array:
	var p := _police()
	var c := p.circulation
	c.auto = false
	p.auto = false
	_sans_affaire(p)
	c.poser_voiture(0, 1, 1, 40.0, 0.0)
	c.etape(0.02)
	var i: int = c.voitures.find_custom(func(o: Dictionary) -> bool: return o.on)
	var v: Dictionary = c.voitures[i]
	if jeu.mode != "volant":
		jeu.monter(jeu.voiture)
	var ph := jeu.voiture.physique
	var av := Vector2(sin(v.ry), cos(v.ry))
	var r := {}
	for cas: Array in [["on_me_fonce_dessus", 12.0, 3.0, false], ["je_percute", 0.0, 8.0, true]]:      # nez à nez : vitesse de l'autre, du joueur, faute
		p.infractions.reinitialiser()
		ph.placer(v.x + av.x * 4.4, v.z + av.y * 4.4, v.ry + PI)
		ph.u = cas[2]
		v.v = cas[1]
		c._dernier_choc = -99.0
		var contact := Vector3(v.x + av.x * 2.2, 0.5, v.z + av.y * 2.2)
		var choc := c.choc_joueur(i, ph, Vector3(av.x, 0, av.y), contact, Vector3(ph.x, 0, ph.z))
		r[cas[0]] = choc > 3.0 and p.infractions._choc.is_empty() != cas[3]
	ph.u = 0.0
	c.vider()
	return [r.values().all(func(b: bool) -> bool: return b), str(r)]


func _test_manoeuvre_affaire() -> Array:
	var p := _police()
	var r := {}
	var devant := jeu.garage.W(jeu.garage.portes_u[0], -2.0)
	for cas: Array in [["au_garage", devant, false], ["dans_la_rue", Vector3(-20.0, 0, 3.2), true]]:
		var u := _derriere(p, 0.0)
		p.auto = false
		p.lancer_affaire(u, {"type": "accident"}, "temoin")
		var a := p.affaire
		jeu.voiture.placer(cas[1], 0.0)
		jeu.voiture.physique.u = 4.0
		var q := p.circulation.poser_pieton(cas[1].x, cas[1].z)
		q.x = cas[1].x
		q.z = cas[1].z
		u.heurt = true
		a._chocs(p.joueur())
		r[cas[0]] = (a.niveau >= 2) == cas[2] and a.infractions.any(func(i: Dictionary) -> bool: return i.type == "fuite") == cas[2] and not u.heurt
		p.circulation.vider()
		p.reinitialiser()
	jeu.voiture.physique.u = 0.0
	return [r.values().all(func(b: bool) -> bool: return b), str(r)]


## Les textes du web, dits plus simplement dans le jeu : mêmes montants, mêmes points, mêmes motifs.
static func _texte_du_jeu(web: String) -> String:
	for r: Array in [["Collision avec un véhicule (défaut de maîtrise)", "Collision avec un véhicule"], ["(fuite devant la police)", "(vous ne vous êtes pas arrêté)"],
			["Véhicule non conforme", "Voiture modifiée sans autorisation"], ["non homologuées", "non autorisées"], ["permis invalidé", "permis invalidé (plus aucun point)"],
			["(contrôle technique valable : amende réduite)", "(contrôle technique à jour : amende réduite de moitié)"],
			["(voiture très modifiée : amende majorée)", "(très modifiée et sans contrôle technique : amende plus forte)"]]:
		web = web.replace(r[0], r[1])
	return web


func _test_douce() -> Array:
	var p := _police()
	p.auto = false
	var inf := p.infractions
	var r := {}
	# les cinq accrochages les plus forts d'une partie jouée (m/s), puis un choc à 30 km/h contre une voiture arrêtée
	var restes := []
	for c: Array in [[1.7, 2.5], [2.2, -2.2], [1.3, 2.55], [2.0, 2.77], [1.8, 2.6], [3.9, 6.0], [4.1, 6.0], [8.3, 8.3]]:
		inf._choc = {}
		inf.choc_ville({"vitesse": c[0], "allure": c[1], "faute": true})
		restes.append(inf._choc.is_empty())
	r.rue = restes == [true, true, true, true, true, true, false, false]
	# patrouille, hors affaire puis pendant : petit choc, vrai choc
	for cas: Array in [["petit", 4.0, 1, "accrochage", 135.0], ["fort", 9.0, 2, "police", 2250.0]]:
		var u := _derriere(p, 0.0)
		p.auto = false
		jeu.voiture.placer(Vector3(-20.0, 0, 3.2), 0.0)
		inf.choc_police(u, cas[1])
		r[cas[0]] = p.affaire != null and p.affaire.niveau == cas[2] and p.affaire.infractions[0].type == cas[3] and p.affaire.total().montant == cas[4]
		u = _derriere(p, 0.0)
		p.auto = false
		p.lancer_affaire(u, {"type": "vitesse", "exces": 12.0, "limite": 50, "vitesse": 62.0}, "temoin")
		jeu.voiture.placer(Vector3(-20.0, 0, 3.2), 0.0)
		u.heurt = true
		u.force_heurt = cas[1]
		p.affaire._chocs(p.joueur())
		r[cas[0] + "_pendant"] = (p.affaire.niveau >= 2) == (cas[2] == 2) and p.affaire.infractions.any(func(i: Dictionary) -> bool: return i.type == cas[3])
	# la nuit : une étoile s'éteint, sans courrier ; deux étoiles restent
	for niveau: int in [1, 2]:
		var u := _derriere(p, 0.0)
		p.auto = false
		p.lancer_affaire(u, {"type": "feu"}, "temoin", {"niveau": niveau})
		inf._appel = {"infraction": {"type": "accident"}, "t": 5.0, "p": Vector2.ZERO}
		Partie.minute = 22.0 * 60.0
		(jeu.get_meta("carriere") as Carriere).immo.dormir("appart")
		r["nuit_%d" % niveau] = (p.affaire == null) == (niveau == 1) and p.dossier.dettes.is_empty() and inf._appel.is_empty()
	p.reinitialiser()
	return [r.values().all(func(b: bool) -> bool: return b), str(r)]


## Accord du joueur (31 décembre) : écart voulu avec le web, noté dans PARITE.md. La police le voit en permanence ; il ne s'arrête pas.
func _test_rentrer_au_pas() -> Array:
	var p := _police()
	var car := jeu.get_meta("carriere") as Carriere
	car.embaucher("meca")
	var delais := {}
	var mal: Array[String] = []
	# [cas, x, z, km/h, puis après 8 s : x, km/h ; phase attendue, délai attendu (s)]
	for cas: Array in [["au pas chez soi", -77.0, 10.0, 8.0, -77.0, 8.0, "poursuite", 32.0], ["plus vite chez soi", -77.0, 10.0, 12.0, -77.0, 12.0, "poursuite", 12.0],
			["au pas dans la rue", -40.0, 3.2, 8.0, -40.0, 8.0, "poursuite", 12.0], ["au pas devant un autre garage", -78.0, -9.0, 8.0, -78.0, 8.0, "poursuite", 12.0],
			["chez soi 8 s puis s'en va", -77.0, 10.0, 8.0, -30.0, 40.0, "poursuite", 20.0], ["arrêté chez soi", -77.0, 10.0, 0.0, -77.0, 0.0, "arret", 0.0]]:
		p.reinitialiser()
		p.active = true
		p.auto = false
		var u := p.nouvelle(Vector2(cas[1] + 14.0, 1.9), PI * 0.5, "patrouille")
		jeu.monter(jeu.voiture)
		p.lancer_affaire(u, {"type": "feu"}, "temoin")
		var t := 0.0
		while t < 60.0 and p.affaire and p.affaire.phase == "sommation":
			var x: float = cas[1] if t < 8.0 else cas[4]
			jeu.voiture.placer(Vector3(x, 0, cas[2] if x == cas[1] else 3.2), PI * 0.5)
			jeu.voiture.physique.u = float(cas[3] if t < 8.0 else cas[5]) / 3.6
			u.x = x + 12.0
			u.z = 3.2
			if u.phys:
				u.phys.x = u.x
				u.phys.z = u.z
				u.phys.u = 0.0
				u.phys.w = 0.0
			p.affaire.vu = true
			p.affaire._t_regard = 9.0
			p.affaire._poursuivre(1.0 / 60.0, p.joueur())
			t += 1.0 / 60.0
		delais[cas[0]] = roundi(t)
		if p.affaire == null or p.affaire.phase != cas[6] or absf(t - cas[7]) > 1.0:
			mal.append("%s : %s" % [cas[0], p.affaire.phase if p.affaire else "rien"])
	p.reinitialiser()
	return [mal.is_empty(), "délai avant le refus (s) : %s%s" % [delais, "" if mal.is_empty() else " ; " + " | ".join(mal)]]


## Une unité posée avant que son modèle soit prêt garde sa caisse simple et n'attend rien ; prête, elle prend la vraie carrosserie.
func _test_carrosseries() -> Array:
	var p := _police()
	p.reinitialiser()
	var r := {}
	var pretes: Dictionary = PreparationPolice._pretes.duplicate()
	PreparationPolice._pretes.clear()
	var attendus := FabriqueVoitures.attendus.size()
	var u := p.nouvelle(Vector2(-65.5, -3.2), 0.0, "patrouille")
	r.simple = u.carrosserie == null and u._simple.all(func(g: GeometryInstance3D) -> bool: return g.visible and g.visibility_range_begin == 0.0)
	r.rien_de_calcule = FabriqueVoitures.attendus.size() == attendus
	PreparationPolice._pretes.merge(pretes)
	for id: String in UnitePolice.MODELES:
		FabriqueVoitures.modele(id)
	p.preparation._ready()
	p.preparation.finir()
	r.livrees = UnitePolice.MODELES.all(func(id: String) -> bool: return PreparationPolice.prete(id))
	attendus = FabriqueVoitures.attendus.size()
	for k in 16:
		u.poser()
		await get_tree().process_frame
	r.habillee = u.carrosserie != null
	var pire := 0.0
	for etat: String in ["patrouille", "radar", "barrage", "patrouille", "patrouille"]:
		var t := Time.get_ticks_usec()
		var q := p.nouvelle(Vector2(-90.0, -3.2), 0.0, etat)
		pire = maxf(pire, (Time.get_ticks_usec() - t) / 1000.0)
		r["poste_" + etat] = q.modele == UnitePolice.POSTES.get(etat, q.modele) and q.mecanique in UnitePolice.MECANIQUES and q.carrosserie != null
		p.retirer(q)
	r.toujours_rien = FabriqueVoitures.attendus.size() == attendus
	if u.carrosserie:
		var c := u.carrosserie
		# de près, de loin, caisse simple : les trois se relaient sans trou, à chaque réglage
		for q in [0, 2]:
			Carrosserie.regler_qualite(get_tree(), q)
			var detail := CarrosseriePolice.detail()
			r["relais_%d" % q] = c._pres.all(func(g: GeometryInstance3D) -> bool: return g.visibility_range_end == detail) \
				and c._loin.all(func(g: GeometryInstance3D) -> bool: return g.visibility_range_begin < detail and g.visibility_range_end == CarrosseriePolice.portee()) \
				and u._simple.all(func(g: GeometryInstance3D) -> bool: return g.visibility_range_begin < CarrosseriePolice.portee() and g.visibility_range_begin > detail)
		var avant := c._angle
		u.v = 5.0
		u.z += 0.4
		u.poser()
		r.roues = absf(c._angle - avant - 0.4 / c._rayon) < 0.001
		u.v = 4.0
		u.poser()
		r.stop = c._mat_feux.emission_energy_multiplier > 3.0
	p.reinitialiser()
	var ok := r.values().all(func(x: bool) -> bool: return x)
	var octets := 0
	for id: String in UnitePolice.MODELES:
		for k: String in ["pres", "loin"]:
			var a := (PreparationPolice.livree(id)[k] as ArrayMesh).surface_get_arrays(0)
			octets += (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() * 20 + (a[Mesh.ARRAY_INDEX] as PackedInt32Array).size() * 2      # position, normale, couleur ; indices
	return [ok and octets < 1500000, "%s ; pose la plus longue %.2f ms ; livrées : %d ko" % [r, pire, octets / 1024]]


## Vu en jouant : libérée juste après son arrivée, cette voiture n'avait encore jamais été conduite (erreur de calcul à chaque pas).
func _test_renfort_libere() -> Array:
	var p := _police()
	var u := _derriere(p, 0.0)
	await _piloter_a(0.0, 0.1, func() -> bool: return false)
	jeu.voiture.placer(Vector3(u.x + 6.0, 0, u.z), PI * 0.5)
	await get_tree().physics_frame
	var jamais := u.phys == null
	var avant := u.x
	p.conduite.liberer(u)
	var recul := 0.0
	for i in 60 * 3:
		await get_tree().physics_frame
		recul = maxf(recul, avant - u.x)
	return [jamais and recul > 0.8, "jamais conduite %s, recule de %.1f m" % [jamais, recul]]
