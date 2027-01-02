class_name RegionMontagne
extends RefCounted
## Région Corniche du Mistral (js/45r4 : montagne et côte, au nord-est) : entrée par l'échangeur Montagne (A4 ou RN5) ;
## Route de la Corniche jusqu'à Port-Mistral, Route du Col (glissières, paravalanche) jusqu'au belvédère, relief, sapins,
## chalets, plage, phare et bateaux.
##
## Relief : grille de 10 m, nulle près des routes et des lieux, sommets enneigés à l'ouest. Les hauteurs et les maillages
## sont calculés une fois dans un fil d'arrière-plan qui ne touche à aucun nœud (`_calculer` : données seules), puis
## gardés pour les parties suivantes. Les cases dont les quatre coins dépassent 0,6 m sont solides ; en dessous, voitures
## et piétons suivent le sol (`hauteur`).

const BOITE := Rect2(400.0, -1700.0, 760.0, 710.0)
const RELIEF := Rect2(400.0, -1700.0, 600.0, 710.0)
const PAS := 10.0
const NX := 60
const NZ := 71
const CHALETS: Array[Vector2] = [Vector2(585, -1395), Vector2(620, -1430), Vector2(548, -1470)]
const BELVEDERE := Vector2(470, -1566)
## [x, z, rayon, hauteur]
const SOMMETS: Array = [[470.0, -1450.0, 150.0, 125.0], [520.0, -1250.0, 120.0, 95.0], [490.0, -1610.0, 130.0, 145.0], [630.0, -1110.0, 90.0, 55.0],
	[690.0, -1600.0, 100.0, 80.0], [500.0, -1095.0, 120.0, 80.0], [600.0, -1660.0, 90.0, 90.0]]

## js/45r4 : ZONES (mêmes valeurs).
const ZONES: Array[Dictionary] = [
	{"id": "garage11", "nom": "Garage du Col", "court": "Garage du Col", "type": "garage", "x": 815.0, "z": -1060.0, "w": 24.0, "d": 20.0, "cote": "W", "H": 5.4, "mur": 0xc9c0b0, "toit": 0x4a5a6a, "enseigne": 0x2a6a9a, "texte": 0xffffff, "interieur": true, "np": 2, "sol": 0x70746e, "immo": true, "region": "montagne"},
	{"id": "station_col", "nom": "Station du Col", "court": "Station du Col", "type": "station", "x": 745.0, "z": -1060.0, "w": 14.0, "d": 8.0, "cote": "E", "H": 4.2, "mur": 0xe6e6e0, "toit": 0x3a3f46, "enseigne": 0xd88a20, "texte": 0xffffff, "region": "montagne"},
	{"id": "loge9", "nom": "Villa de la Corniche", "court": "Villa Corniche", "type": "logement", "x": 835.0, "z": -1335.0, "w": 22.0, "d": 16.0, "cote": "W", "H": 7.5, "mur": 0xf4f0e6, "toit": 0x9a5a3a, "enseigne": 0x1c1c22, "texte": 0xe6c46a, "immo": true, "region": "montagne"},
]

static var _routes: Array[Dictionary] = []
static var _relief := {}         ## {H: PackedFloat32Array, maillages: [tableaux de surface]} (données seules)
static var _tache := -1
static var _calcul := {}         ## résultat du fil d'arrière-plan : lu seulement après la fin de la tâche
static var _arret := false


static func routes(r: Reseau) -> void:
	_routes.clear()
	r.noeud("mi_c", 700, -1290)
	r.noeud("mi_p", 930, -1560)
	r.noeud("mi_q", 1000, -1560, "bout")
	r.noeud("mi_b", 470, -1560, "bout")
	_routes.append(r.troncon("MI_Co1", Reseau.id_branche("M", "N"), "mi_c", {"classe": "dep", "nom": "Route de la Corniche",
		"via": [Vector2(780, -1110), Vector2(840, -1170), Vector2(780, -1230)], "arrondi": 70.0}))
	_routes.append(r.troncon("MI_Co2", "mi_c", "mi_p", {"classe": "dep", "nom": "Route de la Corniche",
		"via": [Vector2(740, -1380), Vector2(850, -1430), Vector2(930, -1500)], "arrondi": 60.0}))
	var col := r.troncon("MI_Col", "mi_c", "mi_b", {"classe": "dep", "nom": "Route du Col",
		"via": [Vector2(600, -1340), Vector2(520, -1430), Vector2(500, -1520)], "arrondi": 60.0, "glissieres": true})
	# pas de glissière sous le paravalanche
	var trou := Vector2(float(col.longueur) * 0.42 - 3.0, float(col.longueur) * 0.42 + 59.0)
	# ni au bout, où l'on se gare au belvédère
	var bout := Vector2(float(col.longueur) - 16.0, col.longueur)
	col.trous_glissieres = {1: [trou, bout], -1: [trou, bout]}
	_routes.append(col)
	_routes.append(r.troncon("MI_Q", "mi_p", "mi_q", {"classe": "rue", "nom": "Quai du Mistral"}))


