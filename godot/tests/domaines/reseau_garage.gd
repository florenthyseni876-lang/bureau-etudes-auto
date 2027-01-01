extends SuiteReseau
## Lot 15, le garage à deux (suite de reseau_atelier.gd) : commandes, voitures déposées, comptes, travail automatique, équipe.


func tests() -> Array:
	return [
		["À deux : l'hôte patron commande en express, le compte de son garage paie, l'invité ne paie rien", _test_express],
		["À deux : l'invité commande une pièce, l'employeur paie, une demande répétée ou coupée ne commande qu'une fois", _test_commande_invite],
		["À deux : l'invité consulte les comptes du garage de l'hôte, à l'ordinateur ; copie exacte, en lecture seule, son travail à son nom", _test_suivi],
		["À deux : travail automatique de l'invité, gestes faits par l'hôte ; voiture payée une fois à l'invité, expérience divisée par deux", _test_auto_invite],
		["À deux : travail automatique sur la même voiture, l'hôte la reprend ; l'invité part en plein travail, l'hôte finit", _test_auto_partage],
		["À deux : une voiture déposée au garage de l'hôte, employé ailleurs : l'invité prend la clé, la répare, la rend ; facture au garage, sa part à lui", _test_depot],
		["À deux : le salarié de l'hôte répare et rend une voiture à l'horloge du jeu, sans un geste ; l'équipe de l'invité, chez lui, ne bouge pas", _test_equipe],
	]


func _test_express() -> Array:
	var r := {}
	var b := Partenaire.new()
	var a := jeu.atelier
	var car := jeu.get_meta("carriere") as Carriere
	r.uni = await _debut(b)
	car.c.coin = true
	car.embaucher("patron")
	var s := car.societe("garage1")
	s.compte = 1000.0
	a.gestes_detailles = false
	a.stock.cmd.clear()
	Partie.minute = 600.0
	while a.stock.qte("garage1", "batterie") > 0:
		a.stock.prendre("garage1", "batterie")
	var o := await _client({"travaux": ["batterie"], "nom": "Batterie", "rend": false})
	r.arrivee = not (await _vu(b, func(x: Dictionary) -> bool: return x.ordres.has(o.id) and x.argent == 777.0)).is_empty()
	var argent := Partie.argent
	var dit := a.travail_auto(o)
	var cmd := a.stock.commandes("garage1")
	r.express = cmd.size() == 1 and cmd[0].mode == "express" and "en express (%s de port)" % Partie.euros(18.0) in dit
	var cout := StockAtelier.prix_web("batterie") + 18.0
	r.compte = absf(1000.0 - float(s.compte) - cout) < 0.01 and Partie.argent == argent
	r.vue = not (await _vu(b, func(x: Dictionary) -> bool: return x.ordres.has(o.id) and x.ordres[o.id].etat == "travail")).is_empty()
	# livrée une heure et demie plus tard : l'invité la voit à l'étagère et n'a rien payé
	Partie.minute = 700.0
	r.livree = await _jusqua(func() -> bool: return a.stock.qte("garage1", "batterie") == 1)
	var d := await _vu(b, func(x: Dictionary) -> bool: return int((x.stock as Dictionary).get("batterie", 0)) == 1)
	r.invite = not d.is_empty() and d.argent == 777.0 and absf(1000.0 - float(s.compte) - cout) < 0.01
	b.queue_free()
	return [r.values().all(func(x: bool) -> bool: return x), "%s · %s" % [r, dit]]


