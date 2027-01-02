class_name BordsHabites
extends RefCounted
## Bords de route qui étaient vides : la sortie sud de la ville par la RN1 (pépinière et verger), le Quai du Mistral (promenade, cabines,
## barques tirées au sec) et les pelouses des Pins (centre commercial, angle de l'avenue). Mêmes pièces que les terre-pleins du port et que
## Valcombe : chaussées, haies, arbres de DecorRegion ; les petits objets sont fondus par carré et disparaissent à PORTEE mètres.

const PORTEE := 170.0
const TERRE := Color(0.105, 0.066, 0.04, 0.0)
const DALLES := Color(0.31, 0.29, 0.25, RouteMaillage.DALLES)
const GRAVIER := Color(0.36, 0.315, 0.235, 0.0)
const BOIS := Color("8d6f4c")
## RN1 : le joueur sort de la ville vers le sud, la pépinière est à sa droite (ouest).
const SUD := Rect2(-70.0, 310.0, 140.0, 84.0)
const SERRES: Array[Rect2] = [Rect2(-58, 318, 26, 8), Rect2(-58, 329, 26, 8), Rect2(-58, 340, 26, 8)]
const COUR := Rect2(-27.0, 326.0, 20.5, 16.0)
const BOUTIQUE := Rect2(-27.0, 345.0, 13.0, 7.0)
const PLANCHES: Array[Rect2] = [Rect2(-58, 354, 44, 7), Rect2(-58, 364, 44, 7), Rect2(-58, 374, 44, 7)]
const VERGER := Rect2(14.0, 318.0, 48.0, 62.0)
## Quai du Mistral
const PROMENADE := Rect2(938.0, -1554.0, 54.0, 9.0)
const CABINES := Rect2(940.0, -1543.6, 17.0, 2.2)
const KIOSQUE := Rect2(983.0, -1552.0, 3.6, 3.0)
const BARQUES: Array[Vector2] = [Vector2(956.0, -1573.0), Vector2(961.5, -1574.5), Vector2(988.0, -1573.5)]


## Ce qui est solide, vu de dessus (essai : ni rue, ni bâtiment, ni accès).
static func solides() -> Array[Rect2]:
	var l: Array[Rect2] = [BOUTIQUE, CABINES, KIOSQUE]
	l.append_array(SERRES)
	for b in BARQUES:
		l.append(Rect2(b, Vector2.ZERO).grow_individual(1.0, 3.0, 1.0, 3.0))
	return l


static func enregistrer(regions: Regions) -> void:
	regions.ajouter_unite("sortie-sud", SUD, func(u: Dictionary) -> void: await _sortie_sud(u, regions))


static func _boite(dec: DecorRegion, taille: Vector3, pos: Vector3, c: Color, rugosite: float = 0.85) -> MeshInstance3D:
	return Outils3D.boite(dec.fixe, taille, pos, Outils3D.materiau(c, rugosite))


## Massif de fleurs bordé de pierre, en deux tons.
static func massif(m: RouteMaillage, dec: DecorRegion, r: Rect2, sol: float = 0.0) -> void:
	m.dalle(r, sol + 0.03, TERRE)
	for c: Array in [[r.position, Vector2(r.end.x, r.position.y)], [Vector2(r.position.x, r.end.y), r.end], [r.position, Vector2(r.position.x, r.end.y)], [Vector2(r.end.x, r.position.y), r.end]]:
		m.poutre(c[0], c[1], 0.0, sol + 0.14, 0.14, Color("b9b1a0"))
	var h := absi(hash(r.position))
	var n := AbordsRoute.FLEURS.size()
	var x := r.position.x + 0.4
	while x < r.end.x - 0.2:
		var z := r.position.y + 0.4
		while z < r.end.y - 0.2:
			var coeur := absf(x - r.get_center().x) < r.size.x * 0.25 and absf(z - r.get_center().y) < r.size.y * 0.25
			dec.fleurs_basses(Vector2(x, z), AbordsRoute.FLEURS[(h + (0 if coeur else 2)) % n])
			z += 0.6
		x += 0.6


