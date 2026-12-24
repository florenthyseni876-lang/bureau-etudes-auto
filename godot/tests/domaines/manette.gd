extends SuiteTests
## Manette et Steam Deck (1280 × 800, interface agrandie) sur les écrans récents : concessions, carte, personnalisation, achat à deux.
## Les boutons sont vraiment appuyés (événements de manette), rien n'est appelé à la place du joueur.


func tests() -> Array:
	return [
		["Tous les boutons s'atteignent à la croix et tiennent dans la fenêtre : concessions, carte, tuning, achat à deux", _test_parcours],
		["Grande carte : stick, gâchettes, mire ; la croix passe aux boutons sans fermer ; B ferme", _test_carte],
		["Tuning : la sélection reste en place après un essai ou une couleur ; LB / RB arrivent dans l'onglet", _test_tuning],
		["B ferme une fenêtre ou le menu sans rouvrir « Ma carrière » ni changer de vue ; A valide ; toute manette compte", _test_boutons],
		["Achats : le premier bouton sous le pouce n'engage pas d'argent ; apport réglé sans clavier", _test_achats],
	]


func _presser(b: JoyButton) -> void:
	for enfonce: bool in [true, false]:
		var ev := InputEventJoypadButton.new()
		ev.button_index = b
		ev.pressed = enfonce
		Input.parse_input_event(ev)
		await _images(2)


func _axe(a: JoyAxis, x: float) -> void:
	var ev := InputEventJoypadMotion.new()
	ev.axis = a
	ev.axis_value = x
	Input.parse_input_event(ev)


func _focus() -> Control:
	return get_viewport().gui_get_focus_owner()


## Boutons, cases et curseurs du panneau qu'on n'atteint pas à la croix depuis le premier, ou qui débordent.
func _defauts(p: Panneau) -> Array[String]:
	var r: Array[String] = []
	var attendus: Array = p.find_children("*", "Control", true, false).filter(func(c: Control) -> bool:
		return c.focus_mode == Control.FOCUS_ALL and c.is_visible_in_tree() and (c is BaseButton or c is Slider or c is LineEdit) and not (c is BaseButton and (c as BaseButton).disabled))
	var atteints := {}
	var pile: Array = [_focus()]
	if pile[0] == null:
		return ["rien n'a le focus"]
	while not pile.is_empty():
		var c: Control = pile.pop_back()
		if c == null or atteints.has(c):
			continue
		atteints[c] = true
		for cote: Side in [SIDE_TOP, SIDE_BOTTOM, SIDE_LEFT, SIDE_RIGHT]:
			pile.append(c.find_valid_focus_neighbor(cote))
	var fenetre := p._fenetre.get_global_rect().grow(1.0)
	var ecran := p.get_viewport_rect()
	if not ecran.encloses(p._fenetre.get_global_rect()):
		r.append("la fenêtre dépasse de l'écran : %s" % p._fenetre.get_global_rect())
	for c: Control in attendus:
		var nom := (c as Button).text if c is Button and (c as Button).text != "" else c.get_class()
		if not atteints.has(c):
			r.append("%s hors d'atteinte" % nom)
		var z := c.get_global_rect()
		if z.position.x < fenetre.position.x or z.end.x > fenetre.end.x:
			r.append("%s déborde (%.0f à %.0f)" % [nom, z.position.x, z.end.x])
	return r


