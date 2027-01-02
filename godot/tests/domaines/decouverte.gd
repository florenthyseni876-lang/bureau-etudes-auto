extends SuiteTests
## La première heure d'une personne qui découvre le jeu : ce qui l'avait bloquée ou trompée en jouant touche par touche (25 décembre 2026).


func tests() -> Array:
	return [
		["Débuts : aide à la première fois de chaque travail, jamais si le joueur l'a coupée ni dans une partie avancée ; fiche courte ; soir ; pièces à inspecter d'abord ; « Tout faire refaire » et travail au noir plus tard", _test_debuts],
		["Première fois de chaque travail : pas de retard compté, l'écran le dit ; ensuite le délai compte", _test_premiere_fois],
		["Délai compté depuis la prise en charge : l'attente à l'accueil ne met pas en retard ; le devis et la fiche disent la même heure", _test_delai],
		["Guidage : la flèche ne regarde jamais en arrière et la distance ne fait que baisser", _test_fleche],
		["Aide au placement sur chaque pont de chaque garage ; descendue mal placée, la voiture n'est pas dite « sur le pont »", _test_ponts],
		["Voiture deux fois de travers sur le pont : sa commande propose de la placer, gratuitement ; jamais au premier essai, ni avec quelqu'un au volant, ni sur un pont occupé", _test_placer],
		["Comptoir : « devenir mécanicien » en entier une fois, puis en petit et seulement s'il a changé ; « quitter ce poste » une fois ; la file en petit, sous les choix", _test_comptoir_court],
		["Outil resté loin de la voiture : l'aide y mène sans dire de revenir", _test_bac],
		["Premier client : une seule consigne à la fois, pas d'essai sur route pour aller au pont, jamais en retard", _test_premier],
		["Première voiture garée droit devant la porte, client par la porte piétonne sans traverser le comptoir", _test_arrivee],
		["Devenir propriétaire : but pas encore prêt → au travail, pas à l'école ; occasions d'abord ; reprise jamais au-dessus du prix payé", _test_achat],
		["La porte de l'accueil est dégagée dans tous les garages : on y entre tout droit", _test_porte],
		["Garage fermé, rien en cours : on envoie dormir ; rien n'est dit « refermé » avant d'avoir été ouvert ; client pressé, salué dès la porte", _test_soir],
		["Soirs libres : annonces, essai gratuit, voiture à modifier : une phrase par soir, une seule fois, jamais ce qui est déjà fait", _test_soir_libre],
		["Inventaire plein devant l'étagère : le jeu dit pourquoi et mène à l'établi", _test_plein],
		["Deux vidanges en même temps : l'aide montre toujours quoi faire sur la voiture qu'elle suit, première ou seconde", _test_deux_vidanges],
		["Quitter son poste se fait dans « Ma carrière », après confirmation ; heure promise sur la fiche ; servantes du mur utiles", _test_poste],
		["Garage tout juste acheté, compte vide : la fenêtre de commande propose d'y mettre de son argent, puis la commande passe ; au magasin, le refus dit pourquoi", _test_compte_vide],
		["Établi : toutes les pièces usagées jetées d'un clic ; la pièce neuve et celle que le client veut récupérer restent ; jeter une pièce neuve se confirme", _test_ferraille],
		["Changer de garage : les clients qui patientaient à l'ancien accueil n'arrivent pas au nouveau et ne coûtent pas de réputation", _test_file_ancien_garage],
		["Garage tout juste acheté, dans chaque ville et région : la réserve de départ tient dans la place, et une commande passe", _test_reserves],
	]


func _test_debuts() -> Array:
	var car: Carriere = jeu.get_meta("carriere")
	var a := jeu.atelier
	var e := jeu.get_node("EtapeSuivante") as EtapeSuivante
	var garde: Variant = JSON.parse_string(JSON.stringify(Sauvegarde.vers_dictionnaire()))
	var r := {}
	jeu.descendre()
	for x: Dictionary in a.ordres.duplicate():
		a.fermer_a_moi(x)
	car.embaucher("apprenti")
	Partie.jour = 3
	Partie.minute = 600.0
	Reglages.etape_suivante = 0
	a.stats = {"rendues": 6, "note": 30, "gain": 0.0, "pannes": 2, "faits": {"huile": 1, "filtre_huile": 1}}
	var venir := func(options: Dictionary) -> Dictionary:
		var o := a.faire_venir_client(true, options, "garage1")
		a.accepter(o)
		jeu.pieton.placer(a.voiture_de(o).global_position + Vector3(2.0, 0, 0), 0.0)
		return o
	var suit := func(o: Dictionary) -> bool:
		e.suivie = str(o.id)
		e._chercher()
		return e.phrase != ""
	# déjà fait : pas d'aide, dit une fois ; nouveau : elle revient
	Interface.effacer_notifications()
	var vid: Dictionary = venir.call({"tpl": "vidange", "mdl": "clio4"})
	var dits := " ".join(Interface.notifications_visibles())
	r.fin_dite = "ne vous guide plus" in dits and "onglet « Réglages »" in dits
	r.connu = not suit.call(vid)
	a.fermer_a_moi(vid, a.voiture_de(vid))
	Interface.effacer_notifications()
	var bat: Dictionary = venir.call({"travaux": ["batterie"], "nom": "Batterie", "mdl": "clio4"})
	r.nouveau = suit.call(bat) and not "ne vous guide plus" in " ".join(Interface.notifications_visibles())
	Reglages.etape_suivante = 2
	r.coupee = not suit.call(bat)
	Reglages.etape_suivante = 0
	bat.done.batterie = 1
	a.stats.faits.merge(bat.done)
	r.ensuite = not EtapeSuivante.nouveau(a, bat)
	bat.done.erase("batterie")
	# partie neuve rechargée après une formation, avant la première réparation : l'expérience vient de l'école, tout reste nouveau
	var neuf := Atelier.new()
	var avancee := a.stats
	var partie_neuve: Dictionary = JSON.parse_string(JSON.stringify(a.ecrire()))
	partie_neuve.stats = JSON.parse_string(JSON.stringify(neuf.stats))
	partie_neuve.xp = {"electricite": 300.0}
	neuf.free()
	a.lire(partie_neuve)
	r.apres_formation = EtapeSuivante.nouveau(a, {"ordre": ["batterie"]})
	a.stats = avancee
	# partie d'avant : ce qui a rapporté de l'expérience est connu, le reste non ; la phrase de fin n'est pas redite
	a.xp = {"entretien": 300.0}
	var d: Dictionary = JSON.parse_string(JSON.stringify(a.ecrire()))
	d.stats.erase("faits")
	d.stats.erase("aide_dite")
	a.lire(d)
	r.ancienne = a.stats.faits.has("huile") and a.stats.faits.has("filtre_air") and not a.stats.faits.has("pneus") and a.stats.has("aide_dite")
	# premières voitures : la fiche courte, la touche montre tout
	a.stats.rendues = 1
	for x: Dictionary in a.ordres.duplicate():
		a.fermer_a_moi(x, a.voiture_de(x))
	var o2: Dictionary = venir.call({"tpl": "vidange", "mdl": "clio4"})
	a.fiche_entiere = false
	var courte := PanneauxAtelier.fiche(a)
	a.fiche_entiere = true
	var entiere := PanneauxAtelier.fiche(a)
	a.fiche_entiere = false
	r.courte = courte.count("○") == 1 and courte.count("▶") == 1 and "toutes les étapes" in courte and entiere.count("○") > 6
	# le soir, une voiture commencée : on peut dormir ; elle n'est pas plus en retard le lendemain
	var reste := float(o2.promis) - a.t_ouvert()
	r.jour = not "finissez demain" in courte
	Partie.minute = 1150.0
	reste = float(o2.promis) - a.t_ouvert()
	r.soir = "finissez demain" in PanneauxAtelier.fiche(a)
	Partie.jour = 4
	Partie.minute = 480.0
	r.pas_en_retard = absf(float(o2.promis) - a.t_ouvert() - reste) < 1.0
	# comptoir : la carte pour sa propre voiture attend la quatrième voiture rendue, sauf en panne
	var ma := MaVoiture.de(jeu)
	jeu.voiture.placer(Vector3(float(Monde.zone("garage1").x), 0, float(Monde.zone("garage1").z)), 0.0)
	var carte := func(jobs: int, panne: String) -> bool:
		car.c.stats.jobs = jobs
		ma.etat().panne = panne
		var lu := MotsBE.lu(PanneauxAtelier.comptoir(a, "garage1"))
		Interface.fermer_tout()
		return "Tout faire refaire" in lu
	r.carte = [carte.call(3, ""), carte.call(4, ""), carte.call(1, "batterie")] == [false, true, true]
	# travail au noir : le panneau dès la première paie, la phrase après la cinquième voiture
	car.noir.n.unlocked = false
	car.noir.n.hinted = false
	car.c.stats.paid = 1
	Interface.effacer_notifications()
	car.c.stats.jobs = 1
	r.panneau = car.noir.debloque() and not "au noir" in " ".join(Interface.notifications_visibles())
	car.c.stats.jobs = 5
	car.noir.debloque()
	r.phrase = "au noir" in " ".join(Interface.notifications_visibles())
	Sauvegarde.appliquer(garde)
	Interface.effacer_notifications()
	await _images(3)
	return [r.values().all(func(x: bool) -> bool: return x), str(r)]


