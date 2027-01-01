extends SuiteTests
## Tests du domaine « guide » : le guide du mécanicien (scripts/atelier/guide_atelier.gd, guide_travaux.gd) dit les vrais gestes.


func _nouveau_jeu() -> void:
	await super._nouveau_jeu()
	(jeu.get_meta("carriere") as Carriere).embaucher("meca")


func tests() -> Array:
	return [
		["Le pas à pas de chaque travail dit les vrais gestes, comparés à ceux du mécanicien", _test_guide_gestes],
		["Pas à pas ouvert depuis chaque niveau, diagnostic, métier, retour au même onglet", _test_guide_pages],
	]


func _panneau() -> Panneau:
	return Interface.panneau_actif() as Panneau


## Avance jusqu'à ce que `fini` soit vrai (ou `s` secondes de jeu).
func _jusqua(fini: Callable, s: float) -> bool:
	for i in int(s * 60.0):
		if fini.call():
			return true
		await _images(1)
	return bool(fini.call())


## « Dévisser · Vis de la pompe (1/4) » → « Dévisser » : le libellé tel que le guide le cite.
static func _geste_nu(t: String) -> String:
	var x := t.get_slice(" · ", 0).get_slice(" : ", 0)
	for q: String in [" (travail", " (avant", " (arrière", " (1/", " (2/", " (3/", " (4/", " (5/", " (doucement", " (cale", " (schéma", " avant gauche", " avant droite", " arrière gauche", " arrière droite", " 5W-30", " 0W-", " 5W-", " 10W-"]:
		x = x.get_slice(q, 0)
	return x


## Libellés cités par le pas à pas d'un travail.
static func _cites(ids: Array) -> Array:
	var l := []
	for m in RegEx.create_from_string("« ([^»]+) »").search_all("\n".join(GuideTravaux.etapes(ids))):
		l.append(_geste_nu(m.get_string(1)))
	return l


func _test_guide_gestes() -> Array:
	var a := jeu.atelier
	var t := TravailContinu.de(jeu)
	t.rythme = 0.0
	a.arrivees_automatiques = false
	a.stats.rendues = 5
	Partie.minute = 600.0
	if jeu.mode == "volant":
		jeu.descendre()
	for k: String in ReglesAtelier.competences():
		a.xp[k] = 90000.0
	a.inventaire.outils["cle_dyn"] = 1
	a.stock.places_en_plus = func(_l: String) -> int: return 900
	# un poste sans limite de niveau : tous les gestes se font à la main
	var em: Dictionary = a.employeur().duplicate()
	em.niveauxAutorises = 5
	a.fournisseur_employeur = func() -> Dictionary: return em
	# le libellé change une fois le geste fait : on le lit sur la fiche du mécanicien, qui l'a noté avant
	var faux: Array[String] = []
	var n := 0
	for x: Array in Catalogues.modeles_travaux():
		var tpl := str(x[0])
		if tpl in ["revision", "rev_c"]:         # faits d'autres travaux
			continue
		var cites := _cites(x[2])
		var faits := {}
		for mdl: String in (["golf7", "clio5"] if tpl in ["bougies", "plaq_ar", "bobines", "distri"] else (["bmw320d"] if tpl == "vid_boite_auto" else ["golf7"])):
			var o := a.faire_venir_client(true, {"tpl": tpl, "mdl": mdl}, "garage1")
			if o.is_empty():
				continue
			for id: String in o.ordre:
				a.stock.ajouter("garage1", id, 2)
			t.voiture(o, false)
			await _jusqua(func() -> bool:
				if t._texte.begins_with("geste"):
					faits[_geste_nu(t._texte.trim_prefix("geste %d : " % t.gestes))] = true
				return not t.en_cours(), 240.0)
			a._vider()
			a.inventaire.objets.clear()
			await _images(4)
		for g: String in faits:
			n += 1
			if not cites.has(g):
				faux.append("%s : « %s » fait, pas dans le guide" % [tpl, g])
		if not faits.is_empty():
			for g: String in cites:
				# pas toujours vus : le pont ou le capot déjà en place, la protection
				if not faits.has(g) and not g in ["Baisser le pont élévateur", "Fermer le capot", "Lever le pont élévateur"]:
					faux.append("%s : « %s » dans le guide, jamais fait" % [tpl, g])
	return [faux.is_empty() and n > 100, "%d gestes comparés ; écarts : %s" % [n, "aucun" if faux.is_empty() else " | ".join(faux)]]


func _test_guide_pages() -> Array:
	var a := jeu.atelier
	var err: Array[String] = []
	var travaux := 0
	a.xp = {"freinage": 60.0}
	GuideAtelier.ouvrir(a)
	await _images(2)
	var g := _panneau()
	if g._onglets.get_tab_title(g.onglet_courant()) != "Niveau 2":
		err.append("ouvert sur « %s »" % g._onglets.get_tab_title(g.onglet_courant()))
	var par_niveau := {}
	for niv in range(1, 6):
		par_niveau[niv] = g.onglet("Niveau %d" % niv).find_children("*", "Button", true, false).filter(func(b: Button) -> bool: return b.text == "Pas à pas").size()
		travaux += int(par_niveau[niv])
	var trouvees := 0
	for niv in range(1, 6):
		for id: String in GuideTravaux.pieces_du_diagnostic(niv):
			trouvees += 1
			if GuideTravaux.etapes([id]).size() < 5 or GuideTravaux.outils([id]).is_empty():
				err.append("%s : pas à pas incomplet" % id)
	if travaux != Catalogues.modeles_travaux().size() + trouvees or int(par_niveau[5]) == 0:
		err.append("%d pas à pas pour %d travaux et %d pièces" % [travaux, Catalogues.modeles_travaux().size(), trouvees])
	var texte := func(q: Panneau, o: String) -> String: return " ".join(q.onglet(o).find_children("*", "RichTextLabel", true, false).map(func(r: RichTextLabel) -> String: return r.get_parsed_text()))
	if not str(texte.call(g, "Diagnostic")).contains("dégâts en chaîne") or not str(texte.call(g, "Métier")).contains("Remise en état"):
		err.append("diagnostic ou métier absent")
	g.montrer_onglet("Niveau 3")
	await _images(2)
	g.appuyer("Pas à pas")
	await _images(2)
	var pas := _panneau()
	if pas == g or not pas.corps().find_children("*", "RichTextLabel", true, false)[0].get_parsed_text().begins_with("Outils à la servante"):
		err.append("pas à pas non ouvert")
	pas.appuyer("Retour au guide")
	await _images(2)
	if _panneau() == null or _panneau().titre != "Guide du mécanicien" or _panneau()._onglets.get_tab_title(_panneau().onglet_courant()) != "Niveau 3":
		err.append("retour au guide perdu")
	Interface.fermer_tout()
	return [err.is_empty(), "%d pas à pas, dont %d pièces trouvées au diagnostic ; erreurs : %s" % [travaux, trouvees, "aucune" if err.is_empty() else " | ".join(err)]]
