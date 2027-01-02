extends SuiteTests
## Tests du noyau commun : sauvegarde (avec migration), menu et réglages, catalogues, panneaux.


func tests() -> Array:
	return [
		["Messages : affichés le temps de les lire, trois au plus ; un message important n'est jamais chassé, il attend sa place ; même clé remplacée ; petit signe pour l'enregistrement", _test_messages],
		["Sauvegarde et chargement", _test_sauvegarde],
		["Menu Échap et réglages", _test_menu],
		["Migration d'une sauvegarde de la version 1", _test_migration],
		["Catalogues de données (version web)", _test_catalogues],
		["Panneaux : carnet, onglets, clavier, Échap", _test_panneaux],
		["Pause par les panneaux : pile de fenêtres, fermeture dans tous les ordres", _test_pause_panneaux],
		["Touches par contexte : H guide à pied, klaxon au volant", _test_touches_contexte],
		["Lire une fenêtre arrête l'heure (seul), jamais le moteur ; l'écran le montre ; à deux l'heure continue ; le pont et l'huile finissent", _test_horloge_arretee],
		["Actions de l'atelier et du mécanicien à pied : défauts, contexte, réattribution", _test_actions_pied],
		["Quitter : le programme se ferme toujours, même avec des calculs en attente", _test_quitter],
		["Symboles des textes : tous dans les polices du jeu, sans coût de mise en page", _test_symboles],
		["Noms inspirés : aucune marque, aucun modèle ni moteur réel dans ce qui est livré", _test_noms_inspires],
		["Anciennes parties : noms convertis au chargement, textes du joueur intacts", _test_anciens_noms],
		["Deux points au même endroit : le faisable passe devant l'impossible, qui dit toujours pourquoi quand on le vise seul", _test_points_superposes],
		["Au volant, la fiche s'arrête au-dessus du compte-tours, même avec une longue consigne et un long objectif", _test_fiche_au_volant],
		["Dehors, contre le mur d'un garage : rien de ce qui est dedans ne s'utilise ; dedans, tout", _test_a_travers_mur],
		["Recommencer la partie 5 fois : rien ne survit", _test_recommencer],
	]


func _test_messages() -> Array:
	var r := {}
	var vus := func() -> Array: return Interface.notifications_visibles()
	Interface.fermer_tout()
	Interface.effacer_notifications()
	r.durees = Interface.duree_message("Court.") == 3.6 and absf(Interface.duree_message("x".repeat(90)) - 6.0) < 0.01 and Interface.duree_message("x".repeat(400)) == 9.0
	for i in 5:
		Interface.notifier("Information %d" % i, "info")
	r.trois = vus.call() == ["Information 2", "Information 3", "Information 4"]
	# important : prend la place d'une information, et aucune information ne la lui reprend
	for i in 3:
		Interface.notifier("Panne %d" % i, "attention")
	for i in 4:
		Interface.notifier("Autre %d" % i, "info")
		Interface.notifier("Bonne nouvelle %d" % i, "bien")
	r.garde = vus.call() == ["Panne 0", "Panne 1", "Panne 2"]
	Interface.notifier("Panne 3", "attention")
	Interface.notifier("Police !", "alerte")
	r.alerte = "Police !" in vus.call() and (vus.call() as Array).size() == 3
	# rien d'important ne se perd : tout finit par être montré
	var montres := {}
	var plus := 0
	var fin := Time.get_ticks_msec() + 60000
	while Time.get_ticks_msec() < fin:
		var l: Array = vus.call()
		plus = maxi(plus, l.size())
		for x: String in l:
			montres[x] = true
		if l.is_empty() and Interface._en_attente.is_empty():
			break
		await get_tree().process_frame
	r.tout_dit = ["Panne 0", "Panne 1", "Panne 2", "Panne 3", "Police !"].all(func(x: String) -> bool: return montres.has(x)) and plus == 3
	Interface.effacer_notifications()
	Interface.notifier("2 clients attendent à l'accueil.", "info", "file")
	Interface.notifier("3 clients attendent à l'accueil.", "info", "file")
	r.cle = vus.call() == ["3 clients attendent à l'accueil."]
	Interface.effacer_notifications()
	# une fenêtre s'ouvre : l'important passe devant elle ; refermée, jamais plus de trois
	Interface.notifier("Panne 9", "attention")
	(Interface._notifications.get_child(0) as Control).set_meta("a", -10000)
	var fenetre := Panneau.creer("Essai", "", 400.0, 200.0)
	Interface.ouvrir(fenetre)
	r.devant = Interface._devant.get_child_count() == 1
	for i in 2:
		Interface.notifier("Réponse %d" % i, "attention")
	r.deux_devant = Interface._devant.get_child_count() == 2 and Interface._en_attente.size() == 1
	Interface.fermer_tout()
	r.apres = (vus.call() as Array).size() <= 3 and "Panne 9" in vus.call()
	Interface.effacer_notifications()
	for i in 3:
		Interface.notifier("Panne %d" % i, "attention")
	Interface.ouvrir(Panneau.creer("Essai", "", 400.0, 200.0))
	Interface.effacer_notifications()
	Interface.notifier("Réponse au bouton", "bien")
	for i in 3:
		Interface._notifications.add_child(Interface._devant.get_child(0).duplicate())
	Interface.fermer_tout()
	r.reponse_gardee = (vus.call() as Array).size() == 3 and Interface._en_attente.any(func(m: Dictionary) -> bool: return m.texte == "Réponse au bouton")
	Interface.effacer_notifications()
	# un client s'impatiente pendant que l'écran est pris ; le voilà pris en charge : on ne le dit plus
	for i in 3:
		Interface.notifier("Panne %d" % i, "attention")
	Interface.notifier("Mme Rey s'impatiente", "attention", Atelier.cle_client("Mme Rey"))
	Interface.notifier("M. Roux s'impatiente", "attention", Atelier.cle_client("M. Roux"))
	r.attendent = Interface._en_attente.size() == 2
	Interface.notifier("Mme Rey arrive", "info", Atelier.cle_client("Mme Rey"))
	Interface.notifier("M. Roux est reparti", "attention", Atelier.cle_client("M. Roux"))
	r.perimes = Interface._en_attente.map(func(m: Dictionary) -> String: return m.texte) == ["Mme Rey arrive", "M. Roux est reparti"] and Atelier.cle_client("Mme Rey").length() <= 12
	Interface.effacer_notifications()
	# une information chassée à l'instant où elle arrive n'a été vue de personne : elle revient
	Interface.notifier("Panne A", "attention")
	Interface.notifier("Panne B", "attention")
	Interface.notifier("2 clients attendent", "info", "file")
	Interface.notifier("Mme Rey s'impatiente", "attention")
	r.chassee = not "2 clients attendent" in vus.call()
	r.revenue = false
	var limite := Time.get_ticks_msec() + 20000
	while not r.revenue and Time.get_ticks_msec() < limite:
		await get_tree().process_frame
		r.revenue = "2 clients attendent" in vus.call()
	Interface.effacer_notifications()
	Interface.signaler("✓ Partie enregistrée")
	r.signe = Interface._signe.is_visible_in_tree() and (vus.call() as Array).is_empty()
	return [r.values().all(func(x: bool) -> bool: return x), str(r)]


