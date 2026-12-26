class_name SuiteTests
extends Node
## Base d'une suite de tests de domaine. Un fichier tests/domaines/<domaine>.gd hérite de cette classe et déclare ses tests :
##
##   extends SuiteTests
##   func tests() -> Array:
##       return [["Nom lisible du test", _test_truc]]
##   func _test_truc() -> Array:
##       ...                             # le lanceur fournit une partie neuve (`jeu`) avant chaque test
##       return [ok, "message détaillé (valeurs mesurées)"]
##
## Le lanceur (tests/cadre/lanceur.gd) découvre seul tous les fichiers de tests/domaines/ : rien d'autre à modifier.
## Outils fournis : la scène de jeu `jeu`, avancer d'images, appuyer ou maintenir une action, viser un point à pied,
## faire un geste d'atelier, conduire une voiture par des points.

const JEU := preload("res://scenes/jeu.tscn")
## Troisième élément d'un test qui limite un temps de calcul : outils/tests.sh le lance seul, après les autres.
const MESURE := "mesure"
## Troisième élément d'un test qui compare des règles sans toucher à la scène : ceux qui se suivent partagent la même, remise à la partie
## neuve par une sauvegarde prise au départ. Bâtir la ville prend une à deux secondes à chaque test.
const PARTAGE := "partage"

var jeu: Jeu
var _donnees_neuves := {}             ## tests PARTAGE : la partie neuve, à rétablir avant chacun


## À redéfinir : [[nom, Callable → Array [ok: bool, message: String]] ou [nom, Callable, MESURE], …]
func tests() -> Array:
	return []


## Partie pour un test PARTAGE : la scène du précédent s'il l'était aussi, avec les données d'une partie neuve.
func _partie_partagee() -> void:
	if _donnees_neuves.is_empty():
		await _nouveau_jeu()
		_donnees_neuves = JSON.parse_string(JSON.stringify(Sauvegarde.vers_dictionnaire()))
		return
	Interface.fermer_tout()
	Partie.temps_fige = true
	Sauvegarde.appliquer(JSON.parse_string(JSON.stringify(_donnees_neuves)))
	await _images(3)


## Recharge une scène de jeu neuve (chaque test part du même état).
func _nouveau_jeu() -> void:
	_donnees_neuves = {}
	if jeu:
		jeu.queue_free()
		await get_tree().process_frame
	Interface.fermer_tout()
	Partie.depuis_dictionnaire({"argent": 150.0, "jour": 1, "minute": 600.0})
	jeu = JEU.instantiate()
	jeu.reprendre_sauvegarde = false
	add_child(jeu)
	jeu.atelier.prochain_client = INF   # pas de client automatique pendant les tests (sauf celui qu'on fait venir)
	# rues vides pendant les tests (la circulation a ses propres tests, qui la remplissent)
	var circ := jeu.get_node_or_null("Circulation") as Circulation
	if circ:
		circ.imposer_densite(0, 0)
		circ.vider()
	var police := jeu.get_node_or_null("Police") as Police
	if police:
		police.active = false
		police.reinitialiser()
	await _images(3)


func _images(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


# ═══════════ Conduite ═══════════

## Pied au plancher sur la rue principale : chronomètre 0-100 km/h dans la vraie scène (physique, boîte, collisions).


## Appuie sur une action pendant une image (comme une vraie touche).
func _appuyer(action: String) -> void:
	Input.action_press(action)
	await get_tree().process_frame
	await get_tree().process_frame
	Input.action_release(action)
	await get_tree().process_frame


func _maintenir(action: String, secondes: float) -> void:
	Input.action_press(action)
	await _images(int(secondes * 60.0))
	Input.action_release(action)
	await get_tree().process_frame


## Le piéton se place près d'un point et le vise.
func _viser(n: Node3D, distance: float = 1.2, decalage: Vector3 = Vector3(1, 0, 1)) -> void:
	var p := n.global_position
	var d := decalage.normalized() * distance
	jeu.pieton.placer(Vector3(p.x + d.x, 0.0, p.z + d.z), 0.0)
	await _images(2)
	jeu.pieton.regarder(p)
	await _images(3)


func _nom_cible() -> String:
	return jeu.interactions.cible.nom if jeu.interactions.cible else "(rien)"


## Vise un point, vérifie que l'action attendue est proposée, puis appuie (ou maintient) E.


## Vise un point, vérifie que l'action attendue est proposée, puis appuie (ou maintient) E.
func _geste(n: Node3D, nom_attendu: String, maintien: float = 0.0, journal: Array[String] = [], decalage := Vector3(1, 0, 1), distance := 1.2) -> bool:
	await _viser(n, distance, decalage)
	var cible := _nom_cible()
	if cible != nom_attendu:
		journal.append("cible « %s » au lieu de « %s »" % [cible, nom_attendu])
		return false
	var raison := jeu.interactions.cible.pourquoi_pas()
	if raison != "":
		journal.append("%s refusé : %s" % [nom_attendu, raison])
		return false
	if maintien > 0.0:
		await _maintenir("interagir", maintien + 0.1)
	else:
		await _appuyer("interagir")
	return true


## Conduit une voiture par commandes jusqu'à un point (marche avant), avec le pilote automatique du jeu.


## Conduit une voiture par commandes jusqu'à un point (marche avant), avec le pilote automatique du jeu.
func _conduire(v: Voiture, points: Array[Vector3]) -> void:
	var c := ConducteurAuto.new()
	jeu.add_child(c)
	c.vitesse_croisiere = 10.0
	c.vitesse_finale = 4.0
	c.precision = 0.3
	c.demarrer(v, points)
	var t := 0.0
	while c.voiture.commande_externe.size() > 0 and t < 30.0:
		await _images(1)
		t += 1.0 / 60.0
	c.queue_free()


func _evenement_action(action: String) -> void:
	var ev := InputEventAction.new()
	ev.action = action
	ev.pressed = true
	Input.parse_input_event(ev)
	await get_tree().process_frame
	var ev2 := InputEventAction.new()
	ev2.action = action
	ev2.pressed = false
	Input.parse_input_event(ev2)
	await get_tree().process_frame
