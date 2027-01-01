extends SuiteTests
## Tests du lot 14 (sans boutique) : sauvegarde sûre et compatible avec une synchronisation en ligne, succès, menu principal,
## crédits, manette.


func tests() -> Array:
	return [
		["Sauvegarde : fichier abîmé, coupure, version plus récente, nouvelle partie", _test_sauvegarde],
		["Succès : déblocage par le jeu, paliers, mémoire hors de la partie, boutique", _test_succes],
		["Menu principal : jeu en pause, continuer, réglages, crédits, Échap", _test_menu],
		["Conversion d'une ancienne partie : l'originale est gardée, une fois, et part avec la partie", _test_copie_conversion],
		["Nom et version : un seul endroit, dits au menu et dans les réglages ; le dossier du joueur ne dépend pas du nom", _test_nom_version],
		["Essai de fluidité : quatre lieux, calculs justes, partie intacte, arrêt en route, refus", _test_fluidite],
		["Signaler un problème : copie sans rien de personnel, une seule proposition après un arrêt brutal", _test_signalement],
		["Démarrage : le moteur prépare ses programmes pour la qualité du joueur, même après un fichier abîmé", _test_rendu_accorde],
		["Nouvelle partie : les matières de l'ancienne sont gardées le temps du passage", _test_matieres_gardees],
		["Petit écran et Steam Deck : interface agrandie, premier lancement", _test_deck],
		["Version publique : pas de mode administrateur", _test_publique],
		["Manette : noms des boutons, retour au clavier", _test_manette],
		["Ligne des touches : entière au début, trois au plus quand les essentielles sont sues, entière si on le demande ; retenue d'une fois à l'autre ; manette inchangée", _test_ligne_touches],
		["Manette : chaque panneau du menu se parcourt sans souris", _test_focus],
		["Premier lancement : qualité conseillée selon la carte graphique, un cran de moins en 4K", _test_carte_graphique],
	]


const F := "user://test_plateforme.json"


func _nettoyer() -> void:
	for n: String in [F, F + ".bak", F + ".tmp", F + ".v1", F + ".v2", F.get_basename() + "_precedente.json", F.get_basename() + "_illisible.json", F.get_basename() + "_illisible.json.bak"]:
		if FileAccess.file_exists(n):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(n))


func _test_copie_conversion() -> Array:
	var r := {}
	var vrai := Sauvegarde.fichier
	Sauvegarde.fichier = F
	_nettoyer()
	var ancien := '{"version":2,  "partie":{"argent":321.0,"jour":5}, "sections":{"atelier":{"hist":[{"voiture":"Renault Clio IV"}]}}}'
	var poser := func(t: String) -> void:
		var f := FileAccess.open(F, FileAccess.WRITE)
		f.store_string(t)
		f.close()
	poser.call(ancien)
	r.resume_ne_touche_rien = Sauvegarde.resume().argent == 321.0 and not FileAccess.file_exists(F + ".v2")
	r.chargee = Sauvegarde.charger() and Partie.argent == 321.0
	for i in 3:
		Sauvegarde.sauvegarder()
	r.bak_convertie = int(Sauvegarde.lire_fichier(F + ".bak").version) == Sauvegarde.VERSION
	r.gardee = FileAccess.get_file_as_string(F + ".v2") == ancien
	poser.call(ancien.replace("321.0", "9.0"))            # une autre partie de la même version : la première copie reste
	Sauvegarde.charger()
	r.jamais_ecrasee = FileAccess.get_file_as_string(F + ".v2") == ancien
	Sauvegarde.sauvegarder()
	Sauvegarde.effacer()
	r.partie_avec = not FileAccess.file_exists(F + ".v2") and not Sauvegarde.existe()
	Partie.argent = 1.0
	Sauvegarde.sauvegarder()
	Sauvegarde.charger()
	r.pas_pour_rien = range(1, Sauvegarde.VERSION + 1).all(func(v: int) -> bool: return not FileAccess.file_exists(Sauvegarde.copie_de_version(F, v)))
	_nettoyer()
	Sauvegarde.fichier = vrai
	return [r.values().all(func(b: bool) -> bool: return b), str(r)]


