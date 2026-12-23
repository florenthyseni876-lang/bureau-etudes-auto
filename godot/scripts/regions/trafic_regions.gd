class_name TraficRegions
extends Node3D
## Voitures sur l'autoroute, les nationales et les rues des régions (js/53 hors de la ville). Circulation garde le
## centre-ville ; ce module n'agit que lorsque la caméra en sort.
##
## Chaque voiture suit les files de VoiesRegions et leurs raccords : elle ralentit avant un virage ou un giratoire, cède
## le passage aux voitures déjà engagées, garde ses distances derrière tout ce qui se trouve sur sa trajectoire (autre
## voiture, voiture du joueur, joueur à pied) et repart. Un choc avec le joueur passe par CorpsVoitureVille : impulsion
## entre les deux masses, comme en ville.
##
## Coût : rien n'est simulé à plus de LOIN mètres ; chaque voiture réfléchit une fois toutes les 4 images ; tout est
## dessiné en MultiMesh (un par modèle et un pour les roues).
##
## API (tests) : etape(dt), voitures (lecture), imposer(n), poser(voie, s, v), vider(), stats().

class CorpsTrafic extends CorpsVoitureVille:
	var trafic: TraficRegions

	func choc_voiture(p: PhysiqueVoiture, n: Vector3, contact: Vector3, centre: Vector3) -> float:
		return trafic.choc_joueur(indice, p, n, contact, centre)


const MAX := 28
const PAR_QUALITE: Array[int] = [7, 13, 20, 28]
const PRES := 130.0             ## on n'apparaît pas plus près de la caméra
const LOIN := 330.0             ## au-delà, la voiture est retirée
const MODELES: Array[String] = ["clio4", "p308", "golf7", "p3008", "bmw320d", "passat8sw"]
const FREIN := 3.2              ## freinage confortable (m/s²)
const ACCEL := 2.2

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
var _roues: MultiMesh
var _materiau: ShaderMaterial
var _klaxon: KlaxonVille
var _rng := RandomNumberGenerator.new()
var _publies: Array[Dictionary] = []
var _impose := -1
var _image := 0
var _minuterie := 0.0
var _temps := 0.0
var _dernier_choc := -9.0
var _joueur := Vector2.INF      ## voiture ou piéton du joueur
var _joueur_v := 0.0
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
	for f: Dictionary in Catalogues.voitures():
		if str(f.id) in MODELES:
			_modeles.append(CarrosseriesVille.gabarit(f))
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
	for g in _modeles:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.mesh = CarrosseriesVille.maillage(g)
		_mm.append(mm)
		_instance(mm, _materiau, MAX)
	_roues = MultiMesh.new()
	_roues.transform_format = MultiMesh.TRANSFORM_3D
	_roues.mesh = CarrosseriesVille.roue()
	var mr := StandardMaterial3D.new()
	mr.vertex_color_use_as_albedo = true
	mr.roughness = 0.7
	mr.cull_mode = BaseMaterial3D.CULL_DISABLED
	_instance(_roues, mr, MAX * 4)


func _instance(mm: MultiMesh, mat: Material, n: int) -> void:
	mm.instance_count = n
	mm.visible_instance_count = 0
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.custom_aabb = AABB(Vector3(-20000, -10, -20000), Vector3(40000, 40, 40000))
	add_child(mi)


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


## Suite tirée au sort ; près de la caméra, on ne s'engage pas vers une porte de la ville (la voiture y disparaîtrait à vue).
func _suivante(voie: int, cam: Vector2) -> int:
	var choix: Array[int] = []
	for r: int in _voies[voie].suivantes:
		var apres: Array = _voies[r].suivantes
		if apres.is_empty():
			continue
		var pts: PackedVector2Array = _voies[apres[0]].pts
		var fin := pts[pts.size() - 1]
		if (_voies[apres[0]].suivantes as Array).is_empty() and fin.distance_to(cam) < 200.0 and _longueur(apres[0]) < 260.0:
			continue
		choix.append(r)
	if choix.is_empty():
		var tous: Array = _voies[voie].suivantes
		return tous[_rng.randi() % tous.size()] if not tous.is_empty() else -1
	return choix[_rng.randi() % choix.size()]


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
	if maxf(absf(cam.x), absf(cam.y)) < 240.0:
		return 0
	var h := Partie.minute / 60.0
	var k := 1.0
	for i in range(1, Circulation.CD.size()):
		if h <= Circulation.CD[i][0]:
			var a: Array = Circulation.CD[i - 1]
			var b: Array = Circulation.CD[i]
			k = lerpf(a[1], b[1], (h - a[0]) / (b[0] - a[0]))
			break
	return roundi(PAR_QUALITE[clampi(Reglages.qualite, 0, 3)] * k)


func _retirer(c: Dictionary) -> void:
	if c.on:
		c.on = false
		_corps[c.i].collision_layer = 0


