extends ModuleDomaine
## Module « carnet » (exemple de module de domaine) : la touche Tab (Select à la manette) ouvre le carnet du joueur.


func brancher() -> void:
	name = "ModuleCarnet"


func _process(_delta: float) -> void:
	if get_tree().paused or not Interface.touches_libres():
		return
	if Input.is_action_just_pressed("carnet"):
		Carnet.ouvrir(jeu)
