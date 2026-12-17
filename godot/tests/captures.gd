extends Node
## Prend les captures d'écran du prototype (1280 × 720) dans godot/captures/.
## Lancement (il faut un affichage, réel ou virtuel) :
##   godot --path godot --resolution 1280x720 res://tests/captures.tscn -- [nom1 nom2 …]
## Sans nom : toutes les captures. Chaque capture prépare la scène (heure, voiture, caméra), attend que l'image
## se stabilise (caméra lissée, ombres), puis enregistre un PNG.

const JEU := preload("res://scenes/jeu.tscn")

var jeu: Jeu
var dossier := ""
var mesures: Array[String] = []


## Plans : nom → [heure (minutes), fonction de préparation].
func _plans() -> Dictionary:
	return {
		"rue_jour": [10.5 * 60, _plan_rue],
		"rue_nuit": [22.5 * 60, _plan_rue],
		"voiture_poursuite": [15.0 * 60, _plan_poursuite],
		"voiture_interieur": [11.0 * 60, _plan_interieur],
		"garage_exterieur": [9.5 * 60, _plan_garage_exterieur],
		"garage_interieur": [10.0 * 60, _plan_garage_interieur],
		"pont_leve": [10.0 * 60, _plan_pont_leve],
		"comptoir": [16.0 * 60, _plan_comptoir],
		"guidage_pont": [10.0 * 60, _plan_guidage],
		"client_comptoir": [9.0 * 60, _plan_client_comptoir],
		"vidange_pont": [10.5 * 60, _plan_vidange],
		"remplissage": [11.0 * 60, _plan_remplissage],
		"facture": [11.5 * 60, _plan_facture],
		"menu_reglages": [12.0 * 60, _plan_menu],
		"ultra_performances": [17.5 * 60, _plan_ultra],
	}


func _ready() -> void:
	dossier = ProjectSettings.globalize_path("res://captures")
	DirAccess.make_dir_recursive_absolute(dossier)
	Etat.temps_fige = true
	Etat.fichier = "user://captures_sauvegarde.json"
	jeu = JEU.instantiate()
	jeu.reprendre_sauvegarde = false
	add_child(jeu)
	jeu.atelier.prochain_client = INF
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	await get_tree().process_frame
	var demandes: Array = []
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--clavier="):
			Reglages.disposition = 1 if a.get_slice("=", 1) == "azerty" else 2   # comme le réglage « Lettres affichées »
		elif a != "":
			demandes.append(a)
	var plans := _plans()
	var noms: Array = demandes if not demandes.is_empty() else plans.keys()
	for nom: String in noms:
		if not plans.has(nom):
			push_warning("Capture inconnue : " + nom)
			continue
		Etat.minute = plans[nom][0]
		await (plans[nom][1] as Callable).call()
		await _attendre(24)
		var img := get_viewport().get_texture().get_image()
		# en mode Compatibility, les images sont préfixées « compat_ » (elles ne remplacent pas celles du rendu Forward+)
		var fichier := ("compat_" if RenderingServer.get_current_rendering_method() == "gl_compatibility" else "") + nom
		var chemin := dossier.path_join(fichier + ".png")
		img.save_png(chemin)
		print("Capture : ", chemin, " (", img.get_width(), "×", img.get_height(), ")")
		mesures.append(_mesure(nom))
	# performances de rendu : une ligne par vue, mise à jour (les autres vues gardent leur dernière mesure)
	var chemin_perf := dossier.path_join("performances.txt")
	var lignes := {}
	if FileAccess.file_exists(chemin_perf):
		for l in FileAccess.get_file_as_string(chemin_perf).split("\n"):
			if l.strip_edges() != "" and not l.begins_with("#"):
				lignes[l.get_slice(" ", 0)] = l
	for m in mesures:
		lignes[m.get_slice(" ", 0)] = m
	var f := FileAccess.open(chemin_perf, FileAccess.WRITE)
	if f:
		f.store_string("# Dernière image de chaque capture (rendu logiciel lavapipe, 1280×720, qualité haute) : appels de rendu, primitives,\n")
		f.store_string("# objets dessinés, mémoire vidéo. « process » = temps total d'une image en rendu LOGICIEL (≈ 4 images/s), pas des FPS réels.\n")
		f.store_string("# Les lignes « compat_ » sont le mode Compatibility (OpenGL).\n")
		var ordre: Array = plans.keys()
		var noms_tries: Array = lignes.keys()
		noms_tries.sort_custom(func(a: String, b: String) -> bool:
			var ia := ordre.find(a.trim_prefix("compat_")) * 2 + (1 if a.begins_with("compat_") else 0)
			var ib := ordre.find(b.trim_prefix("compat_")) * 2 + (1 if b.begins_with("compat_") else 0)
			return ia < ib)
		for n: String in noms_tries:
			f.store_string(lignes[n] + "\n")
		f.close()
	get_tree().quit(0)


