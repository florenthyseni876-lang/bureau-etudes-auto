class_name TraficRegions
extends Node3D
## Voitures sur l'autoroute, les nationales et les rues des régions (js/53 hors de la ville). Circulation garde le
## centre-ville ; aux quatre portes, les deux modules se passent les voitures (Circulation.vers_regions, accueillir) :
## même modèle, même couleur, même vitesse. Rien n'apparaît ni ne disparaît à vue à moins de A_VUE mètres.
##
## Chaque voiture suit les files de VoiesRegions et leurs raccords : elle ralentit avant un virage ou un giratoire, cède
## le passage aux voitures déjà engagées, garde ses distances derrière tout ce qui se trouve sur sa trajectoire (autre
## voiture, voiture du joueur, joueur à pied) et repart. Un choc avec le joueur passe par CorpsVoitureVille : impulsion
## entre les deux masses, comme en ville.
##
## Autoroute : camions (PoidsLourds) sur la file de droite, à 88 km/h ; les voitures les doublent par la gauche puis se
## rabattent. Un changement de file demande de la place devant et derrière, et davantage encore si c'est le joueur.
##
## Coût : rien n'est simulé à plus de LOIN mètres ; chaque voiture réfléchit une fois toutes les 4 images ; tout est
## dessiné en MultiMesh (un par modèle et un pour les roues).
##
## API (tests) : etape(dt), voitures (lecture), imposer(n), poser(voie, s, v), vider(), stats().

class CorpsTrafic extends CorpsVoitureVille:
	var trafic: TraficRegions
	var remorque := false

	func choc_voiture(p: PhysiqueVoiture, n: Vector3, contact: Vector3, centre: Vector3) -> float:
		return trafic.choc_joueur(indice, p, n, contact, centre, remorque)


const Y_ROUTE := 0.035          ## m : les roues posées sur l'enrobé des régions
const MAX := 36                 ## 28 voulues au plus, et de la place pour celles qui sortent de la ville
const A_VUE := Circulation.A_VUE
const PAR_QUALITE: Array[int] = [7, 13, 20, 28]
const PRES := 130.0             ## on n'apparaît pas plus près de la caméra
const LOIN := 330.0             ## au-delà, la voiture est retirée
const MODELES: Array[String] = ["clio4", "p308", "golf7", "p3008", "bmw320d", "passat8sw"]
const FREIN := 3.2              ## freinage confortable (m/s²)
const ACCEL := 2.2
const PATIENCE := 12.0          ## attente à l'entrée d'un giratoire avant qu'on nous laisse passer (s)
const PART_LOURDS := 0.22       ## des véhicules qui apparaissent sur l'autoroute
const CADENCE_FILE := 0.05      ## changement de file : mètres de côté par mètre parcouru

var jeu: Jeu
var circulation: Circulation     ## échange avec la police : supplement (lu), supplement_regions (rempli)
var voitures: Array[Dictionary] = []
var _voies: Array = []          ## VoiesRegions.liste() ; longueurs cumulées dans _cum
var _cum: Array[PackedFloat32Array] = []
var _coupes := {}               ## Vector2i (deux raccords) → se coupent-ils ?
var _rencontres := {}           ## Vector2i (voie, raccord) → abscisse de rencontre sur l'anneau
var _departs := {}              ## Vector2i (cases de 100 m) → [[voie, s, point]…]
var _corps: Array[CorpsTrafic] = []
var _modeles: Array[Dictionary] = []
var _mm: Array[MultiMesh] = []
var _noeuds_caisses: Array[Node] = []
var _camera := Vector2.ZERO
var _regard := Vector2.DOWN      ## direction horizontale de la caméra
## Comme CorpsVille.NOMBRES, pour le trafic des régions (les voitures garées ont les leurs : GareesRegions).
const NOMBRES := [[[0, 0.0], [0, 0.0], [0, 0.0]], [[0, 0.0], [1, 14.0], [6, 45.0]], [[1, 12.0], [3, 32.0], [16, 140.0]], [[2, 14.0], [5, 40.0], [24, 175.0]]]
## Camions (tracteur et remorque comptent chacun pour un) : fins, puis légers jusqu'au bout de la vue. En Basse, les caisses simples.
const NOMBRES_LOURDS := [[[0, 0.0], [0, 0.0], [0, 0.0]], [[0, 0.0], [0, 0.0], [12, 200.0]], [[2, 35.0], [0, 0.0], [24, 400.0]], [[4, 50.0], [0, 0.0], [32, 400.0]]]
const TOILES := ["2b4f86", "8a2f2b", "c9ccc8", "3d6b4a", "b9862e", "5a5f66"]      ## bâches
var qualite := -1                ## ≥ 0 : imposée (essais, captures) ; sinon celle des réglages
var vrais: LotsVrais             ## vrais modèles des voitures proches, phares et halos
var lourds: LotsVrais
var ombres: OmbresVille
var _roues: MultiMesh
var _materiau: ShaderMaterial
var _klaxon: KlaxonVille
var _rng := RandomNumberGenerator.new()
var _publies: Array[Dictionary] = []
var _legers := 0                ## _modeles : les voitures d'abord, puis les poids lourds
var _file_gauche := {}          ## voie d'autoroute de droite → sa voisine de gauche, et l'inverse
var _file_droite := {}
var _mm_remorques: MultiMesh
var _nb_remorques := 0
var _corps_remorques := {}      ## indice de la voiture → corps (créé au besoin)
var _portes := {}               ## indice de voie → {o, dir, sortie (la voie quitte la ville), point}
var _impose := -1
var _image := 0
var _minuterie := 0.0
var _temps := 0.0
var _dernier_choc := -9.0
var _joueur := Vector2.INF      ## voiture ou piéton du joueur
var _joueur_v := 0.0
var depassements := 0           ## depuis le début de la partie
var cout_ms := 0.0              ## moyenne glissante du temps de calcul par image


func _ready() -> void:
	name = "TraficRegions"
	_rng.seed = 5311
	_voies = VoiesRegions.liste()
	for i in _voies.size():
		var pts: PackedVector2Array = _voies[i].pts
		var cum := PackedFloat32Array([0.0])
		for k in range(1, pts.size()):
			cum.append(cum[k - 1] + pts[k].distance_to(pts[k - 1]))
		_cum.append(cum)
		if _voies[i].genre == "rue":
			var s := 6.0
			while s < cum[cum.size() - 1] - 12.0:
				var p: Vector2 = _au(i, s)[0]
				var cle := Vector2i(floori(p.x / 100.0), floori(p.y / 100.0))
				if not _departs.has(cle):
					_departs[cle] = []
				_departs[cle].append([i, s, p])
				s += 25.0
	_trouver_portes()
	_trouver_files()
	for f: Dictionary in Catalogues.voitures():
		if str(f.id) in MODELES:
			_modeles.append(CarrosseriesVille.gabarit(f))
	_ajouter_lourds()
	_rendu()
	for i in MAX:
		voitures.append({"i": i, "on": false})
		_publies.append({})
		var c := CorpsTrafic.new()
		c.name = "Trafic%d" % i
		c.trafic = self
		c.indice = i
		add_child(c)
		_corps.append(c)
	_klaxon = KlaxonVille.new()
	add_child(_klaxon)


