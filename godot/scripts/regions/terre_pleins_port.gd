class_name TerrePleinsPort
extends RefCounted
## Ce qui occupe les terre-pleins du port, entre les entrepôts, les cuves et les rues : réserve de conteneurs vides, remorques en
## attente, parc à tubes et à tourets, vrac en cases, petit chantier naval, tuyauteries des cuves, bandes plantées de l'avenue.
## Posé par RegionPort. Les conteneurs rejoignent le semis de la région ; le reste est fondu par carré et disparaît vite au loin.

const PORTEE := 190.0          ## m : au-delà, plus rien que des points
## Emprises [x, z, largeur, profondeur] : libres de bâtiment et de chaussée (tests/domaines/regions.gd).
const CONTENEURS: Array[Rect2] = [Rect2(1652, 548, 51, 26), Rect2(1652, 590, 51, 22), Rect2(1566, 86, 51, 18)]
const REMORQUES: Array[Rect2] = [Rect2(1660, 634, 50, 15), Rect2(1664, 92, 62, 15)]
const TUBES: Array[Rect2] = [Rect2(1776, 226, 30, 15), Rect2(1660, 332, 26, 20)]
const TOURETS: Array[Rect2] = [Rect2(1776, 200, 16, 16), Rect2(1694, 334, 20, 16)]
const VRAC: Array[Rect2] = [Rect2(1776, 110, 30, 13), Rect2(1570, 690, 40, 13)]
const CAISSES: Array[Rect2] = [Rect2(1794, 200, 22, 15), Rect2(1809, 109, 17, 14), Rect2(1615, 690, 22, 13)]
## Engins [x, z, cap, genre] : 0 chariot à conteneurs, 1 chargeuse, 2 chariot élévateur.
const ENGINS: Array[Array] = [[1713.0, 607.0, -PI * 0.5, 0], [1800.5, 129.5, 2.6, 1], [1588.0, 709.0, 3.5, 1], [1811.0, 222.0, -1.9, 2], [1690.0, 342.0, 1.2, 2], [1796.0, 703.5, 0.5, 2]]
const TAILLE_ENGINS: Array[Vector2] = [Vector2(4.4, 11.0), Vector2(2.9, 7.6), Vector2(1.5, 4.0)]
const CHANTIER := Rect2(1775, 656, 40, 92)
const CUVES: Array[Rect2] = [Rect2(1818, 163, 66, 24), Rect2(1818, 688, 150, 64)]
## Bandes plantées le long de l'Avenue des Docks : [x, z de, à] ; interrompues aux sorties de camions.
const BANDES: Array[Vector3] = [Vector3(1751.3, 168, 198), Vector3(1751.3, 232, 274), Vector3(1751.3, 306, 352), Vector3(1751.3, 578, 626), Vector3(1751.3, 664, 708),
	Vector3(1768.7, 128, 190), Vector3(1768.7, 204, 246), Vector3(1768.7, 656, 750)]
const ACIER := Color(0.42, 0.44, 0.46)
const BETON := Color("aaa79f")


static func emprises() -> Array[Rect2]:
	var l: Array[Rect2] = [CHANTIER]
	for t: Array in [CONTENEURS, REMORQUES, TUBES, TOURETS, VRAC, CAISSES]:
		for r: Rect2 in t:
			l.append(r)
	for e in ENGINS:
		if e[3] != 2 or e[1] < 690.0:          # le petit chariot du chantier naval est chez lui
			l.append(Rect2(e[0], e[1], 0, 0).grow(TAILLE_ENGINS[e[3]].x * 0.5))
	for b in BANDES:
		l.append(Rect2(b.x - 1.0, b.y, 2.0, b.z - b.y))
	return l


## `bati` : les volumes du port, que rejoignent les blocs posés ici (aucun appel de plus).
static func construire(m: RouteMaillage, racine: Node3D, conteneurs: Array, bati: Batiments, regions: Regions) -> DecorRegion:
	var dec := DecorRegion.new(racine, 7011)
	var a_lui := dec.batiments
	dec.batiments = bati
	dec.portee_fixe = PORTEE
	dec.portee_arbres = 260.0
	var rng := RandomNumberGenerator.new()
	rng.seed = 7011
	for r in CONTENEURS:
		_conteneurs(m, dec, rng, r, conteneurs)
		if not await regions.tranche():
			return dec
	for r in REMORQUES:
		_remorques(m, dec, rng, r, conteneurs)
		if not await regions.tranche():
			return dec
	for r in TUBES:
		_tubes(dec, rng, r)
		if not await regions.tranche():
			return dec
	for r in TOURETS:
		_tourets(dec, rng, r)
		if not await regions.tranche():
			return dec
	for r in VRAC:
		_vrac(dec, r)
		if not await regions.tranche():
			return dec
	for r in CAISSES:
		_caisses(m, dec, rng, r)
		if not await regions.tranche():
			return dec
	for e in ENGINS:
		_engin(dec, Vector2(e[0], e[1]), e[2], e[3])
		if not await regions.tranche():
			return dec
	_marquages(m)
	if not await regions.tranche():
		return dec
	for i in 5:
		_bateau(dec, CHANTIER.position + Vector2(9.0 + (i % 2) * 19.0, 11.0 + (i / 2) * 22.0 + (i % 2) * 5.0), i)
		if not await regions.tranche():
			return dec
	_hangar(dec, Rect2(CHANTIER.position.x + 4.0, CHANTIER.end.y - 15.0, 34.0, 13.0))
	_cuves(dec)
	if not await regions.tranche():
		return dec
	for b in BANDES:
		_bande(m, dec, rng, b)
	await _arrieres(m, dec, rng, conteneurs, regions)
	dec.batiments = a_lui
	return dec


static func _boite(dec: DecorRegion, taille: Vector3, pos: Vector3, c: Color, rugosite: float = 0.8) -> MeshInstance3D:
	return Outils3D.boite(dec.fixe, taille, pos, Outils3D.materiau(c, rugosite))


