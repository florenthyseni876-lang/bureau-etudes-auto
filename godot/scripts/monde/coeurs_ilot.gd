class_name CoeursIlot
extends Node3D
## Cœurs d'îlot de la ville : ce qu'il y a derrière les façades, au lieu d'une pelouse nue. Chaque îlot est décrit par des données
## (ILOTS), bâti avec les mêmes pièces : parking marqué, allée de dalles, jardinets clôturés, terrain de basket ou de boules, étendoirs,
## bennes, bancs, sentiers, arbres (plantés par Mobilier avec les siens, à nombre égal).
##
## Rendu : par îlot, un maillage de sols (route.gdshader), un de petites pièces fondues, un semis de haies et un de potagers : rien de
## tout cela ne compte dans la rue d'à côté. Voitures garées : celles des régions (DecorRegion, GareesRegions), posées quand on approche.
## Les emprises sont réservées avant le mobilier : ni arbre ni herbe folle dessus.

## m du bord de l'îlot, par qualité. Courte : d'une rue plus loin, les façades le cachent et il se paierait pour rien.
const PORTEE: Array[float] = [50.0, 65.0, 80.0, 130.0]
const SENTIER := Color(0.2, 0.15, 0.085, 0.45)
const TERRE := Color(0.105, 0.066, 0.04, 0.0)
const SABLE := Color(0.43, 0.35, 0.235, 0.0)
const ENROBE := Color(0.12, 0.12, 0.125, 1.0)
const BLANC := Color(0.62, 0.62, 0.59, 0.0)
const BORDURE := Color(0.42, 0.4, 0.36, 0.0)
const APPROCHE := 45.0           ## m
const PORTEE_GAREES := 130.0     ## m
const LARGEUR_PLACE := 2.5
const LONGUEUR_PLACE := 5.0
## Sorties de ces cours sur une rue : trottoir abaissé (Ville.bateaux).
const SORTIES: Array[Rect2] = [Rect2(-10.0, 27.4, 3.0, 5.0)]
const PORTILLON := 0.65          ## demi-largeur : on entre à pied dans la cour de l'école, jamais en voiture

## Rectangles : [x, z, largeur, profondeur]. `parkings` : [rectangle, places prises au nord, au sud (rangs), entrée au nord (x de, à)] ; `allees` et `sentiers` :
## lignes brisées.
const ILOTS: Array[Dictionary] = [
	{
		"nom": "Tilleuls",
		"enrobe": [[83.5, 10.0, 6.0, 34.5]],
		"parkings": [[[62.0, 44.5, 50.0, 16.5], [1, 2, 4, 12, 15, 18], [0, 3, 4, 7, 9, 13, 17], Vector2(83.5, 89.5)]],
		"allees": [[Vector2(79.0, 61.0), Vector2(79.0, 105.5)], [Vector2(79.0, 84.0), Vector2(45.5, 84.0)], [Vector2(79.0, 73.0), Vector2(94.5, 73.0)]],
		"sentiers": [[Vector2(43.3, 23.5), Vector2(44.0, 30.0), Vector2(49.0, 38.0), Vector2(56.0, 41.0), Vector2(60.5, 47.0), Vector2(64.0, 53.0)], [Vector2(85.0, 31.0), Vector2(74.0, 36.0), Vector2(64.0, 38.0), Vector2(56.0, 41.0)],
			[Vector2(79.5, 101.4), Vector2(84.0, 103.0), Vector2(93.0, 104.0), Vector2(101.0, 100.0), Vector2(109.0, 91.0), Vector2(113.0, 80.0), Vector2(119.0, 74.0), Vector2(126.0, 71.2)]],
		"jardinets": [[47.0, 65.0, 7.5, 9.0], [55.5, 65.0, 7.5, 9.0], [64.0, 65.0, 7.5, 9.0], [47.0, 88.0, 7.5, 9.0], [55.5, 88.0, 7.5, 9.0]],
		"basket": [[94.5, 66.0, 15.0, 14.0]],
		"boules": [[86.0, 88.0, 4.0, 13.0], [91.5, 88.0, 4.0, 13.0]],
		"etendoirs": [[116.0, 66.0], [116.0, 70.5], [120.5, 66.0], [120.5, 70.5]],
		"bennes": [[114.0, 47.0]],
		"pieces": [["pergola", [77.0, 91.5, 4.0, 8.0]], ["table", [65.6, 77.4, 2.0, 2.0]], ["table", [70.6, 77.6, 2.0, 2.0]], ["pingpong", [64.8, 101.4, 2.8, 1.6]], ["annonces", [80.7, 82.0, 1.5, 0.4]]],
		"bancs": [[84.0, 91.0, 1.5708], [84.0, 98.0, 1.5708], [92.5, 77.0, 1.5708], [81.6, 66.0, -1.5708], [68.0, 91.0, 3.1416]],
		"arbres": [[52.5, 34.5], [57.0, 36.5], [54.0, 45.5], [66.0, 34.0], [69.5, 41.0], [116.5, 57.0], [101.5, 90.0], [105.0, 85.5], [107.0, 97.0], [116.5, 88.0], [120.5, 84.5], [71.0, 97.0], [73.5, 100.5], [83.0, 81.0]],
		"mail": [[75.6, 67, Arbres.Essence.TILLEUL, 0.62], [82.5, 70, Arbres.Essence.TILLEUL, 0.66], [75.6, 88, Arbres.Essence.TILLEUL, 0.6], [49.5, 80.4, Arbres.Essence.BOULEAU, 0.66], [56.5, 80.6, Arbres.Essence.BOULEAU, 0.6], [62.6, 80.4, Arbres.Essence.BOULEAU, 0.64]],
		"haies": [[Vector2(61.0, 43.6), Vector2(82.5, 43.6)], [Vector2(90.5, 43.6), Vector2(112.0, 43.6)], [Vector2(61.0, 62.0), Vector2(77.0, 62.0)], [Vector2(81.5, 62.0), Vector2(112.0, 62.0)]],
	},
	{
		"nom": "Ecole",          # derrière le Garage du Coin : cour du centre de formation et terrain de sport
		"allees": [[Vector2(-93.0, 10.6), Vector2(-93.0, 85.0)], [Vector2(-93.0, 85.0), Vector2(-30.0, 85.0)], [Vector2(-30.0, 85.0), Vector2(-30.0, 54.0)], [Vector2(-30.0, 54.0), Vector2(-10.6, 54.0)], [Vector2(-70.0, 85.0), Vector2(-70.0, 91.0)]],
		"sentiers": [[Vector2(-93.0, 38.0), Vector2(-88.0, 42.0), Vector2(-76.0, 43.5), Vector2(-62.0, 47.0), Vector2(-54.0, 56.0), Vector2(-46.0, 70.0), Vector2(-36.0, 79.0), Vector2(-30.0, 82.0)], [Vector2(-93.0, 85.0), Vector2(-101.0, 93.0), Vector2(-107.0, 104.0), Vector2(-111.2, 123.5)]],
		"pieces": [["stade", [-88.0, 50.0, 34.0, 28.0]], ["cour", [-87.0, 91.0, 34.0, 20.5]], ["preau", [-84.0, 104.0, 14.0, 5.0]], ["velos", [-61.0, 93.0, 7.0, 2.0]], ["gradins", [-80.0, 79.5, 16.0, 2.4]],
			["pergola", [-50.0, 83.0, 8.0, 4.0]], ["agres", [-41.5, 67.0, 8.0, 5.0]], ["pingpong", [-101.2, 61.5, 2.8, 1.6]], ["pingpong", [-101.2, 66.5, 2.8, 1.6]], ["table", [-41.0, 52.6, 2.0, 2.0]], ["table", [-45.6, 53.0, 2.0, 2.0]], ["annonces", [-91.4, 82.4, 1.5, 0.4]]],
		"basket": [[-119.0, 52.0, 15.0, 14.0]],
		"gens": [["recreation", -80.0, 97.0, 0.4], ["recreation", -79.0, 97.7, -2.6], ["recreation", -72.5, 94.5, 1.2], ["recreation", -66.0, 97.5, 3.0], ["recreation", -64.8, 98.0, -1.3], ["recreation", -60.0, 103.5, -0.6], ["recreation", -76.0, 103.0, 2.2], ["recreation", -68.5, 103.2, -2.0]],
		"bancs": [[-95.2, 48.0, 1.5708], [-95.2, 72.0, 1.5708], [-32.2, 66.0, 1.5708], [-48.0, 87.0, 3.1416], [-104.0, 87.0, 3.1416]],
		"arbres": [[-100.0, 42.0], [-103.5, 45.5], [-99.0, 57.0], [-112.0, 76.0], [-116.0, 80.0], [-109.0, 81.0], [-43.0, 60.0], [-40.0, 64.5], [-26.0, 74.0], [-43.0, 95.0], [-39.5, 100.0], [-104.0, 111.0], [-99.0, 115.0]],
		"mail": [[-96.6, 40, Arbres.Essence.TILLEUL, 0.66], [-96.8, 55, Arbres.Essence.TILLEUL, 0.62], [-96.6, 64, Arbres.Essence.TILLEUL, 0.68], [-96.7, 78, Arbres.Essence.TILLEUL, 0.62], [-58.5, 82.4, Arbres.Essence.BOULEAU, 0.62], [-38.0, 88.0, Arbres.Essence.BOULEAU, 0.66], [-33.4, 73, Arbres.Essence.TILLEUL, 0.6], [-33.4, 79.6, Arbres.Essence.TILLEUL, 0.64], [-26.8, 64.5, Arbres.Essence.TILLEUL, 0.6]],
		"haies": [[Vector2(-88.0, 89.0), Vector2(-71.5, 89.0)], [Vector2(-68.5, 89.0), Vector2(-52.0, 89.0)]],
	},
	{
		"nom": "Artisans",       # derrière l'Atelier Ventoux
		"enrobe": [[-105.0, -56.0, 6.5, 46.0], [-120.0, -84.0, 62.0, 28.0]],
		"pieces": [["travail", [-120.0, -84.0, 62.0, 28.0]], ["hangar", [-119.0, -98.0, 17.0, 11.0], Color("8d9aa3"), 3], ["hangar", [-99.0, -97.0, 14.0, 10.0], Color("b59a78"), 2], ["hangar", [-82.0, -99.0, 20.0, 12.0], Color("7f8f7a"), 3],
			["cases", [-57.0, -83.0, 5.0, 16.0]], ["palettes", [-117.0, -61.0, 9.0, 4.0]], ["conteneur", [-76.0, -61.0, 6.2, 2.5], Color("2f5f86")], ["conteneur", [-69.0, -61.0, 6.2, 2.5], Color("9a4a2c")], ["futs", [-92.0, -60.0, 5.0, 2.4]]],
		"gens": [["artisan", -103.4, -84.0, 3.1], ["artisan", -93.2, -78.0, -1.3], ["artisan", -72.0, -76.6, 2.9], ["artisan", -71.1, -75.9, -2.5], ["artisan", -88.6, -79.6, 1.3], ["artisan", -112.6, -84.6, 0.2], ["artisan", -66.4, -84.6, -2.9], ["artisan", -74.0, -60.4, 0.4]],
		"garees": [[-111.0, -80.5, 0.02], [-107.8, -80.4, 3.13], [-94.5, -79.8, 0.0], [-72.0, -80.2, 3.16], [-68.6, -80.4, 0.03], [-83.0, -62.5, 1.58]],
		"bennes": [[-100.5, -83.0]],
		"sentiers": [[Vector2(-58.0, -58.0), Vector2(-52.0, -54.0), Vector2(-48.0, -44.0), Vector2(-49.0, -34.0), Vector2(-47.2, -29.5)]],
		"arbres": [[-123.5, -50.0], [-119.0, -46.0], [-114.0, -50.5], [-52.0, -47.0], [-55.0, -40.0], [-31.0, -50.0], [-35.0, -55.0], [-28.0, -44.0], [-100.0, -107.0], [-93.0, -112.0], [-86.0, -108.0], [-118.0, -109.0]],
		"haies": [[Vector2(-121.5, -84.0), Vector2(-121.5, -56.5)], [Vector2(-96.5, -54.5), Vector2(-60.0, -54.5)]],
	},
	{
		"nom": "Jardin",         # derrière Maison Aurèle
		"allees": [[Vector2(90.0, -10.6), Vector2(90.0, -84.0)], [Vector2(22.0, -84.0), Vector2(66.0, -84.0)], [Vector2(82.0, -84.0), Vector2(122.0, -84.0)], [Vector2(74.0, -92.0), Vector2(74.0, -124.0)], [Vector2(74.0, -76.0), Vector2(74.0, -50.0)], [Vector2(74.0, -50.0), Vector2(90.0, -50.0)],
			[Vector2(82.0, -84.0), Vector2(79.7, -78.3), Vector2(74.0, -76.0), Vector2(68.3, -78.3), Vector2(66.0, -84.0), Vector2(68.3, -89.7), Vector2(74.0, -92.0), Vector2(79.7, -89.7), Vector2(82.0, -84.0)]],
		"sentiers": [[Vector2(48.0, -83.0), Vector2(44.0, -74.0), Vector2(35.0, -66.0), Vector2(27.0, -58.0), Vector2(21.0, -51.0)], [Vector2(100.0, -85.0), Vector2(104.0, -95.0), Vector2(112.0, -103.0), Vector2(120.0, -114.0), Vector2(125.0, -126.0)]],
		"pieces": [["bassin", [70.0, -88.0, 8.0, 8.0]], ["kiosque", [46.0, -110.0, 8.0, 8.0]], ["jeux", [96.0, -74.0, 20.0, 14.0]],
			["parterre", [60.0, -79.5, 5.0, 3.0]], ["parterre", [60.0, -91.5, 5.0, 3.0]], ["parterre", [83.5, -91.5, 5.0, 3.0]], ["parterre", [78.0, -100.0, 3.0, 6.0]], ["parterre", [67.0, -100.0, 3.0, 6.0]],
			["pergola", [72.0, -114.5, 4.0, 8.0]], ["table", [57.0, -99.0, 2.0, 2.0]], ["table", [53.0, -103.0, 2.0, 2.0]], ["pingpong", [97.5, -56.0, 2.8, 1.6]], ["annonces", [85.4, -80.6, 1.5, 0.4]]],
		"gens": [["promenade", 91.2, -60.0, 2.9], ["promenade", 92.0, -60.8, -0.9], ["promenade", 74.6, -98.0, 0.3], ["promenade", 79.5, -73.8, -2.2], ["promenade", 97.5, -60.4, 0.2], ["promenade", 47.5, -84.6, 1.4], ["promenade", 48.3, -84.0, -2.3], ["promenade", 112.5, -61.2, 3.0], ["promenade", 84.6, -98.5, -1.0]],
		"bancs": [[63.0, -86.2, 0.0], [85.5, -81.8, 3.1416], [71.8, -70.0, 1.5708], [76.2, -110.0, -1.5708], [94.0, -67.0, 1.5708], [40.0, -86.2, 0.0]],
		"arbres": [[34.0, -100.0], [30.0, -95.0], [37.0, -95.5], [58.0, -118.0], [62.5, -114.0], [88.0, -112.0], [92.0, -106.0], [96.5, -112.5], [112.0, -92.0], [118.0, -95.0], [52.0, -64.0], [57.0, -59.0], [50.0, -57.0]],
		"mail": [[93.2, -50, Arbres.Essence.TILLEUL, 0.64], [86.8, -63, Arbres.Essence.TILLEUL, 0.62], [86.8, -71, Arbres.Essence.TILLEUL, 0.66], [29, -87.4, Arbres.Essence.BOULEAU, 0.62], [35, -87.6, Arbres.Essence.BOULEAU, 0.66], [52.5, -87.4, Arbres.Essence.BOULEAU, 0.62], [96.5, -87.6, Arbres.Essence.TILLEUL, 0.62], [108, -80.4, Arbres.Essence.TILLEUL, 0.64], [115, -87.5, Arbres.Essence.TILLEUL, 0.6], [70.6, -105, Arbres.Essence.TILLEUL, 0.6], [77.6, -120, Arbres.Essence.TILLEUL, 0.64]],
		"haies": [[Vector2(95.0, -75.5), Vector2(117.0, -75.5)], [Vector2(76.0, -58.0), Vector2(87.5, -58.0)], [Vector2(24.0, -81.5), Vector2(46.0, -81.5)], [Vector2(52.0, -81.5), Vector2(58.0, -81.5)]],
	},
	{
		"nom": "Residence",      # autour du studio : le devant, le parking, le local à vélos. La cour du joueur (CourNoir) n'est pas à elle
		"enrobe": [[-32.0, 27.4, 22.0, 5.0]],
		"allees": [[Vector2(-17.6, 10.6), Vector2(-17.6, 21.4)], [Vector2(-17.6, 16.0), Vector2(-13.4, 16.0)], [Vector2(-42.2, 27.6), Vector2(-46.4, 26.2)]],
		"pieces": [["entree", [-32.6, 10.9, 5.4, 0.7]], ["places", [-19.4, 22.2, 7.7, 5.2]], ["local", [-41.0, 26.8, 7.4, 2.6]], ["table", [-47.8, 23.0, 2.0, 2.0]], ["parterre", [-14.6, 38.0, 2.4, 5.6]]],
		"reserves": [[-54.3, 32.0, 28.5, 17.3]],          # la cour du joueur : aucune herbe n'y perce
		"garees": [[-18.15, 24.7, 3.16], [-13.0, 24.6, 0.02]],
		"etendoirs": [[-54.2, 23.5], [-54.2, 27.5]],
		"bennes": [[-20.6, 33.4]],
		"bancs": [[-13.0, 14.6, -1.5708], [-13.0, 18.4, -1.5708], [-43.6, 23.4, -1.5708]],
		"gens": [["voisin", -27.3, 10.2, -0.3, 0.12], ["voisin", -18.3, 13.0, 1.3], ["voisin", -17.3, 13.3, -1.9], ["voisin", -16.0, 21.5, -0.5], ["voisin", -36.4, 30.3, 3.0], ["voisin", -52.3, 25.6, -2.9], ["voisin", -47.0, 26.9, 2.6], ["voisin", -19.2, 36.0, 3.1]],
		"arbres": [[-14.6, 12.4, Arbres.Essence.BOULEAU, 0.62], [-15.2, 20.2, Arbres.Essence.BOULEAU, 0.55], [-46.0, 29.6, Arbres.Essence.TILLEUL, 0.7], [-50.6, 29.8, Arbres.Essence.TILLEUL, 0.6]],
		"haies": [[Vector2(-11.3, 12.4), Vector2(-11.3, 26.4)], [Vector2(-43.0, 21.3), Vector2(-54.8, 21.3)]],
	},
]

