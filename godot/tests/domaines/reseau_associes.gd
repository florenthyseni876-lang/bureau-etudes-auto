extends SuiteReseau
## Lot 15, garage acheté à deux : parts, propositions, salaires, dividendes, revente ; coupures à chaque temps de l'achat.

const G := "garage5"


func tests() -> Array:
	return [
		["Règles : parts selon les apports, partage au centime, deux salaires, revente", _test_regles],
		["Propositions : l'autre doit accepter ; retirer, refuser, une seule à la fois, une ancienne ne s'accepte plus", _test_propositions],
		["Achat à deux : l'hôte propose, l'invité répond ; puis salaire et dividendes acceptés par l'autre", _test_achat],
		["Achat à deux : l'invité propose ; refus, argent insuffisant, garage déjà vendu : apport rendu", _test_refus],
		["Coupure à chaque temps de l'achat : jamais perdu, jamais payé deux fois, jamais deux garages", _test_coupures],
		["Hôte revenu avant l'achat, nouvelle partie, garage revendu : apport rendu une seule fois, ou pas du tout", _test_avant_achat],
		["Demandes truquées : apport jamais convenu, associé d'un autre, somme changée", _test_triche],
	]


func _car() -> Carriere:
	return jeu.get_meta("carriere") as Carriere


func _societe() -> Dictionary:
	var s := Societe.creer(G, "Essai", 1)
	Associes.fonder(s, "tom", "Tom", 30000.0, 20000.0)
	return s


## Dû à l'associé, tous versements confondus.
func _du(joueur: String) -> float:
	return Societe.r2(_s().paies.a_verser(joueur).reduce(func(a: float, p: Dictionary) -> float: return a + float(p.x), 0.0))


func _test_regles() -> Array:
	var r := {}
	var s := _societe()
	r.parts = s.associe.pct == 40.0 and Associes.partage(s, 1000.01) == ([600.01, 400.0] as Array[float])
	var t := Societe.creer(G, "Essai", 1)
	Associes.fonder(t, "tom", "Tom", 10000.0, 20000.0)
	r.tiers = t.associe.pct == 66.67 and is_equal_approx(Associes.partage(t, 100.0)[0] + Associes.partage(t, 100.0)[1], 100.0)
	# dividendes : bénéfice 10 000 €, impôt 15 %, 8 500 € distribuables, 30 % de prélèvement chacun
	Partie.argent = 0.0
	Societe.op(s, 10000.0, "Factures", "ca")
	r.trop = Societe.dividendes(s, 8500.01) != "" and Partie.argent == 0.0 and _du("tom") == 0.0
	r.dividendes = Societe.dividendes(s, 8500.0) == "" and Partie.argent == 3570.0 and _du("tom") == 2380.0 and float(s.compte) == 1500.0 and float(s.ex.pfu) == 2550.0
	# salaires : 1 000 € brut pour l'hôte, 2 000 € pour l'associé ; le garage paie 45 % de plus, chacun reçoit 22 % de moins
	Societe.op(s, 10000.0, "Apport", "cap")
	Societe.fixer_salaire(s, 1000.0)
	Societe.fixer_salaire(s, 2000.0, "g")
	Societe.jour_suivant(s, 31)
	r.salaires = Partie.argent == 3570.0 + 780.0 and _du("tom") == 2380.0 + 1560.0 and float(s.compte) == 11500.0 - 4350.0
	# pas assez pour les deux : personne n'est payé, on réessaie le lendemain
	s.compte = 100.0
	Societe.jour_suivant(s, 61)
	r.pauvre = float(s.compte) == 100.0 and _du("tom") == 3940.0 and int(s.next) == 61
	# revente : prêt soldé, reste partagé
	s.prets.append({"rest": 5000.0, "per": 100.0})
	var avant := Partie.argent
	Societe.dissoudre(s, 24900.0)
	r.revente = Partie.argent - avant == 12000.0 and _du("tom") == 3940.0 + 8000.0
	# une grosse somme part en plusieurs paies, sans rien perdre
	_s().paies.dues.clear()
	_s().paies.devoir("tom", 250000.55, "Dividendes")
	r.grosse = _s().paies.a_verser("tom").size() == 3 and _du("tom") == 250000.55
	return _bilan(r)