## Compteurs de rendu de la dernière image : appels de rendu, primitives, objets, mémoire vidéo, temps CPU.
func _mesure(nom: String) -> String:
	if RenderingServer.get_current_rendering_method() == "gl_compatibility":
		nom = "compat_" + nom
	var ligne := "%-20s appels de rendu %4d · primitives %7d · objets %4d · mémoire vidéo %5.0f Mo · process %.1f ms · physique %.1f ms" % [
		nom,
		Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
		Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME),
		Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME),
		Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0,
		Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0,
		Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0,
	]
	print(ligne)
	return ligne


func _attendre(images: int) -> void:
	for i in images:
		await get_tree().process_frame


## Rue principale, vue haute depuis le carrefour vers le garage, voiture du joueur au premier plan.
func _plan_rue() -> void:
	jeu.voiture.placer(Vector3(14.0, 0, Ville.VOIE), PI * 0.5)
	jeu.camera.changer_mode("libre")
	jeu.camera.global_position = Vector3(2.0, 4.2, 9.5)
	jeu.camera.look_at(Vector3(30.0, 2.0, -6.0))
	jeu.camera.fov = 70.0


func _plan_poursuite() -> void:
	jeu.voiture.placer(Vector3(-20.0, 0, Ville.VOIE), PI * 0.5)
	jeu.camera.changer_mode("poursuite")
	# quelques secondes de conduite pour que la caméra soit en place derrière la voiture lancée
	jeu.voiture.commande_externe = {"gaz": 0.35, "volant": 0.0}
	await _attendre(16)
	jeu.voiture.commande_externe = {}


func _plan_interieur() -> void:
	jeu.voiture.placer(Vector3(-40.0, 0, Ville.VOIE), PI * 0.5)
	jeu.camera.changer_mode("interieur")


func _plan_garage_exterieur() -> void:
	jeu.voiture.placer(Vector3(31.0, 0, -11.0), PI * 0.2)
	jeu.camera.changer_mode("libre")
	jeu.camera.global_position = Vector3(18.0, 2.4, 6.5)
	jeu.camera.look_at(Vector3(33.0, 2.6, -16.0))
	jeu.camera.fov = 65.0


## À pied dans le garage : la voiture du joueur sur le pont (en bas), établi, étagère.
func _plan_garage_interieur() -> void:
	jeu.garage.pont.regler_hauteur(0.0, null)
	jeu.voiture.placer(Garage.CENTRE_PONT, PI)
	await _attendre(2)
	jeu.descendre()
	jeu.pieton.placer(Vector3(34.5, 0, -18.0), PI)
	jeu.pieton.regarder(Vector3(27.0, 1.2, -28.0))


## Pont levé, voiture en l'air, le joueur à côté de la colonne, regard vers le dessous de caisse.
func _plan_pont_leve() -> void:
	jeu.voiture.placer(Garage.CENTRE_PONT, PI)
	await _attendre(2)
	jeu.descendre()
	jeu.garage.pont.regler_hauteur(PontElevateur.HAUT, jeu.voiture)
	jeu.pieton.placer(Vector3(31.3, 0, -24.3), PI)
	jeu.pieton.regarder(jeu.garage.pont.commande.global_position)


## Le comptoir d'accueil, vu de l'atelier.
func _plan_comptoir() -> void:
	jeu.voiture.placer(Vector3(28.2, 0, -12.0), PI)
	await _attendre(2)
	jeu.descendre()
	jeu.pieton.placer(Vector3(37.0, 0, -24.5), PI)
	jeu.pieton.regarder(Vector3(40.2, 1.05, -20.8))


## Au volant, en entrant au garage : l'aide au placement sur le pont s'affiche.
func _plan_guidage() -> void:
	jeu.garage.pont.regler_hauteur(0.0, null)
	jeu.voiture.placer(Vector3(28.6, 0, -23.0), PI)
	if jeu.mode != "volant":
		jeu.monter(jeu.voiture)
	jeu.camera.changer_mode("poursuite")


