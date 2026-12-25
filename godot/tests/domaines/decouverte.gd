extends SuiteTests
## La première heure d'une personne qui découvre le jeu : ce qui l'avait bloquée ou trompée en jouant touche par touche (25 décembre 2026).


func tests() -> Array:
	return [
		["Guidage : la flèche ne regarde jamais en arrière et la distance ne fait que baisser", _test_fleche],
		["Aide au placement sur chaque pont de chaque garage ; descendue mal placée, la voiture n'est pas dite « sur le pont »", _test_ponts],
		["Outil resté loin de la voiture : l'aide y mène sans dire de revenir", _test_bac],
		["Premier client : une seule consigne à la fois, pas d'essai sur route pour aller au pont, jamais en retard", _test_premier],
	]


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
	r.prises = p.appuyer("Prendre les pièces des ordres en cours")
	await _images(2)
	r.ferme = Interface.panneau_actif() == null
	# au volant : la fiche laisse voir le compteur
	jeu.monter(a.voiture_de(o))
	r.courte = PanneauxAtelier._fiche_ordres(a).count("\n") == 1
	jeu.descendre()
	var o2 := a.faire_venir_client(true, {"tpl": "vidange"}, "garage1")
	r.suivante = float(o2.promis) - a.t_ouvert() < 400.0
	r.erase("devis")
	return [r.values().all(func(b: bool) -> bool: return b), str(r)]
