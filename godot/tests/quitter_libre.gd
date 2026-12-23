extends Node
## Quitter le jeu depuis le bureau d'études libre du menu principal (lancé par tests/domaines/bureau.gd, dans son propre moteur) :
## une partie est enregistrée, le menu s'ouvre, une voiture est dessinée, puis la fenêtre est fermée par sa croix.

const PARTIE := "user://test_quitter_libre.json"


func _ready() -> void:
	Sauvegarde.fichier = PARTIE            # jamais la vraie sauvegarde du joueur
	_derouler.call_deferred()


func _derouler() -> void:
	var arbre := get_tree()
	arbre.current_scene = null
	arbre.change_scene_to_file("res://scenes/jeu.tscn")
	await arbre.scene_changed
	var jeu := arbre.current_scene as Jeu
	for i in 5:
		await arbre.process_frame
	Partie.argent = 777.0
	Sauvegarde.sauvegarder()
	DirAccess.copy_absolute(ProjectSettings.globalize_path(PARTIE), ProjectSettings.globalize_path(PARTIE + ".temoin"))
	if not jeu.has_node("MenuPrincipal"):
		MenuPrincipal.ouvrir(jeu)
	for i in 3:
		await arbre.process_frame
	Partie.argent = 5.0                    # si quelque chose enregistrait la partie en quittant, cela se verrait
	var p := EcranConception.ouvrir_libre(jeu.get_meta("carriere"), true)
	for i in 3:
		await arbre.process_frame
	p._change("bore", 94.0)
	print("QUITTER LIBRE")
	Interface.notification(NOTIFICATION_WM_CLOSE_REQUEST)