func _test_sauvegarde() -> Array:
	var r := {}
	var vrai := Sauvegarde.fichier
	Sauvegarde.fichier = F
	_nettoyer()
	r.rien = not Sauvegarde.existe() and Sauvegarde.resume().is_empty() and not Sauvegarde.charger()
	Partie.argent = 111.0
	r.ecrite = Sauvegarde.sauvegarder() and not FileAccess.file_exists(F + ".tmp")
	Partie.argent = 222.0
	Sauvegarde.sauvegarder()
	r.copie = JSON.parse_string(FileAccess.get_file_as_string(F + ".bak")).partie.argent == 111.0
	# fichier coupé au milieu : la copie d'avant prend le relais
	var f := FileAccess.open(F, FileAccess.WRITE)
	f.store_string('{"version": 2, "partie": {"arg')
	f.close()
	Partie.argent = 0.0
	r.abimee = Sauvegarde.charger() and Partie.argent == 111.0 and Sauvegarde.resume().argent == 111.0
	# fichier disparu entre deux échanges : la copie suffit
	DirAccess.remove_absolute(ProjectSettings.globalize_path(F))
	r.disparue = Sauvegarde.existe() and Sauvegarde.charger()
	# partie d'une version plus récente (autre ordinateur) : ni chargée, ni écrasée
	Sauvegarde.ecrire_fichier(F, JSON.stringify({"version": Sauvegarde.VERSION + 1, "partie": {"argent": 9999.0}}))
	Partie.argent = 5.0
	r.recente = not Sauvegarde.charger() and Partie.argent == 5.0 and not Sauvegarde.sauvegarder() and Sauvegarde.lire_fichier(F).partie.argent == 9999.0
	Sauvegarde.trop_recente = false
	# nouvelle partie : l'ancienne est rangée à côté
	Sauvegarde.mettre_de_cote()
	r.rangee = not Sauvegarde.existe() and Sauvegarde.lire_fichier(F.get_basename() + "_precedente.json").partie.argent == 9999.0
	# partie et copie abîmées : gardées à côté, l'enregistrement de la partie neuve ne les efface pas
	for x: String in [F, F + ".bak"]:
		f = FileAccess.open(x, FileAccess.WRITE)
		f.store_string("abîmé " + x)
		f.close()
	r.illisible = not Sauvegarde.charger() and Sauvegarde.sauvegarder() and Sauvegarde.sauvegarder() and Sauvegarde.sauvegarder() \
		and FileAccess.get_file_as_string(F.get_basename() + "_illisible.json") == "abîmé " + F and FileAccess.get_file_as_string(F.get_basename() + "_illisible.json.bak") == "abîmé " + F + ".bak"
	# écriture coupée juste avant l'échange, le reste abîmé : elle sert
	f = FileAccess.open(F + ".tmp", FileAccess.WRITE)
	f.store_string(JSON.stringify({"version": Sauvegarde.VERSION, "partie": {"argent": 77.0}}))
	f.close()
	for x: String in [F, F + ".bak"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(x))
	r.provisoire = Sauvegarde.lire_fichier(F).partie.argent == 77.0
	# seule la copie reste : « nouvelle partie » la range aussi
	DirAccess.rename_absolute(ProjectSettings.globalize_path(F + ".tmp"), ProjectSettings.globalize_path(F + ".bak"))
	Sauvegarde.mettre_de_cote()
	r.copie_rangee = Sauvegarde.lire_fichier(F.get_basename() + "_precedente.json").partie.argent == 77.0
	r.date = MenuPrincipal._date("2026-12-22 14:05:10") == "22/12/2026 à 14:05"
	_nettoyer()
	Sauvegarde.fichier = vrai
	return [r.values().all(func(b: bool) -> bool: return b), str(r)]


class Boutique extends Plateforme:
	var recus: Array[String] = []
	func debloquer(id: String) -> void:
		recus.append(id)


func _test_succes() -> Array:
	var r := {}
	var s := jeu.get_node("Succes") as Succes
	s.fichier = F
	_nettoyer()
	s._etat = {}
	s._regions = {}
	var b := Boutique.new()
	s.plateforme = b
	# identifiants acceptés par les boutiques : majuscules, chiffres, soulignés ; textes complets
	var motif := RegEx.create_from_string("^[A-Z][A-Z0-9_]{2,40}$")
	r.catalogue = Succes.CATALOGUE.size() >= 15 and Succes.CATALOGUE.keys().all(func(id: String) -> bool:
		return motif.search(id) != null and Succes.CATALOGUE[id][0].length() in range(3, 40) and Succes.CATALOGUE[id][1].ends_with("."))
	# une vraie vidange rendue par l'atelier passe par l'événement
	Partie.emettre("atelier:voiture_rendue", {"travaux": ["huile", "filtre_huile"], "note": 5})
	r.vidange = b.recus == ["PREMIERE_VOITURE", "PREMIERE_VIDANGE", "CINQ_ETOILES"]
	for i in 24:
		Partie.emettre("atelier:voiture_rendue", {"travaux": ["pneus"], "note": 3})
	r.palier = s.acquis("VOITURES_25") and s.valeur("VOITURES_100") == 25 and b.recus.size() == 4
	Partie.emettre("carriere:emploi", {"id": "apprenti"})
	r.apprenti = not s.acquis("MECANICIEN") and not s.acquis("GRANDE_MAISON")
	Partie.emettre("carriere:emploi", {"id": "ventoux"})
	Partie.emettre("carriere:diplome", {"id": "cap"})
	Partie.emettre("police:avis", {"coopere": false})
	r.carriere = s.acquis("GRANDE_MAISON") and s.acquis("CAP") and not s.acquis("INGENIEUR") and not s.acquis("CONTROLE")
	Partie.argent = 10000.0
	jeu.voiture.kilometres = 42.0
	s.mesurer()
	r.mesures = s.acquis("EPARGNE") and s.valeur("KM_100") == 42 and not s.acquis("KM_100")
	# garage possédé : lu dans la vraie carrière
	(jeu.get_meta("carriere") as Carriere).c.coin = true
	s._nouveau_jour(2)
	r.garage = s.acquis("GARAGE") and s.valeur("GARAGES_3") == 1
	# relus dans une autre partie, et redits à la boutique
	s.ecrire()
	var s2 := Succes.new()
	s2.fichier = F
	var b2 := Boutique.new()
	s2.plateforme = b2
	s2.lire()
	r.memoire = s2.acquis("PREMIERE_VIDANGE") and s2.valeur("KM_100") == 42 and b2.recus.size() == b.recus.size()
	s2.free()
	r.une_fois = b.recus.size() == b.recus.reduce(func(d: Dictionary, x: String) -> Dictionary: d[x] = true; return d, {}).size()
	# mode administrateur, même coupé ensuite : plus de succès dans cette partie, et la sauvegarde s'en souvient
	var n := b.recus.size()
	var c := (jeu.get_meta("carriere") as Carriere).c
	c.admin = true
	Partie.emettre("carriere:diplome", {"id": "ing"})
	c.admin = false
	Partie.emettre("atelier:occasion_vendue", {})
	var section: Dictionary = Sauvegarde.vers_dictionnaire().sections.plateforme
	r.admin = b.recus.size() == n and section.essais == true
	_nettoyer()
	return [r.values().all(func(x: bool) -> bool: return x), "%s ; %d succès au catalogue, débloqués : %s" % [r, Succes.CATALOGUE.size(), ", ".join(b.recus)]]