static func _cloture(m: RouteMaillage, a: Vector2, b: Vector2) -> void:
	var l := a.distance_to(b)
	for y: float in [0.5, 1.0]:
		m.poutre(a, b, y, y + 0.1, 0.06, BOIS)
	for i in ceili(l / 3.0) + 1:
		m.poteau(a.move_toward(b, i * 3.0), 1.2, 0.12, BOIS.darkened(0.15))


# ═══════════ RN1, sortie sud ═══════════

static func _sortie_sud(u: Dictionary, regions: Regions) -> void:
	var racine: Node3D = u.racine
	var m := RouteMaillage.new()
	var dec := DecorRegion.new(racine, 3100)
	dec.portee_fixe = 260.0
	var rng := RandomNumberGenerator.new()
	rng.seed = 3100
	# deux rangs de platanes annoncent la ville
	var z := 318.0
	while z < 388.0:
		for x: float in [-9.6, 9.6]:
			if x > 0.0 or not COUR.grow(2.5).has_point(Vector2(x, z)):
				dec.arbre(x, z, 0.85 + 0.1 * rng.randf(), false, true, Arbres.Essence.PLATANE)
		z += 11.5
	if not await regions.tranche():
		return
	for r in SERRES:
		_serre(m, dec, r)
	m.dalle(COUR, 0.02, GRAVIER)
	m.dalle(Rect2(-32.0, 318.0, 5.0, 30.0), 0.019, GRAVIER)
	_boutique(dec, racine)
	if not await regions.tranche():
		return
	# planches de culture : des rangs de toutes les tailles
	for i in PLANCHES.size():
		var r := PLANCHES[i]
		m.dalle(r, 0.02, TERRE)
		for k in 4:
			var ton: Color = [Color("5d8a3c"), Color("7c9a4a"), Color("4f7a5a"), Color("8aa055")][(i * 2 + k) % 4]
			dec.haie(Vector2(r.position.x + 0.8, r.position.y + 1.1 + k * 1.6), Vector2(r.end.x - 0.8, r.position.y + 1.1 + k * 1.6), 0.35 + 0.16 * ((i + k) % 3), 0.75, 0.0, ton)
		if not await regions.tranche():
			return
	# jeunes arbres en pots, prêts à vendre, et sacs de terreau sur la cour
	for i in 12:
		var p := Vector2(COUR.position.x + 1.6 + (i % 6) * 2.0, COUR.position.y + 1.6 + (i / 6) * 2.2)
		var pot := Outils3D.cylindre(dec.fixe, 0.34, 0.5, Vector3(p.x, 0.25, p.y), Outils3D.materiau(Color("a8583a"), 0.9), 9)
		(pot.mesh as CylinderMesh).bottom_radius = 0.26
		dec.arbre(p.x, p.y, 0.3 + 0.05 * (i % 3), false, false, [Arbres.Essence.CYPRES, Arbres.Essence.TILLEUL, Arbres.Essence.BOULEAU][i % 3])
	for i in 5:
		for k in 3:
			_boite(dec, Vector3(0.7, 0.16, 0.42), Vector3(-12.2 + i * 0.8, 0.1 + k * 0.17, 343.0), [Color("3f7a3a"), Color("c9a227"), Color("7a4a2c")][(i + k) % 3], 0.5)
	dec.haie(Vector2(-60.0, 314.0), Vector2(-12.0, 314.0), 1.4, 0.8)
	dec.haie(Vector2(-60.5, 315.0), Vector2(-60.5, 384.0), 1.7, 0.8)
	_cloture(m, Vector2(-12.4, 353.5), Vector2(-12.4, 384.0))
	if not await regions.tranche():
		return
	# verger : rangs d'arbres taillés bas, caisses de récolte, clôture de bois
	var i := 0
	var x := VERGER.position.x + 5.0
	while x < VERGER.end.x - 3.0:
		z = VERGER.position.y + 5.0
		while z < VERGER.end.y - 3.0:
			dec.arbre(x + rng.randf_range(-0.3, 0.3), z, rng.randf_range(0.42, 0.52), false, true, Arbres.Essence.TILLEUL)
			if i % 7 == 3:
				_boite(dec, Vector3(1.1, 0.6, 0.9), Vector3(x + 1.7, 0.3, z), Color("b08a56"), 0.9)
				_boite(dec, Vector3(0.98, 0.1, 0.78), Vector3(x + 1.7, 0.6, z), Color("b8452c") if i % 2 else Color("c9b23a"), 0.6)
			i += 1
			z += 8.5
		x += 9.0
		if not await regions.tranche():
			return
	for c: Array in [[VERGER.position, Vector2(VERGER.position.x, VERGER.end.y)], [VERGER.position, Vector2(VERGER.end.x, VERGER.position.y)], [Vector2(VERGER.end.x, VERGER.position.y), VERGER.end], [Vector2(VERGER.position.x, VERGER.end.y), VERGER.end]]:
		_cloture(m, c[0], c[1])
	m.terminer(racine, Regions.VUE)
	if not await regions.tranche():
		return
	await dec.terminer()


