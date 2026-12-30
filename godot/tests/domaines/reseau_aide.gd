extends SuiteReseau
## À deux : l'aide « étape suivante » chez l'invité, pour sa voiture seulement ; et la promotion d'apprenti à mécanicien, chez l'un et chez l'autre.


func tests() -> Array:
	return [
		["À deux : l'aide de l'invité le mène du comptoir au comptoir, sur sa voiture seulement ; jamais celle de l'hôte, ni une action réservée", _test_aide_invite],
		["À deux : l'hôte promu par la voiture que rend l'invité ; l'invité au niveau 3 promu en rentrant chez lui, chacun une seule fois", _test_promotion],
	]


func _car() -> Carriere:
	return jeu.get_meta("carriere") as Carriere


## Attend que l'aide de l'invité remplisse la condition ; {} sinon.
func _aide(b: Partenaire, condition: Callable, secondes := 8.0) -> Dictionary:
	var patience := Partenaire.patience(secondes)
	while patience.call():
		var d: Variant = await b.dire("aide")
		if d is Dictionary and condition.call(d):
			return d
	return {}


## Aucune aide pendant une seconde et demie.
func _muette(b: Partenaire) -> bool:
	return (await _aide(b, func(x: Dictionary) -> bool: return x.phrase != "" or x.cible != "" or x.repere or x.fiche != "", 1.5)).is_empty()


func _test_aide_invite() -> Array:
	var r := {}
	var a := jeu.atelier
	var b := Partenaire.new()
	var la_sienne := await _voiture_sur_pont({"travaux": ["batterie"], "nom": "Batterie", "rend": false})
	r.uni = await _debut(b)
	if not r.uni:
		b.queue_free()
		return _bilan(r)
	jeu.descendre()
	a.prendre_en_charge(la_sienne)
	await _vu(b, func(x: Dictionary) -> bool: return x.ordres.has(la_sienne.id))
	await _pied(b, _a_cote(la_sienne))
	r.voiture_de_l_hote = la_sienne.resp == "h" and await _muette(b)
	var o := await _client({"travaux": ["batterie"], "nom": "Batterie", "rend": false})
	await _vu(b, func(x: Dictionary) -> bool: return x.ordres.has(o.id))
	r.client_a_personne = await _muette(b)
	var comptoir: Vector3 = (a.garages["garage1"] as GarageAtelier).comptoir.global_position
	await _pied(b, comptoir + Vector3(0, 0, 1.2))
	await b.dire("agir", ["accepter", o.id, ""])
	var phrases: Array[String] = []
	# pièce absente : il commande si l'employeur paie, sinon c'est à l'hôte
	a.stock._lieu("garage1").p.erase("batterie")
	var d := await _aide(b, func(x: Dictionary) -> bool: return "commandez-la à l'ordinateur" in x.phrase)
	r.commande = d.get("suivie", "") == o.id and str(d.get("cible", "")).ends_with(":ordinateur")
	_car().embaucher("patron")
	d = await _aide(b, func(x: Dictionary) -> bool: return "demandez à Léa de la commander" in x.phrase)
	r.reserve_a_l_hote = not d.is_empty() and d.cible == "" and not d.repere
	_car().embaucher("meca")
	a.stock.ajouter("garage1", "batterie", 3)
	d = await _aide(b, func(x: Dictionary) -> bool: return "prenez les pièces neuves" in x.phrase)
	r.etagere = str(d.get("cible", "")).ends_with(":etagere") and "Étape suivante" in str(d.get("fiche", ""))
	await b.dire("aide_reglage", [2])
	r.jamais = await _muette(b)
	await b.dire("aide_reglage", [0])
	await _pied(b, (a.garages["garage1"] as GarageAtelier).etagere.global_position + Vector3(0.8, 0, 0))
	await b.dire("agir", ["besoins", "garage1", ""])
	d = await _aide(b, func(x: Dictionary) -> bool: return "montez la voiture sur le pont" in x.phrase)
	r.pont = d.get("repere", false)
	var g := a.garages["garage1"] as GarageAtelier
	var cour := a.voiture_de(o).global_transform
	a.voiture_de(o).placer(g.ponts[1].global_position, g.ponts[1].global_rotation.y)
	await _pied(b, _a_cote(o))
	# geste après geste, celui que montre l'aide : toujours sur sa voiture, jusqu'à la cour
	var ailleurs: Array[String] = []
	d = {}
	for tour in 30:
		d = await _aide(b, func(x: Dictionary) -> bool: return x.cible != "" or "dans la cour" in x.phrase, 6.0)
		if d.is_empty() or "dans la cour" in d.phrase:
			break
		if d.phrase not in phrases:
			phrases.append(d.phrase)
		if not str(o.id) in str(d.cible) or str(la_sienne.id) in str(d.cible) or d.suivie != o.id:
			ailleurs.append(d.cible)
		await b.dire("point", [d.cible, "fait"])
		await _aide(b, func(x: Dictionary) -> bool: return x.cible != d.cible or x.phrase != d.phrase, 3.0)
	r.gestes = phrases.size() >= 4 and o.done.has("batterie") and ailleurs.is_empty()
	r.a_ramener = "dans la cour" in str(d.get("phrase", ""))
	r.la_sienne_intacte = la_sienne.done.is_empty() and int(la_sienne.st.capot) == 0
	a.voiture_de(o).placer(cour.origin, cour.basis.get_euler().y)
	await _pied(b, comptoir + Vector3(0, 0, 1.2))
	d = await _aide(b, func(x: Dictionary) -> bool: return "rendez la voiture au client" in x.phrase)
	r.rendre = str(d.get("cible", "")).ends_with(":comptoir")
	await b.dire("agir", ["rendre", o.id, ""])
	r.rendue = await _jusqua(func() -> bool: return o.etat == "depart" or not a.ordres.has(o), 8.0)
	await _aide(b, func(x: Dictionary) -> bool: return x.phrase == "")      # le départ de la voiture met un instant à lui parvenir
	r.puis_rien = await _muette(b)
	# un outil ou une pièce à acheter : c'est l'affaire de l'hôte (la règle seule, sans partie à deux)
	var e := jeu.get_node("EtapeSuivante") as EtapeSuivante
	var ami := a.nom_ami
	Partie.invite = true
	a.nom_ami = "Léa"
	for cas: Array in [["Il vous faut : clé dynamométrique (en vente chez Pièces Auto Express).", true], ["Ouvrir le capot.", false]]:
		e.phrase = cas[0]
		e._chez_l_hote(la_sienne)
		r["achat_%s" % cas[1]] = ("demandez à Léa" in e.phrase and not "Pièces Auto" in e.phrase) == cas[1]
	Partie.invite = false
	a.nom_ami = ami
	var refus := await _refus(b, r)
	b.queue_free()
	var bilan := _bilan(r)
	return [bilan[0], "%s ; dit : %s%s%s" % [bilan[1], " → ".join(phrases), " ; ailleurs : %s" % [ailleurs] if not ailleurs.is_empty() else "", refus]]