static func enregistrer(regions: Regions) -> void:
	regions.ajouter_region({"id": "montagne", "nom": "Corniche du Mistral", "court": "Corniche", "boite": BOITE, "limite": 80, "couleur": Color("7e8c6a"),
		"eau": Rect2(1010, -1740, 1270, 750), "construire": func(u: Dictionary) -> void: await construire(u, regions)})


## Fin de partie : le calcul du relief ne survit pas à la partie (au plus une rangée de grille).
static func arreter() -> void:
	if _tache >= 0:
		_arret = true
		WorkerThreadPool.wait_for_task_completion(_tache)
		_tache = -1
		_calcul = {}


# ═══════════ Relief ═══════════

static func _hasard(i: float, j: float) -> float:
	var v := sin(i * 127.1 + j * 311.7) * 43758.5453
	return v - floorf(v)


static func _bruit(x: float, z: float) -> float:
	var i := floorf(x)
	var j := floorf(z)
	var fx := x - i
	var fz := z - j
	fx = fx * fx * (3.0 - 2.0 * fx)
	fz = fz * fz * (3.0 - 2.0 * fz)
	return lerpf(lerpf(_hasard(i, j), _hasard(i + 1.0, j), fx), lerpf(_hasard(i, j + 1.0), _hasard(i + 1.0, j + 1.0), fx), fz)


static func _fbm(x: float, z: float) -> float:
	return _bruit(x / 90.0, z / 90.0) * 0.55 + _bruit(x / 40.0 + 7.0, z / 40.0 + 3.0) * 0.3 + _bruit(x / 17.0 + 1.0, z / 17.0 + 9.0) * 0.15


## Segments de route proches du relief : [A, B, demi-largeur] (copie : le fil de calcul ne lit pas le réseau).
static func _segments(r: Reseau) -> Array:
	var l: Array = []
	var zone := RELIEF.grow(90.0)
	for e in r.troncons:
		if not zone.intersects(e.boite):
			continue
		var pts: PackedVector2Array = (e.chemin as Chemin).pts
		for i in pts.size() - 1:
			l.append([pts[i], pts[i + 1], float(e.c.demi)])
	for g in r.giratoires:
		if zone.has_point(Vector2(g.cx, g.cz)) or zone.grow(60.0).has_point(Vector2(g.cx, g.cz)):
			l.append([Vector2(g.cx, g.cz), Vector2(g.cx, g.cz), float(g.ro)])
	return l


## Facteur « constructible » (js/45r4 : plat) : 0 sur les routes, les lieux et les replats habités, 1 ailleurs.
static func _plat(p: Vector2, segments: Array) -> float:
	var d := INF
	for s: Array in segments:
		d = minf(d, p.distance_to(Geometry2D.get_closest_point_to_segment(p, s[0], s[1])) - s[2])
	var k := smoothstep(16.0, 70.0, d)
	for q in ZONES:
		k = minf(k, smoothstep(8.0, 40.0, maxf(absf(p.x - float(q.x)) - float(q.w) * 0.5, absf(p.y - float(q.z)) - float(q.d) * 0.5)))
	for c in CHALETS:
		k = minf(k, smoothstep(14.0, 40.0, p.distance_to(c)))
	k = minf(k, smoothstep(30.0, 60.0, p.distance_to(BELVEDERE)))
	k = minf(k, smoothstep(0.0, 30.0, maxf(860.0 - p.x, maxf(-1665.0 - p.y, p.y + 1535.0))))   # Port-Mistral
	# au bord de la zone, la pente redescend au sol : coupée net, on voyait le ciel à travers la montagne depuis la RN et l'autoroute
	k = minf(k, smoothstep(0.0, 75.0, minf(p.x - RELIEF.position.x, minf(p.y - RELIEF.position.y, RELIEF.end.y - p.y))))
	return minf(k, smoothstep(0.0, 40.0, 975.0 - p.x))                                        # plage