func _rendu() -> void:
	_materiau = ShaderMaterial.new()
	_materiau.shader = preload("res://scripts/circulation/voiture_ville.gdshader")
	_caisses()
	_roues = MultiMesh.new()
	_roues.transform_format = MultiMesh.TRANSFORM_3D
	_roues.mesh = CarrosseriesVille.roue()
	var mr := StandardMaterial3D.new()
	mr.vertex_color_use_as_albedo = true
	mr.roughness = 0.7
	mr.cull_mode = BaseMaterial3D.CULL_DISABLED
	_instance(_roues, mr, MAX * 8)
	vrais = LotsVrais.new(self, _materiau, mr)
	lourds = LotsVrais.new(self, _materiau, mr, true, true)
	ombres = OmbresVille.new(self, MAX * 2)
	_mm_remorques = MultiMesh.new()
	_mm_remorques.transform_format = MultiMesh.TRANSFORM_3D
	_mm_remorques.use_custom_data = true
	_mm_remorques.mesh = PoidsLourds.maillage("remorque")
	_instance(_mm_remorques, _materiau, MAX)


## Un MultiMesh par modèle.
func _caisses() -> void:
	for n in _noeuds_caisses:
		n.queue_free()
	_noeuds_caisses.clear()
	_mm.clear()
	for g in _modeles:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.mesh = PoidsLourds.maillage(g.id) if g.body == "camion" else CarrosseriesVille.maillage(g)
		_mm.append(mm)
		_noeuds_caisses.append(_instance(mm, _materiau, MAX))


func _instance(mm: MultiMesh, mat: Material, n: int) -> MultiMeshInstance3D:
	mm.instance_count = n
	mm.visible_instance_count = 0
	var mi := MultiMeshInstance3D.new()
	mi.layers = Carrosserie.COUCHE_VOITURES
	mi.multimesh = mm
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.custom_aabb = AABB(Vector3(-20000, -10, -20000), Vector3(40000, 40, 40000))
	add_child(mi)
	return mi


func _ajouter_lourds() -> void:
	_legers = _modeles.size()
	_modeles.append_array(PoidsLourds.gabarits())


# ═══════════ Files de l'autoroute ═══════════

func _trouver_files() -> void:
	for i in _voies.size():
		if _voies[i].cls != "autoroute" or _voies[i].genre != "rue":
			continue
		for k in _voies.size():
			if k == i or _voies[k].troncon != _voies[i].troncon or _voies[k].genre != "rue":
				continue
			var q := _au(i, 0.0)
			var d := (_voies[k].pts[0] as Vector2) - (q[0] as Vector2)
			if d.length() < 5.0:   # même sens : les deux files partent côte à côte
				if d.dot(Vector2(-q[1].y, q[1].x)) > 0.0:
					_file_droite[i] = k
				else:
					_file_gauche[i] = k


## Abscisse du même endroit sur la file voisine (mêmes stations).
func _en_face(voie: int, s: float, autre: int) -> float:
	var a := _cum[voie]
	var b := _cum[autre]
	var k := clampi(a.bsearch(s) - 1, 0, a.size() - 2)
	return lerpf(b[k], b[k + 1], clampf((s - a[k]) / maxf(a[k + 1] - a[k], 1e-4), 0.0, 1.0))


## Abscisse du point p sur la voie, et écart à son axe (+ à droite) : [s, écart].
func _projeter(voie: int, p: Vector2) -> Array:
	var pts: PackedVector2Array = _voies[voie].pts
	var d_min := INF
	var r := [0.0, INF]
	for k in pts.size() - 1:
		var q := Geometry2D.get_closest_point_to_segment(p, pts[k], pts[k + 1])
		var d := q.distance_squared_to(p)
		if d < d_min:
			d_min = d
			var t := (pts[k + 1] - pts[k]).normalized()
			r = [_cum[voie][k] + q.distance_to(pts[k]), (p - q).dot(Vector2(-t.y, t.x))]
	return r


## La file `vers` est-elle libre à notre hauteur ? `souhait` : vitesse que l'on veut y tenir.
func _file_libre(c: Dictionary, vers: int, souhait: float) -> bool:
	var s := _en_face(c.voie, c.s, vers)
	var v: float = c.v
	for o in voitures:
		if not o.on or o.i == c.i or (o.voie != vers and (absf(o.decal) < 1.0 or o.voie != c.voie)):
			continue
		var ds := float(o.s) - s
		# derrière : la vitesse qu'elle va atteindre, si elle accélère
		if not _place(ds, maxf(o.v, o.cible) if ds < 0.0 else float(o.v), c, float(o.L) * 0.5, float(o.queue), v, souhait, false):
			return false
	var autres: Array = []
	for w in jeu.voitures:
		var ph := w.physique
		autres.append([Vector2(w.global_position.x, w.global_position.z), Vector2(sin(ph.ry), cos(ph.ry)) * ph.u, w == jeu.voiture_conduite])
	if circulation:
		for o: Dictionary in circulation.supplement:
			autres.append([Vector2(o.x, o.z), Vector2(sin(o.ry), cos(o.ry)) * float(o.v), false])
	if jeu.mode != "volant":
		autres.append([_joueur, Vector2.ZERO, true])
	for a: Array in autres:
		if (a[0] as Vector2).distance_to(Vector2(c.x, c.z)) > 260.0:
			continue
		var q := _projeter(vers, a[0])
		# le joueur compte même s'il est à cheval sur deux files
		if absf(q[1]) > (3.2 if a[2] else 2.4):
			continue
		var t: Vector2 = _au(vers, q[0])[1]
		if not _place(float(q[0]) - s, (a[1] as Vector2).dot(t), c, 2.4, 0.0, v, souhait, a[2]):
			return false
	return true


func _place(ds: float, vo: float, c: Dictionary, demi: float, queue: float, v: float, souhait: float, joueur: bool) -> bool:
	if ds >= 0.0:
		# devant : on ne se rabat pas derrière plus lent que soi
		return ds - demi - queue - float(c.L) * 0.5 > 9.0 + maxf(0.0, souhait - vo) * (6.0 if souhait - vo > 1.5 else 2.0)
	var ecart := -ds - demi - maxf(float(c.L) * 0.5, float(c.queue))
	return ecart > (18.0 + maxf(0.0, vo - v) * 7.0 if joueur else 11.0 + maxf(0.0, vo - v) * 5.0)


