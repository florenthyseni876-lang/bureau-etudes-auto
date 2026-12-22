extends ModuleDomaine
## Module « gestes » (lot 4b) : branche les familles de gestes détaillés sur l'atelier (scripts/atelier/gestes/).
## Chaque famille hérite de GestesTravail et prend en charge un groupe de pièces (roues, freins et pneus ; filtres, batterie, bougies, courroies, embrayage…).


func _init() -> void:
	priorite = 55   # après l'atelier (50)


func brancher() -> void:
	name = "ModuleGestes"
	if jeu.atelier == null:
		return
	jeu.atelier.enregistrer_gestes(GestesFreins)
	jeu.atelier.enregistrer_gestes(GestesPieces)