func _test_commande_invite() -> Array:
	var r := {}
	var b := Partenaire.new()
	var a := jeu.atelier
	r.uni = await _debut(b)
	Partie.minute = 600.0
	a.stock.cmd.clear()
	while a.stock.qte("garage1", "batterie") > 0:
		a.stock.prendre("garage1", "batterie")
	var argent := Partie.argent
	var dits := func(texte: String) -> bool:
		return not (await _vu(b, func(x: Dictionary) -> bool: return (x.dits as Array).any(func(t: String) -> bool: return texte in t), 6.0)).is_empty()
	await _pied(b, Vector3(200, 0, 200))
	await b.dire("agir", ["commander", "garage1", "{\"batterie\": 1}"])
	r.trop_loin = await dits.call("Approchez-vous") and a.stock.cmd.is_empty()
	await _pied(b, a.garages["garage1"].ordinateur.global_position + Vector3(0.8, 0, 0))
	r.ordinateur = await b.dire("agir", ["commander", "garage1", ""]) == true
	await b.dire("agir", ["commander", "garage1", "{\"batterie\": 2}"])
	r.commandee = await _jusqua(func() -> bool: return a.stock.cmd.size() == 1)
	var c: Dictionary = a.stock.cmd[0] if not a.stock.cmd.is_empty() else {}
	r.employeur = c.get("payer") == "emp" and c.get("cout") == 0.0 and c.get("mode") == "next" and c.get("items") == {"batterie": 2} and Partie.argent == argent
	r.annoncee = await _jusqua(func() -> bool: return Interface.notifications_visibles().any(func(t: String) -> bool: return t.begins_with("Tom a commandé")), 12.0)
	r.vue = not (await _vu(b, func(x: Dictionary) -> bool: return x.cmd.size() == 1 and x.cmd[0].items == {"batterie": 2.0} and x.argent == 777.0)).is_empty()
	# la même demande deux fois sur le fil, puis des paniers truqués
	var brut := func(n: int, panier: String, fois := 1) -> void:
		await b.dire("brut", [JSON.stringify({"m": "action", "n": n, "f": "commander", "o": "garage1", "a": panier}), fois])
		await get_tree().create_timer(0.4).timeout
	await brut.call(500, "{\"plaq_av\": 1}", 3)
	r.repetee = await _jusqua(func() -> bool: return a.stock.cmd.size() == 2, 6.0) and a.stock.cmd.size() == 2
	var l := ["{\"batterie\": 1e9}", "{\"batterie\": -3}", "{\"batterie\": 1.5}", "{\"lingot\": 1}", "[1]", "pas du json", "{}"]
	for i in l.size():
		await brut.call(501 + i, l[i])
	r.truquees = a.stock.cmd.size() == 2 and _s().a_deux() and Partie.argent == argent
	# le compte d'un garage à soi : l'invité n'y touche pas, même en truquant son message
	var car := jeu.get_meta("carriere") as Carriere
	car.c.coin = true
	car.embaucher("patron")
	car.societe("garage1").compte = 5000.0
	await b.dire("effacer_messages")          # les refus des sept paniers truqués, en trois secondes, feraient attendre celui-ci
	await brut.call(590, "{\"batterie\": 1}")
	r.compte = a.payeur("garage1") == "biz" and a.stock.cmd.size() == 2 and float(car.societe("garage1").compte) == 5000.0 and await dits.call("Le compte du garage paie")
	car.embaucher("meca")
	# coupé net juste après avoir commandé : une commande au plus, livrée une fois ; à son retour, il la voit
	b.dire("brut", [JSON.stringify({"m": "action", "n": 600, "f": "commander", "o": "garage1", "a": "{\"batterie\": 1}"}), 1])
	await _jusqua(func() -> bool: return a.stock.cmd.size() == 3, 6.0)
	b.tuer()
	r.coupe = await _jusqua(func() -> bool: return _s().etat == "attente", 20.0) and a.stock.cmd.size() == 3
	b.queue_free()
	Partie.jour += 1
	Partie.minute = 545.0
	r.livree = await _jusqua(func() -> bool: return a.stock.cmd.is_empty(), 6.0) and a.stock.qte("garage1", "batterie") == 3 and Partie.argent == argent
	return _bilan(r)