## Fil d'arrière-plan : hauteurs puis maillages, par carreaux de 15 × 24 cases.
static func _calculer(segments: Array) -> void:
	var H := PackedFloat32Array()
	H.resize((NX + 1) * (NZ + 1))
	for i in NX + 1:
		if _arret:
			return
		for j in NZ + 1:
			var p := RELIEF.position + Vector2(i, j) * PAS
			var k := _plat(p, segments)
			var h := 0.0
			if k > 0.0:
				var ouest := pow(clampf((1000.0 - p.x) / 560.0, 0.0, 1.0), 0.9)
				h = 6.0 + 55.0 * _fbm(p.x, p.y) * (0.4 + ouest)
				for s: Array in SOMMETS:
					var d := p.distance_to(Vector2(s[0], s[1])) / float(s[2])
					if d < 1.6:
						h += float(s[3]) * exp(-d * d * 1.6) * (0.7 + 0.5 * _fbm(p.x * 2.0, p.y * 2.0))
				h *= k
			H[i * (NZ + 1) + j] = h
	var maillages: Array = []
	for ci in range(0, NX, 15):
		for cj in range(0, NZ, 24):
			if _arret:
				return
			var t := _carreau(H, ci, mini(ci + 15, NX), cj, mini(cj + 24, NZ))
			if not t.is_empty():
				maillages.append(t)
	_calcul = {"H": H, "maillages": maillages}


static func _h(H: PackedFloat32Array, i: int, j: int) -> float:
	return H[clampi(i, 0, NX) * (NZ + 1) + clampi(j, 0, NZ)]


static func _carreau(H: PackedFloat32Array, i0: int, i1: int, j0: int, j1: int) -> Array:
	var sommets := PackedVector3Array()
	var normales := PackedVector3Array()
	var indices := PackedInt32Array()
	var n := j1 - j0 + 1
	for i in range(i0, i1 + 1):
		for j in range(j0, j1 + 1):
			var p := RELIEF.position + Vector2(i, j) * PAS
			sommets.append(Vector3(p.x, _h(H, i, j) - 0.03, p.y))
			normales.append(Vector3(_h(H, i - 1, j) - _h(H, i + 1, j), 2.0 * PAS, _h(H, i, j - 1) - _h(H, i, j + 1)).normalized())
	for i in range(i0, i1):
		for j in range(j0, j1):
			if maxf(maxf(_h(H, i, j), _h(H, i + 1, j)), maxf(_h(H, i, j + 1), _h(H, i + 1, j + 1))) < 0.05:
				continue   # case plate : le sol du monde suffit
			var a := (i - i0) * n + j - j0
			indices.append_array([a, a + n, a + n + 1, a, a + n + 1, a + 1])
	if indices.is_empty():
		return []
	var t: Array = []
	t.resize(Mesh.ARRAY_MAX)
	t[Mesh.ARRAY_VERTEX] = sommets
	t[Mesh.ARRAY_NORMAL] = normales
	t[Mesh.ARRAY_INDEX] = indices
	return t


## Hauteur du relief (m), interpolée dans la grille ; 0 hors du relief ou avant sa construction.
static func hauteur(x: float, z: float) -> float:
	if _relief.is_empty() or not RELIEF.has_point(Vector2(x, z)):
		return 0.0
	var H: PackedFloat32Array = _relief.H
	var u := (x - RELIEF.position.x) / PAS
	var v := (z - RELIEF.position.y) / PAS
	var i := int(u)
	var j := int(v)
	var fx := u - i
	var fz := v - j
	return lerpf(lerpf(_h(H, i, j), _h(H, i + 1, j), fx), lerpf(_h(H, i, j + 1), _h(H, i + 1, j + 1), fx), fz)


static func _pente(x: float, z: float) -> float:
	return Vector2(hauteur(x + 3.0, z) - hauteur(x - 3.0, z), hauteur(x, z + 3.0) - hauteur(x, z - 3.0)).length() / 6.0


