class_name CoeursIlot
extends Node3D
## Cœurs d'îlot de la ville : ce qu'il y a derrière les façades, au lieu d'une pelouse nue. Chaque îlot est décrit par des données
## (ILOTS), bâti avec les mêmes pièces : parking marqué, allée de dalles, jardinets clôturés, terrain de basket ou de boules, étendoirs,
## bennes, bancs, sentiers, arbres (plantés par Mobilier avec les siens, à nombre égal).
##
## Rendu : par îlot, un maillage de sols (route.gdshader), un de petites pièces fondues, un semis de haies et un de potagers : rien de
## tout cela ne compte dans la rue d'à côté. Voitures garées : celles des régions (DecorRegion, GareesRegions), posées quand on approche.
## Les emprises sont réservées avant le mobilier : ni arbre ni herbe folle dessus.

const PORTEE: Array[float] = [110.0, 170.0, 210.0, 260.0]        ## m du bord de l'îlot, par qualité
const SENTIER := Color(0.2, 0.15, 0.085, 0.45)
const TERRE := Color(0.105, 0.066, 0.04, 0.0)
const SABLE := Color(0.43, 0.35, 0.235, 0.0)
const ENROBE := Color(0.12, 0.12, 0.125, 1.0)
const BLANC := Color(0.62, 0.62, 0.59, 0.0)
const APPROCHE := 150.0          ## m
const LARGEUR_PLACE := 2.5
const LONGUEUR_PLACE := 5.0

## Rectangles : [x, z, largeur, profondeur]. `parkings` : [rectangle, places prises au nord, au sud (rangs), entrée au nord (x de, à)] ; `allees` et `sentiers` :
## lignes brisées.
const ILOTS: Array[Dictionary] = [
	{
		"nom": "Tilleuls",
		"enrobe": [[83.5, 10.0, 6.0, 34.5]],
		"parkings": [[[62.0, 44.5, 50.0, 16.5], [1, 2, 4, 12, 15, 18], [0, 3, 4, 7, 9, 13, 17], Vector2(83.5, 89.5)]],
		"allees": [[Vector2(79.0, 61.0), Vector2(79.0, 105.5)], [Vector2(79.0, 84.0), Vector2(45.5, 84.0)], [Vector2(79.0, 73.0), Vector2(94.5, 73.0)]],
		"sentiers": [[Vector2(42.5, 20.5), Vector2(44.0, 30.0), Vector2(49.0, 38.0), Vector2(56.0, 41.0), Vector2(60.5, 47.0), Vector2(64.0, 53.0)], [Vector2(85.0, 31.0), Vector2(74.0, 36.0), Vector2(64.0, 38.0), Vector2(56.0, 41.0)],
			[Vector2(79.5, 98.0), Vector2(84.0, 102.5), Vector2(93.0, 104.0), Vector2(101.0, 100.0), Vector2(109.0, 91.0), Vector2(113.0, 80.0), Vector2(119.0, 74.0), Vector2(129.0, 70.0)]],
		"jardinets": [[47.0, 65.0, 7.5, 9.0], [55.5, 65.0, 7.5, 9.0], [64.0, 65.0, 7.5, 9.0], [47.0, 88.0, 7.5, 9.0], [55.5, 88.0, 7.5, 9.0]],
		"basket": [[94.5, 66.0, 15.0, 14.0]],
		"boules": [[86.0, 88.0, 4.0, 13.0], [91.5, 88.0, 4.0, 13.0]],
		"etendoirs": [[116.0, 66.0], [116.0, 70.5], [120.5, 66.0], [120.5, 70.5]],
		"bennes": [[114.0, 47.0]],
		"bancs": [[84.0, 91.0, 1.5708], [84.0, 98.0, 1.5708], [92.5, 77.0, 1.5708], [81.6, 66.0, -1.5708], [68.0, 91.0, 3.1416]],
		"arbres": [[52.5, 34.5], [57.0, 36.5], [54.0, 45.5], [66.0, 34.0], [69.5, 41.0], [116.5, 57.0], [101.5, 90.0], [105.0, 85.5], [107.0, 97.0], [116.5, 88.0], [120.5, 84.5], [71.0, 97.0], [73.5, 100.5], [83.0, 81.0]],
		"haies": [[Vector2(61.0, 43.6), Vector2(82.5, 43.6)], [Vector2(90.5, 43.6), Vector2(112.0, 43.6)], [Vector2(61.0, 62.0), Vector2(77.0, 62.0)], [Vector2(81.5, 62.0), Vector2(112.0, 62.0)]],
	},
]

