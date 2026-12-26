class_name BaieDetaillee
extends Node
## Mécanique détaillée d'une voiture ouverte ou levée, à la place des maillages simples des voitures fermées : le compartiment moteur
## (CompartimentMoteur) et le dessous (ChassisVoiture, version fine). Un maillage chacun, donc aucun appel de dessin de plus.
## Tout se calcule dans un fil de travail ; ici on ne fait que poser le résultat.

const MEMOIRE := 6                 ## modèles gardés en mémoire (les voitures de l'atelier se répètent)
static var _faits := {}            ## "baie:id" ou "dessous:id" → détail (données seules)
static var _verrou := Mutex.new()


## Un maillage à refaire quand sa version change.
class Canal:
	var version := 0
	var posee := -1                ## version affichée ou en calcul
	var mesh: ArrayMesh
	var tache := -1
	var resultat: Array = []

	func prete() -> bool:
		return mesh != null and tache < 0 and posee == version

	func attendre() -> void:
		if tache >= 0:
			WorkerThreadPool.wait_for_task_completion(tache)
			tache = -1

	## Vrai quand un nouveau maillage vient d'arriver.
	func recevoir() -> bool:
		if tache < 0 or not WorkerThreadPool.is_task_completed(tache):
			return false
		attendre()
		mesh = ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, resultat)
		mesh.surface_set_material(0, MateriauxVoiture.baie())
		resultat = []
		return true


var carrosserie: Carrosserie
var ouverte := false
var levee := false
var attendue := false             ## sur le pont, capot fermé : on calcule d'avance, pour que tout soit prêt à l'ouverture
var baie := Canal.new()
var dessous := Canal.new()
var moteur := {}                   ## détail du compartiment (fixe et pièces), une fois calculé
var chassis := {}                  ## version fine du châssis, une fois calculée
var obstacles: Array = []          ## ce qui peut cacher un point de travail (Visibilite), repère du modèle ; vide tant qu'il se calcule
var _obstacles_faits: Array = []
var _absentes := {}                ## pièces du moteur déposées : les gestes montrent les leurs


func montrer_piece(id: String, oui: bool) -> void:
	if _absentes.has(id) == oui:
		if oui:
			_absentes.erase(id)
		else:
			_absentes[id] = true
		baie.version += 1


## Remet toutes les pièces d'origine (fin de réparation).
func tout_remettre() -> void:
	if not _absentes.is_empty():
		_absentes.clear()
		baie.version += 1


## Le châssis a perdu ou retrouvé une pièce : ce qu'elle cachait est aussi à refaire (obstacles, calculés avec la baie).
func dessous_change() -> void:
	dessous.version += 1
	baie.version += 1


func prete() -> bool:
	return baie.prete() and (not levee or dessous.prete())


func _process(_delta: float) -> void:
	var id: String = carrosserie.modele.id
	if baie.recevoir():
		obstacles = _obstacles_faits
		if moteur.is_empty():
			_verrou.lock()
			moteur = _faits.get("baie:" + id, {})
			_verrou.unlock()
	if (ouverte or levee or attendue) and baie.tache < 0 and baie.posee != baie.version:
		baie.posee = baie.version
		baie.tache = WorkerThreadPool.add_task(_calculer_baie.bind(id, carrosserie.modele, _absentes.duplicate(), carrosserie.etat_chassis()), false, "compartiment moteur")
	carrosserie.poser_baie(baie.mesh if (ouverte or levee) else null)
	if dessous.recevoir() and chassis.is_empty():
		_verrou.lock()
		chassis = _faits.get("dessous:" + id, {})
		_verrou.unlock()
		if not chassis.is_empty():            # beaucoup de modèles à la suite : ce calcul a pu sortir de la mémoire partagée, les pièces restent simples
			carrosserie.affiner_pieces_chassis(chassis)
	if (levee or attendue) and dessous.tache < 0 and dessous.posee != dessous.version:
		dessous.posee = dessous.version
		dessous.tache = WorkerThreadPool.add_task(_calculer_dessous.bind(id, carrosserie.modele.car, carrosserie.modele.chassis_params, carrosserie.etat_chassis()), false, "dessous de la voiture")
	carrosserie.poser_dessous(dessous.mesh if levee else null)


static func _garder(cle: String, construire: Callable) -> Dictionary:
	_verrou.lock()
	var d: Dictionary = _faits.get(cle, {})
	_verrou.unlock()
	if d.is_empty():
		d = construire.call()
		_verrou.lock()
		while _faits.size() >= MEMOIRE * 2:
			_faits.erase(_faits.keys()[0])
		_faits[cle] = d
		_verrou.unlock()
	return d


func _calculer_baie(id: String, modele: Dictionary, absentes: Dictionary, etat: Dictionary) -> void:
	var g := CompartimentMoteur.assembler(_garder("baie:" + id, CompartimentMoteur.construire.bind(modele.baie_params)), absentes)
	baie.resultat = g.vers_tableaux()
	var ch := _garder("dessous:" + id, ChassisVoiture.construire.bind(modele.car, modele.chassis_params, true))
	_obstacles_faits = Visibilite.obstacles(modele, g, ChassisVoiture.assembler(ch, etat.separees, etat.retirees))


func _calculer_dessous(id: String, car: Dictionary, params: Dictionary, etat: Dictionary) -> void:
	var ch := _garder("dessous:" + id, ChassisVoiture.construire.bind(car, params, true))
	dessous.resultat = ChassisVoiture.assembler(ch, etat.separees, etat.retirees).vers_tableaux()


## La voiture disparaît : les calculs en cours se terminent d'abord.
func _exit_tree() -> void:
	baie.attendre()
	dessous.attendre()
