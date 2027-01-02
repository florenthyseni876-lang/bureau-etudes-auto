class_name Campagne
extends RefCounted
## Décor entre la ville et les régions (js/45rd) : damier de champs, prés à vaches, haies, clôtures, fermes et bosquets
## par cases de 400 m ; abords des nationales (platanes, haies, ligne électrique, lieux-dits, abribus, bornes) ;
## autoroute (ponts, murs antibruit, portiques) ; deux hameaux ; motifs des ronds-points ; collines à l'horizon.

const CASE := 400.0
const PONTS := {"A2a": 270.0, "A3": 260.0, "A4": 520.0, "A1": 200.0}
const ANTIBRUIT := {"A2a": [Vector2(40, 220)], "A1": [Vector2(-260, -60)], "A2b": [Vector2(-330, -50)]}   ## négatif : depuis la fin
const PLATANES: Array[String] = ["RN2", "RN3", "RN4"]
## [tronçon, abscisse, nom, abribus]
const LIEUX: Array = [["RN3", 420.0, "Les Tilleuls", true], ["RN3", 760.0, "La Croix-Blanche", false], ["RN4", 150.0, "Le Pré-Haut", false],
	["RN4", 212.0, "Saint-Aubin", true], ["RN4", 440.0, "Les Combes", false], ["RN2", 200.0, "La Garenne", true], ["RN2", 520.0, "Le Moulin Brûlé", false],
	["RN5", 420.0, "Les Essarts", false], ["RN5", 900.0, "La Bergerie", true]]
## Hameaux traversés : tronçon, abscisses, place.
const HAMEAUX: Array[Dictionary] = [
	{"id": "saint-aubin", "e": "RN4", "s0": 225.0, "s1": 365.0, "place": 295.0},
	{"id": "tilleuls", "e": "RN3", "s0": 300.0, "s1": 420.0, "place": 360.0},
]
## [couleur, type du shader des champs (0 pré, 0,5 céréales, 1 labour), pré clôturé ?]
const CULTURES: Array = [[0xd8c060, 0.5, false], [0x7ab050, 0.0, false], [0x8a6a46, 1.0, false], [0xd6ab4c, 0.5, false], [0x9cc070, 0.0, true], [0xa8c878, 0.0, true], [0xc8b050, 0.5, false]]
const GRANDES_CULTURES: Array = [[0xd8c060, 0.5], [0x7ab050, 0.0], [0x8a6a46, 1.0], [0xd6ab4c, 0.5], [0xc8b050, 0.5]]
const BOIS := Color("7a5a3a")
const TERRE := Color(0.52, 0.46, 0.365)

static var _reserves: Array[Rect2] = []
static var materiau_champs: ShaderMaterial


static func enregistrer(regions: Regions) -> void:
	_calculer_reserves(regions.reseau)
	for h in HAMEAUX:
		var hameau := h
		regions.ajouter_unite("hameau-" + String(h.id), _boite_hameau(regions.reseau, h), func(u: Dictionary) -> void: await _hameau(u, hameau, regions))
	var x := Regions.MONDE.position.x
	while x < Regions.MONDE.end.x:
		var z := Regions.MONDE.position.y
		while z < Regions.MONDE.end.y:
			var r := Rect2(x, z, CASE, CASE)
			z += CASE
			if _case_utile(r, regions):
				regions.ajouter_unite("campagne-%d_%d" % [r.position.x, r.position.y], r, func(u: Dictionary) -> void: await _case(u, r, regions))
		x += CASE


static func _boite_hameau(reseau: Reseau, h: Dictionary) -> Rect2:
	var ch: Chemin = reseau.troncon_id(h.e).chemin
	var b := Rect2(ch.pos(h.s0, 0.0), Vector2.ZERO)
	var s: float = h.s0
	while s <= h.s1:
		b = b.expand(ch.pos(s, 34.0)).expand(ch.pos(s, -34.0))
		s += 10.0
	return b


## Terrains où la campagne ne s'installe pas : aire, péage, concession, hameaux, remblais des ponts, abords des lieux « route ».
static func _calculer_reserves(reseau: Reseau) -> void:
	_reserves.assign(EquipementsAutoroute.RESERVES)
	_reserves.append(BordsHabites.SUD)
	for h in HAMEAUX:
		_reserves.append(_boite_hameau(reseau, h))
	for id: String in PONTS:
		var p := (reseau.troncon_id(id).chemin as Chemin).point(PONTS[id])
		_reserves.append(Rect2(p, Vector2.ZERO).grow(56.0))
	_reserves.append(Rect2(300, -30, 90, 90))   # commissariat de la Porte Est
	for q in Monde.zones():
		if q.region == "route":
			_reserves.append(Monde.emprise(q).grow(12.0))


static func _case_utile(r: Rect2, regions: Regions) -> bool:
	if Rect2(-345, -345, 690, 690).encloses(r) or r.position.x > 1005.0 and r.position.y < -990.0:
		return false
	for g in regions.regions:
		if (g.boite as Rect2).encloses(r):
			return false
	return true


