class_name Jeu
extends Node3D
## Scène principale : assemble le monde (ciel, ville, garage), les voitures, le joueur (au volant ou à pied),
## la caméra, l'interface et les sons ; gère le passage voiture ↔ piéton (F), les interactions (E), la qualité.

const COULEURS_GAREES := [
	Color(0.7, 0.1, 0.1), Color(0.85, 0.85, 0.83), Color(0.1, 0.1, 0.12), Color(0.45, 0.5, 0.55),
	Color(0.2, 0.4, 0.25), Color(0.75, 0.6, 0.2),
]
const DISTANCE_PORTIERE := 2.6      ## on peut monter dans une voiture à moins de 2,6 m de son centre

var ciel: Ciel
var ville: Ville
var garage: Garage
var voiture: Voiture               ## la voiture du joueur
var voitures: Array[Voiture] = []  ## toutes les voitures (joueur, garées, clients)
var camera: CameraJeu
var hud: Hud
var ambiance: Ambiance
var bruitages: Bruitages
var pieton: Pieton
var interactions: Interactions
var atelier: Atelier   ## posé par modules/atelier.gd (lot Atelier)
var menu: MenuPause
var mode := "volant"               ## "volant" ou "pieton"
var modules: Array[ModuleDomaine] = []   ## domaines branchés depuis modules/ (voir ARCHITECTURE.md)
var reprendre_sauvegarde := true   ## au lancement, reprend la partie enregistrée s'il y en a une (faux pour les tests)
var voiture_conduite: Voiture      ## voiture où se trouve le joueur (au volant)
var etape := Callable()            ## EcranDemarrage : (texte, part) → attend une image ; vide : construction d'un trait
var pret := false                  ## la partie est bâtie
signal fini                        ## vient de l'être
var _action_hud := {"texte": "", "progression": -1.0}


func _ready() -> void:
	# avec l'écran de démarrage, une image passe entre deux étapes ; sans lui (tests, nouvelle partie), tout se bâtit d'un trait
	if etape.is_valid():
		await etape.call("La ville se construit…", 0.05)
	_preparer_ma_voiture()
	ciel = Ciel.new()
	ciel.name = "Ciel"
	add_child(ciel)
	ville = Ville.new()
	ville.name = "Ville"
	if etape.is_valid():
		var dire := etape                 # sans `self` dans la fonction
		ville.etape = func(part: float) -> void: await dire.call("La ville se construit…", 0.05 + 0.55 * part)
	add_child(ville)
	if not ville.prete:
		await ville.finie
	if etape.is_valid():
		await etape.call("Le garage ouvre ses portes…", 0.6)
	garage = Garage.new()
	garage.name = "Garage"
	add_child(garage)
	garage.pont.voitures = func() -> Array[Voiture]: return voitures
	# voiture du joueur : sur la voie de droite de la rue principale, cap à l'est
	voiture = _nouvelle_voiture(Color(0.13, 0.32, 0.62), Vector3(6.0, 0.0, Ville.VOIE), PI * 0.5)
	voiture.name = "VoitureJoueur"
	voiture.nom_affiche = "Votre compacte"
	_voitures_garees()
	camera = CameraJeu.new()
	camera.name = "Camera"
	add_child(camera)
	camera.current = true
	hud = Hud.new()
	hud.name = "Hud"
	add_child(hud)
	ambiance = Ambiance.new()
	ambiance.name = "Ambiance"
	add_child(ambiance)
	bruitages = Bruitages.new()
	bruitages.name = "Bruitages"
	add_child(bruitages)
	var son_pont := Bruitages.new()
	son_pont.name = "SonPont"
	add_child(son_pont)
	garage.pont.son = son_pont
	pieton = Pieton.new()
	pieton.name = "Pieton"
	pieton.sol = ville.hauteur_sol
	add_child(pieton)
	camera.tete_pieton = pieton.tete
	interactions = Interactions.new()
	interactions.name = "Interactions"
	interactions.bruitages = bruitages
	add_child(interactions)
	_interactions_garage()
	menu = MenuPause.new()
	menu.name = "Menu"
	add_child(menu)
	monter(voiture)
	ciel.regler_heure(Partie.minute)          # le menu s'ouvre sur une partie en pause : sans cela, première image de nuit
	ville.regler_nuit(ciel.nuit)
	Reglages.change.connect(appliquer_qualite)
	get_window().size_changed.connect(appliquer_qualite)
	appliquer_qualite()
	Sauvegarde.enregistrer_section("joueur", _sauver, _charger)
	if etape.is_valid():
		await etape.call("Clients, circulation et carrière arrivent…", 0.75)
	_brancher_modules()
	if etape.is_valid():
		await etape.call("Votre partie…", 0.95)
	if get_tree().current_scene == self:
		Signalement.suivre(self)
	if reprendre_sauvegarde and Sauvegarde.existe():
		Sauvegarde.charger.call_deferred()
	elif reprendre_sauvegarde:                # partie neuve : dans la rue du Garage du Coin, qu'on voit devant soi
		voiture.placer(Vector3(-16.0, 0.0, -Ville.VOIE), -PI * 0.5)
	if reprendre_sauvegarde and not MenuPrincipal.passer and not "--sans-menu" in OS.get_cmdline_user_args():
		MenuPrincipal.ouvrir.call_deferred(self)
	MenuPrincipal.passer = false
	print(VersionJeu.nom() + " " + VersionJeu.texte() + " — prêt en %.1f s (Godot %s, rendu %s, %d voitures en scène, %d points d'interaction, catalogue : %d modèles, %d pièces, %d module(s) de domaine)" % [
		Time.get_ticks_msec() / 1000.0, Engine.get_version_info().string, RenderingServer.get_current_rendering_method(), voitures.size(), interactions.liste.size(),
		Catalogues.voitures().size(), Catalogues.pieces().size(), modules.size()])
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	pret = true
	fini.emit()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--fermer-apres="):      # contrôle des exports : sort à cette image par le chemin du joueur
			while Engine.get_process_frames() < int(a.get_slice("=", 1)):
				await get_tree().process_frame
			print("Fermeture demandée")
			Fermeture.quitter(get_tree())