func _test_suivi() -> Array:
	var r := {}
	var b := Partenaire.new()
	var a := jeu.atelier
	var car := jeu.get_meta("carriere") as Carriere
	r.uni = await _debut(b)
	car.c.coin = true
	car.embaucher("patron")
	car.employes.G("garage1").cv.append(ReglesEmployes.cv(car.employes.rnd, "garage1", "mecanicien", 0.5, "cvs", Partie.jour))
	car.employes.embaucher("garage1", "cvs", 2100.0)
	var ge := car.gestion
	# une voiture rendue par l'invité, deux cents par l'hôte : un vrai registre, bien plus long qu'un message
	var su := {"ot0": 0.0, "fin": 60.0, "travail": 60.0, "achat": 40.0, "besoin": [], "retard": 0.0}
	var job := {"zone": "garage1", "suivi": su, "travaux": ["plaq_av"], "facture": 200.0, "pay": 150.0, "avance": 40.0, "id": "j", "client": "Mme Essai", "voiture": "Pasco Volta", "plaque": "AB-123-CD", "km": 80000, "pieces": 90.0,
		"mainOeuvre": 110.0, "note": 5}
	ge.garantie_active = false
	for i in 200:
		car.patron.rendue(job.merged({"id": "h%d" % i, "client": "Mme Essai %d" % i}, true))
	var o := await _client({"travaux": ["batterie"], "nom": "Batterie", "rend": false})
	a.stock.ajouter("garage1", "batterie", 1)
	await _vu(b, func(x: Dictionary) -> bool: return x.ordres.has(o.id))
	await _pied(b, _a_cote(o))
	await b.dire("agir", ["auto", o.id, "1"])
	var compte := "p:" + _s().joueur_ami
	r.a_son_nom = await _jusqua(func() -> bool: return (ge.G("garage1").reg as Array).any(func(x: Dictionary) -> bool: return x.qui == compte), 40.0) and ge.nom_de("garage1", compte) == "Tom" and ge.nom_de("garage1", Gestion.MOI) == "Vous"
	var avant := JSON.stringify(car.patron.etat.gest)
	# trop loin, puis à l'ordinateur
	await _pied(b, Vector3(200, 0, 200))
	await b.dire("agir", ["suivi", "garage1", ""])
	await _images(60)
	r.trop_loin = (await b.dire("agir", ["suivi", "garage1", "lire"])) == {}
	await _pied(b, a.garages["garage1"].ordinateur.global_position + Vector3(0.8, 0, 0))
	await b.dire("agir", ["suivi", "garage1", ""])
	r.ouvert = not (await _vu(b, func(x: Dictionary) -> bool: return x.panneau)).is_empty()
	var l := []
	for i in 3:
		await b.dire("agir", ["suivi", "garage1", str(i)])
		await _images(30)
		var x: Variant = await b.dire("agir", ["suivi", "garage1", "lire"])
		l.append(x if x is Dictionary and x.has("textes") else {"textes": "", "boutons": ["?"]})
	var bord := ge.bord("garage1", "sem")
	r.bord = Gestion.eu(bord.joueur.ca) in l[0].textes and "Les joueurs" in l[0].textes
	r.registre = "Mme Essai 199" in l[1].textes
	r.personnes = _s().prenom in l[2].textes and str(car.employes.staff("garage1")[0].nom) in l[2].textes
	r.lecture = l.all(func(x: Dictionary) -> bool: return not "Bureau" in x.boutons) and JSON.stringify(car.patron.etat.gest) == avant
	await b.dire("fermer_fenetres")
	# un garage que l'hôte n'a pas
	await _pied(b, a.garages["garage3"].ordinateur.global_position + Vector3(0.8, 0, 0))
	await b.dire("agir", ["suivi", "garage3", ""])
	r.pas_a_lui = not (await _vu(b, func(x: Dictionary) -> bool: return (x.dits as Array).any(func(t: String) -> bool: return "Ce garage n'est pas à" in t))).is_empty()
	# des octets quelconques ne passent pas
	var g := Gestion.new(car)
	r.illisible = not ["", "%%%", "AAAA", Marshalls.raw_to_base64("[1]".to_utf8_buffer().compress(FileAccess.COMPRESSION_GZIP))].any(func(t: String) -> bool: return g.importer(t)) and g.copie.is_empty()
	ge.garantie_active = true
	b.queue_free()
	return _bilan(r)