func _test_premiere_fois() -> Array:
	var car: Carriere = jeu.get_meta("carriere")
	var a := jeu.atelier
	var garde: Variant = JSON.parse_string(JSON.stringify(Sauvegarde.vers_dictionnaire()))
	var r := {}
	jeu.descendre()
	for x: Dictionary in a.ordres.duplicate():
		a.fermer_a_moi(x)
	car.embaucher("apprenti")
	Partie.jour = 3
	Partie.minute = 600.0
	a.stats = {"rendues": 6, "note": 30, "gain": 0.0, "pannes": 2, "faits": {"huile": 1, "filtre_huile": 1}}
	var venir := func(options: Dictionary) -> Dictionary:
		return a.faire_venir_client(true, options, "garage1")
	# quatre pneus, jamais faits : rendus cinq heures après, sans retard
	var pneus: Dictionary = venir.call({"travaux": ["pneus"], "nom": "Pneus", "mdl": "clio4"})
	pneus.etat = "accueil"
	var lu := MotsBE.lu(PanneauxAtelier.comptoir(a, "garage1"))
	Interface.fermer_tout()
	r.carte = "première fois : prenez votre temps" in lu and not "À rendre dans" in lu
	a.accepter(pneus)
	pneus.done.pneus = 1
	r.a_l_heure = float(ReglesAtelier.evaluer(pneus, {"ot": a.t_ouvert() + 300.0}).retard) == 0.0
	r.fiche = "Première fois : prenez votre temps" in PanneauxAtelier.heure_promise(a, pneus)
	# deux voitures de pneus prises en même temps : la première rendue, l'autre garde ce qu'on lui a promis, et l'écran aussi
	var jumelle: Dictionary = venir.call({"travaux": ["pneus"], "nom": "Pneus", "mdl": "clio4"})
	a.accepter(jumelle)
	a.stats.faits.merge(pneus.done)
	a.fermer_a_moi(pneus, a.voiture_de(pneus))
	jumelle.done.pneus = 1
	r.jumelle = float(ReglesAtelier.evaluer(jumelle, {"ot": a.t_ouvert() + 300.0}).retard) == 0.0 and "Première fois : prenez votre temps" in PanneauxAtelier.heure_promise(a, jumelle) \
		and not "À rendre dans" in MotsBE.lu(PanneauxAtelier.comptoir(a, "garage1"))
	Interface.fermer_tout()
	a.fermer_a_moi(jumelle, a.voiture_de(jumelle))
	# la deuxième fois, le délai compte
	var encore: Dictionary = venir.call({"travaux": ["pneus"], "nom": "Pneus", "mdl": "clio4"})
	a.accepter(encore)
	encore.done.pneus = 1
	r.ensuite = float(ReglesAtelier.evaluer(encore, {"ot": a.t_ouvert() + 300.0}).retard) > 0.0
	a.fermer_a_moi(encore, a.voiture_de(encore))
	# une panne : le délai compte tant que la cause n'est pas trouvée, puis s'arrête si la réparation est nouvelle
	var panne: Dictionary = venir.call({"symp": "demarre", "mdl": "clio4"})
	r.panne = panne.symp is Dictionary
	if r.panne:
		a.accepter(panne)
		var avant := float(panne.promis)
		a.stats.faits.erase(str(panne.symp.c))
		a.deposer_usagee(panne, str(panne.symp.c))
		r.cause = avant < 1.0e8 and float(panne.promis) >= 1.0e9
	# travail au noir et voiture de l'équipe : pas concernés
	var autre := pneus.duplicate()
	autre.ordre = ["embrayage"]
	r.concerne = a.sans_delai(autre) and not a.sans_delai(autre.merged({"noir": {}})) and not a.sans_delai(autre.merged({"staff": {}}))
	Sauvegarde.appliquer(garde)
	Interface.effacer_notifications()
	await _images(3)
	return [r.values().all(func(x: bool) -> bool: return x), str(r)]