## Le rectangle est-il entièrement libre (ville, régions, réserves, bords du monde, mer, routes à moins de m mètres) ?
## `proches` : tronçons dont la boîte touche la case.
static func _libre(r: Rect2, m: float, proches: Array, regions: Regions) -> bool:
	if not Regions.MONDE.grow(-20.0).encloses(r) or r.intersects(Rect2(-345, -345, 690, 690)):
		return false
	if r.end.x > 1005.0 and r.position.y < -985.0:
		return false   # mer du Mistral
	for g in regions.regions:
		if r.intersects((g.boite as Rect2).grow(m)):
			return false
	for q in _reserves:
		if r.intersects(q):
			return false
	for h in regions.reseau.giratoires:
		var c := Vector2(h.cx, h.cz)
		if c.distance_to(c.clamp(r.position, r.end)) < float(h.ro) + m:
			return false
	for e: Dictionary in proches:
		var d := float(e.c.demi) + m
		if not r.grow(d).intersects(e.boite):
			continue
		var pts: PackedVector2Array = (e.chemin as Chemin).pts
		var g := r.grow(d)
		for i in pts.size() - 1:
			if g.has_point(pts[i]) or g.has_point(pts[i + 1]) or _segment_touche(pts[i], pts[i + 1], g):
				return false
	return true


static func _segment_touche(a: Vector2, b: Vector2, r: Rect2) -> bool:
	var c := [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]
	for i in 4:
		if Geometry2D.segment_intersects_segment(a, b, c[i], c[(i + 1) % 4]) != null:
			return true
	return false


# ═══════════ Une case de campagne ═══════════

static func _case(u: Dictionary, r: Rect2, regions: Regions) -> void:
	var racine: Node3D = u.racine
	var rng := RandomNumberGenerator.new()
	rng.seed = absi(int(r.position.x) * 7 + int(r.position.y) * 13) + 11
	var m := RouteMaillage.new()
	var dec := DecorRegion.new(racine, rng.seed)
	dec.carre = CASE
	dec.origine = r.position
	dec.portee_arbres = 620.0
	dec.portee_fixe = 560.0
	var proches: Array = []
	for e in regions.reseau.troncons:
		if r.grow(20.0).intersects(e.boite):
			proches.append(e)
	var champs := SurfaceTool.new()
	champs.begin(Mesh.PRIMITIVE_TRIANGLES)
	champs.set_normal(Vector3.UP)
	var nb_champs := 0
	var n := 3 + rng.randi() % 2
	var k := 3 + rng.randi() % 2
	var ferme := rng.randf() < 0.55
	var bocage := Bocage.new(dec, rng.seed + 5)
	dec.feuillus = bocage.essences          # deux essences par quartier, dans les haies comme autour des fermes
	dec.conifere = bocage.essences[0]
	var bosquet := rng.randf() < 0.7
	for i in n:
		for j in k:
			var p := Rect2(r.position + Vector2(i * CASE / n + 4.0, j * CASE / k + 4.0), Vector2(CASE / n - 8.0, CASE / k - 8.0))
			if not await regions.tranche():
				return
			if not _libre(p, 7.0, proches, regions):
				# parcelle coupée par une route ou une réserve (vide dans la version web) : ses quarts libres sont cultivés
				for q in 4:
					var quart := Rect2(p.position + Vector2(q % 2, floori(q / 2.0)) * (p.size * 0.5 + Vector2(1.5, 1.5)), p.size * 0.5 - Vector2(1.5, 1.5))
					if not await regions.tranche():
						return
					if _libre(quart, 7.0, proches, regions):
						_champ(champs, quart, GRANDES_CULTURES[rng.randi() % GRANDES_CULTURES.size()])
						nb_champs += 1
						_ballots(bocage, quart, rng)
				continue
			if ferme:
				ferme = false
				RegionValcombe._ferme(dec, p.get_center() - Vector2(6, 10))
				_tracteur(m, dec, p.get_center() + Vector2(-14, 22))
				if not await regions.tranche():
					return
				continue
			if bosquet:
				bosquet = false
				bocage.bois(p.get_center(), p.size * rng.randf_range(0.3, 0.42), rng.randf_range(4.5, 6.5), 22)
				continue
			var culture: Array = CULTURES[rng.randi() % CULTURES.size()]
			_champ(champs, p, culture)
			nb_champs += 1
			if culture[2]:
				await _pre(m, dec, p.grow(-1.0), rng, regions)
				if Regions.ferme():
					return
			else:
				_ballots(bocage, p, rng)
	# limites de parcelles : une haie entre deux champs, un chemin de terre le long de certaines
	var coin := func(i: int, j: int) -> Vector2: return r.position + Vector2(i * CASE / n, j * CASE / k)
	var fermes := dec.batiments.pleins().duplicate()
	var vide := func(q: Rect2) -> bool:
		return _libre(q, 5.0, proches, regions) and not fermes.any(func(b: Rect2) -> bool: return b.grow(1.5).intersects(q))
	for i in n:
		for j in k:
			for cote: Array in [[coin.call(i, j), coin.call(i + 1, j)], [coin.call(i, j), coin.call(i, j + 1)]]:
				var a: Vector2 = cote[0]
				var b: Vector2 = cote[1]
				var sens := (b - a).normalized()
				var chemin := rng.randf() < 0.3
				var ecart := sens.orthogonal() * (1.9 if chemin else 0.0)
				bocage.limite(a + sens * 3.0 + ecart, b - sens * 3.0 + ecart, vide)
				if chemin and vide.call(Rect2(a, Vector2.ZERO).expand(b).grow(1.5)):
					bocage.chemin(a - ecart * 0.7, b - ecart * 0.7, TERRE)
				if not await regions.tranche():
					return
	_haute_tension(bocage, r)
	if not await regions.tranche():
		return
	bocage.terminer(racine, 620.0)
	if not await regions.tranche():
		return
	if nb_champs > 0:
		var mi := MeshInstance3D.new()
		mi.name = "Champs"
		mi.mesh = champs.commit()
		mi.material_override = _mat_champs()
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		racine.add_child(mi)
	u.champs = nb_champs
	m.terminer(racine, 620.0)
	if not await regions.tranche():
		return
	await dec.terminer()


