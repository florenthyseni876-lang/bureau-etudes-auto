extends SuiteReseau
## Le jeu à deux face aux nouveautés de fin décembre : pont réservé au patron, voitures de l'équipe, rentrée au pas, aide et repère hors du Garage
## du Coin, habitacle bâti par étapes, pièces posées. Chaque règle écrite pour un joueur doit valoir pour l'autre.


func tests() -> Array:
	return [
		["À deux : la voiture d'un client de l'équipe ne se pose pas devant l'invité qui manœuvre, ni sur lui ; pont réservé selon le métier de l'hôte", _test_equipe_et_invite],
		["À deux : l'invité rentre au pas dans le garage où travaille l'hôte, ou dans celui où il répare une voiture déposée ; pas dans les siens", _test_rentrer],
		["À deux, l'hôte employé chez Ventoux : l'aide de l'invité montre ce comptoir, sa carte y mène, et son propre repère lui revient en partant", _test_ailleurs],
		["À deux : l'invité monte à bord, l'habitacle est complet tout de suite ; la voiture de chacun a les mêmes pièces chez l'autre", _test_voitures],
	]


func _car() -> Carriere:
	return jeu.get_meta("carriere") as Carriere


func _patron() -> Dictionary:
	var car := _car()
	car.c.coin = true
	car.embaucher("patron")
	Partie.minute = 9.0 * 60.0
	Partie.temps_fige = true
	var g := car.employes.G("garage1")
	g.next = 1e12
	g.cv.append(ReglesEmployes.cv(car.employes.rnd, "garage1", "mecanicien", 0.5, "cvd", Partie.jour))
	car.employes.embaucher("garage1", "cvd", 2100.0)
	return g


func _test_equipe_et_invite() -> Array:
	var r := {}
	var b := Partenaire.new()
	var a := jeu.atelier
	var eq := _car().employes
	r.uni = await _debut(b)
	_patron()
	var ga := a.garages["garage1"] as GarageAtelier
	var cour: Vector3 = ga.places[0][0]
	jeu.descendre()
	jeu.pieton.placer(Vector3(60.0, 0, 9.0), 0.0)
	jeu.voiture.placer(Vector3(80.0, 0, Ville.STATIONNEMENT), PI * 0.5)
	await _pied(b, Vector3(70.0, 0, 9.0))
	r.personne = not eq.joueur_gene("garage1") and eq._pont_degage("garage1") == 0
	# à pied sous le premier pont : l'autre
	await _pied(b, ga.ponts[0].global_position)
	r.sous_le_pont = not eq.joueur_gene("garage1") and eq._pont_degage("garage1") == 1
	# au volant de sa voiture dans la cour
	r.monte = await b.dire("au_volant", ["", cour.x, cour.z, 0.0])
	await _jusqua(func() -> bool: return bool(_s().presence.etat.vo) and _s().presence.position_ami().distance_to(Vector2(cour.x, cour.z)) < 1.0)
	r.dans_la_cour = eq.joueur_gene("garage1")
	Partie.minute += 61.0
	r.une_heure_au_plus = not eq.joueur_gene("garage1")
	# reparti, puis au volant de la voiture d'un client
	await _pied(b, Vector3(70.0, 0, 9.0))
	var o := await _client({"travaux": ["batterie"], "nom": "Batterie", "rend": false})
	a.accepter(o)
	await _vu(b, func(x: Dictionary) -> bool: return x.ordres.has(o.id) and x.ordres[o.id].etat == "travail")
	await _pied(b, _a_cote(o))
	var v := a.voiture_de(o)
	r.monte_client = await b.dire("au_volant", [o.id, v.position.x, v.position.z, v.physique.ry])
	await _jusqua(func() -> bool: return bool(_s().presence.etat.vo) and str(_s().presence.etat.oc) == o.id)
	r.voiture_d_un_client = eq.joueur_gene("garage1", "garantie")
	# pont réservé : le métier de l'hôte, qu'il soit là ou non ; l'invité s'en sert aussi
	r.reserve = eq.pont_reserve("garage1") and eq.limite("garage1") == 1
	_car().embaucher("ventoux")
	r.parti_travailler = not eq.pont_reserve("garage1") and eq.limite("garage1") == 2
	b.queue_free()
	return _bilan(r)


func _test_rentrer() -> Array:
	var r := {}
	var b := Partenaire.new()
	var a := jeu.atelier
	r.uni = await _debut(b)
	Partie.minute = 9.0 * 60.0
	Partie.temps_fige = true
	var delais := {}
	var mesure := func(nom: String, x: float, z: float, kmh: float, attendu: float) -> void:
		var t: Variant = await b.dire("gyrophares", [x, z, kmh])
		delais[nom] = t
		r[nom] = t is float and absf(t - attendu) < 1.0
	await _jusqua(func() -> bool: return false, 1.0)
	await mesure.call("garage_de_l_hote", -77.0, 10.0, 8.0, 32.0)
	await mesure.call("trop_vite", -77.0, 10.0, 20.0, 12.0)
	_car().c.coin = true
	_car().embaucher("ventoux")
	await _vu(b, func(x: Dictionary) -> bool: return x.zone == "garage2")
	await mesure.call("chez_ventoux", -78.0, -9.0, 8.0, 32.0)
	await mesure.call("rien_a_y_faire", -77.0, 10.0, 8.0, 12.0)
	var o := a.deposer("garage1", {"travaux": ["batterie"]})
	await _vu(b, func(x: Dictionary) -> bool: return x.ordres.has(o.id))
	await mesure.call("voiture_deposee", -77.0, 10.0, 8.0, 32.0)
	b.queue_free()
	var bilan := _bilan(r)
	return [bilan[0], "%s ; délais (s) : %s" % [bilan[1], delais]]