func _test_delai() -> Array:
	var a := jeu.atelier
	var r := {}
	(jeu.get_meta("carriere") as Carriere).embaucher("apprenti")
	for x: Dictionary in a.ordres.duplicate():
		a.fermer_a_moi(x)
	Partie.jour = 3
	Partie.minute = 500.0
	a.stats = {"rendues": 6, "note": 30, "gain": 0.0, "pannes": 2, "faits": {"ampoules": 1}}
	var o := a.faire_venir_client(true, {"travaux": ["ampoules"], "nom": "Ampoules", "mdl": "clio4"}, "garage1")
	o.etat = "accueil"
	var permis := float(o.promis) - float(o.ot0)
	Partie.minute = 700.0                     # il patiente deux cents minutes : plus que le délai promis
	r.trop = permis < 200.0
	var lu := MotsBE.lu(PanneauxAtelier.comptoir(a, "garage1"))
	Interface.fermer_tout()
	r.devis = ("%d h %02d d'ouverture" % [int(permis) / 60, int(permis) % 60]) in lu
	a.accepter(o)
	r.fiche = absf(float(o.promis) - a.t_ouvert() - permis) < 1.0 and "À rendre avant" in PanneauxAtelier.heure_promise(a, o)
	o.done.ampoules = 1
	r.a_l_heure = float(ReglesAtelier.evaluer(o, {"ot": a.t_ouvert() + permis - 1.0}).retard) == 0.0
	r.en_retard = float(ReglesAtelier.evaluer(o, {"ot": a.t_ouvert() + permis + 61.0}).retard) == 1.0
	a.fermer_a_moi(o, a.voiture_de(o))
	# dans chaque garage, villes de région comprises
	var faux: Array[String] = []
	for z: String in a.garages:
		Partie.minute = 500.0
		var x := ReglesAtelier.creer_ordre(a._contexte(z), {"travaux": ["ampoules"], "nom": "Ampoules", "mdl": "clio4"}, a._rng)      # un garage de région n'est bâti qu'à l'approche
		x.etat = "accueil"
		var p := float(x.promis) - float(x.ot0)
		Partie.minute = 800.0
		a.confier(x)
		if absf(float(x.promis) - a.t_ouvert() - p) > 1.0:
			faux.append("%s : %.0f min au lieu de %.0f" % [z, float(x.promis) - a.t_ouvert(), p])
	r.garages = faux.is_empty() and a.garages.size() > 8
	# voiture de l'équipe : son heure ne bouge pas avec le temps
	r.equipe = a.promesse({"etat": "equipe", "ot0": 0.0, "promis": 150.0, "staff": {}}) == 150.0
	# partie enregistrée par la version d'avant : une voiture en travail et un client qui attend depuis trois heures
	a.stats.faits["batterie"] = 1
	Partie.minute = 520.0
	var travail := a.faire_venir_client(true, {"travaux": ["batterie"], "nom": "Batterie", "mdl": "clio4"}, "garage1")
	travail.etat = "travail"
	var heure := float(travail.promis)
	var attend := a.faire_venir_client(true, {"travaux": ["ampoules"], "nom": "Ampoules", "mdl": "clio4"}, "garage1")
	attend.etat = "accueil"
	permis = float(attend.promis) - float(attend.ot0)
	Partie.minute = 700.0
	Sauvegarde.appliquer(JSON.parse_string(JSON.stringify(Sauvegarde.vers_dictionnaire())))
	await _images(5)
	var t2 := a.ordre_par_id(str(travail.id))
	var c2 := a.ordre_par_id(str(attend.id))
	r.en_travail = not t2.is_empty() and absf(float(t2.promis) - heure) < 1.0 and a.promesse(t2) == float(t2.promis)
	a.accepter(c2)
	r.a_l_accueil = absf(float(c2.promis) - a.t_ouvert() - permis) < 1.0
	a._vider()
	return [r.values().all(func(x: bool) -> bool: return x), "%s ; délai %d min ; %d garages %s" % [r, int(permis), a.garages.size(), " | ".join(faux)]]


func _test_fleche() -> Array:
	var carte := Carte.instance
	if jeu.mode != "volant":
		jeu.monter(jeu.voiture)
	jeu.voiture.placer(Vector3(-16.0, 0.0, -Ville.VOIE), -PI * 0.5)
	carte.definir_repere("garage1")
	await _images(3)
	var avant := INF
	var pire := 0.0
	var monte := 0.0
	for i in 45:                                    # un mètre par image : bien plus vite que les recalculs
		jeu.voiture.placer(Vector3(-16.0 - i, 0.0, -Ville.VOIE), -PI * 0.5)
		await _images(1)
		pire = maxf(pire, absf(float(carte.fleche_guide.get_meta("angle"))))
		var d := Itineraire.longueur(carte.itineraire())
		monte = maxf(monte, d - avant)
		avant = d
	# à pied, près de la porte : tout droit, pas par la rue
	jeu.descendre()
	jeu.pieton.placer(Vector3(-63.0, 0, 9.0), 0.0)
	await _images(3)
	var pied := carte.itineraire().is_empty()
	return [pire < PI * 0.6 and monte < 1.5 and pied, "angle le plus grand %.0f° ; distance jamais plus longue de %.2f m ; à pied près de la porte, droit dessus : %s" % [rad_to_deg(pire), monte, pied]]


func _test_ponts() -> Array:
	var faux: Array[String] = []
	var n := 0
	jeu.monter(jeu.voiture)
	for id: String in Garage.par_zone:
		var g: Variant = Garage.par_zone[id]
		if not is_instance_valid(g):
			continue
		for i in (g as Garage).ponts.size():
			var p := (g as Garage).ponts[i]
			var cap := p.global_rotation.y
			var axe := Vector3(sin(cap), 0, cos(cap))
			n += 1
			for essai: Array in [[-3.0, "avancez encore de 3,0 m"], [1.5, "reculez de 1,5 m"], [0.0, "Bien placé"]]:
				jeu.voiture.placer(p.global_position + axe * float(essai[0]), cap)
				var t := jeu._guide_pont()
				if not essai[1] in t:
					faux.append("%s pont %d à %.1f m : « %s »" % [id, i + 1, essai[0], t])
	# premier client, voiture laissée 1,5 m trop loin sur le second pont
	(jeu.get_meta("carriere") as Carriere).embaucher("apprenti")
	jeu.descendre()
	jeu.voiture.placer(Vector3(40.0, 0, Ville.VOIE), PI * 0.5)
	var a := jeu.atelier
	var o := a.faire_venir_client(true, {"tpl": "vidange", "mdl": "golf7"}, "garage1")
	a.accepter(o)
	a.stock.ajouter("garage1", "huile")
	a.stock.ajouter("garage1", "filtre_huile")
	a.prendre_besoins("garage1")
	var p2 := a.garages["garage1"].ponts[1] as PontElevateur
	a.voiture_de(o).placer(p2.global_position + Vector3(sin(p2.global_rotation.y), 0, cos(p2.global_rotation.y)) * 1.5, p2.global_rotation.y)
	await _images(2)
	var but := PremierClient.etape(a)
	var dit: bool = "Replacez" in but.titre and "reculez de 1,5 m" in but.aide
	return [faux.is_empty() and n > 8 and dit, "%d ponts ; %s ; mal placée : « %s » %s" % [n, " | ".join(faux), but.titre, but.aide]]