## Serre tunnel : arceaux, bâche laiteuse en demi-cylindre, pignons et porte.
static func _serre(m: RouteMaillage, dec: DecorRegion, r: Rect2) -> void:
	m.dalle(r, 0.02, TERRE)
	var c := r.get_center()
	var ray := r.size.y * 0.5
	var bache := Color(0.83, 0.87, 0.86)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var point := func(k: int, x: float) -> Vector3:
		var a := PI * k / 10.0
		return Vector3(x, sin(a) * ray * 0.85, c.y - cos(a) * ray)
	for k in 10:
		var a := PI * (k + 0.5) / 10.0
		TerrePleinsPort._face(st, PackedVector3Array([point.call(k, r.position.x), point.call(k, r.end.x), point.call(k + 1, r.end.x), point.call(k + 1, r.position.x)]), Vector3(0, sin(a), -cos(a)))
		for x: float in [r.position.x, r.end.x]:
			TerrePleinsPort._face(st, PackedVector3Array([Vector3(x, 0, c.y), point.call(k, x), point.call(k + 1, x), Vector3(x, 0, c.y)]), Vector3(signf(x - c.x), 0, 0))
	dec.fixe.add_child(TerrePleinsPort._maille(st, bache, 0.35))
	for i in 9:
		var x := lerpf(r.position.x, r.end.x, i / 8.0)
		for k in 10:
			var a: Vector3 = point.call(k, x)
			var b: Vector3 = point.call(k + 1, x)
			var t := _boite(dec, Vector3(0.07, 0.07, a.distance_to(b) + 0.05), (a + b) * 0.5 * Vector3(1, 1.01, 1), Color(0.5, 0.53, 0.54), 0.5)
			t.rotation.x = -atan2(b.y - a.y, b.z - a.z)
	_boite(dec, Vector3(0.08, 2.2, 1.8), Vector3(r.end.x + 0.03, 1.1, c.y), Color("4d6a58"), 0.5)
	dec.collision(Vector3(c.x, 1.2, c.y), Vector3(r.size.x, 2.4, r.size.y * 0.9))


