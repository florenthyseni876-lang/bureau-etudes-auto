extends SuiteTests
## Manette et Steam Deck (1280 × 800, interface agrandie) sur les écrans récents : concessions, carte, personnalisation, achat à deux.
## Les boutons sont vraiment appuyés (événements de manette), rien n'est appelé à la place du joueur.


func tests() -> Array:
	return [
		["Tous les boutons s'atteignent à la croix et tiennent dans la fenêtre : concessions, carte, tuning, achat à deux", _test_parcours],
		["Stick gauche : mêmes pas que la croix, répétés si on le tient, sans rien valider", _test_stick],
		["Stick précis : courbe continue du bord de la zone morte jusqu'à fond, regard à pied, baissé et au volant ; réglage gardé", _test_precis],
		["Grande carte : stick, gâchettes, mire ; la croix passe aux boutons sans fermer ; B ferme", _test_carte],
		["Tuning : la sélection reste en place après un essai ou une couleur ; LB / RB arrivent dans l'onglet", _test_tuning],
		["Écrans bâtis au fil des images : même contenu que bâtis d'un coup, un bouton choisi dès l'ouverture, sélection gardée", _test_au_fil],
		["B ferme une fenêtre ou le menu sans rouvrir « Ma carrière » ni changer de vue ; A valide ; toute manette compte", _test_boutons],
		["Achats : le premier bouton sous le pouce n'engage pas d'argent ; apport réglé sans clavier", _test_achats],
		["Vues rapprochées, tuning : roues, dessous, moteur, habitacle, carrosserie : tout se fait à la manette, sans souris", _test_vues_tuning],
		["Vues rapprochées, atelier : croix haut, gestes tenus (verser l'huile), LB / RB, B", _test_vues_atelier],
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
		for x: Array in [[SIDE_TOP, Vector2i(0, -1)], [SIDE_BOTTOM, Vector2i(0, 1)], [SIDE_LEFT, Vector2i(-1, 0)], [SIDE_RIGHT, Vector2i(1, 0)]]:
			c.grab_focus()
			await get_tree().process_frame
			pile.append(_focus() if p._naviguer(x[1]) else c.find_valid_focus_neighbor(x[0]))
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
	car.c.coin = true
	car.embaucher("patron")
	for i in 3:
		(car.employes.G("garage1").cv as Array).append(ReglesEmployes.cv(car.employes.rnd, "garage1", "mecanicien", 0.5, "cvm%d" % i, Partie.jour))
	car.employes.embaucher("garage1", "cvm2", 2100.0)
	var clients: Array[Dictionary] = []
	for tpl: String in ["vidange", "batterie"]:
		clients.append(jeu.atelier.faire_venir_client(true, {"tpl": tpl, "mdl": "clio4"}, "garage1"))
		clients[-1].etat = "accueil"
	var rendue := jeu.atelier.faire_venir_client(true, {"tpl": "plaq_av", "mdl": "p208", "rend": false}, "garage1")
	jeu.atelier.accepter(rendue)
	rendue.done = {"plaq_av": 1}
	for id: String in ["bougies", "batterie", "pneus"]:
		rendue.parts[id] = {"u": 70, "u0": 70}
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
		"comptoir du patron": func() -> Panneau: return PanneauxAtelier.comptoir(jeu.atelier, "garage1"),
		"comptoir du patron employé ailleurs": func() -> Panneau:
			car.embaucher("ventoux")
			jeu.atelier.deposer("garage1")
			var p := PanneauxAtelier.comptoir(jeu.atelier, "garage1")
			car.embaucher("patron")
			return p,
		"comptoir, deux clients": func() -> Panneau: return PanneauxAtelier.comptoir(jeu.atelier, "garage1", clients[1].id),
		"rendre la voiture": func() -> Panneau: return PanneauxAtelier.rendre(jeu.atelier, rendue),
		"rendre la voiture, pièces dépliées": func() -> Panneau:
			car.arnaque._depliees[rendue.id] = true
			return PanneauxAtelier.rendre(jeu.atelier, rendue),
		"ma carrière": func() -> Panneau: return PanneauxCarriere.carriere(car),
		"carnet": func() -> Panneau: return PanneauxAtelier.carnet(jeu.atelier),
		"jouer à deux": func() -> Panneau: return PanneauxReseau.ouvrir(s),
		"bureau du patron": func() -> Panneau: return PanneauxEmployes.bureau(car, "garage1"),
		"recruter": func() -> Panneau: return PanneauxEmployes.recruter(car, "garage1"),
		"CV reçus": func() -> Panneau: return PanneauxEmployes.cvs(car, "garage1"),
		"fiche d'un CV": func() -> Panneau: return PanneauxEmployes.fiche_cv(car, "garage1", str(car.employes.G("garage1").cv[0].id)),
		"équipe": func() -> Panneau: return PanneauxEmployes.equipe(car, "garage1"),
		"mon garage": func() -> Panneau: return PanneauxPatron.ouvrir(car, "garage1"),
		"compte du garage": func() -> Panneau: return PanneauxCarriere.compte_garage(car, "garage1"),
		"suivi de gestion": func() -> Panneau: return PanneauxGestion.ouvrir(car, "garage1"),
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
			for d in await _defauts(p):
				fautes.append("%s%s : %s" % [nom, " (onglet %d)" % (i + 1) if p.nombre_onglets() > 1 else "", d])
		Interface.fermer_tout()
		await _images(2)
	fenetre.content_scale_factor = 1.0
	fenetre.size = taille
	DirAccess.remove_absolute(ProjectSettings.globalize_path(ConstructeurBE.fichier))
	ConstructeurBE.fichier = ConstructeurBE.FICHIER
	Reglages.manette_active = false
	return [fautes.is_empty() and vus >= 25, "%d écrans%s" % [vus, "" if fautes.is_empty() else " ; " + " | ".join(fautes.slice(0, 12))]]


func _test_stick() -> Array:
	var car := jeu.get_meta("carriere") as Carriere
	car.c.coin = true
	car.embaucher("patron")
	Reglages.manette_active = true
	var r := {}
	var chemins := []
	for stick: bool in [false, true]:
		var p := PanneauxEmployes.bureau(car, "garage1")
		await _images(6)
		var chemin := []
		for pas: Array in [[JOY_BUTTON_DPAD_UP, JOY_AXIS_LEFT_Y, -1.0], [JOY_BUTTON_DPAD_UP, JOY_AXIS_LEFT_Y, -1.0], [JOY_BUTTON_DPAD_LEFT, JOY_AXIS_LEFT_X, -1.0], [JOY_BUTTON_DPAD_LEFT, JOY_AXIS_LEFT_X, -1.0],
				[JOY_BUTTON_DPAD_RIGHT, JOY_AXIS_LEFT_X, 1.0], [JOY_BUTTON_DPAD_DOWN, JOY_AXIS_LEFT_Y, 1.0], [JOY_BUTTON_DPAD_DOWN, JOY_AXIS_LEFT_Y, 1.0]]:
			if stick:
				for x: float in [0.3, 0.6, 1.0, 0.7]:      # il avance par degrés : un seul pas
					_axe(pas[1], pas[2] * x)
					await _images(2)
				_axe(pas[1], 0.0)
				await _images(2)
			else:
				await _presser(pas[0])
			chemin.append((_focus() as Button).text if _focus() is Button else str(_focus()))
		chemins.append(chemin)
		r["ouverte_%s" % stick] = Interface.panneau_actif() == p
		Interface.fermer_tout()
		await _images(2)
	r.pareil = chemins[0] == chemins[1]
	# tenu : la liste défile
	var liste := Carte.instance.choisir_concession()
	await _images(6)
	var premier := _focus()
	_axe(JOY_AXIS_LEFT_Y, 1.0)
	await get_tree().create_timer(1.0).timeout
	_axe(JOY_AXIS_LEFT_Y, 0.0)
	await _images(2)
	r.tenu = _focus() != premier and _focus().global_position.y != premier.global_position.y and liste.is_ancestor_of(_focus())
	var ici := _focus()
	await get_tree().create_timer(0.5).timeout
	r.lache = _focus() == ici
	Interface.fermer_tout()
	Reglages.manette_active = false
	return [r.values().all(func(b: bool) -> bool: return b), "%s ; croix %s ; stick %s" % [r, chemins[0], chemins[1]]]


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


# ═══════════ Vues rapprochées ═══════════

func _vue() -> VueAtelier:
	return Interface.panneau_actif() as VueAtelier


## Le joueur à pied vise ce point, puis appuie sur la croix, vers le haut.
func _ouvrir_vue(it: Interactif, d_ou: Vector3) -> VueAtelier:
	jeu.pieton.placer(Vector3(d_ou.x, jeu.pieton.global_position.y, d_ou.z), 0.0)
	await _images(3)
	jeu.pieton.regarder(it.position())
	await _images(3)
	await _presser(JOY_BUTTON_DPAD_UP)
	await _images(36)
	return _vue()


func _fini(vue: VueAtelier) -> void:
	for k in 900:
		if not is_instance_valid(vue) or not vue.occupe():
			return
		await _images(1)


## Fait l'étape de tuning en cours à la manette seule : croix (pièce), A, A ; LB / RB quand la zone est finie. Renvoie [gestes, zones], ou ce qui bloque.
func _etape_a_la_manette(o: Dictionary) -> Array:
	var i := int(o.step)
	var n := 0
	var zones := {}
	var rien := 0
	while int(o.step) == i:
		var vue := _vue()
		if vue == null:
			return [-1, "vue fermée"]
		if vue.cibles(vue.zone).is_empty():
			await _presser(JOY_BUTTON_RIGHT_SHOULDER)
			await _images(30)
		if vue._survol == null or vue._survol.pourquoi_pas() != "":
			await _presser(JOY_BUTTON_DPAD_RIGHT)
			await _images(30)
		if vue._survol == null or vue._survol.pourquoi_pas() != "":
			rien += 1
			if rien > 14:
				return [-1, "zone « %s », %d cibles, survol : %s" % [vue.zone, vue.cibles(vue.zone).size(), vue._survol.nom if vue._survol else "rien"]]
			continue
		rien = 0
		zones[vue.zone.get_slice(":", 0)] = true
		await _presser(JOY_BUTTON_A)
		await _presser(JOY_BUTTON_A)
		if not vue.occupe():
			return [-1, "A deux fois ne lance pas le geste"]
		await _fini(vue)
		await _images(2)
		n += 1
	return [n, zones.keys()]


func _test_vues_tuning() -> Array:
	Outillage.de(jeu).pris.assign(Outillage.NOMS.keys())
	var t := Tuning.de(jeu)
	t.hasard = false
	var c := t.clients
	c.hasard = false
	jeu.atelier.arrivees_automatiques = false
	jeu.atelier.reputation = 80.0
	jeu.atelier.xp = {"preparation": 900.0, "moteur": 900.0, "liaison": 900.0, "entretien": 900.0}
	Partie.argent = 400000.0
	if jeu.mode == "volant":
		jeu.descendre()
	var vues := {}
	var textes: Array[String] = []
	var bon := true
	# [emploi, garage, élément, étapes déjà faites, côté d'où on vise]
	for cas: Array in [["prepa", "tune1", {"k": "part", "id": "sus2"}, 0, Vector3(1.9, 0, 1.3)], ["prepa", "tune1", {"k": "part", "id": "trbh"}, 1, Vector3(0.4, 0, 2.9)],
			["prepa", "tune1", {"k": "part", "id": "exh2"}, 1, Vector3(0.4, 0, -3.1)], ["prepa", "tune1", {"k": "part", "id": "ecu1"}, 0, Vector3(1.6, 0, 0.4)],
			["style", "tune2", {"k": "paint", "f": "nacre", "c": 2046602, "c2": null}, 0, Vector3(1.7, 0, 0.2)]]:
		t.carriere.embaucher(cas[0])
		var o := c.creer({"zone": cas[1], "tpl": "frpn", "model": "golfgti", "instantane": true})
		o.items = [cas[2]]
		c.accepter(o)
		for s: Dictionary in o.steps:
			if s.has("piece"):
				jeu.atelier.stock.ajouter(cas[1], Catalogues.TUNE + str(s.piece))
		for k in int(cas[3]):
			c.etape(o, k)
		var v := c.voiture_de(o)
		jeu.pieton.placer(v.to_global(cas[4]), 0.0)
		await _images(80)
		var visible: Array = jeu.interactions.liste.filter(func(i: Interactif) -> bool: return i.nom.begins_with(GestesTuning.PREFIXE) and i.est_visible())
		visible.sort_custom(func(a: Interactif, b: Interactif) -> bool: return a.position().distance_to(jeu.camera.global_position) < b.position().distance_to(jeu.camera.global_position))
		var vue := await _ouvrir_vue(visible[0], v.to_global(cas[4]))
		if vue == null:
			bon = false
			textes.append("%s : la croix n'ouvre pas la vue (visé : %s)" % [cas[2], jeu.interactions.cible.nom if jeu.interactions.cible else "rien"])
			c._partir(o)
			await _images(3)
			continue
		var pret: bool = vue._manette and vue._survol != null       # curseur déjà sur une pièce, aide de la manette
		var r := await _etape_a_la_manette(o)
		bon = bon and pret and int(r[0]) > 0
		if int(r[0]) > 0:
			for z: String in r[1]:
				vues[z] = true
		textes.append("%s : %s" % [cas[2].get("id", "peinture"), r if int(r[0]) < 0 else "%d gestes" % r[0]])
		if _vue():
			await _presser(JOY_BUTTON_B)
			await _images(3)
		bon = bon and not Interface.bloque_le_jeu() and jeu.camera.mode == "pieton"
		Interface.fermer_tout()
		c._partir(o)
		await _images(3)
	return [bon and vues.size() == 5, "%s ; zones %s ; B ramène à pied : %s" % [" ; ".join(textes), ", ".join(vues.keys()), not Interface.bloque_le_jeu()]]


func _test_vues_atelier() -> Array:
	var a := jeu.atelier
	Outillage.de(jeu).pris.assign(Outillage.NOMS.keys())
	a.arrivees_automatiques = false
	(jeu.get_meta("carriere") as Carriere).embaucher("meca")
	a.xp = {"freinage": 200.0, "moteur": 200.0, "entretien": 200.0}
	if jeu.mode == "volant":
		jeu.descendre()
	var o := a.faire_venir_client(true, {"tpl": "vidange", "mdl": "clio4"})
	await _images(2)
	a.accepter(o)
	var v := a.voiture_de(o)
	v.placer(jeu.garage.pont.global_position, jeu.garage.pont.global_rotation.y)
	await _images(3)
	o.st.capot = 1
	a.e.merge({"fournitures": true, "bac": "range", "bac_vide": true, "bouchon": "serre", "coule": false, "vidange": 1.0, "filtre": "neuf", "remplissage_ouvert": true, "entonnoir": true, "verse": 1.0}, true)
	await _images(12)
	var g := a.gestes_de(o) as GestesVidange
	var goulot := g.point("remplissage").global_position
	var b := v.global_transform.basis
	var points := jeu.interactions.liste.filter(func(i: Interactif) -> bool: return i.nom.ends_with(":verser") and i.est_visible())
	if points.is_empty():
		return [false, "pas de geste « verser »"]
	var vue := await _ouvrir_vue(points[0], goulot + b.z * 1.5 + b.x * 0.4)
	if vue == null:
		return [false, "la croix n'ouvre pas la vue (visé : %s)" % (jeu.interactions.cible.nom if jeu.interactions.cible else "rien")]
	# croix droite : fait le tour des pièces ; toutes finissent sous le curseur
	var vues := {}
	for k in vue.cibles(vue.zone).size():
		await _presser(JOY_BUTTON_DPAD_RIGHT)
		await _images(30)
		if vue._survol:
			vues[vue._survol.nom] = true
	var toutes: bool = vues.size() == vue.cibles(vue.zone).size()
	for k in 8:
		if vue._survol and vue._survol.nom.ends_with(":verser"):
			break
		await _presser(JOY_BUTTON_DPAD_RIGHT)
		await _images(30)
	# A tenu : l'huile coule ; relâché : elle s'arrête
	var avant := float(a.e.verse)
	var ev := InputEventJoypadButton.new()
	ev.button_index = JOY_BUTTON_A
	ev.pressed = true
	Input.parse_input_event(ev)
	await _images(60)
	var pendant := float(a.e.verse)
	ev = ev.duplicate()
	ev.pressed = false
	Input.parse_input_event(ev)
	await _images(4)
	var apres := float(a.e.verse)
	await _images(20)
	var verse: bool = pendant > avant + 0.05 and is_equal_approx(float(a.e.verse), apres) and not vue.occupe()
	# sticks et gâchettes, en vrais événements
	var az := vue.azimut
	var dist := vue.distance
	var cur := vue._curseur
	_axe(JOY_AXIS_RIGHT_X, 1.0)
	_axe(JOY_AXIS_TRIGGER_RIGHT, 1.0)
	_axe(JOY_AXIS_LEFT_X, -1.0)
	await _images(12)
	for x: JoyAxis in [JOY_AXIS_RIGHT_X, JOY_AXIS_TRIGGER_RIGHT, JOY_AXIS_LEFT_X]:
		_axe(x, 0.0)
	await _images(2)
	var sticks: bool = absf(vue.azimut - az) > 0.2 and vue.distance < dist and vue._curseur.x < cur.x
	await _presser(JOY_BUTTON_B)
	await _images(3)
	var pied: bool = not Interface.bloque_le_jeu() and jeu.camera.mode == "pieton"
	return [toutes and verse and sticks and pied, "%d pièces à la croix (%s) ; A tenu : %.2f → %.2f L, arrêt au relâcher %s ; sticks et gâchettes %s ; B : à pied %s" % [vues.size(), toutes, avant, pendant, verse, sticks, pied]]


## Textes d'un onglet, dans l'ordre.
static func _textes(o: Node) -> Array:
	return o.find_children("*", "", true, false).filter(func(n: Node) -> bool: return n is Label or n is Button or n is RichTextLabel).map(func(n: Node) -> String: return str(n.get("text")))


## Le jeu bâtit les écrans au fil des images ; les autres tests les veulent d'un coup. Ici les deux, comparés onglet par onglet.
func _test_au_fil() -> Array:
	var car := jeu.get_meta("carriere") as Carriere
	car.embaucher("patron")
	Partie.argent = 200000.0
	for i in 3:
		jeu.atelier.faire_venir_client(true)
	var ecrans := {
		"carnet": func() -> void: Carnet.ouvrir(jeu),
		"carrière": func() -> void: PanneauxCarriere.carriere(car),
		"biens": func() -> void: PanneauxImmo.mes_biens(car),
		"concession": func() -> void: PanneauxConcession.ouvrir(car, Vitrines.liste()[0].id),
		"magasin": func() -> void: PanneauxMagasin.ouvrir(car),
		"tuning": func() -> void: PanneauxTuning.menu(Tuning.de(jeu), "tune1"),
		"gestion": func() -> void: PanneauxGestion.ouvrir(car, "garage1"),
		"patron": func() -> void: PanneauxPatron.ouvrir(car, "garage1"),
	}
	var ecarts := []
	var sans_choix := []
	var attente := 0
	for nom: String in ecrans:
		var vus := []
		for d_un_coup: bool in [true, false]:
			Panneau.immediat = d_un_coup
			ecrans[nom].call()
			var p := Interface.panneau_actif() as Panneau
			var l := []
			for i in maxi(1, p.nombre_onglets()):
				if p.nombre_onglets() > 0:
					p.choisir_onglet(i)
				await _images(3)
				var f := jeu.get_viewport().gui_get_focus_owner()
				if f == null or not p.is_ancestor_of(f) or not f.is_visible_in_tree():
					sans_choix.append("%s %d" % [nom, i])
				while not d_un_coup and p.reste_a_batir() and attente < 3000:
					attente += 1
					await _images(1)
				l.append(_textes(p._onglets.get_current_tab_control() if p.nombre_onglets() > 0 else p._corps))
				if f != jeu.get_viewport().gui_get_focus_owner():
					sans_choix.append("%s %d : la sélection a bougé" % [nom, i])
			vus.append(l)
			Interface.fermer_tout()
			await _images(3)
		if vus[0] != vus[1]:
			ecarts.append(nom)
	# tuning : la sélection au fond de la liste revient à sa place après un essai
	Panneau.immediat = false
	PanneauxTuning.menu(Tuning.de(jeu), "tune1")
	var m := Interface.panneau_actif() as Panneau
	await _images(3)
	m.choisir_onglet(1)
	m.terminer()
	var z := m._onglets.get_current_tab_control()
	var b := z.find_children("*", "Button", true, false)
	var rang := b.size() - 1
	while rang > 0 and ((b[rang] as Button).disabled or (b[rang] as Button).text != "Voir"):
		rang -= 1
	(b[rang] as Button).grab_focus()
	(b[rang] as Button).pressed.emit()
	await _images(3)
	var garde: bool = rang > 3 and z.find_children("*", "Button", true, false).find(jeu.get_viewport().gui_get_focus_owner()) == rang
	Interface.fermer_tout()
	Panneau.immediat = true
	var ok: bool = ecarts.is_empty() and sans_choix.is_empty() and garde and attente > 0
	return [ok, "%d écrans, contenus différents : %s ; sans bouton choisi : %s ; sélection gardée au rang %d %s ; %d images d'attente" % [ecrans.size(), ecarts, sans_choix, rang, garde, attente]]


func _stick_droit(x: float, y: float) -> void:
	for a: Array in [[JOY_AXIS_RIGHT_X, x], [JOY_AXIS_RIGHT_Y, y]]:
		var ev := InputEventJoypadMotion.new()
		ev.axis = a[0]
		ev.axis_value = a[1]
		Input.parse_input_event(ev)
	await _images(2)


func _test_precis() -> Array:
	var r := {}
	var avant := Reglages.stick_precis
	r.allume = avant
	# la courbe : 0 au bord, monotone, sans saut, la même vitesse à fond, la direction gardée
	var l := 0.0
	r.continue = Reglages.courbe_stick(Vector2(0.15, 0.0), 0.15).length() < 0.00001 and Reglages.courbe_stick(Vector2(0.151, 0.0), 0.15).length() < 0.001
	r.a_fond = Reglages.courbe_stick(Vector2(0.0, -1.0), 0.15).is_equal_approx(Vector2(0.0, -1.0))
	r.monotone = true
	for i in range(1, 101):
		var s := Vector2.from_angle(0.6) * (i / 100.0)
		var c := Reglages.courbe_stick(s, 0.15)
		r.monotone = r.monotone and c.length() >= l and c.length() - l < 0.025 and (c == Vector2.ZERO or absf(c.angle_to(s)) < 0.0001)
		l = c.length()
	# dans le jeu : vitesse du regard mesurée, à pied debout et baissé, puis au volant ; le réglage éteint rend l'ancienne
	if jeu.mode == "volant":
		jeu.descendre()
	var vitesse := func(x: float) -> float:
		await _stick_droit(x, 0.0)
		var de := jeu.pieton.rotation.y
		await _images(20)
		var tourne := absf(wrapf(jeu.pieton.rotation.y - de, -PI, PI)) * 3.0
		await _stick_droit(0.0, 0.0)
		return tourne
	Reglages.stick_precis = true
	var lente: float = await vitesse.call(0.3)
	var fond: float = await vitesse.call(1.0)
	jeu.pieton.accroupi = true
	var baisse: float = await vitesse.call(0.3)
	jeu.pieton.accroupi = false
	Reglages.stick_precis = false
	var brute: float = await vitesse.call(0.3)
	var fond_brut: float = await vitesse.call(1.0)
	r.a_pied = lente > 0.0 and lente < brute * 0.35 and absf(baisse - lente) < 0.02 and absf(fond - fond_brut) < 0.05
	jeu.monter(jeu.voiture)
	await _images(4)
	var orbite := func() -> float:
		jeu.camera._orbite = Vector2.ZERO
		await _stick_droit(0.35, 0.0)
		await _images(20)
		var o := absf(jeu.camera._orbite.x)
		await _stick_droit(0.0, 0.0)
		return o
	var o_brut: float = await orbite.call()
	Reglages.stick_precis = true
	var o_precis: float = await orbite.call()
	r.au_volant = o_precis > 0.0 and o_precis < o_brut * 0.45
	jeu.descendre()
	# gardé en mémoire
	Reglages.stick_precis = false
	Reglages.enregistrer()
	Reglages.stick_precis = true
	Reglages.charger()
	r.garde = not Reglages.stick_precis
	Reglages.stick_precis = avant
	Reglages.enregistrer()
	return [r.values().all(func(x: bool) -> bool: return x), "%s ; à pied, poussée de 30 %% : %.1f degrés par seconde au lieu de %.1f ; à fond %.0f et %.0f" % [r, rad_to_deg(lente), rad_to_deg(brute), rad_to_deg(fond), rad_to_deg(fond_brut)]]
