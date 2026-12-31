extends SuiteTests
## L'aide « étape suivante » suffit-elle à un débutant ? On fait ce qu'elle montre, rien d'autre, du comptoir au comptoir.


func tests() -> Array:
	return [
		["Suivre l'aide à l'aveugle, du comptoir au rendu, travaux de niveau 1 : 5 étoiles, même chose que l'objectif (1re moitié)", _test_aveugle.bind(0)],
		["Suivre l'aide à l'aveugle, du comptoir au rendu, travaux de niveau 1 : 5 étoiles, même chose que l'objectif (2e moitié)", _test_aveugle.bind(1)],
		["Moteur arrière et vieille voiture : l'aide mène au rendu, 5 étoiles", _test_voitures],
		["Pièce en rupture : commander, avancer, attendre la livraison, reprendre, rendre", _test_rupture],
		["Trop d'huile : la fiche le dit, l'aide mène à la jauge jusqu'à l'aspiration ; 5 étoiles quand même", _test_trop],
		["Employé dans chaque garage de la ville : l'anneau est sur le comptoir pour accueillir le client, et pour lui rendre sa voiture", _test_comptoirs],
	]


func _nouveau_jeu() -> void:
	await super._nouveau_jeu()
	(jeu.get_meta("carriere") as Carriere).embaucher("meca")
	jeu.atelier.arrivees_automatiques = false
	Partie.minute = 600.0
	if jeu.mode == "volant":
		jeu.descendre()


func _aide() -> EtapeSuivante:
	return jeu.get_node("EtapeSuivante") as EtapeSuivante


## L'objectif et l'aide parlent-ils de la même chose ?
func _accord(o: Dictionary) -> String:
	var t := str(PremierClient.etape(jeu.atelier).titre)
	var e := _aide()
	var nom := e.cible.nom if e.cible else ""
	var au_travail: bool = nom != "" and not nom.ends_with(":comptoir") and not nom.ends_with(":etagere") and not nom.ends_with(":ordinateur")
	var bon := true
	if t.begins_with("Montez"):
		bon = e.repere.is_finite() and "sur le pont" in e.phrase
	elif t.begins_with("Prenez"):
		bon = nom.ends_with(":etagere")
	elif t.begins_with("Rendez") or t.begins_with("Accueillez"):
		bon = nom.ends_with(":comptoir")
	elif t.begins_with("Refermez"):
		bon = e.repere.is_finite() or nom.ends_with(":capot") or "pont" in e.phrase
	elif t.begins_with("Réparez"):
		bon = au_travail or e.cible == null
	return "" if bon or o.is_empty() else "objectif « %s », aide « %s »" % [t, e.phrase]