static func _boutique(dec: DecorRegion, racine: Node3D) -> void:
	var r := BOUTIQUE
	var c := r.get_center()
	dec.batiments.batiment({"x": c.x, "z": c.y, "w": r.size.x, "d": r.size.y, "H": 3.6, "devant": "N", "style": Batiments.ENDUIT, "teinte": Color(0.86, 0.8, 0.66),
		"toit": "pans", "teinte_toit": Color(0.55, 0.34, 0.26), "couleur_porte": Color(0.24, 0.4, 0.27)})
	dec.collision(Vector3(c.x, 2.0, c.y), Vector3(r.size.x, 4.0, r.size.y))
	# panneau au bord de la route, à lire en sortant de la ville comme en y entrant
	for s: float in [-1.0, 1.0]:
		_boite(dec, Vector3(0.12, 2.6, 0.12), Vector3(-8.6 + s * 1.5, 1.3, 322.6), BOIS)
		var en := Enseigne.creer(racine, "PÉPINIÈRE DU SUD", "Plants · Fruits · Légumes", Color("2f6b3c"), Color.WHITE, 3.4, 1.3, false, 120.0)
		en.position = Vector3(-8.6, 2.1, 322.6 + s * 0.08)
		en.rotation.y = 0.0 if s > 0.0 else PI


# ═══════════ Quai du Mistral ═══════════

static func quai_du_mistral(m: RouteMaillage, racine: Node3D) -> DecorRegion:
	var dec := DecorRegion.new(racine, 3200)
	dec.portee_fixe = PORTEE
	m.dalle(PROMENADE, 0.06, DALLES)
	# garde-corps blanc au bout, vers la plage, et muret bas au sud
	for x in range(938, 993, 6):
		_boite(dec, Vector3(0.5, 0.55, 0.5), Vector3(x, 0.3, PROMENADE.end.y - 0.3), Color("d9d4c6"))
		if x < 988 and (x - 938) / 6 % 3 != 2:
			_boite(dec, Vector3(5.5, 0.4, 0.34), Vector3(x + 3.0, 0.24, PROMENADE.end.y - 0.3), Color("e6e1d3"))
			_boite(dec, Vector3(5.6, 0.07, 0.44), Vector3(x + 3.0, 0.47, PROMENADE.end.y - 0.3), Color("cfc9b8"))
	var t := dec.trottoir(0.06)
	for x: float in [946.0, 957.0, 968.0, 978.0]:
		dec.arbre(x + 4.0, -1549.2, 0.72, false, true, Arbres.Essence.PIN)
		m._quad(Vector3(x + 3.3, 0.066, -1549.9), Vector3(x + 4.7, 0.066, -1549.9), Vector3(x + 4.7, 0.066, -1548.5), Vector3(x + 3.3, 0.066, -1548.5), TERRE)
		t.banc(Vector2(x, -1547.4), PI, x < 950.0)
	massif(m, dec, Rect2(940.0, -1550.6, 3.4, 2.4), 0.06)
	massif(m, dec, Rect2(962.6, -1550.4, 3.0, 2.0), 0.06)
	_cabines(dec)
	_kiosque(dec)
	# barques et voilier tirés au sec de l'autre côté du quai, casiers et bouées
	for i in BARQUES.size():
		_barque(dec, BARQUES[i], i)
	for i in 9:
		var p := Vector3(966.5 + (i % 3) * 0.95, 0.24 + (i / 3) * 0.44, -1573.0 + (i % 2) * 0.1)
		_boite(dec, Vector3(0.85, 0.4, 0.6), p, Color("6f5a3c").darkened(0.08 * (i % 3)), 0.95)
		_boite(dec, Vector3(0.87, 0.05, 0.62), p + Vector3(0, 0.08, 0), Color("3c6b74"))
	for i in 5:
		var b := Outils3D.cylindre(dec.fixe, 0.26, 0.4, Vector3(970.6 + i * 0.62, 0.2, -1572.6 + (i % 2) * 0.5), Outils3D.materiau([Color("d8501e"), Color("e9e4d6"), Color("d8b020")][i % 3], 0.5), 10)
		b.rotation.z = PI * 0.5 if i % 2 else 0.0
	dec.haie(Vector2(950.0, -1579.0), Vector2(980.0, -1579.0), 0.9, 0.8)
	for x: float in [946.0, 975.5, 982.0]:
		dec.arbre(x, -1576.0, 0.75, false, true, Arbres.Essence.PIN)
	return dec


