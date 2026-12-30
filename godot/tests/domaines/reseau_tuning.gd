extends SuiteReseau
## Lot 15 : les commandes de tuning à deux (TuningADeux). L'invité est un vrai deuxième jeu.


func tests() -> Array:
	return [
		["L'invité accepte, fait tous les gestes d'une suspension, rend : payé une fois, son expérience, ses clients retrouvés", _test_travail],
		["Chacun un geste, l'hôte recharge (l'étape reprend) ou recommence l'étape, bouton « Faire », pièce absente, garage de l'hôte, demandes truquées", _test_melange],
		["L'aide de l'invité sur la voiture à préparer dont il s'occupe, jamais celle de l'hôte ; il part en plein travail, l'hôte continue", _test_aide],
	]


func _tun() -> Tuning:
	return Tuning.de(jeu)


func _preparer() -> void:
	var t := _tun()
	t.hasard = false
	t.clients.hasard = false
	Partie.minute = 600.0
	jeu.atelier.arrivees_automatiques = false
	jeu.atelier.reputation = 80.0
	if jeu.mode == "volant":
		jeu.descendre()
	t.carriere.embaucher("prepa")
	Outillage.de(jeu).pris.assign(Outillage.NOMS.keys())      # la servante a ses propres tests (outillage)
	jeu.pieton.placer(Vector3(0, 0, 120), 0.0)            # l'hôte est loin : les gestes s'ouvrent pour l'invité seul


func _commande(tpl: String, items: Array) -> Dictionary:
	var o := _tun().clients.creer({"zone": "tune1", "tpl": tpl, "model": "golfgti", "instantane": true})
	o.items = items
	for it: Dictionary in items:
		if it.k == "part":
			jeu.atelier.stock.ajouter("tune1", Catalogues.TUNE + str(it.id))
	return o


func _vu_tuning(b: Partenaire, condition: Callable, secondes := 12.0) -> Dictionary:
	var patience := Partenaire.patience(secondes)
	while patience.call():
		var d: Variant = await b.dire("tuning")
		if d is Dictionary and condition.call(d):
			return d
	return {}


func _pres(b: Partenaire, o: Dictionary) -> void:
	var v := _tun().clients.voiture_de(o)
	await _pied(b, v.global_position + v.global_transform.basis.x * 1.75)


func _test_travail() -> Array:
	var r := {}
	var b := Partenaire.new()
	_preparer()
	var o := _commande("frpn", [{"k": "part", "id": "sus1"}])
	Partie.argent = 1000.0
	add_child(b)
	r.lance = await b.lancer()
	await b.dire("agir", ["tuning", "", ""])                  # l'invité a son propre client, chez lui
	await b.dire("agir", ["xp", "", "preparation"])
	r.uni = await _a_deux(b)
	r.arrive = not (await _vu(b, func(x: Dictionary) -> bool: return x.rep == 80.0)).is_empty() \
		and Vector2(Monde.zone("tune1").x, Monde.zone("tune1").z).distance_to(Vector2((await b.dire("lire")).x, (await b.dire("lire")).z)) < 40.0
	var d := await _vu_tuning(b, func(x: Dictionary) -> bool: return x.l.has(o.id) and x.l[o.id].client == o.client)
	r.vue = not d.is_empty() and d.l.size() == 1 and d.l[o.id].status == "new" and d.l[o.id].mdl == "golfgti"
	await _pres(b, o)
	var boutons: Array = await b.dire("poste_tuning", [o.id, "Accepter la commande"])
	r.boutons = "Accepter la commande" in boutons and not "Refuser" in boutons
	r.acceptee = await _jusqua(func() -> bool: return o.status == "wip", 8.0) and await _jusqua(func() -> bool: return not _tun().clients.en_manoeuvre(o), 20.0)
	await _pres(b, o)
	d = await _vu_tuning(b, func(x: Dictionary) -> bool:
		var v := _tun().clients.voiture_de(o)
		return x.l[o.id].status == "wip" and Vector2(x.l[o.id].x - v.position.x, x.l[o.id].z - v.position.z).length() < 0.3 and not x.l[o.id].points.is_empty())
	r.au_poste = not d.is_empty()
	# tous les gestes, un par un, chacun demandé à l'hôte
	var gestes := 0
	var leve := false
	var fin := Time.get_ticks_msec() + 90000
	while o.status == "wip" and int(o.step) < 3 and Time.get_ticks_msec() < fin:
		d = await _vu_tuning(b, func(x: Dictionary) -> bool: return x.l.has(o.id) and not x.l[o.id].prets.is_empty() and not x.attente, 8.0)
		if d.is_empty():
			break
		leve = leve or d.l[o.id].leve
		var avant := [int(o.step), GestesTuning.de(jeu).faits(o.id).size()]
		await b.dire("point", [d.l[o.id].prets[0], "fait"])
		# un refus est normal ici (voiture encore en mouvement dans un des deux moteurs, plus lent) : on redemande
		if not await _jusqua(func() -> bool: return [int(o.step), GestesTuning.de(jeu).faits(o.id).size()] != avant, 1.5):
			continue
		gestes += 1
	r.gestes = gestes >= 36 and _tun().clients.finie(o) and leve
	d = await _vu_tuning(b, func(x: Dictionary) -> bool: return x.l[o.id].step == 3.0)
	r.pose = not d.is_empty() and d.l[o.id].cfg.p.get("susp") == "sus1"
	var paie := float(o.labor) * 0.5
	var rep := jeu.atelier.reputation
	await b.dire("poste_tuning", [o.id, "Rendre la voiture"])
	r.rendue = await _jusqua(func() -> bool: return not _tun().clients.commandes.has(o), 8.0)
	d = await _vu_tuning(b, func(x: Dictionary) -> bool: return x.argent > 777.0 and x.l.is_empty())
	r.paye = not d.is_empty() and d.argent - 777.0 >= paie * 0.7 - 1.0 and Partie.argent == 1000.0 and _s().paies.dues.is_empty()
	r.experience = not d.is_empty() and d.xp.preparation > 900.0 and float(jeu.atelier.xp.get("preparation", 0.0)) < 900.0 and jeu.atelier.reputation != rep
	var touche: float = d.get("argent", 0.0)
	await b.dire("quitter_a_deux")
	await _jusqua(func() -> bool: return not _s().a_deux())
	d = await _vu_tuning(b, func(x: Dictionary) -> bool: return x.l.size() == 1)
	r.les_siens = not d.is_empty() and d.l.values()[0].status == "new" and d.argent == touche
	b.queue_free()
	return [r.values().all(func(x: Variant) -> bool: return x == true), "%d gestes ; %s" % [gestes, r]]