func _echap() -> void:
	var ev := InputEventAction.new()
	ev.action = "menu"
	ev.pressed = true
	Input.parse_input_event(ev)
	for i in 3:
		await get_tree().process_frame


func _test_menu() -> Array:
	var r := {}
	var vrai := Sauvegarde.fichier
	Sauvegarde.fichier = F
	_nettoyer()
	var m := MenuPrincipal.ouvrir(jeu)
	await get_tree().process_frame
	r.pause = get_tree().paused and not jeu.hud.visible and get_viewport().get_camera_3d() != jeu.camera
	r.sans_partie = _textes(m) == ["Nouvelle partie", "Carrière de constructeur", "Bureau d'études (mode libre)", "Jouer à deux", "Réglages", "Succès", "Crédits", "Signaler un problème", "Quitter"]
	await _echap()
	r.echap = not jeu.menu.ouvert and is_instance_valid(m)
	_menu(m, "Réglages")
	r.reglages = jeu.menu.visible and jeu.menu._reglages.visible and not m._racine.visible
	await _echap()
	r.retour = not jeu.menu.visible and m._racine.visible and get_tree().paused
	_menu(m, "Crédits")
	await get_tree().process_frame
	var p := Interface.panneau_actif() as Panneau
	r.credits = p != null and p.nombre_onglets() == 4          # le jeu, licence de Godot, police des symboles, composants
	p.fermer()
	await get_tree().process_frame
	m.fermer()
	await get_tree().process_frame
	r.ferme = not get_tree().paused and jeu.hud.visible and get_viewport().get_camera_3d() == jeu.camera and not jeu.menu.suspendu
	# avec une partie : « Continuer » d'abord ; une nouvelle partie demande confirmation
	Partie.argent = 1234.5
	Sauvegarde.sauvegarder()
	m = MenuPrincipal.ouvrir(jeu)
	for i in 3:
		await get_tree().process_frame
	r.continuer = _textes(m)[0] == "Continuer" and (m._boutons.get_child(0) as Button).has_focus()
	_menu(m, "Nouvelle partie")
	p = Interface.panneau_actif() as Panneau
	r.confirme = p != null and p.titre == "Nouvelle partie ?" and Sauvegarde.existe()
	p.appuyer("Annuler")
	r.annule = Sauvegarde.existe() and Sauvegarde.resume().argent == 1234.5
	m.fermer()
	await get_tree().process_frame
	_nettoyer()
	Sauvegarde.fichier = vrai
	return [r.values().all(func(b: bool) -> bool: return b), str(r)]


## Appuie sur ce bouton du menu principal, par son texte : un bouton ajouté ne décale rien.
func _menu(m: MenuPrincipal, texte: String) -> void:
	for b in m._boutons.get_children():
		if b is Button and (b as Button).text == texte:
			(b as Button).pressed.emit()


func _textes(m: MenuPrincipal) -> Array:
	return m._boutons.get_children().filter(func(n: Node) -> bool: return n is Button).map(func(b: Button) -> String: return b.text)


## À 1280 × 800 et 1280 × 720, à toutes les tailles d'interface, les menus et les panneaux restent dans l'écran.
func _test_deck() -> Array:
	var r := {}
	var fenetre := get_window()
	var taille := fenetre.size
	var erreurs: Array[String] = []
	var essais := 0
	var zones := []
	for ecran: Vector2i in [Vector2i(1280, 800), Vector2i(1280, 720)]:
		fenetre.size = ecran
		for i in Reglages.ECHELLES.size():
			fenetre.content_scale_factor = Reglages.ECHELLES[i]
			jeu.menu.ouvrir()
			for k in 3:
				await get_tree().process_frame
			var zone := Rect2(Vector2.ZERO, jeu.menu._fond.size)
			var vus := {"pause": jeu.menu._cadre.get_global_rect()}
			var bas: Control = jeu.menu._principal.get_child(-1)
			vus["bas du menu pause"] = bas.get_global_rect()
			jeu.menu._montrer_reglages(true)
			for k in 3:
				await get_tree().process_frame
			vus["réglages"] = jeu.menu._reglages.get_global_rect()
			r.titre = jeu.menu._defil.scroll_vertical == 0
			jeu.menu.fermer()
			var p := Carnet.ouvrir(jeu)
			for k in 3:
				await get_tree().process_frame
			vus["carnet"] = p._fenetre.get_global_rect()
			p.fermer()
			var m := MenuPrincipal.ouvrir(jeu)
			for k in 3:
				await get_tree().process_frame
			vus["titre du menu principal"] = m._boutons.get_parent().get_child(0).get_global_rect()
			# avec une partie enregistrée, « Continuer » et sa ligne décalent le tout (colonne centrée) d'une moitié de leur hauteur
			vus["bas du menu principal"] = (m._boutons.get_child(-1).get_global_rect() as Rect2).grow_side(SIDE_BOTTOM, 0.0 if Sauvegarde.existe() else 38.0)
			vus["version"] = m._racine.get_child(-1).get_global_rect()
			if (vus["version"] as Rect2).intersects(vus["bas du menu principal"]):
				erreurs.append("la version touche les boutons à %s, taille %d" % [ecran, i])
			m.fermer()
			await get_tree().process_frame
			for nom: String in vus:
				essais += 1
				if not zone.grow(0.5).encloses(vus[nom]):
					erreurs.append("%s à %s, taille %d : %s dans %s" % [nom, ecran, i, vus[nom], zone.size])
			zones.append(zone.size)
	fenetre.content_scale_factor = 1.0
	fenetre.size = taille
	# la dernière mesure (1280 × 720, interface agrandie de 20 %) est bien plus étroite : 1067 × 600
	r.mesuree = (zones[-1] as Vector2).distance_to(Vector2(1066.7, 600.0)) < 2.0
	r.dans_l_ecran = erreurs.is_empty()
	# premier lancement sur Steam Deck : plein écran, qualité Moyenne, grande interface, boutons de la manette
	var avant := [Reglages.plein_ecran, Reglages.qualite, Reglages.taille_interface, Reglages.manette_active]
	Reglages._premier_lancement(false)
	r.ordinateur = [Reglages.plein_ecran, Reglages.qualite, Reglages.taille_interface, Reglages.manette_active] == avant
	Reglages._premier_lancement(true)
	r.deck = Reglages.plein_ecran and Reglages.qualite == 1 and Reglages.taille_interface == 1 and Reglages.nom_touche("interagir") == "A"
	Reglages.plein_ecran = avant[0]
	Reglages.qualite = avant[1]
	Reglages.taille_interface = avant[2]
	Reglages.manette_active = avant[3]
	return [r.values().all(func(b: bool) -> bool: return b), "%s ; %d fenêtres vérifiées ; %s" % [r, essais, " | ".join(erreurs)]]