## Le même, sans matière à lui : il rejoint le bâti du port, un seul appel pour tout.
static func _bloc(dec: DecorRegion, taille: Vector3, pos: Vector3, c: Color) -> void:
	RegionPort._uni(dec.batiments, pos, taille, c)


static func _trait(m: RouteMaillage, r: Rect2, c := Color(0.72, 0.58, 0.1, 0.0)) -> void:
	m._quad(Vector3(r.position.x, 0.03, r.position.y), Vector3(r.end.x, 0.03, r.position.y), Vector3(r.end.x, 0.03, r.end.y), Vector3(r.position.x, 0.03, r.end.y), c)


static func _tour(m: RouteMaillage, r: Rect2) -> void:
	for q: Rect2 in [Rect2(r.position, Vector2(r.size.x, 0.15)), Rect2(r.position.x, r.end.y - 0.15, r.size.x, 0.15), Rect2(r.position, Vector2(0.15, r.size.y)), Rect2(r.end.x - 0.15, r.position.y, 0.15, r.size.y)]:
		_trait(m, q)


## Conteneurs vides : des piles inégales sur un carreau peint.
static func _conteneurs(m: RouteMaillage, dec: DecorRegion, rng: RandomNumberGenerator, r: Rect2, conteneurs: Array) -> void:
	_tour(m, r)
	var haut := 0
	for i in floori(r.size.x / 12.5):
		for j in floori((r.size.y - 1.0) / 2.6):
			var nb := clampi(roundi(3.4 - absf(i - 1.4) * 0.9 + rng.randf_range(-1.2, 0.8)), 0, 4)
			haut = maxi(haut, nb)
			var p := Vector3(r.position.x + 6.6 + i * 12.5, 0, r.position.y + 1.8 + j * 2.6)
			for k in nb:
				conteneurs.append([Transform3D(Basis(), p + Vector3(rng.randf_range(-0.12, 0.12), 1.3 + k * 2.6, 0)), RegionPort._teinte(rng)])
			if nb > 0:
				dec.collision(p + Vector3(0, nb * 1.3, 0), Vector3(12.2, nb * 2.6, 2.5))


## Remorques dételées, côte à côte, sur leurs béquilles.
static func _remorques(m: RouteMaillage, dec: DecorRegion, rng: RandomNumberGenerator, r: Rect2, conteneurs: Array) -> void:
	var nb := floori(r.size.x / 4.2)
	for i in nb + 1:
		_trait(m, Rect2(r.position.x + i * 4.2, r.position.y, 0.14, r.size.y), Color(0.66, 0.66, 0.62, 0.0))
	var pneu := Outils3D.materiau(Color(0.09, 0.09, 0.1), 0.9)
	for i in nb:
		if rng.randf() < 0.28:
			continue
		var x := r.position.x + (i + 0.5) * 4.2
		var z := r.position.y + 7.2 + rng.randf_range(-0.4, 0.4)
		_bloc(dec, Vector3(1.0, 0.3, 13.4), Vector3(x, 1.0, z), Color(0.16, 0.17, 0.19))
		for s: float in [-1.0, 1.0]:
			_bloc(dec, Vector3(0.14, 1.0, 0.14), Vector3(x + s * 0.8, 0.5, z - 4.2), Color(0.3, 0.31, 0.33))
			for rz: float in [3.6, 4.9]:
				var roue := Outils3D.cylindre(dec.fixe, 0.5, 0.35, Vector3(x + s * 1.02, 0.5, z + rz), pneu, 12)
				(roue.mesh as CylinderMesh).rings = 0
				roue.rotation.z = PI * 0.5
		if rng.randf() < 0.75:
			conteneurs.append([Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(x, 2.45, z)), RegionPort._teinte(rng)])
		dec.collision(Vector3(x, 1.5, z), Vector3(2.5, 3.0, 13.4))


## Tubes d'acier en pyramide sur des cales, retenus par des poteaux.
static func _tubes(dec: DecorRegion, rng: RandomNumberGenerator, r: Rect2) -> void:
	var teintes: Array[Color] = [Color("6f7c86"), Color("8a4a30"), Color("2f5f4a")]
	var long := minf(r.size.x - 2.0, 12.0)
	var z := r.position.y + 2.6
	var i := 0
	while z < r.end.y - 2.0:
		var rayon: float = [0.42, 0.3, 0.55][i % 3]
		var bas: int = [5, 6, 4][i % 3]
		var mat := Outils3D.materiau(teintes[(i + roundi(r.position.x)) % 3], 0.5, 0.3)
		for cote in floori(r.size.x / (long + 1.0)):
			var x := r.position.x + 1.0 + long * 0.5 + cote * (long + 1.0)
			for rang in (bas if rng.randf() < 0.6 else bas - 2):
				for k in bas - rang:
					var t := Outils3D.cylindre(dec.fixe, rayon, long, Vector3(x, 0.15 + rayon + rang * rayon * 1.74, z + (k - (bas - rang - 1) * 0.5) * rayon * 2.0), mat, 10)
					t.rotation.z = PI * 0.5
			for s: float in [-0.35, 0.35]:
				_boite(dec, Vector3(0.25, 0.15, bas * rayon * 2.0 + 0.6), Vector3(x + s * long, 0.075, z), Color("8a6a44"))
				for c: float in [-1.0, 1.0]:
					_boite(dec, Vector3(0.12, 1.5, 0.12), Vector3(x + s * long, 0.75, z + c * (bas * rayon + 0.12)), Color("c8a020"))
			dec.collision(Vector3(x, 0.9, z), Vector3(long, 1.8, bas * rayon * 2.0))
		z += 5.4
		i += 1