static func _poser_relief(racine: Node3D, dec: DecorRegion, regions: Regions) -> void:
	if _relief.is_empty():
		if _tache < 0:
			_arret = false
			_tache = WorkerThreadPool.add_task(_calculer.bind(_segments(regions.reseau)), false, "Relief de la Corniche")
		while not regions.immediat() and not WorkerThreadPool.is_task_completed(_tache):
			if not await regions.image_suivante():
				return
		WorkerThreadPool.wait_for_task_completion(_tache)
		_tache = -1
		_relief = _calcul
		_calcul = {}
	var mat := ShaderMaterial.new()
	mat.shader = load("res://scripts/regions/relief.gdshader") as Shader
	for t: Array in _relief.maillages:
		var am := ArrayMesh.new()
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, t)
		var mi := MeshInstance3D.new()
		mi.name = "Relief"
		mi.mesh = am
		mi.material_override = mat
		racine.add_child(mi)
		if not await regions.tranche():
			return
	# cases solides, réunies en bandes est-ouest
	var H: PackedFloat32Array = _relief.H
	for j in NZ:
		var debut := -1
		for i in NX + 1:
			var solide := i < NX and minf(minf(_h(H, i, j), _h(H, i + 1, j)), minf(_h(H, i, j + 1), _h(H, i + 1, j + 1))) > 0.6
			if solide and debut < 0:
				debut = i
			if not solide and debut >= 0:
				var l := (i - debut) * PAS
				dec.collision(Vector3(RELIEF.position.x + debut * PAS + l * 0.5, 3.0, RELIEF.position.y + (j + 0.5) * PAS), Vector3(l, 8.0, PAS))
				debut = -1
		if not await regions.tranche():
			return


# ═══════════ Construction ═══════════

static func construire(u: Dictionary, regions: Regions) -> void:
	var racine: Node3D = u.racine
	var rng := RandomNumberGenerator.new()
	rng.seed = 7004
	var m := RouteMaillage.new()
	var dec := DecorRegion.new(racine, 7004)
	dec.feuillus = [Arbres.Essence.BOULEAU, Arbres.Essence.CHENE]
	dec.portee_fixe = 620.0
	dec.portee_arbres = 560.0
	for e in _routes:
		var s := 0.0
		while s < float(e.longueur):
			m.surface(e, s, minf(s + 72.0, e.longueur))
			s += 72.0
			if not await regions.tranche():
				return
	m.placette(regions.reseau.noeuds["mi_c"])
	# plage et belvédère
	m.dalle(Rect2(994, -1700, 15.4, 134), 0.014, Color(0.72, 0.62, 0.38, 0.0))
	m.dalle(Rect2(994, -1553, 15.4, 563), 0.014, Color(0.72, 0.62, 0.38, 0.0))
	m.dalle(Rect2(457, -1575, 26, 18), 0.03, Color(0.15, 0.15, 0.155, 1.0))
	await _cote(racine, m, dec, rng, regions)
	if Regions.ferme():
		return
	await _poser_relief(racine, dec, regions)
	if Regions.ferme():
		return
	await _sapins(dec, rng, regions)
	if Regions.ferme():
		return
	await _pied_des_falaises(m, dec, regions)
	if Regions.ferme():
		return
	_murets(m)
	_paravalanche(m)
	var pierre := Color("b8aa90")
	m.poutre(Vector2(456, -1576), Vector2(484, -1576), 0.0, 1.0, 0.5, pierre)
	m._collision(Vector2(456, -1576), Vector2(484, -1576), 1.0, 0.5)
	if not await regions.tranche():
		return
	for c in CHALETS:
		_chalet(dec, c)
		if not await regions.tranche():
			return
	await _port_mistral(dec, rng, regions)
	if Regions.ferme():
		return
	# bancs de la promenade, tournés vers la mer ; hameau du col : auberge, location de skis
	for z: float in [-1650.0, -1630.0, -1606.0, -1584.0, -1538.0]:
		dec.trottoir(0.0).banc(Vector2(1005.0, z), PI * 0.5)
	for z: float in [-1662.0, -1640.0, -1618.0, -1595.0, -1572.0, -1530.0, -1508.0]:
		dec.arbre(1001.5, z, 0.95, false, true, Arbres.Essence.PIN)
	for z: float in [-1668.0, -1626.0, -1602.0, -1578.0]:
		dec.arbre(990.0, z, 0.9, false, true, Arbres.Essence.CYPRES)
	for e in _routes:
		if String(e.nom).contains("Corniche"):
			var ch: Chemin = e.chemin
			var s := ch.projeter(Vector2(780, -1060))
			if absf(float(s.o)) < 60.0:
				# côté montagne seulement : un muret longe la route côté mer
				await dec.rangee(e, float(s.s) - 90.0, float(s.s) + 90.0, -1.0, "montagne", "montagne",
					{"nombre": 3, "parvis": 5.0, "style": Batiments.PIERRE, "teintes": [0xe0d2b8, 0xcbbda4], "teinte_toit": Color(0.42, 0.36, 0.32), "etages": 0})
				if Regions.ferme():
					return
				dec.mobilier_rue(e, float(s.s) + 14.0, -1.0, "abribus", float(e.c.demi) + 2.6, 0.0)
				break
	await dec.lieux("montagne", regions, {"style": Batiments.PIERRE, "toit": "pans"})
	if Regions.ferme():
		return
	for e in _routes:
		if e.classe == "dep":
			var s := 0.0
			while s < float(e.longueur):
				await AbordsRoute.border(e, s, minf(s + 260.0, e.longueur), m, dec, racine, regions)
				if Regions.ferme():
					return
				s += 260.0
	for q in Monde.zones():
		if q.region == "montagne" and q.type == "garage":
			m.cour_de_garage(q, regions.reseau, Cachant.volumes_de(racine), dec.pieds())
		elif q.region == "montagne" and q.type == "station":
			m.piste_de_station(q, regions.reseau, Cachant.volumes_de(racine), dec.pieds())
	var quai := BordsHabites.quai_du_mistral(m, racine)
	if not await regions.tranche():
		return
	m.terminer(racine, Regions.VUE)
	if not await regions.tranche():
		return
	await dec.terminer()
	if Regions.ferme():
		return
	await quai.terminer()