## La voiture du joueur (0,4 s de calcul) se bâtit dans un autre fil pendant que la ville se construit : la vieille
## Noroît du départ, et celles de la partie à reprendre (la sienne, puis les voitures clientes à l'atelier).
func _preparer_ma_voiture() -> void:
	FabriqueVoitures.preparer(str(Concessions.VIEILLE.model))
	if reprendre_sauvegarde:
		var sections: Variant = Sauvegarde.lire_fichier(Sauvegarde.fichier).get("sections")
		if sections is Dictionary and sections.get("carriere") is Dictionary and sections.carriere.get("car") is Dictionary:
			FabriqueVoitures.preparer(str(sections.carriere.car.get("model", "")))
		if sections is Dictionary and sections.get("atelier") is Dictionary and sections.atelier.get("ordres") is Array:
			for o: Variant in sections.atelier.ordres:
				if o is Dictionary:
					FabriqueVoitures.preparer(str(o.get("mdl", "")))


## Découvre et branche les modules de domaine (fichiers modules/*.gd héritant de ModuleDomaine).
func _brancher_modules() -> void:
	for f: String in ModuleDomaine.scripts_du_dossier("res://modules/"):
		var m: Variant = load("res://modules/" + f).new()
		if m is ModuleDomaine:
			(m as ModuleDomaine).jeu = self
			modules.append(m)
		else:
			push_warning("modules/%s n'hérite pas de ModuleDomaine : ignoré" % f)
	modules.sort_custom(func(a: ModuleDomaine, b: ModuleDomaine) -> bool: return a.priorite < b.priorite)
	for m in modules:
		add_child(m)
		m.brancher()


## Ajoute une voiture au monde (clients) ; `retirer_voiture` l'enlève.
## `modele` connu d'avance : la voiture est bâtie une seule fois (sinon le modèle par défaut, puis `changer_modele`).
func ajouter_voiture(c: Color, pos: Vector3, cap: float, modele := "") -> Voiture:
	return _nouvelle_voiture(c, pos, cap, modele)


func retirer_voiture(v: Voiture) -> void:
	if v == voiture_conduite:
		descendre()
	voitures.erase(v)
	v.queue_free()