## Tourets de câble, debout ou couchés.
static func _tourets(dec: DecorRegion, rng: RandomNumberGenerator, r: Rect2) -> void:
	var bois := Outils3D.materiau(Color("a07c4e"), 0.9)
	for i in floori(r.size.x / 3.4):
		for j in floori(r.size.y / 3.6):
			if rng.randf() < 0.25:
				continue
			var p := Vector3(r.position.x + 1.7 + i * 3.4, 0, r.position.y + 1.8 + j * 3.6)
			var ray := rng.randf_range(0.8, 1.25)
			var cable := Outils3D.materiau([Color(0.1, 0.1, 0.11), Color("b5521f"), Color("24486e")][rng.randi() % 3], 0.6)
			var couche := rng.randf() < 0.3
			for d: Array in [[-0.55, ray, 0.1, bois], [0.55, ray, 0.1, bois], [0.0, ray * 0.72, 1.0, cable]]:
				var c := Outils3D.cylindre(dec.fixe, d[1], d[2], p + (Vector3(0, 0.6 + float(d[0]), 0) if couche else Vector3(d[0], ray, 0)), d[3], 14)
				if not couche:
					c.rotation.z = PI * 0.5
			dec.collision(p + Vector3(0, 0.9, 0), Vector3(ray * 2.0 if couche else 1.3, 1.8, ray * 2.0))


## Caisses de bois, palettes filmées et grands sacs, en rangs inégaux dans un carreau peint.
static func _caisses(m: RouteMaillage, dec: DecorRegion, rng: RandomNumberGenerator, r: Rect2) -> void:
	_tour(m, r)
	var x := r.position.x + 1.6
	while x < r.end.x - 1.2:
		var z := r.position.y + 1.6
		while z < r.end.y - 1.2:
			if rng.randf() < 0.24:
				z += 2.7
				continue
			var p := Vector3(x + rng.randf_range(-0.15, 0.15), 0, z)
			var nb := rng.randi_range(1, 3)
			match rng.randi() % 3:
				0:          # caisses clouées, deux traverses
					for k in nb:
						var y := 0.55 + k * 1.1
						_bloc(dec, Vector3(1.8, 1.0, 1.5), p + Vector3(0, y, 0), Color("b08a56").darkened(0.06 * k))
						for s: float in [-0.6, 0.6]:
							_bloc(dec, Vector3(0.14, 1.04, 1.56), p + Vector3(s, y, 0), Color("8f6c3f"))
				1:          # palettes filmées
					for k in nb:
						var y := k * 1.25
						_bloc(dec, Vector3(1.2, 0.14, 1.0), p + Vector3(0, y + 0.07, 0), Color("96744a"))
						_bloc(dec, Vector3(1.15, 1.05, 0.95), p + Vector3(0, y + 0.67, 0), [Color("c9ced1"), Color("3f6f9a"), Color("d8d2c2")][rng.randi() % 3])
				_:          # grands sacs, affaissés
					for k in mini(nb, 2):
						var sac := Outils3D.cylindre(dec.fixe, 0.62, 1.0, p + Vector3(0, 0.5 + k * 1.0, 0), Outils3D.materiau(Color("e2dfd4"), 0.9), 8)
						(sac.mesh as CylinderMesh).top_radius = 0.56
						(sac.mesh as CylinderMesh).rings = 0
			z += 2.7
		x += 2.9
	dec.collision(Vector3(r.get_center().x, 0.8, r.get_center().y), Vector3(r.size.x - 1.0, 1.6, r.size.y - 1.0))