static func _champ(st: SurfaceTool, p: Rect2, culture: Array) -> void:
	var col := Monde.couleur(culture[0]).srgb_to_linear()
	col.a = culture[1]
	if float(culture[1]) > 0.25 and Regions.instance:
		Regions.instance.cultures.append(p)
	st.set_color(col)
	for q: Vector2 in [p.position, Vector2(p.end.x, p.position.y), p.end, p.position, p.end, Vector2(p.position.x, p.end.y)]:
		st.add_vertex(Vector3(q.x, 0.012, q.y))


## Foin roulé dans les champs moissonnés.
static func _ballots(bocage: Bocage, p: Rect2, rng: RandomNumberGenerator) -> void:
	if minf(p.size.x, p.size.y) < 30.0 or rng.randf() > 0.34:
		return
	for i in rng.randi_range(5, 9):
		bocage.ballot(Vector2(rng.randf_range(p.position.x + 6.0, p.end.x - 6.0), rng.randf_range(p.position.y + 6.0, p.end.y - 6.0)), rng.randf() * PI, Color("cdb45c"))


## Lignes à haute tension qui traversent le pays : [départ, arrivée]. Un pylône tous les 130 m.
const LIGNES_HT: Array = [[Vector2(-1785, -640), Vector2(980, -640)], [Vector2(-640, -1700), Vector2(-640, 1800)], [Vector2(-1040, 980), Vector2(2200, 980)]]
const ACIER := Color("8c949a")

static func _haute_tension(bocage: Bocage, r: Rect2) -> void:
	for l: Array in LIGNES_HT:
		var a: Vector2 = l[0]
		var d := ((l[1] as Vector2) - a).normalized()
		var t := d.orthogonal()
		var haut := func(p: Vector2, y: float) -> Vector3: return Vector3(p.x, y, p.y)
		var s := 0.0
		while s < a.distance_to(l[1]):
			var p := a + d * s
			var q := a + d * (s + 130.0)
			s += 130.0
			if not r.has_point(p):
				continue
			# au bord de la route plutôt que dessus
			for recul: float in [0.0, 12.0, -12.0, 24.0, -24.0]:
				if Regions.instance.reseau.plus_proche(p.x + d.x * recul, p.y + d.y * recul, 9.0).is_empty():
					p += d * recul
					break
			for c: Vector2 in [t + d, t - d, -t + d, -t - d]:
				bocage.barre(haut.call(p + c * 1.9, 0.0), haut.call(p + c * 0.35, 21.0), 0.2, ACIER)
			for y: float in [4.0, 8.5, 13.0, 17.0]:
				var e := lerpf(1.9, 0.35, y / 21.0)
				for c: Vector2 in [t, d]:
					var o := c.orthogonal() * e
					for cote: float in [-1.0, 1.0]:
						bocage.barre(haut.call(p + o * cote - c * e, y), haut.call(p + o * cote + c * e, y + 2.0), 0.1, ACIER)
			bocage.barre(haut.call(p, 20.8), haut.call(p, 25.0), 0.5, ACIER)
			for y: float in [17.5, 21.0, 24.0]:
				var e := 5.2 - absf(y - 21.0) * 0.35
				bocage.barre(haut.call(p - t * e, y), haut.call(p + t * e, y), 0.3, ACIER)
				for cote: float in [-1.0, 1.0]:
					# deux demi-portées : le câble pend au milieu
					var milieu: Vector3 = haut.call((p + q) * 0.5 + t * e * cote, y - 4.2)
					bocage.barre(haut.call(p + t * e * cote, y - 0.9), milieu, 0.05, CABLE)
					bocage.barre(milieu, haut.call(q + t * e * cote, y - 0.9), 0.05, CABLE)
			bocage.dec.collision(Vector3(p.x, 2.0, p.y), Vector3(3.6, 4.0, 3.6))


const CABLE := Color(0.13, 0.14, 0.15)


static func _mat_champs() -> ShaderMaterial:
	if materiau_champs == null:
		materiau_champs = ShaderMaterial.new()
		materiau_champs.shader = load("res://scripts/regions/champ.gdshader") as Shader
	return materiau_champs


