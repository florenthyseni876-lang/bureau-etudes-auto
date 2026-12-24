extends "res://tests/domaines/aide.gd"
## Suite du domaine « aide » : une journée chargée (jours 5 à 15). Plusieurs voitures, ponts occupés, livraison en attente, inventaire plein :
## l'aide reste sur une voiture, n'en change que si elle est finie ou bloquée, et ne se tait jamais.


func tests() -> Array:
	return [
		["Trois voitures, deux ponts, une pièce en rupture : l'aide finit chacune sans sauter de l'une à l'autre", _test_trois],
		["Deux voitures sans pièces, une troisième prête, deux ponts : celles qui attendent ne prennent pas les ponts", _test_ponts],
		["Le joueur passe devant une autre voiture : rien ne change ; il s'y arrête ou y travaille : l'aide le suit", _test_voisine],
		["Inventaire plein : l'établi s'il y a de quoi jeter, sinon l'aide dit quoi faire", _test_plein],
	]


func _arriver(tpl: String, mdl: String, stock := true) -> Dictionary:
	var a := jeu.atelier
	var o := a.faire_venir_client(true, {"tpl": tpl, "mdl": mdl, "rend": false}, "garage1")
	if o.is_empty():
		return o
	for id: String in o.ordre:
		while a.stock.qte("garage1", id) > 0:
			a.stock.prendre("garage1", id)
		if stock:
			a.stock.ajouter("garage1", id)
	return o


func _debut() -> void:
	var a := jeu.atelier
	Reglages.etape_suivante = 1
	a.stats.rendues = 8
	a.inventaire.objets.clear()
	for k: String in ReglesAtelier.competences():
		a.xp[k] = 90000.0
	jeu.pieton.placer(a.garages["garage1"].comptoir.global_position + Vector3(0, 0, 1.5), 0.0)
	await _images(2)


func _test_trois() -> Array:
	await _debut()
	var a := jeu.atelier
	var e := _aide()
	var l := [_arriver("vidange", "golf7", false), _arriver("filtres", "clio5"), _arriver("batterie", "p208")]
	await _images(3)
	for o: Dictionary in l:
		if o.is_empty():
			return [false, "le garage ne prend pas trois voitures : %s" % [l.map(func(x: Dictionary) -> String: return str(x.get("id", "-")))]]
		if o.etat != "travail":
			a.accepter(o)
	var noms := {}
	for o: Dictionary in l:
		noms[o.id] = o.nom
	var faux: Array[String] = []
	var suite: Array[String] = []
	var avant := ""
	var bloquee := false
	var n := 0
	var vide := 0
	var jours := 0
	while n < 400 and l.any(func(o: Dictionary) -> bool: return a.ordres.has(o) and o.etat != "depart"):
		await _images(2)
		Outillage.de(jeu)._chercher()
		e._chercher()
		if e.phrase == "":
			faux.append("l'aide se tait après %d gestes" % n)
			break
		if e.suivie != avant:
			var vieil := a.ordre_par_id(avant)
			if avant != "" and vieil.get("etat", "") == "travail" and not bloquee:
				faux.append("saute de « %s » à « %s » sans raison" % [noms.get(avant), noms.get(e.suivie)])
			suite.append(str(noms.get(e.suivie, "?")))
			avant = e.suivie
		var o := a.ordre_par_id(e.suivie)
		var v := a.voiture_de(o)
		var pt := a.pont_de(v)
		if pt and pt.en_mouvement():
			pt.regler_hauteur(pt.cible, v)
			continue
		if OS.has_environment("AIDE"):
			print("DEBUG ", n, " [", noms.get(e.suivie), "] ", e.phrase, " | ", e.cible.nom if e.cible else str(e.repere))
		if e.attente:                        # tout est bloqué : la nuit passe
			jours += 1
			if jours > 3:
				faux.append("tout reste bloqué : « %s »" % e.phrase)
				break
			Partie.jour += 1
			Partie.minute = 545.0
			await _images(4)
			continue
		if e.cible == null and not e.repere.is_finite() or (e.cible and e.cible.pourquoi_pas() != ""):
			vide += 1
			if vide > 1200:
				faux.append("bloqué : « %s »" % e.phrase)
				break
			continue
		vide = 0
		n += 1
		var titre := str(PremierClient.etape(a).titre)
		if PremierClient._voiture(a).get("id", "") != e.suivie:
			faux.append("l'objectif « %s » parle d'une autre voiture" % titre)
		bloquee = false
		await _pas(o, v, false, faux)
		# la voiture suivie sera-t-elle bloquée après ce geste ? (le changement est alors permis)
		var x := a.ordre_par_id(avant)
		if not x.is_empty():
			var s := PremierClient.pieces(a, x)
			bloquee = not (s.rupture as Array).is_empty() or (PremierClient.phase(a, x) == "monter" and a.ponts_libres("garage1").is_empty())
	Reglages.etape_suivante = 0
	return [faux.is_empty() and n < 400 and suite.size() <= 5, "%d gestes, %d nuit(s) ; voitures suivies dans l'ordre : %s ; écarts : %s" % [n, jours, " → ".join(suite), "aucun" if faux.is_empty() else " | ".join(faux)]]


