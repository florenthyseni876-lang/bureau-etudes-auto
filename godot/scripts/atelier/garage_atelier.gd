class_name GarageAtelier
extends RefCounted
## Description d'un garage pour l'atelier : où arrivent les clients, où ils attendent, les ponts, l'étagère, l'établi,
## l'ordinateur des commandes. Le Garage du Coin (garage1) est décrit par l'atelier lui-même ; le lot « monde » ajoute
## les autres garages avec `jeu.atelier.enregistrer_garage(g)` (même identifiant que les zones de js/40 : garage2…garage7).
##
##   var g := GarageAtelier.new()
##   g.id = "garage2" ; g.ponts = [pont1, pont2] ; g.comptoir = … ; g.place_client = … ; g.etagere = … ; g.etabli = …
##   g.ordinateur = … ; g.cour = Rect2(…) ; g.places = [[Vector3, cap], …] ; g.chemin_arrivee = func(i) → Array[Vector3]
##   jeu.atelier.enregistrer_garage(g)

var id := "garage1"
var nom := "Garage du Coin"
var ponts: Array[PontElevateur] = []
## Nombre de voitures que l'atelier peut prendre en même temps (js/41 maxCars : nombre de ponts de la version web).
var capacite := 1
var comptoir: Node3D               ## point d'accueil (dessus du comptoir)
var place_client := Vector3.ZERO   ## où le client attend devant le comptoir
var attente_client := Vector3.ZERO ## où le client patiente pendant le travail
## À pied : de la rue au comptoir (porte piétonne), puis du comptoir au coin d'attente ; vides : tout droit.
var entree_client: Array[Vector3] = []
var passage_attente: Array[Vector3] = []
var place_face := []               ## [position, cap, chemin] : face à la première porte, pour la toute première voiture
var etagere: Node3D                ## réserve de pièces (stock)
var etabli: Node3D                 ## établi : outils, carnet, ferraille
var ordinateur: Node3D             ## commandes en ligne (Pièces Auto Express)
var rangement_bac: Node3D          ## où l'on range le bac de vidange
var cour := Rect2()                ## (x, z) : où l'on rend les voitures
## Places de stationnement des voitures clientes dans la cour : [position, cap].
var places: Array = []
## Chemin d'arrivée d'un client vers la place i (depuis la rue) ; le premier point est le départ (hors de vue).
var chemin_arrivee: Callable
var cap_arrivee := -PI * 0.5        ## cap de la voiture au départ du chemin d'arrivée
## Chemin de départ depuis une position de la cour.
var chemin_depart: Callable


## Place libre de la cour, la première dans l'ordre de remplissage ; -1 si toutes sont prises. Prise : une voiture y est, y va, ou déborde dessus
## (garée par le joueur, ou aux anciennes places d'une partie enregistrée).
func place_libre(voitures: Array) -> int:
	for i in places.size():
		var p: Vector3 = places[i][0]
		var prise := false
		for v: Voiture in voitures:
			if not is_instance_valid(v):
				continue
			var va: Vector3 = v.get_meta("destination", v.global_position) if not v.commande_externe.is_empty() else v.global_position
			if v.has_meta("recule_vers") and _deborde(v.get_meta("recule_vers"), p, float(places[i][1])):      # un client qui s'en va passe par là
				prise = true
				break
			if _deborde(v.global_position, p, float(places[i][1])) or _deborde(va, p, float(places[i][1])):
				prise = true
				break
		if not prise:
			return i
	return -1


## Une voiture au point `q` empêche-t-elle de se garer en `p` (cap `cap`) ? 4,8 m dans la longueur, 2,1 m sur le côté.
static func _deborde(q: Vector3, p: Vector3, cap: float) -> bool:
	var d := Vector2(q.x - p.x, q.z - p.z)
	var sens := Vector2(sin(cap), cos(cap))
	return absf(d.dot(sens)) < 4.8 and absf(d.dot(Vector2(sens.y, -sens.x))) < 2.1


func dans_la_cour(p: Vector3) -> bool:
	return cour.has_point(Vector2(p.x, p.z))


## Pont sur lequel se trouve cette voiture (posée ou levée), ou null.
func pont_de(v: Voiture) -> PontElevateur:
	for p in ponts:
		# appelé pour chaque voiture à chaque image : les ponts loin d'elle ne cherchent même pas
		if p.voiture == v or p.global_position.distance_squared_to(v.global_position) < 16.0 and p.voiture_en_place() == v:
			return p
	return null