func _test_placer() -> Array:
	(jeu.get_meta("carriere") as Carriere).embaucher("apprenti")
	var a := jeu.atelier
	var r := {}
	if jeu.mode == "volant":
		jeu.descendre()
	jeu.voiture.placer(Vector3(40.0, 0, Ville.VOIE), PI * 0.5)
	for nom: String in ["pont", "monde:pont:garage1:1"]:
		var o := a.faire_venir_client(true, {"tpl": "vidange", "mdl": "golf7"}, "garage1")
		a.accepter(o)
		a.stock.ajouter("garage1", "huile")
		a.stock.ajouter("garage1", "filtre_huile")
		a.prendre_besoins("garage1")
		var v := a.voiture_de(o)
		var it: Interactif = jeu.interactions.liste.filter(func(i: Interactif) -> bool: return i.nom == nom)[0]
		var p: PontElevateur = (a.garages["garage1"].ponts as Array).filter(func(x: PontElevateur) -> bool: return x.commande == it.noeud)[0]
		var essai := func(travers: float) -> void:
			jeu.monter(v)
			v.placer(p.global_position + Vector3(0.3, 0, 0.2), p.global_rotation.y + travers)
			jeu.descendre()
		essai.call(1.4)
		r[nom + " un"] = "Lever" in it.texte() and it.pourquoi_pas() != "" and not "faites-la placer" in PremierClient.etape(a).aide
		essai.call(0.0)                 # bien placée : on repart de zéro
		essai.call(-1.4)
		r[nom + " un encore"] = "Lever" in it.texte()
		essai.call(1.4)
		r[nom + " deux"] = it.texte() == "Faire placer la voiture" and it.pourquoi_pas() == "" and "faites-la placer" in PremierClient.etape(a).aide
		v.pilote = true
		r[nom + " au volant"] = "au volant" in PlacementPont.placer(a, o)
		v.pilote = false
		jeu.voiture.placer(p.global_position + Vector3(1.0, 0, 1.0), 0.0)
		r[nom + " occupe"] = "occupé" in PlacementPont.placer(a, o)
		jeu.voiture.placer(Vector3(40.0, 0, Ville.VOIE), PI * 0.5)
		var avant := [Partie.minute, Partie.argent]
		it.action.call()
		r[nom + " placee"] = p.voiture_en_place() == v and [Partie.minute, Partie.argent] == avant and "Lever" in it.texte() and it.pourquoi_pas() == ""
		it.action.call()
		await _images(3)
		r[nom + " monte"] = p.voiture == v and p.cible > 0.5
		a.fermer_a_moi(o, v)
		p.regler_hauteur(0.0, null)
		await _images(3)
	return [r.values().all(func(x: bool) -> bool: return x), str(r)]


func _test_comptoir_court() -> Array:
	var car := jeu.get_meta("carriere") as Carriere
	var a := jeu.atelier
	var r := {}
	car.embaucher("apprenti")
	car.c.stats.jobs = 1
	a.file = [{"client": "Mme Essai", "ot": a.t_ouvert(), "zone": "garage1"}]
	var o := a.faire_venir_client(true, {"tpl": "vidange", "mdl": "golf7"}, "garage1")
	o.etat = "accueil"
	var lire := func() -> String:
		var t := MotsBE.lu(PanneauxAtelier.comptoir(a, "garage1"))
		Interface.fermer_tout()
		return t
	# deux clients : de quoi choisir (demande, total, délai) ; les lignes du devis et la plaque derrière « Détails »
	var o2 := a.faire_venir_client(true, {"tpl": "batterie", "mdl": "p208"}, "garage1")
	o2.etat = "accueil"
	var a_deux: String = lire.call()
	var p2 := PanneauxAtelier.comptoir(a, "garage1", str(o2.id))
	var detail := MotsBE.lu(p2)
	r.details = not str(o.plaque) in a_deux and a_deux.count("Total du devis") == 2 and a_deux.count("À rendre") == 2 and a_deux.count("Détails") == 2 and str(o2.plaque) in detail and not str(o.plaque) in detail and "Moins de détails" in detail
	Interface.fermer_tout()
	a._fin_client(o2)
	car.c.erase("poste_dit")
	var un: String = lire.call()
	r.un_seul = str(o.plaque) in un and not "Détails" in un
	r.une_fois = "Pour devenir mécanicien" in un and "Pour quitter ce poste" in un
	r.file_dessous = un.find("Mme Essai (encore") > un.find("Accepter le travail") and un.find("Accepter le travail") > 0
	var deux: String = lire.call()
	r.plus_rien = not "écanicien" in deux and not "quitter" in deux and "Mme Essai (encore" in deux
	car.c.stats.jobs = 2
	var trois: String = lire.call()
	r.change = "Mécanicien : 2 / " in trois and not "quitter" in trois
	var lu: Dictionary = JSON.parse_string(JSON.stringify(car.c))      # partie rechargée : les nombres reviennent décimaux
	car.c.poste_dit = lu.poste_dit
	r.rechargee = not "écanicien" in lire.call()
	car.embaucher("meca")
	r.nouveau_poste = "Pour quitter ce poste" in lire.call()
	r.reprise = "Reprendre le garage" in lire.call() and not "quitter ce poste" in lire.call() and "de loyer et charges" in lire.call()
	# patron : l'explication une fois ; ensuite le loyer et les boutons. Une pièce absente : à lui de la commander
	car.c.coin = true
	car.embaucher("patron")
	var patron: String = lire.call()
	r.patron = "Vous pouvez aussi travailler ailleurs" in patron and "Mon garage" in patron
	patron = lire.call()
	r.patron_court = not "travailler ailleurs" in patron and "Loyer et charges" in patron and "Recruter" in patron and "Mon garage" in patron
	while a.stock.qte("garage1", "huile") > 0:
		a.stock.prendre("garage1", "huile")
	r.a_commander = "À commander à l'ordinateur du bureau" in lire.call()
	a.stock.cmd.append({"id": "cx", "lieu": "garage1", "items": {"huile": 1}, "due": a.t_abs() + 600.0, "mode": "next", "cout": 0.0, "payer": "biz"})
	r.commandee = not "À commander" in lire.call() and "Livraison" in lire.call()
	a.stock.cmd.clear()
	a.file.clear()
	a.fermer_a_moi(o, a.voiture_de(o))
	return [r.values().all(func(x: bool) -> bool: return x), str(r)]


func _test_bac() -> Array:
	(jeu.get_meta("carriere") as Carriere).embaucher("apprenti")
	var a := jeu.atelier
	var aide := jeu.get_node("EtapeSuivante") as EtapeSuivante
	var o := a.faire_venir_client(true, {"tpl": "vidange", "mdl": "golf7"}, "garage1")
	a.accepter(o)
	a.stock.ajouter("garage1", "huile")
	a.stock.ajouter("garage1", "filtre_huile")
	a.prendre_besoins("garage1")
	if jeu.mode == "volant":
		jeu.descendre()
	var vues := {}
	for pont: PontElevateur in a.garages["garage1"].ponts:
		var v := a.voiture_de(o)
		v.placer(pont.global_position, pont.global_rotation.y)
		jeu.pieton.placer(v.global_position + Vector3(1.6, 0, 0), 0.0)
		await _images(3)
		Outillage.de(jeu)._chercher()
		Outillage.de(jeu).prendre_tout()
		for pas in 12:                              # on marche vers ce que l'aide montre
			aide._chercher()
			if aide.cible == null:
				break
			var la := aide.cible.position()
			var ici := jeu.pieton.global_position
			vues[aide.phrase] = int(vues.get(aide.phrase, 0)) + 1
			if Vector2(la.x - ici.x, la.z - ici.z).length() < 1.5:
				break
			var vers := Vector3(la.x - ici.x, 0, la.z - ici.z).normalized()
			jeu.pieton.placer(ici + vers * 1.4, atan2(vers.x, vers.z))
			await _images(1)
	var retour := vues.keys().any(func(p: String) -> bool: return "retournez" in p)
	return [not retour and not vues.is_empty(), "%s" % vues]