## Pré : clôture de piquets et de fils à portail ouvert, une butte, des vaches.
static func _pre(m: RouteMaillage, dec: DecorRegion, r: Rect2, rng: RandomNumberGenerator, regions: Regions) -> void:
	var c := r.get_center()
	for s: Array in [[r.position, Vector2(r.end.x, r.position.y)], [Vector2(r.position.x, r.end.y), r.end], [r.position, Vector2(r.position.x, c.y - 4.0)], [Vector2(r.end.x, c.y + 4.0), r.end]]:
		var a: Vector2 = s[0]
		var b: Vector2 = s[1]
		var l := a.distance_to(b)
		var t := 0.0
		while t <= l:
			m.poteau(a.lerp(b, t / l), 1.2, 0.12, BOIS)
			t += 4.0
		for y: float in [0.45, 0.8, 1.1]:
			m.cable(a, y, b, y)
		m._collision(a, b, 1.2, 0.3)
		if not await regions.tranche():
			return
	if minf(r.size.x, r.size.y) > 60.0:
		var rayon := rng.randf_range(16.0, 24.0)
		var h := rng.randf_range(2.5, 5.0)
		var p := Vector2(rng.randf_range(r.position.x + rayon + 5.0, r.end.x - rayon - 5.0), rng.randf_range(r.position.y + rayon + 5.0, r.end.y - rayon - 5.0))
		dec.butte(p, rayon, h)
		if not await regions.tranche():
			return
		for i in 3 + rng.randi() % 4:
			var v := Vector2(rng.randf_range(r.position.x + 6.0, r.end.x - 6.0), rng.randf_range(r.position.y + 6.0, r.end.y - 6.0))
			if v.distance_to(p) > rayon + 3.0:
				RegionValcombe.vache(m, dec, v, rng.randf() * TAU, Color("f2f0ea") if rng.randf() < 0.5 else Color("8a5a3a"))


static func _tracteur(m: RouteMaillage, dec: DecorRegion, p: Vector2) -> void:
	var vert := Color("2a7a3a")
	m.poutre(p - Vector2(1.6, 0), p + Vector2(1.6, 0), 0.75, 1.65, 1.3, vert)
	m.poutre(p - Vector2(1.3, 0), p + Vector2(0.0, 0), 1.65, 2.85, 1.2, Color("2a3440"))
	m.poutre(p - Vector2(1.4, 0), p + Vector2(0.1, 0), 2.85, 2.98, 1.35, vert)
	var pneu := Outils3D.materiau(Color(0.09, 0.09, 0.1), 0.9)
	for s: float in [-1.0, 1.0]:
		for q: Array in [[-0.9, 0.85, 0.5], [1.1, 0.5, 0.35]]:
			var roue := Outils3D.cylindre(dec.fixe, q[1], q[2], Vector3(p.x + float(q[0]), q[1], p.y + s * 0.95), pneu, 14)
			roue.rotation.x = PI * 0.5
	dec.collision(Vector3(p.x, 1, p.y), Vector3(3.6, 2, 2.4))


# ═══════════ Abords d'un morceau de route (appelé par Regions._construire_morceau) ═══════════

static func abords(e: Dictionary, s0: float, s1: float, m: RouteMaillage, dec: DecorRegion, racine: Node3D, regions: Regions) -> void:
	if e.classe == "autoroute":
		var pont: float = PONTS.get(e.id, -1.0)
		if pont >= s0 and pont < s1:
			_pont(m, e, pont)
			if not await regions.tranche():
				return
		for v: Vector2 in ANTIBRUIT.get(e.id, []):
			var a := maxf(s0, v.x if v.x >= 0.0 else float(e.longueur) + v.x)
			var b := minf(s1, v.y if v.x >= 0.0 else float(e.longueur) + v.y)
			if b - a > 4.0:
				for sd: float in [1.0, -1.0]:
					_antibruit(m, dec, e, a, b, sd)
					if not await regions.tranche():
						return
		return
	if e.classe != "nationale":
		return
	var ch: Chemin = e.chemin
	var demi := float(e.c.demi)
	await _ligne_electrique(m, e, s0, s1, regions)
	if Regions.ferme():
		return
	if String(e.id) in PLATANES:
		var s := ceilf(maxf(s0, 70.0) / 13.0) * 13.0
		while s < minf(s1, float(e.longueur) - 60.0):
			for sd: float in [1.0, -1.0]:
				var q := ch.pos(s, sd * (demi + 4.2))
				if _abord_libre(q, regions, e, 1.5, 0.0):
					dec.arbre(q.x, q.y, 1.4 + fmod(s * 7.0 + sd * 3.0, 5.0) * 0.05, false, true, Arbres.Essence.PLATANE)
			s += 13.0
			if not await regions.tranche():
				return
		s = ceilf(maxf(s0, 90.0) / 60.0) * 60.0
		while s < minf(s1, float(e.longueur) - 80.0):
			for sd: float in [1.0, -1.0]:
				var o := sd * (demi + 7.0)
				if _abord_libre(ch.pos(s, o), regions, e, 3.0, 20.0) and _abord_libre(ch.pos(s + 17.0, o), regions, e, 3.0, 20.0) and _abord_libre(ch.pos(s + 34.0, o), regions, e, 3.0, 20.0):
					var t := 0.0
					while t <= 34.0:
						var q := ch.pos(s + t, o)
						dec.buisson(q.x, q.y, 1.2, 0.95)
						t += 2.1
					for k in 3:
						m._collision(ch.pos(s + k * 11.3, o), ch.pos(s + (k + 1) * 11.3, o), 1.5, 1.2)
			s += 60.0
			if not await regions.tranche():
				return
	for l: Array in LIEUX:
		if l[0] == e.id and l[1] >= s0 and l[1] < s1:
			_lieu_dit(e, l[1], l[2], l[3], dec, racine)
			if not await regions.tranche():
				return
	var s := ceilf(s0 / 200.0) * 200.0 + 100.0
	while s < s1:
		var q := ch.pos(s, -(demi + 0.6))
		if maxf(absf(q.x), absf(q.y)) > 345.0:
			dec.uni(Vector3(q.x, 0.33, q.y), Vector3(0.3, 0.66, 0.3), Color("f2f2ee"))
			dec.uni(Vector3(q.x, 0.77, q.y), Vector3(0.31, 0.22, 0.31), Color("c4161c"))
		s += 200.0