func _test_parcours() -> Array:
	var car := jeu.get_meta("carriere") as Carriere
	var t := Tuning.de(jeu)
	Partie.argent = 60000.0
	var fenetre := get_window()
	var taille := fenetre.size
	fenetre.size = Vector2i(1280, 800)
	fenetre.content_scale_factor = Reglages.ECHELLES[1]
	Reglages.manette_active = true
	var s := jeu.get_node("PartieADeux") as PartieADeux
	var image := {"zid": "garage5", "nom": "Garage", "hote": "Léa", "compte": 25000.0, "pct": 40.0, "sal_h": 1000.0, "sal_g": 0.0, "pret": 100000.0,
		"dist": {"benefice": 10000.0, "is": 1500.0, "deja": 0.0, "dist": 8500.0, "payable": 8500.0}, "prop": {"n": 1.0, "par": "h", "txt": "un salaire"}, "ops": []}
	ConstructeurBE.fichier = "user://test_manette_constructeur.json"
	var marque := ConstructeurBE.fonder_a_part({"y": 1950, "diff": "nor", "co": "Essai"})
	marque.G.spd = 0.0
	var ecrans := {
		"concession": func() -> Panneau: return PanneauxConcession.ouvrir(car, Vitrines.liste()[0].id),
		"confirmer": func() -> Panneau: return PanneauxConcession.confirmer(car, Vitrines.liste()[0].id, Concessions.catalogue(Vitrines.liste()[0].id)[0], "credit", 0),
		"carte": func() -> Panneau: return Carte.instance.ouvrir_grande_carte(),
		"choix d'une concession": func() -> Panneau: return Carte.instance.choisir_concession(),
		"tuning": func() -> Panneau: return PanneauxTuning.menu(t, "tune1"),
		"banc": func() -> Panneau: return PanneauxTuning.banc(t),
		"constructeur, fondation": func() -> Panneau: return ConstructeurBE.fondation(car),
		"constructeur, siège": func() -> Panneau: return EcranMarque.ouvrir(car, 0, marque),
		"constructeur, conception": func() -> Panneau:
			marque.concevoir()
			marque.G.wiz.max = 6
			return EcranConception.ouvrir(car, marque),
		"constructeur, chiffres": func() -> Panneau:
			var ec := EcranConception.ouvrir(car, marque)
			ec._chiffres.button_pressed = true
			ec._etat()
			return ec,
		"constructeur, journal": func() -> Panneau: return JournalBE.ouvrir(EcranMarque.ouvrir(car, 0, marque), {"id": "m1", "name": "Essai", "price": 9000.0, "snap": marque.S.duplicate(true), "met": marque.mesurer(marque.moteur, marque.vehicule),
			"press": {"q": 1, "y": 1950, "avg": 13.0, "seg": "Familiale", "list": [{"mag": "L'Essai Auto", "note": 14.0, "txt": "", "pros": ["un moteur souple", "un prix serré"], "cons": ["un coffre étroit"]}, {"mag": "Route Libre", "note": 12.0, "txt": "", "pros": [], "cons": ["une finition légère", "des freins faibles"]}]}}),
		"proposer": func() -> Panneau: return PanneauxReseau.proposer_achat(s, "garage5"),
		"répondre": func() -> Panneau: return PanneauxReseau.repondre_achat(s, "garage5", 20000.0),
		"compte à deux": func() -> Panneau:
			s.associes.societes["garage5"] = image
			var p := PanneauxReseau.garage(s, "garage5")
			s.associes.societes.clear()
			return p,
	}
	var fautes: Array[String] = []
	var vus := 0
	for nom: String in ecrans:
		var p: Panneau = ecrans[nom].call()
		await _images(6)
		for i in maxi(1, p.nombre_onglets()):
			if p is EcranConception:
				p.choisir_onglet(i)           # LB / RB ne font pas le tour : seulement les étapes atteintes
				await _images(3)
			elif i > 0:
				await _presser(JOY_BUTTON_RIGHT_SHOULDER)
				await _images(3)
			vus += 1
			for d in _defauts(p):
				fautes.append("%s%s : %s" % [nom, " (onglet %d)" % (i + 1) if p.nombre_onglets() > 1 else "", d])
		Interface.fermer_tout()
		await _images(2)
	fenetre.content_scale_factor = 1.0
	fenetre.size = taille
	DirAccess.remove_absolute(ProjectSettings.globalize_path(ConstructeurBE.fichier))
	ConstructeurBE.fichier = ConstructeurBE.FICHIER
	Reglages.manette_active = false
	return [fautes.is_empty() and vus >= 25, "%d écrans%s" % [vus, "" if fautes.is_empty() else " ; " + " | ".join(fautes.slice(0, 12))]]