func _nouvelle_voiture(c: Color, pos: Vector3, cap: float, modele := "") -> Voiture:
	var v := Voiture.new()
	if not Catalogues.voiture(modele).is_empty():
		v.modele_id = modele
	v.couleur = c
	v.sol = ville.hauteur_sol
	add_child(v)
	v.placer(pos, cap)
	voitures.append(v)
	return v


## Cette physique est-elle celle de la voiture que le joueur conduit ? Les voitures des clients roulent avec la même : leurs chocs ne sont
## pas les siens (sans cela, un client qui touchait une patrouille lui coûtait 2 250 €).
func est_conduite(p: PhysiqueVoiture) -> bool:
	return mode == "volant" and voiture_conduite != null and voiture_conduite.physique == p


## Quelques voitures garées le long du trottoir (elles se poussent si on les heurte), jamais sur la place d'un client de garage.
func _voitures_garees() -> void:
	var s := Ville.STATIONNEMENT
	var places := [
		[Vector3(-30.0, 0, s), PI * 0.5], [Vector3(-45.0, 0, s), PI * 0.5], [Vector3(62.0, 0, s), PI * 0.5],
		[Vector3(-42.0, 0, -s), -PI * 0.5], [Vector3(80.0, 0, -s), -PI * 0.5], [Vector3(-s, 0, 40.0), 0.0],
	]
	for i in places.size():
		var v := _nouvelle_voiture(COULEURS_GAREES[i % COULEURS_GAREES.size()], places[i][0], places[i][1])
		v.name = "Garee%d" % i
		v.carrosserie.ombre_simplifiee()


## Interactions fixes du garage : commande du pont élévateur.
func _interactions_garage() -> void:
	var pont := garage.pont
	var cmd := Interactif.creer("pont", pont.commande, func() -> String:
		if pont.en_mouvement():
			return "Pont en mouvement…"
		return "Baisser le pont élévateur" if pont.hauteur > 0.01 else "Lever le pont élévateur", func() -> void:
		if pont.hauteur > 0.01:
			pont.baisser()
		else:
			pont.lever())
	cmd.raison = func() -> String:
		if pont.en_mouvement():
			return "Attendez la fin du mouvement."
		return pont.raison_baisser() if pont.hauteur > 0.01 else pont.raison_lever()
	cmd.rayon = 0.3
	interactions.ajouter(cmd)


# ═══════════ Voiture ↔ piéton ═══════════

## Le joueur prend le volant de la voiture v.
func monter(v: Voiture) -> void:
	mode = "volant"
	voiture_conduite = v
	v.pilote = true
	pieton.actif = false
	pieton.visible = false
	pieton.process_mode = Node.PROCESS_MODE_DISABLED
	camera.voiture = v
	camera.changer_mode(camera.mode if camera.mode in CameraJeu.VUES else "poursuite")
	bruitages.jouer("portiere")
	Partie.emettre("joueur:monte", {"voiture": v})


## Le joueur descend de la voiture (à l'arrêt ou presque).
func descendre() -> bool:
	var v := voiture_conduite
	if v == null:
		return false
	if v.vitesse_kmh() > 6.0:
		Interface.notifier("Arrêtez-vous avant de descendre.", "attention")
		return false
	var sortie := v.point_de_sortie(get_world_3d().direct_space_state)
	v.pilote = false
	voiture_conduite = null
	mode = "pieton"
	pieton.process_mode = Node.PROCESS_MODE_INHERIT
	pieton.visible = true
	pieton.actif = true
	pieton.placer(Vector3(sortie.x, ville.hauteur_sol(sortie.x, sortie.z), sortie.z), v.physique.ry)
	camera.changer_mode("pieton")
	bruitages.jouer("portiere")
	Partie.emettre("joueur:descend", {"voiture": v})
	return true


## Voiture la plus proche dans laquelle le joueur à pied peut monter (ou null).
func voiture_proche() -> Voiture:
	var meilleure: Voiture = null
	var dmin := DISTANCE_PORTIERE
	for v in voitures:
		if not is_nan(v.hauteur_imposee):   # la voiture est sur le pont élévateur
			continue
		if not v.commande_externe.is_empty() or v.verrouillee:
			continue
		var d := Vector2(v.global_position.x - pieton.global_position.x, v.global_position.z - pieton.global_position.z).length()
		if d < dmin:
			dmin = d
			meilleure = v
	return meilleure