## Place une voiture sur une file (tests ; `v` en m/s). Renvoie la voiture, ou {} s'il n'y a plus de place.
func poser(voie: int, s: float, v: float = -1.0) -> Dictionary:
	for c in voitures:
		if c.on:
			continue
		var g: Dictionary = _modeles[_rng.randi() % _modeles.size()]
		var q := _au(voie, s)
		c.merge({"on": true, "voie": voie, "s": s, "modele": g, "gab": _modeles.find(g), "L": g.L, "W": g.W, "allure": _rng.randf_range(0.82, 0.98),
			"couleur": Color(Circulation.COULEURS_VOITURES[_rng.randi() % Circulation.COULEURS_VOITURES.size()]).srgb_to_linear(), "x": q[0].x, "z": q[0].y,
			"ry": atan2(q[1].x, q[1].y), "cible": 0.0, "roule": 0.0, "bloque": 0.0, "immobile": 0.0, "force": 0.0, "attente": 0.0, "frein": false, "suite": -1, "engage": false, "obstacle": INF}, true)
		c.v = v if v >= 0.0 else float(_voies[voie].limite) / 3.6 * c.allure * 0.9
		c.cible = c.v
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
			if c.on and Vector2(c.x, c.z).distance_to(cam) > PRES * 1.4:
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
			libre = libre and not (c.on and Vector2(c.x, c.z).distance_to(p) < 28.0)
		if libre:
			poser(q[0], q[1])
			n += 1


# ═══════════ Conduite ═══════════

func _process(delta: float) -> void:
	var t0 := Time.get_ticks_usec()
	_materiau.set_shader_parameter("nuit", clampf((Partie.nuit - 0.3) / 0.5, 0.0, 1.0))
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
				circulation = n
	var cam := Vector2(camera.global_position.x, camera.global_position.z)
	var vers3 := -camera.global_basis.z
	var a_pied := jeu.mode != "volant" or jeu.voiture_conduite == null
	var pj: Vector3 = jeu.pieton.global_position if a_pied else jeu.voiture_conduite.global_position
	_joueur = Vector2(pj.x, pj.z)
	_joueur_v = 0.0 if a_pied else absf(jeu.voiture_conduite.physique.u)
	_minuterie -= dt
	if _minuterie <= 0.0:
		_minuterie = 0.2
		_peupler(cam, Vector2(vers3.x, vers3.z).normalized())
	for c in voitures:
		if c.on:
			if (_image + int(c.i)) % 4 == 0:
				_reflechir(c, cam)
			_avancer(c, dt, cam)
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


func _exit_tree() -> void:
	if circulation and is_instance_valid(circulation):
		circulation.supplement_regions = []


## Vitesse permise ici et dans les virages à venir, distance libre devant.
func _reflechir(c: Dictionary, cam: Vector2) -> void:
	var v: float = c.v
	var voie: int = c.voie
	var cible := float(_voies[voie].limite) / 3.6 * float(c.allure)
	var reste := _longueur(voie) - float(c.s)
	var portee := v * v / (2.0 * FREIN) + 14.0
	if _voies[voie].genre == "rue":
		if c.suite < 0 and reste < 160.0:
			c.suite = _suivante(voie, cam)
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
				var recul := 7.0 if _voies[c.suite].cls == "bretelle" else 2.5
				cible = minf(cible, sqrt(2.0 * FREIN * maxf(0.0, reste - recul)))
	# distance libre le long de la trajectoire (pas croissant avec la distance)
	var libre := _distance_libre(c, minf(portee + 10.0, 200.0))
	c.obstacle = libre
	if libre < INF:
		cible = minf(cible, sqrt(2.0 * FREIN * maxf(0.0, libre - 2.0)))
	if c.attente > 0.0:
		cible = 0.0
	c.cible = cible


## Faut-il attendre avant le raccord que l'on va prendre ? Au carrefour : une voiture a réservé un raccord qui coupe le
## nôtre (le premier qui réserve passe). Au giratoire : une voiture de l'anneau arrive sur notre entrée.
func _engage(c: Dictionary) -> bool:
	var mien: int = c.suite
	var reste := _longueur(c.voie) - float(c.s) - (7.0 if _voies[mien].cls == "bretelle" else 2.5)
	# une réservation reste révocable tant qu'on est arrêté ou qu'on peut encore s'arrêter
	if c.engage and c.v > 0.3 and reste < float(c.v) * float(c.v) / 9.0 + 0.5:
		return false
	c.engage = false
	for o in voitures:
		if not o.on or o.i == c.i:
			continue
		var dedans: bool = _voies[o.voie].genre != "rue"
		var sien: int = o.voie if dedans else (int(o.suite) if o.engage else -1)
		if sien < 0 or sien == mien:
			continue
		if _longueur(mien) < 30.0 and _longueur(sien) < 30.0:
			if _se_coupent(mien, sien):
				if c.force <= 0.0 or dedans:
					return true
		elif (_voies[mien].pts[0] as Vector2).distance_to(_voies[sien].pts[0]) < 9.0 and o.voie != c.voie and not dedans:
			return true   # la file voisine entre déjà
		else:
			# chemin qu'il lui reste, le long de l'anneau, jusqu'au point où nous le rejoindrons
			var passage := _rencontre(sien, mien)
			if passage < 0.0:
				continue
			var chemin := passage - (float(o.s) if dedans else float(o.s) - _longueur(o.voie))
			if chemin > -6.5 and chemin < (22.0 if c.force > 0.0 else 37.0):
				return true
	# on ne réserve qu'au moment où l'on ne pourrait plus s'arrêter : avant, on continue de surveiller
	c.engage = reste < float(c.v) * float(c.v) / 6.5 + 0.1 * float(c.v) + 0.8
	return false