func _test_premier() -> Array:
	var r := {}
	var car := jeu.get_meta("carriere") as Carriere
	var a := jeu.atelier
	car.embaucher("apprenti")
	a.vidange_vue = false
	var o := a.faire_venir_client(true, {}, "garage1")
	r.delai = float(o.promis) - a.t_ouvert() > 660.0
	r.devis = false
	a.accepter(o)
	await _images(2)
	var fiche := PanneauxAtelier.fiche(a)
	r.une_consigne = "Objectif :" in fiche and not "Étape suivante" in fiche
	# de la rue au pont : 60 m de manœuvres ne sont pas un essai
	a.essai.commencer(o, a.voiture_de(o))
	a.essai.ess.m = 60.0
	r.pas_essai = a.essai.terminer().is_empty() and int(o.get("essai", 0)) == 0 and Interface.panneau_actif() == null
	a.essai.commencer(o, a.voiture_de(o))
	a.essai.ess.m = 900.0
	r.essai = not a.essai.terminer().is_empty() and Interface.panneau_actif() != null
	(Interface.panneau_actif() as Panneau).fermer()
	# les pièces prises, l'étagère se referme
	a.stock.ajouter("garage1", "huile")
	a.stock.ajouter("garage1", "filtre_huile")
	var p := PanneauxAtelier.etagere(a, "garage1")
	r.prises = p.appuyer("Prendre les pièces des voitures en cours")
	await _images(2)
	r.ferme = Interface.panneau_actif() == null
	# au volant : la fiche laisse voir le compteur
	jeu.monter(a.voiture_de(o))
	r.courte = PanneauxAtelier._fiche_ordres(a).count("\n") == 1
	jeu.descendre()
	var o2 := a.faire_venir_client(true, {"tpl": "vidange"}, "garage1")
	r.suivante = float(o2.promis) - a.t_ouvert() < 400.0
	r.erase("devis")
	return [r.values().all(func(b: bool) -> bool: return b), "%s ; %s" % [r, (jeu.get_node("EtapeSuivante") as EtapeSuivante).phrase]]


func _test_arrivee() -> Array:
	var r := {}
	(jeu.get_meta("carriere") as Carriere).embaucher("apprenti")
	var a := jeu.atelier
	a.vidange_vue = false
	if jeu.mode == "volant":
		jeu.descendre()
	jeu.pieton.placer(Vector3(-72.0, 0, 24.0), 0.0)
	jeu.voiture.placer(Vector3(40.0, 0, Ville.VOIE), PI * 0.5)
	var o := a.faire_venir_client(false, {}, "garage1")
	var g := jeu.garage
	var emprise := g.milieu_comptoir
	var traverse := false
	var mur := false
	var avant := Vector3.INF
	var suivre := func() -> void:
		var cl: Personnage = a._scene.get(o.id, {}).get("client")
		if cl == null:
			return
		var p := cl.global_position
		traverse = traverse or (absf(p.x - emprise.x) < 1.35 and absf(p.z - emprise.z) < 0.45)
		if avant != Vector3.INF and (avant.z - 12.0) * (p.z - 12.0) < 0.0:       # il passe la façade
			mur = mur or absf(p.x - g.entree_client[0].x) > 0.6
		avant = p
	for i in 60 * 40:
		await _images(1)
		suivre.call()
		if o.etat == "accueil" and not (a._scene[o.id].client as Personnage).en_marche():
			break
	var v := a.voiture_de(o)
	var pont := g.ponts[0]
	r.devant = absf(v.global_position.x - pont.global_position.x) < 0.45 and g.cour.has_point(Vector2(v.global_position.x, v.global_position.z))
	r.droite = absf(wrapf(v.physique.ry - pont.global_rotation.y, -PI, PI)) < 0.2
	a.accepter(o)
	for i in 60 * 12:
		await _images(1)
		suivre.call()
	r.client = not traverse and not mur
	# tout droit, sans toucher au volant, on arrive sur le pont
	jeu.monter(v)
	for i in 60 * 12:
		v.commande_externe = {"gaz": 0.35 if v.vitesse_kmh() < 8.0 else 0.0, "volant": 0.0, "frein": false}
		await _images(1)
		if v.global_position.z > pont.global_position.z - 0.5:
			break
	v.commande_externe = {}
	r.tout_droit = pont.conseils(v).is_empty()
	return [r.values().all(func(b: bool) -> bool: return b), "%s ; voiture à %.2f m de l'axe, cap %.2f ; client traverse le comptoir %s, le mur %s ; sur le pont : %s" % [r, v.global_position.x - pont.global_position.x, v.physique.ry, traverse, mur, pont.conseils(v)]]


func _test_poste() -> Array:
	var r := {}
	var car := jeu.get_meta("carriere") as Carriere
	car.embaucher("meca")
	if jeu.mode == "volant":
		jeu.descendre()
	var a := jeu.atelier
	var p := PanneauxAtelier.comptoir(a, "garage1")
	r.comptoir = not p.boutons().any(func(b: Button) -> bool: return b.text == "Démissionner")
	p.fermer()
	p = PanneauxCarriere.carriere(car)
	r.carriere = p.appuyer("Démissionner")
	await _images(2)
	var q := Interface.panneau_actif() as Panneau
	r.demande = q != null and q.titre == "Démissionner ?" and car.c.emp == "meca" and q.appuyer("Annuler")
	await _images(2)
	q = Interface.panneau_actif() as Panneau
	r.annule = q != null and q.titre == "Ma carrière" and car.c.emp == "meca" and q.appuyer("Démissionner")
	await _images(2)
	r.quitte = (Interface.panneau_actif() as Panneau).appuyer("Démissionner") and car.c.emp == "aucun"
	Interface.fermer_tout()
	car.embaucher("meca")
	Partie.minute = 600.0
	var o := a.faire_venir_client(true, {"tpl": "vidange", "mdl": "golf7"}, "garage1")
	a.accepter(o)
	o.erase("premiere")
	o.promis = a.t_ouvert() + 90.0
	r.heure = "À rendre avant 11 h 30" in PanneauxAtelier.fiche(a) and not "fbb83f" in PanneauxAtelier.heure_promise(a, o)
	o.promis = a.t_ouvert() + 20.0
	r.orange = "10 h 20" in PanneauxAtelier.heure_promise(a, o) and "fbb83f" in PanneauxAtelier.heure_promise(a, o)
	o.promis = a.t_ouvert() + 600.0
	r.demain = "demain 9 h 00" in PanneauxAtelier.heure_promise(a, o)
	o.promis = a.t_ouvert() - 5.0
	r.retard = "retard" in PanneauxAtelier.heure_promise(a, o)
	# la servante du mur donne les outils du travail, comme le chariot
	var v := a.voiture_de(o)
	v.placer(jeu.garage.ponts[0].global_position, 0.0)
	jeu.pieton.placer(v.global_position + Vector3(-1.8, 0, 0), 0.0)
	await _images(3)
	var out := Outillage.de(jeu)
	out._chercher()
	var murales := jeu.interactions.liste.filter(func(i: Interactif) -> bool: return i.nom.begins_with("outils:murale:garage1"))
	r.murales = murales.size() == 2 and not out.manquants().is_empty() and (murales[0] as Interactif).est_visible()
	(murales[0] as Interactif).action.call()
	r.prises = out.manquants().is_empty()
	return [r.values().all(func(b: bool) -> bool: return b), "%s ; %s" % [r, (jeu.get_node("EtapeSuivante") as EtapeSuivante).phrase]]