func _test_melange() -> Array:
	var r := {}
	var b := Partenaire.new()
	_preparer()
	var c := _tun().clients
	var argent := Partie.argent
	var o := _commande("frpn", [{"k": "part", "id": "exh1"}, {"k": "wheels", "m": "etoile5", "i": 18, "c": 0x3a3d44}])
	c.accepter(o)
	add_child(b)
	r.uni = await b.lancer() and await _a_deux(b)
	await _vu(b, func(x: Dictionary) -> bool: return x.rep == 80.0)      # arrivé (il est d'abord mené au garage de l'hôte)
	await _jusqua(func() -> bool: return not c.en_manoeuvre(o), 30.0)       # la voiture se gare d'abord à son poste
	await _pres(b, o)
	var pret := func() -> Dictionary:
		var d := await _vu_tuning(b, func(x: Dictionary) -> bool: return x.l.has(o.id) and not x.l[o.id].prets.is_empty() and not x.attente, 30.0)
		return d.l[o.id] if not d.is_empty() else {}
	var d: Dictionary = await pret.call()
	if d.is_empty():
		var vu: Variant = await b.dire("tuning")
		b.queue_free()
		return [false, "aucun geste chez l'invité : %s, chez l'hôte : %s, il est en %s" % [vu, GestesTuning.de(jeu).travaux.keys(), _s().presence.etat]]
	await b.dire("point", [d.prets[0], "fait"])
	r.le_sien = await _jusqua(func() -> bool: return GestesTuning.de(jeu).faits(o.id) == [0], 6.0)
	# un geste de l'hôte se voit chez l'invité
	var mien := func() -> Interactif:
		var l := jeu.interactions.liste.filter(func(i: Interactif) -> bool: return i.nom.begins_with(GestesTuning.PREFIXE) and i.est_visible() and i.pourquoi_pas() == "")
		return l[0] if not l.is_empty() else null
	await _jusqua(func() -> bool: return mien.call() != null, 10.0)
	jeu.interactions.agir(mien.call())
	var v := await _vu_tuning(b, func(x: Dictionary) -> bool: return x.l[o.id].faits == [0.0, 1.0])
	r.le_mien = not v.is_empty()
	# le même geste demandé une deuxième fois, et un point inventé
	await b.dire("brut", [JSON.stringify({"m": "geste", "n": 5000, "nom": d.prets[0], "vu": "Lever la voiture sur chandelles"}), 1])
	await b.dire("brut", [JSON.stringify({"m": "geste", "n": 5001, "nom": "prepa:t99:dessous:cric", "vu": "x"}), 1])
	await b.dire("brut", [JSON.stringify({"m": "action", "n": 5002, "f": "t_etape", "o": o.id, "a": "4"}), 1])
	await b.dire("brut", [JSON.stringify({"m": "action", "n": 5003, "f": "t_rendre", "o": o.id, "a": ""}), 1])
	await _images(60)
	r.truque = GestesTuning.de(jeu).faits(o.id) == [0, 1] and int(o.step) == 0 and c.commandes.has(o)
	# rechargement chez l'hôte : l'étape reprend où elle en était, des deux côtés
	c.lire(JSON.parse_string(JSON.stringify(c.ecrire())))
	o = c.par_id(o.id)
	await _images(30)
	v = await _vu_tuning(b, func(x: Dictionary) -> bool: return x.l.has(o.id) and x.l[o.id].faits == [0.0, 1.0] and not x.l[o.id].points.is_empty())
	r.reprise = not v.is_empty() and GestesTuning.de(jeu).faits(o.id) == [0, 1]
	# étape recommencée à zéro chez l'hôte : l'invité revient au début aussi
	o.erase("faits")
	GestesTuning.de(jeu)._fermer(o.id)
	v = await _vu_tuning(b, func(x: Dictionary) -> bool: return x.l.has(o.id) and x.l[o.id].faits == [] and not x.l[o.id].points.is_empty())
	r.au_debut = not v.is_empty()
	b.dire("point", ["", ""])
	# le bouton fait l'étape ; la pièce suivante manque : dit, commandée, rien de perdu
	await b.dire("brut", [JSON.stringify({"m": "action", "n": 6000, "f": "t_etape", "o": o.id, "a": "0"}), 1])
	r.bouton = await _jusqua(func() -> bool: return int(o.step) == 1, 6.0)
	jeu.atelier.stock.prendre("tune1", Catalogues.TUNE + "exh1")
	await b.dire("brut", [JSON.stringify({"m": "action", "n": 6001, "f": "t_etape", "o": o.id, "a": "1"}), 1])
	v = await _vu_tuning(b, func(x: Dictionary) -> bool: return x.notes.any(func(t: String) -> bool: return "exh" in t.to_lower() or "commandée" in t))
	r.manque = not v.is_empty() and int(o.step) == 1
	# garage à l'hôte : la facture va au compte, l'invité touche 55 % de la main-d'œuvre, que le compte lui paie
	_tun().carriere.c.coin = true
	_tun().etat.equip["garage1"] = {"banc": 1}
	var o2 := c.creer({"zone": "garage1", "tpl": "frpn", "model": "golfgti", "instantane": true})
	r.chez_lui = not o2.is_empty()
	if r.chez_lui:
		c.accepter(o2)
		o2.step = (o2.steps as Array).size()
		o2.q = [1.0]
		await _pres(b, o2)
		var compte := float(_tun().carriere.societe("garage1").compte)
		var facture := ReglesTuning.rond((float(o2.parts) * 1.12 + float(o2.labor)) / 5.0) * 5.0
		await b.dire("brut", [JSON.stringify({"m": "action", "n": 7000, "f": "t_rendre", "o": o2.id, "a": ""}), 1])
		var part := ReglesAtelier.r2(float(o2.labor) * 0.55)
		v = await _vu_tuning(b, func(x: Dictionary) -> bool: return absf(x.argent - 777.0 - part) < 0.01)
		r.part = not v.is_empty() and _tun().carriere.societe("garage1").compte - compte >= facture - part - 0.01 and Partie.argent == argent
	# message abîmé chez l'invité
	var bon := {"id": "t1", "zone": "tune1", "client": "X", "mdl": "golfgti", "nom": "golfgti", "label": "y", "status": "wip", "slot": 0.0, "color": 1.0, "step": 0.0, "devis": 1.0, "taux": 1.0, "items": [{"k": "part", "id": "exh1"}]}
	var faux := bon.duplicate(true)
	faux.items = [{"k": "wheels", "m": "etoile5", "i": 900.0, "c": 0.0}]
	r.lisible = TuningADeux.lisible(bon) and not TuningADeux.lisible(faux) and not TuningADeux.lisible({"id": 3})
	b.queue_free()
	return [r.values().all(func(x: Variant) -> bool: return x == true), str(r)]