## Cabines de plage aux couleurs vives, portes à lattes vers le quai.
static func _cabines(dec: DecorRegion) -> void:
	var tons: Array[Color] = [Color("2f78a8"), Color("e8e2d2"), Color("c8452f"), Color("e2b43a"), Color("3f8a6a"), Color("e8e2d2"), Color("2f78a8")]
	for i in 7:
		var x := CABINES.position.x + 1.1 + i * 2.45
		var z := CABINES.get_center().y
		var c := tons[i]
		_boite(dec, Vector3(2.0, 2.2, 2.0), Vector3(x, 1.2, z), c)
		for s: float in [-1.0, 1.0]:
			var pan := _boite(dec, Vector3(1.28, 0.07, 2.3), Vector3(x + s * 0.55, 2.56, z), Color("6b7378"))
			pan.rotation.z = -s * 0.5
		_boite(dec, Vector3(0.95, 1.8, 0.05), Vector3(x, 1.05, z - 1.02), Color("f2eee2") if i % 2 == 0 else Color("3a6f8f"))
		for k in 5:
			_boite(dec, Vector3(0.8, 0.03, 0.02), Vector3(x, 0.45 + k * 0.3, z - 1.05), Color(0.35, 0.38, 0.4))
		_boite(dec, Vector3(2.1, 0.1, 2.5), Vector3(x, 0.06, z - 0.2), Color("a58a62"))
	dec.collision(Vector3(CABINES.get_center().x, 1.2, CABINES.get_center().y), Vector3(CABINES.size.x, 2.4, CABINES.size.y))


## Kiosque à glaces, volet ouvert, trois parasols devant.
static func _kiosque(dec: DecorRegion) -> void:
	var c := KIOSQUE.get_center()
	_boite(dec, Vector3(KIOSQUE.size.x, 1.1, KIOSQUE.size.y), Vector3(c.x, 0.6, c.y), Color("e9e4d6"))
	_boite(dec, Vector3(KIOSQUE.size.x - 0.2, 1.1, KIOSQUE.size.y - 0.2), Vector3(c.x, 1.7, c.y), Color(0.12, 0.13, 0.15), 0.4)
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			_boite(dec, Vector3(0.12, 1.2, 0.12), Vector3(c.x + sx * (KIOSQUE.size.x * 0.5 - 0.06), 1.7, c.y + sz * (KIOSQUE.size.y * 0.5 - 0.06)), Color("e9e4d6"))
	for i in 7:
		_boite(dec, Vector3(KIOSQUE.size.x / 7.0 + 0.1, 0.12, KIOSQUE.size.y + 1.2), Vector3(KIOSQUE.position.x + (i + 0.5) * KIOSQUE.size.x / 7.0, 2.36, c.y), Color("3a8fa8") if i % 2 else Color("f2eee2"))
	_boite(dec, Vector3(1.7, 0.45, 0.08), Vector3(c.x, 2.75, c.y - 0.9), Color("3a8fa8"))
	dec.collision(Vector3(c.x, 1.2, c.y), Vector3(KIOSQUE.size.x, 2.4, KIOSQUE.size.y))
	for i in 3:
		var p := Vector3(975.0 + i * 2.6, 0.06, -1552.4 + (i % 2) * 0.5)
		_boite(dec, Vector3(0.05, 2.2, 0.05), p + Vector3(0, 1.1, 0), Color(0.85, 0.85, 0.83), 0.4)
		var toile := Outils3D.cylindre(dec.fixe, 1.15, 0.4, p + Vector3(0, 2.15, 0), Outils3D.materiau([Color("d8501e"), Color("e9e4d6"), Color("2f78a8")][i], 0.9), 8)
		(toile.mesh as CylinderMesh).top_radius = 0.05
		Outils3D.cylindre(dec.fixe, 0.36, 0.05, p + Vector3(0, 0.72, 0), Outils3D.materiau(Color("e6e2d6"), 0.5), 10)