func _test_publique() -> Array:
	var presence := func() -> bool:
		return jeu.menu._principal.get_children().any(func(n: Node) -> bool: return n is Button and (n as Button).text.begins_with("Mode administrateur"))
	var essai: bool = presence.call()
	Plateforme.publique_imposee = 1
	await _nouveau_jeu()
	var publique: bool = presence.call()
	Plateforme.publique_imposee = -1
	return [essai and not publique, "version d'essai : %s ; version publique : %s" % [essai, publique]]


func _test_ligne_touches() -> Array:
	var r := {}
	var garde := [Reglages.touches_sues, Reglages.touches_toutes, Reglages.manette_active]
	Reglages.manette_active = false
	Reglages.touches_toutes = false
	Reglages.touches_sues = PackedStringArray()
	if jeu.mode == "volant":
		jeu.descendre()
	jeu.voiture.placer(Vector3(40.0, 0, Ville.VOIE), PI * 0.5)
	jeu.pieton.placer(Vector3(42.0, 0, Ville.VOIE), 0.0)
	await _images(3)
	var n := func() -> int: return jeu.hud.lbl_aide.text.split(" · ").size()
	r.entiere = n.call() == 9 and "marcher" in jeu.hud.lbl_aide.text
	await _appuyer("avancer")
	await _appuyer("interagir")
	r.encore_entiere = n.call() == 9 and Reglages.touches_sues.has("pieton:agir")
	jeu.pieton.placer(jeu.voiture.global_position + Vector3(0, 0, 1.6), 0.0)
	await _images(3)
	await _appuyer("voiture")
	r.monte = jeu.mode == "volant" and Reglages.touches_sues.has("pieton:monter") and not Reglages.touches_sues.has("volant:descendre") and n.call() == 8
	await _appuyer("avancer")
	jeu.voiture.physique.u = 0.0
	await _appuyer("voiture")
	await _images(3)
	r.courte = jeu.mode == "pieton" and n.call() <= 3 and jeu.hud.lbl_aide.text.ends_with("Échap : menu") and not "marcher" in jeu.hud.lbl_aide.text and not "agir" in jeu.hud.lbl_aide.text
	for t: Array in LigneTouches.TOUCHES.pieton:
		LigneTouches.apprendre("pieton", t[0])
	Carte.instance.definir_repere("")
	await _images(3)
	r.tout_su = jeu.hud.lbl_aide.text == "Échap : menu"
	Carte.instance.definir_repere("tune1")
	await _images(3)
	r.loin = "carte" in jeu.hud.lbl_aide.text and "courir" in jeu.hud.lbl_aide.text and n.call() == 3
	Reglages.touches_toutes = true
	await _images(3)
	r.toujours = n.call() == 9
	Reglages.enregistrer()
	Reglages.touches_sues = PackedStringArray()
	Reglages.charger()
	r.retenue = Reglages.touches_sues.has("pieton:monter") and Reglages.touches_toutes
	Reglages.touches_sues = garde[0]
	Reglages.touches_toutes = garde[1]
	Reglages.manette_active = garde[2]
	Reglages.enregistrer()
	return [r.values().all(func(x: bool) -> bool: return x), "%s · « %s »" % [r, jeu.hud.lbl_aide.text]]


