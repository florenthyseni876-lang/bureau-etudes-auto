class_name BaieDetaillee
extends Node
## Compartiment moteur détaillé d'une voiture ouverte ou levée (CompartimentMoteur), à la place du maillage simple des voitures fermées :
## un seul maillage, donc aucun appel de dessin de plus. Tout se calcule dans un fil de travail ; ici on ne fait que poser le résultat.

const MEMOIRE := 6                 ## modèles gardés en mémoire (les voitures de l'atelier se répètent)
static var _faits := {}            ## id de modèle → {"fixe", "pieces"} (données seules)
static var _verrou := Mutex.new()

var carrosserie: Carrosserie
var ouverte := false
var levee := false
var _absentes := {}                ## pièces déposées : les gestes montrent les leurs
var _version := 0                  ## change quand une pièce part ou revient
var _posee := -1                   ## version affichée ou en calcul
var _mesh: ArrayMesh
var _tache := -1
var _resultat: Array = []
var obstacles: TriangleMesh        ## ce qui peut cacher un point de travail (Visibilite), repère du modèle ; null tant qu'il se calcule
var _obstacles_faits: TriangleMesh


func montrer_piece(id: String, oui: bool) -> void:
	if _absentes.has(id) == oui:
		if oui:
			_absentes.erase(id)
		else:
			_absentes[id] = true
		_version += 1


## Remet toutes les pièces d'origine (fin de réparation).
func tout_remettre() -> void:
	if not _absentes.is_empty():
		_absentes.clear()
		_version += 1


func prete() -> bool:
	return _mesh != null and _tache < 0 and _posee == _version


func _process(_delta: float) -> void:
	if _tache >= 0 and WorkerThreadPool.is_task_completed(_tache):
		WorkerThreadPool.wait_for_task_completion(_tache)
		_tache = -1
		_mesh = ArrayMesh.new()
		_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, _resultat)
		_mesh.surface_set_material(0, MateriauxVoiture.baie())
		_resultat = []
		obstacles = _obstacles_faits
	var voulue := ouverte or levee
	if voulue and _tache < 0 and _posee != _version:
		_posee = _version
		_tache = WorkerThreadPool.add_task(_calculer.bind(carrosserie.modele.id, carrosserie.modele.baie_params, _absentes.duplicate(), carrosserie.modele, carrosserie._pieces_chassis.keys()), false, "compartiment moteur")
	carrosserie.poser_baie(_mesh if voulue and _mesh else null)


## Quelque chose a changé autour du compartiment (pièce du châssis démontée à part) : les obstacles sont à refaire.
func rafraichir() -> void:
	_version += 1


func _calculer(id: String, params: Dictionary, absentes: Dictionary, modele: Dictionary, separees: Array) -> void:
	_verrou.lock()
	var d: Dictionary = _faits.get(id, {})
	_verrou.unlock()
	if d.is_empty():
		d = CompartimentMoteur.construire(params)
		_verrou.lock()
		while _faits.size() >= MEMOIRE:
			_faits.erase(_faits.keys()[0])
		_faits[id] = d
		_verrou.unlock()
	var baie := CompartimentMoteur.assembler(d, absentes)
	_resultat = baie.vers_tableaux()
	_obstacles_faits = Visibilite.obstacles(modele, baie, separees)


## La voiture disparaît : le calcul en cours se termine d'abord.
func _exit_tree() -> void:
	if _tache >= 0:
		WorkerThreadPool.wait_for_task_completion(_tache)
		_tache = -1