## Doubler un véhicule plus lent, ou se rabattre : `cible` est la vitesse souhaitée.
func _changer_de_file(c: Dictionary, cible: float) -> void:
	if c.modele.body == "camion" or _temps - float(c.change) < 4.0 or absf(c.decal) > 0.3 or c.v < 14.0:
		return
	var voie: int = c.voie
	# ni à la sortie d'un giratoire, ni à l'approche du suivant
	if float(c.s) < 40.0 or _longueur(voie) - float(c.s) < 200.0:
		return
	var vers := -1
	if _file_gauche.has(voie):
		if _longueur(voie) - float(c.s) > 300.0 and c.obstacle < 25.0 + float(c.v) * 2.6 and c.obstacle > 7.0:
			vers = _file_gauche[voie]
	elif _file_droite.has(voie):
		vers = _file_droite[voie]
	if vers < 0 or not _file_libre(c, vers, cible):
		return
	var ici := Vector2(c.x, c.z)
	c.s = _en_face(voie, c.s, vers)
	c.voie = vers
	c.suite = -1
	c.engage = false
	c.change = _temps
	var q := _au(vers, c.s)
	c.decal = (ici - (q[0] as Vector2)).dot(Vector2(-q[1].y, q[1].x))
	depassements += 1 if _file_droite.has(vers) else 0


## Pendant un changement de file : le joueur est-il là où l'on va ?
func _joueur_a_cote(c: Dictionary) -> bool:
	var t := Vector2(sin(c.ry), cos(c.ry))
	var d := _joueur - Vector2(c.x, c.z)
	var lat := d.dot(Vector2(-t.y, t.x))
	return absf(d.dot(t)) < float(c.L) * 0.5 + 5.0 and absf(lat) < 3.9 and signf(lat) != signf(c.decal)


# ═══════════ Portes de la ville ═══════════

func _trouver_portes() -> void:
	for i in _voies.size():
		var pts: PackedVector2Array = _voies[i].pts
		for bout: int in [0, pts.size() - 1]:
			var p := pts[bout]
			var o := 0 if absf(p.y) < 6.0 else 1
			var le_long := p.x if o == 0 else p.y
			if absf(absf(le_long) - Circulation.PORTE) < 3.0 and minf(absf(p.x), absf(p.y)) < 6.0 and _voies[i].genre == "rue":
				var dehors := bout == 0
				_portes[i] = {"o": o, "dir": int(signf(le_long)) * (1 if dehors else -1), "sortie": dehors, "point": p}


## La ville roule avec sa propre flotte : on prend la même, pour que les voitures gardent leur modèle en passant la porte.
func _brancher_ville(c: Circulation) -> void:
	circulation = c
	c.vers_regions = _recevoir
	var libre := voitures.all(func(v: Dictionary) -> bool: return not v.on)
	if libre and not c._flotte.is_empty():
		_modeles.assign(c._flotte)
		_ajouter_lourds()
		_caisses()
	c.corps.demander(CorpsLourds.IDS)


## Une voiture de la ville arrive à une porte : elle continue sur la nationale.
func _recevoir(v: Dictionary) -> bool:
	for i: int in _portes:
		var p: Dictionary = _portes[i]
		if not p.sortie or p.o != v.o or p.dir != v.dir:
			continue
		var place := voitures.any(func(q: Dictionary) -> bool: return not q.on)
		if not place:
			# la plus lointaine laisse sa place, si on ne la voit pas partir
			var loin := {}
			for q in voitures:
				if _hors_de_vue(q) and (loin.is_empty() or Vector2(q.x, q.z).distance_to(_camera) > Vector2(loin.x, loin.z).distance_to(_camera)):
					loin = q
			if loin.is_empty():
				return false
			_retirer(loin)
		var gab := -1
		for k in _modeles.size():
			if _modeles[k].id == v.modele.id:
				gab = k
		if gab < 0:
			return false
		var c := poser(i, 0.0, v.v, gab)
		var q0 := _au(i, 0.0)
		c.couleur = v.couleur
		c.roule = v.roule
		c.decal = (Vector2(v.x, v.z) - (q0[0] as Vector2)).dot(Vector2(-q0[1].y, q0[1].x))
		_placer(c)
		return true
	return false


## Une voiture atteint une porte en venant des régions : la ville la reprend.
func _entrer_en_ville(c: Dictionary) -> bool:
	if circulation == null:
		return false
	var p: Dictionary = _portes[c.voie]
	var q := _au(c.voie, c.s)
	var axe: float = (q[0] as Vector2).x if p.o == 1 else (q[0] as Vector2).y
	return circulation.accueillir(p.o, p.dir, {"modele": c.modele, "couleur": c.couleur, "v": c.v, "lo": absf(axe) + float(c.decal), "roule": c.roule})


func _hors_de_vue(c: Dictionary) -> bool:
	var d := Vector2(c.x, c.z) - _camera
	return d.length() > A_VUE or d.normalized().dot(_regard) < 0.3


# ═══════════ Voies ═══════════

func _longueur(voie: int) -> float:
	return _cum[voie][_cum[voie].size() - 1]


## [point, tangente] à l'abscisse s de la voie.
func _au(voie: int, s: float) -> Array:
	var pts: PackedVector2Array = _voies[voie].pts
	var cum := _cum[voie]
	var k := clampi(cum.bsearch(s) - 1, 0, pts.size() - 2)
	var l := maxf(cum[k + 1] - cum[k], 1e-4)
	return [pts[k].lerp(pts[k + 1], clampf((s - cum[k]) / l, 0.0, 1.0)), (pts[k + 1] - pts[k]) / l]


## Suite tirée au sort (−1 : porte de la ville).
## Un camion reste sur l'autoroute, quitte à faire le tour du giratoire.
func _suivante(voie: int, lourd: bool = false) -> int:
	var tous: Array = _voies[voie].suivantes
	if lourd:
		tous = tous.filter(func(r: int) -> bool:
			return not (_voies[r].suivantes as Array).is_empty() and _voies[_voies[r].suivantes[0]].cls == "autoroute")
	return tous[_rng.randi() % tous.size()] if not tous.is_empty() else -1


# ═══════════ Présence ═══════════

func imposer(n: int) -> void:
	_impose = n


func vider() -> void:
	for c in voitures:
		_retirer(c)


func stats() -> Dictionary:
	var n := 0
	var arret := 0
	for c in voitures:
		if c.on:
			n += 1
			arret += 1 if c.v < 0.3 else 0
	return {"voitures": n, "arretees": arret, "cout_ms": cout_ms}