func _test_manette() -> Array:
	var r := {}
	Reglages.manette_active = false
	r.clavier = Reglages.nom_touche("interagir") == Reglages.nom_clavier("interagir")
	var ev := InputEventJoypadButton.new()
	ev.button_index = JOY_BUTTON_A
	ev.pressed = true
	Reglages._input(ev)
	r.manette = Reglages.nom_touche("interagir") == "A" and Reglages.nom_touche("accelerer") == "RT" and Reglages.nom_touche("carnet") == "Select"
	jeu._mettre_a_jour_hud()
	r.aide = jeu.hud.lbl_aide.text.contains("Y : descendre") and jeu.hud.lbl_aide.text.contains("Start : menu")
	# toute action du jeu a une commande à la manette, sauf celles réservées au clavier
	var sans := Reglages.ACTIONS.keys().filter(func(a: String) -> bool: return Reglages.nom_bouton(a) == "")
	r.completes = sans == ["performances", "message", "fiche"]      # message : par le menu, « Jouer à deux » ; fiche repliée : dans les réglages
	# deux actions sur le même bouton : seulement dans des contextes différents
	var doubles: Array[String] = []
	for a: String in Reglages.ACTIONS:
		for b: String in Reglages.ACTIONS:
			if a < b and Reglages.nom_bouton(a) == Reglages.nom_bouton(b) and Reglages.nom_bouton(a) != "" and Reglages._recouvrent(Reglages.contexte(a), Reglages.contexte(b)):
				doubles.append("%s / %s (%s)" % [a, b, Reglages.nom_bouton(a)])
	r.sans_double = doubles.is_empty()
	var touche := InputEventKey.new()
	touche.physical_keycode = KEY_E
	touche.pressed = true
	Reglages._input(touche)
	r.retour = not Reglages.manette_active and Reglages.nom_touche("interagir") == Reglages.nom_clavier("interagir")
	return [r.values().all(func(b: bool) -> bool: return b), "%s ; sans bouton : %s ; boutons en double : %s" % [r, ", ".join(sans), ", ".join(doubles)]]


## Depuis le premier bouton, les flèches (croix de la manette) atteignent tous les boutons de chaque panneau.
func _test_focus() -> Array:
	var erreurs: Array[String] = []
	var vus := 0
	var panneaux := {"succès": func() -> Panneau: return PanneauxPlateforme.succes(jeu), "crédits": func() -> Panneau: return PanneauxPlateforme.credits()}
	for nom: String in panneaux:
		var p: Panneau = panneaux[nom].call()
		Interface.ouvrir(p)
		for i in 4:
			await get_tree().process_frame
		if get_viewport().gui_get_focus_owner() == null:
			erreurs.append(nom + " : rien n'a le focus")
		p.defiler(200.0)
		await get_tree().process_frame
		if nom == "succès" and (p.corps().get_parent() as ScrollContainer).scroll_vertical < 150:
			erreurs.append(nom + " : ne défile pas au stick droit")
		vus += 1
		p.fermer()
		await get_tree().process_frame
	jeu.menu.ouvrir()
	for i in 3:
		await get_tree().process_frame
	for etape: Array in [["pause", jeu.menu._principal, false], ["réglages", jeu.menu._reglages, true]]:
		if etape[2]:
			jeu.menu._montrer_reglages(true)
			await get_tree().process_frame
		var attendus: Array = (etape[1] as Control).find_children("*", "Control", true, false).filter(func(c: Control) -> bool:
			return c.focus_mode == Control.FOCUS_ALL and c.is_visible_in_tree() and (c is BaseButton or c is Slider) and not (c is BaseButton and (c as BaseButton).disabled))
		var atteints := {}
		var pile: Array = [get_viewport().gui_get_focus_owner()]
		while not pile.is_empty():
			var c: Control = pile.pop_back()
			if c == null or atteints.has(c):
				continue
			atteints[c] = true
			for cote: Side in [SIDE_TOP, SIDE_BOTTOM, SIDE_LEFT, SIDE_RIGHT]:
				pile.append(c.find_valid_focus_neighbor(cote))
		var perdus := attendus.filter(func(c: Control) -> bool: return not atteints.has(c))
		vus += attendus.size()
		if not perdus.is_empty():
			erreurs.append("%s : %d contrôle(s) hors d'atteinte" % [etape[0], perdus.size()])
	jeu.menu._montrer_reglages(false)
	jeu.menu.fermer()
	return [erreurs.is_empty(), "%d contrôles et panneaux parcourus%s" % [vus, "" if erreurs.is_empty() else " ; " + " ; ".join(erreurs)]]


func _test_carte_graphique() -> Array:
	var i := RenderingDevice.DEVICE_TYPE_INTEGRATED_GPU
	var d := RenderingDevice.DEVICE_TYPE_DISCRETE_GPU
	var faux := []
	for x: Array in [["NVIDIA GeForce RTX 4070", d, 3, 3], ["NVIDIA GeForce RTX 3060 Laptop GPU", d, 2, 1], ["NVIDIA GeForce RTX 5060 Ti", d, 3, 2], ["NVIDIA GeForce RTX 3050", d, 1, 0],
			["NVIDIA GeForce GTX 1060 6GB", d, 1, 0], ["NVIDIA GeForce GTX 1080 Ti", d, 2, 1], ["NVIDIA GeForce GTX 1660 SUPER", d, 2, 1], ["NVIDIA GeForce MX150", d, 0, 0],
			["AMD Radeon RX 580 Series", d, 1, 0], ["AMD Radeon RX 6600 XT", d, 2, 1], ["AMD Radeon RX 6500 XT", d, 1, 0], ["AMD Radeon RX 7800 XT", d, 3, 3], ["AMD Radeon RX 9070", d, 3, 2],
			["AMD Custom GPU 0405 (RADV VANGOGH)", i, 1, 0], ["AMD Radeon 780M Graphics", i, 1, 0], ["Intel(R) UHD Graphics 620", i, 0, 0], ["Intel(R) Iris(R) Xe Graphics", i, 1, 0],
			["Intel(R) Arc(TM) A770 Graphics", d, 2, 1], ["llvmpipe (LLVM 17)", RenderingDevice.DEVICE_TYPE_CPU, 0, 0], ["Carte inconnue", d, 2, 1], ["", RenderingDevice.DEVICE_TYPE_OTHER, 1, 0]]:
		var vu := [CarteGraphique.qualite(x[0], x[1], 1080), CarteGraphique.qualite(x[0], x[1], 2160)]
		if vu != [x[2], x[3]]:
			faux.append("%s : %s au lieu de %s" % [x[0], vu, [x[2], x[3]]])
	var nettes: bool = CarteGraphique.echelle(0, 800.0) == 0.75 and CarteGraphique.echelle(1, 800.0) == 1.0 and is_equal_approx(CarteGraphique.echelle(1, 2160.0), 1200.0 / 2160.0) and CarteGraphique.echelle(2, 2160.0) == 1.0
	return [faux.is_empty() and nettes, "21 cartes ; écarts : %s ; définition 3D en 4K réduite aux deux premiers niveaux %s" % [faux, nettes]]