static func _barque(dec: DecorRegion, p: Vector2, i: int) -> void:
	var long: float = [5.0, 4.4, 6.0][i]
	var base := Vector3(p.x, 0.28, p.y)
	dec.fixe.add_child(TerrePleinsPort._coque(base, long, long * 0.36, long * 0.18, 0.0, 0.55, Color("8f2c22") if i % 2 else Color("2b3a4a")))
	dec.fixe.add_child(TerrePleinsPort._coque(base, long, long * 0.36, long * 0.18, 0.55, 1.0, [Color("e9e6dc"), Color("3f8a6a"), Color("e2b43a")][i]))
	dec.fixe.add_child(TerrePleinsPort._pont(base - Vector3(0, 0.12, 0), long, long * 0.34, long * 0.18, Color("a58a62")))
	for z: float in [-0.12, 0.18]:
		_boite(dec, Vector3(long * 0.3, 0.05, 0.26), base + Vector3(0, long * 0.17, z * long), Color("c2a273"))
	for z: float in [-0.25, 0.25]:
		_boite(dec, Vector3(long * 0.3, 0.24, 0.2), Vector3(p.x, 0.12, p.y + z * long), BOIS)
	dec.collision(Vector3(p.x, 0.6, p.y), Vector3(long * 0.34, 1.2, long))


# ═══════════ Pelouses des Pins ═══════════

## Devant le centre commercial (rue des Tilleuls) et à l'angle de l'avenue, de part et d'autre de la concession : haies, massifs, bancs.
static func pelouses_des_pins(m: RouteMaillage, dec: DecorRegion) -> void:
	var t := dec.trottoir(0.0)
	var pieds := dec.pieds()          # une seule fois : elle relit tous les arbres de la région
	var libre := func(x: float, z: float) -> bool: return not pieds.any(func(p: Vector2) -> bool: return p.distance_to(Vector2(x, z)) < 2.2)
	for i in 5:
		var x := 72.0 + i * 15.0
		dec.haie(Vector2(x - 5.5, 1268.6), Vector2(x + 5.5, 1268.6), 0.75, 0.7)
		massif(m, dec, Rect2(x - 2.2, 1271.2, 4.4, 2.0))
		if i < 4:
			var ax := x + 7.5
			m.dalle(Rect2(ax - 0.9, 1266.2, 1.8, 10.4), 0.02, DALLES)
			if libre.call(ax + 2.6, 1272.0):
				dec.arbre(ax + 2.6, 1272.0, 0.7, false, true, Arbres.Essence.TILLEUL)
			t.banc(Vector2(ax - 1.9, 1272.6), PI * 0.5, i % 2 == 0)
	m.dalle(Rect2(66.0, 1275.0, 78.0, 1.6), 0.021, DALLES)
	# l'angle de l'avenue et de la rue des Tilleuls, au pied de la concession
	dec.haie(Vector2(9.0, 1230.0), Vector2(9.0, 1249.0), 0.75, 0.7)
	dec.haie(Vector2(12.0, 1251.4), Vector2(33.0, 1251.4), 0.75, 0.7)
	var allee := Chemin.new(PackedVector2Array([Vector2(7.0, 1227.0), Vector2(14.0, 1234.0), Vector2(20.0, 1241.0), Vector2(35.5, 1252.8)]))
	m.ruban(allee, [[-0.85, 0.85, 0.02, RouteMaillage.TROTTOIR, -4.67]], 0.0, allee.longueur, 40.0)
	massif(m, dec, Rect2(12.0, 1241.5, 4.0, 4.0))
	massif(m, dec, Rect2(27.5, 1238.5, 5.0, 2.4))
	t.banc(Vector2(18.4, 1243.4), -PI * 0.75, false)
	t.banc(Vector2(24.6, 1242.6), PI * 1.15, false)
	for a: Array in [[12.5, 1237.5, 0.75], [22.0, 1247.0, 0.8], [30.0, 1245.5, 0.7], [24.5, 1236.0, 0.65]]:
		if libre.call(a[0], a[1]):
			dec.arbre(a[0], a[1], a[2], false, true, Arbres.Essence.TILLEUL)