static func _engin(dec: DecorRegion, p: Vector2, cap: float, genre: int) -> void:
	var n := Node3D.new()
	n.position = Vector3(p.x, 0, p.y)
	n.rotation.y = cap
	dec.fixe.add_child(n)
	var b := func(l: float, h: float, e: float, x: float, y: float, z: float, c: Color, rugosite: float = 0.55) -> MeshInstance3D:
		return Outils3D.boite(n, Vector3(l, h, e), Vector3(x, y, z), Outils3D.materiau(c, rugosite))
	var roue := func(x: float, z: float, ray: float, large: float) -> void:
		for c: Array in [[ray, large, Color(0.07, 0.07, 0.075)], [ray * 0.5, large + 0.04, Color("c9a227")]]:
			Outils3D.cylindre(n, c[0], c[1], Vector3(x, ray, z), Outils3D.materiau(c[2], 0.85), 14).rotation.z = PI * 0.5
	var noir := Color(0.1, 0.105, 0.11)
	var vitre := Color(0.1, 0.15, 0.19)
	var t := TAILLE_ENGINS[genre]
	match genre:
		0:          # chariot à conteneurs : châssis, contrepoids, cabine, bras télescopique et son cadre
			var teinte := Color("c8501e")
			b.call(3.0, 1.1, 7.0, 0, 1.35, -0.6, teinte)
			b.call(3.2, 1.5, 1.6, 0, 1.75, -4.3, noir)
			for s: float in [-1.0, 1.0]:
				roue.call(s * 1.75, 2.1, 0.85, 0.75)
				roue.call(s * 1.55, -3.1, 0.75, 0.6)
				b.call(0.18, 0.5, 2.6, s * 1.75, 1.95, 2.1, teinte.darkened(0.15))
			b.call(1.5, 1.6, 1.7, 0, 2.9, -1.0, vitre, 0.2)
			b.call(1.6, 0.12, 1.8, 0, 3.75, -1.0, teinte)
			var bras: MeshInstance3D = b.call(0.8, 0.9, 7.6, 1.0, 4.1, 0.6, teinte.lightened(0.05))
			bras.rotation.x = -0.42
			var pointe: MeshInstance3D = b.call(0.55, 0.62, 2.6, 1.0, 6.2, 5.1, noir)
			pointe.rotation.x = -0.42
			b.call(0.3, 1.6, 0.3, 1.0, 5.9, 5.9, noir)
			b.call(6.0, 0.35, 0.5, 0, 5.1, 5.9, Color("d8b020"))
			for s: float in [-1.0, 1.0]:
				b.call(0.35, 0.4, 2.3, s * 2.9, 5.0, 5.9, Color("d8b020"))
		1:          # chargeuse : deux demi-châssis, cabine, bras et godet au sol
			var jaune := Color("d8a11c")
			b.call(1.7, 1.1, 2.6, 0, 1.55, -1.9, jaune)
			b.call(1.5, 0.9, 1.7, 0, 1.2, 0.9, jaune.darkened(0.1))
			b.call(1.1, 1.0, 1.5, 0, 1.45, -0.15, jaune.darkened(0.25))          # l'articulation, et la cabine posée dessus
			b.call(1.5, 0.5, 1.5, 0, 2.1, -0.35, jaune)
			b.call(1.4, 1.1, 1.4, 0, 2.85, -0.35, vitre, 0.2)
			b.call(1.55, 0.1, 1.6, 0, 3.45, -0.35, jaune)
			for s: float in [-1.0, 1.0]:
				roue.call(s * 1.05, 1.1, 0.72, 0.55)
				roue.call(s * 1.05, -1.8, 0.72, 0.55)
				var b2: MeshInstance3D = b.call(0.2, 0.34, 2.4, s * 0.55, 1.25, 2.1, jaune)
				b2.rotation.x = 0.36
			b.call(2.7, 0.12, 1.1, 0, 0.14, 3.5, noir)
			var dos: MeshInstance3D = b.call(2.7, 1.15, 0.12, 0, 0.66, 2.98, noir)
			dos.rotation.x = -0.25
			for s: float in [-1.0, 1.0]:
				b.call(0.08, 0.8, 1.0, s * 1.32, 0.5, 3.4, noir)
		_:          # chariot élévateur
			var bleu := Color("2f6f9a")
			b.call(1.15, 0.75, 1.9, 0, 0.75, -0.3, bleu)
			b.call(1.1, 0.85, 0.45, 0, 0.95, -1.35, noir)
			b.call(0.55, 0.5, 0.12, 0, 1.4, -0.75, noir)
			b.call(1.1, 0.06, 1.3, 0, 2.15, -0.35, noir)
			for s: float in [-1.0, 1.0]:
				b.call(0.06, 1.1, 0.06, s * 0.5, 1.6, 0.25, noir)
				b.call(0.06, 1.1, 0.06, s * 0.5, 1.6, -0.95, noir)
				b.call(0.1, 2.5, 0.12, s * 0.33, 1.35, 0.85, Color("4a4d50"))
				b.call(0.12, 0.05, 1.15, s * 0.28, 0.25, 1.45, Color("4a4d50"))
				roue.call(s * 0.52, 0.45, 0.32, 0.24)
				roue.call(s * 0.52, -0.95, 0.28, 0.22)
			b.call(1.2, 0.14, 1.0, 0, 0.36, 1.5, Color("96744a"))
			b.call(1.1, 0.8, 0.9, 0, 0.84, 1.5, Color("b08a56"), 0.9)
	dec.collision(Vector3(p.x, 1.2, p.y), Vector3(t.x * 0.85, 2.4, t.y * 0.85), cap)


## Peintures de la dalle : voies de circulation pointillées et fléchées entre les zones, passages piétons, hachures interdites.
static func _marquages(m: RouteMaillage) -> void:
	var blanc := Color(0.6, 0.6, 0.57, 0.0)
	# [x, z de, à] le long de z ; [z, x de, à] le long de x
	for v: Array in [[1712.0, 536.0, 630.0], [1719.5, 536.0, 630.0], [1809.0, 130.0, 196.0], [1815.0, 130.0, 160.0], [1689.0, 322.0, 372.0]]:
		var z: float = v[1]
		while z < float(v[2]) - 1.5:
			_trait(m, Rect2(float(v[0]) - 0.07, z, 0.14, 2.0), blanc)
			z += 4.0
	for v: Array in [[581.5, 1652.0, 1725.0], [616.5, 1652.0, 1710.0], [218.5, 1776.0, 1816.0], [126.5, 1776.0, 1826.0], [706.5, 1570.0, 1640.0]]:
		var x: float = v[1]
		while x < float(v[2]) - 1.5:
			_trait(m, Rect2(x, float(v[0]) - 0.07, 2.0, 0.14), blanc)
			x += 4.0
	for f: Array in [[1715.7, 548.0, 1.0], [1715.7, 588.0, 1.0], [1715.7, 622.0, -1.0], [1812.0, 150.0, 1.0], [1812.0, 180.0, 1.0]]:
		var s: float = f[2]
		_trait(m, Rect2(float(f[0]) - 0.1, minf(f[1], float(f[1]) + s * 2.4), 0.2, 2.4), blanc)
		var bout := Vector3(f[0], 0.03, float(f[1]) + s * 3.9)
		var g := Vector3(float(f[0]) - 0.6 * s, 0.03, float(f[1]) + s * 2.4)
		var d := Vector3(float(f[0]) + 0.6 * s, 0.03, float(f[1]) + s * 2.4)
		m._quad(d, bout, bout, g, blanc)
	# hachures jaunes : rien ne se pose devant les engins ni entre les tubes et les tourets
	for r: Rect2 in [Rect2(1704, 596, 7, 14), Rect2(1794, 217, 20, 3.5), Rect2(1776, 217, 14, 3.5)]:
		_tour(m, r)
		var p := r.position.x
		while p < r.end.x - 1.9:
			m._quad(Vector3(p, 0.03, r.end.y), Vector3(p + 1.6, 0.03, r.position.y), Vector3(p + 1.85, 0.03, r.position.y), Vector3(p + 0.25, 0.03, r.end.y), Color(0.72, 0.58, 0.1, 0.0))
			p += 1.9