func _test_propositions() -> Array:
	var r := {}
	var s := _societe()
	Societe.op(s, 10000.0, "Factures", "ca")
	var dem := func(k: String, x: float, pour: String, prop: int, par: String) -> String: return Associes.demander(s, {"k": k, "x": x, "pour": pour, "prop": prop}, par, "Léa")
	r.propose = dem.call("sal", 1500.0, "g", 0, "g") == "" and float(s.associe.sal) == 0.0
	r.une_seule = "déjà en attente" in dem.call("div", 100.0, "", 0, "h")
	r.pas_soi_meme = "à l'autre" in dem.call("acc", 0.0, "", s.prop.n, "g") and s.has("prop")
	r.accepte = dem.call("acc", 0.0, "", s.prop.n, "h") == "" and float(s.associe.sal) == 1500.0 and not s.has("prop")
	r.deux_fois = "n'est plus là" in dem.call("acc", 0.0, "", 1, "h")
	dem.call("div", 1000.0, "", 0, "h")
	r.retire = dem.call("ref", 0.0, "", 2, "h") == "" and not s.has("prop")
	dem.call("div", 5000.0, "", 0, "h")
	r.ancienne = "n'est plus là" in dem.call("acc", 0.0, "", 2, "g") and float(s.ex.div) == 0.0
	r.refuse = dem.call("ref", 0.0, "", 3, "g") == "" and float(s.ex.div) == 0.0
	r.impossible = "impossible" in dem.call("div", 99999.0, "", 0, "g") and "impossible" in dem.call("sal", -5.0, "h", 0, "g") and "impossible" in dem.call("sal", 100.0, "x", 0, "g")
	var seul := Societe.creer(G, "Seul", 1)
	r.seul = "un propriétaire" in Associes.demander(seul, {"k": "sal", "x": 1.0, "pour": "h"}, "h", "Léa")
	return _bilan(r)


## Hôte prêt à acheter ce garage.
func _pret(argent: float) -> void:
	var car := _car()
	for k: String in ReglesAtelier.competences():
		jeu.atelier.xp[k] = 5000.0
	jeu.atelier.reputation = 100.0
	car.c.stats.jobs = 500
	Partie.argent = argent


func _invite(b: Partenaire, argent: float) -> bool:
	add_child(b)
	if not await b.lancer():
		return false
	await b.dire("argent", [argent])
	return await _a_deux(b)


func _lu(b: Partenaire, condition: Callable) -> Dictionary:
	var fin := Time.get_ticks_msec() + 10000
	while Time.get_ticks_msec() < fin:
		var d: Variant = await b.dire("associe", ["lire"])
		if d is Dictionary and condition.call(d):
			return d
	return {}