func _test_carte() -> Array:
	var r := {}
	var c := Carte.instance
	await _presser(JOY_BUTTON_DPAD_DOWN)
	var p := Interface.panneau_actif() as Panneau
	r.ouverte = p != null and p.titre == "Carte" and _focus() == c.grande
	r.aide = p != null and "Stick G" in p._lbl_sous_titre.text
	var x := c.grande.centre.x
	_axe(JOY_AXIS_LEFT_X, 1.0)
	await _images(20)
	_axe(JOY_AXIS_LEFT_X, 0.0)
	r.stick = c.grande.centre.x > x + 20.0 and _focus() == c.grande
	var e := c.grande.echelle
	_axe(JOY_AXIS_TRIGGER_RIGHT, 1.0)
	await _images(20)
	_axe(JOY_AXIS_TRIGGER_RIGHT, 0.0)
	r.zoom = c.grande.echelle > e * 1.2
	# viser un lieu et y aller
	c.grande.centre = Monde.zone("tune1").porte + Vector2(2, 1)
	r.vise = c.grande.lieu_vise() == "tune1"
	var plan := FileAccess.get_file_as_string("res://scripts/carte/plan_carte.gd")
	r.mire = plan.get_slice("func _draw()", 1).get_slice("\nfunc ", 0).contains("_mire()")
	await _presser(JOY_BUTTON_A)
	r.repere = c.cible is String and c.cible == "tune1"
	c.definir_repere(null)
	# la croix descend aux boutons, sans refermer la carte
	await _presser(JOY_BUTTON_DPAD_DOWN)
	r.croix = Interface.panneau_actif() == p and _focus() is Button
	await _presser(JOY_BUTTON_B)
	r.fermee = Interface.panneau_actif() == null
	Reglages.manette_active = false
	return [r.values().all(func(b: bool) -> bool: return b), str(r)]


func _test_tuning() -> Array:
	var r := {}
	var t := Tuning.de(jeu)
	Partie.argent = 60000.0
	var p := PanneauxTuning.menu(t, "tune2")
	var m: MenuTuning = p.get_meta("menu")
	await _images(6)
	var dedans := func() -> bool: return _focus() is Button and p._onglets.get_current_tab_control().is_ancestor_of(_focus())
	r.depart = dedans.call()
	p.montrer_onglet("Style")
	await _images(3)
	# le deuxième « Voir » de l'onglet : après l'essai, on est toujours dessus
	var voir: Array = m._zones["Style"].find_children("*", "Button", true, false).filter(func(b: Button) -> bool: return b.text == "Voir" and not b.disabled)
	(voir[2] as Button).grab_focus()
	var rang: int = m._zones["Style"].find_children("*", "Button", true, false).find(voir[2])
	await _presser(JOY_BUTTON_A)
	r.essai = _focus() is Button and (_focus() as Button).text == "Masquer" and m._zones["Style"].find_children("*", "Button", true, false).find(_focus()) == rang
	await _presser(JOY_BUTTON_RIGHT_SHOULDER)
	await _images(3)
	r.onglet = p._onglets.get_tab_title(p.onglet_courant()) == "Peinture" and dedans.call()
	var pastilles: Array = m._zones["Peinture"].find_children("*", "Button", true, false).filter(func(b: Button) -> bool: return b.has_meta("couleur"))
	(pastilles[3] as Button).grab_focus()
	var couleur: int = pastilles[3].get_meta("couleur")
	await _presser(JOY_BUTTON_A)
	r.couleur = int(m.peinture.c) == couleur and _focus() is Button and _focus().get_meta("couleur", -1) == couleur
	var a := m.apercu._but.x
	_axe(JOY_AXIS_RIGHT_X, 1.0)
	await _images(20)
	_axe(JOY_AXIS_RIGHT_X, 0.0)
	r.tourne = m.apercu._but.x > a + 0.3
	Interface.fermer_tout()
	Reglages.manette_active = false
	return [r.values().all(func(b: bool) -> bool: return b), str(r)]


