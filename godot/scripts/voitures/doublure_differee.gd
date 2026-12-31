class_name DoublureDifferee
extends Node
## Doublure d'un habitacle détaillé (DoublureVoiture), calculée dans un fil de travail la première fois qu'un modèle est vu de près, puis
## gardée avec le modèle : le préchauffage des 66 ne la paie pas.

var _modele := {}
var _habitacle: Habitacle
var _decalage: Vector3
var _portee := 0.0
var _tache := -1
var _tableaux: Array = []


func preparer(modele: Dictionary, habitacle: Habitacle, decalage: Vector3, portee: float) -> void:
	_modele = modele
	_habitacle = habitacle
	_decalage = decalage
	_portee = portee
	if not modele.has("doublure"):
		_tache = WorkerThreadPool.add_task(_calculer, true, "doublure de l'habitacle")


## Fil de travail : une forme à lui, car les mesures de FormeCaisse sont gardées en mémoire au fur et à mesure.
func _calculer() -> void:
	var S := FormeCaisse.creer(_modele.car)
	_tableaux = DoublureVoiture.construire(S, _modele.geo_coque, _modele.geo_habitacle, ChassisVoiture.assembler(_modele.chassis, [], [])).vers_tableaux()


func _process(_delta: float) -> void:
	if _tache < 0 or WorkerThreadPool.is_task_completed(_tache):
		finir()


func finir() -> void:
	if _habitacle == null:
		return
	_attendre()
	if not _modele.has("doublure"):
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, _tableaux)
		mesh.surface_set_material(0, DoublureVoiture.materiau())
		_modele["doublure"] = mesh
	_tableaux = []
	_habitacle.poser_doublure(_modele.doublure, _decalage, minf(_portee, Carrosserie.portee_detail))
	_habitacle = null
	set_process(false)


func _attendre() -> void:
	if _tache >= 0:
		WorkerThreadPool.wait_for_task_completion(_tache)
		_tache = -1


## La voiture disparaît : le calcul en cours se termine d'abord.
func _exit_tree() -> void:
	_attendre()