func _test_achat() -> Array:
	var r := {}
	var b := Partenaire.new()
	_pret(20000.0)
	r.conditions = _car().immo.conditions_ok(Immobilier.bien(G))
	r.uni = await _invite(b, 9000.0)
	var c := _s().associes
	r.trop = c.proposer(G, 20001.0) != ""
	r.propose = c.proposer(G, 12000.0) == ""
	r.fenetre = not (await _lu(b, func(d: Dictionary) -> bool: return d.panneau and d.offre.get("lui") == 12000.0)).is_empty()
	await b.dire("associe", ["repondre", G, 8000.0])
	r.achete = await _jusqua(func() -> bool: return _car().immo.a(G), 10.0)
	var s: Dictionary = _car().c.soc.get(G, {})
	r.parts = not s.is_empty() and s.associe.pct == 40.0 and Partie.argent == 8000.0 and float(s.prets[0].x) == 18000.0
	var d := await _lu(b, func(x: Dictionary) -> bool: return x.societes.has(G) and _faits(x) == 1)
	r.paye = not d.is_empty() and d.argent == 1000.0 and d.disque.partie.argent == 1000.0 and d.societes[G].pct == 40.0
	r.pas_deux_fois = "pas à vendre" in _car().immo.acheter_a_deux(G, 5000.0, 5000.0, "x", "X")
	# salaire de l'invité, proposé par lui, accepté par l'hôte dans sa fenêtre
	Societe.op(s, 20000.0, "Factures", "ca")
	await b.dire("associe", ["demander", G, 1000.0, "g"])
	await _jusqua(func() -> bool: return s.has("prop"), 5.0)
	await b.dire("fermer_fenetres")
	Interface.fermer_tout()
	var p := PanneauxCarriere.compte_garage(_car(), G)
	await _images(2)
	r.accepte = p.appuyer("Accepter") and float(s.associe.sal) == 1000.0
	Interface.fermer_tout()
	# dividendes proposés par l'hôte, acceptés par l'invité ; le net arrive chez lui, une fois
	Associes.demander(s, {"k": "div", "x": 1000.0, "pour": ""}, "h", "Léa")
	d = await _lu(b, func(x: Dictionary) -> bool: return x.societes[G].prop.get("par", "") == "h")
	var argent := Partie.argent
	await b.dire("associe", ["acc", G, 0.0, "", d.societes[G].prop.n])
	r.dividendes = await _jusqua(func() -> bool: return Partie.argent == argent + 420.0, 5.0)
	d = await _lu(b, func(x: Dictionary) -> bool: return x.argent == 1280.0)
	r.dividendes_invite = not d.is_empty() and d.disque.partie.argent == 1280.0
	# il part ; son salaire tombe pendant son absence et l'attend
	await b.dire("quitter_a_deux")
	await _jusqua(func() -> bool: return not _s().a_deux())
	Societe.jour_suivant(s, int(s.next))
	r.du = _s().paies.dues.size() == 1
	r.revient = await _a_deux(b)
	d = await _lu(b, func(x: Dictionary) -> bool: return x.argent == 1280.0 + 780.0)
	r.salaire = not d.is_empty()
	# une voiture rendue dans le garage commun : la facture va au compte, pas de paie de 55 % en plus
	_car().travailler_a(G)
	var o := await _prete(b)
	await _pied(b, jeu.atelier.garages[G].comptoir.global_position + Vector3(1.0, 0, 0))
	var solde := float(s.compte)
	argent = Partie.argent
	await b.dire("agir", ["rendre", o.id, ""])
	r.rendue = await _jusqua(func() -> bool: return int(jeu.atelier.stats.rendues) == 1, 8.0)
	await _images(60)
	d = await _lu(b, func(_x: Dictionary) -> bool: return true)
	r.facture_au_compte = float(s.compte) > solde and Partie.argent == argent and d.argent == 2060.0 and _s().paies.dues.is_empty()
	r.enregistre = Sauvegarde.lire_fichier(Sauvegarde.fichier).sections.carriere.soc[G].associe.pct == 40.0
	b.queue_free()
	return _bilan(r)