var ville: Ville
var _qualite := 2
var _plantes: Array = []              ## de l'îlot en cours : [genre, position, angle ou taille, teinte]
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
		for a: Array in o.get("allees", []):
			for i in a.size() - 1:
				l.append(Rect2(a[i], Vector2.ZERO).expand(a[i + 1]).grow(0.9))
		for e: Array in o.get("etendoirs", []):
			l.append(Rect2(e[0] - 0.5, e[1] - 1.0, 4.4, 2.0))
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
	_matiere_plantes.set_shader_parameter("portee", PORTEE[clampi(q, 0, 3)] * 0.6)
	for i in _par_ilot:
		var cote := (i.boite as Rect2).size.length() * 0.5
		for n: GeometryInstance3D in i.dessins:
			n.visibility_range_end = PORTEE[clampi(q, 0, 3)] * (0.6 if n is MultiMeshInstance3D else 1.0) + cote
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
			d.poser_garees_seules()
			return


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
	for a: Array in o.get("sentiers", []):
		var ch := Chemin.new(PackedVector2Array(a))
		sols.ruban(ch, [[-1.0, 0.0, 0.012, SENTIER], [0.0, 1.0, 0.012, SENTIER]], 0.0, ch.longueur, 3.0)
	for r: Array in o.get("jardinets", []):
		_jardinet(sols, fixe, _rect(r))
	for r: Array in o.get("basket", []):
		_basket(sols, fixe, _rect(r))
	for r: Array in o.get("boules", []):
		_boules(sols, fixe, _rect(r))
	for e: Array in o.get("etendoirs", []):
		_etendoir(fixe, Vector2(e[0], e[1]))
	for b: Array in o.get("bennes", []):
		_bennes(sols, fixe, Vector2(b[0], b[1]))
	for h: Array in o.get("haies", []):
		_haie(h[0], h[1])
	var rien: Array[Dictionary] = []          # bancs de décor : personne ne vient s'y asseoir
	var t := Trottoir.new(fixe, rien, func(p: Vector3, taille: Vector3, ry: float) -> void: Outils3D.mur(_murs, taille, p, ry), func(_x: float, _z: float, _r: float) -> bool: return true, 0.0)
	for b: Array in o.get("bancs", []):
		t.banc(Vector2(b[0], b[1]), b[2], false)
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
	_boite(fixe, cx, 2.9, z + 0.92, 1.8, 1.05, 0.04, Color(0.9, 0.9, 0.88), 0.4)
	for q: Array in [[0.0, 3.05, 0.62, 0.05], [0.0, 3.47, 0.62, 0.05], [-0.29, 3.05, 0.05, 0.46], [0.29, 3.05, 0.05, 0.46]]:
		_boite(fixe, cx + q[0], q[1], z + 0.945, q[2], q[3], 0.02, Color("c23a1c"), 0.5)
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
	var gris := Color(0.55, 0.57, 0.6)
	for x: float in [0.0, 3.4]:
		_boite(fixe, p.x + x, 0.0, p.y, 0.07, 1.85, 0.07, gris, 0.5)
		_boite(fixe, p.x + x, 1.82, p.y, 0.06, 0.06, 1.2, gris, 0.5)
		Outils3D.poteau(_murs, 0.06, 1.8, Vector3(p.x + x, 0.9, p.y))
	var teintes: Array[Color] = [Color("e9e6dd"), Color("7fa6c9"), Color("c9695a"), Color("e4c569"), Color("8fae8b"), Color("cfd6dc")]
	var h := absi(hash(p))
	for fil in 3:
		var z := p.y + (fil - 1) * 0.5
		_boite(fixe, p.x + 1.7, 1.86, z, 3.4, 0.012, 0.012, gris)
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


func _haie(a: Vector2, b: Vector2) -> void:
	var nb := floori(a.distance_to(b) / 1.5)
	var ton := Arbres.TEINTES[Arbres.Essence.BUISSON][1] as Color
	for i in nb:
		_plantes.append([0, a + (b - a).normalized() * (i + 0.5) * 1.5, atan2(-(b - a).y, (b - a).x), ton * (0.95 + 0.03 * (i % 4))])


## Haies et potagers de l'îlot : un semis par genre.
func _semer(dessins: Array[GeometryInstance3D]) -> void:
	for genre: int in [0, 2]:
		var t: Array = []
		var tons: Array = []
		for p: Array in _plantes:
			if p[0] != genre:
				continue
			var o: Vector2 = p[1]
			if genre == 0:
				t.append(Transform3D(Basis(Vector3.UP, p[2]), Vector3(o.x, 0.0, o.y)))
			else:
				t.append(Transform3D(Basis(Vector3.UP, float(absi(hash(o)) % 628) * 0.01).scaled(Vector3.ONE * float(p[2])), Vector3(o.x, -0.02, o.y)))
			tons.append(p[3])
		if t.is_empty():
			continue
		var s := Outils3D.multimesh(self, Arbres.maillage(Verdure.GENRES[genre]), t, _matiere_plantes, tons, PORTEE[2])
		s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		dessins.append(s)