## Un travail entier. Options : `excedent` (la main reste trop longtemps sur le bidon), `mdl`, `rupture` (rien en stock), `expert` (tous
## les niveaux, un poste sans limite), `sans_outil`. Renvoie [étoiles, gestes, ce qui n'allait pas].
func _suivre(tpl: String, opt := {}) -> Array:
	var excedent: bool = opt.get("excedent", false)
	var a := jeu.atelier
	var e := _aide()
	var faux: Array[String] = []
	a.xp = {}
	if opt.get("expert", false):
		for k: String in ReglesAtelier.competences():
			a.xp[k] = 90000.0
		var em: Dictionary = a.employeur().duplicate()
		em.niveauxAutorises = 5
		a.fournisseur_employeur = func() -> Dictionary: return em
	a.stock.commandes("garage1").clear()
	a.stats.rendues = 0
	a.inventaire.objets.clear()
	Partie.minute = 600.0
	Outillage.de(jeu).pris.clear()
	var o := a.faire_venir_client(true, {"symp" if opt.get("symp", false) else "tpl": tpl, "mdl": opt.get("mdl", "golf7"), "rend": true}, "garage1")
	if o.is_empty():
		return [0, 0, ["pas de client"]]
	var y := Diagnostic.symptome_de(o)
	if not y.is_empty():
		for k: String in ReglesAtelier.outils_catalogue():
			a.inventaire.outils[k] = 1
		if opt.get("sans_valise", false):
			a.inventaire.outils.erase("valise")
	for id: String in o.ordre + ([str(y.c)] + (y.get("ch", []) if y.get("ch") is Array else []) if not y.is_empty() else []):
		if o.parts[id].has("na"):
			continue
		while a.stock.qte("garage1", id) > 0 and opt.get("rupture", false):
			a.stock.prendre("garage1", id)
		if not opt.get("rupture", false):
			a.stock.ajouter("garage1", id)
	jeu.pieton.placer(a.garages["garage1"].comptoir.global_position + Vector3(0, 0, 1.5), 0.0)
	var v := a.voiture_de(o)
	var n := 0
	var vide := 0
	var achats: Array[String] = []
	var attentes := 0
	while n < 200 and a.ordres.has(o) and o.etat != "depart":
		await _images(2)
		Outillage.de(jeu)._chercher()
		e._chercher()
		if e.phrase == "":
			faux.append("l'aide se tait après %d gestes (mode %s, à %.0f m, état %s)" % [n, jeu.mode, jeu.pieton.global_position.distance_to(v.global_position) if is_instance_valid(v) else -1.0, o.etat])
			break
		var pt := a.pont_de(v)
		if pt and pt.en_mouvement():         # sa durée est essayée ailleurs
			pt.regler_hauteur(pt.cible, v)
			continue
		for f: GestesTravail in a.familles_de(o):
			if f is GestesVidange and bool((f as GestesVidange).e.coule) and (f as GestesVidange).e.bac == "pose":
				(f as GestesVidange).e.vidange = maxf(0.97, float((f as GestesVidange).e.vidange))
		if e.cible == null and "en vente" in e.phrase:        # l'aide dit quel outil acheter
			achats.append(e.phrase)
			for k: String in ReglesAtelier.outils_catalogue():
				a.inventaire.outils[k] = 1
			continue
		if e.cible == null and "livraison" in e.phrase:       # l'aide dit d'attendre
			attentes += 1
			Partie.jour += 1
			Partie.minute = 545.0
			await _images(4)
			if attentes > 3:
				faux.append("livraison sans fin")
				break
			continue
		if pt and pt.en_mouvement() or (e.cible == null and not e.repere.is_finite()) or (e.cible and e.cible.pourquoi_pas() != ""):
			vide += 1
			if vide > 1200:
				faux.append("bloqué : « %s »%s" % [e.phrase, " (%s)" % e.cible.pourquoi_pas() if e.cible else ""])
				break
			continue
		vide = 0
		var d := _accord(o)
		if d != "" and not faux.has(d):
			faux.append(d)
		n += 1
		if OS.has_environment("AIDE"):
			print("DEBUG ", n, " ", e.phrase, " | ", e.cible.nom if e.cible else str(e.repere), " | ", PremierClient.etape(a).titre)
		await _pas(o, v, excedent, faux)
	var etoiles := int(a.hist[0].note) if o.etat == "depart" or not a.ordres.has(o) else 0
	if etoiles < 5 and etoiles > 0 and attentes == 0:
		faux.append("remarques : %s" % [a.evaluer(o).get("remarques", [])])
	a._vider()
	await _images(3)
	return [etoiles, n, faux, attentes]


func _test_aveugle(moitie: int) -> Array:
	var dit: Array[String] = []
	var bon := true
	var n := 0
	for x: Array in Catalogues.modeles_travaux():
		if (x[2] as Array).any(func(id: String) -> bool: return int(Catalogues.piece(id).niv) > 1):
			continue
		n += 1
		if n % 2 != moitie:
			continue
		var r := await _suivre(x[0])
		bon = bon and int(r[0]) == 5 and (r[2] as Array).is_empty()
		dit.append("%s %d★ en %d gestes%s" % [x[0], r[0], r[1], "" if (r[2] as Array).is_empty() else " (%s)" % " ; ".join(r[2])])
	return [bon and n >= 4, ", ".join(dit)]


