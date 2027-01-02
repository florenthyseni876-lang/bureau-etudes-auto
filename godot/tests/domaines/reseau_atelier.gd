extends SuiteReseau
## Lot 15, le garage à deux : clients, gestes, pièces, paie, sauvegarde de l'invité, essai sur route. Suites sœurs : reseau.gd, reseau_garage.gd (commandes, comptes, travail automatique, équipe).


func tests() -> Array:
	return [
		["Atelier à deux : horloge et clients de l'hôte chez l'invité, chacun son argent", _test_atelier_etat],
		["Atelier à deux : chez l'invité, une voiture dont le modèle n'est pas prêt arrive sans figer l'image", _test_modele_en_fond],
		["Atelier à deux : une voiture faite et rendue par l'invité, payée une fois, chacun son expérience", _test_atelier_travail],
		["Atelier à deux : le même geste demandé deux fois n'est fait, payé et compté qu'une fois", _test_atelier_double],
		["Atelier à deux : l'invité cherche la panne, la trouve, la répare geste par geste, rend la voiture et est payé une fois", _test_panne],
		["Atelier à deux : vidange par l'invité, voiture menée sur le pont, gestes tenus", _test_atelier_vidange],
		["Atelier à deux : écrous de roue par l'invité : la première roue un par un, la suivante d'un seul geste, une demande répétée ne fait rien de plus", _test_ecrous],
		["Atelier à deux : l'invité accepte une voiture qui attendait depuis trois heures : le délai part à cet instant, le même chez les deux", _test_delai],
		["Atelier à deux : l'invité met deux fois la voiture de travers sur le pont, puis la fait placer : l'hôte la pose, les deux la voient droite", _test_placer],
		["Atelier à deux : l'invité part ou est coupé, ses pièces reviennent, rien ne change chez l'hôte", _test_atelier_depart],
		["Atelier à deux : la partie de l'invité n'est jamais remplacée par celle de l'hôte", _test_atelier_sauvegarde],
		["Atelier à deux : demandes truquées, de trop loin, répétées", _test_atelier_triche],
		["À deux : la paie de l'invité, jamais perdue ni doublée par une coupure", _test_paie],
		["À deux : aider l'hôte sur sa propre voiture, sans jamais rien payer", _test_aide],
		["À deux : essai sur route par l'invité, suivi par l'hôte", _test_essai],
		["À deux : essai sur route par l'invité dont l'ordinateur rame (0,3 s par image)", _test_essai.bind(300)],
	]


func _test_atelier_etat() -> Array:
	var r := {}
	var b := Partenaire.new()
	var a := jeu.atelier
	Partie.argent = 1234.5
	Partie.jour = 4
	var o := await _client({"travaux": ["batterie", "plaq_av"], "nom": "Essai"})
	r.uni = await _debut(b)
	var d := await _vu(b, func(x: Dictionary) -> bool: return x.ordres.has(o.id) and x.argent == 777.0 and x.jour == 4)
	r.image = not d.is_empty() and d.ordres[o.id].etat == "accueil" and d.ordres[o.id].client and d.zone == a.zone_travail() and d.stock == JSON.parse_string(JSON.stringify(a.stock._lieu(d.zone).p))
	var v := a.voiture_de(o)
	r.place = not d.is_empty() and Vector2(d.ordres[o.id].x - v.position.x, d.ordres[o.id].z - v.position.z).length() < 0.1
	r.deux_clients = a.joueurs == 2
	Partie.minute = 700.0
	r.suit = not (await _vu(b, func(x: Dictionary) -> bool: return x.minute == 700.0)).is_empty()
	r.pas_de_depense = await b.dire("agir", ["depenser", "", ""]) == false and Partie.argent == 1234.5
	# travail de l'hôte par les gestes détaillés (freins, batterie) : l'invité voit chaque étape, au même état
	a.accepter(o)
	var memes := func(x: Dictionary) -> bool:
		return x.ordres.has(o.id) and x.ordres[o.id].etat == "travail" and JSON.stringify(x.ordres[o.id].gestes) == JSON.stringify(JSON.parse_string(JSON.stringify(a.familles_de(o).map(func(g: GestesTravail) -> Dictionary: return g.ecrire()))))
	# ses fenêtres ne proposent que ce qu'il peut faire ici : pas d'embauche
	var comptoir: Array = await b.dire("boutons", ["comptoir", o.id])
	var cabine: Array = await b.dire("boutons", ["cabine", o.id])
	r.fenetres = "Accepter le travail" in comptoir and "Rendre la voiture" in cabine and "Travail automatique" in cabine and not comptoir.any(func(t: String) -> bool: return "apprenti" in t or "mécanicien" in t.to_lower())
	r.gestes_neufs = a.familles_de(o).size() == 2 and not (await _vu(b, memes)).is_empty()
	for g: GestesTravail in a.familles_de(o):
		g.faire_tout()
	r.gestes_faits = not (await _vu(b, memes)).is_empty()
	# deux voitures, une chacun : l'étagère ne donne à chacun que les pièces de la sienne ; en solo, tout revient au joueur
	var o2 := await _client({"tpl": "vidange", "rend": false})
	a.accepter(o2)
	o2.resp = "g"
	o.done.clear()
	await _vu(b, func(x: Dictionary) -> bool: return x.ordres.has(o2.id) and x.ordres[o2.id].etat == "travail" and x.ordres[o.id].done.is_empty())
	await _images(30)
	var siennes: Array = (await b.dire("agir", ["vues", "garage1", ""]))[0]
	r.partage = siennes == ["huile", "filtre_huile"] and not a.besoins("garage1")[0].has("huile") and a.a_ami(o2) and not a.a_ami(o) and a.travail_auto(o2) == "Tom s'occupe de cette voiture."
	# l'accueil est à tous les deux : l'invité apprend que la file s'allonge, un seul message, et qu'un client s'impatiente. Les messages
	# passent : on lit son journal, pas son écran à un instant donné.
	if OS.has_environment("LENT"):
		await b.dire("ralentir", [int(OS.get_environment("LENT"))])
	await b.dire("effacer_messages")
	for n in 2:
		a.file.append({"client": "Mme Essai", "ot": a.t_ouvert(), "zone": o.zone})
		a._dire_la_file("Mme Essai")
	a._annoncer("Mme Essai s'impatiente à l'accueil : libérez un pont rapidement.", "attention")
	a.file.clear()
	r.file_dite = false
	var patience := Partenaire.patience(20.0)
	while not r.file_dite and patience.call():
		var m: Dictionary = await b.dire("messages")
		var vu := func(debut: String) -> bool: return (m.dits as Dictionary).keys().any(func(x: String) -> bool: return x.begins_with(debut) and m.dits[x].vu > 0)
		var seul: bool = not m.dits.has("Mme Essai attend à l'accueil.") or m.dits["Mme Essai attend à l'accueil."].vu == 0 or m.dits["Mme Essai attend à l'accueil."].parti > 0
		r.file_dite = vu.call("2 clients attendent à l'accueil.") and vu.call("Mme Essai s'impatiente") and seul and m.ensemble <= 3
	a._faire_partir(o)
	r.repart = not (await _vu(b, func(x: Dictionary) -> bool: return not x.ordres.has(o.id) or x.ordres[o.id].etat == "depart")).is_empty()
	b.queue_free()
	await _jusqua(func() -> bool: return not _s().a_deux(), 16.0)
	r.un_client = a.joueurs == 1 and a.mains_ami == null
	return _bilan(r)