static func _route_proche(regions: Regions, x: float, z: float, m: float) -> bool:
	return not regions.reseau.plus_proche(x, z, m).is_empty()


## Sapins sur les flancs (posés sur le relief), puis isolés sur les replats (solides).
static func _sapins(dec: DecorRegion, rng: RandomNumberGenerator, regions: Regions) -> void:
	var poses := 0
	for i in 2600:
		if poses >= 900:
			break
		var x := RELIEF.position.x + rng.randf() * RELIEF.size.x
		var z := RELIEF.position.y + rng.randf() * RELIEF.size.y
		var h := hauteur(x, z)
		if h < 0.8 or h > 85.0 or _pente(x, z) > 1.1:
			continue
		dec.sapin(x, h - 0.4, z, 0.9 + rng.randf() * 0.8, false)
		poses += 1
		if i % 8 == 0:
			if not await regions.tranche():
				return
	for i in 160:
		var x := 420.0 + rng.randf() * 560.0
		var z := -1690.0 + rng.randf() * 690.0
		var s := 0.9 + rng.randf() * 0.6
		if i % 8 == 0:
			if not await regions.tranche():
				return
		if hauteur(x, z) > 0.01 or _route_proche(regions, x, z, 6.0) or Monde.lieu_de_region_proche("montagne", x, z, 10.0) or x > 975.0 \
				or (x > 860.0 and z < -1535.0) or Vector2(x, z).distance_to(BELVEDERE) < 22.0 or Monde.gene_un_acces("montagne", Rect2(x - 2, z - 2, 4, 4)):
			continue
		var pres_chalet := false
		for c in CHALETS:
			pres_chalet = pres_chalet or c.distance_to(Vector2(x, z)) < 12.0
		if not pres_chalet:
			dec.sapin(x, 0.0, z, s, true)