func _voulues(cam: Vector2) -> int:
	if _impose >= 0:
		return _impose
	var bord := maxf(absf(cam.x), absf(cam.y))
	if bord < 120.0:
		return 0
	var h := Partie.minute / 60.0
	var k := 1.0
	for i in range(1, Circulation.CD.size()):
		if h <= Circulation.CD[i][0]:
			var a: Array = Circulation.CD[i - 1]
			var b: Array = Circulation.CD[i]
			k = lerpf(a[1], b[1], (h - a[0]) / (b[0] - a[0]))
			break
	# près d'une porte, la nationale se peuple déjà : on la voit de la rue
	return roundi(PAR_QUALITE[clampi(Reglages.qualite, 0, 3)] * k * smoothstep(120.0, 320.0, bord))


func _retirer(c: Dictionary) -> void:
	if c.on:
		c.on = false
		_corps[c.i].collision_layer = 0
		if _corps_remorques.has(c.i):
			(_corps_remorques[c.i] as CorpsTrafic).collision_layer = 0


## Place une voiture sur une file (tests ; `v` en m/s). Renvoie la voiture, ou {} s'il n'y a plus de place.
func poser(voie: int, s: float, v: float = -1.0, gab: int = -1) -> Dictionary:
	for c in voitures:
		if c.on:
			continue
		var g: Dictionary = _modeles[gab if gab >= 0 else _rng.randi() % _legers]
		var q := _au(voie, s)
		c.merge({"on": true, "voie": voie, "s": s, "modele": g, "gab": gab if gab >= 0 else _modeles.find(g), "queue": float(g.get("queue", 0.0)), "change": _temps - 2.0, "L": g.L, "W": g.W, "allure": _rng.randf_range(0.82, 0.98),
			"couleur": Color(Circulation.COULEURS_VOITURES[_rng.randi() % Circulation.COULEURS_VOITURES.size()]).srgb_to_linear(), "x": q[0].x, "z": q[0].y,
			"ry": atan2(q[1].x, q[1].y), "cible": 0.0, "roule": 0.0, "bloque": 0.0, "immobile": 0.0, "force": 0.0, "attente": 0.0, "frein": false, "suite": -1, "engage": false, "obstacle": INF, "decal": 0.0, "courtoisie": 0.0, "corps": 0, "attend": false, "lourd": g.body == "camion", "simple": false}, true)
		# déjà en train de ralentir si elle apparaît près d'un giratoire ou d'un carrefour
		c.v = v if v >= 0.0 else minf(float(_voies[voie].limite) / 3.6 * c.allure * 0.9, sqrt(25.0 + 2.0 * FREIN * maxf(0.0, _longueur(voie) - s - 12.0)))
		if g.body == "camion":
			c.allure = 1.0
			c.v = minf(c.v, PoidsLourds.VMAX)
			c.couleur = Color(["e8e8e4", "e8e8e4", "c9ccd0", "2a4a8a", "b03030", "2f6a45"][_rng.randi() % 6]).srgb_to_linear()
		c.cible = c.v
		if c.queue > 0.0:
			var att := (q[0] as Vector2) - (q[1] as Vector2) * PoidsLourds.ATTELAGE
			c.essieu = att - (q[1] as Vector2) * PoidsLourds.EMPATTEMENT
			# le genre de remorque change d'un camion à l'autre, sans toucher au hasard du trafic
			_nb_remorques += 1
			var genre: String = CorpsLourds.REMORQUES[_nb_remorques % 3]
			var teinte: String = {"remorque_frigo": "e4e6e6", "remorque_citerne": "b9bcc0"}.get(genre, TOILES[_nb_remorques % TOILES.size()])
			c.remorque = {"lourd": true, "modele": {"id": genre}, "couleur": Color(teinte).srgb_to_linear(), "L": PoidsLourds.L_REMORQUE, "W": c.W, "y": Y_ROUTE, "corps": 0, "attend": false, "simple": false}
			_poser_remorque(c)
		var corps := _corps[c.i]
		(corps.get_child(0) as CollisionShape3D).position = Vector3(0, float(g.H) * 0.5, 0)
		((corps.get_child(0) as CollisionShape3D).shape as BoxShape3D).size = Vector3(g.W, g.H, g.L)
		corps.global_transform = Transform3D(Basis(Vector3.UP, c.ry), Vector3(c.x, 0, c.z))
		corps.collision_layer = Outils3D.COUCHE_VOITURES
		return c
	return {}


func _peupler(cam: Vector2, vers: Vector2) -> void:
	var n := 0
	for c in voitures:
		if c.on:
			if Vector2(c.x, c.z).distance_to(cam) > LOIN:
				_retirer(c)
			else:
				n += 1
	var voulu := _voulues(cam)
	if n > voulu:
		# trop de voitures : on retire une lointaine
		for c in voitures:
			if c.on and Vector2(c.x, c.z).distance_to(cam) > PRES * 1.4 and _hors_de_vue(c):
				_retirer(c)
				break
		return
	for essai in 6:
		if n >= voulu:
			return
		var a := _rng.randf() * TAU
		var d := _rng.randf_range(PRES, LOIN - 40.0)
		var cle := Vector2i(floori((cam.x + cos(a) * d) / 100.0), floori((cam.y + sin(a) * d) / 100.0))
		var liste: Array = _departs.get(cle, [])
		if liste.is_empty():
			continue
		var q: Array = liste[_rng.randi() % liste.size()]
		var p: Vector2 = q[2]
		var dist := p.distance_to(cam)
		# devant la caméra, on apparaît plus loin (dans la brume)
		if dist < PRES or dist > LOIN - 20.0 or (dist < 210.0 and (p - cam).normalized().dot(vers) > 0.4):
			continue
		var libre := p.distance_to(_joueur) > 60.0
		for c in voitures:
			libre = libre and not (c.on and Vector2(c.x, c.z).distance_to(p) < (50.0 if _voies[q[0]].cls == "autoroute" else 28.0))
		if libre and _voies[q[0]].cls == "autoroute" and _rng.randf() < PART_LOURDS:
			# camion : file de droite, et de la place pour la remorque
			var file: int = _file_droite.get(q[0], q[0])
			var place := _longueur(file) - float(q[1]) > 60.0 and float(q[1]) > 40.0
			for c in voitures:
				place = place and not (c.on and Vector2(c.x, c.z).distance_to(p) < 45.0)
			if place:
				poser(file, _en_face(q[0], q[1], file) if file != q[0] else float(q[1]), -1.0, _legers + _rng.randi() % (_modeles.size() - _legers))
				n += 1
			continue
		if libre:
			poser(q[0], q[1])
			n += 1


# ═══════════ Conduite ═══════════