## L'invité vient de lancer son jeu : ses modèles se calculent encore. L'hôte reçoit un client, l'accepte et déplace sa voiture entre-temps.
func _test_modele_en_fond() -> Array:
	var r := {}
	var b := Partenaire.new()
	var a := jeu.atelier
	r.uni = await _debut(b)
	var avant: Dictionary = await b.dire("modeles")
	var libres := Catalogues.voitures().map(func(x: Dictionary) -> String: return str(x.id)).filter(func(id: String) -> bool: return not id in avant.prets)
	if libres.is_empty():
		return [false, "l'invité avait déjà calculé tous ses modèles : rien n'est vérifié"]
	var mdl: String = libres[-1]
	var o := await _client({"travaux": ["batterie"], "nom": "Batterie", "mdl": mdl})
	var depart := Time.get_ticks_msec()
	a.accepter(o)
	var v := a.voiture_de(o)
	v.placer(v.position + Vector3(1.5, 0, 0), v.physique.ry)
	var d := await _vu(b, func(x: Dictionary) -> bool: return x.ordres.has(o.id) and x.ordres[o.id].etat == "travail", 30.0)
	var attente := (Time.get_ticks_msec() - depart) / 1000.0
	r.arrivee = not d.is_empty()
	r.place = not d.is_empty() and Vector2(d.ordres[o.id].x - v.position.x, d.ordres[o.id].z - v.position.z).length() < 0.1
	var apres: Dictionary = await b.dire("modeles")
	r.sans_figer = apres.attendus == avant.attendus
	b.queue_free()
	return [r.values().all(func(x: bool) -> bool: return x), "%s · %s vue en %.1f s, %d modèles prêts chez l'invité avant ; calculés dans une image : %s" % [r, mdl, attente, avant.prets.size(), apres.attendus]]


func _test_atelier_travail() -> Array:
	var r := {}
	var b := Partenaire.new()
	var a := jeu.atelier
	r.uni = await _debut(b)
	a.gestes_detailles = false
	a.stats.faits = {"batterie": 1}
	await _pied(b, a.garages["garage1"].comptoir.global_position + Vector3(1.0, 0, 0))
	var o := await _client({"travaux": ["batterie"], "nom": "Batterie", "rend": false})
	await _vu(b, func(x: Dictionary) -> bool: return x.ordres.has(o.id))
	await b.dire("agir", ["accepter", o.id, ""])
	r.accepte = await _jusqua(func() -> bool: return o.etat == "travail")
	# l'hôte a déjà changé une batterie, pas l'invité : pour lui, pas de délai
	r.premiere_invite = o.has("premiere") and float(o.promis) >= 1.0e9 and a.stats.faits.has("batterie")
	var stock := a.stock.qte("garage1", "batterie")
	await _pied(b, a.garages["garage1"].etagere.global_position + Vector3(0.8, 0, 0))
	await b.dire("agir", ["prendre", "garage1", "batterie"])
	r.prise = not (await _vu(b, func(x: Dictionary) -> bool: return x.mains == ["neuve:batterie"])).is_empty() and a.stock.qte("garage1", "batterie") == stock - 1 and a.inventaire.objets.is_empty()
	await _pied(b, _a_cote(o))
	await b.dire("agir", ["capot", o.id, ""])
	r.capot = await _jusqua(func() -> bool: return int(o.st.capot) == 1)
	await b.dire("agir", ["demonter", o.id, "batterie"])
	r.demontee = not (await _vu(b, func(x: Dictionary) -> bool: return x.ordres[o.id].rem == ["batterie"] and "usagee:batterie" in x.mains)).is_empty()
	await b.dire("agir", ["monter", o.id, "batterie"])
	r.montee = not (await _vu(b, func(x: Dictionary) -> bool: return x.ordres[o.id].done == ["batterie"] and x.mains == ["usagee:batterie"])).is_empty()
	await b.dire("agir", ["capot", o.id, ""])
	await _jusqua(func() -> bool: return int(o.st.capot) == 0)
	var argent := Partie.argent
	var xp := JSON.stringify(a.xp)
	var rendues := []
	a.travail_rendu.connect(func(j: Dictionary) -> void: rendues.append(j))
	await b.dire("agir", ["rendre", o.id, ""])
	r.rendue = await _jusqua(func() -> bool: return rendues.size() == 1)
	r.annonce = Interface.notifications_visibles().any(func(t: String) -> bool: return t.begins_with("Tom a rendu la"))
	var paye: float = rendues[0].pay if not rendues.is_empty() else 0.0
	r.payee = not (await _vu(b, func(x: Dictionary) -> bool: return absf(x.argent - 777.0 - paye) < 0.01)).is_empty() and paye > 0.0
	r.pas_a_l_hote = Partie.argent == argent
	r.recu = await _jusqua(func() -> bool: return _s().paies.dues.is_empty(), 5.0)
	r.xp_hote = JSON.stringify(a.xp) == xp
	var d := await _vu(b, func(x: Dictionary) -> bool: return float(x.xp.electricite) > 900.0 or float(x.xp.entretien) > 900.0)
	r.xp_invite = not d.is_empty()
	# la prochaine ne sera plus sa première, chez lui non plus ; l'hôte garde les siennes
	r.faits_invite = not (await _vu(b, func(x: Dictionary) -> bool: return "batterie" in x.faits)).is_empty() and _s().atelier.faits_ami.has("batterie")
	r.faits_hote = a.stats.faits.keys() == ["batterie"]
	var refus := await _refus(b, r)
	b.queue_free()
	return [r.values().all(func(x: bool) -> bool: return x), "%s · payé %s%s" % [r, Partie.euros(paye), refus]]