## Là où le pré touche la pente : blocs tombés, jeunes sapins ; et la clôture du pré des chalets.
static func _pied_des_falaises(m: RouteMaillage, dec: DecorRegion, regions: Regions) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7005
	var libre := func(p: Vector2, marge: float) -> bool:
		return hauteur(p.x, p.y) < 0.05 and not _route_proche(regions, p.x, p.y, marge) and not Monde.lieu_de_region_proche("montagne", p.x, p.y, 12.0) \
				and p.x < 970.0 and not (p.x > 850.0 and p.y < -1530.0) and p.distance_to(BELVEDERE) > 24.0 \
				and not CHALETS.any(func(c: Vector2) -> bool: return c.distance_to(p) < 15.0) and not Monde.gene_un_acces("montagne", Rect2(p - Vector2(3, 3), Vector2(6, 6)))
	var x := RELIEF.position.x + 16.0
	while x < 970.0:
		var z := RELIEF.position.y + 16.0
		while z < RELIEF.end.y - 16.0:
			var p := Vector2(x + rng.randf_range(-5.0, 5.0), z + rng.randf_range(-5.0, 5.0))
			z += 12.0
			if not await regions.tranche():
				return
			var pente := 0.0
			for i in 8:
				var q := p + Vector2.from_angle(TAU * i / 8.0) * 16.0
				pente = maxf(pente, hauteur(q.x, q.y))
			var hasard := rng.randf()
			var sol := hauteur(p.x, p.y)
			if sol > 0.6 and sol < 60.0:          # sur la pente : des blocs et des genévriers bas
				if hasard < 0.3 and _pente(p.x, p.y) < 0.9:
					for i in rng.randi_range(1, 4):
						var q := p + Vector2(rng.randfn(0.0, 2.0), rng.randfn(0.0, 2.0))
						var t := rng.randf_range(0.4, 1.5)
						if hasard < 0.14:
							dec._planter(Arbres.Essence.BUISSON, Vector3(q.x, hauteur(q.x, q.y) - 0.15, q.y), Vector3(t, t * 0.6, t))
						else:
							dec.rocher(Vector3(q.x, hauteur(q.x, q.y) + t * 0.12, q.y), Vector3(t * 1.3, t * 0.8, t))
				continue
			if pente < 1.2 or hasard > 0.7 or not libre.call(p, 8.0):
				continue
			if hasard < 0.3:
				dec.sapin(p.x, 0.0, p.y, rng.randf_range(0.55, 1.25), true)
				continue
			for i in rng.randi_range(2, 5):
				var q := p + Vector2(rng.randfn(0.0, 2.2), rng.randfn(0.0, 2.2))
				if not libre.call(q, 5.0):
					continue
				var t := rng.randf_range(0.35, 1.0) * (1.9 if i == 0 else 1.0)
				dec.rocher(Vector3(q.x, t * 0.25, q.y), Vector3(t * 1.3, t * 0.85, t))
				if t > 0.8:
					dec.collision(Vector3(q.x, t * 0.4, q.y), Vector3(t * 1.5, t, t * 1.5))
		x += 12.0
		if not await regions.tranche():
			return
	# clôtures de bois entre les prés du bord de route et la pente, par longueurs
	for e in _routes:
		if e.classe != "dep":
			continue
		var ch: Chemin = e.chemin
		for cote: float in [-1.0, 1.0]:
			var s := 20.0
			while s < float(e.longueur) - 60.0:
				var fin := minf(s + rng.randf_range(50.0, 110.0), float(e.longueur) - 20.0)
				var ecart := float(e.c.demi) + rng.randf_range(10.0, 14.0)
				if rng.randf() < 0.6:
					var avant := Vector2.INF
					while s < fin:
						var p := ch.pos(s, cote * ecart)
						var h := hauteur(p.x, p.y)
						var ok: bool = h < 5.0 and p.x < 970.0 and not _route_proche(regions, p.x, p.y, 7.0) and not Monde.lieu_de_region_proche("montagne", p.x, p.y, 14.0) \
								and not (p.x > 850.0 and p.y < -1530.0) and not CHALETS.any(func(c: Vector2) -> bool: return c.distance_to(p) < 14.0)
						if ok:
							m.poutre(p - Vector2(0.065, 0), p + Vector2(0.065, 0), h - 0.3, h + 1.2, 0.13, Campagne.BOIS)
							if avant != Vector2.INF:
								var h0 := hauteur(avant.x, avant.y)
								for y: float in [0.5, 0.95]:
									m._poutre_penchee(m.st_beton, avant, p, h0 + y, h + y, 0.13, 0.05, Campagne.BOIS.srgb_to_linear())
								if maxf(h, h0) < 1.5:
									m._collision(avant, p, 1.3, 0.3)
						avant = p if ok else Vector2.INF
						s += 4.0
				s = fin + rng.randf_range(15.0, 50.0)
				if not await regions.tranche():
					return


## Murets de pierre côté mer, là où la corniche va du nord au sud.
static func _murets(m: RouteMaillage) -> void:
	for e in _routes.slice(0, 2):
		var ch: Chemin = e.chemin
		var fin := float(e.longueur) - float(e.coupe_b) - 4.0
		var debut := NAN
		var cote_prec := 0.0
		var s: float = float(e.coupe_a) + 4.0
		while s <= fin + 4.0:
			var t := ch.tangente(minf(s, fin))
			var cote := 0.0 if absf(t.y) <= 0.45 or s > fin else (1.0 if t.y < 0.0 else -1.0)
			if cote != 0.0 and Monde.entree_de_garage(ch.pos(minf(s, fin), cote * (float(e.c.demi) + 0.6))):
				cote = 0.0          # le muret s'ouvre devant le Garage du Col
			if cote != cote_prec:
				if cote_prec != 0.0 and minf(s, fin) - debut > 6.0:
					m.muret(ch, cote_prec * (float(e.c.demi) + 0.6), 0.8, 0.5, debut, minf(s, fin), Color("c8bca0").srgb_to_linear())
				debut = s
				cote_prec = cote
			s += 4.0


