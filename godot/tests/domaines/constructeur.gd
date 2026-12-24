extends SuiteTests
## Carrière de constructeur à part (ConstructeurBE) : jouée depuis le menu principal, par les vrais boutons, dans son propre fichier.


func tests() -> Array:
	return [
		["1900 : fonder, concevoir en sept étapes, lancer, vendre, quitter au menu, reprendre ; la partie du mécanicien ne bouge pas", _test_partie],
		["Cinq époques, trois difficultés : chacune se fonde et sa première voiture se conçoit jusqu'au lancement", _test_epoques],
		["Nouvelle carrière : l'ancienne rangée à côté ; fichier abîmé ou plus récent jamais écrasé en silence ; faillite", _test_fichiers],
		["Aide des réglages : lisible à la manette, même pour un choix impossible", _test_aide],
	]


const F := "user://test_constructeur.json"
const P := "user://test_constructeur_mecanicien.json"


func _p() -> Panneau:
	return Interface.panneau_actif() as Panneau


func _effacer() -> void:
	for f: String in [F, F + ".bak", F.get_basename() + "_precedente.json", P, P + ".bak"]:
		if FileAccess.file_exists(f):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(f))


func _bouton(m: MenuPrincipal, t: String) -> void:
	for b in m._boutons.get_children():
		if b is Button and (b as Button).text == t:
			(b as Button).pressed.emit()


## Passe les sept étapes, comme un joueur qui valide ; rend la raison d'un blocage, ou "".
func _concevoir(c: EcranConception) -> String:
	for i in 14:
		if c.onglet_courant() == 6:
			break
		if c._suivant.disabled:
			return "étape %d bloquée : %s" % [c.onglet_courant(), c._avis.text]
		c._valider()
		await _images(2)
	if c.onglet_courant() != 6:
		return "arrêté à l'étape %d : %s" % [c.onglet_courant(), c._avis.text]
	if not c.appuyer("Lancer le développement"):
		return "lancement refusé : %s" % c._avis.text
	await _images(2)
	return ""


## Un trimestre après l'autre, en refermant les fenêtres (journal, course, décision).
func _passer(e: EntrepriseBE, fini: Callable, vues: Dictionary) -> void:
	for i in 80:
		var a := _p()
		if e.G.over or (fini.call() and a is EcranMarque):
			return
		if a is EcranMarque:
			a.appuyer("Trimestre suivant")
		elif a is LancementBE:
			vues.lancement = true
			a.appuyer("Passer")
		elif a is CourseBE:
			vues.course = true
			a.fermer()
		elif a.titre != "" and not MarketingBE.decision(e).is_empty():
			a.appuyer("Choisir : " + str(MarketingBE.decision(e).opts[0].l))
		else:
			vues.journal = a.appuyer("Refermer le journal")
		await _images(2)