func _test_nom_version() -> Array:
	var r := {}
	r.nom = VersionJeu.nom() == "Bureau d'Études Auto" and MenuPrincipal.TITRE == VersionJeu.nom() and not "prototype" in FileAccess.get_file_as_string("res://project.godot").to_lower()
	r.numero = RegEx.create_from_string("^\\d+\\.\\d+\\.\\d+$").search(VersionJeu.numero()) != null
	# les exports Windows portent le même nom, le même numéro et l'icône
	var presets := ConfigFile.new()
	r.lus = presets.load("res://export_presets.cfg") == OK
	var windows := 0
	for i in 4:
		if presets.get_value("preset.%d" % i, "platform", "") == "Windows Desktop":
			var o := "preset.%d.options" % i
			windows += int(presets.get_value(o, "application/product_name") == VersionJeu.nom() and presets.get_value(o, "application/file_version") == VersionJeu.numero() + ".0"
				and presets.get_value(o, "application/product_version") == VersionJeu.numero() + ".0" and FileAccess.file_exists(presets.get_value(o, "application/icon")))
	r.windows = windows == 2
	# changer le nom du jeu ne déplace pas les parties : le dossier a son propre nom, à ne jamais changer
	r.dossier = bool(ProjectSettings.get_setting("application/config/use_custom_user_dir")) and ProjectSettings.get_setting("application/config/custom_user_dir_name") == "BureauEtudesAuto" \
		and OS.get_user_data_dir().replace("\\", "/").ends_with("/BureauEtudesAuto")
	var ici := FileAccess.open(OS.get_user_data_dir().path_join("test_plateforme.json"), FileAccess.WRITE)      # écrite par une ancienne version, au même endroit
	ici.store_string('{"version": 2, "partie": {"argent": 77.0, "jour": 9}, "sections": {}}')
	ici.close()
	var vrai := Sauvegarde.fichier
	Sauvegarde.fichier = F
	var titre: Variant = ProjectSettings.get_setting("application/config/name")
	ProjectSettings.set_setting("application/config/name", "Un tout autre nom")
	r.partie = Sauvegarde.existe() and Sauvegarde.resume().argent == 77.0
	ProjectSettings.set_setting("application/config/name", titre)
	_nettoyer()
	Sauvegarde.fichier = vrai
	var m := MenuPrincipal.ouvrir(jeu)
	await _images(2)
	var dit := func(n: Node) -> bool: return n.find_children("*", "Label", true, false).any(func(l: Node) -> bool: return VersionJeu.texte() in (l as Label).text)
	r.menu = dit.call(m)
	r.reglages = dit.call(jeu.menu)
	m.fermer()
	await _images(2)
	return [r.values().all(func(b: bool) -> bool: return b), "%s ; version %s ; dossier %s" % [r, VersionJeu.texte(), OS.get_user_data_dir()]]


func _test_fluidite() -> Array:
	var r := {}
	# 99 images de 10 ms et une de 60 : 105 ms/10 de moyenne, le pire centième est l'image de 60
	var l := PackedFloat32Array()
	for i in 99:
		l.append(10.0)
	l.append(60.0)
	var m := EssaiFluidite.mesures(l)
	r.calcul = is_equal_approx(m.moyenne, 1000.0 * 100.0 / 1050.0) and is_equal_approx(m.centieme, 1000.0 / 60.0) and m.pire == 60.0 and EssaiFluidite.mesures(PackedFloat32Array()).moyenne == 0.0
	# au volant, à l'arrêt, un jour, une heure et de l'argent précis
	Partie.minute = 700.0
	jeu.voiture.placer(Vector3(-40.0, 0, Ville.VOIE), PI * 0.5)
	await _images(5)
	jeu.menu.ouvrir()
	jeu.menu._montrer_reglages(true)
	var avant := JSON.stringify([Partie.vers_dictionnaire(), Sauvegarde.vers_dictionnaire().sections.joueur, Sauvegarde.vers_dictionnaire().sections.carriere])
	EssaiFluidite.rapide = 30.0
	jeu.menu._essai.pressed.emit()
	await _images(2)
	r.propose = Interface.panneau_actif() != null and (Interface.panneau_actif() as Panneau).appuyer("Commencer")
	var e := EssaiFluidite.en_cours
	var res := [{}]
	e.fini.connect(func(x: Dictionary) -> void: res[0] = x)
	var vu_usine := false
	var figee := true
	while EssaiFluidite.en_cours != null:
		vu_usine = vu_usine or (jeu.get_meta("carriere") as Carriere).usines.dedans == EssaiFluidite.USINE
		figee = figee and (e._avant.is_empty() or Sauvegarde.differee())          # vide : pas encore commencé
		await get_tree().process_frame
	await _images(3)
	r.quatre = res[0].get("etapes", []).size() == 4 and res[0].etapes.all(func(x: Array) -> bool: return x[1].moyenne > 0.0 and x[1].centieme <= x[1].moyenne)
	r.usine = vu_usine
	r.rien_enregistre = figee and not Sauvegarde.differee() and not Sauvegarde.retenue
	r.texte = VersionJeu.texte() in res[0].texte and "Carte graphique" in res[0].texte and "Qualité" in res[0].texte and not OS.get_environment("HOME") in res[0].texte
	r.copie = (Interface.panneau_actif() as Panneau).appuyer("Copier le résultat")
	(Interface.panneau_actif() as Panneau).appuyer("Fermer")
	await _images(2)
	r.revenu = jeu.menu.visible and jeu.menu._reglages.visible and get_tree().paused and jeu.camera.current and jeu.mode == "volant" and jeu.voiture_conduite == jeu.voiture
	var apres := JSON.stringify([Partie.vers_dictionnaire(), Sauvegarde.vers_dictionnaire().sections.joueur, Sauvegarde.vers_dictionnaire().sections.carriere])
	r.intacte = avant == apres
	jeu.menu.fermer()
	# arrêt en route : tout est remis aussi
	jeu.descendre()
	await _images(3)
	var place := jeu.pieton.global_position
	EssaiFluidite.rapide = 1.0
	e = EssaiFluidite.lancer(jeu)
	res[0] = {"rien": true}
	e.fini.connect(func(x: Dictionary) -> void: res[0] = x)
	await _images(10)
	e._arret = true
	while EssaiFluidite.en_cours != null:
		await get_tree().process_frame
	await _images(2)
	r.arrete = res[0].is_empty() and jeu.mode == "pieton" and jeu.pieton.global_position.distance_to(place) < 0.3 and not get_tree().paused and jeu.camera.current and not Interface.menu_ouvert
	jeu.monter(jeu.voiture)
	jeu.voiture.physique.u = 10.0
	r.refus = EssaiFluidite.empeche(jeu) != ""
	return [r.values().all(func(b: bool) -> bool: return b), "%s ; différences : %s" % [r, "aucune" if avant == apres else _ecart(avant, apres)]]