## La voiture n'est pas sur un pont, l'invité est loin : il lance le travail automatique, l'hôte prépare et joue chaque geste.
func _test_auto_invite() -> Array:
	var r := {}
	var b := Partenaire.new()
	var a := jeu.atelier
	r.uni = await _debut(b)
	a.stock.ajouter("garage1", "batterie", 2)
	var o := await _client({"travaux": ["batterie"], "nom": "Batterie", "rend": false})
	await _vu(b, func(x: Dictionary) -> bool: return x.ordres.has(o.id))
	await _pied(b, _a_cote(o))
	var stock := a.stock.qte("garage1", "batterie")
	var argent := Partie.argent
	var xp_hote := JSON.stringify(a.xp)
	var rendues := []
	a.travail_rendu.connect(func(j: Dictionary) -> void: rendues.append(j))
	r.lance = await b.dire("agir", ["continu", "", ""]) == ""
	r.rendue = await _jusqua(func() -> bool: return rendues.size() == 1, 60.0)
	var paye: float = rendues[0].pay if not rendues.is_empty() else 0.0
	r.payee = not (await _vu(b, func(x: Dictionary) -> bool: return absf(x.argent - 777.0 - paye) < 0.01)).is_empty() and paye > 0.0
	r.ferraille = Partie.argent > argent and Partie.argent < argent + 20.0      # l'ancienne batterie, comme à l'établi : à l'hôte
	argent = Partie.argent
	r.stock = a.stock.qte("garage1", "batterie") == stock - 1 and a.inventaire.objets.is_empty() and JSON.stringify(a.xp) == xp_hote
	r.moitie = int(o.get("auto", 0)) == 1
	var bilan: Dictionary = (await _vu(b, func(x: Dictionary) -> bool: return x.auto.rendues == 1.0)).get("auto", {})
	r.compte = not bilan.is_empty()
	r.gestes = int(bilan.get("gestes", 0)) >= 3
	r.gain = absf(float(bilan.get("gain", 0.0)) - paye) < 0.01 and float(bilan.get("points", 0.0)) > 0.0
	r.continue_ = bool(bilan.get("en_cours", false))
	await b.dire("agir", ["auto_arret", "", ""])
	var a_l_arret := func() -> bool: return not (await _vu(b, func(x: Dictionary) -> bool: return not x.auto.en_cours)).is_empty()
	r.arrete = await a_l_arret.call()
	# pas la pièce : l'employeur la commande une fois, la voiture attend, personne ne paie
	while a.stock.qte("garage1", "batterie") > 0:
		a.stock.prendre("garage1", "batterie")
	a.stock.cmd.clear()
	var o2 := await _client({"travaux": ["batterie"], "nom": "Batterie", "rend": false})
	await _vu(b, func(x: Dictionary) -> bool: return x.ordres.has(o2.id))
	for i in 2:
		await b.dire("agir", ["auto", o2.id, "1"])
		await a_l_arret.call()
	r.commandee = a.stock.cmd.size() == 1 and a.stock.cmd[0].payer == "emp" and float(o2.get("attendLivraison", 0.0)) > a.t_abs() and Partie.argent == argent
	var refus := await _refus(b, r)
	b.queue_free()
	return [r.values().all(func(x: bool) -> bool: return x), "%s · %s · payé %s%s" % [r, bilan, Partie.euros(paye), refus]]