func _test_partie() -> Array:
	var r := {}
	var car := jeu.get_meta("carriere") as Carriere
	_effacer()
	Interface.fermer_tout()
	ConstructeurBE.fichier = F
	var vrai := Sauvegarde.fichier
	Sauvegarde.fichier = P
	Sauvegarde.sauvegarder()
	var octets := FileAccess.get_file_as_bytes(P)
	var etat := JSON.stringify(car.ecrire())
	var argent := Partie.argent
	var m := MenuPrincipal.ouvrir(jeu)
	await _images(3)
	_bouton(m, "Carrière de constructeur")
	await _images(3)
	r.fondation = _p() != null and _p().titre == "Nouvelle carrière de constructeur"
	(_p().find_children("*", "LineEdit", true, false)[0] as LineEdit).text = "  Voitures   Lebrun "
	r.fondee = _p().appuyer("Fonder l'entreprise")
	await _images(3)
	var q := _p() as EcranMarque
	if q == null:
		return [false, "quartier général absent"]
	var e := q.e
	r.depart = int(e.G.y) == 1900 and e.G.co == "Voitures Lebrun" and e.argent(e.G.cash).ends_with("F") and car.marque.G.is_empty()
	r.sur_le_disque = FileAccess.file_exists(F)
	q.appuyer("Concevoir ma première voiture")
	await _images(3)
	var c := _p() as EcranConception
	if c == null:
		return [false, "conception absente"]
	# quitter au milieu : la conception se retrouve
	c._valider()
	await _images(2)
	c._change("bore", 84.0)
	c.fermer()
	await _images(2)
	_p().appuyer("Menu principal")
	await _images(3)
	r.menu = _p() == null and is_instance_valid(m) and not jeu.hud.visible and jeu.get_tree().paused
	_bouton(m, "Carrière de constructeur")
	await _images(3)
	r.continuer = _p().appuyer("Continuer")
	await _images(3)
	q = _p() as EcranMarque
	e = q.e
	r.conception_gardee = float(e.S.bore) == 84.0 and int(e.G.wiz.max) == 1
	q.appuyer("Reprendre la conception")
	await _images(3)
	var blocage := await _concevoir(_p() as EcranConception)
	r.lancee = blocage == "" and (e.G.models as Array).size() == 1
	e.graine = 7
	var vues := {}
	await _passer(e, func() -> bool: return not e.en_vente().is_empty() and float(e.G.models[0].sold) > 0.0, vues)
	r.vendue = not e.G.over and vues.get("journal", false) and float(e.G.models[0].sold) > 0.0
	# relue telle qu'après le dernier trimestre, sans avoir rien fermé (plantage)
	var lue := ConstructeurBE.reprendre()
	r.apres_plantage = lue != null and lue.resume() == (e as ConstructeurBE).resume() and lue.G.models[0].sold == e.G.models[0].sold
	_p().appuyer("Menu principal")
	await _images(3)
	_bouton(m, "Carrière de constructeur")
	await _images(3)
	_p().appuyer("Continuer")
	await _images(3)
	r.reprise = _p() is EcranMarque and (_p() as EcranMarque).e.G.models[0].name == e.G.models[0].name
	Interface.fermer_tout()
	await _images(2)
	r.mecanicien = FileAccess.get_file_as_bytes(P) == octets and JSON.stringify(car.ecrire()) == etat and Partie.argent == argent
	m.fermer()
	await _images(2)
	Sauvegarde.fichier = vrai
	ConstructeurBE.fichier = ConstructeurBE.FICHIER
	_effacer()
	return [r.values().all(func(b: Variant) -> bool: return b == true), "%s %s" % [r, blocage]]


func _test_epoques() -> Array:
	var car := jeu.get_meta("carriere") as Carriere
	var err: Array[String] = []
	var vus: Array[String] = []
	_effacer()
	Interface.fermer_tout()
	ConstructeurBE.fichier = F
	var i := 0
	for y: String in OutilsBE.table("START"):
		var diff: String = ConstructeurBE.DIFFICULTES[i % 3][0]
		i += 1
		var p := ConstructeurBE.fondation(car)
		await _images(2)
		for b in p.boutons():
			if b.text.begins_with(y + " ") or b.text.begins_with(ConstructeurBE.DIFFICULTES[(i - 1) % 3][1]):
				b.button_pressed = true
				b.pressed.emit()
		p.appuyer("Fonder l'entreprise")
		await _images(2)
		if i > 1:                    # une carrière existe : sélection sur « Annuler », puis on confirme
			var s := get_viewport().gui_get_focus_owner() as Button
			if s == null or s.text != "Annuler" or str(int(ConstructeurBE.reprendre().G.y)) == y or not _p().appuyer("Remplacer et fonder"):
				err.append("%s : remplacée sans confirmation" % y)
			await _images(2)
		var q := _p() as EcranMarque
		if q == null or str(int(q.e.G.y)) != y or q.e.G.diff != diff:
			err.append("%s : non fondée" % y)
			Interface.fermer_tout()
			continue
		var e := q.e
		q.appuyer("Concevoir ma première voiture")
		await _images(2)
		var non := await _concevoir(_p() as EcranConception)
		if non != "":
			err.append("%s : %s" % [y, non])
		vus.append("%s %s, %s ch" % [y, diff, OutilsBE.nombre(e.moteur.peakP)])
		Interface.fermer_tout()
		await _images(2)
	ConstructeurBE.fichier = ConstructeurBE.FICHIER
	_effacer()
	return [err.is_empty() and vus.size() == 5, "%s%s" % [" ; ".join(vus), "" if err.is_empty() else " ; ERREURS " + " | ".join(err)]]