func _test_refus() -> Array:
	var r := {}
	var b := Partenaire.new()
	_pret(5000.0)
	r.uni = await _invite(b, 9000.0)
	var c := _s().associes
	# l'invité propose, l'hôte refuse
	await b.dire("associe", ["proposer", G, 4000.0])
	r.recue = await _jusqua(func() -> bool: return c._offre.get("lui") == 4000.0 and Interface.panneau_actif() != null, 5.0)
	await _images(3)
	r.sans_risque = jeu.get_viewport().gui_get_focus_owner() is LineEdit      # un appui involontaire n'accepte rien
	(Interface.panneau_actif() as Panneau).appuyer("Refuser")
	r.refusee = not (await _lu(b, func(d: Dictionary) -> bool: return d.offre.is_empty() and d.argent == 9000.0)).is_empty() and not _car().immo.a(G)
	# l'hôte accepte, mais n'a plus l'argent quand l'apport arrive : l'invité retrouve le sien
	await b.dire("associe", ["proposer", G, 4000.0])
	await _jusqua(func() -> bool: return c._offre.get("lui") == 4000.0, 5.0)
	r.repondu = c.repondre(G, 4000.0) == ""
	Partie.argent = 10.0
	await _jusqua(func() -> bool: return not _s().paies.traites.is_empty(), 5.0)
	var d := await _lu(b, func(x: Dictionary) -> bool: return x.engages.is_empty() and x.argent == 9000.0)
	r.rendu = not d.is_empty() and d.disque.partie.argent == 9000.0 and d.disque.sections.reseau.engages.is_empty() and not _car().immo.a(G) and Partie.argent == 10.0
	# apports trop faibles à eux deux
	Partie.argent = 5000.0
	Interface.fermer_tout()
	await b.dire("associe", ["proposer", G, 1000.0])
	await _jusqua(func() -> bool: return c._offre.get("lui") == 1000.0, 5.0)
	c.repondre(G, 1000.0)
	await _jusqua(func() -> bool: return _s().paies.traites.size() == 2, 5.0)
	d = await _lu(b, func(x: Dictionary) -> bool: return x.engages.is_empty() and x.argent == 9000.0)
	r.trop_peu = not d.is_empty() and not _car().immo.a(G) and Partie.argent == 5000.0
	b.queue_free()
	return _bilan(r)


func _test_coupures() -> Array:
	var r := {}
	var b := Partenaire.new()
	_pret(20000.0)
	r.uni = await _invite(b, 9000.0)
	var c := _s().associes
	var couper := func() -> void:
		_s().transport.renvoyer(_s()._lien)
		_s()._perdu("coupé par le test")
	# 1. son apport est mis de côté, l'annonce n'arrive jamais : à son retour l'hôte refuse, il retrouve son argent
	c.proposer(G, 12000.0)
	await _lu(b, func(d: Dictionary) -> bool: return d.offre.get("lui") == 12000.0)
	var coupe := [false]
	var sourd := func(_qui: int, _o: PackedByteArray) -> void: pass
	_s().transport.recu.disconnect(_s()._recu)
	_s().transport.recu.connect(sourd)
	await b.dire("associe", ["repondre", G, 8000.0])
	var d := await _lu(b, func(x: Dictionary) -> bool: return x.engages.size() == 1)
	r.mis_de_cote = not d.is_empty() and d.argent == 1000.0 and d.disque.partie.argent == 1000.0 and d.disque.sections.reseau.engages.size() == 1
	_s().transport.recu.disconnect(sourd)
	couper.call()
	await _lu(b, func(x: Dictionary) -> bool: return x.societes.is_empty())
	await b.attendre(func(x: Dictionary) -> bool: return x.etat == "seul")
	r.revient = await _a_deux(b)
	d = await _lu(b, func(x: Dictionary) -> bool: return x.engages.is_empty() and x.argent == 9000.0)
	r.rendu = not d.is_empty() and not _car().immo.a(G) and Partie.argent == 20000.0
	# 2. l'hôte achète, sa réponse se perd : au retour, même réponse, un seul garage, un seul débit
	c.proposer(G, 12000.0)
	await _lu(b, func(x: Dictionary) -> bool: return x.offre.get("lui") == 12000.0)
	Partie.evenement.connect(func(nom: String, _x: Dictionary) -> void:
		if nom == "carriere:immo" and not coupe[0]:
			coupe[0] = true
			couper.call())
	await b.dire("associe", ["repondre", G, 8000.0])
	r.achete = await _jusqua(func() -> bool: return _car().immo.a(G), 8.0) and coupe[0] and Partie.argent == 8000.0
	await b.attendre(func(x: Dictionary) -> bool: return x.etat == "seul")
	d = await b.dire("associe", ["lire"])
	r.en_attente = d.argent == 1000.0 and d.engages.size() == 1
	# l'hôte ferme et rouvre son jeu entre-temps : tout est dans sa partie
	Sauvegarde.charger()
	r.garde = _car().immo.a(G) and _s().paies.traites.values().count("") == 1
	r.revient2 = await _a_deux(b)
	d = await _lu(b, func(x: Dictionary) -> bool: return x.societes.has(G) and _faits(x) == 1)
	r.confirme = not d.is_empty() and d.argent == 1000.0 and Partie.argent == 8000.0 and _car().c.soc.size() == 1
	# 3. l'invité plante, puis relance son jeu : même partie
	b.tuer()
	await _jusqua(func() -> bool: return not _s().a_deux(), 20.0)
	d = Sauvegarde.lire_fichier("user://tests_second_joueur.json")
	r.apres_plantage = d.partie.argent == 1000.0 and d.sections.reseau.engages.size() == 1 and d.sections.reseau.engages[0].fait
	b.queue_free()
	return _bilan(r)