# ═══════════ Sauvegarde : voiture du joueur et position ═══════════

## Section « joueur » de la sauvegarde : voiture du joueur, à pied ou au volant.
func _sauver() -> Dictionary:
	var p := voiture.physique
	var d := {"voiture": {"x": p.x, "z": p.z, "ry": p.ry, "km": voiture.kilometres}, "mode": mode}
	if mode == "pieton":
		d["pieton"] = {"x": pieton.position.x, "z": pieton.position.z, "ry": pieton.rotation.y}
	elif voiture_conduite != voiture:
		d["mode"] = "pieton"   # au volant d'une voiture de client : on reprendra à pied à côté
		var s := voiture_conduite.point_de_sortie(get_world_3d().direct_space_state)
		d["pieton"] = {"x": s.x, "z": s.z, "ry": voiture_conduite.physique.ry + PI}
	return d


func _charger(d: Dictionary) -> void:
	if d.is_empty():
		return
	var vd: Dictionary = d.get("voiture", {})
	if voiture_conduite and voiture_conduite != voiture:
		descendre()
	voiture.placer(Vector3(float(vd.get("x", 6.0)), 0, float(vd.get("z", Ville.VOIE))), float(vd.get("ry", PI * 0.5)))
	voiture.kilometres = float(vd.get("km", 0.0))
	if d.get("mode", "volant") == "pieton" and d.has("pieton"):
		if mode == "volant":
			descendre()
		var pd: Dictionary = d.pieton
		pieton.placer(Vector3(float(pd.x), 0, float(pd.z)), float(pd.ry) - PI)
	elif mode == "pieton":
		monter(voiture)


func appliquer_qualite() -> void:
	var q := Reglages.qualite
	ciel.regler_qualite(q)
	ville.regler_qualite(q)
	var vp := get_viewport()
	vp.msaa_3d = Reglages.anticrenelage()
	vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA if q <= 1 else Viewport.SCREEN_SPACE_AA_DISABLED
	# Ultra : antialiasing temporel en plus du MSAA ×4 (Forward+ seulement)
	vp.use_taa = q >= 3 and RenderingServer.get_current_rendering_method() == "forward_plus"
	vp.scaling_3d_scale = CarteGraphique.echelle(q, float(get_window().size.y))
	if RenderingServer.get_current_rendering_method() == "forward_plus":      # agrandissement net (FSR 1) plutôt que flou
		vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR if vp.scaling_3d_scale < 1.0 else Viewport.SCALING_3D_MODE_BILINEAR
	vp.mesh_lod_threshold = 4.0 if q == 0 else 1.0


func _process(delta: float) -> void:
	ciel.regler_heure(Partie.minute)
	ville.regler_nuit(ciel.nuit)
	garage.regler_jour(1.0 - ciel.nuit, Reglages.qualite, camera.global_position)
	ambiance.nuit = ciel.nuit
	ambiance.niveau = Reglages.ambiance
	ambiance.dedans = garage.contient(camera.global_position)
	ciel.dedans = move_toward(ciel.dedans, 1.0 if ambiance.dedans else 0.0, delta * 2.0)
	for v in voitures:
		v.phares_allumes = ciel.nuit > 0.45 and (v.pilote or not v.commande_externe.is_empty())
	# commandes générales (lues à chaque image : elles marchent aussi avec les actions simulées des tests)
	if not get_tree().paused and Interface.touches_libres():
		if Input.is_action_just_pressed("voiture"):
			if mode == "volant":
				descendre()
			else:
				var v := voiture_proche()
				if v:
					monter(v)
		if Input.is_action_just_pressed("performances"):
			Reglages.modifier("afficher_performances", not Reglages.afficher_performances)
		if Input.is_action_just_pressed("vue") and mode == "volant":
			camera.vue_suivante()
	# interactions à pied
	_action_hud = interactions.mettre_a_jour(pieton.tete.global_position, pieton.direction_regard(), delta, mode == "pieton" and not get_tree().paused and not Interface.bloque_le_jeu())
	_mettre_a_jour_hud()


