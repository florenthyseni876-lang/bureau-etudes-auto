extends SuiteTests
## L'aide « étape suivante » suffit-elle à un débutant ? On fait ce qu'elle montre, rien d'autre, du comptoir au comptoir.


func tests() -> Array:
	return [
		["Suivre l'aide à l'aveugle, du comptoir au rendu, travaux de niveau 1 : 5 étoiles, même chose que l'objectif (1re moitié)", _test_aveugle.bind(0)],
		["Suivre l'aide à l'aveugle, du comptoir au rendu, travaux de niveau 1 : 5 étoiles, même chose que l'objectif (2e moitié)", _test_aveugle.bind(1)],
		["Trop d'huile : la fiche le dit, l'aide mène à la jauge jusqu'à l'aspiration ; 5 étoiles quand même", _test_trop],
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


## Un travail entier. `excedent` : la main reste trop longtemps sur le bidon. Renvoie [étoiles, gestes, ce qui n'allait pas].
func _suivre(tpl: String, excedent := false) -> Array:
	var a := jeu.atelier
	var e := _aide()
	var faux: Array[String] = []
	a.xp = {}
	a.stats.rendues = 0
	a.inventaire.objets.clear()
	Partie.minute = 600.0
	Outillage.de(jeu).pris.clear()
	var o := a.faire_venir_client(true, {"tpl": tpl, "mdl": "golf7", "rend": true}, "garage1")
	if o.is_empty():
		return [0, 0, ["pas de client"]]
	for id: String in o.ordre:
		a.stock.ajouter("garage1", id)
	jeu.pieton.placer(a.garages["garage1"].comptoir.global_position + Vector3(0, 0, 1.5), 0.0)
	var v := a.voiture_de(o)
	var n := 0
	var vide := 0
	while n < 200 and a.ordres.has(o) and o.etat != "depart":
		await _images(2)
		Outillage.de(jeu)._chercher()
		e._chercher()
		var pt := a.pont_de(v)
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
			continue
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
			continue
		jeu.interactions.agir(i)
		await _images(1)
		var q := Interface.panneau_actif() as Panneau
		if q:
			for t: String in ["Accepter le travail", "Prendre les pièces des ordres en cours", "Prendre les outils de ce travail", "Rendre la voiture"]:
				if q.appuyer(t):
					break
			await _images(1)
			q = Interface.panneau_actif() as Panneau
			if q:
				q.appuyer("Rendre les clés")
			await _images(1)
			Interface.fermer_tout()
	var etoiles := int(a.hist[0].note) if o.etat == "depart" or not a.ordres.has(o) else 0
	if etoiles < 5 and etoiles > 0:
		faux.append("remarques : %s" % [a.evaluer(o).get("remarques", [])])
	a._vider()
	await _images(3)
	return [etoiles, n, faux]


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
	var r := await _suivre("vidange", true)
	return [int(r[0]) == 5 and (r[2] as Array).is_empty(), "%d★ en %d gestes %s" % r]