func _test_panne() -> Array:
	var r := {}
	var b := Partenaire.new()
	var a := jeu.atelier
	r.uni = await _debut(b)
	a.stats.rendues = 5
	var o := await _client({"symp": "voyant", "mdl": "clio4", "rend": false})
	a.accepter(o)
	for id: String in o.parts:
		if not o.parts[id].has("na"):
			o.parts[id].u = 95 if id == "alternateur" else 20
	await _vu(b, func(x: Dictionary) -> bool: return x.ordres.has(o.id) and x.ordres[o.id].etat == "travail")
	await _pied(b, _a_cote(o))
	await b.dire("agir", ["reclamer", o.id, ""])
	var fiche := func() -> String: return str(await b.dire("agir", ["fiche", "", ""]))
	var avant: String = await fiche.call()
	r.cherche = "Diagnostic en cours" in avant and not "Rendre" in avant
	await b.dire("agir", ["capot", o.id, ""])
	await _vu(b, func(x: Dictionary) -> bool: return x.ordres[o.id].capot == 1.0)
	await b.dire("agir", ["inspecter", o.id, "batterie"])
	await _jusqua(func() -> bool: return o.insp.has("batterie"))
	await _images(40)
	r.indice = "Batterie (" in await fiche.call() and a.familles_de(o).is_empty()
	await b.dire("agir", ["inspecter", o.id, "alternateur"])
	r.trouvee = await _jusqua(func() -> bool: return a.familles_de(o).size() == 1)
	r.gestes_invite = not (await _vu(b, func(x: Dictionary) -> bool: return x.ordres[o.id].gestes.size() == 1)).is_empty()
	r.etapes = "en cause : alternateur" in await fiche.call()
	# le premier geste, fait par l'invité, se voit des deux côtés
	await b.dire("point", ["pieces:%s:fix:alternateur:0" % o.id, "fait"])
	var s: Dictionary = (a.familles_de(o)[0] as GestesPieces).e.s.alternateur
	r.geste = await _jusqua(func() -> bool: return int(s.f[0]) == 0, 8.0)
	# jusqu'au bout : chaque geste attend que l'invité ait vu le précédent
	var chez_lui := func(fini: Callable) -> bool:
		return not (await _vu(b, func(x: Dictionary) -> bool: return fini.call(x.ordres[o.id].gestes[0].s.alternateur))).is_empty()
	var faire := func(nom: String, fini: Callable) -> bool:
		await b.dire("point", ["pieces:%s:%s" % [o.id, nom], "fait"])
		return await _jusqua(func() -> bool: return fini.call(s), 8.0) and await chez_lui.call(fini)
	await chez_lui.call(func(x: Dictionary) -> bool: return int(x.f[0]) == 0)
	r.pas_encore = a.pret_a_rendre(o) != ""
	r.fix1 = await faire.call("fix:alternateur:1", func(x: Dictionary) -> bool: return int(x.f[1]) == 0)
	r.sortie = await faire.call("fix:alternateur:2", func(x: Dictionary) -> bool: return int(x.f[2]) == 0 and int(x.x) == 1)
	r.usee_en_main = _s().atelier.mains.nombre("usagee", "alternateur") == 1
	# la pièce neuve : prise à l'étagère de l'atelier de l'hôte
	a.stock.ajouter("garage1", "alternateur", 1)
	await _pied(b, a.garages["garage1"].etagere.global_position + Vector3(0.8, 0, 0))
	await b.dire("agir", ["prendre", "garage1", "alternateur"])
	r.neuve = not (await _vu(b, func(x: Dictionary) -> bool: return "neuve:alternateur" in x.mains)).is_empty()
	await _pied(b, _a_cote(o))
	r.posee = await faire.call("piece:alternateur", func(x: Dictionary) -> bool: return int(x.x) == 2) and o.done.has("alternateur")
	for i in 3:
		r["resserre%d" % i] = await faire.call("fix:alternateur:%d" % i, func(x: Dictionary) -> bool: return int(x.f[i]) == 1)
	await b.dire("agir", ["capot", o.id, ""])
	await _vu(b, func(x: Dictionary) -> bool: return x.ordres[o.id].capot == 0.0)
	r.prete = a.pret_a_rendre(o) == ""
	# rendue, et la demande répétée ne paie pas deux fois
	var rendues := []
	a.travail_rendu.connect(func(j: Dictionary) -> void: rendues.append(j))
	var argent := Partie.argent
	await b.dire("agir", ["rendre", o.id, ""])
	await b.dire("agir", ["rendre", o.id, ""])
	r.rendue = await _jusqua(func() -> bool: return rendues.size() == 1)
	var paye: float = rendues[0].pay if not rendues.is_empty() else 0.0
	r.resolue = not rendues.is_empty() and rendues[0].resolu and rendues[0].travaux == ["alternateur"]
	r.payee = paye > 0.0 and not (await _vu(b, func(x: Dictionary) -> bool: return absf(x.argent - 777.0 - paye) < 0.01)).is_empty()
	await _images(120)
	r.une_fois = rendues.size() == 1 and not (await _vu(b, func(x: Dictionary) -> bool: return absf(x.argent - 777.0 - paye) < 0.01)).is_empty()
	r.pas_a_l_hote = Partie.argent == argent
	var refus := await _refus(b, r)
	b.queue_free()
	return [r.values().all(func(x: bool) -> bool: return x), "%s · payé %s%s" % [r, Partie.euros(paye), refus]]


func _test_atelier_double() -> Array:
	var r := {}
	var b := Partenaire.new()
	var a := jeu.atelier
	r.uni = await _debut(b)
	a.gestes_detailles = false
	var o := await _client({"travaux": ["batterie"], "nom": "Batterie", "rend": false})
	await _vu(b, func(x: Dictionary) -> bool: return x.ordres.has(o.id))
	await _pied(b, a.garages["garage1"].comptoir.global_position + Vector3(1.0, 0, 0))
	# les deux acceptent le même client : la demande part avant que l'invité sache que l'hôte l'a pris
	var acceptes := []
	var note := func(nom: String, _d: Dictionary) -> void:
		if nom == "atelier:travail_accepte":
			acceptes.append(nom)
	Partie.evenement.connect(note)
	await b.dire("agir", ["accepter", o.id, ""])
	if o.etat == "accueil":
		a.accepter(o)
	await _images(60)
	r.accepte = acceptes.size() == 1 and o.etat == "travail"
	# les deux ouvrent le capot : il reste ouvert (une bascule de trop le refermerait)
	await _pied(b, _a_cote(o))
	var dem := func(f: String, arg: String) -> void: _s().atelier.message({"m": "action", "n": _s().atelier._derniere + 1, "f": f, "o": o.id, "a": arg})
	a.basculer_capot(o)
	dem.call("capot", "1")
	r.capot = int(o.st.capot) == 1
	# la même pièce démontée des deux côtés : une seule pièce usagée
	r.hote = a.demonter(o, "batterie")
	r.hote = r.hote == ""
	dem.call("demonter", "batterie")
	r.une_piece = a.inventaire.nombre("usagee", "batterie") == 1 and _s().atelier.mains.objets.is_empty()
	a.prendre_etagere("garage1", "batterie")
	_s().atelier.mains.ajouter({"k": "neuve", "id": "batterie", "src": "etagere", "lieu": "garage1"})
	r.montee = a.monter(o, "batterie") == ""
	dem.call("monter", "batterie")
	r.une_pose = _s().atelier.mains.nombre("neuve") == 1 and int(o.parts.batterie.u) == 0
	a.basculer_capot(o)
	# rendue par les deux : payée une fois
	var rendues := []
	a.travail_rendu.connect(func(j: Dictionary) -> void: rendues.append(j))
	var argent := Partie.argent
	dem.call("rendre", "")
	var du: Array = _s().paies.a_verser(_s().joueur_ami).duplicate()
	r.deuxieme = a.rendre(o).is_empty()
	dem.call("rendre", "")
	r.payee_une_fois = rendues.size() == 1 and du.size() == 1 and _s().paies.a_verser(_s().joueur_ami).size() <= 1 and Partie.argent == argent and int(a.stats.rendues) == 1
	Partie.evenement.disconnect(note)
	b.queue_free()
	return _bilan(r)