func _test_sauvegarde() -> Array:
	var fichier := "user://test_sauvegarde.json"
	var a := jeu.atelier
	# un travail en cours : client arrivé, accepté, voiture sur le pont levé, vidange faite à moitié
	a.faire_venir_client(true)
	await _images(5)
	a.accepter()
	a.voiture_client.placer(Garage.CENTRE_PONT, PI)
	await _images(5)
	jeu.garage.pont.regler_hauteur(PontElevateur.HAUT, a.voiture_client)
	a.e.fournitures = true
	a.e.bac = "pose"
	a.e.bouchon = "retire"
	a.e.vidange = 0.5
	a.e.coule = true
	Partie.argent = 321.5
	Partie.minute = 14.0 * 60.0 + 7.0
	Partie.jour = 3
	jeu.voiture.placer(Vector3(-40.0, 0, Ville.VOIE), PI * 0.5)
	var ok_ecrit := Sauvegarde.sauvegarder(fichier)
	# nouvelle partie : tout est remis à zéro, puis on recharge
	await _nouveau_jeu()
	Partie.reinitialiser()
	var depart := Partie.argent == 300.0 and Partie.jour == 1 and jeu.atelier.reputation == 0.0 and jeu.atelier.xp.is_empty()      # js/40 newState
	var ok_lu := Sauvegarde.charger(fichier)
	await _images(5)
	var a2 := jeu.atelier
	var restaure := a2.voiture_client != null and jeu.garage.pont.voiture == a2.voiture_client and absf(jeu.garage.pont.hauteur - PontElevateur.HAUT) < 0.01
	var etat_ok: bool = a2.e.phase == "travail" and a2.e.bac == "pose" and a2.e.bouchon == "retire" and a2.e.fournitures
	var pos_ok := absf(jeu.voiture.position.x + 40.0) < 0.1
	var ok: bool = depart and ok_ecrit and ok_lu and is_equal_approx(Partie.argent, 321.5) and Partie.jour == 3 and int(Partie.minute) == 847 and restaure and etat_ok and pos_ok
	DirAccess.remove_absolute(ProjectSettings.globalize_path(fichier))
	return [ok, "départ à 300 € : %s ; écrit : %s, relu : %s ; argent %s, jour %d, %s ; voiture du client sur le pont levé : %s ; état de la vidange : %s ; voiture du joueur replacée : %s" % [
		depart, ok_ecrit, ok_lu, Partie.euros(Partie.argent), Partie.jour, Partie.heure_texte(), restaure, etat_ok, pos_ok]]


func _test_menu() -> Array:
	var qualite0 := Reglages.qualite
	await _evenement_action("menu")
	var en_pause := get_tree().paused and jeu.menu.ouvert
	# l'heure ne tourne pas en pause
	Partie.temps_fige = false
	var m0 := Partie.minute
	await get_tree().create_timer(0.3, true).timeout
	var fige := is_equal_approx(m0, Partie.minute)
	Partie.temps_fige = true
	# réglages : qualité basse (enregistrée dans user://reglages.cfg), touche « agir » déplacée sur R
	Reglages.modifier("qualite", 0)
	var cfg := ConfigFile.new()
	var lu := cfg.load(Reglages.FICHIER) == OK and int(cfg.get_value("affichage", "qualite", -1)) == 0
	var ombres_coupees := not jeu.ciel.soleil.shadow_enabled
	Reglages.changer_touche("interagir", KEY_R)
	var touche_r := false
	for ev in InputMap.action_get_events("interagir"):
		if ev is InputEventKey and (ev as InputEventKey).physical_keycode == KEY_R:
			touche_r = true
	Reglages.reinitialiser_touches()
	Reglages.modifier("qualite", qualite0)
	# lettres affichées : en AZERTY, les touches physiques W A S D s'appellent Z Q S D
	var dispo0 := Reglages.disposition
	Reglages.disposition = 1
	var azerty := "%s %s %s %s" % [Reglages.nom_touche("avancer"), Reglages.nom_touche("gauche"), Reglages.nom_touche("reculer"), Reglages.nom_touche("droite")]
	Reglages.disposition = dispo0
	# qualité Ultra (effets Forward+ appliqués selon le rendu) et compteur de performances avec F3
	Reglages.modifier("qualite", 3)
	var ultra := jeu.get_viewport().msaa_3d == Viewport.MSAA_4X and jeu.ciel.soleil.directional_shadow_max_distance == 140.0
	Reglages.modifier("qualite", qualite0)
	await _evenement_action("menu")
	var repris := not get_tree().paused and not jeu.menu.ouvert
	# F3 (menu fermé) : le compteur de performances apparaît et disparaît
	var perf0 := Reglages.afficher_performances
	Input.action_press("performances")
	await get_tree().process_frame
	await get_tree().process_frame
	Input.action_release("performances")
	await get_tree().process_frame
	var f3 := Reglages.afficher_performances != perf0 and jeu.hud.panneau_perf.visible == Reglages.afficher_performances
	Reglages.modifier("afficher_performances", perf0)
	var ok: bool = en_pause and fige and lu and ombres_coupees and touche_r and repris and azerty == "Z Q S D" and ultra and f3
	return [ok, "Échap met en pause : %s ; heure figée : %s ; qualité basse enregistrée : %s, ombres coupées : %s ; touche « agir » sur R : %s ; Échap reprend : %s ; aide en AZERTY : « %s » ; qualité Ultra : %s ; F3 affiche les performances : %s" % [
		en_pause, fige, lu, ombres_coupees, touche_r, repris, azerty, ultra, f3]]