func _deux_au_pont() -> Array:
	var a := jeu.atelier
	var l := [_arriver("batterie", "golf7"), _arriver("filtres", "clio5")]
	await _images(3)
	for i in 2:
		a.accepter(l[i])
		var p: PontElevateur = a.garages["garage1"].ponts[i]
		a.voiture_de(l[i]).placer(p.global_position, p.global_rotation.y)
	await _images(3)
	a.prendre_besoins("garage1")
	return l


func _pres(o: Dictionary, s: float) -> void:
	var v := jeu.atelier.voiture_de(o)
	jeu.pieton.placer(v.global_position + v.global_transform.basis.z * 2.4, 0.0)
	await _images(int(s * 60.0))


func _test_voisine() -> Array:
	await _debut()
	var e := _aide()
	var l := await _deux_au_pont()
	var a := jeu.atelier
	Outillage.de(jeu).pris.assign(Outillage.NOMS.keys())
	await _pres(l[0], 1.0)
	e.suivie = l[0].id
	await _pres(l[0], 1.0)
	var depart: bool = e.suivie == l[0].id
	var ecart: float = a.voiture_de(l[0]).global_position.distance_to(a.voiture_de(l[1]).global_position)
	await _pres(l[1], 1.2)
	var passe: bool = e.suivie == l[0].id
	await _pres(l[0], 0.6)
	await _pres(l[1], 4.0)
	var arrete: bool = e.suivie == l[1].id
	# un geste sur la première : on y revient tout de suite
	a.basculer_capot(l[0])
	await _images(4)
	var i: Interactif = jeu.interactions.liste.filter(func(x: Interactif) -> bool: return x.nom.begins_with("pieces:%s:fix" % l[0].id) and x.est_visible())[0]
	jeu.interactions.agir(i)
	await _images(3)
	var geste: bool = e.suivie == l[0].id
	Reglages.etape_suivante = 0
	return [depart and passe and arrete and geste, "voitures à %.1f m ; en passant : reste %s ; arrêt de 4 s : change %s ; un geste sur la première : y revient %s" % [ecart, passe, arrete, geste]]


func _test_plein() -> Array:
	await _debut()
	var a := jeu.atelier
	var e := _aide()
	var o := _arriver("batterie", "golf7")
	await _images(3)
	a.accepter(o)
	var remplir := func(it: Dictionary) -> void:
		while not a.inventaire.plein():
			a.inventaire.objets.append(it.duplicate())
	remplir.call({"k": "usagee", "id": "plaq_av", "u": 90, "job": "", "pv": 10.0, "car": "", "rend": null})
	await _images(3)
	e._chercher()
	var jeter: bool = e.cible != null and e.cible.nom.ends_with(":etabli")
	a.inventaire.objets.clear()
	remplir.call({"k": "neuve", "id": "plaq_ar", "src": "etagere", "lieu": "garage1"})
	await _images(3)
	e._chercher()
	var dit := e.phrase
	var plein: bool = e.attente and "inventaire est plein" in dit
	Reglages.etape_suivante = 0
	return [jeter and plein, "pièces usagées : établi %s ; que du neuf : « %s »" % [jeter, dit]]


## Les deux premières attendent leur livraison dans la cour ; la troisième passe tout de suite, puis l'aide revient aux deux autres.
func _test_ponts() -> Array:
	await _debut()
	var a := jeu.atelier
	var e := _aide()
	var l := [_arriver("vidange", "golf7", false), _arriver("batterie", "p208", false), _arriver("filtres", "clio5")]
	await _images(3)
	for o: Dictionary in l:
		if o.is_empty():
			return [false, "le garage ne prend pas trois voitures"]
		a.accepter(o)
	var faux: Array[String] = []
	var n := 0
	var montees := 0
	while n < 60 and a.ordres.has(l[2]) and l[2].etat != "depart":
		await _images(2)
		Outillage.de(jeu)._chercher()
		e._chercher()
		var o := a.ordre_par_id(e.suivie)
		var v := a.voiture_de(o)
		var pt := a.pont_de(v)
		if pt and pt.en_mouvement():
			pt.regler_hauteur(pt.cible, v)
			continue
		n += 1
		if e.phrase == "" or e.attente:
			faux.append("rien à faire : « %s »" % e.phrase)
			break
		if e.cible == null and not e.repere.is_finite() or (e.cible and e.cible.pourquoi_pas() != ""):
			continue
		await _pas(o, v, false, faux)
		for i in 2:
			if a.pont_de(a.voiture_de(l[i])) != null:
				montees += 1
	var finie: bool = l[2].etat == "depart" or not a.ordres.has(l[2])
	# seules, elles peuvent ensuite avancer : l'aide en reprend une et ne se tait pas
	await _images(10)
	e._chercher()
	var suite: bool = e.phrase != "" and e.suivie in [l[0].id, l[1].id]
	Reglages.etape_suivante = 0
	return [finie and montees == 0 and suite and faux.is_empty(), "troisième rendue %s en %d gestes ; voitures en attente sur un pont : %d ; ensuite : « %s » ; écarts : %s" % [finie, n, montees, e.phrase, "aucun" if faux.is_empty() else " | ".join(faux)]]
