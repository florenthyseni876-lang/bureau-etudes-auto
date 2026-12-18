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