## Paravalanche de la Route du Col : mur côté montagne, piliers côté vallée, toit de béton à 6 m.
static func _paravalanche(m: RouteMaillage) -> void:
	var e := _routes[2]
	var ch: Chemin = e.chemin
	var s0 := float(e.longueur) * 0.42
	var s1 := s0 + 56.0
	var hw := float(e.c.demi)
	var a := ch.pos((s0 + s1) * 0.5, 40.0)
	var b := ch.pos((s0 + s1) * 0.5, -40.0)
	var amont := 1.0 if hauteur(a.x, a.y) >= hauteur(b.x, b.y) else -1.0
	var beton := Color("bab4a6")
	m.muret(ch, amont * (hw + 0.9), 6.4, 0.8, s0, s1, beton.srgb_to_linear())
	var s := s0
	while s <= s1 + 0.1:
		var p := ch.pos(s, -amont * (hw + 0.9))
		m.poteau(p, 6.1, 0.7, beton)
		m._collision(p - Vector2(0, 0.35), p + Vector2(0, 0.35), 6.0, 0.7)
		s += 7.0
	s = s0
	while s < s1:
		var fin := minf(s1, s + 4.0)
		m.poutre(ch.pos(s - 0.1, 0.0), ch.pos(fin + 0.1, 0.0), 6.1, 6.7, 2.0 * hw + 3.6, beton.darkened(0.08))
		s += 4.0


static func _chalet(dec: DecorRegion, p: Vector2) -> void:
	dec.batiments.batiment({"x": p.x, "z": p.y, "w": 10.0, "d": 8.0, "H": 6.4, "devant": "E", "style": Batiments.PIERRE, "teinte": Color(0.86, 0.8, 0.7),
		"toit": "pans", "teinte_toit": Color(0.42, 0.36, 0.32), "rh": 3.2, "couleur_porte": Color("6a3a22")})
	dec.collision(Vector3(p.x, 3, p.y), Vector3(10, 6, 8))
	# galerie de bois à l'étage, tas de bûches
	var bois := Color("7a5a3a")
	dec.uni(Vector3(p.x + 5.7, 3.1, p.y), Vector3(1.4, 0.14, 8.4), bois)
	for k in 9:
		dec.uni(Vector3(p.x + 6.35, 3.6, p.y - 4.1 + k * 1.025), Vector3(0.08, 1.0, 0.08), bois)
	dec.uni(Vector3(p.x + 6.35, 4.1, p.y), Vector3(0.1, 0.1, 8.4), bois)
	dec.uni(Vector3(p.x - 1.0, 0.6, p.y + 4.5), Vector3(3.4, 1.2, 0.8), bois.darkened(0.2))


static func _port_mistral(dec: DecorRegion, rng: RandomNumberGenerator, regions: Regions) -> void:
	var teintes: Array[int] = [0xf0b890, 0xe8d070, 0x90c0e0, 0xe89090, 0xa8d8a0, 0xf4e8d0]
	for i in 14:
		var x := 880.0 + (i % 4) * 30.0 + rng.randf() * 6.0
		var z := -1640.0 + (i / 4) * 24.0 + rng.randf() * 5.0
		var w := 11.0 + rng.randf() * 3.0
		var d := 9.0 + rng.randf() * 2.0
		if _route_proche(regions, x, z, 8.0) or x + w * 0.5 > 992.0:
			continue
		if i % 4 == 3:
			# premier rang, face à la mer : restaurants et boutiques de la promenade
			dec.commerce({"x": x, "z": z, "w": w, "d": d, "H": 7.6, "devant": "E", "style": Batiments.ENDUIT, "teinte": Monde.couleur(teintes[i % 6]),
				"toit": "pans", "teinte_toit": Color(0.78, 0.42, 0.3)}, "corniche", 5.0)
			if not await regions.tranche():
				return
			continue
		dec.batiments.batiment({"x": x, "z": z, "w": w, "d": d, "H": 6.6, "devant": "E", "style": Batiments.ENDUIT, "teinte": Monde.couleur(teintes[i % 6]),
			"toit": "pans", "teinte_toit": Color(0.78, 0.42, 0.3), "couleur_porte": Color("2a5a9a")})
		dec.collision(Vector3(x, 3, z), Vector3(w, 6, d))
		if not await regions.tranche():
			return