## Au volant près du pont : aide au placement (avancer, reculer, se décaler), comme un guidage de station de lavage.
func _guide_pont() -> String:
	var pont := PontElevateur.proche(voiture_conduite) if voiture_conduite else null
	if pont == null:
		return ""
	var o: Dictionary = atelier.ordre_de_voiture(voiture_conduite) if atelier else {}
	if o.get("etat", "") == "travail" and PremierClient.phase(atelier, o) in ["ramener", "rendre"]:
		return ""                      # travail fini : on sort, on ne lève plus
	var conseils := pont.conseils(voiture_conduite)
	if conseils.is_empty():
		return "[color=#7fe08a][b]Bien placé sur le pont.[/b][/color] Arrêtez-vous, descendez (%s) et levez le pont à la commande." % Reglages.nom_touche("voiture")
	return "[b]Pont élévateur :[/b] " + ", ".join(conseils) + "."


func _mettre_a_jour_hud() -> void:
	hud.regler_performances(Reglages.afficher_performances)
	hud.regler_compteur(voiture_conduite if mode == "volant" else null)
	hud.ranger(mode == "volant" and camera.mode == "interieur", voiture_conduite.vitesse_kmh() if voiture_conduite else 0.0, get_process_delta_time(),
		Carte.instance.guide if is_instance_valid(Carte.instance) else null)
	var texte: String = _action_hud.texte
	if mode == "pieton" and texte == "":
		var v := voiture_proche()
		if v:
			texte = "[b][color=#fbb83f]%s[/color][/b] Monter dans la voiture (%s)" % [Reglages.nom_touche("voiture"), v.nom_affiche]
	elif mode == "pieton" and interactions.cible and interactions.cible.nom.ends_with(":habitacle"):
		texte += "\n[b][color=#fbb83f]%s[/color][/b] Prendre le volant" % Reglages.nom_touche("voiture")
	if mode == "volant" and texte == "":
		texte = _guide_pont()
	hud.regler_action(texte, _action_hud.progression)
	if Reglages.manette_active:
		hud.regler_aide(("Stick G : diriger · RT / LT : accélérer, freiner · %s : frein à main · %s : vue · %s : descendre · %s : klaxon · %s : carte · %s : carnet · Start : menu" if mode == "volant"
			else "Stick G : marcher · stick D : regarder · %s : courir · %s : se baisser · %s : agir · %s : monter · %s : carrière · %s : carte · %s : carnet · Start : menu") % (
			["frein_main", "vue", "voiture", "klaxon", "carte", "carnet"] if mode == "volant" else ["courir", "accroupir", "interagir", "voiture", "carriere", "carte", "carnet"]).map(Reglages.nom_bouton))
	elif mode == "volant":
		var rapports := ""
		if Reglages.boite_manuelle:
			rapports = "%s / %s : rapports · " % [Reglages.nom_touche("rapport_plus"), Reglages.nom_touche("rapport_moins")]
		hud.regler_aide("%s %s %s %s : conduire · %s%s : frein à main · %s : vue · %s : descendre · %s : klaxon · %s : carte · %s : carnet · Échap : menu" % [
			Reglages.nom_touche("avancer"), Reglages.nom_touche("gauche"), Reglages.nom_touche("reculer"), Reglages.nom_touche("droite"),
			rapports, Reglages.nom_touche("frein_main"), Reglages.nom_touche("vue"), Reglages.nom_touche("voiture"), Reglages.nom_touche("klaxon"),
			Reglages.nom_touche("carte"), Reglages.nom_touche("carnet")])
	else:
		hud.regler_aide("%s %s %s %s : marcher · %s : courir · %s : se baisser · souris : regarder · %s : agir · %s : monter · %s : carte · %s : carnet · Échap : menu" % [
			Reglages.nom_touche("avancer"), Reglages.nom_touche("gauche"), Reglages.nom_touche("reculer"), Reglages.nom_touche("droite"),
			Reglages.nom_touche("courir"), Reglages.nom_touche("accroupir"), Reglages.nom_touche("interagir"), Reglages.nom_touche("voiture"), Reglages.nom_touche("carte"), Reglages.nom_touche("carnet")])