func _a_pied() -> void:
	if jeu.mode == "volant":
		jeu.descendre()


## Le client attend au comptoir ; le joueur le vise : « E Accueillir… ».
func _plan_client_comptoir() -> void:
	jeu.atelier.faire_venir_client(true)
	await _attendre(2)
	jeu.atelier.client.global_position = jeu.garage.place_client
	jeu.atelier.client.chemin.clear()
	jeu.voiture.placer(Vector3(10.0, 0, Ville.VOIE), PI * 0.5)
	await _a_pied()
	jeu.pieton.placer(Vector3(40.0, 0, -23.0), 0.0)
	jeu.pieton.regarder(jeu.garage.comptoir.global_position)


## Pont levé, bac sous le carter, bouchon dévissé : l'huile coule ; le joueur vise le filtre.
func _plan_vidange() -> void:
	var a := jeu.atelier
	if a.voiture_client == null:
		a.faire_venir_client(true)
		await _attendre(2)
	a.accepter()
	a.client.global_position = Vector3(38.5, 0, -17.2)
	a.client.chemin.clear()
	a.voiture_client.placer(Garage.CENTRE_PONT, PI)
	await _attendre(2)
	jeu.garage.pont.regler_hauteur(PontElevateur.HAUT, a.voiture_client)
	a.e.fournitures = true
	a.e.bac = "pose"
	a.e.bouchon = "retire"
	a.e.coule = true
	a.e.vidange = 0.25
	await _a_pied()
	await _attendre(4)   # la voiture monte avec le pont avant qu'on la vise
	var pv: Node3D = a._points["vidange"]
	jeu.pieton.placer(Vector3(pv.global_position.x + 0.6, 0, pv.global_position.z + 2.6), 0.0)
	await _attendre(2)
	jeu.pieton.regarder(Vector3(pv.global_position.x, 1.05, pv.global_position.z))


## Capot ouvert, on verse l'huile : la jauge de remplissage monte.
func _plan_remplissage() -> void:
	var a := jeu.atelier
	jeu.garage.pont.regler_hauteur(0.0, null)
	a.e.merge({"bac": "range", "bac_vide": true, "bouchon": "serre", "coule": false, "vidange": 1.0, "filtre": "neuf", "capot": true, "remplissage_ouvert": true, "verse": 2.6}, true)
	await _attendre(12)
	var pr: Node3D = a._points["remplissage"]
	jeu.pieton.placer(Vector3(pr.global_position.x + 0.3, 0, pr.global_position.z - 1.55), 0.0)
	await _attendre(2)
	jeu.pieton.regarder(pr.global_position)
	await _attendre(3)
	Input.action_press("interagir")
	await _attendre(3)


## Voiture rendue : la facture et la part du joueur.
func _plan_facture() -> void:
	Input.action_release("interagir")
	var a := jeu.atelier
	a.e.merge({"verse": 4.0, "rempli": true, "trop": false, "remplissage_ouvert": false, "capot": false, "jauge": true}, true)
	a.voiture_client.placer(Vector3(31.5, 0, -12.6), PI)
	jeu.pieton.placer(Vector3(40.0, 0, -23.0), 0.0)
	jeu.pieton.regarder(jeu.garage.comptoir.global_position)
	await _attendre(3)
	a.rendre()


## Menu Échap ouvert sur les réglages.
func _plan_menu() -> void:
	jeu.menu.ouvrir()
	jeu.menu._montrer_reglages(true)


## Qualité Ultra et compteur de performances (F3) dans la rue, en fin d'après-midi.
func _plan_ultra() -> void:
	if jeu.menu.ouvert:
		jeu.menu.fermer()
	Reglages.qualite = 3
	Reglages.afficher_performances = true
	jeu.appliquer_qualite()
	jeu.voiture.placer(Vector3(14.0, 0, Ville.VOIE), PI * 0.5)
	if jeu.mode != "volant":
		jeu.monter(jeu.voiture)
	jeu.camera.changer_mode("libre")
	jeu.camera.global_position = Vector3(2.0, 4.2, 9.5)
	jeu.camera.look_at(Vector3(30.0, 2.0, -6.0))
	jeu.camera.fov = 70.0