func _test_atelier_vidange() -> Array:
	var r := {}
	var b := Partenaire.new()
	var a := jeu.atelier
	r.uni = await _debut(b)
	var o := await _client({"tpl": "vidange", "rend": false})
	a.accepter(o)
	var g := a.garage_de(o)
	var p: PontElevateur = g.ponts[0]
	var id: String = o.id
	await _vu(b, func(x: Dictionary) -> bool: return x.ordres.has(id) and x.ordres[id].etat == "travail")
	await _pied(b, _a_cote(o))
	# acceptée par l'hôte : l'invité la reprend à son compte, sinon l'étagère ne lui donnerait rien
	r.a_l_hote = o.resp == "h" and str(await b.dire("agir", ["etiquette", id, ""])) == " (Léa)" and (await b.dire("agir", ["vues", "garage1", ""]))[0] == []
	await b.dire("agir", ["reclamer", id, ""])
	r.reprise = await _jusqua(func() -> bool: return o.resp == "g", 5.0) and a.etiquette(o) == " (Tom)"
	# l'invité mène la voiture sur le pont : elle bouge chez l'hôte, qui ne peut pas y monter pendant ce temps
	var v := a.voiture_de(o)
	r.au_volant = await b.dire("mener", [id, p.global_position.x, p.global_position.z, p.global_rotation.y])
	r.verrou = await _jusqua(func() -> bool: return v.verrouillee, 8.0)
	r.sur_le_pont = await _jusqua(func() -> bool: return p.voiture_en_place() == v and not v.verrouillee, 20.0)
	await _pied(b, g.etagere.global_position + Vector3(0.8, 0, 0))
	await b.dire("agir", ["besoins", "garage1", ""])
	r.fournitures = await _jusqua(func() -> bool: return a.gestes_de(o).ecrire().fournitures) and _s().atelier.mains.objets.is_empty()
	await _pied(b, _a_cote(o))
	await b.dire("agir", ["pont", id, ""])
	r.leve = await _jusqua(func() -> bool: return a.leve(o), 25.0) and not (await _vu(b, func(x: Dictionary) -> bool: return x.ordres[id].pont > 1.6, 25.0)).is_empty()
	var e := func() -> Dictionary: return a.gestes_de(o).ecrire()
	var faire := func(nom: String, fini: Callable) -> bool:
		await b.dire("point", ["vidange:%s:%s" % [id, nom], "fait"])
		return await _jusqua(func() -> bool: return fini.call(e.call()), 8.0)
	await _pied(b, g.rangement_bac.global_position + Vector3(0.6, 0, 0))
	r.bac = await faire.call("bac_prendre", func(x: Dictionary) -> bool: return x.bac == "main")
	await _pied(b, _a_cote(o))
	await _vu(b, func(x: Dictionary) -> bool: return x.ordres[id].gestes[0].bac == "main")
	r.pose = await faire.call("bac_poser", func(x: Dictionary) -> bool: return x.bac == "pose")
	await _vu(b, func(x: Dictionary) -> bool: return x.ordres[id].gestes[0].bac == "pose")
	r.bouchon = await faire.call("bouchon", func(x: Dictionary) -> bool: return x.bouchon == "retire")
	r.coule = await _jusqua(func() -> bool: return float(e.call().vidange) >= 1.0, 30.0)
	await _vu(b, func(x: Dictionary) -> bool: return float(x.ordres[id].gestes[0].vidange) >= 1.0)
	r.revisse = await faire.call("bouchon", func(x: Dictionary) -> bool: return x.bouchon == "serre")
	for etape: Array in [["filtre", "depose"], ["filtre", "joint"], ["filtre", "neuf"]]:
		r[etape[1]] = await faire.call(etape[0], func(x: Dictionary) -> bool: return x.joint if etape[1] == "joint" else x.filtre == etape[1])
		await _vu(b, func(x: Dictionary) -> bool: return x.ordres[id].gestes[0].joint if etape[1] == "joint" else x.ordres[id].gestes[0].filtre == etape[1])
	r.filtre_en_main = _s().atelier.mains.nombre("usagee", "filtre_huile") == 1
	r.bac_vide = await faire.call("bac_poser", func(x: Dictionary) -> bool: return x.bac_vide)
	await b.dire("agir", ["pont", id, ""])
	r.baisse = await _jusqua(func() -> bool: return p.hauteur <= 0.001, 25.0)
	await _vu(b, func(x: Dictionary) -> bool: return x.ordres[id].pont < 0.01, 25.0)
	await b.dire("agir", ["capot", id, ""])
	await _vu(b, func(x: Dictionary) -> bool: return x.ordres[id].capot == 1.0)
	r.ouvert = await faire.call("remplissage", func(x: Dictionary) -> bool: return x.remplissage_ouvert)
	await _vu(b, func(x: Dictionary) -> bool: return x.ordres[id].gestes[0].remplissage_ouvert)
	r.entonnoir = await faire.call("entonnoir", func(x: Dictionary) -> bool: return x.entonnoir)
	await _vu(b, func(x: Dictionary) -> bool: return x.ordres[id].gestes[0].entonnoir)
	# verser : l'invité tient la touche, l'hôte compte les litres ; il relâche, ça s'arrête
	await b.dire("point", ["vidange:%s:verser" % id, "tenir"])
	r.verse = await _jusqua(func() -> bool: return e.call().rempli, 30.0)
	await b.dire("point", ["vidange:%s:verser" % id, "lacher"])
	r.huile = await _jusqua(func() -> bool: return o.done.has("huile"), 8.0)
	var niveau := float(e.call().verse)
	await _images(60)
	r.arrete = float(e.call().verse) == niveau
	b.queue_free()
	return _bilan(r)


func _test_ecrous() -> Array:
	var r := {}
	var b := Partenaire.new()
	var a := jeu.atelier
	r.uni = await _debut(b)
	var o := await _voiture_sur_pont({"travaux": ["pneus"], "nom": "Pneus", "rend": false})
	var id: String = o.id
	await _vu(b, func(x: Dictionary) -> bool: return x.ordres.has(id) and x.ordres[id].etat == "travail" and not x.ordres[id].gestes.is_empty())
	await _pied(b, _a_cote(o))
	var roue := func(i: int) -> Array: return (a.familles_de(o).filter(func(f: GestesTravail) -> bool: return f is GestesFreins)[0] as GestesFreins).e.w[i].n
	var n: int = roue.call(0).size()
	for j in n:
		await b.dire("point", ["freins:%s:ecrou:0:%d" % [id, j], "fait"])
		r["un_par_un_%d" % j] = await _jusqua(func() -> bool: return roue.call(0).count(1) == j + 1, 8.0)
	r.autres = roue.call(1).count(3) == n
	var vus := func(x: Dictionary) -> bool: return x.ordres[id].gestes.any(func(g: Dictionary) -> bool: return g.has("premiere") and int(g.premiere) == 0 and g.w[0].n.count(1.0) == n)
	r.image = not (await _vu(b, vus)).is_empty()
	for k in 2:
		await b.dire("point", ["freins:%s:ecrou:1:0" % id, "fait"])
	r.d_un_coup = await _jusqua(func() -> bool: return roue.call(1).count(1) == n, 8.0)
	await _images(30)
	r.pas_deux_fois = roue.call(1).count(1) == n and roue.call(2).count(3) == n
	b.queue_free()
	return _bilan(r)