func _test_signalement() -> Array:
	var r := {}
	var environnement := {}
	for v: String in ["USERPROFILE", "USERNAME", "COMPUTERNAME"]:
		environnement[v] = OS.get_environment(v)
	OS.set_environment("USERPROFILE", "C:\\Users\\Zoé Martin")
	OS.set_environment("USERNAME", "zmartin")
	OS.set_environment("COMPUTERNAME", "PC-ZOE")
	var connus := Reglages.prenoms_connus.duplicate()
	Reglages.prenoms_connus.assign(["Zoé", "Bastien"])
	Signalement.dossier = "user://signalements_test"
	Signalement.temoin = "user://temoin_test.txt"
	Signalement.ouvrir_dossier = false
	# un journal : barres simples, doublées, droites, autre compte, autre système, nom et ordinateur seuls, adresse, prénom
	var sale := "C:\\Users\\Zoé Martin\\AppData\\x.json\n\"C:\\\\Users\\\\Zoé Martin\\\\y\"\nc:/users/zoé martin/z\nD:\\Users\\Autre Compte\\w\n/home/bastien42/jeu\nsession de ZMartin sur pc-zoe\n192.168.1.20:24571 a répondu\nBastien veut dormir. Bastienne non\nres://scripts/home/a.gd pilote 32.0.15.6094 Godot 4.7.2"
	var propre := Signalement.nettoyer(sale)
	r.journal = not RegEx.create_from_string("(?i)zoé|martin|autre compte|bastien42|pc-zoe|192\\.168|bastien ").search(propre)
	r.journal_lisible = "AppData" in propre and "y\"" in propre and "Bastienne non" in propre and "res://scripts/home/a.gd pilote 32.0.15.6094 Godot 4.7.2" in propre and ":24571 a répondu" in propre
	# la partie reste une partie : mêmes clés, relisible, prénom de l'ami retiré des textes
	var json := JSON.stringify({"version": 3, "Bastien": 1.0, "ops": ["Main-d'œuvre : Bastien"], "x": "C:\\Users\\Zoé Martin\\a"})
	var relu: Variant = JSON.parse_string(Signalement._sans_prenoms(Signalement.sans_chemins(json)))
	r.partie = relu is Dictionary and relu.get("Bastien") == 1.0 and relu.ops[0] == "Main-d'œuvre : <prénom>" and not "Martin" in relu.x
	# le panneau, au menu de pause : la copie est écrite, complète, et rien de personnel n'y est
	jeu.menu.ouvrir()
	for b in jeu.menu._principal.get_children():
		if b is Button and b.text == "Signaler un problème":
			(b as Button).pressed.emit()
	await _images(2)
	var p := Interface.panneau_actif() as Panneau
	r.panneau = p != null and get_tree().paused and p.appuyer("Préparer la copie") and "Copie prête" in (p.corps().get_child(1) as RichTextLabel).text
	p.fermer()
	jeu.menu.fermer()
	var l := DirAccess.get_files_at(Signalement.dossier)
	var z := ZIPReader.new()
	r.copie = l.size() == 1 and z.open(Signalement.dossier + "/" + l[0]) == OK
	var noms := z.get_files()
	var resume := z.read_file("resume.txt").get_string_from_utf8()
	r.contenu = VersionJeu.texte() in resume and "Carte graphique" in resume and "Système" in resume and (not FileAccess.file_exists(Reglages.FICHIER) or "reglages.cfg" in noms)
	r.discrete = Array(noms).all(func(n: String) -> bool:
		var t := z.read_file(n).get_string_from_utf8()
		return not "Zoé Martin" in t and not "zmartin" in t and not "derniere_adresse" in t and (OS.get_environment("HOME").length() < 4 or not OS.get_environment("HOME") in t))
	z.close()
	# cinq copies au plus
	for i in 7:
		var f := FileAccess.open(Signalement.dossier + "/Probleme_x_%d.zip" % i, FileAccess.WRITE)
		f.store_string("x")
		f.close()
	Signalement.preparer()
	r.rangees = DirAccess.get_files_at(Signalement.dossier).size() == Signalement.COPIES_GARDEES
	# premier lancement, fermeture normale, puis arrêt brutal : proposé une seule fois
	Signalement.fin_de_seance()
	Signalement.debut_de_seance()
	r.premier = Signalement.arret == ""
	Signalement.fin_de_seance()
	Signalement.debut_de_seance()
	r.normal = Signalement.arret == ""
	Signalement.debut_de_seance()
	r.brutal = VersionJeu.texte() in Signalement.arret
	var m := MenuPrincipal.ouvrir(jeu)
	await _images(3)
	p = Interface.panneau_actif() as Panneau
	r.propose = p != null and p.appuyer("Préparer la copie…")
	await _images(2)
	p = Interface.panneau_actif() as Panneau
	r.suite = p != null and p.appuyer("Fermer")
	m.fermer()
	await _images(2)
	m = MenuPrincipal.ouvrir(jeu)
	await _images(3)
	r.une_fois = Interface.panneau_actif() == null
	m.fermer()
	Signalement.fin_de_seance()
	r.temoin = not FileAccess.file_exists(Signalement.temoin)
	for f in DirAccess.get_files_at(Signalement.dossier):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(Signalement.dossier + "/" + f))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Signalement.dossier))
	Signalement.dossier = Signalement.DOSSIER
	Signalement.temoin = Signalement.TEMOIN
	Signalement.ouvrir_dossier = true
	Reglages.prenoms_connus.assign(connus)
	for v: String in environnement:
		if environnement[v] == "":
			OS.unset_environment(v)
		else:
			OS.set_environment(v, environnement[v])
	return [r.values().all(func(b: bool) -> bool: return b), "%s ; %s ; %s" % [r, noms, propre]]


