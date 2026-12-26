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


## Plans découverts dans tests/plans/*.gd (une instance de PlansCaptures par fichier) : nom → [minute, Callable].
func _plans() -> Dictionary:
	var tout := {}
	var fichiers := Array(DirAccess.get_files_at("res://tests/plans/")).filter(func(f: String) -> bool: return f.ends_with(".gd"))
	fichiers.sort()
	for f: String in fichiers:
		var p: PlansCaptures = load("res://tests/plans/" + f).new()
		p.jeu = jeu
		add_child(p)
		tout.merge(p.plans())
	return tout


func _ready() -> void:
	dossier = ProjectSettings.globalize_path("res://captures")
	DirAccess.make_dir_recursive_absolute(dossier)
	Partie.temps_fige = true
	# arguments lus AVANT de créer la partie (le menu et l'aide affichent alors les bonnes lettres)
	var demandes: Array = []
	Reglages.qualite = 2      # sinon : le réglage conseillé à la carte de cette machine (bas en rendu logiciel)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--clavier="):
			Reglages.disposition = 1 if a.get_slice("=", 1) == "azerty" else 2   # comme le réglage « Lettres affichées »
		elif a.begins_with("--qualite="):
			Reglages.qualite = clampi(int(a.get_slice("=", 1)), 0, 3)
		elif a.begins_with("--interface="):          # taille de l'interface (0 à 2) : la plus grande laisse le moins de place aux textes
			Reglages.taille_interface = clampi(int(a.get_slice("=", 1)), 0, Reglages.ECHELLES.size() - 1)
			get_window().content_scale_factor = Reglages.ECHELLES[Reglages.taille_interface]
		elif a != "":
			demandes.append(a)
	Sauvegarde.fichier = "user://captures_sauvegarde.json"
	jeu = JEU.instantiate()
	jeu.reprendre_sauvegarde = false
	add_child(jeu)
	jeu.atelier.prochain_client = INF
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	await get_tree().process_frame
	var plans := _plans()
	var noms: Array = demandes if not demandes.is_empty() else plans.keys()
	for nom: String in noms:
		if not plans.has(nom):
			push_warning("Capture inconnue : " + nom)
			continue
		Partie.minute = plans[nom][0]
		for salle: Interieur in [(jeu.get_meta("carriere") as Carriere).logis, (jeu.get_meta("carriere") as Carriere).usines]:
			salle.sortir()                  # salle où le plan précédent est resté : la ville y est cachée
		if jeu.camera.mode == "libre":      # caméra posée par le plan précédent
			jeu.camera.changer_mode("pieton" if jeu.mode == "pieton" else "poursuite")
		await (plans[nom][1] as Callable).call()
		await CompteAffichage.new(jeu).attendre_les_vitrines()
		await _attendre(24)
		var img := get_viewport().get_texture().get_image()
		# en mode Compatibility, les images sont préfixées « compat_ » (elles ne remplacent pas celles du rendu Forward+)
		var fichier := ("compat_" if RenderingServer.get_current_rendering_method() == "gl_compatibility" else "") + nom
		# autre définition que 1280 × 720 (RESOLUTION=1366x768 outils/captures.sh …) : suffixe « _1366x768 »
		if img.get_size() != Vector2i(1280, 720):
			fichier += "_%dx%d" % [img.get_width(), img.get_height()]
		if Reglages.qualite != 2:                                  # autre réglage que « Haute » : suffixe « _bas », « _moyen », « _ultra »
			fichier += ["_bas", "_moyen", "", "_ultra"][Reglages.qualite]
		if Reglages.taille_interface != 0:
			fichier += "_interface_%d" % Reglages.taille_interface
		var chemin := dossier.path_join(fichier + ".png")
		img.save_png(chemin)
		print("Capture : ", chemin, " (", img.get_width(), "×", img.get_height(), ")")
		mesures.append(_mesure(fichier.trim_prefix("compat_")))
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
	Fermeture.quitter(get_tree())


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