func _test_delai() -> Array:
	var r := {}
	var b := Partenaire.new()
	var a := jeu.atelier
	r.uni = await _debut(b)
	_s().atelier.faits_ami["batterie"] = 1
	Partie.minute = 500.0
	await _pied(b, a.garages["garage1"].comptoir.global_position + Vector3(1.0, 0, 0))
	var o := await _client({"travaux": ["batterie"], "nom": "Batterie", "rend": false})
	var permis := float(o.promis) - float(o.ot0)
	Partie.minute = 680.0
	await _vu(b, func(x: Dictionary) -> bool: return x.ordres.has(o.id) and x.minute >= 680.0)
	await b.dire("agir", ["accepter", o.id, ""])
	r.accepte = await _jusqua(func() -> bool: return o.etat == "travail")
	r.hote = not o.has("premiere") and absf(float(o.promis) - a.t_ouvert() - permis) < 4.0
	r.invite = not (await _vu(b, func(x: Dictionary) -> bool: return x.ordres[o.id].etat == "travail" and absf(float(x.ordres[o.id].promis) - float(o.promis)) < 0.01)).is_empty()
	b.queue_free()
	return _bilan(r)


func _test_placer() -> Array:
	var r := {}
	var b := Partenaire.new()
	var a := jeu.atelier
	r.uni = await _debut(b)
	var o := await _client({"tpl": "vidange", "rend": false})
	a.accepter(o)
	var id: String = o.id
	var p: PontElevateur = a.garage_de(o).ponts[0]
	var v := a.voiture_de(o)
	await _vu(b, func(x: Dictionary) -> bool: return x.ordres.has(id) and x.ordres[id].etat == "travail")
	await _pied(b, _a_cote(o))
	await b.dire("point", ["pont", "fait"])
	for k in 2:
		r["mene_%d" % k] = await b.dire("mener", [id, p.global_position.x + 0.3, p.global_position.z, p.global_rotation.y + 1.2]) \
			and await _jusqua(func() -> bool: return v.verrouillee, 8.0) and await _jusqua(func() -> bool: return not v.verrouillee and PontElevateur.proche(v) == p, 20.0)
		r["de_travers_%d" % k] = p.voiture_en_place() == null
	await _pied(b, p.commande.global_position + Vector3(0.6, 0, 0))
	await b.dire("point", ["pont", "fait"])
	r.placee = await _jusqua(func() -> bool: return p.voiture_en_place() == v, 8.0) and p.hauteur < 0.01
	r.vue = not (await _vu(b, func(x: Dictionary) -> bool: return absf(x.ordres[id].x - p.global_position.x) < 0.05 and absf(x.ordres[id].z - p.global_position.z) < 0.05)).is_empty()
	await b.dire("point", ["pont", "fait"])
	r.levee = await _jusqua(func() -> bool: return p.voiture == v and p.hauteur > 0.5, 20.0)
	b.queue_free()
	return _bilan(r)


func _test_atelier_depart() -> Array:
	var r := {}
	var b := Partenaire.new()
	var a := jeu.atelier
	r.uni = await _debut(b)
	var o := await _voiture_sur_pont({"travaux": ["batterie"], "nom": "Batterie", "rend": false})
	var stock := JSON.stringify(a.stock.ecrire())
	var argent := Partie.argent
	var prendre := func() -> void:
		await _pied(b, a.garages["garage1"].etagere.global_position + Vector3(0.8, 0, 0))
		await b.dire("agir", ["prendre", "garage1", "batterie"])
		await b.dire("agir", ["prendre", "garage1", "huile"])
		await _jusqua(func() -> bool: return _s().atelier.mains.objets.size() == 2, 8.0)
	var mains_vides := func() -> bool: return _s().atelier.mains.objets.is_empty()
	await prendre.call()
	r.en_main = JSON.stringify(a.stock.ecrire()) != stock and _s().atelier.mains.objets.size() == 2
	# la partie de l'hôte enregistrée à ce moment garde ces pièces : elles reviennent au chargement
	var sauvee: Dictionary = JSON.parse_string(JSON.stringify(a.ecrire()))
	r.dans_la_sauvegarde = sauvee.mains_ami.size() == 2
	Sauvegarde.appliquer(JSON.parse_string(JSON.stringify(Sauvegarde.vers_dictionnaire())))
	r.rechargement = mains_vides.call() and JSON.stringify(a.stock.ecrire()) == stock and not (await _vu(b, func(x: Dictionary) -> bool: return x.mains.is_empty())).is_empty()
	o = a.ordres[0]
	argent = Partie.argent
	await prendre.call()
	var mains := _s().atelier.mains
	await b.dire("quitter_a_deux")
	r.parti = await _jusqua(func() -> bool: return _s().etat == "attente")
	r.revenues = JSON.stringify(a.stock.ecrire()) == stock and a.inventaire.objets.is_empty() and mains.objets.is_empty()
	r.intacte = Partie.argent == argent and a.ordres == [o] and o.etat == "travail" and a.xp.electricite == 900.0
	# et coupé net, une pièce démontée en main
	r.revient = await _a_deux(b)
	await prendre.call()
	b.tuer()
	r.coupe = await _jusqua(func() -> bool: return _s().etat == "attente", 20.0)
	r.revenues_aussi = JSON.stringify(a.stock.ecrire()) == stock and Partie.argent == argent and a.ordres == [o]
	b.queue_free()
	a.lire(sauvee)
	r.rechargee = JSON.stringify(a.stock.ecrire()) == stock and a.inventaire.objets.is_empty()
	return _bilan(r)