## Mer, muret de la promenade, jetée, phare, bateaux, enrochements au sud.
static func _cote(_racine: Node3D, m: RouteMaillage, dec: DecorRegion, rng: RandomNumberGenerator, regions: Regions) -> void:
	var pierre := Color("d8ccb0")
	for z: Vector2 in [Vector2(-1740, -1561), Vector2(-1551, -990)]:
		m.poutre(Vector2(1009.6, z.x), Vector2(1009.6, z.y), 0.0, 0.8, 0.8, pierre)
		m.poutre(Vector2(1009.6, z.x), Vector2(1009.6, z.y), 0.8, 0.9, 0.95, pierre.darkened(0.1))
		dec.collision(Vector3(1009.6, 1, (z.x + z.y) * 0.5), Vector3(0.8, 2, z.y - z.x))
	# jetée
	dec.uni(Vector3(1041, 0.45, -1556), Vector3(64, 0.9, 8), Color("b4b2aa"))
	dec.collision(Vector3(1041, 1, -1556), Vector3(63, 2, 10))
	for k in 6:
		dec.uni(Vector3(1014.0 + k * 11.0, 1.15, -1552.6), Vector3(0.4, 0.5, 0.4), Color(0.18, 0.19, 0.2))
	var blanc := Outils3D.materiau(Color("f0f0ea"), 0.7)
	var rouge := Outils3D.materiau(Color("c02a2a"), 0.6)
	var sombre := Outils3D.materiau(Color("3a3f46"), 0.4, 0.4)
	dec.uni(Vector3(1085, 0.5, -1640), Vector3(12, 1.4, 12), Color("b4b2aa"))
	for i in 4:
		var c := Outils3D.cylindre(dec.fixe, 3.2 - i * 0.25, 6.0, Vector3(1085, 4.0 + i * 6.0, -1640), rouge if i % 2 else blanc, 24)
		(c.mesh as CylinderMesh).top_radius = 2.95 - i * 0.25
	Outils3D.cylindre(dec.fixe, 2.9, 0.4, Vector3(1085, 25.2, -1640), sombre, 24)
	Outils3D.cylindre(dec.fixe, 1.5, 3.0, Vector3(1085, 26.9, -1640), Outils3D.materiau(Color(1.0, 0.95, 0.75), 0.3, 0.0, 2.0), 16)
	var toit := Outils3D.cylindre(dec.fixe, 2.2, 1.8, Vector3(1085, 29.3, -1640), rouge, 20)
	(toit.mesh as CylinderMesh).top_radius = 0.1
	if not await regions.tranche():
		return
	for i in 6:
		var x := 1090.0 + (i % 2) * 20.0
		var z := -1598.0 + i * 12.0
		var coque := Monde.couleur([0xf0f0ea, 0x2a5a9a, 0xc02a2a][i % 3])
		m.poutre(Vector2(x, z - 4.0), Vector2(x, z + 4.0), 0.0, 1.1, 3.2, coque)
		m.poutre(Vector2(x, z + 4.0), Vector2(x, z + 5.6), 0.15, 1.2, 1.8, coque)
		m.poutre(Vector2(x, z - 4.05), Vector2(x, z + 4.0), 1.1, 1.22, 3.3, Color("7a5a3a"))
		m.poutre(Vector2(x, z - 2.6), Vector2(x, z - 0.4), 1.2, 2.7, 1.9, Color("f0f0ea"))
		m.poutre(Vector2(x, z + 0.9), Vector2(x, z + 1.1), 1.2, 7.5, 0.18, Color("dcdcd4"))
	var rochers: Array = []
	var x := 1012.0
	while x < 1498.0:
		var s := Vector3(1.5 + rng.randf() * 0.7, 0.9 + rng.randf() * 0.6, 1.4 + rng.randf() * 0.6)
		var gris: Color = [Color("8a8680"), Color("6e6a64"), Color("9a958c")][rng.randi() % 3]
		rochers.append([Transform3D(Basis(Vector3.UP, rng.randf() * 3.0).scaled(s), Vector3(x, 0.3, -990.0 + (rng.randf() - 0.5) * 1.4)), gris])
		x += 2.4
	# la côte continue vers l'est jusqu'au bout du monde
	dec.uni(Vector3(1890, 0.5, -990), Vector3(784, 1.0, 1.6), Color("8a8680"))
	dec.collision(Vector3(1645, 1, -990), Vector3(1270, 2, 2.4))
	await dec.par_carres(null, rochers, dec.mat_feuillage(), 500.0, false)