## Une sauvegarde de la version 1 (prototype, jalon 3) est migrée et relue.
func _test_migration() -> Array:
	var ancienne := {
		"version": 1, "argent": 444.5, "jour": 7, "minute": 615.0, "stats": {"vidanges": 3, "gains": 66.0, "km": 12.0},
		"extra": {"joueur": {"voiture": {"x": -33.0, "z": Ville.VOIE, "ry": PI * 0.5, "km": 12.0}, "mode": "volant"},
			"atelier": {"e": {}, "nom": "", "prochain": 40.0}, "domaine_futur": {"x": 1}},
	}
	var v2 := Sauvegarde.migrer(ancienne.duplicate(true))
	Sauvegarde.appliquer(ancienne.duplicate(true))
	await _images(3)
	var relu := is_equal_approx(Partie.argent, 444.5) and Partie.jour == 7 and int(Partie.stats.vidanges) == 3
	var voiture_ok := absf(jeu.voiture.position.x + 33.0) < 0.1
	var garde: bool = Sauvegarde.vers_dictionnaire().get("sections", {}).has("domaine_futur")
	var ok: bool = int(v2.version) == Sauvegarde.VERSION and v2.has("partie") and v2.has("sections") and relu and voiture_ok and garde
	return [ok, "version 1 → %d : partie relue (%s, jour %d, %d vidanges) : %s ; voiture replacée : %s ; section inconnue conservée : %s" % [
		int(v2.version), Partie.euros(Partie.argent), Partie.jour, int(Partie.stats.vidanges), relu, voiture_ok, garde]]


## Les catalogues convertis de la version web sont complets et utilisables (physique d'un modèle réel).
func _test_catalogues() -> Array:
	var nb_voitures := Catalogues.voitures().size()
	var golf := Catalogues.voiture("golf7")
	var huile := Catalogues.piece("huile")
	var vidange: Array = Catalogues.modeles_travaux()[0]
	var fiche := Catalogues.fiche_physique("golf7")
	var p := PhysiqueVoiture.creer(fiche)
	var perf := p.performances()
	var ok: bool = nb_voitures == 66 and golf.get("mk", "") == "Wolfen" and float(huile.get("prix", 0)) == 35.0 \
		and vidange[0] == "vidange" and Catalogues.taux_horaire("garage1") == 62.0 and Catalogues.symptomes().size() > 50 \
		and Catalogues.emploi("meca").get("part", 0.0) == 0.55 and Catalogues.tuning().get("pieces", []).size() > 40 \
		and perf.t100 > 8.0 and perf.t100 < 16.0
	return [ok, "%d voitures, %d pièces, %d travaux, %d symptômes, %d emplois, %d pièces de tuning ; Noroît VII 1.6 diesel du catalogue : 0-100 en %.1f s, %d km/h" % [
		nb_voitures, Catalogues.pieces().size(), Catalogues.modeles_travaux().size(), Catalogues.symptomes().size(),
		Catalogues.emplois().size(), Catalogues.tuning().get("pieces", []).size(), perf.t100, int(perf.vmax)]]


## Panneau générique : le carnet s'ouvre (Tab), bloque les commandes du jeu, change d'onglet, se ferme (Échap).
## Le jeu reste en pause tant qu'un panneau de la pile le demande, puis repart (un aller-retour laissait la ville figée).
func _test_pause_panneaux() -> Array:
	var ouvrir := func(pause: bool) -> Panneau:
		var p := Panneau.creer("Essai", "", 400.0, 300.0)
		p.pause_jeu = pause
		Interface.ouvrir(p)
		return p
	var r := {}
	var a: Panneau = ouvrir.call(true)
	var b: Panneau = ouvrir.call(true)
	b.fermer()
	r.dessous = get_tree().paused
	a.fermer()
	r.repart = not get_tree().paused
	a = ouvrir.call(true)
	b = ouvrir.call(false)
	a.fermer()                       # celui du dessous d'abord
	r.dessous_d_abord = not get_tree().paused
	b.fermer()
	ouvrir.call(false)
	ouvrir.call(true)
	ouvrir.call(true)
	r.trois = get_tree().paused
	Interface.fermer_tout()
	r.fermer_tout = not get_tree().paused
	get_tree().paused = true         # déjà en pause (menu principal) : l'état d'avant revient
	a = ouvrir.call(true)
	a.fermer()
	r.pause_d_avant = get_tree().paused
	get_tree().paused = false
	Partie.a_deux = true             # à deux, aucun panneau n'arrête le monde ; l'autre parti, la pause est due
	a = ouvrir.call(true)
	r.a_deux = not get_tree().paused and Interface.pause_demandee()
	a.fermer()
	r.a_deux_ferme = not get_tree().paused and not Interface.pause_demandee()
	Partie.a_deux = false
	return [r.values().all(func(x: bool) -> bool: return x), str(r)]