## Hors de la ville, des hameaux, des réserves et des autres routes.
static func _abord_libre(q: Vector2, regions: Regions, sauf: Dictionary, m: float, marge: float) -> bool:
	if maxf(absf(q.x), absf(q.y)) < 360.0:
		return false
	for r in _reserves:
		if r.grow(marge).has_point(q):
			return false
	for g in regions.regions:
		if (g.boite as Rect2).has_point(q):
			return false
	var pr := regions.reseau.plus_proche(q.x, q.y, m)
	return pr.is_empty() or (pr.has("troncon") and pr.troncon.id == sauf.id)


static func _ligne_electrique(m: RouteMaillage, e: Dictionary, s0: float, s1: float, regions: Regions) -> void:
	var ch: Chemin = e.chemin
	var o := (-1.0 if e.id == "RN5" else 1.0) * (float(e.c.demi) + 9.5)
	# un poteau de plus que le morceau : la portée qui traverse la coupure
	var s := ceilf(maxf(s0, 60.0) / 45.0) * 45.0
	while s < minf(s1, float(e.longueur) - 95.0):
		var a := ch.pos(s, o)
		var b := ch.pos(s + 45.0, o)
		var ta := ch.tangente(s)
		var na := Vector2(-ta.y, ta.x)
		var tb := ch.tangente(s + 45.0)
		var nb := Vector2(-tb.y, tb.x)
		var ok_a := _abord_libre(a, regions, e, 0.5, 0.0)
		if ok_a:
			m.poteau(a, 9.0, 0.3, Color("6a4e34"))
			m.poutre(a - na * 1.1, a + na * 1.1, 8.5, 8.66, 0.14, Color("6a4e34"))
			m._collision(a - Vector2(0.2, 0), a + Vector2(0.2, 0), 3.0, 0.4)
			if _abord_libre(b, regions, e, 0.5, 0.0):
				for k: float in [-1.0, 0.0, 1.0]:
					var c := (a + na * k + b + nb * k) * 0.5
					m.cable(a + na * k, 8.7, c, 8.0)
					m.cable(c, 8.0, b + nb * k, 8.7)
		s += 45.0
		if not await regions.tranche():
			return


static func _lieu_dit(e: Dictionary, s: float, nom: String, abri: bool, dec: DecorRegion, racine: Node3D) -> void:
	var ch: Chemin = e.chemin
	var demi := float(e.c.demi)
	var t := ch.tangente(s)
	var ry := atan2(t.x, t.y)
	for sd: float in [1.0, -1.0]:
		var q := ch.pos(s, sd * (demi + 1.8))
		var p := Enseigne.creer(racine, nom, "", Color("f4f4f0"), Color("111111"), 1.9, 0.5, false, 160.0)
		p.position = Vector3(q.x, 1.9, q.y)
		p.rotation.y = ry + PI if sd > 0.0 else ry
		dec.uni(Vector3(q.x, 0.95, q.y), Vector3(0.09, 1.9, 0.09), Color(0.6, 0.62, 0.65))
	if not abri:
		return
	dec.mobilier_rue(e, s + 18.0, 1.0, "abribus", demi + 3.4, 0.0)


## Mur antibruit : soubassement de béton, panneaux de bois, poteaux tous les 4 m.
## Par pans de 40 m, de hauteurs et de teintes différentes, séparés par des bosquets de 8 m ; lierre et buissons au pied.
## Les pans suivent l'abscisse de la route : deux morceaux voisins se raccordent.
static func _antibruit(m: RouteMaillage, dec: DecorRegion, e: Dictionary, s0: float, s1: float, sd: float) -> void:
	var ch: Chemin = e.chemin
	var n := maxi(1, ceili((s1 - s0) / 4.0))
	for i in n:
		var sa := lerpf(s0, s1, float(i) / n)
		var k := floori((sa + (0.0 if sd > 0.0 else 24.0)) / 4.0)
		var pan := floori(k / 12.0)
		var rang := posmod(k, 12)
		var a := ch.pos(sa, sd * 15.4)
		var b := ch.pos(lerpf(s0, s1, float(i + 1) / n), sd * 15.4)
		if rang >= 10:
			var c := (a + b) * 0.5
			dec.buisson(c.x, c.y, 1.7, 1.9)
			var p := ch.pos(sa + 2.0, sd * 18.6)
			if rang == 10:
				dec.arbre(p.x, p.y, 1.1, posmod(pan, 3) == 0)
			else:
				dec.buisson(p.x, p.y, 1.5, 1.4)
			if rang == 10:
				m.poteau(a, 3.9, 0.38, Color("5a6068"))
			continue
		var haut: float = [3.8, 3.1, 3.5][posmod(pan, 3)]
		var bois: Color = [Color("8a6a4a"), Color("6f8a5a"), Color("97917f")][posmod(pan, 3)]
		m.poutre(a, b, 0.0, 1.0, 0.3, Color("bab6ac"))
		m.poutre(a, b, 1.0, haut, 0.18, bois.darkened(0.06 * (rang % 2)))
		m.poteau(a, haut + 0.2, 0.38, Color("5a6068"))
		m._collision(a, b, 3.8, 0.4)
		if posmod(k * 7 + pan * 3, 5) < 2:
			var pied := ch.pos(sa + 2.0, sd * 14.6)
			dec.buisson(pied.x, pied.y, 0.8, 1.1 if rang % 3 else 1.9)


