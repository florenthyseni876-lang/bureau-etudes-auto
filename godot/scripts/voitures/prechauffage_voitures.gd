class_name PrechauffageVoitures
extends Node
## Préchauffage du cache des voitures : dès le début de la partie, les 66 modèles sont calculés en tâche de fond
## (WorkerThreadPool, quelques fils à la fois) et assemblés sur le fil principal à raison d'UN modèle par image
## (≈ quelques ms) : aucune voiture ne bloque une image quand elle apparaît (client, circulation, concession).
## Les modèles demandés en priorité (`prioriser(id)`) passent devant.

signal modele_pret(id: String)
signal termine

var _file: Array[String] = []
var _paralleles := 2
var fini := false


func _ready() -> void:
	_paralleles = clampi(OS.get_processor_count() - 2, 1, 4)
	for v: Dictionary in Catalogues.voitures():
		if not FabriqueVoitures.est_en_cache(str(v.id)):
			_file.append(str(v.id))


## En quittant la partie : on attend les calculs en cours (ils ne doivent pas survivre à la scène).
func _exit_tree() -> void:
	FabriqueVoitures.attendre_tout()


## Fait passer un modèle en tête (il va bientôt apparaître).
func prioriser(id: String) -> void:
	_file.erase(id)
	_file.push_front(id)
	fini = false


func _process(_delta: float) -> void:
	for id: String in FabriqueVoitures.avancer(1):
		modele_pret.emit(id)
	while FabriqueVoitures.en_cours() < _paralleles and not _file.is_empty():
		FabriqueVoitures.preparer(_file.pop_front())
	if not fini and _file.is_empty() and FabriqueVoitures.en_cours() == 0 and FabriqueVoitures.nb_calcules() == 0:
		fini = true
		termine.emit()