func _test_atelier_sauvegarde() -> Array:
	var r := {}
	var b := Partenaire.new()
	add_child(b)
	r.lance = await b.lancer()
	var a := jeu.atelier
	Partie.argent = 50000.0
	Partie.jour = 30
	await _voiture_sur_pont({"travaux": ["batterie"], "nom": "Batterie"})
	a.xp["moteur"] = 5000.0
	await b.dire("agir", ["xp", "", "freinage"])
	r.tuning = await b.dire("agir", ["tuning", "", ""])
	var seul: Dictionary = (await b.dire("atelier")).tuning
	r.uni = await _a_deux(b)
	var d := await _vu(b, func(x: Dictionary) -> bool: return x.argent == 777.0 and x.jour == 30 and x.ordres.size() == 1)
	r.chez_l_hote = not d.is_empty() and d.disque.partie.argent == 777.0 and d.disque.partie.jour == 1 and d.disque.sections.atelier.ordres.is_empty()
	r.usure_figee = not d.is_empty() and not d.usure_active and not d.depannage_actif
	# ses clients de tuning sont rangés avec sa partie (il voit ceux de l'hôte), l'usure de son moteur ne bouge plus, même si l'heure de l'hôte avance de deux jours
	await b.dire("agir", ["tuning_vite", "", ""])
	Partie.jour = 32
	Partie.minute = 700.0
	d = await _vu(b, func(x: Dictionary) -> bool: return x.jour == 32)
	await _images(120)
	var fige: Dictionary = (await b.dire("atelier")).tuning
	r.tuning_fige = not fige.actif and fige.commandes.is_empty() and fige.usure == seul.usure and seul.usure > 0.0 and seul.commandes.size() == 1
	Partie.jour = 30
	# il gagne un peu d'expérience pendant la partie, puis part
	_s().atelier.xp_ami["freinage"] = 950.0
	_s().atelier.faits_ami["pneus"] = 1
	a.stats.faits = {"batterie": 1}
	await _vu(b, func(x: Dictionary) -> bool: return x.xp.freinage == 950.0)
	await b.dire("quitter_a_deux")
	d = await _vu(b, func(x: Dictionary) -> bool: return not x.invite)
	r.retrouvee = not d.is_empty() and d.argent == 777.0 and d.jour == 1 and d.ordres.is_empty() and d.xp.freinage == 950.0 and float(d.xp.get("moteur", 0.0)) == 0.0
	r.disque = not d.is_empty() and d.disque.partie.argent == 777.0 and d.disque.sections.atelier.xp.freinage == 950.0
	r.faits = not d.is_empty() and "pneus" in d.faits and not "batterie" in d.faits and d.disque.sections.atelier.stats.faits.has("pneus")
	r.tuning_reprend = not d.is_empty() and d.tuning.actif and d.tuning.commandes == seul.commandes and is_equal_approx(d.tuning.usure, seul.usure)
	r.usure_reprend = not d.is_empty() and d.usure_active and d.depannage_actif
	# coupure nette au milieu : le disque a toujours sa partie
	r.revient = await _a_deux(b)
	await _vu(b, func(x: Dictionary) -> bool: return x.jour == 30)
	var fichier: Dictionary = (await b.dire("atelier")).disque
	r.pendant = fichier.partie.argent == 777.0 and fichier.partie.jour == 1
	# « Nouvelle partie » choisie pendant qu'il joue chez l'autre : sa partie est rangée à côté, intacte
	var nouvelle: Dictionary = await b.dire("nouvelle_partie")
	r.nouvelle = not nouvelle.existe and nouvelle.precedente.partie.argent == 777.0 and nouvelle.precedente.sections.atelier.ordres.is_empty() and not nouvelle.invite and nouvelle.argent == Partie.ARGENT_DEPART
	Sauvegarde.ecrire_fichier("user://tests_second_joueur.json", JSON.stringify(nouvelle.precedente))
	await b.dire("recharger")
	r.revient_encore = await _a_deux(b)
	# et fermeture du jeu par la croix
	await b.dire("quitter_jeu")
	r.ferme = await _jusqua(func() -> bool: return not b.vivant(), 30.0)
	var apres := Sauvegarde.lire_fichier("user://tests_second_joueur.json")
	r.apres = apres.partie.argent == 777.0 and apres.sections.atelier.ordres.is_empty() and apres.sections.atelier.xp.freinage == 950.0
	b.queue_free()
	return _bilan(r)


func _test_atelier_triche() -> Array:
	var r := {}
	var s := _s()
	var a := jeu.atelier
	a.gestes_detailles = false
	s.heberger("Léa")
	var tom := Client.new((s.transport as TransportENet).port, {"v": MessagesReseau.VERSION, "nom": "Tom", "code": s.code, "moi": "tom"})
	var tour := func(condition: Callable, secondes := 5.0) -> bool: return await _jusqua(func() -> bool:
		tom.t.avancer()
		return condition.call(), secondes)
	r.uni = await tour.call(func() -> bool: return s.a_deux())
	var o := await _voiture_sur_pont({"travaux": ["batterie"], "nom": "Batterie", "rend": false})
	var n := [0]
	var action := func(f: String, cible: String, arg := "") -> String:
		n[0] += 1
		tom.recus.clear()
		tom.t.envoyer(1, MessagesReseau.ecrire("action", {"n": n[0], "f": f, "o": cible, "a": arg}), true)
		await tour.call(func() -> bool: return tom.recus.any(func(m: Dictionary) -> bool: return m.get("m") == "reponse" and m.n == n[0]))
		var rep := tom.recus.filter(func(m: Dictionary) -> bool: return m.get("m") == "reponse")
		return str(rep[-1].r) if not rep.is_empty() else "rien"
	var ici := func(p: Vector3) -> void:
		n.append(0)
		tom.t.envoyer(1, MessagesReseau.ecrire("pos", _pos({"t": n.size() * 1000, "x": p.x, "z": p.z})), true)
		await tour.call(func() -> bool: return not s.presence.etat.is_empty() and absf(s.presence.etat.x - p.x) < 0.1)
	var argent := Partie.argent
	var stock := JSON.stringify(a.stock.ecrire())
	# des résultats au lieu de demandes : refusés d'office
	for m: Array in [["paie", {"id": "x", "x": 5000.0, "motif": "à moi"}], ["garage", {"rep": 100.0, "zone": "garage1", "emploi": {}, "mains": [], "outils": {}, "xp": {}, "stock": {"huile": 99}}], ["heure", {"j": 99, "mn": 5.0}],
			["ordre", {"o": {"id": o.id}, "g": {}, "s": {}}], ["note", {"txt": "piège", "genre": "bien"}]]:
		tom.t.envoyer(1, MessagesReseau.ecrire(m[0], m[1]), true)
	await ici.call(Vector3(200, 0, 200))
	r.pas_de_resultats = Partie.argent == argent and Partie.jour == 1 and JSON.stringify(a.stock.ecrire()) == stock and s.a_deux()
	# une expérience absurde est bornée, une seule fois ; rien d'inconnu n'entre
	tom.t.envoyer(1, MessagesReseau.ecrire("capacites", {"xp": {"moteur": 1e30, "electricite": 900.0, "vol": 5.0}, "outils": {"cle_dyn": 1.0, "canon": 1.0}, "faits": ["huile", "lingot", 3.0]}), true)
	await tour.call(func() -> bool: return not s.atelier.xp_ami.is_empty())
	r.bornee = s.atelier.xp_ami.moteur == AtelierADeux.XP_MAX and not s.atelier.xp_ami.has("vol") and not s.atelier.mains.outils.has("canon") and s.atelier.faits_ami == {"huile": 1}
	# de l'autre bout de la ville
	r.loin = await action.call("capot", o.id, "1") == "Approchez-vous." and await action.call("prendre", "garage1", "huile") == "Approchez-vous." and int(o.st.capot) == 0
	await ici.call(_a_cote(o))
	r.inconnus = await action.call("donner", o.id) == "Demande inconnue." and await action.call("demonter", o.id, "couronne") == "Pièce inconnue." \
		and await action.call("monter", "personne", "batterie") == "Cette voiture n'est plus là." and await action.call("roues", o.id, "zz1") == "Demande inconnue."
	r.outil = "démontez" in (await action.call("monter", o.id, "batterie")).to_lower()
	r.pas_finie = "Impossible" in await action.call("rendre", o.id) or o.etat == "travail"
	# un point qui n'est pas un geste de l'invité (acheter un bien, ordinateur…)
	tom.recus.clear()
	tom.t.envoyer(1, MessagesReseau.ecrire("geste", {"n": n[0] + 1, "nom": "police:commissariat", "vu": ""}), true)
	await tour.call(func() -> bool: return tom.recus.any(func(m: Dictionary) -> bool: return m.get("m") == "reponse"))
	r.reserve = not Interface.bloque_le_jeu()
	# la même demande renvoyée deux fois (même numéro)
	await ici.call(a.garages["garage1"].etagere.global_position + Vector3(0.8, 0, 0))
	n[0] += 1
	r.prise = await action.call("prendre", "garage1", "huile") == ""
	for i in 3:
		tom.t.envoyer(1, MessagesReseau.ecrire("action", {"n": n[0], "f": "prendre", "o": "garage1", "a": "huile"}), true)
	await action.call("inspecter", "personne")
	r.une_seule = s.atelier.mains.nombre("neuve", "huile") == 1
	# l'inventaire de l'invité a la même limite que le nôtre
	for i in 20:
		await action.call("prendre", "garage1", "huile")
	r.limite = s.atelier.mains.objets.size() <= ReglesAtelier.INV_MAX
	tom.fermer()
	await _jusqua(func() -> bool: return not s.a_deux())
	r.tout_revenu = JSON.stringify(a.stock.ecrire()) == stock and Partie.argent == argent
	return _bilan(r)