## Pont de chemin agricole par-dessus l'autoroute : tablier à 6,8 m, piles, culées, remblais engazonnés solides.
static func _pont(m: RouteMaillage, e: Dictionary, s: float) -> void:
	var ch: Chemin = e.chemin
	var c := ch.point(s)
	var t := ch.tangente(s)
	var r := Vector2(-t.y, t.x)
	var H := 6.8
	var beton := Color("c8c4bc")
	m.poutre(c - r * 23.0, c + r * 23.0, H - 0.5, H + 0.5, 8.4, beton)
	m.poutre(c - r * 23.0, c + r * 23.0, H + 0.5, H + 0.56, 7.0, Color("4a4d52"))
	for k: float in [-4.0, 4.0]:
		m.poutre(c - r * 23.0 + t * k, c + r * 23.0 + t * k, H + 0.5, H + 1.5, 0.35, beton.lightened(0.15))
	m.poutre(c - t * 0.55, c + t * 0.55, 0.0, H - 0.5, 0.5, beton.darkened(0.08))
	for o: float in [-15.6, 15.6]:
		m.poutre(c + r * o - t * 3.2, c + r * o + t * 3.2, 0.0, H - 0.5, 1.2, beton.darkened(0.08))
		m._collision(c + r * o - t * 3.2, c + r * o + t * 3.2, 5.0, 1.3)
	var herbe := Color("6f9a4a").srgb_to_linear()
	herbe.a = 0.0
	var terre := Color("8a7a60").srgb_to_linear()
	terre.a = 0.0
	var st := m.st_route
	for sd: float in [1.0, -1.0]:
		m.poutre(c + r * sd * 22.3 - t * 4.6, c + r * sd * 22.3 + t * 4.6, 0.0, H + 0.4, 1.6, beton.darkened(0.08))
		var P := func(o: float, u: float, y: float) -> Vector3:
			var q := c + r * (sd * o) + t * u
			return Vector3(q.x, y, q.y)
		# dessus en pente (herbe puis chemin), et deux talus latéraux
		var faces: Array = [[P.call(23.0, -4.6, H + 0.5), P.call(23.0, 4.6, H + 0.5), P.call(52.0, 4.6, 0.0), P.call(52.0, -4.6, 0.0), herbe],
			[P.call(23.0, -3.4, H + 0.55), P.call(23.0, 3.4, H + 0.55), P.call(52.0, 3.4, 0.05), P.call(52.0, -3.4, 0.05), terre]]
		for u: float in [-1.0, 1.0]:
			faces.append([P.call(23.0, u * 4.6, H + 0.5), P.call(52.0, u * 4.6, 0.0), P.call(50.0, u * 5.0, -0.05), P.call(23.0, u * 12.0, -0.05), herbe * 0.9])
		for f: Array in faces:
			var n: Vector3 = ((f[1] - f[0]) as Vector3).cross((f[2] - f[0]) as Vector3).normalized()
			if n.y < 0.0:
				n = -n
			var tri: Array = [f[0], f[1], f[2], f[0], f[2], f[3]]
			if ((f[1] - f[0]) as Vector3).cross((f[2] - f[0]) as Vector3).dot(n) > 0.0:
				tri = [f[0], f[2], f[1], f[0], f[3], f[2]]
			st.set_color(f[4])
			st.set_normal(n)
			for p: Vector3 in tri:
				st.add_vertex(p)
		m._collision(c + r * sd * 22.0, c + r * sd * 47.0, 3.0, 15.0)


# ═══════════ Hameaux ═══════════

