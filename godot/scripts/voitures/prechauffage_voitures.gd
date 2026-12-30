class_name PrechauffageVoitures
extends Node
## Préchauffage du cache des voitures : dès le début de la partie, les 66 modèles sont calculés en tâche de fond
## (WorkerThreadPool, quelques fils à la fois) et assemblés sur le fil principal à raison d'UN modèle par image
## (≈ quelques ms) : aucune voiture ne bloque une image quand elle apparaît (client, circulation, concession).
## Les modèles demandés en priorité (`prioriser(id)`) passent devant.

signal modele_pret(id: String)
signal termine

static var attendre := true      ## les tests ne l'attendent pas : ils font arriver des voitures tout de suite

var _file: Array[String] = []
var _paralleles := 2
var fini := false
var ids: Array = []   ## modèles à préchauffer (vide : tout le catalogue)


func _ready() -> void:
	_paralleles = clampi(OS.get_processor_count() - 2, 1, 4)
	var liste: Array = ids if not ids.is_empty() else Catalogues.voitures().map(func(v: Dictionary) -> String: return str(v.id))
	for id: String in liste:
		if not FabriqueVoitures.est_en_cache(id):
			_file.append(id)


## Tous les modèles sont-ils calculés ? Avant cela (la première demi-minute, plus sur un petit processeur), l'équipe, les
## clients au noir, le tuning et les pannes sur la route patientent : leur voiture figerait l'image.
static func pret(jeu: Node) -> bool:
	var p := jeu.get_node_or_null("ModuleVoitures/Prechauffage") as PrechauffageVoitures
	return not attendre or p == null or p.fini


## Nouvelle partie : rien à attendre, les calculs commencés serviront à la suivante. En quittant le jeu, on attend les fils et on oublie tout.
func _exit_tree() -> void:
	if Fermeture.en_cours:
		FabriqueVoitures.attendre_tout()
	else:
		FabriqueVoitures.abandonner_la_file()


## Fait passer un modèle en tête (il va bientôt apparaître).
func prioriser(id: String) -> void:
	_file.erase(id)
	if not FabriqueVoitures.demander(id):
		fini = false


func _process(_delta: float) -> void:
	for id: String in FabriqueVoitures.avancer(1):
		modele_pret.emit(id)
	while FabriqueVoitures.en_cours() < _paralleles and not _file.is_empty():
		FabriqueVoitures.preparer(_file.pop_front())
	if not fini and _file.is_empty() and FabriqueVoitures.en_cours() == 0 and FabriqueVoitures.nb_calcules() == 0:
		fini = true
		termine.emit()