func _test_aide() -> Array:
	var r := {}
	var b := Partenaire.new()
	var a := jeu.atelier
	var ma := MaVoiture.de(jeu)
	ma.regler({"huile": 10.0})
	ma.ranger("outil", "cric")
	for p: String in ["huile", "filtre_huile", "batterie"]:
		ma.ranger("piece", p)
	jeu.voiture.placer(Vector3(-60, 0, 1.9), PI * 0.5)
	jeu.descendre()
	r.uni = await _debut(b)
	var argent := Partie.argent
	r.sa_voiture = await _jusqua(func() -> bool: return _s().presence.voiture != null, 8.0)      # elle compte aussi
	var voitures := jeu.voitures.size()
	r.travail = ma.travailler("vidange") == ""
	var o := ma.travail()
	var id: String = o.id
	r.vu = not (await _vu(b, func(x: Dictionary) -> bool: return x.ordres.has(id) and x.ordres[id].etat == "travail" and absf(x.ordres[id].x + 60.0) < 0.3)).is_empty()
	await _pied(b, _a_cote(o) + Vector3(0, 0, 1.2))
	# il lève sur les chandelles de l'hôte, prend le bac, dévisse : les pièces et les outils sont ceux de l'hôte
	await b.dire("agir", ["pont", id, ""])
	r.leve = await _jusqua(func() -> bool: return a.leve(o), 25.0) and not (await _vu(b, func(x: Dictionary) -> bool: return x.ordres[id].pont > 0.3, 25.0)).is_empty()
	for etape: Array in [["bac_prendre", "bac", "main"], ["bac_poser", "bac", "pose"], ["bouchon", "bouchon", "retire"]]:
		await b.dire("point", ["vidange:%s:%s" % [id, etape[0]], "fait"])
		r[etape[0]] = await _jusqua(func() -> bool: return a.gestes_de(o).ecrire()[etape[1]] == etape[2], 8.0)
		await _vu(b, func(x: Dictionary) -> bool: return x.ordres[id].gestes[0][etape[1]] == etape[2])
	# un refus parle des chandelles, comme pour l'hôte, pas d'un pont qui n'est pas là
	var essai := Interactif.creer("vidange:%s:essai" % id, jeu.voiture, "Essai", func() -> void: pass)
	essai.raison = func() -> String: return "Levez d'abord le pont."
	jeu.interactions.ajouter(essai)
	var dit := str(_s().atelier._point(essai.nom))
	r.mots_de_la_rue = dit == jeu.interactions.raison_dite(essai) and not "pont" in dit and "chandelles" in dit
	jeu.interactions.retirer_par_nom(essai.nom)
	r.fournitures = a.gestes_de(o).ecrire().fournitures and _s().atelier.mains.objets.is_empty()
	# il essaie de la « rendre » : refusé, rien n'est payé ni compté
	await b.dire("agir", ["rendre", id, ""])
	await _images(60)
	r.pas_rendue = o in a.ordres and Partie.argent == argent and int(a.stats.rendues) == 0
	# l'hôte finit seul : le travail disparaît des deux côtés, la voiture reste
	ma.arreter_travail()
	r.finie = not (await _vu(b, func(x: Dictionary) -> bool: return x.ordres.is_empty())).is_empty()
	r.voiture_reste = jeu.voitures.size() == voitures
	# une batterie, par les boutons : posée par l'invité, avec la pièce du coffre de l'hôte
	a.gestes_detailles = false
	ma.regler({"batt": 5.0})
	ma.travailler("batterie")
	o = ma.travail()
	id = o.id
	await _vu(b, func(x: Dictionary) -> bool: return x.ordres.has(id))
	await b.dire("agir", ["capot", id, ""])
	await _jusqua(func() -> bool: return int(o.st.capot) == 1, 8.0)
	await b.dire("agir", ["demonter", id, "batterie"])
	await _jusqua(func() -> bool: return o.rem.has("batterie"), 8.0)
	await b.dire("agir", ["monter", id, "batterie"])
	r.batterie = await _jusqua(func() -> bool: return float(ma.etat().batt) == 100.0, 8.0) and a.inventaire.nombre("neuve", "batterie") == 0
	r.gratuit = Partie.argent == argent and int(a.stats.rendues) == 0
	# l'invité part au milieu : l'hôte continue
	await b.dire("quitter_a_deux")
	await _jusqua(func() -> bool: return not _s().a_deux())
	r.continue = o in a.ordres and jeu.voiture in jeu.voitures
	r.lui = not (await _vu(b, func(x: Dictionary) -> bool: return not x.invite and x.ordres.is_empty())).is_empty()
	# rentré chez lui, il peut encore réparer sa propre voiture dans la rue
	r.ses_chandelles = await b.dire("chandelles_a_lui")
	b.queue_free()
	return _bilan(r)