## L'aide que voit l'invité, dès qu'elle remplit la condition ; {} sinon.
func _aide(b: Partenaire, condition: Callable, secondes := 8.0) -> Dictionary:
	var patience := Partenaire.patience(secondes)
	while patience.call():
		var d: Variant = await b.dire("aide")
		if d is Dictionary and condition.call(d):
			return d
	return {}


func _muette(b: Partenaire) -> bool:
	return (await _aide(b, func(x: Dictionary) -> bool: return x.phrase != "" or x.cible != "" or x.repere or x.fiche != "", 1.5)).is_empty()


func _test_aide() -> Array:
	var r := {}
	var b := Partenaire.new()
	_preparer()
	var c := _tun().clients
	var g := GestesTuning.de(jeu)
	add_child(b)
	r.uni = await b.lancer() and await _a_deux(b)
	await _vu(b, func(x: Dictionary) -> bool: return x.rep == 80.0)
	# la commande que l'hôte a prise : rien chez l'invité
	var o1 := _commande("frpn", [{"k": "part", "id": "exh1"}])
	c.accepter(o1)
	r.a_l_hote = o1.resp == "h"
	await _jusqua(func() -> bool: return not c.en_manoeuvre(o1), 30.0)
	await _pres(b, o1)
	await _vu_tuning(b, func(x: Dictionary) -> bool: return x.l.has(o1.id) and not x.l[o1.id].points.is_empty())
	r.muette_chez_l_hote = await _muette(b)
	c._partir(o1)
	# un client que personne n'a pris, puis sa commande à lui
	var o := _commande("frpn", [{"k": "part", "id": "sus1"}])
	await _vu_tuning(b, func(x: Dictionary) -> bool: return x.l.has(o.id))
	await _pres(b, o)
	r.muette_a_personne = await _muette(b)
	await b.dire("poste_tuning", [o.id, "Accepter la commande"])
	r.a_lui = await _jusqua(func() -> bool: return o.get("resp", "") == "g", 8.0)
	await _jusqua(func() -> bool: return not c.en_manoeuvre(o), 30.0)
	var v := c.voiture_de(o)
	await _pied(b, v.global_position + Vector3(0, 0, 18.0))
	r.rejoindre = not (await _aide(b, func(x: Dictionary) -> bool: return "à son poste de travail" in x.phrase and x.repere)).is_empty()
	await _pres(b, o)
	var phrases: Array[String] = []
	var ailleurs := []
	for tour in 6:
		var d := await _aide(b, func(x: Dictionary) -> bool: return x.cible != "", 10.0)
		if d.is_empty():
			break
		if not str(d.cible).begins_with(GestesTuning.PREFIXE + str(o.id) + ":") or not "Étape suivante" in d.fiche:
			ailleurs.append(d.cible)
		phrases.append(d.phrase)
		var avant := g.faits(o.id).size()
		await b.dire("point", [d.cible, "fait"])
		await _jusqua(func() -> bool: return g.faits(o.id).size() > avant, 3.0)
	var faits: Array = g.faits(o.id)
	r.gestes = faits.size() >= 3 and ailleurs.is_empty()
	# l'hôte près de cette voiture : son aide à lui se tait
	jeu.pieton.placer(v.global_position + v.global_transform.basis.x * -1.75, 0.0)
	var e := jeu.get_node("EtapeSuivante") as EtapeSuivante
	await _images(40)
	e._chercher()
	r.hote_muet = e.phrase == "" and e.cible == null
	# l'invité s'en va en plein travail : tout reste en place, l'hôte prend la suite
	await b.dire("quitter_a_deux")
	r.parti = await _jusqua(func() -> bool: return not _s().a_deux())
	r.efface = not o.has("resp") and o.status == "wip"
	await _images(40)
	r.gardes = g.faits(o.id) == faits
	e._chercher()
	r.a_l_hote_ensuite = e.cible != null and e.cible.nom.begins_with(GestesTuning.PREFIXE + str(o.id) + ":")
	if r.a_l_hote_ensuite:
		await _jusqua(func() -> bool: return e.cible.pourquoi_pas() == "", 5.0)
		jeu.interactions.agir(e.cible)
	r.il_continue = g.faits(o.id).size() == faits.size() + 1
	# il revient : la voiture n'est plus à lui ; l'hôte y touche, elle est à l'hôte
	r.revenu = await _a_deux(b)
	await _vu(b, func(x: Dictionary) -> bool: return x.rep == 80.0)
	await _pres(b, o)
	r.plus_a_lui = await _muette(b)
	# finie, elle se rend à son poste
	o.resp = "g"
	o.step = (o.steps as Array).size()
	o.q = [1.0]
	r.a_rendre = not (await _aide(b, func(x: Dictionary) -> bool: return "la voiture est prête" in x.phrase and x.cible == "tuning:%s" % o.id)).is_empty()
	# une coupure brutale efface aussi
	b.tuer()
	r.coupe = await _jusqua(func() -> bool: return not _s().a_deux(), 25.0) and not o.has("resp")
	b.queue_free()
	return [r.values().all(func(x: Variant) -> bool: return x == true), "%s ; dit : %s%s" % [r, " → ".join(phrases), " ; ailleurs %s" % [ailleurs] if not ailleurs.is_empty() else ""]]