func _process(delta: float) -> void:
	var t0 := Time.get_ticks_usec()
	_materiau.set_shader_parameter("nuit", clampf((Partie.nuit - 0.3) / 0.5, 0.0, 1.0))
	vrais.regler_nuit(Partie.nuit)
	lourds.regler_nuit(Partie.nuit)
	ombres.regler_nuit(Partie.nuit)
	etape(minf(delta, 0.05))
	cout_ms = lerpf(cout_ms, (Time.get_ticks_usec() - t0) / 1000.0, 0.05)


func etape(dt: float) -> void:
	var camera := get_viewport().get_camera_3d()
	if camera == null or jeu == null:
		return
	_temps += dt
	_image += 1
	if circulation == null:
		for n in jeu.get_children():
			if n is Circulation:
				_brancher_ville(n)
	var cam := Vector2(camera.global_position.x, camera.global_position.z)
	var vers3 := -camera.global_basis.z
	_camera = cam
	_regard = Vector2(vers3.x, vers3.z).normalized()
	var a_pied := jeu.mode != "volant" or jeu.voiture_conduite == null
	var pj: Vector3 = jeu.pieton.global_position if a_pied else jeu.voiture_conduite.global_position
	_joueur = Vector2(pj.x, pj.z)
	_joueur_v = 0.0 if a_pied else absf(jeu.voiture_conduite.physique.u)
	_minuterie -= dt
	if _minuterie <= 0.0:
		_minuterie = 0.2
		_peupler(cam, _regard)
	for c in voitures:
		if c.on:
			if (_image + int(c.i)) % 4 == 0:
				_reflechir(c)
			_avancer(c, dt)
			if not a_pied and jeu.voiture_conduite.phares_allumes:
				LotsVrais.eblouir(c, jeu.voiture_conduite, dt)
	_dessiner()
	_publier()


## Voitures proches du joueur, pour la police : un dictionnaire stable par voiture.
func _publier() -> void:
	if circulation == null:
		return
	circulation.supplement_regions.clear()
	for c in voitures:
		if c.on and Vector2(c.x, c.z).distance_to(_joueur) < 220.0:
			var o: Dictionary = _publies[c.i]
			o.merge({"x": c.x, "z": c.z, "ry": c.ry, "L": c.L, "W": c.W, "v": c.v}, true)
			circulation.supplement_regions.append(o)
			if c.queue > 0.0:
				circulation.supplement_regions.append({"x": c.rx, "z": c.rz, "ry": c.rry, "L": PoidsLourds.L_REMORQUE, "W": c.W, "v": c.v})


func _exit_tree() -> void:
	if circulation and is_instance_valid(circulation):
		circulation.supplement_regions = []
		circulation.vers_regions = Callable()


## Vitesse permise ici et dans les virages à venir, distance libre devant.
func _reflechir(c: Dictionary) -> void:
	var v: float = c.v
	var voie: int = c.voie
	var cible := float(_voies[voie].limite) / 3.6 * float(c.allure)
	var lourd: bool = c.modele.body == "camion"
	if lourd:
		cible = minf(cible, PoidsLourds.VMAX)
	var souhait := cible
	var reste := _longueur(voie) - float(c.s)
	var portee := v * v / (2.0 * FREIN) + 14.0
	if _voies[voie].genre == "rue":
		if c.suite < 0 and reste < 160.0:
			c.suite = _suivante(voie, lourd)
		if _portes.has(voie) and not _portes[voie].sortie:
			cible = minf(cible, sqrt(12.0 * 12.0 + 2.0 * FREIN * 0.7 * maxf(0.0, reste)))   # 45 km/h à l'entrée de la ville
		if c.suite >= 0 and reste < portee + 20.0:
			var vr := float(_voies[c.suite].limite) / 3.6 * 0.9
			if _voies[c.suite].cls == "bretelle":
				vr = 5.5
			# jonction de deux tronçons dans l'axe : pas de ralentissement
			if _longueur(c.suite) < 2.0:
				vr = cible
			cible = minf(cible, sqrt(vr * vr + 2.0 * FREIN * maxf(0.0, reste - 2.0)))
			if reste < portee and _longueur(c.suite) >= 2.0 and _engage(c):
				# au giratoire, la file se termine 3 m dans l'anneau : on s'arrête l'avant dehors
				var recul := _recul(c)
				cible = minf(cible, sqrt(2.0 * FREIN * maxf(0.0, reste - recul)))
	# distance libre le long de la trajectoire (pas croissant avec la distance)
	var libre := _distance_libre(c, minf(portee + 10.0, 200.0))
	c.obstacle = libre
	_changer_de_file(c, souhait)
	if libre < INF:
		cible = minf(cible, sqrt(2.0 * FREIN * maxf(0.0, libre - 2.0)))
	if _voies[voie].cls == "bretelle":
		cible = minf(cible, _laisser_entrer(c))
	if c.attente > 0.0:
		cible = 0.0
	c.cible = cible


## Anneau chargé : on laisse entrer, une fois, celle qui attend depuis longtemps à la prochaine entrée. Sans cela, une file
## continue sur l'anneau pouvait la bloquer plus d'une minute. Renvoie la vitesse permise.
func _laisser_entrer(c: Dictionary) -> float:
	if _temps < float(c.courtoisie):
		return INF
	for o in voitures:
		if not o.on or o.i == c.i or o.immobile < PATIENCE or o.suite < 0 or _voies[o.suite].cls != "bretelle":
			continue
		var passage := _rencontre(c.voie, o.suite)
		var reste := passage - float(c.s)
		if passage < 0.0 or reste < 11.0 or reste > 45.0:
			continue
		if c.v < 0.5 and c.immobile > 5.0:
			c.courtoisie = _temps + 15.0        # elle ne vient pas : on ne bouche pas l'anneau
			return INF
		return sqrt(2.0 * FREIN * maxf(0.0, reste - 16.0))
	return INF


## Où s'arrête le centre du véhicule, avant le bout de sa file : l'avant ne dépasse pas la ligne (un camion est plus long).
func _recul(c: Dictionary) -> float:
	return (7.0 if _voies[c.suite].cls == "bretelle" else 2.5) + maxf(0.0, float(c.L) * 0.5 - 2.4)


