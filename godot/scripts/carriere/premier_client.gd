class_name PremierClient
extends RefCounted
## Objectif du premier client (js/42 firstJobStep) : il suit l'avancement du travail, du comptoir au comptoir.
## Les étapes sont celles du jeu en 3D : accueillir, prendre les pièces (ou les commander), monter la voiture sur le pont,
## réparer, tout refermer et ramener la voiture dans la cour, rendre.


## {titre, aide, zone, premier} de l'étape en cours ; `premier` : où en est ce premier travail (« reparer » : l'aide « étape suivante » en dit plus).
static func etape(a: Atelier) -> Dictionary:
	var d := _etape(a)
	var o := _voiture(a)
	d.premier = phase(a, o) if o.get("etat", "") == "travail" else str(o.get("etat", "attente"))
	return d


static func _etape(a: Atelier) -> Dictionary:
	var o := _voiture(a)
	var e := Reglages.nom_touche("interagir")
	var zone := str(o.get("zone", a.zone_travail()))
	if o.is_empty():
		return _but("Attendez votre premier client", "Les clients arrivent au garage entre 8 h et 19 h. En attendant : %s pour la carte, %s pour le guide." % [
			Reglages.nom_touche("carte"), Reglages.nom_touche("guide")], zone)
	match str(o.etat):
		"arrivee":
			return _but("Votre premier client arrive", "%s se gare dans la cour : allez au comptoir d'accueil." % o.client, zone)
		"accueil":
			return _but("Accueillez votre premier client", "%s attend au comptoir : visez-le, appuyez sur %s, lisez la demande, puis acceptez le travail." % [o.client, e], zone)
	var p := phase(a, o)
	var l := pieces(a, o)
	match p:
		"rendre":
			return _but("Rendez la voiture au client", "Visez le comptoir, appuyez sur %s, puis « Rendre la voiture »." % e, zone)
		"refermer", "ramener":
			return _but("Refermez tout et ramenez la voiture dans la cour", a.manque(o), zone)
		"commander":
			return _but("Pièce en rupture : commandez-la", "Il manque : %s. Ordinateur du bureau, %s : livraison demain à 9 h. En attendant, avancez le démontage." % [_noms(o, l.commander), e], zone)
		"prendre":
			return _but("Prenez les pièces neuves à l'étagère", "%s : %s." % [e, _noms(o, l.prendre)], zone)
		"monter":
			if a.jeu.mode == "volant" and a.jeu.voiture_conduite == a.voiture_de(o):
				return _but("Montez la voiture sur le pont", "Entrez dans le garage et arrêtez-la sur le marquage jaune, entre les deux bras du pont, puis %s pour descendre." % Reglages.nom_touche("voiture"), zone)
			var mal := PontElevateur.proche(a.voiture_de(o))
			if mal and not mal.conseils(a.voiture_de(o)).is_empty():
				return _but("Replacez la voiture au milieu du pont", "%s pour reprendre le volant, puis %s%s" % [Reglages.nom_touche("voiture"), " et ".join(mal.conseils(a.voiture_de(o))), PlacementPont.suite(a, mal)], zone)
			return _but("Montez la voiture sur le pont", "Elle est garée dehors : suivez l'anneau vert, %s pour prendre le volant, puis entrez dans le garage et arrêtez-la sur le marquage jaune." % Reglages.nom_touche("voiture"), zone)
	if not Diagnostic.trouvee(o):
		return _but("Trouvez la panne", "Le client dit : %s La fiche de travail montre où chercher ; changez ensuite la pièce en cause." % a.demande_dite(o), zone)
	var attente := " En attente de livraison : %s." % _noms(o, l.rupture) if not (l.rupture as Array).is_empty() else ""
	var auto := " · %s : travail automatique" % Reglages.nom_touche("travail_auto") if a.auto_manque(o).is_empty() else ""      # pas avant le niveau 2
	return _but("Réparez la voiture", "Suivez l'étape suivante ➜ et l'anneau vert. %s : guide%s.%s" % [Reglages.nom_touche("guide"), auto, attente], zone)