func _test_essai(a_coups := 0) -> Array:
	var r := {}
	var b := Partenaire.new()
	var a := jeu.atelier
	r.uni = await _debut(b)
	var y: Dictionary = Catalogues.donnees("travaux").get("symptomes", [{}])[0]
	var o := await _client({"symp": "demar"} if y.is_empty() else {"symp": str(y.get("k", y.get("id", "")))})
	if o.is_empty():
		o = await _client({"tpl": "vidange"})
	a.accepter(o)
	var km := float(o.km)
	var bilans := []
	var ou := []                                # où est la voiture chez l'hôte quand l'essai finit : au bout de la route, pas restée au départ
	var note := func(nom: String, d: Dictionary) -> void:
		if nom == "pannes:essai":
			bilans.append(d)
			ou.append(a.voiture_de(o).position)
	Partie.evenement.connect(note)
	await _vu(b, func(x: Dictionary) -> bool: return x.ordres.has(o.id) and x.ordres[o.id].etat == "travail")
	await _pied(b, _a_cote(o))
	r.part = await b.dire("essayer", [o.id, -20.0, 1.9, PI * 0.5, 300.0])
	r.en_cours = await _jusqua(func() -> bool: return not _s().atelier.essai.ess.is_empty(), 20.0)
	if a_coups > 0:                             # son ordinateur rame en roulant : l'hôte ne doit pas tout refuser ensuite
		await b.dire("ralentir", [a_coups])
	r.fini = await _jusqua(func() -> bool: return bilans.size() == 1, 40.0 if a_coups == 0 else 90.0)
	Partie.evenement.disconnect(note)
	var metres: float = bilans[0].metres if not bilans.is_empty() else 0.0
	r.metres = metres > 200.0 and metres < 420.0
	r.suivie = not ou.is_empty() and ou[0].distance_to(Vector3(292.0, 0.0, 1.9)) < 20.0
	r.compte = int(o.get("essai", 0)) == 1 and float(o.comp.get("diagnostic", 0.0)) >= 5.0 and float(o.km) >= km
	r.pas_de_fenetre = not Interface.bloque_le_jeu()
	r.libre = await _jusqua(func() -> bool: return not a.voiture_de(o).verrouillee, 8.0)
	b.queue_free()
	return [r.values().all(func(x: bool) -> bool: return x), "%s · %d m, indices : %s" % [r, metres, bilans[0].indices if not bilans.is_empty() else []]]


func _test_paie() -> Array:
	var r := {}
	var b := Partenaire.new()
	var a := jeu.atelier
	var s := _s()
	r.uni = await _debut(b)
	a.gestes_detailles = false
	var comptoir: Vector3 = a.garages["garage1"].comptoir.global_position + Vector3(1.0, 0, 0)
	await _pied(b, comptoir)
	var payes := []
	a.travail_rendu.connect(func(j: Dictionary) -> void: payes.append(float(j.pay)))
	var argent := Partie.argent
	# 1. rendue, et la liaison tombe avant que la paie parte : elle attend dans la partie de l'hôte, enregistrée
	var o := await _prete(b)
	s.atelier._faire("rendre", o.id, "")
	s.transport.renvoyer(s._lien)
	s._perdu("coupé par le test")
	r.due = payes.size() == 1 and s.paies.dues.size() == 1 and Partie.argent == argent
	var sauvee: Dictionary = JSON.parse_string(JSON.stringify(Sauvegarde.vers_dictionnaire()))
	r.dans_la_sauvegarde = sauvee.sections.reseau.dues.size() == 1
	var d := await _vu(b, func(x: Dictionary) -> bool: return not x.invite)
	r.pas_encore = not d.is_empty() and d.argent == 777.0
	# il revient : la paie arrive, une fois, écrite tout de suite dans sa partie
	r.revient = await _a_deux(b)
	d = await _vu(b, func(x: Dictionary) -> bool: return absf(x.argent - 777.0 - payes[0]) < 0.01)
	r.touchee = not d.is_empty() and absf(d.disque.partie.argent - 777.0 - payes[0]) < 0.01
	r.effacee = await _jusqua(func() -> bool: return s.paies.dues.is_empty(), 5.0)
	# 2. son reçu s'est perdu : l'hôte renvoie la même paie ; il ne la touche pas deux fois
	s.paies.lire(sauvee.sections.reseau)
	s.atelier._verser()
	r.recu_renvoye = await _jusqua(func() -> bool: return s.paies.dues.is_empty(), 5.0)
	r.pas_doublee = absf((await b.dire("atelier")).argent - 777.0 - payes[0]) < 0.01
	# 2 bis. son disque est plein : il a l'argent à l'écran, mais aucun reçu ne part tant que ce n'est pas écrit
	await b.dire("disque_plein", [true])
	s.paies.devoir(s.joueur_ami, 7.0, "essai")
	payes[0] = float(payes[0]) + 7.0
	s.atelier._verser()
	await _vu(b, func(x: Dictionary) -> bool: return absf(x.argent - 777.0 - payes[0]) < 0.01)
	s.atelier._verser()
	await _images(90)
	r.pas_de_recu = s.paies.dues.size() == 1
	await b.dire("disque_plein", [false])
	s.atelier._verser()
	r.recu_ecrit = await _jusqua(func() -> bool: return s.paies.dues.is_empty(), 5.0)
	d = await b.dire("atelier")
	r.une_fois_ecrite = absf(d.argent - 777.0 - payes[0]) < 0.01 and absf(d.disque.partie.argent - 777.0 - payes[0]) < 0.01
	# 2 ter. il rend une voiture : avec la paie, l'expérience de cette voiture est aussi sur son disque (son jeu peut planter ensuite)
	await _pied(b, comptoir)
	o = await _prete(b)
	await b.dire("agir", ["rendre", o.id, ""])
	await _jusqua(func() -> bool: return payes.size() == 2 and s.paies.dues.is_empty(), 8.0)
	var apprise: Dictionary = (await b.dire("atelier")).disque.sections.atelier.xp
	r.experience_ecrite = s.atelier.xp_ami.electricite > 900.0 and absf(apprise.electricite - s.atelier.xp_ami.electricite) < 0.01
	payes[0] = float(payes[0]) + float(payes.pop_back())
	# 3. il rend une autre voiture et son jeu plante aussitôt : payée sur son disque, ou encore due ; jamais les deux ni aucune
	await _pied(b, comptoir)
	o = await _prete(b)
	await b.dire("agir", ["rendre", o.id, ""])
	await _jusqua(func() -> bool: return payes.size() == 2, 8.0)
	b.tuer()
	await _jusqua(func() -> bool: return not s.a_deux(), 20.0)
	b.queue_free()
	var disque: Dictionary = Sauvegarde.lire_fichier("user://tests_second_joueur.json")
	var sur_disque: float = disque.partie.argent - 777.0 - payes[0]
	var encore_due := not s.paies.dues.is_empty()
	var ecrite := absf(sur_disque - payes[1]) < 0.01
	r.plantage = payes.size() == 2 and (ecrite or (encore_due and absf(sur_disque) < 0.01)) and (not encore_due or not ecrite or disque.sections.reseau.recues.size() == 4)
	r.hote = Partie.argent == argent
	# 4. hôte patron : la facture entre au compte du garage, l'invité a la part d'un mécanicien
	var part := PaiesADeux.part({"pay": 200.0, "mainOeuvre": 100.0}, {"net": true})
	r.patron = is_equal_approx(part, 55.0) and PaiesADeux.part({"pay": 1e9, "mainOeuvre": 0.0}, {"net": false}) == PaiesADeux.MAXIMUM
	return [r.values().all(func(x: bool) -> bool: return x), "%s · paies %s ; après le plantage : écrite %s, encore due %s" % [r, payes, ecrite, encore_due]]