func _test_trop() -> Array:
	var r := await _suivre("vidange", {"excedent": true})
	return [int(r[0]) == 5 and (r[2] as Array).is_empty(), "%d★ en %d gestes %s" % r.slice(0, 3)]


## Fait ce que l'aide montre, une fois.
func _pas(o: Dictionary, v: Voiture, excedent: bool, faux: Array[String]) -> void:
	var a := jeu.atelier
	var e := _aide()
	if e.cible == null and e.phrase.begins_with("retournez"):
		jeu.pieton.placer(v.global_position + v.global_transform.basis.x * 2.0, 0.0)
		return
	if e.cible == null:                  # la voiture : la conduire où l'aide le dit
		if jeu.mode == "pieton":
			if e.repere.distance_to(v.global_position) > 1.5:
				faux.append("l'anneau n'est pas sur la voiture")
			jeu.pieton.placer(v.global_position + v.global_transform.basis.x * 1.4, 0.0)
			jeu.monter(v)
		else:
			var ou := e.repere * Vector3(1, 0, 1)
			if ou.distance_to(v.global_position * Vector3(1, 0, 1)) > 0.5:
				var pont := (a.garages["garage1"] as GarageAtelier).ponts.filter(func(p: PontElevateur) -> bool: return (p.global_position * Vector3(1, 0, 1)).distance_to(ou) < 0.5)
				v.placer(Vector3(ou.x, 0, ou.z), pont[0].global_rotation.y if not pont.is_empty() else 0.0)
			await _images(3)
			jeu.descendre()
		return
	var i := e.cible
	var p := i.position()
	jeu.pieton.placer(Vector3(p.x, jeu.pieton.global_position.y, p.z) + (jeu.pieton.global_position - p).slide(Vector3.UP).normalized() * 1.2, 0.0)
	if i.continu:
		var g: GestesVidange = a.familles_de(o).filter(func(f: GestesTravail) -> bool: return f is GestesVidange)[0]
		for k in 1200:
			if float(g.e.verse) >= g.capacite * (1.25 if excedent else 0.98):
				break
			jeu.interactions.agir_continu(i, 1.0 / 60.0)
		jeu.interactions.relacher(i)
		if excedent and not PanneauxAtelier.fiche(a).contains("aspirer l'excédent"):
			faux.append("la fiche ne dit pas d'aspirer")
		return
	var inconnue := not Diagnostic.trouvee(o)
	if inconnue and PiecesAuto.nom(str(o.mdl), str(o.symp.c)).split(" (")[0].to_lower() in e.phrase.to_lower():
		faux.append("l'aide souffle la réponse : « %s »" % e.phrase)
	var dit_faire := e.phrase
	jeu.interactions.agir(i)
	await _images(1)
	_dans_la_fenetre(o, dit_faire)
	await _images(1)
	var q := Interface.panneau_actif() as Panneau
	if q and OS.has_environment("AIDE"):
		print("DEBUG   fenêtre ", q.titre)
	if q:
		for t: String in ["Accepter le travail", "Prendre les pièces des voitures en cours", "Prendre les outils de ce travail", "Commander", "Rendre la voiture"]:
			if q.appuyer(t):
				break
		await _images(1)
		q = Interface.panneau_actif() as Panneau
		if q:
			q.appuyer("Rendre les clés")
		await _images(1)
		Interface.fermer_tout()


## Ce que la phrase de l'aide demande de faire dans la fenêtre d'un endroit de la voiture.
func _dans_la_fenetre(o: Dictionary, phrase: String) -> void:
	var q := Interface.panneau_actif() as Panneau
	if q == null:
		return
	if "valise" in phrase:
		q.appuyer("Valise de diagnostic")
	elif "osez les roues" in phrase:
		var ax := "avant" if "avant" in phrase else "arrière"
		if not q.appuyer("%s les roues %s" % ["Reposer" if "reposez" in phrase else "Déposer", ax]):
			print("DEBUG bouton des roues absent : ", phrase)
	elif " à inspecter" in phrase or " à contrôler" in phrase:
		# les pièces marquées « à contrôler », une par une
		var l: Array = Diagnostic.suspects(o) if not Diagnostic.trouvee(o) else Diagnostic.a_controler(o)
		for id: String in l:
			if not o.insp.has(id) and jeu.atelier.acces(o, id) == "":
				jeu.atelier.inspecter(o, id)
	elif "« Démonter »" in phrase:
		q.appuyer("Démonter")
	elif "« Monter la pièce neuve »" in phrase:
		q.appuyer("Monter la pièce neuve")