func _test_auto_partage() -> Array:
	var r := {}
	var b := Partenaire.new()
	var a := jeu.atelier
	r.uni = await _debut(b)
	a.stock.ajouter("garage1", "plaq_av", 2)
	var argent := Partie.argent
	var rendues := []
	a.travail_rendu.connect(func(j: Dictionary) -> void: rendues.append(j))
	var gestes := func(n: int) -> bool: return not (await _vu(b, func(x: Dictionary) -> bool: return x.auto.en_cours and x.auto.gestes >= n, 30.0)).is_empty()
	# la voiture de l'hôte : refusée
	var o := await _voiture_sur_pont({"travaux": ["plaq_av"], "nom": "Plaquettes", "rend": false})
	a.prendre_en_charge(o)
	await _vu(b, func(x: Dictionary) -> bool: return x.ordres.has(o.id) and x.ordres[o.id].etat == "travail")
	await _images(40)
	r.refusee = "s'occupe de cette voiture" in str(await b.dire("agir", ["auto", o.id, "1"]))
	# l'invité la prend, son mécanicien s'y met, l'hôte la reprend : l'invité s'arrête, rien n'est rendu ni payé
	await _pied(b, _a_cote(o))
	await b.dire("agir", ["reclamer", o.id, ""])
	await _jusqua(func() -> bool: return o.get("resp") == "g")
	await _images(40)
	await b.dire("agir", ["auto", o.id, "1"])
	r.commence = await gestes.call(3)
	a.prendre_en_charge(o, true)
	r.s_arrete = not (await _vu(b, func(x: Dictionary) -> bool: return not x.auto.en_cours)).is_empty() and rendues.is_empty() and o.etat == "travail"
	# de nouveau à l'invité, coupé net en plein travail : l'hôte garde la voiture, retrouve les pièces, finit et touche la paie, une fois
	await b.dire("agir", ["reclamer", o.id, ""])
	await _jusqua(func() -> bool: return o.get("resp") == "g")
	await _images(40)
	await b.dire("agir", ["auto", o.id, "1"])
	r.reprend = await gestes.call(2)
	b.tuer()
	r.coupe = await _jusqua(func() -> bool: return _s().etat == "attente", 20.0)
	b.queue_free()
	r.reste = a.ordres.has(o) and o.etat == "travail" and not o.has("resp") and rendues.is_empty() and Partie.argent == argent and _s().paies.dues.is_empty()
	var dit := a.travail_auto(o, true)
	r.finie = dit == "" and rendues.size() == 1 and Partie.argent > argent and _s().paies.dues.is_empty()
	return [r.values().all(func(x: bool) -> bool: return x), "%s · %s" % [r, dit]]


## L'hôte travaille chez Ventoux et reçoit une voiture à son garage : son ami s'en occupe seul, du comptoir au comptoir.
func _test_depot() -> Array:
	var r := {}
	var b := Partenaire.new()
	var a := jeu.atelier
	var car := jeu.get_meta("carriere") as Carriere
	r.uni = await _debut(b)
	car.c.coin = true
	car.embaucher("ventoux")
	var s := car.societe("garage1")
	s.compte = 1000.0
	a.gestes_detailles = false
	jeu.descendre()
	jeu.pieton.placer(Vector3(300, 0, 300), 0.0)
	await _modele_pret("p208")
	var o := a.deposer("garage1", {"travaux": ["batterie"], "nom": "Batterie", "mdl": "p208"})
	a.stock.ajouter("garage1", "batterie", 1)
	var d := await _vu(b, func(x: Dictionary) -> bool: return x.ordres.has(o.id) and x.zone == "garage2")
	r.vue = not d.is_empty() and d.ordres[o.id].etat == "depot"
	await _pied(b, a.garages["garage1"].comptoir.global_position + Vector3(1.0, 0, 0))
	r.cle = "Prendre la clé" in (await b.dire("boutons", ["comptoir", o.id]))
	await b.dire("agir", ["accepter", o.id, ""])
	r.acceptee = await _jusqua(func() -> bool: return o.etat == "travail")
	var stock := a.stock.qte("garage1", "batterie")
	await _pied(b, a.garages["garage1"].etagere.global_position + Vector3(0.8, 0, 0))
	await b.dire("agir", ["prendre", "garage1", "batterie"])
	r.prise = await _jusqua(func() -> bool: return a.stock.qte("garage1", "batterie") == stock - 1)
	await _pied(b, _a_cote(o))
	await b.dire("agir", ["capot", o.id, ""])
	await _jusqua(func() -> bool: return int(o.st.capot) == 1)
	await b.dire("agir", ["demonter", o.id, "batterie"])
	await _jusqua(func() -> bool: return o.rem.has("batterie"))
	await b.dire("agir", ["monter", o.id, "batterie"])
	r.montee = await _jusqua(func() -> bool: return o.done.has("batterie"))
	await b.dire("agir", ["capot", o.id, ""])
	await _jusqua(func() -> bool: return int(o.st.capot) == 0)
	var argent := Partie.argent
	var compte := float(s.compte)
	var rendues := []
	a.travail_rendu.connect(func(j: Dictionary) -> void: rendues.append(j))
	await b.dire("agir", ["rendre", o.id, ""])
	r.rendue = await _jusqua(func() -> bool: return rendues.size() == 1)
	var facture: float = rendues[0].pay if not rendues.is_empty() else 0.0
	var part := PaiesADeux.part(rendues[0], car.patron_de("garage1")) if not rendues.is_empty() else 0.0
	r.payee = part > 0.0 and not (await _vu(b, func(x: Dictionary) -> bool: return absf(x.argent - 777.0 - part) < 0.01)).is_empty()
	r.compte = facture > 0.0 and absf(float(s.compte) - compte - facture + part) < 0.01
	r.hote = Partie.argent == argent and car.c.emp == "ventoux"
	var refus := await _refus(b, r)
	b.queue_free()
	return [r.values().all(func(x: bool) -> bool: return x), "%s · facture %s, part de l'invité %s%s" % [r, Partie.euros(facture), Partie.euros(part), refus]]