## Vrac en cases de blocs de béton, ouvertes au sud.
static func _vrac(dec: DecorRegion, r: Rect2) -> void:
	var nb := floori(r.size.x / 10.0)
	var teintes: Array[Color] = [Color("c9b184"), Color("8b8984"), Color("3a3835"), Color("9c5f3c")]
	for i in nb + 1:
		var x := r.position.x + i * 10.0
		for k in 2:
			_boite(dec, Vector3(0.8, 0.96, r.size.y - 2.0), Vector3(x, 0.48 + k, r.position.y + r.size.y * 0.5 - 1.0), BETON.darkened(0.05 * ((i + k) % 3)))
		dec.collision(Vector3(x, 1.0, r.position.y + r.size.y * 0.5 - 1.0), Vector3(0.8, 2.0, r.size.y - 2.0))
	for k in 2:
		_boite(dec, Vector3(nb * 10.0, 0.96, 0.8), Vector3(r.position.x + nb * 5.0, 0.48 + k, r.position.y + 0.4), BETON.darkened(0.08 * k))
	dec.collision(Vector3(r.position.x + nb * 5.0, 1.0, r.position.y + 0.4), Vector3(nb * 10.0, 2.0, 0.8))
	for i in nb:
		var c := teintes[(i + roundi(r.position.y)) % 4]
		for t: Array in [[0.0, 4.6, 2.5], [-2.0, 3.0, 1.6], [2.3, 3.2, 1.5]]:
			var cone := CylinderMesh.new()
			cone.top_radius = 0.35
			cone.bottom_radius = t[1]
			cone.height = t[2]
			cone.radial_segments = 11
			cone.rings = 1
			var mi := MeshInstance3D.new()
			mi.mesh = cone
			mi.material_override = Outils3D.materiau(c, 0.97)
			mi.position = Vector3(r.position.x + 5.0 + i * 10.0 + float(t[0]) * 0.8, float(t[2]) * 0.5 - 0.05, r.position.y + 5.2 + absf(t[0]) * 0.5)
			dec.fixe.add_child(mi)
		dec.collision(Vector3(r.position.x + 5.0 + i * 10.0, 0.9, r.position.y + 5.0), Vector3(7.0, 1.8, 6.0))


# ═══════════ Chantier naval ═══════════

## Petit bateau de pêche ou voilier au sec, sur son ber, l'étrave au nord.
static func _bateau(dec: DecorRegion, p: Vector2, i: int) -> void:
	var long: float = [11.0, 9.0, 12.5, 8.5, 10.0][i]
	var large := long * 0.3
	var haut := long * 0.2
	var bas := 1.0
	var coque: Color = [Color("e9e6dc"), Color("24527a"), Color("8f2c22"), Color("e9e6dc"), Color("2e6a4c")][i]
	var oeuvres: Color = [Color("8f2c22"), Color("7a2a22"), Color("2b2f33"), Color("24527a"), Color("7a2a22")][i]
	var base := Vector3(p.x, bas, p.y)
	dec.fixe.add_child(_coque(base, long, large, haut, 0.0, 0.5, oeuvres))
	dec.fixe.add_child(_coque(base, long, large, haut, 0.5, 1.0, coque))
	dec.fixe.add_child(_pont(base, long, large, haut, Color("b08a5a")))
	# ber : deux traverses, six béquilles
	for z: float in [-0.25, 0.28]:
		_boite(dec, Vector3(large * 0.9, 0.3, 0.35), Vector3(p.x, bas - 0.1, p.y + z * long), Color("7a5c3a"))
		_boite(dec, Vector3(0.9, bas - 0.2, 0.5), Vector3(p.x, (bas - 0.2) * 0.5, p.y + z * long), BETON)
		for s: float in [-1.0, 1.0]:
			var b := _boite(dec, Vector3(0.12, haut * 0.62 + bas, 0.12), Vector3(p.x + s * large * 0.47, (haut * 0.55 + bas) * 0.5, p.y + z * long), Color("c8a020"))
			b.rotation.z = s * 0.16
	var y := bas + haut
	if i % 2 == 1:          # voilier : rouf bas, mât, bôme
		_boite(dec, Vector3(large * 0.5, 0.5, long * 0.32), Vector3(p.x, y + 0.15, p.y), Color("e4e1d6"))
		Outils3D.cylindre(dec.fixe, 0.07, long * 1.05, Vector3(p.x, y + long * 0.52, p.y - long * 0.08), Outils3D.materiau(Color(0.7, 0.72, 0.74), 0.4, 0.5), 7)
		_boite(dec, Vector3(0.1, 0.14, long * 0.4), Vector3(p.x, y + 1.3, p.y + long * 0.13), Color("d9d4c4"))
	else:                   # pêche : timonerie à l'arrière, portique
		_boite(dec, Vector3(large * 0.55, 1.9, long * 0.2), Vector3(p.x, y + 0.75, p.y + long * 0.16), Color("ece9e0"))
		_boite(dec, Vector3(large * 0.57, 0.6, long * 0.205), Vector3(p.x, y + 1.15, p.y + long * 0.16), Color(0.1, 0.14, 0.18), 0.2)
		_boite(dec, Vector3(large * 0.65, 0.1, long * 0.25), Vector3(p.x, y + 1.75, p.y + long * 0.16), coque.darkened(0.2))
		for s: float in [-1.0, 1.0]:
			_boite(dec, Vector3(0.1, 2.4, 0.1), Vector3(p.x + s * large * 0.3, y + 1.0, p.y + long * 0.36), ACIER)
		_boite(dec, Vector3(large * 0.66, 0.1, 0.1), Vector3(p.x, y + 2.2, p.y + long * 0.36), ACIER)
	dec.collision(Vector3(p.x, 1.6, p.y), Vector3(large, 3.2, long))