## Relit le fichier donné au moteur : sa valeur d'anticrénelage, -1 s'il est illisible.
func _anticrenelage_ecrit(chemin: String) -> int:
	var cfg := ConfigFile.new()
	return int(cfg.get_value("rendering", "anti_aliasing/quality/msaa_3d", -1)) if cfg.load(chemin) == OK else -1


func _test_rendu_accorde() -> Array:
	var avant := Reglages.qualite
	var r := {}
	# le moteur lit bien ce fichier-là, dans le dossier du joueur, et le projet porte la valeur de « Haute »
	r.lu_par_le_moteur = ProjectSettings.get_setting("application/config/project_settings_override") == Reglages.FICHIER_RENDU
	var projet := ConfigFile.new()
	projet.load("res://project.godot")
	r.projet = int(projet.get_value("rendering", "anti_aliasing/quality/msaa_3d", 0)) == Reglages.ANTICRENELAGE[CarteGraphique.HAUTE]
	r.chaque_qualite = Reglages.ANTICRENELAGE.size() == Reglages.QUALITES.size()
	for q in Reglages.QUALITES.size():
		Reglages.modifier("qualite", q)
		r["ecrit_%d" % q] = _anticrenelage_ecrit(Reglages.FICHIER_RENDU) == Reglages.ANTICRENELAGE[q] and jeu.get_viewport().msaa_3d == Reglages.ANTICRENELAGE[q]
	r.une_seule_fois = not Reglages.accorder_le_rendu()
	# abîmé, vidé ou effacé : réparé au lancement
	for contenu: String in ["[rendering\nanti_aliasing/quality/msaa_3d=", "", "anti_aliasing/quality/msaa_3d=9"]:
		var f := FileAccess.open(Reglages.FICHIER_RENDU, FileAccess.WRITE)
		f.store_string(contenu)
		f.close()
		r["repare_%d" % contenu.length()] = Reglages.accorder_le_rendu() and _anticrenelage_ecrit(Reglages.FICHIER_RENDU) == Reglages.anticrenelage()
	DirAccess.remove_absolute(Reglages.FICHIER_RENDU)
	r.absent = Reglages.accorder_le_rendu() and not Reglages.accorder_le_rendu()
	r.ecriture_impossible = not Reglages.accorder_le_rendu("user://dossier_absent/rendu.cfg")
	Reglages.modifier("qualite", avant)
	return [not false in r.values(), str(r)]


## Une matière libérée emporte ses programmes graphiques : la nouvelle partie, qui montre la même ville, les referait tous.
func _test_matieres_gardees() -> Array:
	var gardees := EcranDemarrage._matieres_de(jeu)
	var oubliees: Array[String] = []
	for n: Node in jeu.find_children("*", "GeometryInstance3D", true, false):
		var voulues: Array = [(n as GeometryInstance3D).material_override]
		if n is MeshInstance3D and (n as MeshInstance3D).mesh:
			for i in (n as MeshInstance3D).mesh.get_surface_count():
				voulues.append((n as MeshInstance3D).get_active_material(i))
		for m: Material in voulues:
			if m and not m in gardees:
				oubliees.append(str(n.name))
	return [gardees.size() > 50 and not null in gardees and oubliees.is_empty(), "%d matières gardées, %d oubliées %s" % [gardees.size(), oubliees.size(), oubliees.slice(0, 5)]]


## Deux parties enregistrées : le passage où elles se séparent, avant et après.
func _ecart(avant: String, apres: String) -> String:
	var i := 0
	while i < mini(avant.length(), apres.length()) and avant[i] == apres[i]:
		i += 1
	return "%s → %s" % [avant.substr(maxi(0, i - 120), 260), apres.substr(maxi(0, i - 120), 260)]
