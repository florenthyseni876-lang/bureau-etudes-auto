class_name CorpsVille
extends Node
## Vrais modèles des voitures de la ville, pour celles qui sont près du joueur : le corps simplifié du modèle (celui qu'une voiture du
## jeu montre de loin), en une seule surface dessinée par lots avec la matière de la circulation (voiture_ville.gdshader : même
## peinture, mêmes feux que la caisse simple de CarrosseriesVille). Trois finesses ; la dernière est SilhouetteVille. Préparés après le préchauffage, un modèle à la
## fois, dans un fil de travail ; d'ici là, la caisse simple reste. Rien n'est calculé dans une image du jeu.

const FINESSES := ["pres", "moyen", "leger"]
## Qualité → pour chaque finesse, [nombre de voitures au plus, jusqu'à (m)] ; au-delà, la caisse simple.
const NOMBRES := [[[0, 0.0], [0, 0.0], [0, 0.0]], [[0, 0.0], [2, 16.0], [14, 60.0]], [[2, 12.0], [5, 35.0], [40, 175.0]], [[3, 16.0], [9, 50.0], [40, 175.0]]]

const PHARE_BAS := 0.48          ## m : un bloc avant plus bas est un antibrouillard

static var _prets := {}          ## id (voiture du catalogue, ou camion : CorpsLourds.IDS) → {pres, moyen, leger : ArrayMesh ; essieux : [[z, demi-voie, rayon] avant, arrière]}
static var _roue: ArrayMesh
static var _roue_legere: ArrayMesh

var _file: Array[String] = []
var _tache := -1
var _id := ""
var _lu := {}
var _resultat := {}


static func pret(id: String) -> bool:
	return _prets.has(id)


static func nombre_prets() -> int:
	return _prets.size()


static func corps(id: String) -> Dictionary:
	return _prets[id]


## Met ces modèles en file (la flotte de la partie).
func demander(ids: Array) -> void:
	for id: String in ids:
		if not _prets.has(id) and not _file.has(id) and (id == "bus" or id in CorpsLourds.IDS or not Catalogues.voiture(id).is_empty()):
			_file.append(id)
	set_process(not _file.is_empty() or _tache >= 0)


func _process(_delta: float) -> void:
	if _tache >= 0:
		if WorkerThreadPool.is_task_completed(_tache):
			_poser()
		return
	for id in _file:
		if id == "bus" or id in CorpsLourds.IDS or FabriqueVoitures.est_en_cache(id):
			_lancer(id)
			return
	if _file.is_empty():
		set_process(false)


func _lancer(id: String) -> void:
	_file.erase(id)
	_id = id
	if id == "bus":
		_lu = {"bus": true, "essieux": CorpsBus.essieux(), "halos": CorpsBus.halos()}
		_tache = WorkerThreadPool.add_task(_convertir, false, "bus")
		return
	if id in CorpsLourds.IDS:
		_lu = {"lourd": id, "essieux": CorpsLourds.essieux(id), "halos": CorpsLourds.halos(id)}
		_tache = WorkerThreadPool.add_task(_convertir, false, "camion")
		return
	var m := FabriqueVoitures.modele(id)
	_lu = {}
	for q: Array in [["pres", m.lointain], ["moyen", m.tres_loin]]:
		_lu[q[0]] = [(q[1] as ArrayMesh).surface_get_arrays(0), (q[1] as ArrayMesh).surface_get_arrays(1)]
	_lu.car = m.car
	_lu.plaques = [m.plaque_av[0].y, m.plaque_ar[0].y]
	_lu.feux = []
	_lu.blocs = []
	for q: Array in _blocs(m.pieces_caisse.lens, CarrosseriesVille.SOMBRE):
		if q[0].size.x < 0.9:      # les blocs d'optique, sombres sous leurs feux
			var b: AABB = q[0]
			var c := Color(CarrosseriesVille.SOMBRE, 0.0)
			if b.position.z < 0.0:
				c.a = CarrosseriesVille.BLOC_ARRIERE
			elif b.get_center().y > PHARE_BAS:      # plus bas, un antibrouillard : éteint
				c.a = CarrosseriesVille.BLOC_AVANT
			_lu.feux.append([b, c])
			if c.a > 0.0:
				_lu.blocs.append([b.grow(0.012), c.a])
	for q: Array in [["head", CarrosseriesVille.PHARE], ["tail", CarrosseriesVille.FEU]]:
		for b: Array in _blocs(m.pieces_caisse[q[0]], q[1]):
			if q[0] == "head":      # le jour, un phare est surtout sombre : sa lampe n'en occupe que le milieu
				var a: AABB = b[0]
				b[0] = AABB(a.position + a.size * Vector3(0.22, 0.25, 0.0), a.size * Vector3(0.56, 0.5, 1.0))
			_lu.feux.append(b)
	var S: FormeCaisse = m.S
	_lu.essieux = [[S.afz, float(m.voie_av) * 0.5, float(m.roues.av.rt)], [S.arz, float(m.voie_ar) * 0.5, float(m.roues.ar.rt)]]
	_lu.halos = _places_halos(m)
	_tache = WorkerThreadPool.add_task(_convertir, false, "voiture de la ville")


