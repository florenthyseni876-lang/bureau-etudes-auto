extends ModuleDomaine
## Module « voitures » (lot 1) : préchauffe en tâche de fond le cache des 66 modèles dès le début de la partie
## (scripts/voitures/prechauffage_voitures.gd). Les autres domaines peuvent demander un modèle en priorité :
##   jeu.get_node("ModuleVoitures/Prechauffage").prioriser("clio5")


var prechauffage: PrechauffageVoitures


func brancher() -> void:
	name = "ModuleVoitures"
	priorite = 5
	prechauffage = PrechauffageVoitures.new()
	prechauffage.name = "Prechauffage"
	add_child(prechauffage)


## Le décor reflété par les peintures suit le jour et les garages.
func _process(_delta: float) -> void:
	if jeu and jeu.ciel:
		MateriauxVoiture.regler_decor(1.0 - jeu.ciel.nuit, jeu.ciel.dedans)
