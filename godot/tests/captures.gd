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
	}


func _ready() -> void:
	dossier = ProjectSettings.globalize_path("res://captures")
	DirAccess.make_dir_recursive_absolute(dossier)
	Etat.temps_fige = true
	jeu = JEU.instantiate()
	add_child(jeu)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	await get_tree().process_frame
	var demandes := OS.get_cmdline_user_args()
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
		var chemin := dossier.path_join(nom + ".png")
		img.save_png(chemin)
		print("Capture : ", chemin, " (", img.get_width(), "×", img.get_height(), ")")
		mesures.append(_mesure(nom))
	# performances de rendu (rendu logiciel ici : les temps ne valent que pour comparer, pas les FPS réels)
	var f := FileAccess.open(dossier.path_join("performances.txt"), FileAccess.WRITE if demandes.is_empty() else FileAccess.READ_WRITE)
	if f:
		f.seek_end()
		f.store_string("\n".join(mesures) + "\n")
		f.close()
	get_tree().quit(0)


## Compteurs de rendu de la dernière image : appels de rendu, primitives, objets, mémoire vidéo, temps CPU.
func _mesure(nom: String) -> String:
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
