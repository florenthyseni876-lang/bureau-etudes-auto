extends ModuleDomaine
## Module « atelier » (lot 4a) : installe l'atelier (clients, ordres de travail, gestes, facturation) dans la partie.
## `jeu.atelier` reste l'accès commun (tests, carnet, captures).


func _init() -> void:
	priorite = 50   # avant les modules qui s'appuient sur l'atelier


func brancher() -> void:
	name = "ModuleAtelier"
	var a := Atelier.new()
	a.name = "Atelier"
	a.jeu = jeu
	jeu.atelier = a
	jeu.add_child(a)


## Guide de l'atelier (H, à pied seulement : au volant, H est le klaxon).
func _process(_delta: float) -> void:
	if get_tree().paused or Interface.bloque_le_jeu() or jeu.atelier == null:
		return
	if jeu.mode == "pieton" and Input.is_action_just_pressed("guide"):
		GuideAtelier.ouvrir(jeu.atelier)