func _test_fichiers() -> Array:
	var r := {}
	var car := jeu.get_meta("carriere") as Carriere
	_effacer()
	Interface.fermer_tout()
	ConstructeurBE.fichier = F
	var a := ConstructeurBE.fonder_a_part({"y": 1950, "diff": "nor", "co": "Première"})
	r.premiere = ConstructeurBE.reprendre().G.co == "Première"
	a.enregistrer()
	ConstructeurBE.fonder_a_part({"y": 1980, "diff": "nor", "co": "Deuxième"})
	r.rangee = ConstructeurBE.reprendre().G.co == "Deuxième" and Sauvegarde.lire_fichier(F.get_basename() + "_precedente.json").G.co == "Première"
	# d'une version plus récente : ni reprise ni écrasée
	var f := FileAccess.open(F, FileAccess.WRITE)
	f.store_string('{"G": {"v": 2, "co": "Du futur"}}')
	f.close()
	var p := ConstructeurBE.menu(car)
	await _images(2)
	r.futur = not p.appuyer("Continuer") and "Du futur" in FileAccess.get_file_as_string(F)
	Interface.fermer_tout()
	await _images(2)
	# faillite : on peut recommencer
	var e := ConstructeurBE.fonder_a_part({"y": 1900, "diff": "dur", "co": "Ruinée"})
	e.G.over = true
	EcranMarque.ouvrir(car, 0, e)
	await _images(2)
	r.faillite = "faillite" in e.resume() and _p().appuyer("Fonder une nouvelle entreprise")
	await _images(3)
	r.recommencer = _p() != null and _p().titre == "Nouvelle carrière de constructeur"
	Interface.fermer_tout()
	ConstructeurBE.fichier = ConstructeurBE.FICHIER
	_effacer()
	return [r.values().all(func(b: Variant) -> bool: return b == true), str(r)]


func _test_aide() -> Array:
	var r := {}
	var car := jeu.get_meta("carriere") as Carriere
	_effacer()
	Interface.fermer_tout()
	ConstructeurBE.fichier = F
	var e := ConstructeurBE.fonder_a_part({"y": 1900, "diff": "nor", "co": "Aide"})
	e.concevoir()
	var c := EcranConception.ouvrir(car, e)
	Reglages.manette_active = true
	await _images(4)
	var sans: Array[String] = []
	var vus := 0
	var refus := 0
	for i in 5:
		e.G.wiz.max = 6
		c._verrouiller()
		c.choisir_onglet(i)
		await _images(3)
		for b: Control in c._onglets.get_current_tab_control().find_children("*", "Control", true, false):
			if b.tooltip_text == "" or b.focus_mode != Control.FOCUS_ALL or not b.is_visible_in_tree():
				continue
			b.grab_focus()
			await _images(1)
			vus += 1
			if b is BaseButton and (b as BaseButton).disabled:
				refus += 1
			if c._aide.text != b.tooltip_text:
				sans.append("%s : %s" % [(b as Button).text if b is Button else b.get_class(), b.tooltip_text])
	r.lues = sans.is_empty() and vus > 60
	r.refus_expliques = refus > 20
	r.tient = c._aide.get_global_rect().end.y <= c._pied.get_global_rect().position.y + 1.0 and c._fenetre.get_global_rect().encloses(c._pied.get_global_rect())
	Reglages.manette_active = false
	Interface.fermer_tout()
	ConstructeurBE.fichier = ConstructeurBE.FICHIER
	_effacer()
	return [r.values().all(func(b: Variant) -> bool: return b == true), "%s ; %d éléments, dont %d choix impossibles%s" % [r, vus, refus, "" if sans.is_empty() else " ; sans aide : " + " | ".join(sans.slice(0, 5))]]