## Fil de travail : tôle et reste en une surface, le rôle de chaque sommet dans l'alpha de sa couleur.
func _convertir() -> void:
	_resultat = {}
	if _lu.has("bus"):
		for f: String in FINESSES:
			_resultat[f] = CorpsBus.construire(f)
		return
	if _lu.has("lourd"):      # deux finesses seulement
		_resultat.pres = CorpsLourds.construire(_lu.lourd, true)
		_resultat.leger = CorpsLourds.construire(_lu.lourd, false)
		return
	for f: String in ["pres", "moyen"]:
		_resultat[f] = fondre(_lu[f][0], _lu[f][1], _lu.blocs)
	_resultat.leger = SilhouetteVille.construire(_lu.car, _lu.feux, _lu.plaques)


## Milieu du plus grand bloc de feux de chaque bout, côté droit du modèle : [avant, arrière] ; l'autre côté est son reflet.
static func _places_halos(m: Dictionary) -> Array:
	var l := [Vector3.INF, Vector3.INF]
	var tailles := [0.0, 0.0]
	for liste: String in ["lens", "head", "tail"]:
		for q: Array in _blocs(m.pieces_caisse[liste], CarrosseriesVille.SOMBRE):
			var b: AABB = q[0]
			var k := 0 if b.position.z > 0.0 else 1
			var bande := b.size.x >= 0.9
			var p := Vector3(b.size.x * 0.36 if bande else absf(b.get_center().x), b.get_center().y, b.end.z if k == 0 else b.position.z)
			var aire := b.size.y * minf(b.size.x, 0.4) * (0.5 if bande else 1.0)
			if aire > tailles[k] and (k == 1 or p.y > PHARE_BAS):
				tailles[k] = aire
				l[k] = p
	return l


## Boîtes des feux, réunies quand elles se touchent presque, du même côté : [[boîte, couleur]…]. L'antibrouillard, plus bas, reste à part.
static func _blocs(pieces: Array, couleur: Color) -> Array:
	var blocs: Array = []
	for g: GeoVoiture in pieces:
		var b := g.boite_englobante()
		var uni := false
		for q: Array in blocs:
			var a: AABB = q[0]
			if (a.position.z > 0.0) == (b.position.z > 0.0) and a.get_center().x * b.get_center().x > 0.0 and a.grow(0.05).intersects(b):
				q[0] = a.merge(b)
				uni = true
				break
		if not uni:
			blocs.append([b, couleur])
	return blocs.filter(func(q: Array) -> bool: return (q[0] as AABB).size.y < 0.4)


## Couleurs du corps simplifié (FabriqueVoitures._lointain) → couleur et rôle du shader de la ville.
static func fondre(tole: Array, reste: Array, blocs: Array = []) -> Array:
	var p: PackedVector3Array = tole[Mesh.ARRAY_VERTEX].duplicate()
	var n: PackedVector3Array = tole[Mesh.ARRAY_NORMAL].duplicate()
	var i: PackedInt32Array = tole[Mesh.ARRAY_INDEX].duplicate()
	var c := PackedColorArray()
	c.resize(p.size())
	c.fill(Color(1, 1, 1, 1))
	var base := p.size()
	p.append_array(reste[Mesh.ARRAY_VERTEX])
	n.append_array(reste[Mesh.ARRAY_NORMAL])
	for k: int in reste[Mesh.ARRAY_INDEX]:
		i.append(base + k)
	var vues := {}
	for col: Color in reste[Mesh.ARRAY_COLOR]:
		var cle := col.to_rgba32()
		if not vues.has(cle):
			vues[cle] = _role(col)
		c.append(vues[cle])
	_eclairer_blocs(p, c, i, tole[Mesh.ARRAY_INDEX].size(), blocs)
	var t := []
	t.resize(Mesh.ARRAY_MAX)
	t[Mesh.ARRAY_VERTEX] = p
	t[Mesh.ARRAY_NORMAL] = n
	t[Mesh.ARRAY_COLOR] = c
	t[Mesh.ARRAY_INDEX] = i
	return t


## Les parties sombres ou chromées comprises dans un bloc optique ([boîte, rôle]) prennent son rôle : elles s'éclairent la nuit.
static func _eclairer_blocs(p: PackedVector3Array, c: PackedColorArray, i: PackedInt32Array, debut: int, blocs: Array) -> void:
	var dedans := {}                 # sommet → rôle, 0 dès qu'un de ses triangles sort du bloc
	for k in range(debut, i.size(), 3):
		if c[i[k]].a > 0.05:
			continue
		var role := 0.0
		for q: Array in blocs:
			var b: AABB = q[0]
			if b.has_point(p[i[k]]) and b.has_point(p[i[k + 1]]) and b.has_point(p[i[k + 2]]):
				role = q[1]
				break
		for j in 3:
			dedans[i[k + j]] = minf(role, dedans.get(i[k + j], 1.0))
	for v: int in dedans:
		if dedans[v] > 0.0:
			c[v].a = dedans[v]