## Traces d'apports chez l'invité dont le garage est acheté.
func _faits(d: Dictionary) -> int:
	return d.engages.filter(func(e: Dictionary) -> bool: return e.fait).size()


func _acheter_a_deux(b: Partenaire) -> bool:
	_s().associes.proposer(G, 12000.0)
	await _lu(b, func(d: Dictionary) -> bool: return d.offre.get("lui") == 12000.0)
	await b.dire("associe", ["repondre", G, 8000.0])
	var d := await _lu(b, func(x: Dictionary) -> bool: return _faits(x) == 1 and x.societes.has(G))
	return not d.is_empty() and d.argent == 1000.0 and Partie.argent == 8000.0 and _car().immo.a(G)


func _test_avant_achat() -> Array:
	var r := {}
	var b := Partenaire.new()
	_pret(20000.0)
	r.uni = await _invite(b, 9000.0)
	var avant: Dictionary = JSON.parse_string(JSON.stringify(Sauvegarde.vers_dictionnaire()))
	var rendu := func(x: Dictionary) -> bool: return x.engages.is_empty() and x.argent == 9000.0
	var separer := func() -> void:
		await b.dire("quitter_a_deux")
		await _jusqua(func() -> bool: return not _s().a_deux())
	# l'hôte recharge pendant qu'on joue : rendu tout de suite, et écrit
	r.achat = await _acheter_a_deux(b)
	Sauvegarde.appliquer(avant)
	r.plus_de_garage = not _car().immo.a(G)
	var d := await _lu(b, rendu)
	r.rendu = not d.is_empty() and d.disque.partie.argent == 9000.0 and d.disque.sections.reseau.engages.is_empty()
	r.disque_hote = not Sauvegarde.lire_fichier(Sauvegarde.fichier).sections.carriere.soc.has(G)
	# l'hôte recharge alors qu'il est seul ; à la rencontre suivante l'invité est remboursé, une fois
	r.achat2 = await _acheter_a_deux(b)
	await separer.call()
	Sauvegarde.appliquer(avant)
	r.revient2 = await _a_deux(b)
	r.rendu2 = not (await _lu(b, rendu)).is_empty()
	await separer.call()
	r.revient3 = await _a_deux(b)
	await _images(60)
	r.une_fois = (await b.dire("associe", ["lire"])).argent == 9000.0
	# nouvelle partie chez l'hôte : autre identifiant de partie, même jeu
	r.achat3 = await _acheter_a_deux(b)
	await separer.call()
	var ancien := _s().paies.moi
	var neuve := avant.duplicate(true)
	neuve.sections.erase("reseau")
	Sauvegarde.appliquer(neuve)
	r.revient4 = await _a_deux(b) and _s().paies.moi != ancien
	r.rendu3 = not (await _lu(b, rendu)).is_empty()
	# garage revendu : la trace s'efface, chacun a sa part ; recharger ensuite ne rembourse plus rien
	avant = JSON.parse_string(JSON.stringify(Sauvegarde.vers_dictionnaire()))
	r.achat4 = await _acheter_a_deux(b)
	_car().immo.vendre(G)
	d = await _lu(b, func(x: Dictionary) -> bool: return x.engages.is_empty() and x.argent > 1000.0)
	r.revendu = not d.is_empty() and _s().paies.dues.is_empty()
	Sauvegarde.appliquer(avant)
	await _images(120)
	r.pas_rembourse = not d.is_empty() and (await b.dire("associe", ["lire"])).argent == d.argent
	b.queue_free()
	return _bilan(r)