func _test_achats() -> Array:
	var r := {}
	var car := jeu.get_meta("carriere") as Carriere
	var s := jeu.get_node("PartieADeux") as PartieADeux
	Partie.argent = 90000.0
	var cid: String = Vitrines.liste()[0].id
	PanneauxConcession.confirmer(car, cid, Concessions.catalogue(cid)[0], "cash", 0)
	await _images(4)
	r.voiture = _focus() is Button and (_focus() as Button).text == "Annuler"
	Interface.fermer_tout()
	await _images(2)
	var p := PanneauxReseau.repondre_achat(s, "garage5", 20000.0)
	await _images(4)
	var champ := _focus() as LineEdit
	r.champ = champ != null
	# A sur la case n'accepte rien ; la croix en sort et atteint « + 1 000 € »
	await _presser(JOY_BUTTON_A)
	r.rien = Interface.panneau_actif() == p
	var somme := int(champ.text) if champ else 0
	await _presser(JOY_BUTTON_DPAD_DOWN)
	r.sort = _focus() is Button
	for b in p.boutons():
		if b.text == "− 1 000 €":
			b.grab_focus()
	await _presser(JOY_BUTTON_A)
	r.moins = champ != null and int(champ.text) == somme - 1000
	await _presser(JOY_BUTTON_B)
	r.refuse = Interface.panneau_actif() == null and Partie.argent == 90000.0
	Reglages.manette_active = false
	return [r.values().all(func(b: bool) -> bool: return b), str(r)]


func _test_boutons() -> Array:
	var r := {}
	jeu.descendre()
	await _images(3)
	await _presser(JOY_BUTTON_B)
	var p := Interface.panneau_actif() as Panneau
	r.carriere = p != null
	await _presser(JOY_BUTTON_B)
	await _images(3)
	r.fermee = Interface.panneau_actif() == null
	jeu.menu.ouvrir()
	await _images(3)
	await _presser(JOY_BUTTON_B)
	await _images(3)
	r.menu = not jeu.menu.ouvert and Interface.panneau_actif() == null
	# A sur « Fermer » : la fenêtre se ferme, et ne se rouvre pas
	var q := Panneau.creer("Essai")
	var n := [0]
	q.bouton_pied("Valider", func() -> void:
		n[0] += 1
		q.fermer(), true)
	Interface.ouvrir(q)
	await _images(4)
	await _presser(JOY_BUTTON_A)
	await _images(3)
	r.valide = n[0] == 1 and Interface.panneau_actif() == null
	# une deuxième manette commande aussi
	var ev := InputEventJoypadButton.new()
	ev.device = 1
	ev.button_index = JOY_BUTTON_DPAD_DOWN
	ev.pressed = true
	Input.parse_input_event(ev)
	await _images(2)
	r.autre_manette = Interface.panneau_actif() != null
	ev = ev.duplicate()
	ev.pressed = false
	Input.parse_input_event(ev)
	Interface.fermer_tout()
	jeu.monter(jeu.voiture)
	await _images(3)
	var vue: String = jeu.camera.mode
	Interface.ouvrir(Panneau.creer("Au volant"))
	await _images(3)
	await _presser(JOY_BUTTON_B)
	await _images(3)
	r.vue = jeu.camera.mode == vue and Interface.panneau_actif() == null
	Reglages.manette_active = false
	return [r.values().all(func(b: bool) -> bool: return b), str(r)]