static func _hameau(u: Dictionary, h: Dictionary, regions: Regions) -> void:
	var racine: Node3D = u.racine
	var e := regions.reseau.troncon_id(h.e)
	var ch: Chemin = e.chemin
	var demi := float(e.c.demi)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(h.s0) * 13 + 7
	var m := RouteMaillage.new()
	var dec := DecorRegion.new(racine, rng.seed)
	var teintes: Array[int] = [0xf0e2c4, 0xe8cfa8, 0xf2d8d0, 0xe6dcc8, 0xd8c8a8]
	var n := 0
	for sd: float in [1.0, -1.0]:
		var s: float = h.s0 + 6.0
		while s < h.s1 - 6.0:
			var pas := 15.0 + rng.randf() * 4.0
			if absf(s - h.place) >= 16.0:
				var t := ch.tangente(s)
				var w := 10.0 + rng.randf() * 3.0
				var d := 8.0 + rng.randf() * 2.0
				var q := ch.pos(s, sd * (demi + 10.5 + d * 0.5))
				var axe_x := absf(t.x) > absf(t.y)
				var vers := ch.point(s) - q
				var devant := ("S" if vers.y > 0.0 else "N") if axe_x else ("E" if vers.x > 0.0 else "W")
				var etages := 1 + (1 if rng.randf() < 0.6 else 0)
				var ww := w if axe_x else d
				var dd := d if axe_x else w
				if n in [1, 4, 6]:
					dec.commerce({"x": q.x, "z": q.y, "w": ww, "d": dd, "H": 7.6, "devant": devant, "style": Batiments.PIERRE if n == 4 else Batiments.ENDUIT,
						"teinte": Monde.couleur(teintes[rng.randi() % teintes.size()]), "toit": "pans", "teinte_toit": Color(0.66, 0.38, 0.29)}, "village", 6.0)
				else:
					dec.batiments.batiment({"x": q.x, "z": q.y, "w": ww, "d": dd, "H": etages * 3.0 + 0.6, "devant": devant, "style": Batiments.PIERRE if rng.randf() < 0.5 else Batiments.ENDUIT,
						"teinte": Monde.couleur(teintes[rng.randi() % teintes.size()]), "toit": "pans", "teinte_toit": Color(0.66, 0.38, 0.29), "couleur_porte": Monde.couleur([0x3a5a4a, 0x7a2a2a, 0x2a4a7a][n % 3])})
					dec.collision(Vector3(q.x, 3, q.y), Vector3(ww, 6, dd))
					var f := Batiments._normale(devant)
					var pf := Vector3(q.x, 0, q.y) + f * ((dd if absf(f.z) > 0.5 else ww) * 0.5)
					if rng.randf() < 0.6:
						dec.applique(pf + Vector3(f.z, 0, -f.x) * 0.95, f)
				n += 1
				if not await regions.tranche():
					return
			s += pas
	# place pavée : fontaine, tilleuls ; chapelle en face
	var pq := ch.pos(h.place, demi + 12.0)
	var t := ch.tangente(h.place)
	var g := Vector2(-t.y, t.x)
	m.poutre(pq - t * 10.0, pq + t * 10.0, 0.0, 0.1, 18.0, Color("b0a894"))
	var pierre := Outils3D.materiau(Color("d8ccb0"), 0.9)
	Outils3D.cylindre(dec.fixe, 2.3, 0.7, Vector3(pq.x, 0.42, pq.y), pierre, 20)
	Outils3D.cylindre(dec.fixe, 2.0, 0.06, Vector3(pq.x, 0.76, pq.y), Outils3D.materiau(Color("4a7aa8"), 0.1, 0.2), 20)
	Outils3D.cylindre(dec.fixe, 0.3, 1.8, Vector3(pq.x, 1.5, pq.y), pierre, 12)
	dec.collision(Vector3(pq.x, 0.8, pq.y), Vector3(4.2, 1.6, 4.2))
	for a: Vector2 in [Vector2(-7, -6), Vector2(7, -6), Vector2(-7, 6), Vector2(7, 6)]:
		var p := pq + t * a.x + g * a.y
		dec.arbre(p.x, p.y, 1.1, false, true, Arbres.Essence.TILLEUL)
	var cq := ch.pos(h.place, -(demi + 15.0))
	var mur := Color("e6dcc4")
	m.poutre(cq - t * 4.0, cq + t * 4.0, 0.0, 6.0, 13.0, mur)
	m.poutre(cq - t * 4.3, cq + t * 4.3, 6.0, 6.4, 13.6, Color("7a6a5a"))
	m.poutre(cq - t * 1.7, cq + t * 1.7, 6.4, 12.0, 3.4, mur)
	m._collision(cq - t * 4.0, cq + t * 4.0, 6.0, 13.0)
	var fleche := Outils3D.cylindre(dec.fixe, 2.8, 4.5, Vector3(cq.x, 14.2, cq.y), Outils3D.materiau(Color("6a7a8a"), 0.7), 4)
	(fleche.mesh as CylinderMesh).top_radius = 0.02
	fleche.rotation.y = PI * 0.25 + atan2(t.x, t.y)
	var s: float = h.s0
	while s <= h.s1:
		for sd: float in [1.0, -1.0]:
			var q := ch.pos(s + (14.0 if sd < 0.0 else 0.0), sd * (demi + 1.5))
			dec.lampadaire(q, ch.pos(s + (14.0 if sd < 0.0 else 0.0), 0.0) - q, 6.0)
		s += 28.0
	dec.mobilier_rue(e, h.place + 17.0, 1.0, "abribus", demi + 3.2, 0.0)
	for q: Vector2 in [Vector2(-6.5, 0.0), Vector2(6.5, 0.0)]:      # bancs de la place, tournés vers la fontaine
		var pb := pq + t * q.x
		dec.trottoir(0.1).banc(pb, atan2(pq.x - pb.x, pq.y - pb.y), false)
	if not await regions.tranche():
		return
	u.maisons_hameau = n
	m.terminer(racine, Regions.VUE)
	if not await regions.tranche():
		return
	await dec.terminer()


# ═══════════ Ronds-points ═══════════