func _test_triche() -> Array:
	var r := {}
	var s := _s()
	_pret(20000.0)
	s.heberger("Léa")
	var tom := Client.new((s.transport as TransportENet).port, {"v": MessagesReseau.VERSION, "nom": "Tom", "code": s.code, "moi": "tom"})
	var tour := func(condition: Callable) -> bool: return await _jusqua(func() -> bool:
		tom.t.avancer()
		return condition.call(), 5.0)
	r.uni = await tour.call(func() -> bool: return s.a_deux())
	var verdict := func(champs: Dictionary) -> String:
		tom.recus.clear()
		tom.t.envoyer(1, MessagesReseau.ecrire("apport", champs), true)
		await tour.call(func() -> bool: return tom.recus.any(func(m: Dictionary) -> bool: return m.get("m") == "apport_fait"))
		var l := tom.recus.filter(func(m: Dictionary) -> bool: return m.get("m") == "apport_fait")
		return str(l[-1].r) if not l.is_empty() else "rien"
	r.jamais_convenu = "plus valable" in await verdict.call({"id": "a", "x": 8000.0, "autre": 12000.0, "garage": G, "renvoi": false})
	# proposé par l'hôte : 12 000 € de sa part, pas plus
	s.associes.proposer(G, 12000.0)
	r.somme_changee = "plus valable" in await verdict.call({"id": "b", "x": 1.0, "autre": 19000.0, "garage": G, "renvoi": false})
	r.autre_garage = "plus valable" in await verdict.call({"id": "c", "x": 8000.0, "autre": 12000.0, "garage": "garage6", "renvoi": false})
	r.rien = Partie.argent == 20000.0 and not _car().immo.a(G)
	# société d'un autre associé : ni vue ni commandée
	var soc := _societe()
	soc.associe.pid = "zoe"
	_car().c.soc[G] = soc
	tom.t.envoyer(1, MessagesReseau.ecrire("associe", {"n": 1, "zone": G, "k": "sal", "x": 5000.0, "pour": "g", "prop": 0}), true)
	tom.t.envoyer(1, MessagesReseau.ecrire("offre", {"garage": "appart", "x": 10.0}), true)
	await tour.call(func() -> bool: return tom.recus.any(func(m: Dictionary) -> bool: return m.get("m") == "note" and "associé" in m.txt))
	r.pas_associe = not soc.has("prop") and not tom.recus.any(func(m: Dictionary) -> bool: return m.get("m") == "societes" and not m.l.is_empty())
	r.logement = Interface.panneau_actif() == null
	# image abîmée chez l'invité
	r.lisible = AssociesADeux.lisible(JSON.parse_string(JSON.stringify(Associes.image(soc, "Léa")))) and not AssociesADeux.lisible({"zid": "x"}) and not AssociesADeux.lisible(3)
	tom.fermer()
	return _bilan(r)