var ville: Ville
var places: Array[Dictionary] = []      ## où s'asseoir, travailler ou s'arrêter (Trottoir) : Mobilier les ajoute à celles de la rue
var _qualite := 2
var _plantes: Array = []              ## de l'îlot en cours : [genre, position, angle ou taille, teinte, hauteur du pied s'il est en pot]
var _matiere_plantes: ShaderMaterial
var _murs: Node3D
var _garees: Array = []               ## de même : places prises [x, z, cap]
var _par_ilot: Array[Dictionary] = []      ## {boite, dessins, garees (places [x, z, cap]), decor (DecorRegion des voitures, une fois posées)}


## Sols et objets de tous les îlots, vus de dessus : réservés avant de planter arbres et mobilier (Ville.amenages).
static func emprises() -> Array[Rect2]:
	var l: Array[Rect2] = []
	for o in ILOTS:
		for cle: String in ["enrobe", "jardinets", "basket", "boules"]:
			for r: Array in o.get(cle, []):
				l.append(_rect(r))
		for p: Array in o.get("parkings", []):
			l.append(_rect(p[0]))
		for p: Array in o.get("pieces", []):
			l.append(_rect(p[1]))
		for a: Array in o.get("allees", []):
			for i in a.size() - 1:
				l.append(Rect2(a[i], Vector2.ZERO).expand(a[i + 1]).grow(0.9))
		for e: Array in o.get("etendoirs", []):
			l.append(Rect2(e[0] - 0.5, e[1] - 1.0, 4.4, 2.0))
		for r: Array in o.get("reserves", []):
			l.append(_rect(r))
		for b: Array in o.get("bennes", []):
			l.append(Rect2(b[0] - 0.5, b[1] - 0.5, 5.4, 2.6))
	return l


## Arbres voulus (Mobilier les plante avec les siens).
static func arbres() -> Array[Vector2]:
	var l: Array[Vector2] = []
	for o in ILOTS:
		for a: Array in o.get("arbres", []):
			l.append(Vector2(a[0], a[1]))
	return l


## Arbres d'alignement des allées : en plus, plantés après tous les autres (Mobilier), dont les places ne changent pas.
static func mail() -> Array[Array]:
	var l: Array[Array] = []
	for o in ILOTS:
		l.append_array(o.get("mail", []))
	return l


## Essence et taille choisies pour l'arbre planté en `p` (au pied d'une maison, pas de grand sapin) : [essence, taille], ou [] : au hasard.
static func choix_arbre(p: Vector2) -> Array:
	for o in ILOTS:
		for a: Array in o.get("arbres", []):
			if a.size() > 2 and p.distance_squared_to(Vector2(a[0], a[1])) < 0.01:
				return [a[2], a[3]]
	return []


static func _rect(r: Array) -> Rect2:
	return Rect2(r[0], r[1], r[2], r[3])


func construire() -> void:
	_murs = Node3D.new()
	_murs.name = "Collisions"
	add_child(_murs)
	_matiere_plantes = Arbres.materiau().duplicate() as ShaderMaterial
	for o in ILOTS:
		_ilot(o)
		if ville.etape.is_valid():
			await ville.etape.call(0.74)
	regler_qualite(Reglages.qualite)


func regler_qualite(q: int) -> void:
	_qualite = q
	_matiere_plantes.set_shader_parameter("portee", PORTEE[clampi(q, 0, 3)])
	for i in _par_ilot:
		var cote := (i.boite as Rect2).size.length() * 0.5
		for n: GeometryInstance3D in i.dessins:
			# l'îlot se fond dans la pelouse au lieu d'apparaître d'un bloc au bout de la rue
			n.visibility_range_end = PORTEE[clampi(q, 0, 3)] + cote
			n.visibility_range_end_margin = 14.0
			n.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
		if i.decor:
			(i.decor.racine as Node3D).visible = q > 0