## Demi-largeur (parts de la largeur) de la coque à la hauteur v (0 quille … 1 plat-bord) et à l'abscisse u (0 étrave … 1 tableau).
static func _galbe(u: float, v: float) -> float:
	var avant := pow(sin(minf(u / 0.62, 1.0) * PI * 0.5), 0.8)
	var arriere := 1.0 - 0.28 * pow(maxf(0.0, (u - 0.62) / 0.38), 2.0)
	return 0.5 * avant * arriere * pow(v, lerpf(1.25, 0.42, minf(1.0, u * 1.5)))


static func _membrure(base: Vector3, long: float, large: float, haut: float, u: float, v: float) -> Vector3:
	# l'étrave s'élance, la tonture relève l'avant
	return base + Vector3(_galbe(u, v) * large, v * haut * (1.0 + 0.22 * pow(1.0 - u, 2.0)), (u - 0.5) * long - (1.0 - u) * v * long * 0.06)


static func _coque(base: Vector3, long: float, large: float, haut: float, v0: float, v1: float, c: Color) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	const SECTIONS := 9
	for s: float in [-1.0, 1.0]:
		for i in SECTIONS:
			for j in 3:
				var q := PackedVector3Array()
				for k: Vector2 in [Vector2(i, j), Vector2(i + 1, j), Vector2(i + 1, j + 1), Vector2(i, j + 1)]:
					var a := _membrure(base, long, large, haut, k.x / SECTIONS, lerpf(v0, v1, k.y / 3.0))
					a.x = base.x + (a.x - base.x) * s
					q.append(a)
				_face(st, q, Vector3(s, -0.2, 0))
	# tableau arrière
	for j in 3:
		var q := PackedVector3Array()
		for k: Vector2 in [Vector2(-1, j), Vector2(1, j), Vector2(1, j + 1), Vector2(-1, j + 1)]:
			var a := _membrure(base, long, large, haut, 1.0, lerpf(v0, v1, k.y / 3.0))
			a.x = base.x + (a.x - base.x) * k.x
			q.append(a)
		_face(st, q, Vector3(0, 0, 1))
	return _maille(st, c, 0.45)


static func _pont(base: Vector3, long: float, large: float, haut: float, c: Color) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 9:
		var q := PackedVector3Array()
		for k: Vector2 in [Vector2(i, -1), Vector2(i + 1, -1), Vector2(i + 1, 1), Vector2(i, 1)]:
			var a := _membrure(base, long, large, haut, k.x / 9.0, 0.93)
			a.x = base.x + (a.x - base.x) * k.y
			q.append(a)
		_face(st, q, Vector3.UP)
	return _maille(st, c, 0.8)


static func _maille(st: SurfaceTool, c: Color, rugosite: float) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = Outils3D.materiau(c, rugosite)
	return mi


## Quadrilatère plat tourné vers `dehors`.
static func _face(st: SurfaceTool, q: PackedVector3Array, dehors: Vector3) -> void:
	var n := (q[2] - q[0]).cross(q[3] - q[1])
	if n.length_squared() < 1e-9:
		return
	n = n.normalized()
	var ordre: Array[int] = [0, 2, 1, 0, 3, 2]
	if n.dot(dehors) < 0.0:
		ordre = [0, 1, 2, 0, 2, 3]
		n = -n
	for i in ordre:
		st.set_normal(n)
		st.set_uv(Vector2.ZERO)
		st.add_vertex(q[i])


## Atelier du chantier : tôle, deux grandes portes vers les bateaux.
static func _hangar(dec: DecorRegion, r: Rect2) -> void:
	var c := r.get_center()
	var h := 6.5
	Outils3D.boite(dec.fixe, Vector3(r.size.x, h, r.size.y), Vector3(c.x, h * 0.5, c.y), Outils3D.mur_exterieur(Color("7f95a3"), h, 0.7, 0.1))
	_boite(dec, Vector3(r.size.x + 0.6, 0.25, r.size.y + 0.6), Vector3(c.x, h + 0.1, c.y), Color("4a4d50"))
	for s: float in [-0.25, 0.25]:
		_boite(dec, Vector3(9.0, 5.0, 0.08), Vector3(c.x + s * r.size.x, 2.5, r.position.y - 0.03), Color("c9cccb"), 0.5)
		for k in 5:
			_boite(dec, Vector3(9.0, 0.05, 0.05), Vector3(c.x + s * r.size.x, 0.8 + k * 0.85, r.position.y - 0.08), Color("8f9493"), 0.5)
	dec.collision(Vector3(c.x, h * 0.5, c.y), Vector3(r.size.x, h, r.size.y))


# ═══════════ Cuves et avenue ═══════════

## Muret de rétention autour de chaque groupe de cuves, et la nappe de tuyaux qui les relie.
static func _cuves(dec: DecorRegion) -> void:
	for r in CUVES:
		for cote: Array in [[Vector2(r.position.x, r.position.y), Vector2(r.end.x, r.position.y)], [Vector2(r.position.x, r.end.y), r.end], [r.position, Vector2(r.position.x, r.end.y)], [Vector2(r.end.x, r.position.y), r.end]]:
			var a: Vector2 = cote[0]
			var b: Vector2 = cote[1]
			var l := a.distance_to(b)
			var en_x := absf(b.x - a.x) > 0.1
			var m := (a + b) * 0.5
			dec.uni(Vector3(m.x, 0.45, m.y), Vector3(l + 0.3, 0.9, 0.3) if en_x else Vector3(0.3, 0.9, l + 0.3), BETON)
			dec.uni(Vector3(m.x, 0.93, m.y), Vector3(l + 0.36, 0.07, 0.36) if en_x else Vector3(0.36, 0.07, l + 0.36), Color("c8a020"))
			dec.collision(Vector3(m.x, 0.5, m.y), Vector3(l, 1.0, 0.3) if en_x else Vector3(0.3, 1.0, l))
	for nappe: Array in [[1820.0, 1882.0, 186.0, 2.4], [1820.0, 1966.0, 719.5, 2.4]]:
		var l: float = nappe[1] - nappe[0]
		for k in 4:
			var t := Outils3D.cylindre(dec.fixe, [0.22, 0.16, 0.22, 0.13][k], l, Vector3(nappe[0] + l * 0.5, nappe[3] + 0.25, nappe[2] - 0.75 + k * 0.5), Outils3D.materiau([Color(0.72, 0.73, 0.74), Color("c8a020"), Color(0.72, 0.73, 0.74), Color("a8402c")][k], 0.45, 0.3), 9)
			t.rotation.z = PI * 0.5
		var x: float = nappe[0]
		while x <= nappe[1]:
			for s: float in [-1.0, 1.0]:
				_boite(dec, Vector3(0.16, nappe[3], 0.16), Vector3(x, nappe[3] * 0.5, nappe[2] + s), ACIER)
			_boite(dec, Vector3(0.18, 0.18, 2.3), Vector3(x, nappe[3], nappe[2]), ACIER)
			x += 8.0