static func _role(c: Color) -> Color:
	for q: Array in [[FabriqueVoitures.LOIN_VITRE, CarrosseriesVille.VITRE], [FabriqueVoitures.LOIN_FEU, Color(CarrosseriesVille.FEU, 0.44)], [FabriqueVoitures.LOIN_PHARE, Color(CarrosseriesVille.PHARE, 0.19)]]:
		var r: Color = q[0]
		if absf(c.r - r.r) + absf(c.g - r.g) + absf(c.b - r.b) < 0.02:
			return q[1]
	var l := c.srgb_to_linear()
	return Color(l.r, l.g, l.b, 0.0)


func _poser() -> void:
	WorkerThreadPool.wait_for_task_completion(_tache)
	_tache = -1
	var d := {"essieux": _lu.essieux, "halos": _lu.halos}
	for f: String in _resultat:
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, _resultat[f])
		d[f] = m
	_prets[_id] = d
	_lu = {}
	_resultat = {}


## Captures et essais : tout de suite, en attendant (jamais pendant le jeu).
func finir() -> void:
	while _tache >= 0 or not _file.is_empty():
		if _tache < 0:
			if _file[0] != "bus" and not _file[0] in CorpsLourds.IDS:
				FabriqueVoitures.modele(_file[0])
			_lancer(_file[0])
		_poser()


func _exit_tree() -> void:
	if _tache >= 0:
		WorkerThreadPool.wait_for_task_completion(_tache)
		_tache = -1


## Roue du corps léger : pneu et jante d'un gris moyen, ce qu'on voit de loin d'une jante ajourée. Rayon 1, axe X.
static func roue_legere() -> ArrayMesh:
	if _roue_legere == null:
		var x := Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3.ZERO)
		var g := GeoVoiture.tour(PackedVector2Array([Vector2(0.64, -0.3), Vector2(0.98, -0.3), Vector2(0.98, 0.3), Vector2(0.64, 0.3)]), 12).transformer(x).colorer(Color(0.012, 0.012, 0.014))
		for s: float in [-1.0, 1.0]:
			g.ajouter(GeoVoiture.tour(PackedVector2Array([Vector2(0.0, s * 0.27), Vector2(0.66, s * 0.3)]), 10).transformer(x).colorer(Color(0.15, 0.156, 0.166)))
		_roue_legere = ArrayMesh.new()
		_roue_legere.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, g.vers_tableaux())
	return _roue_legere


## Roue des deux corps les plus fins : pneu arrondi, jante à cinq branches sur fond sombre, la même des deux côtés. Rayon 1, axe X.
static func roue() -> ArrayMesh:
	if _roue:
		return _roue
	var pneu := Color(0.012, 0.012, 0.014)
	var jante := Color(0.36, 0.375, 0.4)
	var g := GeoVoiture.new()
	var couche := func(x: GeoVoiture) -> GeoVoiture:      # axe Y → axe X
		return x.transformer(Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3.ZERO))
	g.ajouter(couche.call(GeoVoiture.tour(PackedVector2Array([Vector2(0.64, -0.24), Vector2(0.7, -0.31), Vector2(0.93, -0.31), Vector2(1.0, -0.23),
		Vector2(1.0, 0.23), Vector2(0.93, 0.31), Vector2(0.7, 0.31), Vector2(0.64, 0.24)]), 20)).colorer(pneu))
	for s: float in [-1.0, 1.0]:
		g.ajouter(couche.call(GeoVoiture.tour(PackedVector2Array([Vector2(0.58, s * 0.24), Vector2(0.67, s * 0.27)]), 20)).colorer(jante))
		g.ajouter(couche.call(GeoVoiture.tour(PackedVector2Array([Vector2(0.0, s * 0.12), Vector2(0.62, s * 0.12)]), 14)).colorer(Color(0.02, 0.02, 0.022)))
		for k in 5:
			var b := GeoVoiture.nappe(1, 1, func(u: float, v: float) -> Vector3:
				return Vector3(s * lerpf(0.2, 0.25, v), v * 0.6, (u - 0.5) * lerpf(0.26, 0.17, v)), Vector3(s, 0, 0))
			g.ajouter(b.transformer(Transform3D(Basis(Vector3.RIGHT, TAU * k / 5.0), Vector3.ZERO)).colorer(jante))
	_roue = ArrayMesh.new()
	_roue.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, g.vers_tableaux())
	return _roue