## Les voitures garées attendent que le joueur approche (et que Voitures ait préparé ses modèles) : rien au chargement.
func _process(_delta: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null or _qualite == 0 or Regions.instance == null:
		return
	for i in _par_ilot:
		if i.decor == null and (i.boite as Rect2).grow(APPROCHE).has_point(Vector2(cam.global_position.x, cam.global_position.z)):
			var racine := Node3D.new()
			racine.name = "Garees"
			add_child(racine)
			var d := DecorRegion.new(racine, hash((i.boite as Rect2).position))
			i.decor = d
			for g: Array in i.garees:
				d.voiture_garee(g[0], g[1], g[2])
			_garer(d, racine)
			return


func _garer(d: DecorRegion, racine: Node3D) -> void:
	await d.poser_garees_seules()
	if not is_instance_valid(racine):
		return
	for n in racine.get_children():
		if n is GeometryInstance3D:
			(n as GeometryInstance3D).visibility_range_end = minf((n as GeometryInstance3D).visibility_range_end, PORTEE_GAREES)


func _ilot(o: Dictionary) -> void:
	var sols := RouteMaillage.new()
	_garees = []
	_plantes = []
	var fixe := Node3D.new()
	fixe.name = "Ilot%s" % o.nom
	add_child(fixe)
	for r: Array in o.get("enrobe", []):
		sols.dalle(_rect(r), 0.018, ENROBE)
	for p: Array in o.get("parkings", []):
		_parking(sols, fixe, _rect(p[0]), p[1], p[2], p[3])
	for a: Array in o.get("allees", []):
		var ch := Chemin.new(PackedVector2Array(a))
		# dalles de trottoir : le dessin attend un écart à l'axe de 3,8 à 5,5 m
		sols.ruban(ch, [[-0.85, 0.85, 0.022, RouteMaillage.TROTTOIR, -4.67]], 0.0, ch.longueur, 40.0)
		sols.ruban(ch, [[-0.95, -0.85, 0.016, BORDURE], [0.85, 0.95, 0.016, BORDURE]], 0.0, ch.longueur, 40.0)
	_plates_bandes(o)
	for a: Array in o.get("sentiers", []):
		var ch := Chemin.new(PackedVector2Array(a))
		sols.ruban(ch, [[-1.0, 0.0, 0.012, SENTIER], [0.0, 1.0, 0.012, SENTIER]], 0.0, ch.longueur, 3.0)
	for r: Array in o.get("jardinets", []):
		_jardinet(sols, fixe, _rect(r))
	for r: Array in o.get("basket", []):
		_basket(sols, fixe, _rect(r))
	for r: Array in o.get("boules", []):
		_boules(sols, fixe, _rect(r))
	for p: Array in o.get("pieces", []):
		_piece(sols, fixe, String(p[0]), _rect(p[1]), p.slice(2))
	for g: Array in o.get("garees", []):
		_garees.append(g)
	for e: Array in o.get("etendoirs", []):
		_etendoir(fixe, Vector2(e[0], e[1]))
	for b: Array in o.get("bennes", []):
		_bennes(sols, fixe, Vector2(b[0], b[1]))
	for h: Array in o.get("haies", []):
		_haie(h[0], h[1])
	# bancs et endroits où s'arrêter : les gens de la rue y viennent (Habitues), toujours aussi nombreux en tout
	var t := Trottoir.new(fixe, places, func(p: Vector3, taille: Vector3, ry: float) -> void: Outils3D.mur(_murs, taille, p, ry), func(_x: float, _z: float, _r: float) -> bool: return true, 0.0)
	for b: Array in o.get("bancs", []):
		t.banc(Vector2(b[0], b[1]), b[2], false)
	for g: Array in o.get("gens", []):
		t.ajouter_place(Vector3(g[1], 0.0, g[2]), g[3], g[0], 0.0)
		if g.size() > 4:
			places[-1].pos.y = g[4]          # sur un trottoir
	Outils3D.fusionner(fixe)
	var boite := Rect2()
	for r in emprises_de(o):
		boite = r if boite.size == Vector2.ZERO else boite.merge(r)
	var dessins: Array[GeometryInstance3D] = []
	var avant := get_child_count()
	sols.terminer(self)
	for i in range(avant, get_child_count()):
		if get_child(i) is GeometryInstance3D:
			dessins.append(get_child(i))
	for n: Node in fixe.find_children("*", "GeometryInstance3D", true, false):
		dessins.append(n)
	_semer(dessins)
	_par_ilot.append({"boite": boite, "dessins": dessins, "garees": _garees, "decor": null})


static func emprises_de(o: Dictionary) -> Array[Rect2]:
	var l: Array[Rect2] = []
	for cle: String in ["enrobe", "jardinets", "basket", "boules"]:
		for r: Array in o.get(cle, []):
			l.append(_rect(r))
	for p: Array in o.get("parkings", []):
		l.append(_rect(p[0]))
	for p: Array in o.get("pieces", []):
		l.append(_rect(p[1]))
	return l


# ═══════════ Pièces ═══════════

func _boite(fixe: Node3D, x: float, y: float, z: float, l: float, h: float, p: float, c: Color, r: float = 0.8) -> void:
	Outils3D.boite(fixe, Vector3(l, h, p), Vector3(x, y + h * 0.5, z), Outils3D.materiau(c, r))


## Deux rangs de places de part et d'autre d'une voie, le long de x ; `nord` et `sud` : places occupées.
func _parking(sols: RouteMaillage, fixe: Node3D, r: Rect2, nord: Array, sud: Array, passage: Vector2) -> void:
	sols.dalle(r, 0.02, ENROBE)
	var nb := floori(r.size.x / LARGEUR_PLACE)
	for cote: float in [0.0, 1.0]:
		var z0 := r.position.y if cote < 0.5 else r.end.y - LONGUEUR_PLACE
		for i in nb + 1:
			var x := r.position.x + i * LARGEUR_PLACE
			if cote < 0.5 and x > passage.x - 0.2 and x < passage.y + 0.2:
				continue
			sols.dalle(Rect2(x - 0.05, z0, 0.1, LONGUEUR_PLACE), 0.028, BLANC)
		for i: int in (nord if cote < 0.5 else sud):
			var x := r.position.x + (i + 0.5) * LARGEUR_PLACE
			var h := absi(hash(Vector2i(i, roundi(z0))))
			_garees.append([x, z0 + LONGUEUR_PLACE * 0.5, (0.0 if h % 3 else PI) + (h % 7 - 3) * 0.008])
	# bordures partout où l'enrobé touche l'herbe
	for x: float in [r.position.x - 0.08, r.end.x + 0.08]:
		_boite(fixe, x, 0.0, r.get_center().y, 0.16, 0.12, r.size.y + 0.32, Color(0.7, 0.69, 0.66))
	for z: float in [r.position.y - 0.08, r.end.y + 0.08]:
		for m: Vector2 in ([Vector2(r.position.x, passage.x), Vector2(passage.y, r.end.x)] if z < r.get_center().y else [Vector2(r.position.x, r.end.x)]):
			_boite(fixe, (m.x + m.y) * 0.5, 0.0, z, m.y - m.x, 0.12, 0.16, Color(0.7, 0.69, 0.66))


## Potager : clôture de bois à hauteur de hanche (ouverte au sud), cabanon, planches de terre et leurs rangs.
func _jardinet(sols: RouteMaillage, fixe: Node3D, r: Rect2) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(r.position)
	var bois := Color("8d7355") * rng.randf_range(0.85, 1.15)
	bois.a = 1.0
	for cote: Array in [[r.position, Vector2(r.end.x, r.position.y)], [r.position, Vector2(r.position.x, r.end.y)], [Vector2(r.end.x, r.position.y), r.end],
			[Vector2(r.position.x, r.end.y), Vector2(r.get_center().x - 0.6, r.end.y)], [Vector2(r.get_center().x + 0.6, r.end.y), r.end]]:
		_cloture(fixe, cote[0], cote[1], bois)
	# cabanon au fond, dans un coin
	var x := r.position.x + (1.4 if rng.randf() < 0.5 else r.size.x - 1.4)
	var z := r.position.y + 1.2
	var peint: Color = [Color("6f8b74"), Color("9a5b45"), Color("7d8894"), Color("a88a5a")][rng.randi() % 4]
	_boite(fixe, x, 0.0, z, 1.9, 1.9, 1.5, peint)
	_boite(fixe, x, 1.9, z, 2.2, 0.1, 1.9, Color("4b4038"))
	_boite(fixe, x, 0.05, z + 0.76, 0.75, 1.7, 0.03, peint * 0.7)
	Outils3D.mur(_murs, Vector3(1.9, 2.0, 1.5), Vector3(x, 1.0, z))
	# planches de culture
	var zz := r.position.y + 3.0
	while zz < r.end.y - 1.3:
		for d: float in [-1.0, 1.0]:
			var l := r.size.x * 0.5 - 1.0
			var cx := r.get_center().x + d * (l * 0.5 + 0.4)
			sols.dalle(Rect2(cx - l * 0.5, zz, l, 1.1), 0.02, TERRE)
			var genre := rng.randi() % 4
			var u := -l * 0.5 + 0.25
			while u < l * 0.5 and genre < 3:
				for rang: float in [0.3, 0.8]:
					var p := Vector2(cx + u, zz + rang)
					if genre == 0:
						_plantes.append([2, p, 0.42, Color("7fae3f")])
					elif genre == 1:
						_plantes.append([2, p, 0.34, Color("4f8f45")])
					else:
						_plantes.append([2, p, 0.6, Color("5b8a3a")])
				u += 0.55 if genre != 1 else 0.7
		zz += 1.75


func _cloture(fixe: Node3D, a: Vector2, b: Vector2, c: Color) -> void:
	var l := a.distance_to(b)
	var en_x := absf(b.x - a.x) > absf(b.y - a.y)
	var m := (a + b) * 0.5
	for y: float in [0.38, 0.78]:
		_boite(fixe, m.x, y, m.y, l if en_x else 0.04, 0.1, 0.04 if en_x else l, c)
	var nb := maxi(1, ceili(l / 1.9))
	for i in nb + 1:
		var p := a.lerp(b, float(i) / nb)
		_boite(fixe, p.x, 0.0, p.y, 0.09, 0.98, 0.09, c * 0.85)
	Outils3D.mur(_murs, Vector3(l if en_x else 0.1, 1.0, 0.1 if en_x else l), Vector3(m.x, 0.5, m.y))


## Demi-terrain de basket : sol peint, lignes, un panneau.
func _basket(sols: RouteMaillage, fixe: Node3D, r: Rect2) -> void:
	sols.dalle(r, 0.018, Color(0.07, 0.17, 0.13, 0.0))
	var j := r.grow(-0.8)
	var ligne := func(q: Rect2) -> void: sols.dalle(q, 0.028, BLANC)
	for q: Rect2 in [Rect2(j.position, Vector2(j.size.x, 0.06)), Rect2(j.position.x, j.end.y - 0.06, j.size.x, 0.06), Rect2(j.position, Vector2(0.06, j.size.y)), Rect2(j.end.x - 0.06, j.position.y, 0.06, j.size.y)]:
		ligne.call(q)
	var cx := j.get_center().x
	sols.dalle(Rect2(cx - 2.45, j.position.y, 4.9, 5.8), 0.022, Color(0.29, 0.085, 0.045, 0.0))
	for q: Rect2 in [Rect2(cx - 2.45, j.position.y, 0.06, 5.8), Rect2(cx + 2.39, j.position.y, 0.06, 5.8), Rect2(cx - 2.45, j.position.y + 5.74, 4.9, 0.06)]:
		ligne.call(q)
	# arc à trois points et cercle des lancers francs, en courts segments
	for arc: Array in [[Vector2(cx, j.position.y + 1.6), 6.4, 0.05, PI - 0.05], [Vector2(cx, j.position.y + 5.8), 1.8, 0.0, TAU]]:
		var nb := 28
		for i in nb:
			var a0 := lerpf(arc[2], arc[3], float(i) / nb)
			var a1 := lerpf(arc[2], arc[3], float(i + 1) / nb)
			var c: Vector2 = arc[0]
			var u := Vector2(cos(a0), sin(a0))
			var v := Vector2(cos(a1), sin(a1))
			var ray: float = arc[1]
			var s := func(d: Vector2, e: float) -> Vector3: return Vector3(c.x + d.x * e, 0.028, c.y + d.y * e)
			sols._quad(s.call(u, ray - 0.03), s.call(u, ray + 0.03), s.call(v, ray + 0.03), s.call(v, ray - 0.03), BLANC)
	var gris := Color(0.3, 0.32, 0.34)
	var z := j.position.y - 0.3
	_boite(fixe, cx, 0.0, z, 0.14, 3.3, 0.14, gris, 0.5)
	_boite(fixe, cx, 3.2, z + 0.45, 0.1, 0.1, 0.9, gris, 0.5)
	# panneau blanc cerné de rouge, poteau gainé : il se détache de loin sur les façades claires comme sur le ciel
	_boite(fixe, cx, 2.78, z + 0.915, 2.04, 1.29, 0.03, Color("a82a18"), 0.5)
	_boite(fixe, cx, 2.9, z + 0.92, 1.8, 1.05, 0.05, Color(0.95, 0.95, 0.93), 0.4)
	_boite(fixe, cx, 0.0, z, 0.3, 1.9, 0.3, Color("1f4a86"), 0.8)
	for q: Array in [[0.0, 3.05, 0.66, 0.08], [0.0, 3.46, 0.66, 0.08], [-0.29, 3.05, 0.08, 0.46], [0.29, 3.05, 0.08, 0.46]]:
		_boite(fixe, cx + q[0], q[1], z + 0.95, q[2], q[3], 0.02, Color("c23a1c"), 0.5)
	for i in 10:
		var a := TAU * i / 10.0
		var t := Outils3D.boite(fixe, Vector3(0.15, 0.03, 0.03), Vector3(cx + cos(a) * 0.23, 3.05, z + 1.2 + sin(a) * 0.23), Outils3D.materiau(Color("d9531e"), 0.5))
		t.rotation.y = -a + PI * 0.5
	Outils3D.poteau(_murs, 0.12, 3.2, Vector3(cx, 1.6, z))


## Terrain de boules : sable et madriers.
func _boules(sols: RouteMaillage, fixe: Node3D, r: Rect2) -> void:
	sols.dalle(r, 0.02, SABLE)
	var bois := Color("6d553c")
	for z: float in [r.position.y, r.end.y]:
		_boite(fixe, r.get_center().x, 0.0, z, r.size.x + 0.15, 0.16, 0.15, bois)
	for x: float in [r.position.x, r.end.x]:
		_boite(fixe, x, 0.0, r.get_center().y, 0.15, 0.16, r.size.y, bois)
	for i in 5:
		var h := absi(hash(Vector3(r.position.x, r.position.y, i)))
		_boite(fixe, r.position.x + 0.8 + (h % 100) * 0.024, 0.02, r.position.y + 2.0 + (h / 100 % 100) * 0.02, 0.08, 0.08, 0.08, Color(0.42, 0.44, 0.47) if i else Color("d8a13a"), 0.3)


## Étendoir : deux potences, trois fils, du linge.
func _etendoir(fixe: Node3D, p: Vector2) -> void:
	var gris := Color(0.16, 0.24, 0.2)          # poteaux vert sombre : lisibles devant l'herbe et les murs
	for x: float in [0.0, 3.4]:
		_boite(fixe, p.x + x, 0.0, p.y, 0.1, 1.85, 0.1, gris, 0.5)
		_boite(fixe, p.x + x, 1.82, p.y, 0.08, 0.08, 1.2, gris, 0.5)
		Outils3D.poteau(_murs, 0.06, 1.8, Vector3(p.x + x, 0.9, p.y))
	var teintes: Array[Color] = [Color("f6f4ee"), Color("2f6fb0"), Color("c23b30"), Color("f0b92e"), Color("f6f4ee"), Color("274a7a")]
	var h := absi(hash(p))
	for fil in 3:
		var z := p.y + (fil - 1) * 0.5
		_boite(fixe, p.x + 1.7, 1.86, z, 3.4, 0.02, 0.02, gris)
		var x := 0.35 + (h >> fil) % 5 * 0.12
		while x < 2.7 and (h + fil) % 4 != 0:
			h = absi(hash(h + fil))
			var l := 0.45 + (h % 5) * 0.14
			var haut := 0.55 + (h / 7 % 5) * 0.14
			_boite(fixe, p.x + x + l * 0.5, 1.87 - haut, z, l, haut, 0.025, teintes[h % teintes.size()], 0.95)
			x += l + 0.1 + (h % 3) * 0.15


## Bacs à ordures sur leur dalle, abrités par un muret.
func _bennes(sols: RouteMaillage, fixe: Node3D, p: Vector2) -> void:
	sols.dalle(Rect2(p.x - 0.4, p.y - 0.4, 5.2, 2.4), 0.024, Color(0.36, 0.35, 0.33, 0.0))
	_boite(fixe, p.x + 2.2, 0.0, p.y - 0.4, 5.2, 1.3, 0.15, Color(0.74, 0.72, 0.68))
	Outils3D.mur(_murs, Vector3(5.2, 1.3, 1.6), Vector3(p.x + 2.2, 0.65, p.y + 0.3))
	for i in 3:
		var c: Color = [Color("2f5d3a"), Color("c7a02a"), Color("2f4f74")][i]
		var x := p.x + 0.7 + i * 1.5
		_boite(fixe, x, 0.12, p.y + 0.45, 1.25, 0.95, 0.85, Color("3c4043") if i else c.darkened(0.1), 0.6)
		_boite(fixe, x, 1.07, p.y + 0.45, 1.3, 0.09, 0.92, c, 0.6)


## De part et d'autre des allées et au bord des sentiers : touffes et fleurs en massifs de quelques mètres, d'un côté puis de l'autre, et
## l'herbe haute derrière. Semées avec les potagers : rien de plus à dessiner.
func _plates_bandes(o: Dictionary) -> void:
	var libres := emprises_de(o)
	var lignes: Array = []
	for a: Array in o.get("allees", []) + o.get("sentiers", []):
		for i in a.size() - 1:
			lignes.append([a[i], a[i + 1]])
	var nb_allees := 0
	for a: Array in o.get("allees", []):
		nb_allees += a.size() - 1
	for k in lignes.size():
		var a: Vector2 = lignes[k][0]
		var b: Vector2 = lignes[k][1]
		var l := a.distance_to(b)
		if l < 7.0:
			continue
		var d := (b - a) / l
		var fleurie: bool = k < nb_allees
		var s := 2.5
		while s < l - 2.0:
			var h := absi(hash(Vector3(a.x + s, a.y, k)))
			var cote := 1.0 if h % 2 else -1.0
			var long := 3.0 + h / 2 % 40 * 0.1
			var ton: Color = AbordsRoute.FLEURS[h / 80 % AbordsRoute.FLEURS.size()]
			ton.a = 0.0
			var u := 0.0
			while u < long and s + u < l - 1.5:
				for rang in 3:
					var g := absi(hash(Vector3(s + u, k, rang)))
					var p := a + d * (s + u + (g % 30) * 0.01) + d.orthogonal() * cote * ((1.35 if fleurie else 1.5) + rang * 0.5 + (g / 30 % 20) * 0.01)
					if libres.any(func(r: Rect2) -> bool: return r.grow(0.3).has_point(p)) or lignes.any(func(q: Array) -> bool: return Geometry2D.get_closest_point_to_segment(p, q[0], q[1]).distance_to(p) < 1.15):
						continue
					if fleurie and rang < 2:
						_plantes.append([2, p, 0.34 + (g % 7) * 0.02, ton])
					elif g % 3:
						_plantes.append([2, p, 0.5 + (g % 9) * 0.03, Color("8a9a4a").lerp(Color("6f9a44"), (g % 11) * 0.1)])
				u += 0.55
			s += long + 2.5 + h / 40 % 30 * 0.1


func _haie(a: Vector2, b: Vector2) -> void:
	var nb := floori(a.distance_to(b) / 1.5)
	var ton := Arbres.TEINTES[Arbres.Essence.BUISSON][1] as Color
	for i in nb:
		_plantes.append([0, a + (b - a).normalized() * (i + 0.5) * 1.5, atan2(-(b - a).y, (b - a).x), ton * (0.95 + 0.03 * (i % 4))])


# ═══════════ Pièces des autres îlots ═══════════

func _piece(sols: RouteMaillage, fixe: Node3D, nom: String, r: Rect2, o: Array) -> void:
	match nom:
		"stade":
			_stade(sols, fixe, r)
		"cour":
			_cour(sols, fixe, r)
		"preau":
			_preau(fixe, r)
		"velos":
			_velos(fixe, r)
		"gradins":
			_gradins(fixe, r)
		"hangar":
			_hangar(sols, fixe, r, o[0], o[1])
		"cases":
			_cases(sols, fixe, r)
		"palettes":
			_palettes(fixe, r)
		"conteneur":
			_conteneur(fixe, r, o[0])
		"futs":
			_futs(fixe, r)
		"bassin":
			_bassin(fixe, r)
		"kiosque":
			_kiosque(sols, fixe, r)
		"entree":
			_entree(fixe, r)
		"places":
			for i in floori(r.size.x / LARGEUR_PLACE) + 1:
				_trait(sols, Rect2(r.position.x + i * LARGEUR_PLACE, r.position.y, 0.1, LONGUEUR_PLACE))
			sols.dalle(r.grow(0.1), 0.019, ENROBE)
		"local":
			_local(sols, fixe, r)
		"table":
			_table(fixe, r)
		"travail":
			_cour_artisans(sols, fixe, r)
		"jeux":
			_jeux(sols, fixe, r)
		"parterre":
			_parterre(sols, fixe, r)
		"pergola":
			_pergola(fixe, r)
		"pingpong":
			_pingpong(sols, fixe, r)
		"agres":
			_agres(sols, fixe, r)
		"annonces":
			_annonces(fixe, r)


func _trait(sols: RouteMaillage, r: Rect2, c: Color = BLANC, y: float = 0.028) -> void:
	sols.dalle(r, y, c)


## Contour d'un rectangle en lignes de `e` mètres.
func _cadre(sols: RouteMaillage, r: Rect2, e: float, c: Color, y: float) -> void:
	for q: Rect2 in [Rect2(r.position, Vector2(r.size.x, e)), Rect2(r.position.x, r.end.y - e, r.size.x, e), Rect2(r.position, Vector2(e, r.size.y)), Rect2(r.end.x - e, r.position.y, e, r.size.y)]:
		_trait(sols, q, c, y)


func _arc(sols: RouteMaillage, c: Vector2, rayon: float, a0: float, a1: float, nb: int, e: float, col: Color, y: float) -> void:
	for i in nb:
		var u := Vector2.from_angle(lerpf(a0, a1, float(i) / nb))
		var v := Vector2.from_angle(lerpf(a0, a1, float(i + 1) / nb))
		var p: Array[Vector3] = []
		for q: Vector2 in [u * (rayon - e * 0.5), u * (rayon + e * 0.5), v * (rayon + e * 0.5), v * (rayon - e * 0.5)]:
			p.append(Vector3(c.x + q.x, y, c.y + q.y))
		sols._quad(p[0], p[1], p[2], p[3], col)


## Petit terrain de football : lignes à la chaux sur l'herbe, deux buts.
func _stade(sols: RouteMaillage, fixe: Node3D, r: Rect2) -> void:
	var chaux := Color(0.5, 0.53, 0.46, 0.0)
	_cadre(sols, r, 0.1, chaux, 0.015)
	var c := r.get_center()
	_trait(sols, Rect2(c.x - 0.05, r.position.y, 0.1, r.size.y), chaux, 0.015)
	_arc(sols, c, 4.0, 0.0, TAU, 24, 0.1, chaux, 0.015)
	for sd: float in [-1.0, 1.0]:
		var x := c.x + sd * r.size.x * 0.5
		_cadre(sols, Rect2(minf(x, x - sd * 6.0), c.y - 6.5, 6.0, 13.0), 0.1, chaux, 0.016)
		var blanc := Color(0.88, 0.88, 0.86)
		for z: float in [-2.5, 2.5]:
			_boite(fixe, x, 0.0, c.y + z, 0.1, 2.0, 0.1, blanc, 0.5)
			_boite(fixe, x + sd * 1.0, 0.0, c.y + z, 0.06, 1.2, 0.06, blanc, 0.5)
			Outils3D.poteau(_murs, 0.06, 2.0, Vector3(x, 1.0, c.y + z))
		_boite(fixe, x, 2.0, c.y, 0.1, 0.1, 5.1, blanc, 0.5)
		_boite(fixe, x + sd * 1.0, 1.2, c.y, 0.05, 0.05, 5.1, blanc, 0.5)
		# filet : quelques fils
		for i in 9:
			_boite(fixe, x + sd * 1.0, 0.0, c.y - 2.4 + i * 0.6, 0.012, 1.2, 0.012, Color(0.75, 0.76, 0.76))
		for y: float in [0.3, 0.6, 0.9]:
			_boite(fixe, x + sd * 1.0, y, c.y, 0.012, 0.012, 5.0, Color(0.75, 0.76, 0.76))


## Cour d'école : enrobé, marelle, cercles et couloirs peints, grille verte ouverte au nord.
func _cour(sols: RouteMaillage, fixe: Node3D, r: Rect2) -> void:
	sols.dalle(r, 0.018, ENROBE)
	var jaune := Color(0.62, 0.45, 0.06, 0.0)
	var bleu := Color(0.07, 0.2, 0.42, 0.0)
	var m := Vector2(r.position.x + 22.0, r.position.y + 4.0)
	for i in 8:
		var double := i in [3, 6]
		for d: float in ([-0.35, 0.35] if double else [0.0]):
			_cadre(sols, Rect2(m.x + d - 0.35, m.y + i * 0.72, 0.7, 0.7), 0.06, jaune if i % 2 else BLANC, 0.028)
	_arc(sols, Vector2(r.position.x + 7.0, r.position.y + 6.0), 2.6, 0.0, TAU, 24, 0.1, bleu, 0.028)
	_arc(sols, Vector2(r.position.x + 7.0, r.position.y + 6.0), 1.2, 0.0, TAU, 16, 0.1, jaune, 0.028)
	for i in 4:
		_trait(sols, Rect2(r.position.x + 13.0, r.position.y + 2.5 + i * 1.2, 7.0, 0.07))
	var vert := Color("3f6b4a")
	for cote: Array in [[r.position, Vector2(r.get_center().x - PORTILLON, r.position.y)], [Vector2(r.get_center().x + PORTILLON, r.position.y), Vector2(r.end.x, r.position.y)],
			[r.position, Vector2(r.position.x, r.end.y - 0.5)], [Vector2(r.end.x, r.position.y), Vector2(r.end.x, r.end.y - 0.5)]]:
		_grille(fixe, cote[0], cote[1], vert)


## Grille à barreaux, 1,3 m.
func _grille(fixe: Node3D, a: Vector2, b: Vector2, c: Color) -> void:
	var l := a.distance_to(b)
	var en_x := absf(b.x - a.x) > absf(b.y - a.y)
	var m := (a + b) * 0.5
	for y: float in [0.15, 1.2]:
		_boite(fixe, m.x, y, m.y, l if en_x else 0.04, 0.05, 0.04 if en_x else l, c, 0.5)
	var nb := maxi(1, ceili(l / 0.42))
	for i in nb + 1:
		var p := a.lerp(b, float(i) / nb)
		var gros := i % 6 == 0
		_boite(fixe, p.x, 0.0, p.y, 0.08 if gros else 0.025, 1.35 if gros else 1.22, 0.08 if gros else 0.025, c, 0.5)
	Outils3D.mur(_murs, Vector3(l if en_x else 0.1, 1.3, 0.1 if en_x else l), Vector3(m.x, 0.65, m.y))


func _preau(fixe: Node3D, r: Rect2) -> void:
	var acier := Color("5c6a72")
	for i in 4:
		for z: float in [r.position.y + 0.3, r.end.y - 0.3]:
			var x := lerpf(r.position.x + 0.4, r.end.x - 0.4, i / 3.0)
			_boite(fixe, x, 0.0, z, 0.14, 2.9, 0.14, acier, 0.5)
			Outils3D.poteau(_murs, 0.09, 2.9, Vector3(x, 1.45, z))
	_boite(fixe, r.get_center().x, 2.9, r.get_center().y, r.size.x + 0.6, 0.18, r.size.y + 0.8, Color("a14a36"), 0.7)
	_boite(fixe, r.get_center().x, 0.42, r.end.y - 0.5, r.size.x - 2.0, 0.07, 0.38, Color("8a6a45"))
	for i in 5:
		_boite(fixe, lerpf(r.position.x + 1.4, r.end.x - 1.4, i / 4.0), 0.0, r.end.y - 0.5, 0.08, 0.42, 0.32, acier, 0.5)


## Arceaux et vélos rangés.
func _velos(fixe: Node3D, r: Rect2) -> void:
	var gris := Color(0.5, 0.52, 0.54)
	for i in 6:
		var x := r.position.x + 0.5 + i * 1.15
		for z: float in [0.5, 1.3]:
			_boite(fixe, x, 0.0, r.position.y + z, 0.05, 0.8, 0.05, gris, 0.4)
		_boite(fixe, x, 0.78, r.position.y + 0.9, 0.05, 0.05, 0.85, gris, 0.4)
		if i in [0, 2, 3, 5]:
			var c: Color = [Color("2f6fb0"), Color("b03a2e"), Color("3a3d40"), Color("d9a62b")][i % 4]
			for z: float in [0.42, 1.46]:
				var roue := Outils3D.cylindre(fixe, 0.33, 0.035, Vector3(x + 0.22, 0.33, r.position.y + z), Outils3D.materiau(Color(0.09, 0.09, 0.1), 0.8), 12)
				roue.rotation.z = PI * 0.5
			_boite(fixe, x + 0.22, 0.55, r.position.y + 0.94, 0.04, 0.05, 0.8, c, 0.4)
			_boite(fixe, x + 0.22, 0.4, r.position.y + 1.1, 0.04, 0.5, 0.04, c, 0.4)
			_boite(fixe, x + 0.22, 0.88, r.position.y + 1.1, 0.1, 0.05, 0.24, Color(0.1, 0.1, 0.1))
			_boite(fixe, x + 0.22, 0.95, r.position.y + 0.5, 0.45, 0.03, 0.03, Color(0.15, 0.15, 0.15))


## Devant la porte du studio : boîtes aux lettres et sonnettes au mur, paillasson, pots de fleurs, lanterne. Le joueur y passe chaque
## matin : rien n'est solide, rien ne barre la porte.
func _entree(fixe: Node3D, r: Rect2) -> void:
	var sol := Ville.HAUTEUR_TROTTOIR
	var mur := 11.98
	var porte := -30.0
	var gris := Color("8d959b")
	# les fenêtres sont tous les 2,3 m (Batiments.FENETRES) : tout se range entre deux paires de volets
	var x := porte + 2.3
	_boite(fixe, x, sol + 0.72, mur - 0.13, 0.78, 1.2, 0.26, Color("5b6368"), 0.5)
	for i in 6:          # six boîtes, une par logement, chacune sa fente et son étiquette ; celle du joueur est la bleue
		var bx := x - 0.19 + (i % 2) * 0.38
		var by := sol + 0.76 + (i / 2) * 0.38
		_boite(fixe, bx, by, mur - 0.28, 0.35, 0.34, 0.05, Color("3f6796") if i == 3 else gris, 0.4)
		_boite(fixe, bx, by + 0.24, mur - 0.31, 0.25, 0.03, 0.02, Color(0.06, 0.06, 0.07))
		_boite(fixe, bx, by + 0.11, mur - 0.31, 0.16, 0.06, 0.015, Color(0.93, 0.92, 0.86))
		_boite(fixe, bx + 0.13, by + 0.05, mur - 0.31, 0.025, 0.025, 0.02, Color("c9a54a"), 0.3)
	_boite(fixe, x - 0.19, sol + 1.76, mur - 0.34, 0.2, 0.012, 0.16, Color(0.9, 0.88, 0.8))          # un journal qui dépasse
	# sonnettes sur le montant de la porte, deux lanternes, paillasson
	_boite(fixe, porte + 0.83, sol + 1.15, mur - 0.1, 0.13, 0.34, 0.06, Color("b9bec2"), 0.35)
	for i in 6:
		_boite(fixe, porte + 0.8 + (i % 2) * 0.06, sol + 1.2 + (i / 2) * 0.09, mur - 0.135, 0.03, 0.03, 0.015, Color(0.15, 0.16, 0.18))
	for lx: float in [porte - 2.3, x]:
		_boite(fixe, lx, sol + 2.25, mur - 0.12, 0.05, 0.05, 0.2, Color("2b2e31"))
		Outils3D.boite(fixe, Vector3(0.17, 0.26, 0.17), Vector3(lx, sol + 2.15, mur - 0.24), Outils3D.materiau(Color(1.0, 0.9, 0.68), 0.5, 0.0, 0.5))
		_boite(fixe, lx, sol + 2.28, mur - 0.24, 0.24, 0.04, 0.24, Color("2b2e31"))
	_boite(fixe, porte, sol, mur - 0.85, 1.1, 0.025, 0.55, Color("5d4632"), 0.95)
	for q: Array in [[porte - 1.55, 0.3], [porte - 2.1, 0.2], [porte + 1.45, 0.26]]:
		var h: float = float(q[1]) * 1.5
		var pot := Outils3D.cylindre(fixe, q[1], h, Vector3(q[0], sol + h * 0.5, mur - 0.42), Outils3D.materiau(Color("a8583a"), 0.9), 12)
		(pot.mesh as CylinderMesh).bottom_radius = float(q[1]) * 0.72
		_plantes.append([0, Vector2(q[0], mur - 0.42), float(q[0]), Color("5f8a3c"), sol + h - 0.05, float(q[1]) * 1.1])


## Abri fermé sur trois côtés pour les vélos des habitants, ouvert vers la cour.
func _local(sols: RouteMaillage, fixe: Node3D, r: Rect2) -> void:
	sols.dalle(r.grow(0.3), 0.02, Color(0.36, 0.35, 0.33, 0.0))
	_velos(fixe, r)
	var bois := Color("94704a")
	for x: float in [r.position.x, r.end.x]:
		for z: float in [r.position.y, r.end.y]:
			_boite(fixe, x, 0.0, z, 0.1, 2.35, 0.1, Color("4a4d50"), 0.5)
	for k in 8:
		_boite(fixe, r.get_center().x, 0.15 + k * 0.25, r.position.y, r.size.x, 0.2, 0.05, bois.darkened(0.05 * (k % 3)), 0.9)
		for x: float in [r.position.x, r.end.x]:
			_boite(fixe, x, 0.15 + k * 0.25, r.get_center().y - 0.3, 0.05, 0.2, r.size.y - 0.6, bois.darkened(0.05 * ((k + 1) % 3)), 0.9)
	var toit := Outils3D.boite(fixe, Vector3(r.size.x + 0.5, 0.09, r.size.y + 0.7), Vector3(r.get_center().x, 2.42, r.get_center().y), Outils3D.materiau(Color("6d7a80"), 0.6, 0.2))
	toit.rotation.x = 0.07
	Outils3D.mur(_murs, Vector3(r.size.x, 2.3, 0.15), Vector3(r.get_center().x, 1.15, r.position.y))


## Pergola par-dessus une allée : poteaux, longerons, chevrons et plantes grimpantes ; on passe dessous, même
## en voiture.
func _pergola(fixe: Node3D, r: Rect2) -> void:
	var en_x := r.size.x > r.size.y
	var c := r.get_center()
	var l := maxf(r.size.x, r.size.y)
	var bois := Color("8a6a48")
	var demi := minf(r.size.x, r.size.y) * 0.5 - 0.1
	var pose := func(u: float, y: float, v: float, lu: float, h: float, lv: float, t: Color) -> void:
		_boite(fixe, c.x + (u if en_x else v), y, c.y + (v if en_x else u), lu if en_x else lv, h, lv if en_x else lu, t, 0.9)
	for s: float in [-1.0, 1.0]:
		for i in 4:
			var u := lerpf(-l * 0.5 + 0.1, l * 0.5 - 0.1, i / 3.0)
			pose.call(u, 0.0, s * demi, 0.13, 2.45, 0.13, bois)
			Outils3D.poteau(_murs, 0.08, 2.45, Vector3(c.x + (u if en_x else s * demi), 1.22, c.y + (s * demi if en_x else u)))
			# pied fleuri, et la plante qui a gagné le haut
			var pied := Vector2(c.x + (u if en_x else s * (demi + 0.25)), c.y + (s * (demi + 0.25) if en_x else u))
			_plantes.append([0, pied, PI * 0.5 * i, Color("5f8a3c"), 0.0, 0.4])
			_plantes.append([0, pied, (0.0 if en_x else PI * 0.5) + 0.3 * s, Color("6c9440") if (i + int(s)) % 2 else Color("8a5a86"), 2.4, 0.62])
		pose.call(0.0, 2.45, s * demi, l + 0.3, 0.14, 0.09, bois.darkened(0.1))
	for i in 11:
		pose.call(lerpf(-l * 0.5, l * 0.5, i / 10.0), 2.59, 0.0, 0.07, 0.12, demi * 2.0 + 0.7, bois.lightened(0.05))


func _pingpong(sols: RouteMaillage, fixe: Node3D, r: Rect2) -> void:
	sols.dalle(r.grow(1.4), 0.018, Color(0.3, 0.29, 0.27, 0.0))
	var c := r.get_center()
	_boite(fixe, c.x, 0.7, c.y, 2.74, 0.07, 1.52, Color("2f6b58"), 0.6)
	_boite(fixe, c.x, 0.771, c.y, 2.7, 0.004, 0.03, Color(0.93, 0.93, 0.9))
	_boite(fixe, c.x, 0.77, c.y, 0.03, 0.16, 1.7, Color(0.75, 0.76, 0.78), 0.4)
	for s: float in [-0.85, 0.85]:
		_boite(fixe, c.x + s, 0.0, c.y, 0.14, 0.7, 1.0, Color("a5a299"))
	Outils3D.mur(_murs, Vector3(2.74, 0.8, 1.52), Vector3(c.x, 0.4, c.y))


## Coin d'exercice : barres de traction, barres parallèles, poutre, sur un sol d'écorce.
func _agres(sols: RouteMaillage, fixe: Node3D, r: Rect2) -> void:
	sols.dalle(r, 0.02, Color(0.24, 0.15, 0.08, 0.0))
	for q: Rect2 in [Rect2(r.position, Vector2(r.size.x, 0.14)), Rect2(r.position.x, r.end.y - 0.14, r.size.x, 0.14), Rect2(r.position, Vector2(0.14, r.size.y)), Rect2(r.end.x - 0.14, r.position.y, 0.14, r.size.y)]:
		_boite(fixe, q.get_center().x, 0.0, q.get_center().y, q.size.x, 0.12, q.size.y, Color("6d553c"))
	var bleu := Color("2c6a9a")
	var acier := Color(0.72, 0.73, 0.75)
	var z := r.position.y + 1.2
	for i in 3:
		var x := r.position.x + 1.0 + i * 1.3
		_boite(fixe, x, 0.0, z, 0.1, 2.5 - i * 0.25, 0.1, bleu, 0.5)
		Outils3D.poteau(_murs, 0.07, 2.4, Vector3(x, 1.2, z))
		if i < 2:
			_boite(fixe, x + 0.65, 2.3 - i * 0.25, z, 1.3, 0.05, 0.05, acier, 0.3)
	for s: float in [0.0, 0.6]:
		_boite(fixe, r.end.x - 1.9, 1.15, z + s, 1.9, 0.05, 0.05, acier, 0.3)
		for x: float in [r.end.x - 2.75, r.end.x - 1.05]:
			_boite(fixe, x, 0.0, z + s, 0.08, 1.15, 0.08, bleu, 0.5)
	_boite(fixe, r.get_center().x, 0.3, r.end.y - 1.1, 4.0, 0.16, 0.16, Color("8a6a48"))
	for s: float in [-1.5, 1.5]:
		_boite(fixe, r.get_center().x + s, 0.0, r.end.y - 1.1, 0.14, 0.3, 0.3, bleu, 0.5)


## Panneau du quartier : petites annonces punaisées sous un auvent.
func _annonces(fixe: Node3D, r: Rect2) -> void:
	var c := r.get_center()
	for s: float in [-0.68, 0.68]:
		_boite(fixe, c.x + s, 0.0, c.y, 0.09, 2.1, 0.09, Color("6d553c"))
	_boite(fixe, c.x, 0.95, c.y, 1.4, 0.95, 0.05, Color("a98a5f"), 0.9)
	_boite(fixe, c.x, 2.05, c.y, 1.7, 0.07, 0.45, Color("4d6f63"))
	var tons := [Color("f4f1e6"), Color("f2d14e"), Color("e9e4d2"), Color("9fc4d8"), Color("e59a8a")]
	for face: float in [-1.0, 1.0]:
		for i in 6:
			var h := absi(hash(Vector3(c.x, face, i)))
			_boite(fixe, c.x - 0.5 + (i % 3) * 0.44 + (h % 9) * 0.01, 1.03 + (i / 3) * 0.44, c.y + face * 0.032, 0.24 + (h % 4) * 0.03, 0.32, 0.006, tons[h % tons.size()], 0.95)
	Outils3D.mur(_murs, Vector3(1.5, 2.0, 0.15), Vector3(c.x, 1.0, c.y))


## Table de jardin et ses deux bancs.
func _table(fixe: Node3D, r: Rect2) -> void:
	var c := r.get_center()
	var bois := Color("9a7447")
	for i in 4:
		_boite(fixe, c.x, 0.72, c.y - 0.33 + i * 0.22, 1.8, 0.05, 0.2, bois.darkened(0.04 * (i % 2)), 0.9)
	for s: float in [-1.0, 1.0]:
		_boite(fixe, c.x, 0.42, c.y + s * 0.78, 1.8, 0.05, 0.28, bois, 0.9)
		_boite(fixe, c.x + s * 0.7, 0.0, c.y, 0.08, 0.72, 0.5, Color("4a4d50"), 0.5)
		_boite(fixe, c.x + s * 0.7, 0.34, c.y, 0.07, 0.07, 1.7, Color("4a4d50"), 0.5)
	Outils3D.mur(_murs, Vector3(1.8, 0.8, 1.8), Vector3(c.x, 0.4, c.y))


func _gradins(fixe: Node3D, r: Rect2) -> void:
	for i in 3:
		_boite(fixe, r.get_center().x, 0.36 + i * 0.36, r.position.y + 0.4 + i * 0.8, r.size.x, 0.08, 0.5, Color("8a6a45"))
		for k in 6:
			_boite(fixe, lerpf(r.position.x + 0.3, r.end.x - 0.3, k / 5.0), 0.0, r.position.y + 0.4 + i * 0.8, 0.1, 0.36 + i * 0.36, 0.4, Color(0.42, 0.44, 0.46), 0.5)
	Outils3D.mur(_murs, Vector3(r.size.x, 1.1, r.size.y), Vector3(r.get_center().x, 0.55, r.get_center().y))


## Petit atelier : murs vieillis, toit débordant, portes sectionnelles vers le sud, dalle devant.
func _hangar(sols: RouteMaillage, fixe: Node3D, r: Rect2, teinte: Color, portes: int) -> void:
	var c := r.get_center()
	var haut := 4.6
	Outils3D.boite(fixe, Vector3(r.size.x, haut, r.size.y), Vector3(c.x, haut * 0.5, c.y), Outils3D.mur_exterieur(teinte, haut, 0.7, 0.1))
	_boite(fixe, c.x, haut, c.y, r.size.x + 0.5, 0.22, r.size.y + 0.6, Color("4a4d50"))
	_boite(fixe, c.x, 0.0, c.y, r.size.x + 0.08, 0.35, r.size.y + 0.08, Color("77756f"))
	Outils3D.mur(_murs, Vector3(r.size.x, haut, r.size.y), Vector3(c.x, haut * 0.5, c.y))
	sols.dalle(Rect2(r.position.x, r.end.y, r.size.x, 3.2), 0.024, Color(0.33, 0.32, 0.3, 0.0))
	for i in portes:
		var x := r.position.x + r.size.x * (i + 0.5) / portes
		var peinte := i == portes - 1
		if peinte:
			_boite(fixe, x, 0.05, r.end.y + 0.03, 1.0, 2.1, 0.06, Color("6b3b2a"))
			_boite(fixe, x, 2.5, r.end.y + 0.5, 1.6, 0.08, 1.0, Color("4a4d50"))
			continue
		_boite(fixe, x, 0.05, r.end.y + 0.03, 3.4, 3.3, 0.06, Color("c9cccb"), 0.5)
		for k in 6:
			_boite(fixe, x, 0.55 + k * 0.55, r.end.y + 0.06, 3.4, 0.03, 0.03, Color("8f9493"), 0.5)
		_boite(fixe, x, 3.4, r.end.y + 0.04, 3.7, 0.18, 0.1, Color("4a4d50"))
	for i in 3:
		_boite(fixe, r.end.x + 0.02, 2.8, lerpf(r.position.y + 2.0, r.end.y - 2.0, i / 2.0), 0.05, 0.8, 1.3, Color(0.16, 0.2, 0.26), 0.2)


## Cases à matériaux : murets de béton, sable, gravier, terre.
func _cases(sols: RouteMaillage, fixe: Node3D, r: Rect2) -> void:
	sols.dalle(r, 0.02, Color(0.33, 0.32, 0.3, 0.0))
	var beton := Color("a9a69e")
	_boite(fixe, r.end.x, 0.0, r.get_center().y, 0.25, 1.6, r.size.y, beton)
	Outils3D.mur(_murs, Vector3(0.3, 1.6, r.size.y), Vector3(r.end.x, 0.8, r.get_center().y))
	for i in 4:
		var z := r.position.y + i * r.size.y / 3.0
		_boite(fixe, r.get_center().x, 0.0, z, r.size.x, 1.6, 0.25, beton)
		Outils3D.mur(_murs, Vector3(r.size.x, 1.6, 0.25), Vector3(r.get_center().x, 0.8, z))
		if i == 3:
			break
		var tas := CylinderMesh.new()
		tas.top_radius = 0.25
		tas.bottom_radius = 2.2
		tas.height = 1.4
		tas.radial_segments = 9
		tas.rings = 1
		var mi := MeshInstance3D.new()
		mi.mesh = tas
		mi.material_override = Outils3D.materiau([Color("cdb68a"), Color("8c8a86"), Color("6b4f38")][i], 0.95)
		mi.position = Vector3(r.end.x - 2.3, 0.7, z + r.size.y / 6.0)
		fixe.add_child(mi)


func _palettes(fixe: Node3D, r: Rect2) -> void:
	for i in 6:
		var h := absi(hash(Vector2(r.position.x, i)))
		var p := Vector2(r.position.x + 0.8 + (i % 3) * 2.6 + (h % 10) * 0.03, r.position.y + 0.8 + (i / 3) * 2.0)
		var nb := 2 + h % 6
		for k in nb:
			_boite(fixe, p.x, k * 0.15, p.y, 1.2, 0.1, 1.0, Color("a98455") if k % 2 else Color("96744a"))
		if h % 3 == 0:
			_boite(fixe, p.x, nb * 0.15, p.y, 1.1, 0.8, 0.9, [Color("b9bcbe"), Color("a8593b"), Color("c7b58b")][h / 3 % 3])
	Outils3D.mur(_murs, Vector3(r.size.x, 1.0, r.size.y), Vector3(r.get_center().x, 0.5, r.get_center().y))


## Conteneur de chantier : cornières, tôle à ondes, portes à barres au bout est.
func _conteneur(fixe: Node3D, r: Rect2, teinte: Color) -> void:
	var c := r.get_center()
	var fonce := teinte.darkened(0.28)
	_boite(fixe, c.x, 0.12, c.y, r.size.x - 0.16, 2.32, r.size.y - 0.16, teinte.darkened(0.12), 0.6)
	for x: float in [r.position.x + 0.08, r.end.x - 0.08]:
		for z: float in [r.position.y + 0.08, r.end.y - 0.08]:
			_boite(fixe, x, 0.0, z, 0.18, 2.55, 0.18, fonce, 0.6)
	for y: float in [0.06, 2.38]:
		for z: float in [r.position.y + 0.06, r.end.y - 0.06]:
			_boite(fixe, c.x, y, z, r.size.x, 0.15, 0.14, fonce, 0.6)
		for x: float in [r.position.x + 0.06, r.end.x - 0.06]:
			_boite(fixe, x, y, c.y, 0.14, 0.15, r.size.y, fonce, 0.6)
	var n := floori((r.size.x - 0.6) / 0.3)
	for i in n:
		for z: float in [r.position.y + 0.07, r.end.y - 0.07]:
			_boite(fixe, r.position.x + 0.45 + i * 0.3, 0.22, z, 0.16, 2.12, 0.08, teinte.lightened(0.04 * (i % 2)), 0.6)
	# deux vantaux, leurs barres et leurs poignées ; une coulure de rouille sous les gonds
	for s: float in [-1.0, 1.0]:
		_boite(fixe, r.end.x - 0.05, 0.22, c.y + s * 0.53, 0.06, 2.12, 1.0, teinte, 0.6)
		for d: float in [0.22, 0.72]:
			_boite(fixe, r.end.x + 0.01, 0.16, c.y + s * d, 0.05, 2.24, 0.05, Color("b9bdbf"), 0.4)
			_boite(fixe, r.end.x + 0.03, 1.05, c.y + s * (d + 0.1), 0.04, 0.05, 0.3, Color("b9bdbf"), 0.4)
		for y: float in [0.5, 1.2, 1.9]:
			_boite(fixe, r.end.x - 0.01, y, c.y + s * 1.04, 0.05, 0.16, 0.08, Color("6f4028"), 0.9)
	Outils3D.mur(_murs, Vector3(r.size.x, 2.5, r.size.y), Vector3(c.x, 1.25, c.y))


## Cour de travail : joints, places tracées, zones hachurées devant les portes, taches, et le matériel de tous les jours.
func _cour_artisans(sols: RouteMaillage, fixe: Node3D, r: Rect2) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 41
	var joint := Color(0.055, 0.055, 0.058, 0.0)
	var x := r.position.x + 7.75
	while x < r.end.x - 2.0:
		_trait(sols, Rect2(x, r.position.y, 0.05, r.size.y), joint, 0.021)
		x += 7.75
	for z: float in [r.position.y + 9.3, r.position.y + 18.6]:
		_trait(sols, Rect2(r.position.x, z, r.size.x, 0.05), joint, 0.021)
	# reprises d'enrobé et taches d'huile, sous les voitures et devant les portes
	for q: Array in [[-112.0, -72.0, 5.5, 3.2], [-86.0, -68.5, 7.0, 2.4], [-70.0, -77.0, 3.4, 4.4]]:
		_trait(sols, Rect2(q[0], q[1], q[2], q[3]), Color(0.085, 0.085, 0.09, RouteMaillage.SANS_VOIES), 0.022)
	for q: Array in [[-111.0, -78.5, 0.7], [-107.5, -76.6, 0.45], [-94.6, -77.0, 0.8], [-71.4, -77.9, 0.65], [-83.6, -64.0, 0.5], [-99.0, -70.0, 1.0], [-90.5, -73.5, 0.55], [-64.0, -66.0, 0.6]]:
		_tache(sols, Vector2(q[0], q[1]), q[2], rng)
	# places des voitures en réparation (les `garees` de l'îlot sont dessus)
	for groupe: Array in [[-112.6, 3, -83.0], [-96.0, 2, -82.4], [-73.4, 3, -82.8]]:
		for i in int(groupe[1]) + 1:
			_trait(sols, Rect2(float(groupe[0]) + i * 3.0, groupe[2], 0.1, 5.0))
	# zones de manœuvre hachurées de jaune devant les conteneurs, flèche vers la sortie
	var jaune := Color(0.5, 0.37, 0.05, 0.0)
	_cadre(sols, Rect2(-77.0, -65.2, 15.5, 3.6), 0.12, jaune, 0.027)
	for i in 9:
		var p := -76.6 + i * 1.7
		sols._quad(Vector3(p, 0.027, -61.8), Vector3(p + 1.5, 0.027, -65.0), Vector3(p + 1.75, 0.027, -65.0), Vector3(p + 0.25, 0.027, -61.8), jaune)
	_trait(sols, Rect2(-101.85, -60.0, 0.2, 4.0))
	sols._quad(Vector3(-102.35, 0.028, -60.0), Vector3(-101.75, 0.028, -61.8), Vector3(-101.75, 0.028, -61.8), Vector3(-101.15, 0.028, -60.0), BLANC)
	_chariot(fixe, Vector2(-87.0, -78.5))
	_etabli(fixe, Vector2(-103.4, -85.0))
	_echafaudage(fixe, Vector2(-65.6, -86.2))
	# bouteilles de gaz en cage, tuyaux sur tréteaux
	for i in 6:
		Outils3D.cylindre(fixe, 0.12, 1.45, Vector3(-80.5 + (i % 3) * 0.3, 0.73, -86.4 + (i / 3) * 0.3), Outils3D.materiau([Color("3a5f8a"), Color("8a8f92"), Color("7c2f26")][i % 3], 0.5, 0.2), 8)
	_grille(fixe, Vector2(-80.9, -85.8), Vector2(-79.5, -85.8), Color("c8a020"))
	for i in 5:
		var t := Outils3D.cylindre(fixe, 0.06, 6.0, Vector3(-114.0, 0.78 + (i / 3) * 0.13, -65.0 + (i % 3) * 0.14), Outils3D.materiau(Color("a5683c"), 0.5, 0.4), 7)
		t.rotation.z = PI * 0.5
	for dx: float in [-2.0, 2.0]:
		_boite(fixe, -114.0 + dx, 0.62, -64.85, 0.1, 0.1, 0.9, Color("6b6f72"))
		for dz: float in [-0.35, 0.35]:
			_boite(fixe, -114.0 + dx, 0.0, -64.85 + dz, 0.07, 0.64, 0.07, Color("6b6f72"))
	Outils3D.mur(_murs, Vector3(6.0, 0.9, 0.9), Vector3(-114.0, 0.45, -64.85))


## Tache d'huile : un contour irrégulier, plus sombre que l'enrobé.
func _tache(sols: RouteMaillage, c: Vector2, rayon: float, rng: RandomNumberGenerator) -> void:
	var formes: Array[float] = []
	for i in 16:
		formes.append(rng.randf_range(0.85, 1.1))
	for couche: Array in [[1.0, 0.0245, 0.095], [0.78, 0.0255, 0.076], [0.5, 0.0265, 0.055]]:
		var g: float = couche[2]
		var bords: Array[Vector3] = []
		for i in 16:
			var d := Vector2.from_angle(TAU * i / 16.0) * rayon * float(couche[0]) * formes[i]
			bords.append(Vector3(c.x + d.x, couche[1], c.y + d.y * 0.75))
		for i in 8:
			sols._quad(Vector3(c.x, couche[1], c.y), bords[i * 2], bords[i * 2 + 1], bords[(i * 2 + 2) % 16], Color(g, g, g, 0.0))


## Chariot élévateur, une palette sur les fourches.
func _chariot(fixe: Node3D, p: Vector2) -> void:
	var jaune := Color("d8a11c")
	var noir := Color("232527")
	_boite(fixe, p.x, 0.35, p.y, 1.15, 0.75, 1.9, jaune, 0.5)
	_boite(fixe, p.x, 0.5, p.y + 0.95, 1.1, 0.75, 0.4, noir, 0.6)
	_boite(fixe, p.x, 1.1, p.y + 0.35, 0.55, 0.12, 0.5, noir)
	_boite(fixe, p.x, 1.2, p.y + 0.62, 0.5, 0.5, 0.1, noir)
	for dx: float in [-0.5, 0.5]:
		for dz: float in [-0.5, 0.75]:
			_boite(fixe, p.x + dx, 1.0, p.y + dz, 0.06, 1.15, 0.06, noir, 0.5)
		for dz: float in [-0.65, 0.7]:
			var r := Outils3D.cylindre(fixe, 0.3, 0.22, Vector3(p.x + dx, 0.3, p.y + dz), Outils3D.materiau(noir, 0.9), 12)
			r.rotation.z = PI * 0.5
		_boite(fixe, p.x + dx * 0.6, 0.1, p.y - 1.1, 0.1, 2.4, 0.12, Color("4a4d50"), 0.5)
		_boite(fixe, p.x + dx * 0.55, 0.2, p.y - 1.7, 0.12, 0.05, 1.2, Color("4a4d50"), 0.5)
	_boite(fixe, p.x, 2.12, p.y + 0.12, 1.1, 0.06, 1.35, noir)
	_boite(fixe, p.x, 0.25, p.y - 1.75, 1.2, 0.14, 1.0, Color("a98455"))
	_boite(fixe, p.x, 0.4, p.y - 1.75, 1.05, 0.75, 0.9, Color("b59a72"))
	Outils3D.mur(_murs, Vector3(1.3, 2.0, 3.6), Vector3(p.x, 1.0, p.y - 0.5))


func _etabli(fixe: Node3D, p: Vector2) -> void:
	_boite(fixe, p.x, 0.82, p.y, 2.2, 0.08, 0.75, Color("9a7648"))
	for dx: float in [-1.0, 1.0]:
		for dz: float in [-0.3, 0.3]:
			_boite(fixe, p.x + dx, 0.0, p.y + dz, 0.08, 0.82, 0.08, Color("6b6f72"))
	_boite(fixe, p.x, 0.2, p.y, 2.0, 0.05, 0.6, Color("7d6140"))
	_boite(fixe, p.x - 0.6, 0.9, p.y, 0.55, 0.28, 0.32, Color("b5372a"), 0.5)
	_boite(fixe, p.x + 0.7, 0.9, p.y + 0.2, 0.16, 0.24, 0.2, Color("3f5f86"), 0.5)
	_boite(fixe, p.x + 0.1, 0.9, p.y - 0.1, 0.5, 0.05, 0.08, Color("9aa0a4"), 0.4)
	Outils3D.mur(_murs, Vector3(2.2, 1.0, 0.8), Vector3(p.x, 0.5, p.y))


## Deux étages d'échafaudage contre une façade à repeindre.
func _echafaudage(fixe: Node3D, p: Vector2) -> void:
	var tube := Color("a9adb0")
	for dx: float in [-1.5, 1.5]:
		for dz: float in [-0.45, 0.45]:
			_boite(fixe, p.x + dx, 0.0, p.y + dz, 0.06, 4.0, 0.06, tube, 0.4)
	for y: float in [1.9, 3.8]:
		for dz: float in [-0.45, 0.45]:
			_boite(fixe, p.x, y - 0.1, p.y + dz, 3.0, 0.05, 0.05, tube, 0.4)
		if y < 3.0:
			_boite(fixe, p.x, y, p.y, 3.1, 0.06, 0.95, Color("a98455"))
	var croix := _croix(fixe, p)
	croix.rotation.z = 0.56
	Outils3D.mur(_murs, Vector3(3.2, 4.0, 1.0), Vector3(p.x, 2.0, p.y))


func _croix(fixe: Node3D, p: Vector2) -> MeshInstance3D:
	return Outils3D.boite(fixe, Vector3(3.5, 0.05, 0.05), Vector3(p.x, 0.95, p.y + 0.48), Outils3D.materiau(Color("a9adb0"), 0.4))


func _futs(fixe: Node3D, r: Rect2) -> void:
	for i in 9:
		var c: Color = [Color("2f5f86"), Color("7c2f26"), Color("4b5a3c")][i % 3]
		var p := Vector3(r.position.x + 0.5 + (i % 5) * 0.75, 0.45, r.position.y + 0.5 + (i / 5) * 0.75)
		Outils3D.cylindre(fixe, 0.3, 0.9, p, Outils3D.materiau(c, 0.5, 0.3), 10)
	Outils3D.mur(_murs, Vector3(3.8, 0.9, 1.6), Vector3(r.position.x + 2.0, 0.45, r.position.y + 0.9))


## Bassin rond du jardin : margelle de pierre, eau, vasque.
func _bassin(fixe: Node3D, r: Rect2) -> void:
	var c := r.get_center()
	var pierre := Outils3D.materiau(Color("b9b1a0"), 0.85)
	var ray := r.size.x * 0.5 - 0.4
	for i in 20:
		var a := TAU * i / 20.0
		var b := Outils3D.boite(fixe, Vector3(TAU * ray / 20.0 + 0.1, 0.45, 0.4), Vector3(c.x + cos(a) * ray, 0.225, c.y + sin(a) * ray), pierre)
		b.rotation.y = -a + PI * 0.5
	Outils3D.cylindre(fixe, ray, 0.3, Vector3(c.x, 0.15, c.y), Outils3D.materiau(Color(0.13, 0.27, 0.31), 0.06, 0.25), 24)
	Outils3D.cylindre(fixe, 0.28, 1.3, Vector3(c.x, 0.65, c.y), pierre, 10)
	Outils3D.cylindre(fixe, 1.0, 0.16, Vector3(c.x, 1.3, c.y), pierre, 16)
	Outils3D.poteau(_murs, ray + 0.2, 0.9, Vector3(c.x, 0.45, c.y))


## Kiosque à musique : socle, huit poteaux, toit pointu.
func _kiosque(sols: RouteMaillage, fixe: Node3D, r: Rect2) -> void:
	var c := r.get_center()
	var ray := r.size.x * 0.5
	_arc(sols, c, ray * 0.6 + 1.6, 0.0, TAU, 20, 3.4, Color(0.36, 0.31, 0.22, 0.0), 0.016)
	Outils3D.cylindre(fixe, ray - 0.5, 0.5, Vector3(c.x, 0.25, c.y), Outils3D.materiau(Color("b9b1a0"), 0.85), 8)
	var fonte := Outils3D.materiau(Color("2f5a4a"), 0.5, 0.3)
	for i in 8:
		var a := TAU * (i + 0.5) / 8.0
		var p := Vector3(c.x + cos(a) * (ray - 0.9), 0.0, c.y + sin(a) * (ray - 0.9))
		Outils3D.cylindre(fixe, 0.07, 2.7, p + Vector3(0, 1.85, 0), fonte, 8)
		if i != 1:
			var l := 2.0 * (ray - 0.9) * sin(PI / 8.0)
			var am := TAU * (i + 1.0) / 8.0
			var g := Outils3D.boite(fixe, Vector3(l, 0.06, 0.05), Vector3(c.x + cos(am) * (ray - 0.9) * cos(PI / 8.0), 1.35, c.y + sin(am) * (ray - 0.9) * cos(PI / 8.0)), fonte)
			g.rotation.y = -am + PI * 0.5
	var toit := CylinderMesh.new()
	toit.top_radius = 0.15
	toit.bottom_radius = ray + 0.2
	toit.height = 1.7
	toit.radial_segments = 8
	toit.rings = 1
	var mi := MeshInstance3D.new()
	mi.mesh = toit
	mi.material_override = Outils3D.materiau(Color("4d6f63"), 0.6, 0.2)
	mi.position = Vector3(c.x, 4.05, c.y)
	fixe.add_child(mi)
	Outils3D.poteau(_murs, ray - 0.5, 0.5, Vector3(c.x, 0.25, c.y))


## Aire de jeux : sol souple, toboggan, balançoires, bac à sable, jeu à ressort.
func _jeux(sols: RouteMaillage, fixe: Node3D, r: Rect2) -> void:
	sols.dalle(r, 0.018, Color(0.3, 0.12, 0.07, 0.0))
	_cadre(sols, r, 0.25, Color(0.4, 0.4, 0.38, 0.0), 0.024)
	var bois := Color("9a6f3f")
	var rouge := Color("c43c2c")
	var x := r.position.x + 4.0
	var z := r.position.y + 4.0
	# toboggan
	for dx: float in [-0.6, 0.6]:
		for dz: float in [-0.6, 0.6]:
			_boite(fixe, x + dx, 0.0, z + dz, 0.12, 2.6 if dz < 0.0 else 2.6, 0.12, bois)
	_boite(fixe, x, 1.5, z, 1.4, 0.1, 1.4, bois)
	_boite(fixe, x, 2.6, z, 1.7, 0.1, 1.7, Color("3f7fb5"))
	var pente := Outils3D.boite(fixe, Vector3(0.7, 0.06, 3.3), Vector3(x, 0.85, z + 2.15), Outils3D.materiau(Color("e0b93a"), 0.35))
	pente.rotation.x = 0.47
	for i in 5:
		_boite(fixe, x, 0.25 + i * 0.28, z - 0.75, 0.9, 0.06, 0.08, bois)
	Outils3D.mur(_murs, Vector3(1.4, 2.0, 4.6), Vector3(x, 1.0, z + 1.4))
	# balançoires
	var bx := r.position.x + 12.0
	for dx: float in [-2.2, 2.2]:
		for dz: float in [-0.9, 0.9]:
			var p := Outils3D.boite(fixe, Vector3(0.1, 2.6, 0.1), Vector3(bx + dx, 1.25, z + dz * 0.5), Outils3D.materiau(rouge, 0.5))
			p.rotation.x = -dz * 0.36
		Outils3D.poteau(_murs, 0.4, 2.0, Vector3(bx + dx, 1.0, z))
	_boite(fixe, bx, 2.42, z, 4.6, 0.1, 0.1, rouge, 0.5)
	for dx: float in [-1.0, 1.0]:
		for d: float in [-0.22, 0.22]:
			_boite(fixe, bx + dx + d, 0.55, z, 0.02, 1.9, 0.02, Color(0.6, 0.62, 0.64), 0.4)
		_boite(fixe, bx + dx, 0.52, z, 0.5, 0.05, 0.22, Color(0.12, 0.12, 0.13))
	# bac à sable
	var b := Rect2(r.position.x + 10.0, r.end.y - 5.0, 4.0, 4.0)
	sols.dalle(b, 0.03, SABLE)
	for q: Array in [[b.get_center().x, b.position.y, 4.3, 0.3], [b.get_center().x, b.end.y, 4.3, 0.3], [b.position.x, b.get_center().y, 0.3, 4.3], [b.end.x, b.get_center().y, 0.3, 4.3]]:
		_boite(fixe, q[0], 0.0, q[1], q[2], 0.28, q[3], bois)
	_boite(fixe, b.position.x + 1.2, 0.03, b.position.y + 1.4, 0.25, 0.22, 0.25, rouge)
	# jeu à ressort
	var j := Vector2(r.end.x - 2.5, r.end.y - 3.0)
	Outils3D.cylindre(fixe, 0.14, 0.4, Vector3(j.x, 0.2, j.y), Outils3D.materiau(Color(0.2, 0.2, 0.22), 0.4, 0.5), 8)
	_boite(fixe, j.x, 0.4, j.y, 0.3, 0.45, 1.0, Color("4f9a57"))
	_boite(fixe, j.x, 0.8, j.y - 0.45, 0.26, 0.4, 0.3, Color("4f9a57"))


## Massif de fleurs bordé de pierre.
func _parterre(sols: RouteMaillage, fixe: Node3D, r: Rect2) -> void:
	sols.dalle(r, 0.03, TERRE)
	for q: Array in [[r.get_center().x, r.position.y, r.size.x + 0.2, 0.14], [r.get_center().x, r.end.y, r.size.x + 0.2, 0.14], [r.position.x, r.get_center().y, 0.14, r.size.y], [r.end.x, r.get_center().y, 0.14, r.size.y]]:
		_boite(fixe, q[0], 0.0, q[1], q[2], 0.14, q[3], Color("b9b1a0"))
	var h := absi(hash(r.position))
	var tons := [AbordsRoute.FLEURS[h % AbordsRoute.FLEURS.size()], AbordsRoute.FLEURS[(h + 2) % AbordsRoute.FLEURS.size()]]
	var i := 0
	var x := r.position.x + 0.4
	while x < r.end.x - 0.2:
		var z := r.position.y + 0.4
		while z < r.end.y - 0.2:
			var c: Color = tons[0 if absf(x - r.get_center().x) < r.size.x * 0.25 and absf(z - r.get_center().y) < r.size.y * 0.25 else 1]
			c.a = 0.0
			_plantes.append([2, Vector2(x + (i % 3) * 0.05, z), 0.42, c])
			i += 1
			z += 0.55
		x += 0.55


## Haies et potagers de l'îlot : un semis par genre.
func _semer(dessins: Array[GeometryInstance3D]) -> void:
	for genre: int in [0, 1, 2]:
		var t: Array = []
		var tons: Array = []
		for p: Array in _plantes:
			if p[0] != genre:
				continue
			var o: Vector2 = p[1]
			if genre == 0:
				var e := 1.0 if p.size() < 6 else float(p[5])          # plante grimpante : même feuillage, en petit et en hauteur
				t.append(Transform3D(Basis(Vector3.UP, p[2]).scaled(Vector3.ONE * e), Vector3(o.x, 0.0 if p.size() < 6 else float(p[4]), o.y)))
			else:
				t.append(Transform3D(Basis(Vector3.UP, float(absi(hash(o)) % 628) * 0.01).scaled(Vector3.ONE * float(p[2])), Vector3(o.x, -0.02 if p.size() < 5 else float(p[4]) + float(p[2]) * 0.3, o.y)))
			tons.append(p[3])
		if t.is_empty():
			continue
		var s := Outils3D.multimesh(self, Arbres.maillage(Verdure.GENRES[genre]), t, _matiere_plantes, tons, PORTEE[2])
		s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		dessins.append(s)