func _test_panneaux() -> Array:
	var v := jeu.voiture
	v.placer(Vector3(-60.0, 0, Ville.VOIE), PI * 0.5)
	await _appuyer("carnet")
	var p := Interface.panneau_actif() as Panneau
	if p == null:
		return [false, "Tab n'ouvre pas le carnet"]
	var onglets := p.nombre_onglets()
	var cartes := p.find_children("*", "PanelContainer", true, false).size()
	# les commandes du jeu sont ignorées tant que le panneau est ouvert
	Input.action_press("avancer")
	await _images(30)
	Input.action_release("avancer")
	var immobile := v.vitesse_kmh() < 0.5
	await _evenement_action("onglet_suivant")
	var onglet2 := p.onglet_courant() == 1
	var focus := get_viewport().gui_get_focus_owner() != null
	await _evenement_action("ui_cancel")
	await _images(2)
	var ferme := Interface.panneau_actif() == null
	# onglet Atelier : son bouton ouvre le carnet d'atelier du lot Atelier à la place du carnet
	var p2 := Carnet.ouvrir(jeu)
	p2.choisir_onglet(1)
	await _images(2)
	var atelier_ouvert := p2.appuyer("Ouvrir le carnet d'atelier")
	await _images(2)
	var actif := Interface.panneau_actif()
	atelier_ouvert = atelier_ouvert and actif != null and actif != p2
	Interface.fermer_tout()
	await _images(2)
	var ok: bool = onglets == 7 and cartes > 150 and immobile and onglet2 and focus and ferme and atelier_ouvert
	return [ok, "carnet ouvert : %d onglets, %d cartes ; voiture immobile sous le panneau : %s ; onglet suivant (PgSuiv / RB) : %s ; focus clavier-manette : %s ; Échap ferme : %s ; carnet d'atelier ouvert depuis l'onglet Atelier : %s" % [
		onglets, cartes, immobile, onglet2, focus, ferme, atelier_ouvert]]


## H : guide de l'atelier à pied, klaxon au volant ; pas de conflit annoncé pour les touches partagées entre contextes,
## mais un vrai conflit (même contexte) est signalé.
func _test_touches_contexte() -> Array:
	var sans_conflit := Reglages.conflits("klaxon").is_empty() and Reglages.conflits("guide").is_empty() \
		and Reglages.conflits("courir").is_empty() and Reglages.conflits("rapport_plus").is_empty() \
		and Reglages.conflits("carriere").is_empty() and Reglages.conflits("vue").is_empty()
	var avant: Dictionary = Reglages.touches.duplicate()
	Reglages.touches["vue"] = KEY_H
	var conflit_vu := Reglages.conflits("klaxon").has("vue")
	Reglages.touches = avant
	# au volant : H klaxonne, aucun panneau
	var v := jeu.voiture
	var au_volant := jeu.mode == "volant"
	Input.action_press("klaxon")
	Input.action_press("guide")
	await _images(3)
	var klaxonne := v.son.klaxon
	var panneau_volant := Interface.panneau_actif() != null
	Input.action_release("klaxon")
	Input.action_release("guide")
	await _images(2)
	# à pied : H ouvre le guide
	await _appuyer("voiture")
	var a_pied := jeu.mode == "pieton"
	await _appuyer("guide")
	await _images(2)
	var guide := Interface.panneau_actif()
	var guide_ouvert := guide != null
	Interface.fermer_tout()
	await _images(2)
	var ok := sans_conflit and conflit_vu and au_volant and klaxonne and not panneau_volant and a_pied and guide_ouvert
	return [ok, "conflits annoncés pour H / Maj partagés entre contextes : %s ; conflit réel (vue sur H) signalé : %s ; au volant H klaxonne : %s, ouvre un panneau : %s ; à pied H ouvre le guide : %s" % [
		not sans_conflit, conflit_vu, klaxonne, panneau_volant, guide_ouvert]]


## Panneau.arrete_horloge (grande carte, comme le web) : l'heure ne tourne plus, mais le moteur continue (les images
## et la physique avancent, les tests aussi) ; elle repart à la fermeture. Action « carte » : M, sans conflit.
func _test_horloge_arretee() -> Array:
	Partie.temps_fige = false
	var p := Panneau.creer("Essai", "")          # une fenêtre ordinaire, sans rien régler
	Interface.ouvrir(p)
	var m0 := Partie.minute
	var f0 := Engine.get_physics_frames()
	await _images(60)
	var arretee := absf(Partie.minute - m0) < 0.001
	var moteur := Engine.get_physics_frames() - f0 >= 50
	Interface.fermer_tout()
	await _images(30)
	var repart := Partie.minute > m0
	var lettre := Reglages.nom_touche("carte")
	var sans_conflit := Reglages.conflits("carte").is_empty()
	# ce que l'écran montre, et la même fenêtre à deux
	var r := {}
	r.heure_normale = not "arrêtée" in jeu.hud.lbl_heure.text
	PanneauxAtelier.comptoir(jeu.atelier, "garage1")
	await _images(3)
	r.signe = "(arrêtée)" in jeu.hud.lbl_heure.text
	Partie.a_deux = true
	var m1 := Partie.minute
	await _images(60)
	r.a_deux = Partie.minute > m1 + 0.5 and not "arrêtée" in jeu.hud.lbl_heure.text
	Partie.a_deux = false
	Interface.fermer_tout()
	# le pont qui monte et l'huile qui coule suivent le temps réel : ils finissent, fenêtre ouverte, sans faire bouger l'heure
	var a := jeu.atelier
	(jeu.get_meta("carriere") as Carriere).embaucher("apprenti")
	if jeu.mode == "volant":
		jeu.descendre()
	jeu.voiture.placer(Vector3(40.0, 0, Ville.VOIE), PI * 0.5)
	var o := a.faire_venir_client(true, {"tpl": "vidange", "mdl": "golf7"}, "garage1")
	a.accepter(o)
	var pont: PontElevateur = (a.garages["garage1"] as GarageAtelier).ponts[0]
	a.voiture_de(o).placer(pont.global_position, pont.global_rotation.y)
	await _images(3)
	a.basculer_pont(o)
	PanneauxAtelier.carnet(a)
	var m2 := Partie.minute
	for i in 60 * 20:
		await _images(1)
		if not pont.en_mouvement() and pont.hauteur > 1.0:
			break
	r.pont = pont.hauteur > 1.0 and pont.voiture == a.voiture_de(o) and absf(Partie.minute - m2) < 0.01
	var g := a.gestes_de(o) as GestesVidange
	g.e.bac = "pose"
	g.e.bouchon = "retire"
	g.e.coule = true
	var coule0 := float(g.e.vidange)
	await _images(120)
	r.huile = float(g.e.vidange) > coule0 and absf(Partie.minute - m2) < 0.01
	Interface.fermer_tout()
	pont.regler_hauteur(0.0, null)
	a._vider()
	# la vue rapprochée n'est pas une fenêtre à lire : on y travaille, l'heure tourne
	r.vue = not (load("res://scripts/atelier/gestes/vue_atelier.gd") as GDScript).get_base_script() is GDScript
	var ok: bool = arretee and moteur and repart and lettre == "M" and sans_conflit and r.values().all(func(x: bool) -> bool: return x)
	return [ok, str(r) + " ; heure figée pendant le panneau : %s ; moteur actif (%d images physiques) : %s ; repart à la fermeture : %s ; carte : « %s », sans conflit : %s" % [
		arretee, Engine.get_physics_frames() - f0, moteur, repart, lettre, sans_conflit]]


