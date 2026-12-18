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