## Faut-il attendre avant le raccord que l'on va prendre ? Au carrefour : une voiture a réservé un raccord qui coupe le
## nôtre (le premier qui réserve passe). Au giratoire : une voiture de l'anneau arrive sur notre entrée.
func _engage(c: Dictionary) -> bool:
	var mien: int = c.suite
	var reste := _longueur(c.voie) - float(c.s) - _recul(c)
	# une réservation reste révocable tant qu'on est arrêté ou qu'on peut encore s'arrêter
	if c.engage and c.v > 0.3 and reste < float(c.v) * float(c.v) / 9.0 + 0.5:
		return false
	c.engage = false
	# temps qu'il nous faut pour être sur l'anneau (on y entre à 5,5 m/s) : celle qui y roule ne doit pas nous rejoindre d'ici là
	var accel := _acceleration(c)
	var d := maxf(reste, 0.0) + _recul(c) + 3.0
	var vf := 5.5 if c.v > 5.5 else minf(5.5, sqrt(float(c.v) * float(c.v) + 2.0 * accel * d))
	var arrivee := 2.0 * d / maxf(0.5, float(c.v) + vf)
	for o in voitures:
		if not o.on or o.i == c.i:
			continue
		var dedans: bool = _voies[o.voie].genre != "rue"
		# l'impatience ne sert qu'à dénouer deux voitures arrêtées qui s'attendent : jamais devant une voiture lancée
		var force: bool = (c.force > 0.0 or c.immobile > PATIENCE) and o.v < 1.0 and o.cible < 0.5
		var sien: int = o.voie if dedans else (int(o.suite) if o.engage else -1)
		if sien < 0 or sien == mien:
			continue
		if _longueur(mien) < 30.0 and _longueur(sien) < 30.0:
			if _se_coupent(mien, sien):
				if not force or dedans:
					return true
		elif (_voies[mien].pts[0] as Vector2).distance_to(_voies[sien].pts[0]) < 9.0 and o.voie != c.voie and not dedans:
			return true   # la file voisine entre déjà
		else:
			# chemin qu'il lui reste, le long de l'anneau, jusqu'au point où nous le rejoindrons
			var passage := _rencontre(sien, mien)
			if passage < 0.0:
				continue
			var chemin := passage - (float(o.s) if dedans else float(o.s) - _longueur(o.voie))
			if chemin > -6.5 - float(o.queue) and chemin < (9.0 if force else maxf(float(o.v), 7.5) * arrivee + 12.0):
				return true
	# on ne réserve qu'au moment où l'on ne pourrait plus s'arrêter : avant, on continue de surveiller
	c.engage = reste < float(c.v) * float(c.v) / 6.5 + 0.1 * float(c.v) + 0.8
	return false


## Abscisse, sur la voie `autre`, du point où notre raccord rejoint l'anneau ; −1 si elle n'y passe pas.
func _rencontre(autre: int, mien: int) -> float:
	var cle := Vector2i(autre, mien)
	if not _rencontres.has(cle):
		var s_min := -1.0
		# plus près de notre entrée si l'autre quitte l'anneau avant : elle passe quand même devant nous
		for ici_s: float in [8.0, 5.0, 2.0]:
			var ici: Vector2 = _au(mien, ici_s)[0]
			var d_min := 3.2 if ici_s == 8.0 else 2.6
			var s := 0.0
			while s <= _longueur(autre):
				var d := ici.distance_to(_au(autre, s)[0])
				if d < d_min:
					d_min = d
					s_min = s
				s += 1.0
			if s_min >= 0.0:
				break
		_rencontres[cle] = s_min
	return _rencontres[cle]


func _se_coupent(a: int, b: int) -> bool:
	var cle := Vector2i(mini(a, b), maxi(a, b))
	if not _coupes.has(cle):
		var pa: PackedVector2Array = _voies[a].pts
		var pb: PackedVector2Array = _voies[b].pts
		var coupe := false
		if pa[0].distance_to(pb[0]) > 0.5:   # même file de départ : on se suit, on ne se coupe pas
			for i in 13:
				var q: Vector2 = _au(a, _longueur(a) * i / 12.0)[0]
				for k in 13:
					coupe = coupe or q.distance_to(_au(b, _longueur(b) * k / 12.0)[0]) < 2.8
		_coupes[cle] = coupe
	return _coupes[cle]


func _distance_libre(c: Dictionary, portee: float) -> float:
	var ici := Vector2(c.x, c.z)
	var genes: Array = []
	for o in voitures:
		if o.on and o.i != c.i and ici.distance_to(Vector2(o.x, o.z)) < portee + 6.0:
			# deux cercles par voiture ; après une longue attente mutuelle, on accepte de se frôler (pas dans sa propre file)
			var rayon := 0.92 if c.force > 0.0 and o.voie != c.voie else 1.05
			var f := Vector2(sin(o.ry), cos(o.ry)) * float(o.L) * 0.26
			genes.append([Vector2(o.x, o.z) + f, rayon])
			genes.append([Vector2(o.x, o.z) - f, rayon])
			if o.L > 8.0:
				genes.append([Vector2(o.x, o.z), rayon])
		if o.on and o.i != c.i and o.queue > 0.0 and ici.distance_to(Vector2(o.rx, o.rz)) < portee + 9.0:
			var t := Vector2(sin(o.rry), cos(o.rry))
			for k: float in [-5.0, -2.5, 0.0, 2.5, 5.0]:
				genes.append([Vector2(o.rx, o.rz) + t * k, 1.15])
	if ici.distance_to(_joueur) < portee + 6.0:
		if jeu.mode == "volant" and jeu.voiture_conduite:
			var ry: float = jeu.voiture_conduite.physique.ry
			var f := Vector2(sin(ry), cos(ry)) * 1.2
			genes.append([_joueur + f, 1.1])
			genes.append([_joueur - f, 1.1])
		else:
			genes.append([_joueur, 0.9])
	for v in jeu.voitures:
		var p := Vector2(v.global_position.x, v.global_position.z)
		if v != jeu.voiture_conduite and ici.distance_to(p) < portee + 6.0:
			genes.append([p, 1.6])
	# police (patrouilles, poursuites, barrages) : Circulation.supplement
	if circulation:
		for o: Dictionary in circulation.supplement:
			if ici.distance_to(Vector2(o.x, o.z)) < portee + 6.0:
				var f := Vector2(sin(o.ry), cos(o.ry)) * float(o.L) * 0.26
				genes.append([Vector2(o.x, o.z) + f, 1.05])
				genes.append([Vector2(o.x, o.z) - f, 1.05])
	# voitures de la ville, juste derrière la porte
	if circulation and maxf(absf(ici.x), absf(ici.y)) < Circulation.PORTE + portee:
		for o: Dictionary in circulation.voitures:
			if o.on and maxf(absf(o.x), absf(o.z)) > 240.0 and ici.distance_to(Vector2(o.x, o.z)) < portee + 6.0:
				var f := Vector2(sin(o.ry), cos(o.ry)) * float(o.L) * 0.26
				genes.append([Vector2(o.x, o.z) + f, 1.05])
				genes.append([Vector2(o.x, o.z) - f, 1.05])
	if genes.is_empty():
		return INF
	var d := float(c.L) * 0.5 + 0.5
	while d < portee:
		var q := _devant(c, d)
		if q.is_empty():
			return INF
		for g: Array in genes:
			if (q[0] as Vector2).distance_to(g[0]) < float(g[1]) + float(c.W) * 0.5:
				return d - float(c.L) * 0.5
		d += 1.6 + d * 0.05
	return INF