func _test_fiche_au_volant() -> Array:
	var h := jeu.hud
	var fenetre := get_window().size
	get_window().size = Vector2i(1280, 720)
	jeu.monter(jeu.voiture)
	await _images(3)
	var longue := "[b]Remplacement des essuie-glaces · Kanawa Nomade III 1.3 turbo 140[/b]\n[color=#fbb83f]▶ Balais d'essuie-glace : pièce usée sortie (bras d'essuie-glace)[/color]\n\n[color=#7fe08a]➜ Étape suivante :[/color] Kanawa Nomade III 1.3 turbo 140 · montez la voiture sur le pont : arrêtez-la sur le marquage jaune, puis descendez (F).\n\n[color=#fbb83f]Objectif :[/color] [b]Une voiture a été déposée à votre garage[/b]\nQuand vous aurez le temps : prenez sa clé au comptoir (Garage du Coin), réparez-la, rendez-la. Toute la facture va au compte du garage."
	var r := {}
	h.regler_fiche(longue)
	await get_tree().process_frame
	var bas := h.panneau_fiche.get_global_rect().end.y
	var haut := h.compteur.global_position.y
	r.volant = h.compteur.visible and bas <= haut + 1.0
	r.dit = "Étape suivante" in h.lbl_fiche.text and "déposée à votre garage" in h.lbl_fiche.text
	jeu.descendre()
	await _images(3)
	h.regler_fiche(longue)
	r.a_pied = "Toute la facture" in h.lbl_fiche.text
	get_window().size = fenetre
	return [r.values().all(func(b: bool) -> bool: return b), "%s ; bas de la fiche %.0f, haut du compteur %.0f" % [r, bas, haut]]


## Couvre-culasse à reposer (pas encore permis) et joint à déposer, exactement au même endroit : le premier cachait le second, réparation
## impossible à la main.
func _test_points_superposes() -> Array:
	var inter := jeu.interactions
	var garde := inter.liste
	var n := Node3D.new()
	jeu.add_child(n)
	n.global_position = Vector3(500.0, 1.5, 500.0)
	var voisin := Node3D.new()
	jeu.add_child(voisin)
	voisin.global_position = n.global_position + Vector3(0.2, 0.0, 0.0)
	var mk := func(nom: String, noeud: Node3D, raison: String) -> Interactif:
		var i := Interactif.creer(nom, noeud, nom, func() -> void: pass)
		i.rayon = 0.12
		i.raison = func() -> String: return raison
		return i
	var bloque: Interactif = mk.call("bloque", n, "Changez d'abord la pièce.")
	var oeil := n.global_position + Vector3(0.0, 0.0, 1.5)
	var vise := func(l: Array[Interactif]) -> String:
		inter.liste = l
		var d := inter.mettre_a_jour(oeil, Vector3(0, 0, -1), 0.016, true)
		return "%s%s" % [inter.cible.nom, " + raison" if "Changez" in str(d.texte) else ""]
	var r := {}
	r.bloque_en_premier = vise.call([bloque, mk.call("faisable", n, "")] as Array[Interactif])
	r.bloque_en_second = vise.call([mk.call("faisable", n, ""), bloque] as Array[Interactif])
	# enlevé (voiture partie) : l'aide ou l'ami qui le tient encore ne l'interroge plus, son geste peut être déjà libéré
	var demande := [0]
	var parti: Interactif = mk.call("essai:parti", n, "")
	parti.visible = func() -> bool:
		demande[0] += 1
		return true
	inter.liste = [bloque] as Array[Interactif]
	inter.ajouter(parti)
	r.la = parti.est_visible() and demande[0] == 1
	inter.retirer_par_nom("essai:")
	r.enleve = not parti.est_visible() and demande[0] == 1 and bloque.est_visible() and inter.liste.size() == 1
	r.seul = vise.call([bloque] as Array[Interactif])
	r.voisin = vise.call([bloque, mk.call("a_cote", voisin, "")] as Array[Interactif])      # visé en plein, l'impossible garde la main
	inter.liste = garde
	inter.cible = null
	n.free()
	voisin.free()
	return [r == {"bloque_en_premier": "faisable", "bloque_en_second": "faisable", "la": true, "enleve": true, "seul": "bloque + raison", "voisin": "bloque + raison"}, str(r)]


