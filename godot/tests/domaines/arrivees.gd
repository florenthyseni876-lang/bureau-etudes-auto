extends SuiteTests
## Voitures qui arrivent alors que leurs modèles ne sont pas encore calculés (première demi-minute d'une partie, plus sur un petit
## processeur) : rien n'arrive tout de suite, rien n'est perdu ni compté comme manqué, et la voiture finit par arriver.
## Le client ordinaire et les occasions exposées ont leur test dans « voitures » : ils n'attendent que LEUR modèle.


func tests() -> Array:
	return [
		["Équipe : le client attend que sa voiture soit prête, son tour n'est pas perdu", _test_equipe],
		["Travail au noir : le rendez-vous est tenu, même très en retard", _test_noir],
		["Atelier de préparation : la commande arrive après l'attente", _test_tuning],
		["Panne sur la route, et automobiliste fidèle", _test_panne],
		["Retour sous garantie : gardé jusqu'à ce que la voiture soit prête", _test_garantie],
		["Dépôt de clé : l'heure du client est gardée", _test_depot],
		["Deux clients qui se suivent : chacun sa place, dans la cour, et la voie reste libre", _test_deux_clients],
	]


func _car() -> Carriere:
	return jeu.get_meta("carriere")


## Préchauffage arrêté en route (vrai), ou fini (faux).
func _en_cours(oui: bool) -> void:
	var pre := jeu.get_node("ModuleVoitures/Prechauffage") as PrechauffageVoitures
	pre.set_process(false)
	pre.fini = not oui
	PrechauffageVoitures.attendre = oui


func _ordres() -> int:
	return jeu.atelier.ordres.size()


## Garage à soi avec un mécanicien ; renvoie le salarié.
func _patron() -> Dictionary:
	var car := _car()
	jeu.atelier.arrivees_automatiques = false
	Partie.jour = 2
	Partie.minute = 9.0 * 60.0
	car.c.coin = true
	car.embaucher("patron")
	car.patron.lire({})
	car.c.pat = car.patron.etat
	car.employes.lire({})
	car.c.equipe = car.employes.etat
	var eq := car.employes
	eq.cfg = {"erreurs": 0, "ailleurs": 0.0, "maladie": 0.0}
	Societe.op(car.societe("garage1"), 9000.0, "Apport", "cap")
	(eq.G("garage1").cv as Array).append(ReglesEmployes.cv(eq.rnd, "garage1", "mecanicien", 0.8, "cvx", 2))
	var e := eq.embaucher("garage1", "cvx", 2300)
	for k: String in ReglesEmployes.WORKC:
		e.sk[k] = 6.0
	return e


func _test_equipe() -> Array:
	_patron()
	var eq := _car().employes
	var g := eq.G("garage1")
	g.next = 0.0
	_en_cours(true)
	for i in 30:
		eq._clients("garage1")
	var attend := _ordres() == 0 and float(g.next) == 0.0          # l'heure du prochain client n'a pas avancé
	_en_cours(false)
	eq._clients("garage1")
	var o: Dictionary = jeu.atelier.ordres[0] if _ordres() == 1 else {}
	var la: bool = o.has("staff") and jeu.atelier.voiture_de(o) != null and jeu.atelier.voiture_de(o).modele_id == str(o.mdl)
	return [attend and la, "30 minutes sans modèle : aucun client, tour gardé %s ; ensuite : client et voiture %s" % [attend, la]]


func _test_noir() -> Array:
	var car := _car()
	var no := car.noir
	var a := jeu.atelier
	Partie.jour = 2
	Partie.minute = 10.0 * 60.0
	a.reputation = 20.0
	a.xp = {"entretien": 450.0, "freinage": 200.0, "moteur": 160.0, "liaison": 160.0}
	car.c.stats.paid = 1
	no.n.mat.chandelles = 1
	var r := no.demande({"tpl": "plaq_av", "rdvIn": 30, "prix": 120, "mod": ["Montbel", "28 1.2 essence 82", "citadine", "p208"]})
	var accepte := no.accepter(str(r.id))
	_en_cours(true)
	for m in [31.0, 60.0, 60.0]:          # deux heures après le rendez-vous : d'ordinaire, le client serait reparti fâché
		Partie.minute += m
		no.minute()
	var attend: bool = no.voitures().is_empty() and (no.n.rdv as Array).size() == 1 and a.reputation == 20.0
	_en_cours(false)
	no.minute()
	var la: bool = no.voitures().size() == 1 and a.voiture_de(no.voitures()[0]) != null and a.reputation == 20.0
	return [attend and la, "accepté « %s » ; rendez-vous gardé, réputation intacte : %s ; ensuite sa voiture est dans la cour : %s" % [accepte, attend, la]]


func _test_tuning() -> Array:
	var t: Tuning = jeu.get_node("Tuning") if jeu.has_node("Tuning") else jeu.find_children("*", "Tuning", true, false)[0]
	var c: ClientsTuning = t.clients
	_car().embaucher("prepa")
	jeu.atelier.xp["preparation"] = 5000.0          # au premier niveau, vingt tirages de suite peuvent ne rien donner
	Partie.jour = 2
	Partie.minute = 10.0 * 60.0
	c.hasard = true
	c.prochain = 5.0
	_en_cours(true)
	for i in 30:
		c._chaque_minute()
	var attend := c.commandes.is_empty() and c.prochain == 5.0
	_en_cours(false)
	c._chaque_minute()
	var la: bool = c.commandes.size() == 1 and c._scene.has(c.commandes[0].id) and (c._scene[c.commandes[0].id].voiture as Voiture).modele_id == str(c.commandes[0].mdl)
	c.hasard = false
	return [attend and la, "30 minutes sans modèle : aucune commande, échéance gardée %s ; ensuite la commande et sa voiture : %s" % [attend, la]]