func _test_promotion() -> Array:
	var r := {}
	var a := jeu.atelier
	var b := Partenaire.new()
	r.uni = await _debut(b)
	if not r.uni:
		b.queue_free()
		return _bilan(r)
	# l'invité rentre un instant : chez lui, il est apprenti, 8 voitures, à un rien du niveau 3
	await b.dire("quitter_a_deux")
	await _jusqua(func() -> bool: return not _s().a_deux())
	await b.dire("carriere", ["apprenti", 8, ReglesCarriere.xp_niveau(3) - 0.5])
	_car().embaucher("apprenti")
	_car().c.stats.jobs = 5
	a.xp = {"entretien": ReglesCarriere.xp_niveau(3)}
	_s().quitter()
	r.revenu = await _a_deux(b)
	var dits := []
	var annonce := func(nom: String, x: Dictionary) -> void:
		if nom == "carriere:emploi":
			dits.append(x.id)
	Partie.evenement.connect(annonce)
	for tour in 2:
		var o := await _client({"travaux": ["huile", "filtre_huile"], "nom": "Vidange", "rend": false})
		await _vu(b, func(x: Dictionary) -> bool: return x.ordres.has(o.id))
		await b.dire("agir", ["reclamer", o.id, ""])
		a.accepter(o)
		o.resp = "g"
		for id: String in o.ordre:
			o.done[id] = 1
			o.parts[id].u = 0
		for f: GestesTravail in a.familles_de(o):
			f.finir() if f.has_method("finir") else null
		await _vu(b, func(x: Dictionary) -> bool: return x.ordres.has(o.id) and x.ordres[o.id].etat == "travail" and x.ordres[o.id].done.size() == 2)
		await _pied(b, (a.garages["garage1"] as GarageAtelier).comptoir.global_position + Vector3(0, 0, 1.2))
		await b.dire("agir", ["rendre", o.id, ""])
		r["rendue_%d" % tour] = await _jusqua(func() -> bool: return o.etat == "depart" or not a.ordres.has(o), 8.0)
	Partie.evenement.disconnect(annonce)
	r.hote_promu = _car().c.emp == "meca" and int(_car().c.stats.jobs) == 7
	r.hote_une_fois = dits == ["meca"]
	# pendant la visite, sa propre carrière ne bouge pas ; l'expérience, si
	var d: Dictionary = await b.dire("carriere", ["", 0, 0.0])
	r.chez_l_hote = d.emploi == "apprenti" and int(d.rendues) == 8
	# au coucher, chacun son bilan : l'invité ses deux voitures chez Léa, l'hôte rien de ce que Tom a rendu
	d = await _bilan_invite(b)
	r.bilan_invite = str(d.bilan).begins_with("Votre journée : chez Léa, 2 voitures rendues, +") and int(d.visites.voitures) == 2 and float(d.visites.gains) > 0.0
	r.bilan_hote = not "rendue" in BilanJournee.texte(_car())
	var dit_invite := str(d.bilan)
	await b.dire("quitter_a_deux")
	d = await b.dire("carriere", ["", 0, 0.0])
	r.niveau = int(d.niveau) >= 3
	r.bilan_garde = str(d.bilan) == dit_invite and "2 voitures rendues" in str(d.carnet)      # rentré chez lui avant de dormir : rien de perdu
	r.invite_promu = d.emploi == "meca" and int(d.rendues) == 8
	r.invite_une_fois = d.dits.filter(func(t: String) -> bool: return "vous nomme mécanicien" in t).size() == 1
	await b.dire("recharger")
	d = await b.dire("carriere", ["", 0, 0.0])
	r.encore_meca = d.emploi == "meca" and int(d.visites.voitures) == 2
	var refus := await _refus(b, r)
	b.queue_free()
	return [_bilan(r)[0], "%s ; bilan de l'invité : « %s »%s" % [_bilan(r)[1], dit_invite.replace("\n", " / "), refus]]


## La paie et le mot de l'hôte arrivent séparément : on attend les deux.
func _bilan_invite(b: Partenaire) -> Dictionary:
	var patience := Partenaire.patience(8.0)
	var d: Dictionary = {}
	while patience.call():
		d = await b.dire("carriere", ["", 0, 0.0])
		if int(d.visites.voitures) == 2 and "+" in str(d.bilan).get_slice("\n", 0):
			break
	return d