func _test_achat() -> Array:
	var r := {}
	var car := jeu.get_meta("carriere") as Carriere
	if jeu.mode == "volant":
		jeu.descendre()
	car.embaucher("meca")
	car.c.stats.merge({"jobs": 7, "vid": 2, "paid": 5}, true)
	Partie.argent = 157.0
	var g := car.objectif_courant()
	r.au_travail = "CAP" in g.titre and "600" in g.aide and "En attendant" in g.aide and g.zone == "garage1"
	Partie.argent = 700.0
	g = car.objectif_courant()
	r.a_l_ecole = "CAP" in g.titre and g.zone == "ecole"
	Partie.argent = 2000.0
	var p := PanneauxConcession.ouvrir(car, "concess")
	r.occasions = p.onglet_courant() == 1
	p.fermer()
	Partie.argent = 60000.0
	p = PanneauxConcession.ouvrir(car, "concess")
	r.neuves = p.onglet_courant() == 0
	p.fermer()
	# chaque occasion et chaque neuve de la ville, achetée puis aussitôt reprise : toujours moins que son prix
	var cheres := []
	var n := 0
	for co: Dictionary in Concessions.CONC:
		for o: Dictionary in Concessions.stock(str(co.id), Partie.jour, []) + Concessions.catalogue(str(co.id)):
			n += 1
			var v := {"id": "achat:x", "model": o.model, "annee": int(o.get("year", Concessions.ANNEE)), "km": float(o.get("km", 0.0))}
			if Concessions.reprise(v) > float(o.prix) * 0.85:
				cheres.append("%s %d → %d" % [Concessions.nom_offre(o), o.prix, Concessions.reprise(v)])
	r.reprises = cheres.is_empty() and n > 60
	# le but facultatif : après le CAP, si l'on peut payer, jamais imposé, plus une fois la voiture achetée
	r.pas_avant_cap = car.but_voiture().is_empty()
	car.c.dipl["cap"] = 1
	r.propose = car.but_voiture().size() == 1 and not "voiture" in str(car.objectif_courant().titre)
	Partie.argent = 20.0
	r.trop_cher = car.but_voiture().is_empty()
	Partie.argent = 60000.0
	var o1: Dictionary = Concessions.stock("concess", Partie.jour, [])[0]
	car.acheter(o1, "cash")
	r.achat = Concessions.reprise(car.voiture_joueur()) < float(o1.prix) and car.c.car.annee == int(o1.year)
	r.achetee = car.but_voiture().is_empty()
	return [r.values().all(func(b: bool) -> bool: return b), "%s ; %d offres ; reprises trop chères : %s" % [r, n, cheres.slice(0, 4)]]


func _test_porte() -> Array:
	var espace := jeu.get_world_3d().direct_space_state
	var forme := CapsuleShape3D.new()
	forme.radius = 0.3
	forme.height = 1.7
	jeu.descendre()
	jeu.pieton.placer(Vector3(0, 0, 40.0), 0.0)
	jeu.voiture.placer(Vector3(40.0, 0, Ville.VOIE), PI * 0.5)
	await get_tree().physics_frame
	await get_tree().physics_frame
	var bouchees: Array[String] = []
	var n := 0
	for id: String in Garage.par_zone:
		var g := Garage.de_zone(id)
		if g == null or g.entree_client.is_empty():
			continue
		n += 1
		for k in 14:                              # de 2,6 m devant la porte à 1,3 m à l'intérieur
			var q := PhysicsShapeQueryParameters3D.new()
			q.shape = forme
			q.transform = Transform3D(Basis(), g.W(g.porte_pietonne_u, -2.6 + k * 0.3) + Vector3(0, 0.98, 0))
			q.collision_mask = jeu.pieton.collision_mask
			var la := espace.intersect_shape(q, 1)
			if not la.is_empty():
				bouchees.append("%s à %.1f m (%s)" % [id, -2.6 + k * 0.3, la[0].collider.name])
	return [bouchees.is_empty() and n >= 7, "%d garages ; bouchées : %s" % [n, bouchees.slice(0, 8)]]


func _test_soir() -> Array:
	var car: Carriere = jeu.get_meta("carriere")
	var a := jeu.atelier
	car.embaucher("apprenti")
	jeu.descendre()
	var r := {}
	Partie.minute = 11.0 * 60.0
	r.jour = not "dormir" in str(car.objectif_courant().get("titre", ""))
	Partie.minute = 21.0 * 60.0
	var soir := car.objectif_courant()
	r.soir = "allez dormir" in str(soir.titre) and soir.zone == "appart"
	# une voiture en cours : on la finit d'abord ; ses « Refermer » ne sont pas cochés d'avance
	var o := a.faire_venir_client(true, {"tpl": "vidange", "mdl": "golf7"}, "garage1")
	a.accepter(o)
	r.en_cours = not "allez dormir" in str(car.objectif_courant().get("titre", ""))
	var fiche := PanneauxAtelier._fiche_ordres(a)
	r.refermer = not "✓[/color] [color=#9aa0a8]Refermer" in fiche
	# il ne reste que des pièces commandées pour demain : rien n'empêche d'aller dormir
	for id: String in ["huile", "filtre_huile"]:
		while a.stock.qte("garage1", id) > 0:
			a.stock.prendre("garage1", id)
	r.livraison = "allez dormir" in str(car.objectif_courant().get("titre", ""))
	# révision : le capot ne se referme qu'une fois l'huile versée
	var o3 := a.faire_venir_client(true, {"tpl": "revision", "mdl": "golf7"}, "garage1")
	a.accepter(o3)
	jeu.pieton.placer(a.voiture_de(o3).global_position + Vector3(2.0, 0, 0), 0.0)
	a.stats.rendues = 5
	var rev := PanneauxAtelier._fiche_ordres(a)
	r.capot = "Révision" in rev and not "Refermer le capot" in rev and rev.find("Refermer le bouchon et le capot") > rev.find("Verser l'huile")
	# la même phrase plusieurs fois : une seule à l'écran
	for k in 4:
		Interface.notifier("Il en faut encore : essai.", "info")
	r.une_fois = Interface.notifications_visibles().count("Il en faut encore : essai.") == 1
	# la plaque de la voiture est celle de la fiche, aussi quand la carrosserie se reconstruit
	var lues := func() -> Array: return a.voiture_de(o3).find_children("Numero", "Label3D", true, false).map(func(t: Label3D) -> bool: return t.text == str(o3.plaque))
	r.plaque = lues.call() == [true, true]
	a.voiture_de(o3).changer_modele("clio4")
	r.plaque_2 = not lues.call().has(false)
	# le client qui vient de se garer
	Partie.minute = 11.0 * 60.0
	var g := a.garages["garage1"] as GarageAtelier
	var o2 := a.faire_venir_client(true, {"tpl": "vidange", "mdl": "golf7"}, "garage1")
	if a._scene.get(o2.id, {}).get("client") == null:
		a._client_descend(o2)
	var cl := a._scene[o2.id].client as Personnage
	r.pas = is_equal_approx(cl.vitesse, Atelier.PAS_CLIENT)
	var pt: Interactif = null
	for x: Interactif in jeu.interactions.liste:
		if x.nom == "atelier:garage1:comptoir":
			pt = x
	cl.aller([g.place_client], g.comptoir.global_position)
	cl.global_position = g.place_client + Vector3(8.0, 0, 0)
	r.loin = "arrive" in str(pt.raison.call())
	cl.global_position = g.place_client + Vector3(3.0, 0, 0)
	r.pres = pt.raison.call() == ""
	return [r.values().all(func(b: bool) -> bool: return b), "%s ; client %s ; %s" % [r, cl.vitesse, fiche.left(300) if not r.refermer else rev if not r.capot else ""]]