func _test_panne() -> Array:
	var d := Depannage.de(jeu)
	var a := jeu.atelier
	a.arrivees_automatiques = false
	_car().embaucher("meca")
	a.stats.rendues = 5
	Partie.jour = 3
	Partie.minute = 10.0 * 60.0
	d.hasard = true
	d.prochain = 1.0
	d.fideles = [{"nom": "M. Fidèle", "jour": 2}]
	_en_cours(true)
	for i in 30:
		d._chaque_minute()
	var attend: bool = d.actif.is_empty() and d.prochain == 1.0 and d.fideles.size() == 1 and int(d.fideles[0].jour) == 2 and _ordres() == 0
	_en_cours(false)
	for i in 5:
		d._chaque_minute()
	var la: bool = not d.actif.is_empty() and is_instance_valid(d.voiture) and d.voiture.modele_id == str(d.actif.mdl)
	d.hasard = false
	# le fidèle passe une fois sur deux : on lui laisse des matins
	for j in 20:
		if d.fideles.is_empty():
			break
		d.fideles[0].jour = 2
		d._fidele()
	var fidele: bool = d.fideles.is_empty() and _ordres() == 1 and a.ordres[0].client == "M. Fidèle"
	return [attend and la and fidele, "30 minutes sans modèle : pas de panne, tirage et fidèle gardés %s ; ensuite la panne et sa voiture : %s ; le fidèle repasse : %s" % [attend, la, fidele]]


func _test_garantie() -> Array:
	_patron()
	var ge := _car().gestion
	var g := ge.G("garage1")
	(g.gar as Array).append({"n": 1, "qui": "", "due": Partie.jour, "ids": ["huile", "filtre_huile"], "client": "Mme Retour", "plaque": "AB-123-CD", "km": 90000,
		"mdl": "p208", "couleur": 0xe0e0e0, "voiture": "Montbel 28", "etat": "prevu"})
	_en_cours(true)
	for i in 6:
		ge.retours()
	var attend: bool = _ordres() == 0 and (g.gar as Array).size() == 1 and g.gar[0].etat == "prevu"
	_en_cours(false)
	ge.retours()
	var la: bool = _ordres() == 1 and g.gar[0].etat == "encours" and jeu.atelier.ordres[0].client == "Mme Retour" and jeu.atelier.voiture_de(jeu.atelier.ordres[0]).modele_id == "p208"
	return [attend and la, "retour gardé, ni oublié ni abandonné : %s ; ensuite Mme Retour et sa voiture : %s" % [attend, la]]


func _test_depot() -> Array:
	_patron()
	var car := _car()
	var de: Depots = car.depots
	car.embaucher("ventoux")          # on dépose sa clé quand le patron travaille ailleurs
	for k: String in ReglesAtelier.competences():
		jeu.atelier.xp[k] = 900.0
	var ouvert := de.ouvert("garage1")
	de._g("garage1").jour = Partie.jour
	de._g("garage1").heures = [500, 510]
	_en_cours(true)
	var passe := false
	for i in 10:
		passe = passe or de.passer("garage1")
	var attend: bool = not passe and (de._g("garage1").heures as Array).size() == 2 and _ordres() == 0
	_en_cours(false)
	de.passer("garage1")
	var la: bool = _ordres() == 1 and (de._g("garage1").heures as Array).size() == 1 and jeu.atelier.voiture_de(jeu.atelier.ordres[0]) != null
	return [ouvert and attend and la, "dépôts ouverts : %s ; heures gardées : %s ; ensuite la voiture déposée : %s" % [ouvert, attend, la]]


func _test_deux_clients() -> Array:
	var a := jeu.atelier
	var bilan := []
	var bon := true
	for zone: String in ["garage1", "garage2", "garage3", "garage4"]:
		var g := a.garages.get(zone) as GarageAtelier
		if g == null or g.places.size() < 2:
			continue
		jeu.descendre()
		jeu.pieton.placer(g.comptoir.global_position, 0.0)
		jeu.voiture.placer(Vector3(0.0, 0, 300.0), 0.0)
		await _images(5)
		var o1 := a.faire_venir_client(false, {"tpl": "vidange", "mdl": "golf7"}, zone)
		await _images(60)
		var o2 := a.faire_venir_client(false, {"tpl": "vidange", "mdl": "golf7"}, zone)
		var i := 0
		while (o1.etat == "arrivee" or o2.etat == "arrivee") and i < 60 * 45:
			await _images(10)
			i += 10
		var p1 := a.voiture_de(o1).global_position
		var p2 := a.voiture_de(o2).global_position
		var ok: bool = g.dans_la_cour(p1) and g.dans_la_cour(p2) and p1.distance_to(p2) > 2.0 and i < 60 * 30
		bon = bon and ok
		bilan.append("%s : %.1f m d'écart, garées en %d s%s" % [zone, p1.distance_to(p2), i / 60, "" if ok else " (FAUX) %s %s" % [p1, p2]])
	return [bon and bilan.size() >= 1, " ; ".join(bilan)]