static func rond_point(h: Dictionary, dec: DecorRegion) -> void:
	var c := Vector2(h.cx, h.cz)
	var ri: float = h.ri
	var fleurs: Array[Color] = [Color("e04a5a"), Color("f2c230"), Color("f08a30"), Color("d070c0"), Color("f4f0f0"), Color("8a4ad0")]
	# couronnes de vraies fleurs, par massifs d'une même couleur
	for rang in 5:
		var r := ri - 2.6 - rang * 0.75
		var nb := roundi(TAU * r / 0.85)
		for k in nb:
			var a := TAU * (k + 0.5 * (rang % 2)) / nb
			dec.fleurs_basses(c + Vector2(cos(a), sin(a)) * r, fleurs[(floori(a / TAU * 12.0) + (0 if rang < 3 else 2)) % 6], 0.4 + 0.5 * (1.0 - r / (ri - 1.0)), 0.55)
	var y := 0.88
	var pierre := Outils3D.materiau(Color("d8ccb0"), 0.9)
	var acier := Outils3D.materiau(Color("c8ccd0"), 0.35, 0.7)
	var noir := Outils3D.materiau(Color("30343a"), 0.7, 0.2)
	match String(h.id):
		"C":   # roue géante
			Outils3D.cylindre(dec.fixe, 2.8, 1.2, Vector3(c.x, y + 0.6, c.y), pierre, 20)
			for k in 20:
				var a := TAU * k / 20.0
				Outils3D.boite(dec.fixe, Vector3(1.3, 0.55, 0.7), Vector3(c.x + cos(a) * 3.7, y + 5.0 + sin(a) * 3.7, c.y), noir).rotation.z = a + PI * 0.5
			for k in 5:
				Outils3D.boite(dec.fixe, Vector3(0.3, 7.0, 0.3), Vector3(c.x, y + 5.0, c.y), acier).rotation.z = k * PI / 5.0
			Outils3D.cylindre(dec.fixe, 0.6, 0.8, Vector3(c.x, y + 5.0, c.y), acier, 14).rotation.x = PI * 0.5
		"P":   # ancre
			Outils3D.boite(dec.fixe, Vector3(0.6, 6.0, 0.6), Vector3(c.x, y + 3.0, c.y), noir)
			Outils3D.boite(dec.fixe, Vector3(4.0, 0.5, 0.5), Vector3(c.x, y + 5.2, c.y), noir)
			Outils3D.boite(dec.fixe, Vector3(3.8, 0.5, 0.5), Vector3(c.x, y + 0.3, c.y), noir)
			for s: float in [-1.0, 1.0]:
				Outils3D.boite(dec.fixe, Vector3(0.5, 2.4, 0.5), Vector3(c.x + s * 2.0, y + 1.1, c.y), noir).rotation.z = -s * 0.6
		"V":   # vieux tracteur et bottes de paille
			var paille := Outils3D.materiau(Color("d8c060"), 0.95)
			for i in 3:
				Outils3D.cylindre(dec.fixe, 0.9, 1.2, Vector3(c.x - 2.0 + i * 2.0, y + 0.8, c.y + 3.4), paille, 16).rotation.x = PI * 0.5
			var rouge := Outils3D.materiau(Color("c02a2a"), 0.6)
			Outils3D.boite(dec.fixe, Vector3(3.0, 0.9, 1.2), Vector3(c.x, y + 1.2, c.y), rouge)
			Outils3D.boite(dec.fixe, Vector3(1.0, 0.6, 1.2), Vector3(c.x - 0.8, y + 1.95, c.y), noir)
			for s: float in [-1.0, 1.0]:
				for q: Array in [[-0.9, 0.85, 0.45], [1.1, 0.48, 0.3]]:
					Outils3D.cylindre(dec.fixe, q[1], q[2], Vector3(c.x + float(q[0]), y + float(q[1]), c.y + s * 0.9), noir, 16).rotation.x = PI * 0.5
		"M":   # rochers
			for i in 5:
				var a := TAU * i / 5.0
				dec.rocher(Vector3(c.x + cos(a) * 3.0, y + 0.3, c.y + sin(a) * 3.0), Vector3(1.9, 1.5 + (i % 3) * 0.5, 1.7))
		_:   # obélisque
			Outils3D.boite(dec.fixe, Vector3(2, 1, 2), Vector3(c.x, y + 0.5, c.y), pierre)
			var o := Outils3D.cylindre(dec.fixe, 0.8, 7.0, Vector3(c.x, y + 4.5, c.y), pierre, 4)
			(o.mesh as CylinderMesh).top_radius = 0.28


# ═══════════ Horizon ═══════════

## Couronne de collines lointaines (rayon 1, mise à l'échelle de la portée de la caméra) : trois rangs, dont horizon.gdshader fait les reliefs.
static func horizon() -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for rang: Vector2 in [Vector2(1.0, 0.0), Vector2(0.985, 0.5), Vector2(0.97, 1.0)]:
		var n := 300
		st.set_color(Color(rang.y, 0, 0))
		for i in n:
			var a0 := TAU * i / n
			var a1 := TAU * (i + 1) / n
			for q: Vector2 in [Vector2(a0, 0), Vector2(a0, 1), Vector2(a1, 1), Vector2(a0, 0), Vector2(a1, 1), Vector2(a1, 0)]:
				st.set_uv(q)
				st.add_vertex(Vector3(cos(q.x) * rang.x, 0.0, sin(q.x) * rang.x))
	var mi := MeshInstance3D.new()
	mi.name = "Horizon"
	mi.mesh = st.commit()
	var m := ShaderMaterial.new()
	m.shader = preload("res://scripts/regions/horizon.gdshader")
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.custom_aabb = AABB(Vector3(-2, -1, -2), Vector3(4, 2, 4))
	return mi