func _test_soir_libre() -> Array:
	var car: Carriere = jeu.get_meta("carriere")
	var no := car.noir
	car.embaucher("apprenti")
	jeu.descendre()
	Partie.argent = 300.0
	var r := {}
	var dites := func() -> Array:             # les phrases du soir affichées depuis le dernier appel, repérées par un mot
		var l := []
		for mot: String in ["annonces", "essai", "modifiée", "en panne"]:
			if Interface.notifications_visibles().any(func(t: String) -> bool: return "Soirée libre" in t and mot in t):
				l.append(mot)
		for n: Node in Interface._notifications.get_children():
			n.get_parent().remove_child(n)
			n.queue_free()
		return l
	var soir := func(j: int, h: float) -> Array:
		Partie.jour = j
		Partie.minute = h * 60.0
		SoireesLibres.avancer(car)
		SoireesLibres.avancer(car)
		return dites.call()
	var neuf := func(essai: bool, vu: bool) -> void:
		car.c.soirs = SoireesLibres.etat_neuf()
		car.c.soirs.essai = essai
		(jeu.get_node("Depannage") as Depannage).stats.aidees = 1
		no.n.vu = vu
	dites.call()
	r.jour = soir.call(3, 11.0) == []
	r.sans_annonces = not "petites annonces" in str(car.fin_de_journee().get("aide", ""))
	car.c.stats.paid = 1
	no.debloque()
	dites.call()
	Partie.minute = 21.0 * 60.0
	var p := Panneau.creer("Fenêtre", "")
	Interface.ouvrir(p)
	SoireesLibres.avancer(car)
	r.pas_derriere = dites.call() == []
	p.fermer()
	await _images(2)
	# une par soir, dans l'ordre, une seule fois ; après minuit c'est encore le même soir
	r.avant_le_cap = soir.call(2, 21.0) == []             # ces conseils attendent le CAP
	car.c.dipl["cap"] = 1
	r.soir_1 = soir.call(3, 21.0) == ["essai"] and "petites annonces" in str(car.fin_de_journee().aide)
	r.meme_soir = soir.call(4, 1.0) == []
	car.lire(JSON.parse_string(JSON.stringify(car.ecrire())))      # retenu dans la sauvegarde
	no = car.noir
	r.apres_lecture = soir.call(4, 1.5) == []
	r.soir_2 = soir.call(4, 21.0) == ["en panne"]
	r.soir_3 = soir.call(5, 21.0) == ["modifiée"]
	r.soir_3b = soir.call(6, 21.0) == ["annonces"]
	r.soir_4 = soir.call(8, 21.0) == [] and soir.call(7, 21.0) == []
	# jamais ce qui est déjà fait, ni ce qu'on ne peut pas payer
	neuf.call(true, true)
	r.deja = soir.call(8, 21.0) == ["modifiée"]
	neuf.call(true, true)
	Partie.argent = 20.0
	r.pauvre = soir.call(9, 21.0) == []
	Partie.argent = 300.0
	var t := Tuning.de(jeu)
	t.etat.cars["essai"] = ReglesTuning.appliquer(ReglesTuning.config_vide(), {"k": "part", "id": Catalogues.tuning().pieces[0].id})
	r.modifiee = soir.call(10, 21.0) == []
	t.etat.cars.erase("essai")
	# un apprenti de la première heure : essai gratuit partout, retenu
	var refus := []
	car.c.soirs.essai = false
	for co: Dictionary in Concessions.CONC:
		var o: Dictionary = (Concessions.catalogue(str(co.id)) + Concessions.stock(str(co.id), Partie.jour, []))[0]
		if not car.essayer(o):
			refus.append(co.id)
		car.rendre_essai()
	r.essais = refus.is_empty() and Partie.argent == 300.0 and car.c.soirs.essai
	return [r.values().all(func(b: bool) -> bool: return b), "%s ; essais refusés : %s" % [r, refus]]


func _test_plein() -> Array:
	var car: Carriere = jeu.get_meta("carriere")
	var a := jeu.atelier
	car.embaucher("apprenti")
	jeu.descendre()
	Partie.minute = 11.0 * 60.0
	var o := a.faire_venir_client(true, {"tpl": "vidange", "mdl": "golf7"}, "garage1")
	a.accepter(o)
	a.stats.rendues = 5
	for id: String in ["huile", "filtre_huile"]:
		a.stock.ajouter("garage1", id)
	jeu.pieton.placer(a.garages["garage1"].etagere.global_position + Vector3(0, 0, -1.5), 0.0)
	var r := {}
	for libre: int in [0, 1]:
		a.inventaire.objets.clear()
		for k in ReglesAtelier.INV_MAX - libre:
			a.inventaire.ajouter({"k": "usagee", "id": "filtre_air", "u": 70, "job": "j0", "car": "Essai", "rend": null, "pv": 18.0})
		var p := PanneauxAtelier.etagere(a, "garage1")
		(p.boutons().filter(func(b: Button) -> bool: return b.text.begins_with("Prendre les pièces"))[0] as Button).pressed.emit()
		await _images(2)
		var dit := " ".join(Interface.notifications_visibles())
		r["dit_%d" % libre] = "Inventaire plein (12/12)" in dit and "établi" in dit and not "0 pièce" in dit and ("1 pièce prise seulement" in dit) == (libre == 1)
		r["ferme_%d" % libre] = Interface.panneau_actif() == null
		var es := jeu.get_node("EtapeSuivante") as EtapeSuivante
		es.imposee = true
		es._chercher()
		es.imposee = false
		r["mene_%d" % libre] = "établi" in es.phrase
		for l: Node in Interface._notifications.get_children():
			l.get_parent().remove_child(l)
			l.queue_free()
	return [r.values().all(func(b: bool) -> bool: return b), "%s ; %s" % [r, (jeu.get_node("EtapeSuivante") as EtapeSuivante).phrase]]