## L'ordinateur du bureau s'ouvrait depuis la pelouse, à travers le mur. Pour chaque point fixe de chaque garage : visé du dehors, contre le mur
## le plus proche ; puis du dedans, à une longueur de bras.
func _test_a_travers_mur() -> Array:
	var inter := jeu.interactions
	var espace := jeu.get_world_3d().direct_space_state
	await _images(3)
	var traverses: Array[String] = []
	var caches: Array[String] = []
	var n := 0
	for g: Garage in Garage.par_zone.values():
		var r := g.interieur
		for i: Interactif in inter.liste.duplicate():
			if not is_instance_valid(i.noeud) or not i.noeud.is_inside_tree() or i.visible.is_valid() and i.nom.contains(":j"):
				continue
			var p := i.position()
			if not r.has_point(Vector2(p.x, p.z)) or p.y > 2.4:
				continue
			var bords := {"o": Vector3(r.position.x - 0.7, 1.65, p.z), "e": Vector3(r.end.x + 0.7, 1.65, p.z), "n": Vector3(p.x, 1.65, r.position.y - 0.7), "s": Vector3(p.x, 1.65, r.end.y + 0.7)}
			for b: Vector3 in bords.values():
				if b.distance_to(p) > i.portee:
					continue
				var q := PhysicsRayQueryParameters3D.create(b, p, Outils3D.COUCHE_MURS)
				if espace.intersect_ray(q).is_empty():
					continue                      # une porte ouverte : on voit dedans
				n += 1
				if not inter.derriere_un_mur(b, p):
					traverses.append(i.nom)
			var dedans := Vector3(r.get_center().x, 1.65, r.get_center().y)
			if inter.derriere_un_mur(p + (dedans - p).limit_length(1.2), p):
				caches.append(i.nom)
	return [n >= 5 and traverses.is_empty() and caches.is_empty(), "%d visées du dehors ; à travers le mur : %s ; cachés dedans : %s" % [n, ", ".join(traverses.slice(0, 6)) if not traverses.is_empty() else "aucun", ", ".join(caches.slice(0, 6)) if not caches.is_empty() else "aucun"]]


## Cinq parties de suite (ville pleine, carnet et carte ouverts, à pied puis au volant) : après chacune, aucun nœud ni
## Callable de la partie ne survit dans les variables statiques, et le nombre de nœuds ne grossit pas. L'arrêt propre du
## moteur juste après est vérifié par outils/tests.sh (code de sortie du moteur).
func _test_recommencer() -> Array:
	var restes: Array[String] = []
	var noeuds: Array[int] = []
	var orphelins: Array[int] = []
	# hors de l'arbre avant de commencer : les suites de tests que le lanceur n'a pas encore ajoutées
	var depart := int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	for n in 5:
		await _nouveau_jeu()
		var c := jeu.get_node("Circulation") as Circulation
		c.imposer_densite(80, 50)
		for i in 400:
			c.etape(0.05)
		await _appuyer("voiture")
		Carnet.ouvrir(jeu)
		Carte.instance.ouvrir_grande_carte()
		await _images(5)
		Interface.fermer_tout()
		jeu.queue_free()
		jeu = null
		for i in 3:
			await get_tree().process_frame
		if not Garage.par_zone.is_empty():
			restes.append("Garage.par_zone")
		if Carte.instance != null:
			restes.append("Carte.instance")
		if Qcm.courant != null:
			restes.append("Qcm.courant")
		if not AccesMonde._portes.is_empty():
			restes.append("AccesMonde._portes")
		for v: Variant in Habitacle._prototypes.values():
			if not v is PackedScene:
				restes.append("Habitacle._prototypes")
		if Partie.horloge_arretee() and not Partie.temps_fige:
			restes.append("horloge arrêtée")
		noeuds.append(int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)))
		orphelins.append(int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)))
	var ok: bool = restes.is_empty() and noeuds[4] <= noeuds[0] and orphelins.max() <= depart
	return [ok, "références restantes : %s ; nœuds après chaque partie : %s ; nœuds hors de l'arbre : %s (%d au départ)" % [
		"aucune" if restes.is_empty() else ", ".join(restes), str(noeuds), str(orphelins), depart]]


## « vue_atelier » (clic droit, croix haut), « noir » (N), « biens » (B) : touches par défaut, sans conflit, réattribuables ;
## une action sans touche par défaut (carte, vue de l'atelier) accepte aussi une touche choisie.
func _test_actions_pied() -> Array:
	var r := {}
	var touches := Reglages.touches.duplicate()
	Reglages.touches = {}
	Reglages.appliquer_touches()
	var clic := InputEventMouseButton.new()
	clic.button_index = MOUSE_BUTTON_RIGHT
	clic.pressed = true
	var croix := InputEventJoypadButton.new()
	croix.button_index = JOY_BUTTON_DPAD_UP
	croix.pressed = true
	r.vue = clic.is_action_pressed("vue_atelier") and croix.is_action_pressed("vue_atelier") and Reglages.nom_touche("vue_atelier") == "clic droit"
	r.conflits = ["vue_atelier", "noir", "biens"].all(func(a: String) -> bool:
		return Reglages.conflits(a).is_empty() and Reglages.contexte(a) == "pieton" and a in Reglages.ACTIONS_MODIFIABLES)
	jeu.descendre()
	await _images(5)
	await _appuyer("noir")
	await _images(3)
	r.noir = Interface.bloque_le_jeu()
	Interface.fermer_tout()
	await _images(3)
	await _appuyer("biens")
	await _images(3)
	r.biens = Interface.bloque_le_jeu()
	Interface.fermer_tout()
	# réattribution, sans écrire le fichier de réglages
	Reglages.touches = {"vue_atelier": KEY_V, "carte": KEY_L, "noir": KEY_O}
	Reglages.appliquer_touches()
	var touche := func(k: int, action: String) -> bool:
		var ev := InputEventKey.new()
		ev.physical_keycode = k
		ev.pressed = true
		return ev.is_action_pressed(action)
	r.reattribuees = touche.call(KEY_V, "vue_atelier") and touche.call(KEY_L, "carte") and touche.call(KEY_O, "noir") and not touche.call(KEY_N, "noir") \
		and not clic.is_action_pressed("vue_atelier") and croix.is_action_pressed("vue_atelier")
	Reglages.touches = touches
	Reglages.appliquer_touches()
	return [r.values().all(func(b: bool) -> bool: return b), str(r)]