## Point de la trajectoire à d mètres devant ([] : fin de la file sans suite).
func _devant(c: Dictionary, d: float) -> Array:
	var voie: int = c.voie
	var s: float = float(c.s) + d
	var l := _longueur(voie)
	if s <= l:
		return _au(voie, s)
	var r: int = c.suite if _voies[voie].genre == "rue" else (_voies[voie].suivantes as Array)[0]
	if r < 0:
		if not _portes.has(voie):
			return []
		var bout := _au(voie, l)   # au-delà de la porte, la rue continue tout droit, un peu plus à droite
		var t: Vector2 = bout[1]
		return [bout[0] + t * (s - l) + Vector2(-t.y, t.x) * minf(1.5, (s - l) * 0.15), t]
	s -= l
	l = _longueur(r)
	if s <= l:
		return _au(r, s)
	if (_voies[r].suivantes as Array).is_empty():
		return []
	return _au(_voies[r].suivantes[0], minf(s - l, _longueur(_voies[r].suivantes[0])))


func _acceleration(c: Dictionary) -> float:
	return 1.1 if c.modele.body == "camion" else ACCEL


func _avancer(c: Dictionary, dt: float) -> void:
	c.attente = maxf(0.0, c.attente - dt)
	c.force = maxf(0.0, c.force - dt)
	var v: float = c.v
	var ecart := float(c.cible) - v
	c.frein = ecart < -0.4
	# freinage : confortable, ou autant qu'il le faut pour s'arrêter avant l'obstacle
	var decel := FREIN * 1.25
	if c.obstacle < INF:
		decel = clampf(1.3 * v * v / (2.0 * maxf(0.3, float(c.obstacle) - 1.5)), decel, 8.5)
	v = maxf(0.0, v + clampf(ecart, -decel * dt, _acceleration(c) * dt))
	if c.cible < 0.15 and v < 0.4:
		v = 0.0
	c.v = v
	# deux voitures qui s'attendent : la première des deux passe après 5 s
	if v < 0.2 and c.attente <= 0.0:
		c.bloque += dt
		c.immobile += dt
		if c.immobile > 14.0 and _hors_de_vue(c):
			_retirer(c)   # nœud inextricable, loin des yeux
			return
		if c.bloque > 5.0:
			c.bloque = 0.0
			c.engage = c.engage and _voies[c.voie].genre != "rue"
			if Vector2(c.x, c.z).distance_to(_joueur) < 14.0:
				_klaxonner(c, false)
			else:
				c.force = 3.0
	else:
		c.bloque = 0.0
		if v > 1.0:
			c.immobile = 0.0
	c.s += v * dt
	c.roule += v * dt / maxf(0.2, float(c.modele.rayon_roue))
	while c.s > _longueur(c.voie):
		var suite: int = c.suite if _voies[c.voie].genre == "rue" else (_voies[c.voie].suivantes as Array)[0]
		if _voies[c.voie].genre == "rue" and suite < 0:
			suite = _suivante(c.voie, c.modele.body == "camion")
		if suite < 0:
			if not _portes.has(c.voie) or _entrer_en_ville(c):
				_retirer(c)
				return
			c.s = _longueur(c.voie)   # la ville est pleine : on attend à la porte
			c.v = 0.0
			break
		c.s -= _longueur(c.voie)
		c.voie = suite
		c.suite = -1
		c.engage = false
	# la rue est plus large que la nationale : la voiture sortie de la ville se rabat sur sa file
	var braque := 0.0
	if absf(c.decal) > 0.02 and not (absf(c.decal) > 0.6 and _joueur_a_cote(c)):
		braque = minf(CADENCE_FILE, absf(c.decal) * 0.1) * signf(c.decal)
		c.decal = move_toward(c.decal, 0.0, maxf(absf(braque), 0.004) * v * dt)
	var q := _placer(c)
	c.ry = lerp_angle(c.ry, atan2(q[1].x, q[1].y) + braque, minf(1.0, dt * (2.0 + v * 0.7)))
	if v > 0.0:
		_corps[c.i].global_transform = Transform3D(Basis(Vector3.UP, c.ry), Vector3(c.x, 0, c.z))
		if c.queue > 0.0:
			_poser_remorque(c)


## La remorque suit l'attelage : ses essieux ne glissent pas de côté.
func _poser_remorque(c: Dictionary) -> void:
	var att := Vector2(c.x, c.z) - Vector2(sin(c.ry), cos(c.ry)) * PoidsLourds.ATTELAGE
	var t := (att - (c.essieu as Vector2)).normalized()
	c.essieu = att - t * PoidsLourds.EMPATTEMENT
	var centre := att - t * (PoidsLourds.L_REMORQUE * 0.5 - PoidsLourds.AVANCEE)
	c.rx = centre.x
	c.rz = centre.y
	c.rry = atan2(t.x, t.y)
	if not _corps_remorques.has(c.i):
		var r := CorpsTrafic.new()
		r.name = "Remorque%d" % c.i
		r.trafic = self
		r.indice = c.i
		r.remorque = true
		add_child(r)
		(r.get_child(0) as CollisionShape3D).position = Vector3(0, 2.0, 0)
		((r.get_child(0) as CollisionShape3D).shape as BoxShape3D).size = Vector3(2.5, 4.0, PoidsLourds.L_REMORQUE)
		_corps_remorques[c.i] = r
	var corps: CorpsTrafic = _corps_remorques[c.i]
	corps.collision_layer = Outils3D.COUCHE_VOITURES
	corps.global_transform = Transform3D(Basis(Vector3.UP, c.rry), Vector3(c.rx, 0, c.rz))


## Position d'après l'abscisse (et l'écart à la file) ; renvoie [point, tangente] de la file.
func _placer(c: Dictionary) -> Array:
	var q := _au(c.voie, c.s)
	c.x = q[0].x - q[1].y * float(c.decal)
	c.z = q[0].y + q[1].x * float(c.decal)
	return q