func _test_deux_vidanges() -> Array:
	var a := jeu.atelier
	(jeu.get_meta("carriere") as Carriere).embaucher("apprenti")
	a.stats.rendues = 5
	jeu.descendre()
	Partie.minute = 11.0 * 60.0
	var g := a.garages["garage1"] as GarageAtelier
	var l := []
	for i in 2:
		for id: String in ["huile", "filtre_huile"]:
			a.stock.ajouter("garage1", id)
		var o := a.faire_venir_client(true, {"tpl": "vidange", "mdl": ["fabia4", "fiesta7"][i]}, "garage1")
		a.accepter(o)
		a.prendre_besoins("garage1")
		var p := g.ponts[1 - i] as PontElevateur
		a.voiture_de(o).placer(p.global_position, p.global_rotation.y)
		l.append(o)
	await _images(3)
	var es := jeu.get_node("EtapeSuivante") as EtapeSuivante
	es.imposee = true
	var r := {}
	for i in 2:
		var v := a.voiture_de(l[i])
		jeu.pieton.placer(v.global_position + Vector3(1.9, 0, 0), PI * 0.5)
		es.suivie = str(l[i].id)
		await _images(3)
		es.suivie = str(l[i].id)
		es._chercher()
		if "outils" in es.phrase:                 # les outils d'abord : pris
			jeu.get_node("Outillage").call("tout_prendre") if jeu.get_node("Outillage").has_method("tout_prendre") else es.cible.action.call()
			await _images(3)
			es._chercher()
		r["voiture_%d" % (i + 1)] = es.suivie == str(l[i].id) and es.cible != null and ("bac" in es.phrase or "pont" in es.phrase)
		r["phrase_%d" % (i + 1)] = es.phrase
	es.imposee = false
	return [r.voiture_1 and r.voiture_2, str(r)]


## 17 400 € à l'écran, « Il manque 558 € (compte du garage) » et rien pour savoir quoi faire.
func _test_compte_vide() -> Array:
	var car := jeu.get_meta("carriere") as Carriere
	var a := jeu.atelier
	Partie.temps_fige = true
	Partie.argent = 25000.0
	a.reputation = 77.0
	a.xp["entretien"] = 900.0
	if car.immo.acheter("garage5", "credit") != "" or not car.travailler_a("garage5"):
		return [false, "achat impossible : " + car.immo.raison_achat("garage5", "credit")]
	var poche := Partie.argent
	var refus := a.acheter_piece("batterie")
	var magasin := PanneauxMagasin.ouvrir(car)
	await _images(1)
	var tete: bool = magasin.find_children("*", "", true, false).any(func(x: Node) -> bool: return (x is Label or x is RichTextLabel) and str(x.get("text")).contains("Compte du garage : 0,00 €"))
	Interface.fermer_tout()
	var p := PanneauxAtelier.ordinateur(a, "garage5", {"embrayage": 1}, "next")
	await _images(1)
	var b: Array = p.boutons().filter(func(x: Button) -> bool: return x.text.begins_with("Apporter "))
	if b.size() != 1:
		return [false, "%d bouton(s) pour alimenter le compte" % b.size()]
	var dit := str(b[0].text)
	p.appuyer(dit)
	await _images(2)
	var verse := float(car.societe("garage5").compte)
	var q := Interface.panneau_actif() as Panneau
	var plus: bool = q != null and not q.boutons().any(func(x: Button) -> bool: return x.text.begins_with("Apporter "))
	var valider: Array = q.boutons().filter(func(x: Button) -> bool: return x.text.begins_with("Commander · ")) if q else []
	var commande: bool = valider.size() == 1 and q.appuyer(str(valider[0].text)) and a.stock.commandes("garage5").size() == 1
	Interface.fermer_tout()
	Partie.temps_fige = false
	var reste := float(car.societe("garage5").compte)
	return [tete and "compte du garage" in refus and "Compte du garage" in refus and absf(poche - Partie.argent - verse) < 0.01 and verse > 0.0 and plus and commande and reste >= 0.0 and reste < 100.0,
		"« %s » ; magasin : « %s » ; versé %s, commande %s, reste %s" % [dit, refus, Partie.euros(verse), commande, Partie.euros(reste)]]


func _test_ferraille() -> Array:
	var a := jeu.atelier
	var o := a.faire_venir_client(true, {"travaux": ["batterie"], "nom": "Batterie", "mdl": "p208", "rend": true})
	a.accepter(o)
	a.inventaire.objets.clear()
	for x: Dictionary in [{"k": "usagee", "id": "filtre_air", "u": 90}, {"k": "neuve", "id": "turbo", "src": "etagere"}, {"k": "usagee", "id": "huile", "u": 80},
			{"k": "usagee", "id": "batterie", "u": 85, "rend": true, "job": o.id}]:
		a.inventaire.ajouter(x)
	var p := PanneauxAtelier.etabli(a, "garage1")
	await _images(1)
	var clic := p.appuyer("Jeter les 2 pièces usagées")
	await _images(1)
	var reste: Array = a.inventaire.objets.map(func(it: Dictionary) -> String: return it.id)
	# la pièce neuve : « Garder » la garde, « Jeter » la jette, une seule question
	var garde := false
	var jetee := false
	for choix: String in ["Garder", "Jeter"]:
		(Interface.panneau_actif() as Panneau).appuyer("Jeter")
		await _images(2)
		var q := Interface.panneau_actif() as Panneau
		var demande: bool = q.titre == "Jeter cette pièce neuve ?" and a.inventaire.objets.size() == 2
		q.appuyer(choix)
		await _images(2)
		var la: bool = a.inventaire.trouver("neuve", "turbo") >= 0
		if choix == "Garder":
			garde = demande and la
		else:
			jetee = demande and not la and a.inventaire.objets.size() == 1
	Interface.fermer_tout()
	return [clic and reste == ["turbo", "batterie"] and garde and jetee, "bouton : %s ; restent : %s ; pièce neuve gardée %s, jetée après la question %s" % [clic, ", ".join(reste), garde, jetee]]


func _test_file_ancien_garage() -> Array:
	var car := jeu.get_meta("carriere") as Carriere
	var a := jeu.atelier
	Partie.temps_fige = true
	Partie.minute = 600.0
	a.reputation = 80.0
	car.embaucher("ventoux")
	a.file = [{"client": "M. Dupuis", "ot": a.t_ouvert() - ReglesAtelier.PATIENCE - 1.0, "zone": "garage2"}, {"client": "Mme Roux", "ot": a.t_ouvert(), "zone": "garage3"}]
	car.embaucher("aurele")
	a.arrivees_automatiques = true
	a._minute()
	var noms: Array = a.file.map(func(w: Dictionary) -> String: return w.client)
	Partie.temps_fige = false
	return [not "M. Dupuis" in noms and a.reputation == 80.0, "restent à l'accueil : %s ; réputation %.0f" % [noms, a.reputation]]


func _test_reserves() -> Array:
	var mal: Array[String] = []
	var dit: Array[String] = []
	for b: Dictionary in Immobilier.catalogue():
		if b.kind != "garage":
			continue
		var s := StockAtelier.new()
		var r := s.commander(str(b.id), {"roulement": 1, "embrayage": 1}, "next", "biz", 600.0, func() -> float: return 9999.0)
		dit.append("%s %d/%d" % [b.id, s.total(str(b.id)), s.capacite(str(b.id))])
		if s.total(str(b.id)) > s.capacite(str(b.id)) or not r.ok:
			mal.append("%s : %s" % [b.id, r.get("why", "plus de pièces que de place")])
	return [mal.is_empty() and dit.size() >= 7, "%s ; refus : %s" % [", ".join(dit), "aucun" if mal.is_empty() else " ; ".join(mal)]]