## Dix moteurs à part quittent avec des tâches de fond en attente (sans Fermeture, ils se bloquent tous) ; et personne n'appelle
## SceneTree.quit() directement.
func _test_quitter() -> Array:
	var directs: Array[String] = []
	var dossiers: Array[String] = ["res://scripts", "res://modules"]
	while not dossiers.is_empty():
		var d: String = dossiers.pop_back()
		for sd in DirAccess.get_directories_at(d):
			dossiers.append(d.path_join(sd))
		for f in DirAccess.get_files_at(d):
			if f.ends_with(".gd") and f != "fermeture.gd" and FileAccess.get_file_as_string(d.path_join(f)).contains(".quit("):
				directs.append(f)
	var pids: Array[int] = []
	var signaux: Array[String] = []
	for i in 10:
		signaux.append(OS.get_user_data_dir().path_join("fermeture_%d_%d" % [OS.get_process_id(), i]))
		pids.append(OS.create_process(OS.get_executable_path(), ["--headless", "--audio-driver", "Dummy", "--path", ProjectSettings.globalize_path("res://"),
			"--script", "res://tests/cadre/fermeture_essai.gd", "--", signaux[i]]))
	# un moteur qui se ferme, même sur une machine chargée, continue de calculer ; un moteur bloqué ne calcule plus. On ne compte donc
	# pas le temps passé mais celui où son temps de calcul n'avance plus, à partir du moment où il demande à quitter.
	var fermes := 0
	var codes_justes := 0
	var bloques: Array[String] = []
	var suivi := {}                 # moteur → [dernier temps de calcul, instant où il a changé]
	var debut := Time.get_ticks_msec()
	var restants := range(10)
	while not restants.is_empty():
		OS.delay_msec(100)
		var t := Time.get_ticks_msec()
		for i: int in restants.duplicate():
			var p := pids[i]
			if not OS.is_process_running(p):
				fermes += 1
				codes_justes += int(OS.get_process_exit_code(p) == 7)
				restants.erase(i)
				continue
			var calcul := _temps_de_calcul(p)
			if not suivi.has(i) or suivi[i][0] != calcul or not FileAccess.file_exists(signaux[i]) and t - debut < 300000:
				suivi[i] = [calcul, t]
			if t - int(suivi[i][1]) > 15000 or t - debut > 420000:
				bloques.append("moteur %d : %s" % [i, _pile_du_moteur(p)])
				OS.kill(p)          # moteur lancé par ce test
				restants.erase(i)
	for c in signaux:
		if FileAccess.file_exists(c):
			DirAccess.remove_absolute(c)
	if not bloques.is_empty():
		FileAccess.open("res://tests/arret_bloque_quitter.txt", FileAccess.WRITE).store_string("\n\n".join(bloques))
	return [directs.is_empty() and fermes == 10 and codes_justes == 10, "%d moteurs fermés sur 10 (%.1f s, démarrage compris), code rendu juste : %d ; bloqués : %d%s ; appels directs à quit() : %s" % [
		fermes, (Time.get_ticks_msec() - debut) / 1000.0, codes_justes, bloques.size(), " (piles dans tests/arret_bloque_quitter.txt)" if bloques else "", directs]]


## Temps de calcul d'un programme, en battements du système ; ailleurs que sous Linux, l'heure : jamais jugé immobile.
func _temps_de_calcul(p: int) -> int:
	var f := FileAccess.open("/proc/%d/stat" % p, FileAccess.READ)
	if f == null:
		return Time.get_ticks_msec()
	var l := f.get_line().get_slice(") ", 1).split(" ")      # le nom entre parenthèses peut contenir des espaces
	return int(l[11]) + int(l[12]) if l.size() > 12 else 0


## Où en est chaque fil d'un moteur bloqué : pile de gdb s'il est installé, sinon l'appel système en cours.
func _pile_du_moteur(p: int) -> String:
	var sortie: Array = []
	if OS.execute("gdb", ["-q", "-batch", "-p", str(p), "-ex", "thread apply all bt 25"], sortie, true) == 0:
		return str(sortie[0])
	sortie.clear()
	OS.execute("sh", ["-c", "for t in /proc/%d/task/*; do echo \"$(cat $t/comm) : $(cat $t/wchan)\"; done" % p], sortie, true)
	return str(sortie[0]) if not sortie.is_empty() else "pile illisible"


## Un symbole absent des polices du jeu coûte environ 7 ms à chaque mise en page (recherche dans les polices du système).
func _test_symboles() -> Array:
	var police := ThemeDB.fallback_font
	var dossiers := ["res://scripts", "res://modules", "res://donnees"]
	var absents := {}
	var lus := 0
	while not dossiers.is_empty():
		var d: String = dossiers.pop_back()
		for sd in DirAccess.get_directories_at(d):
			dossiers.append(d.path_join(sd))
		for f in DirAccess.get_files_at(d):
			if not (f.ends_with(".gd") or f.ends_with(".json")):
				continue
			lus += 1
			var t := FileAccess.get_file_as_string(d.path_join(f))
			for i in t.length():
				var c := t.unicode_at(i)
				if c > 0x7e and not police.has_char(c):
					absents[String.chr(c)] = f
	var texte := RichTextLabel.new()
	texte.bbcode_enabled = true
	texte.custom_minimum_size.x = 290
	Interface.add_child(texte)
	var mesurer := func(tete: String) -> float:
		var debut := Time.get_ticks_usec()
		for k in 10:
			texte.text = "\n".join(range(14).map(func(i: int) -> String: return "%sDévisser le bouchon %d %d" % [tete, i, k]))
			texte.get_content_height()
		return (Time.get_ticks_usec() - debut) / 10000.0
	mesurer.call("▶ [b]➜[/b] ")
	var sans: float = mesurer.call("a [b]b[/b] ")
	var avec: float = mesurer.call("▶ [b]➜[/b] ")
	texte.queue_free()
	return [lus > 50 and absents.is_empty() and avec < sans * 4.0 + 0.5, "%d fichiers lus, symboles absents : %s ; mise en page %.2f ms sans symbole, %.2f ms avec" % [
		lus, absents, sans, avec]]


const TABLE_NOMS := "res://outils/noms_inspires.json"        # jamais livrée


