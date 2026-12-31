class_name PreparationPolice
extends Node
## Prépare les livrées de la police (LivreePolice) dès que le préchauffage a calculé leurs modèles : une à la fois, dans un fil de
## travail. Tant qu'une livrée n'est pas prête, l'unité garde sa caisse simple : rien n'est jamais calculé dans une image du jeu.

static var _pretes := {}         ## id → {pres, loin : ArrayMesh partagés par les unités ; rampe : hauteur des cabochons}

var _file: Array[String] = []
var _tache := -1
var _id := ""
var _modele := {}
var _resultat := {}


func _ready() -> void:
	name = "PreparationPolice"
	for id: String in UnitePolice.MODELES:
		if not _pretes.has(id) and not _file.has(id):
			_file.append(id)


static func prete(id: String) -> bool:
	return _pretes.has(id) and FabriqueVoitures.est_en_cache(id)


static func livree(id: String) -> Dictionary:
	return _pretes[id]


func _process(_delta: float) -> void:
	if _tache >= 0:
		if WorkerThreadPool.is_task_completed(_tache):
			_poser()
		return
	for id in _file:
		if FabriqueVoitures.est_en_cache(id):
			_lancer(id)
			return
	if _file.is_empty():
		set_process(false)


func _lancer(id: String) -> void:
	_file.erase(id)
	_id = id
	var m := FabriqueVoitures.modele(id)
	_modele = {"car": m.car, "S": m.S, "centre_essieux": m.centre_essieux, "pieces": m.pieces_caisse, "coque": m.geo_coque}      # le fil ne lit pas le modèle partagé
	_tache = WorkerThreadPool.add_task(func() -> void: _resultat = LivreePolice.construire(_modele), false, "livrée de police")


func _poser() -> void:
	WorkerThreadPool.wait_for_task_completion(_tache)
	_tache = -1
	var l := {}
	for k: String in ["pres", "loin"]:
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, _resultat[k])
		m.surface_set_material(0, MateriauxVoiture.garniture())
		l[k] = m
	l["rampe"] = _resultat.rampe
	_pretes[_id] = l
	_resultat = {}
	_modele = {}


## Captures et essais : tout de suite, en attendant (jamais pendant le jeu).
func finir() -> void:
	while _tache >= 0 or not _file.is_empty():
		if _tache < 0:
			_lancer(_file[0])
		_poser()


func _exit_tree() -> void:
	if _tache >= 0:
		WorkerThreadPool.wait_for_task_completion(_tache)
		_tache = -1