## Où en est un travail accepté, le même pour l'objectif et pour l'aide « étape suivante » (EtapeSuivante) : commander, prendre, monter
## (sur le pont), reparer, refermer (pont, capot), ramener (dans la cour), rendre.
static func phase(a: Atelier, o: Dictionary) -> String:
	if travail_fait(a, o):
		if a.pret_a_rendre(o) == "":
			return "rendre"
		return "refermer" if not a.blocage(o).is_empty() else "ramener"
	var l := pieces(a, o)
	var a_voir := Diagnostic.a_controler(o)
	if not a_voir.is_empty():       # avant d'aller chercher les pièces : il en faut peut-être d'autres ; aux roues ou dessous, il faut le pont
		var en_bas := a_voir.any(func(id: String) -> bool: return Catalogues.piece(id).zone in ["capot", "cabine"])
		return "reparer" if en_bas or a.pont_de(a.voiture_de(o)) != null else "monter"
	if not (l.commander as Array).is_empty():
		return "commander"
	if not (l.prendre as Array).is_empty():
		return "prendre"
	var v := a.voiture_de(o)
	return "monter" if v and a.pont_de(v) == null else "reparer"


## Pièces de cette voiture seulement (besoins() compte celles de tout le garage) : à prendre à l'étagère, en rupture, à commander.
static func pieces(a: Atelier, o: Dictionary) -> Dictionary:
	var zone := str(o.zone)
	var b := a.besoins(zone)
	var vues := {}
	var utiles := func(id: String) -> bool:       # une seule fois, même si une autre voiture attend la même pièce
		if vues.has(id) or not Diagnostic.a_changer(o, id) or o.done.has(id):
			return false
		vues[id] = true
		return true
	var prendre: Array = (b[0] as Array).filter(utiles)
	vues.clear()
	var rupture: Array = (b[1] as Array).filter(utiles)
	return {"prendre": prendre, "rupture": rupture, "commander": rupture.filter(func(id: String) -> bool: return a.stock.en_commande(zone, id) <= 0)}


static func _but(titre: String, aide: String, zone: String) -> Dictionary:
	return {"titre": titre, "aide": aide, "zone": zone}


## La voiture que suit l'aide « étape suivante », sinon `premiere`.
static func _voiture(a: Atelier) -> Dictionary:
	var e := a.jeu.get_node_or_null("EtapeSuivante") as EtapeSuivante
	var o := a.ordre_par_id(e.suivie) if e and e.suivie != "" and e.active() else {}
	return o if o.get("etat", "") in ["travail", "accueil", "arrivee"] else premiere(a)


## La voiture devant soi (celle des outils), sinon la plus avancée : celle qu'on répare avant celle qui attend au comptoir ou qui arrive.
static func premiere(a: Atelier) -> Dictionary:
	var s := Outillage.de(a.jeu)
	var ici: Dictionary = s._travail.get("ordre", {}) if s else {}
	if ici.get("etat", "") == "travail" and not ici.has("noir") and not ici.has("staff") and not a.a_ami(ici):
		return ici
	var deposees := a.ordres.any(func(o: Dictionary) -> bool: return o.has("depot"))
	var garage := a.garage_ici() if deposees else ""      # deux lieux de travail : d'abord les voitures du garage où l'on est
	for etat: String in ["travail", "accueil", "arrivee"]:
		for o: Dictionary in a.ordres:
			if garage != "" and str(o.zone) != garage and a.ordres.any(func(x: Dictionary) -> bool: return x.get("etat", "") == etat and str(x.zone) == garage and not x.has("staff")):
				continue
			if o.get("etat", "") == etat and not o.has("noir") and not o.has("staff") and not a.depot_loin(o) and not a.a_ami(o):      # à deux : pas la voiture dont l'autre s'occupe
				return o
	return {}


static func travail_fait(a: Atelier, o: Dictionary) -> bool:
	if o.get("symp") is Dictionary and not o.done.has(o.symp.c):
		return false
	if not (o.ordre as Array).all(func(id: String) -> bool: return o.done.has(id) or o.parts[id].has("na")):
		return false
	return a.familles_de(o).all(func(g: GestesTravail) -> bool: return g.manque() == "" and not g.conseil())


## Minute absolue de la première livraison qui apporte une de ces pièces au garage de cette voiture ; -1 si aucune n'est commandée.
static func livraison(a: Atelier, o: Dictionary, ids: Array) -> int:
	var due := -1
	for c: Dictionary in a.stock.commandes(str(o.zone)):
		if ids.any(func(id: String) -> bool: return (c.items as Dictionary).has(id)):
			due = int(c.due) if due < 0 else mini(due, int(c.due))
	return due


static func _noms(o: Dictionary, ids: Array) -> String:
	return ", ".join(ids.map(func(id: String) -> String:
		var n := PiecesAuto.nom(str(o.mdl), id)
		return n.left(1).to_lower() + n.substr(1)))