func _essais(l: Array) -> Array:
	var dit: Array[String] = []
	var bon := true
	for x: Array in l:
		var r := await _suivre(x[0], x[1])
		# une livraison du lendemain met la voiture en retard (règle du web) : le client le note, l'aide n'y peut rien
		bon = bon and int(r[0]) >= (5 if int(r[3]) == 0 else 3) and (r[2] as Array).is_empty()
		dit.append("%s%s %d★ en %d gestes%s%s" % [x[0], " (%s)" % x[1].mdl if x[1].has("mdl") else "", r[0], r[1], ", %d livraison" % r[3] if int(r[3]) > 0 else "", "" if (r[2] as Array).is_empty() else " (%s)" % " ; ".join(r[2])])
	return [bon and not l.is_empty(), ", ".join(dit)]


func _test_voitures() -> Array:
	return await _essais([["revision", {"mdl": "p911"}], ["batterie", {"mdl": "p911"}], ["revision", {"mdl": "golf4"}], ["ampoule", {"mdl": "golf4"}]])


func _test_rupture() -> Array:
	return await _essais([["vidange", {"rupture": true}], ["filtres", {"rupture": true}]])


func _test_comptoirs() -> Array:
	var car := jeu.get_meta("carriere") as Carriere
	var a := jeu.atelier
	var es := jeu.get_node("EtapeSuivante") as EtapeSuivante
	Partie.temps_fige = true
	Partie.minute = 10.0 * 60.0
	Reglages.etape_suivante = 1
	jeu.descendre()
	for k: String in ReglesAtelier.competences():
		a.xp[k] = 5000.0
	var mal: Array[String] = []
	var vus := 0
	for emp: String in ["meca", "ventoux", "aurele", "brivio"]:
		car.embaucher(emp)
		await _images(2)
		var z := a.zone_travail()
		var g := a.garages[z] as GarageAtelier
		var o := a.faire_venir_client(true, {"travaux": ["batterie"], "nom": "Batterie", "rend": false}, z)
		jeu.pieton.placer(g.comptoir.global_position + (g.place_client - g.comptoir.global_position) * Vector3(1, 0, 1), 0.0)
		await _images(20)
		for etape: String in ["accueillir", "rendre"]:
			if etape == "rendre":
				a.accepter(o)
				for id: String in o.ordre:
					o.done[id] = 1
				await _images(5)
			es._chercher()
			if z == "garage2":                       # chez soi, en face : l'aide dit de quel garage elle parle
				var ici := jeu.pieton.global_position
				var dit := es._ailleurs()
				jeu.pieton.placer(jeu.garage.comptoir.global_position + Vector3(0, 0, 1), 0.0)
				if dit != "" or not "Ventoux" in es._ailleurs():
					mal.append("%s, %s : lieu dit « %s » sur place, « %s » en face" % [z, etape, dit, es._ailleurs()])
				jeu.pieton.placer(ici, 0.0)
			vus += 1
			if es.cible == null or es.cible.position().distance_to(g.comptoir.global_position) > 1.0 or not "comptoir" in es.phrase:
				mal.append("%s, %s : « %s », anneau %s" % [z, etape, es.phrase, es.cible.nom if es.cible else "absent"])
		a.ordres.erase(o)
		jeu.retirer_voiture(a._scene[o.id].voiture)
	return [mal.is_empty() and vus == 8, "%d étapes dans 4 garages%s" % [vus, "" if mal.is_empty() else " ; " + " | ".join(mal)]]