## Flancs et arrières des entrepôts : portes de service, descentes d'eau, appliques, numéro ; au pied, ce qui attend d'être trié :
## palettes, bennes, conteneurs, remorque dételée, et un grillage entre deux cours.
static func _arrieres(m: RouteMaillage, dec: DecorRegion, rng: RandomNumberGenerator, conteneurs: Array, regions: Regions) -> void:
	var occupe: Array[Rect2] = emprises()
	for b: Array in RegionPort.ENTREPOTS:
		occupe.append(Rect2(b[0] - b[2] * 0.5, b[1] - b[3] * 0.5, b[2], b[3]))
	for q in Monde.zones():
		if q.region == "port":
			occupe.append(Monde.emprise(q).grow(9.0))
	occupe.append_array(RegionPort.PARCS)
	var libre := func(r: Rect2) -> bool:
		if not RegionPort.BOITE.grow(-6.0).encloses(r) or occupe.any(func(e: Rect2) -> bool: return e.grow(0.8).intersects(r)):
			return false
		# files de voitures garées de RegionPort._abords
		if r.intersects(Rect2(1560, 414, 190, 32)) or r.intersects(Rect2(1798, 625, 186, 31)):
			return false
		for p: Vector2 in [r.position, r.end, Vector2(r.position.x, r.end.y), Vector2(r.end.x, r.position.y), r.get_center()]:
			if not regions.reseau.plus_proche(p.x, p.y, 4.0).is_empty():
				return false
		return true
	var rouille: Array[Color] = [Color("3f6a8a"), Color("7a4a34"), Color("5a6a4a"), Color("b08a2a")]
	for b: Array in RegionPort.ENTREPOTS:
		var w: float = b[2]
		var d: float = b[3]
		var h: float = b[4]
		var c := Vector2(b[0], b[1])
		var teinte := Monde.couleur(b[5])
		var f := 1.0 if c.x < 1760.0 else -1.0
		# [milieu du mur, le long, dehors, longueur]
		for mur: Array in [[c + Vector2(0, d * 0.5), Vector2(1, 0), Vector2(0, 1), w], [c - Vector2(0, d * 0.5), Vector2(1, 0), Vector2(0, -1), w], [c - Vector2(f * w * 0.5, 0), Vector2(0, 1), Vector2(-f, 0), d]]:
			var o: Vector2 = mur[0]
			var l: Vector2 = mur[1]
			var n: Vector2 = mur[2]
			var long: float = mur[3]
			var pose := func(u: float, e: float, y: float, tu: float, ty: float, te: float, col: Color) -> void:
				var p := o + l * u + n * e
				RegionPort._uni(dec.batiments, Vector3(p.x, y, p.y), Vector3(tu if l.x > 0.5 else te, ty, te if l.x > 0.5 else tu), col)
			var k := -long * 0.5 + 2.5
			while k < long * 0.5:
				pose.call(k, 0.06, h * 0.5, 0.18, h - 0.3, 0.12, teinte.darkened(0.13))
				k += 7.5
			for u: float in [-long * 0.5 + 1.0, long * 0.5 - 1.0]:
				pose.call(u, 0.14, h * 0.5, 0.14, h, 0.16, Color(0.33, 0.35, 0.37))
			# bandeau de vitrage haut et deux portes de service sous leur auvent, une applique au-dessus
			pose.call(0.0, 0.07, h - 2.3, long * 0.62, 0.9, 0.06, Color(0.16, 0.22, 0.28))
			for u: float in [-long * 0.27, long * 0.3]:
				pose.call(u, 0.08, 1.1, 1.1, 2.2, 0.08, Color("8a3a2a") if u < 0.0 else Color("34506a"))
				pose.call(u, 0.5, 2.5, 1.9, 0.08, 1.0, Color(0.33, 0.35, 0.38))
				Outils3D.boite(dec.fixe, Vector3(0.5, 0.14, 0.3), Vector3((o + l * u + n * 0.25).x, 3.1, (o + l * u + n * 0.25).y), Outils3D.materiau(Color(1.0, 0.9, 0.7), 0.5, 0.0, 0.5))
				for s: float in [-1.1, 1.1]:
					pose.call(u + s, 1.1, 0.5, 0.16, 1.0, 0.16, Color("d8c020"))
			# au pied du mur, entre les portes
			k = -long * 0.5 + 3.5
			while k < long * 0.5 - 4.0:
				var genre := rng.randi() % 6
				var lg: float = [3.2, 6.4, 12.6, 4.2, 3.0, 2.5][genre]
				var prof: float = [1.4, 2.5, 2.6, 2.2, 1.3, 1.0][genre]
				var p := o + l * (k + lg * 0.5) + n * (2.4 + prof * 0.5)
				var boite := Rect2(p - (l.abs() * lg + n.abs() * prof) * 0.5, l.abs() * lg + n.abs() * prof)
				if k + lg > long * 0.5 - 1.0 or [-long * 0.27, long * 0.3].any(func(u: float) -> bool: return u > k - 1.6 and u < k + lg + 1.6) or not libre.call(boite):
					k += 2.0
					continue
				var haut := 1.4
				match genre:
					0:
						for i in 2:
							var piles := rng.randi_range(4, 11)
							for y in ceili(piles / 2.0):
								pose.call(k + 0.7 + i * 1.5, 2.4 + 0.7, 0.14 + y * 0.3, 1.2, 0.22, 1.0, Color("9a7a50").darkened(0.06 * (y % 3)))
							haut = maxf(haut, piles * 0.15)
					1:          # benne ouverte, nervurée
						var ton := rouille[rng.randi() % rouille.size()]
						haut = 2.2
						for s: float in [-1.0, 1.0]:
							pose.call(k + lg * 0.5, 2.4 + prof * 0.5 + s * prof * 0.48, 1.2, lg, 1.9, 0.1, ton)
							pose.call(k + lg * 0.5 + s * lg * 0.49, 2.4 + prof * 0.5, 1.2, 0.1, 1.9, prof, ton)
							for i in 4:
								pose.call(k + 0.8 + i * 1.6, 2.4 + prof * 0.5 + s * prof * 0.52, 1.2, 0.12, 1.9, 0.1, ton.darkened(0.2))
						pose.call(k + lg * 0.5, 2.4 + prof * 0.5, 1.55, lg - 0.2, 0.5, prof - 0.2, Color("6b6256"))
					2:          # conteneur (et parfois un second dessus)
						if l.x > 0.5:
							var piles := 1 + rng.randi() % 2
							for y in piles:
								conteneurs.append([Transform3D(Basis(), Vector3(p.x, 1.3 + y * 2.6, p.y)), RegionPort._teinte(rng)])
							haut = piles * 2.6
						else:
							haut = 2.6
							conteneurs.append([Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(p.x, 1.3, p.y)), RegionPort._teinte(rng)])
					3:          # caisses bâchées
						haut = 1.9
						pose.call(k + 1.0, 2.4 + 1.1, 0.95, 1.8, 1.9, 1.9, Color("4a6a8a"))
						pose.call(k + 3.1, 2.4 + 1.0, 0.6, 1.9, 1.2, 1.8, Color("b8a888"))
					4:          # bacs
						for i in 2:
							pose.call(k + 0.75 + i * 1.45, 3.0, 0.62, 1.25, 1.1, 0.95, Color("3c4043"))
							pose.call(k + 0.75 + i * 1.45, 3.0, 1.22, 1.3, 0.1, 1.0, [Color("2f5d3a"), Color("c7a02a")][i])
					_:          # bobines de câble
						haut = 1.3
						for s: float in [-0.35, 0.35]:
							pose.call(k + 1.2, 2.9 + s, 0.65, 1.3, 1.3, 0.1, Color("a5824f"))
						pose.call(k + 1.2, 2.9, 0.65, 0.7, 0.7, 0.7, Color(0.12, 0.12, 0.13))
				dec.collision(Vector3(p.x, haut * 0.5, p.y), Vector3(boite.size.x, haut, boite.size.y))
				k += lg + rng.randf_range(1.0, 7.0)
			if not await regions.tranche():
				return
		if not await regions.tranche():
			return
	# au milieu des grandes dalles vides : des dépôts, à douze mètres au moins de tout le reste pour qu'on roule entre eux
	var genre := 0
	var x := RegionPort.BOITE.position.x + 14.0
	while x < 2000.0:
		var z := RegionPort.BOITE.position.y + 14.0
		while z < RegionPort.BOITE.end.y - 24.0:
			var r := Rect2(x + rng.randf_range(0.0, 5.0), z + rng.randf_range(0.0, 5.0), 26.0, 15.0)
			z += 19.0
			if not libre.call(r.grow(5.5)):
				continue
			occupe.append(r.grow(6.5))
			match genre % 4:
				0:
					_conteneurs(m, dec, rng, r, conteneurs)
				1, 3:
					_remorques(m, dec, rng, r, conteneurs)
				_:
					_caisses(m, dec, rng, Rect2(r.position, Vector2(23, 13)))
			if genre % 2:
				RegionPort._cloture(dec, Vector2(r.position.x - 1.0, r.end.y + 2.0), Vector2(r.end.x + 1.0, r.end.y + 2.0))
			genre += 1
			if not await regions.tranche():
				return
		x += 17.0