## Vrais modèles des voitures proches, taches et ombres ; renvoie ce qui reste à dessiner en caisse simple (camions compris).
func _dessiner_proches() -> Array:
	var q := qualite if qualite >= 0 else Reglages.qualite
	var limites: Array = NOMBRES[q]
	var cam := get_viewport().get_camera_3d()
	var champ := cam.get_frustum()
	var oeil := cam.global_position
	var proches := []
	var vues := []
	var simples := []
	var gros := []
	for c in voitures:
		if not c.on:
			continue
		c.y = Y_ROUTE
		var p := Vector3(c.x, 0.8, c.z)
		var d := p.distance_to(oeil)
		if c.lourd:
			_trier_lourd(c, d, q, gros, vues, champ)
			if c.queue > 0.0:
				var m: Dictionary = c.remorque
				m.merge({"x": c.rx, "z": c.rz, "ry": c.rry, "frein": c.frein, "roule": c.roule}, true)
				_trier_lourd(m, Vector3(m.x, 0.8, m.z).distance_to(oeil), q, gros, vues, champ)
			continue
		if not GareesRegions.dans(champ, p):
			c.attend = false      # hors de vue : pas dessinée, elle peut changer de corps sans qu'on le voie
			continue
		vues.append([d, c])
		var dv := LotsVrais.retenue(c, d, limites)
		if dv < 0.0:
			c.corps = 0
			simples.append(c)
		else:
			proches.append([dv, c])
	vues.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	ombres.ecrire(vues if q > 0 else [], q, Partie.nuit)
	simples.append_array(vrais.ecrire(proches, limites))
	for m: Dictionary in lourds.ecrire(gros, NOMBRES_LOURDS[q]):
		m.simple = true
	for c in voitures:
		if c.on and c.lourd and c.simple:
			simples.append(c)
	return simples


## Un tracteur, un porteur ou une remorque : vrai modèle, caisse simple, ou rien s'il est hors du champ.
func _trier_lourd(m: Dictionary, d: float, q: int, gros: Array, vues: Array, champ: Array[Plane]) -> void:
	m.simple = false      # à dessiner en caisse simple
	if not GareesRegions.dans(champ, Vector3(m.x, 2.0, m.z), 7.0):
		m.attend = false
		return
	vues.append([d, m])
	var dv := LotsVrais.retenue(m, d, NOMBRES_LOURDS[q])
	if dv < 0.0:
		m.corps = 0
		m.simple = true
	else:
		gros.append([dv, m])


func _dessiner() -> void:
	var n: Array[int] = []
	n.resize(_mm.size())
	n.fill(0)
	var r := 0
	var nr := 0
	for c in _dessiner_proches():
		var g: int = c.gab
		var b := Basis(Vector3.UP, c.ry)
		var o := Vector3(c.x, Y_ROUTE, c.z)
		_mm[g].set_instance_transform(n[g], Transform3D(b, o))
		var col: Color = c.couleur
		_mm[g].set_instance_custom_data(n[g], Color(col.r, col.g, col.b, 1.0 if c.frein else 0.0))
		n[g] += 1
		var rr: float = c.modele.rayon_roue
		for sx: float in [-1.0, 1.0]:
			for sz: float in [-1.0, 1.0]:
				_roues.set_instance_transform(r, Transform3D(b * Basis(Vector3.RIGHT, fmod(c.roule, TAU)) * Basis().scaled(Vector3(rr * 0.7, rr, rr)),
					o + b * Vector3(sx * (float(c.W) * 0.5 - 0.13), rr, sz * float(c.modele.WB) * 0.5)))
				r += 1
	for c in voitures:
		if c.on and c.queue > 0.0 and c.remorque.simple:
			var rr: float = c.modele.rayon_roue
			var br := Basis(Vector3.UP, c.rry)
			_mm_remorques.set_instance_transform(nr, Transform3D(br, Vector3(c.rx, Y_ROUTE, c.rz)))
			_mm_remorques.set_instance_custom_data(nr, Color(0.72, 0.72, 0.7, 1.0 if c.frein else 0.0))
			nr += 1
			var recul := PoidsLourds.L_REMORQUE * 0.5 - PoidsLourds.AVANCEE - PoidsLourds.EMPATTEMENT
			for sx: float in [-1.0, 1.0]:
				for sz: float in [recul - 0.65, recul + 0.65]:
					_roues.set_instance_transform(r, Transform3D(br * Basis(Vector3.RIGHT, fmod(c.roule, TAU)) * Basis().scaled(Vector3(rr * 0.7, rr, rr)),
						Vector3(c.rx, Y_ROUTE, c.rz) + br * Vector3(sx * 1.1, rr, sz)))
					r += 1
	_mm_remorques.visible_instance_count = nr
	for g in _mm.size():
		_mm[g].visible_instance_count = n[g]
	_roues.visible_instance_count = r


# ═══════════ Chocs avec le joueur ═══════════

func choc_joueur(i: int, p: PhysiqueVoiture, n: Vector3, contact: Vector3, centre: Vector3, remorque: bool = false) -> float:
	var c := voitures[i]
	if not c.on:
		return 0.0
	var pos := Vector2(c.rx, c.rz) if remorque else Vector2(c.x, c.z)
	var autre := PhysiqueVoiture.new()
	autre.m = float(c.modele.masse)
	autre.Iz = autre.m * (float(c.L) * float(c.L) + float(c.W) * float(c.W)) / 12.0 * 1.15
	autre.ry = c.rry if remorque else c.ry
	autre.u = c.v
	# qui a foncé sur l'autre ? (même règle que pour une voiture de police) : si l'essentiel du choc vient d'elle, le joueur n'est pas fautif
	var vers_joueur := maxf(0.0, Vector2(sin(autre.ry), cos(autre.ry)).dot(Vector2(n.x, n.z)) * autre.u)
	var allure := p.u
	var vitesse := PhysiqueVoiture.choc_deux_voitures(p, autre, n.x, n.z, Vector2(contact.x - centre.x, contact.z - centre.z), Vector2(contact.x, contact.z) - pos)
	# repoussée le long de sa file (≈ 0,12 s de variation de vitesse), puis arrêtée un moment
	c.s = clampf(float(c.s) + clampf((autre.u - float(c.v)) * 0.12, -1.0, 1.0), 0.0, _longueur(c.voie))
	c.attente = maxf(c.attente, 2.5)
	c.v = 0.0
	if not jeu.est_conduite(p):              # la voiture d'un client : le joueur n'y est pour rien
		return vitesse
	var faute := vers_joueur < vitesse * 0.5
	if vitesse > 1.2 and _temps - _dernier_choc > 8.0:
		_dernier_choc = _temps
		_klaxonner(c, true)
		Interface.notifier("Vous avez heurté une voiture : le conducteur klaxonne." if faute else "Une voiture vous a heurté.", "attention")
	Partie.emettre("circulation:choc", {"vitesse": vitesse, "modele": c.modele.id, "allure": allure, "faute": faute})
	return vitesse


func _klaxonner(c: Dictionary, fort: bool) -> void:
	if Vector2(c.x, c.z).distance_to(_joueur) < 80.0:
		_klaxon.jouer(Vector3(c.x, 1.0, c.z), fort)
