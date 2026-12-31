extends Node
## Partie interrompue pendant la construction d'une unité des régions (lancé par tests/domaines/fermeture.gd, un moteur
## par essai) : -- <unité> <images> <quitter|nouvelle>.
## Attend que l'unité soit en construction, laisse passer <images> images, puis quitte le jeu ou relance une partie
## (par le menu). Écrit « FERMETURE <état> » avant d'agir.

var _unite := ""
var _images := 0
var _action := ""


func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	_unite = a[0]
	_images = int(a[1])
	_action = a[2]
	Sauvegarde.fichier = "user://tests_fermeture.json"   # jamais la vraie sauvegarde du joueur
	MenuPrincipal.passer = true   # le menu met le jeu en pause : rien ne se construirait dessous
	_derouler.call_deferred()


func _derouler() -> void:
	var arbre := get_tree()
	arbre.current_scene = null   # ce nœud n’est plus la scène : il survit aux changements
	arbre.change_scene_to_file("res://scenes/jeu.tscn")
	await arbre.scene_changed
	var u := await _approcher()
	print("FERMETURE %s %s" % [_unite, u.etat])
	match _action:
		"quitter":
			Fermeture.quitter(arbre)
			return
		"nouvelle":
			Sauvegarde.effacer()
			MenuPrincipal.nouvelle_partie(arbre.current_scene as Jeu)
			while not arbre.current_scene is Jeu or arbre.current_scene.process_mode == Node.PROCESS_MODE_DISABLED:      # par l'écran de démarrage
				await arbre.process_frame
			u = await _approcher()
			print("FERMETURE nouvelle partie %s" % u.etat)
	for i in 30:
		await arbre.process_frame
	Fermeture.quitter(arbre)


## Place la caméra sur l'unité et attend _images images de sa construction.
func _approcher() -> Dictionary:
	var regions := Regions.instance
	var u := {}
	for x in regions.unites:
		if x.id == _unite:
			u = x
	var jeu := get_tree().current_scene as Jeu
	jeu.camera.set_process(false)
	jeu.camera.set_physics_process(false)
	var c := (u.boite as Rect2).get_center()
	jeu.camera.global_position = Vector3(c.x, 30.0, c.y)
	regions._file.assign([u])
	var attente := 0
	while u.etat == "attente":
		await get_tree().process_frame
		attente += 1
		if attente > 600:
			push_error("%s : la construction ne démarre pas (jeu en pause : %s)" % [_unite, get_tree().paused])
			get_tree().quit(1)
			return u
	for i in _images:
		await get_tree().process_frame
	return u