func _motif_noms_reels() -> RegEx:
	var t: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(TABLE_NOMS))
	var l: Array = (t.marques as Dictionary).keys() + (t.interdits as Array)
	l.sort_custom(func(a: String, b: String) -> bool: return a.length() > b.length())
	# mots entiers, casse respectée : « Polonais » et « alpine » passent ; les enseignes en capitales aussi sont cherchées
	var grands := (t.marques as Dictionary).keys().map(func(x: String) -> String: return x.to_upper())
	return RegEx.create_from_string("(?<![\\p{L}\\p{N}_])(" + "|".join(l + grands) + ")(?![\\p{L}\\p{N}_])")


func _test_noms_inspires() -> Array:
	var motif := _motif_noms_reels()
	var trouve := func(t: String) -> bool: return motif.search(t) != null
	# le détecteur voit les vrais noms, et seulement eux
	var sait: bool = trouve.call("Une Renault Clio IV") and trouve.call("PEUGEOT · CITROËN") and trouve.call("1.5 dCi 90") and trouve.call("2.0 TSI") \
		and not trouve.call("Polonais, Clara, alpine, Noroît GT, seat_x, audio, Fordique")
	var fichiers := ["res://project.godot"]
	var dossiers := ["res://scripts", "res://modules", "res://donnees", "res://scenes", "res://ressources"]
	while not dossiers.is_empty():
		var d: String = dossiers.pop_back()
		for sd in DirAccess.get_directories_at(d):
			dossiers.append(d.path_join(sd))
		for f in DirAccess.get_files_at(d):
			if f.get_extension() in ["gd", "json", "tscn", "tres", "txt", "gdshader", "cfg"]:
				fichiers.append(d.path_join(f))
	var fautes := []
	for f: String in fichiers:
		for m in motif.search_all(FileAccess.get_file_as_string(f)):
			fautes.append("%s : %s" % [f.get_file(), m.get_string()])
	# listes : pas deux textes identiques ; noms de la table tels que décidés
	var t: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(TABLE_NOMS))
	var libelles := {}
	var ecarts := []
	for v: Dictionary in Catalogues.voitures():
		libelles[v.libelle] = true
		if v.nom_complet != t.modeles[v.id] or not (t.marques as Dictionary).values().has(v.mk):
			ecarts.append(v.id)
	var doublons := []
	var vus := {}                       # tous les groupes sont dans la même liste déroulante
	for g: Array in OutilsBE.table("ENGINES"):
		for x: Array in g[1]:
			if vus.has(x[0]):
				doublons.append(x[0])
			vus[x[0]] = true
	var boites := {}
	for k: String in OutilsBE.table("GEARSETS"):
		boites[OutilsBE.t("GEARSETS", k).n] = true
	var uniques: bool = libelles.size() == Catalogues.voitures().size() and doublons.is_empty() and boites.size() == (OutilsBE.table("GEARSETS") as Dictionary).size()
	return [sait and fichiers.size() > 250 and fautes.is_empty() and ecarts.is_empty() and uniques,
		"%d fichiers lus ; détecteur juste : %s ; noms réels : %s ; hors table : %s ; textes en double : %s, voitures et boîtes toutes distinctes : %s" % [
			fichiers.size(), sait, fautes.slice(0, 12), ecarts, doublons, uniques]]


func _test_anciens_noms() -> Array:
	var t: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(TABLE_NOMS))
	var rates := []
	for id: String in t.anciens:
		var a: Dictionary = t.anciens[id]
		var v := Catalogues.voiture(id)
		var plein := "%s %s %s" % [a.mk, a.nom, a.eng]
		for x: Array in [[plein, v.libelle], ["Voiture rendue : " + plein, "Voiture rendue : " + v.libelle], [plein + " · 2016 · 61 000 km", v.libelle + " · 2016 · 61 000 km"],
				["%s %s" % [a.nom, a.eng], "%s %s" % [v.nom_complet, v.eng.nom]]]:
			if NomsAnciens.convertir(x[0]) != x[1]:
				rates.append("%s → %s" % [x[0], NomsAnciens.convertir(x[0])])
	var avant := {"version": 2, "partie": {"argent": 12.5, "jour": 4, "minute": 600.0, "stats": {}}, "sections": {
		"atelier": {"ordres": [{"marque": "Renault", "modele": "Clio IV 1.5 dCi 90", "mdl": "clio4", "client": "Mme Golf"}], "hist": [{"voiture": "Volkswagen Golf IV 1.9 TDI 110"}]},
		"carriere": {"founded": "Renault Clio IV", "marque": {"nom": "Golf GTI", "models": [{"name": "Clio IV"}]},
			"car": {"id": "be:1", "nom": "Clio IV", "model": "be:1"}, "immo": {"cars": [{"nom": "Peugeot 208 I 1.2 VTi 82 · 2016 · 61 000 km", "model": "p208"}]}}}}
	var n := Sauvegarde.migrer(avant)
	var o: Dictionary = n.sections.atelier.ordres[0]
	var c: Dictionary = n.sections.carriere
	var bon: bool = int(n.version) == Sauvegarde.VERSION and o.marque == "Rivancel" and o.modele == "Thalie IV 1.5 diesel 90" and o.mdl == "clio4" and o.client == "Mme Golf" \
		and n.sections.atelier.hist[0].voiture == "Wolfen Noroît IV 1.9 diesel 110" and str(c.immo.cars[0].nom).begins_with("Montbel 28 1.2 essence 82 · 2016")
	var intact: bool = c.founded == "Renault Clio IV" and c.marque.nom == "Golf GTI" and c.marque.models[0].name == "Clio IV" and c.car.nom == "Clio IV"
	var debut := Time.get_ticks_usec()
	var gros := []
	for i in 2000:
		gros.append({"voiture": "Renault Clio IV 1.5 dCi 90", "client": "M. Lefèvre", "motif": "Voiture rendue : Peugeot 308 II 1.2 PureTech 110"})
	NomsAnciens.convertir(gros)
	var ms := (Time.get_ticks_usec() - debut) / 1000.0
	return [rates.is_empty() and bon and intact and ms < 400.0, "66 voitures sous quatre formes, manquées : %s ; partie version 2 convertie : %s ; textes du joueur intacts : %s ; 6 000 textes en %.0f ms" % [
		rates.slice(0, 6), bon, intact, ms]]