## L'équipe de l'hôte travaille pendant la partie à deux, à l'horloge du jeu, sans un geste de personne ; celle de l'invité, chez lui, attend.
func _test_equipe() -> Array:
	var r := {}
	var b := Partenaire.new()
	var a := jeu.atelier
	var car := jeu.get_meta("carriere") as Carriere
	add_child(b)
	r.lance = await b.lancer()
	var chez_lui: Variant = await b.dire("agir", ["equipe", "garage1", "engager"])
	r.la_sienne = chez_lui is Array and chez_lui[0] == 10.0
	car.c.coin = true
	car.embaucher("patron")
	Partie.minute = 9.0 * 60.0
	var g := car.employes.G("garage1")
	g.cv.append(ReglesEmployes.cv(car.employes.rnd, "garage1", "mecanicien", 0.5, "cvd", Partie.jour))
	car.employes.embaucher("garage1", "cvd", 2100.0)
	g.next = 1e12                                         # aucun autre client
	car.employes.cfg = {"erreurs": 0, "ailleurs": 0.0, "maladie": 0.0}   # sans hasard : une pièce oubliée, et le client ne paie rien
	a.stock.ajouter("garage1", "batterie", 1)
	await _modele_pret("p208")
	r.uni = await _a_deux(b)
	var o := a.client_equipe("garage1", {"travaux": ["batterie"], "nom": "Batterie", "mdl": "p208"}, {"niveaux": func(_c: String) -> int: return 6, "niv_max": 5})
	var rendues := []
	var compter := func(nom: String, d: Dictionary) -> void:
		if nom == "atelier:voiture_equipe":
			rendues.append(d)
	Partie.evenement.connect(compter)
	var compte := float(car.societe("garage1").compte)
	var debut := Partie.minute
	var fige := Partie.temps_fige
	Partie.temps_fige = false
	var images := 0
	while rendues.is_empty() and images < 60 * 180:
		await _images(1)
		images += 1
	Partie.temps_fige = fige
	Partie.evenement.disconnect(compter)
	r.rendue = not o.is_empty() and rendues.size() == 1 and float(car.societe("garage1").compte) > compte and _s().a_deux()
	var d := await _vu(b, func(x: Dictionary) -> bool: return absf(x.minute - Partie.minute) < 0.1)
	r.meme_heure = not d.is_empty() and d.argent == 777.0
	var apres: Variant = await b.dire("agir", ["equipe", "garage1", ""])
	r.la_sienne_attend = apres is Array and apres == chez_lui          # ni fatigue, ni compte changés chez l'invité
	b.queue_free()
	return [r.values().all(func(x: bool) -> bool: return x), "%s · rendue après %d min de jeu" % [r, int(Partie.minute - debut)]]