func _test_ailleurs() -> Array:
	var r := {}
	var b := Partenaire.new()
	var a := jeu.atelier
	add_child(b)
	r.lance = await b.lancer()
	await b.dire("guider", ["ecole"])
	for k: String in ReglesAtelier.competences():
		a.xp[k] = 900.0
		await b.dire("agir", ["xp", "", k])
	for k: String in ReglesAtelier.outils_catalogue():
		a.inventaire.outils[k] = 1
		await b.dire("agir", ["outil", "", k])
	_car().embaucher("ventoux")
	Partie.minute = 10.0 * 60.0
	r.uni = await _a_deux(b)
	await _vu(b, func(x: Dictionary) -> bool: return x.zone == "garage2")
	var d: Variant = {}
	for i in 20:
		d = await b.dire("repere")
		if d.cible == "garage2":
			break
		await get_tree().create_timer(0.2).timeout
	r.carte = d.cible == "garage2"
	var g := a.garages["garage2"] as GarageAtelier
	jeu.pieton.placer(g.comptoir.global_position + Vector3(3, 0, -4), 0.0)
	var o := a.faire_venir_client(true, {"travaux": ["batterie"], "nom": "Batterie", "rend": false}, "garage2")
	a.stock.ajouter("garage2", "batterie", 2)
	await _vu(b, func(x: Dictionary) -> bool: return x.ordres.has(o.id))
	await _pied(b, g.place_client)
	await b.dire("agir", ["accepter", o.id, ""])
	var aide := func(mot: String) -> Dictionary:
		var x: Dictionary = {}
		for i in 40:
			x = await b.dire("aide")
			if mot in str(x.phrase):
				break
			await get_tree().create_timer(0.2).timeout
		return x
	d = await aide.call("étagère")
	r.aide = str(d.cible) == "atelier:garage2:etagere"
	for id: String in o.ordre:
		o.done[id] = 1
	a.voiture_de(o).placer(g.places[0][0], g.places[0][1])
	d = await aide.call("rendez la voiture")
	r.comptoir = str(d.cible) == "monde:porte:garage2" and not "Ventoux ·" in str(d.fiche)
	await _pied(b, (a.garages["garage1"] as GarageAtelier).comptoir.global_position + Vector3(0, 0, 1.2))
	d = await b.dire("aide")
	r.dit_ou = "Ventoux" in str(d.fiche)
	var dits := "%s | %s" % [d.phrase, d.fiche]
	await b.dire("quitter_a_deux")
	await _jusqua(func() -> bool: return not _s().a_deux())
	d = await b.dire("repere")
	r.repere_rendu = d.cible == "ecole"
	b.queue_free()
	var bilan := _bilan(r)
	return [bilan[0], "%s ; %s" % [bilan[1], dits]]


func _test_voitures() -> Array:
	var r := {}
	var b := Partenaire.new()
	var a := jeu.atelier
	r.uni = await _debut(b)
	var o := await _client({"travaux": ["batterie"], "nom": "Batterie", "rend": false})
	a.accepter(o)
	await _vu(b, func(x: Dictionary) -> bool: return x.ordres.has(o.id) and x.ordres[o.id].etat == "travail")
	await _pied(b, _a_cote(o))
	var v := a.voiture_de(o)
	await b.dire("au_volant", [o.id, v.position.x, v.position.z, v.physique.ry])
	var d: Dictionary = await b.dire("voiture_vue", [o.id])      # la réponse d'après : aucune image pour bâtir le reste
	r.a_bord = d.habitacle and d.conduite
	var ecarts: Array[String] = []
	var compare := func(nom: String, ici: Dictionary, la: Dictionary) -> void:
		r[nom] = (ici.pieces as Array).size() > 10 and ici.pieces == la.pieces
		if not r[nom]:
			ecarts.append("%s : ici %s ; là-bas %s" % [nom, ici.pieces.filter(func(x: String) -> bool: return not la.pieces.has(x)).slice(0, 5), la.pieces.filter(func(x: String) -> bool: return not ici.pieces.has(x)).slice(0, 5)])
	var dite: Callable = (load("res://tests/cadre/second_joueur.gd") as GDScript).voiture_dite
	compare.call("voiture_du_client", dite.call(v), d)
	await _pied(b, Vector3(-60.0, 0, 9.0))
	await _jusqua(func() -> bool: return _s().presence.voiture != null)
	compare.call("la_sienne", dite.call(_s().presence.voiture), await b.dire("voiture_vue", [""]))
	compare.call("la_notre", dite.call(jeu.voiture), await b.dire("voiture_vue", ["ami"]))
	b.queue_free()
	var bilan := _bilan(r)
	return [bilan[0], "%s%s" % [bilan[1], "" if ecarts.is_empty() else " ; " + " | ".join(ecarts)]]