## Abscisse, sur la voie `autre`, du point où notre raccord rejoint l'anneau ; −1 si elle n'y passe pas.
func _rencontre(autre: int, mien: int) -> float:
	var cle := Vector2i(autre, mien)
	if not _rencontres.has(cle):
		var ici: Vector2 = _au(mien, 8.0)[0]
		var s_min := -1.0
		var d_min := 3.2
		var s := 0.0
		while s <= _longueur(autre):
			var d := ici.distance_to(_au(autre, s)[0])
			if d < d_min:
				d_min = d
				s_min = s
			s += 1.0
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
		return []
	s -= l
	l = _longueur(r)
	if s <= l:
		return _au(r, s)
	if (_voies[r].suivantes as Array).is_empty():
		return []
	return _au(_voies[r].suivantes[0], minf(s - l, _longueur(_voies[r].suivantes[0])))


func _avancer(c: Dictionary, dt: float, cam: Vector2) -> void:
	c.attente = maxf(0.0, c.attente - dt)
	c.force = maxf(0.0, c.force - dt)
	var v: float = c.v
	var ecart := float(c.cible) - v
	c.frein = ecart < -0.4
	# freinage : confortable, ou autant qu'il le faut pour s'arrêter avant l'obstacle
	var decel := FREIN * 1.25
	if c.obstacle < INF:
		decel = clampf(1.3 * v * v / (2.0 * maxf(0.3, float(c.obstacle) - 1.5)), decel, 8.5)
	v = maxf(0.0, v + clampf(ecart, -decel * dt, ACCEL * dt))
	if c.cible < 0.15 and v < 0.4:
		v = 0.0
	c.v = v
	# deux voitures qui s'attendent : la première des deux passe après 5 s
	if v < 0.2 and c.attente <= 0.0:
		c.bloque += dt
		c.immobile += dt
		if c.immobile > 14.0 and Vector2(c.x, c.z).distance_to(cam) > 70.0:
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
			suite = _suivante(c.voie, cam)
		if suite < 0:
			_retirer(c)
			return
		c.s -= _longueur(c.voie)
		c.voie = suite
		c.suite = -1
		c.engage = false
	var q := _au(c.voie, c.s)
	c.x = q[0].x
	c.z = q[0].y
	c.ry = lerp_angle(c.ry, atan2(q[1].x, q[1].y), minf(1.0, dt * (2.0 + v * 0.7)))
	if v > 0.0:
		_corps[c.i].global_transform = Transform3D(Basis(Vector3.UP, c.ry), Vector3(c.x, 0, c.z))


func _dessiner() -> void:
	var n: Array[int] = []
	n.resize(_mm.size())
	n.fill(0)
	var r := 0
	for c in voitures:
		if not c.on:
			continue
		var g: int = c.gab
		var b := Basis(Vector3.UP, c.ry)
		var o := Vector3(c.x, 0.035, c.z)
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
	for g in _mm.size():
		_mm[g].visible_instance_count = n[g]
	_roues.visible_instance_count = r


# ═══════════ Chocs avec le joueur ═══════════

func choc_joueur(i: int, p: PhysiqueVoiture, n: Vector3, contact: Vector3, centre: Vector3) -> float:
	var c := voitures[i]
	if not c.on:
		return 0.0
	var autre := PhysiqueVoiture.new()
	autre.m = float(c.modele.masse)
	autre.Iz = autre.m * (float(c.L) * float(c.L) + float(c.W) * float(c.W)) / 12.0 * 1.15
	autre.ry = c.ry
	autre.u = c.v
	var allure := p.u
	var vitesse := PhysiqueVoiture.choc_deux_voitures(p, autre, n.x, n.z, Vector2(contact.x - centre.x, contact.z - centre.z), Vector2(contact.x - float(c.x), contact.z - float(c.z)))
	# repoussée le long de sa file (≈ 0,12 s de variation de vitesse), puis arrêtée un moment
	c.s = clampf(float(c.s) + clampf((autre.u - float(c.v)) * 0.12, -1.0, 1.0), 0.0, _longueur(c.voie))
	c.attente = maxf(c.attente, 2.5)
	c.v = 0.0
	if vitesse > 1.2 and _temps - _dernier_choc > 8.0:
		_dernier_choc = _temps
		_klaxonner(c, true)
		Interface.notifier("Vous avez heurté une voiture : le conducteur klaxonne.", "attention")
	Partie.emettre("circulation:choc", {"vitesse": vitesse, "modele": c.modele.id, "allure": allure})
	return vitesse


func _klaxonner(c: Dictionary, fort: bool) -> void:
	if Vector2(c.x, c.z).distance_to(_joueur) < 80.0:
		_klaxon.jouer(Vector3(c.x, 1.0, c.z), fort)
