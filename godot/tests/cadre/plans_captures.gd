class_name PlansCaptures
extends Node
## Base d'un fichier de plans de captures (tests/plans/<domaine>.gd) :
##
##   extends PlansCaptures
##   func plans() -> Dictionary:
##       return {"nom_de_la_capture": [minute_du_jour, _plan_truc]}
##   func _plan_truc() -> void:
##       jeu.camera.changer_mode("libre") …       # prépare la vue ; le lanceur attend puis enregistre l'image
##
## Le lanceur (tests/captures.gd) découvre seul tous les fichiers de tests/plans/ ; les images vont dans godot/captures/.

var jeu: Jeu


func plans() -> Dictionary:
	return {}


func _attendre(images: int) -> void:
	for i in images:
		await get_tree().process_frame


## Rue principale, vue haute depuis le carrefour vers le garage, voiture du joueur au premier plan.


func _a_pied() -> void:
	if jeu.mode == "volant":
		jeu.descendre()


## Le client attend au comptoir ; le joueur le vise : « E Accueillir… ».