## Bande plantée au bord du trottoir : bordure, herbe, haie basse, et un arbre tous les seize mètres.
static func _bande(m: RouteMaillage, dec: DecorRegion, rng: RandomNumberGenerator, b: Vector3) -> void:
	var r := Rect2(b.x - 1.0, b.y, 2.0, b.z - b.y)
	m._quad(Vector3(r.position.x, 0.1, r.position.y), Vector3(r.end.x, 0.1, r.position.y), Vector3(r.end.x, 0.1, r.end.y), Vector3(r.position.x, 0.1, r.end.y), RouteMaillage.HERBE)
	for c: Array in [[r.position, Vector2(r.end.x, r.position.y)], [Vector2(r.position.x, r.end.y), r.end], [r.position, Vector2(r.position.x, r.end.y)], [Vector2(r.end.x, r.position.y), r.end]]:
		m.poutre(c[0], c[1], 0.0, 0.15, 0.18, Color(0.7, 0.69, 0.66))
	var pieds: Array[float] = []
	var z := b.y + 5.0
	while z < b.z - 3.0:
		pieds.append(z)
		dec.arbre(b.x, z, rng.randf_range(0.7, 0.9), false, true, Arbres.Essence.PLATANE)
		z += 16.0
	var de := b.y + 0.6
	for p: float in pieds + [b.z + 0.4]:
		if p - 1.0 - de > 1.0:
			dec.haie(Vector2(b.x, de), Vector2(b.x, p - 1.0), 0.75, 0.9, 0.1)
		de = p + 1.0
