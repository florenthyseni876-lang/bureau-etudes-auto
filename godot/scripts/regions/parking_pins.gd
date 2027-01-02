class_name ParkingPins
extends RefCounted
## Parking du centre commercial des Pins : enrobé, rangs de places de part et d'autre d'îlots plantés, mâts d'éclairage, abris à
## chariots, allée des piétons jusqu'aux portes, et une entrée sur chacune des deux rues. Tout va dans les maillages que la région a
## déjà (chaussées, arbres, haies, voitures garées) : presque rien de plus à dessiner.

const ENROBE := Color(0.118, 0.118, 0.124, RouteMaillage.SANS_VOIES)
const BLANC := Color(0.66, 0.66, 0.63, 0.0)
const BLEU := Color(0.03, 0.12, 0.36, 0.0)
const ECORCE := Color(0.085, 0.05, 0.03, 0.0)
const BORDURE := Color(0.7, 0.69, 0.66)
const PLACE := Vector2(3.0, 4.8)
const ILOTS_Z: Array[float] = [1360.5, 1383.0, 1405.5]      ## axe de chaque rang double
const MOITIES: Array[Vector2] = [Vector2(30.0, 81.0), Vector2(95.0, 146.0)]      ## d'un bout à l'autre, une voie au milieu
const DEMI_ILOT := 0.9
const PORTE_X := 105.0              ## portes du centre commercial
const ALLEE_PIETONS := 5.0
const ENTREE := 7.0


## Dalle, rangs des deux bords et leurs voitures. Le tirage au sort est celui de toute la région : il ne doit pas changer.
static func bords(m: RouteMaillage, dec: DecorRegion, rng: RandomNumberGenerator) -> void:
	var pk := RegionPins.PARKING
	m.dalle(pk, 0.02, ENROBE)
	var x := pk.position.x + 6.0
	while x < pk.end.x - 4.0:
		for z: float in [pk.position.y + 3.0, pk.end.y - 3.0]:
			_marque(m, Rect2(x - 0.06, z - 2.4, 0.12, 4.8))
		x += PLACE.x
	x = pk.position.x + 7.5
	while x < pk.end.x - 6.0:
		for z: float in [pk.position.y + 3.0, pk.end.y - 3.0]:
			if rng.randf() < 0.45:
				var cap := (0.0 if rng.randf() < 0.5 else PI) + rng.randf_range(-0.03, 0.03)
				if z < pk.get_center().y and absf(x - PORTE_X) < 5.0 or z > pk.get_center().y and absf(x - 88.0) < 5.5:
					dec._rng.randi()          # passage des piétons, entrée du boulevard : la place reste libre
				else:
					dec.voiture_garee(x, z, cap)
		x += PLACE.x


## Le reste, une fois la région faite : `dec.pieds()` dit où sont déjà arbres et lampadaires des rues.
static func amenager(m: RouteMaillage, dec: DecorRegion, regions: Regions) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1338
	for z in ILOTS_Z:
		for moitie in MOITIES:
			_ilot(m, dec, rng, z, moitie)
			if not await regions.tranche():
				return
	_pietons(m, dec)
	if not await regions.tranche():
		return
	_entrees(m, dec)
	if not await regions.tranche():
		return
	# sens de circulation peint dans les voies
	for z: float in [1349.0, 1371.75, 1394.25, 1417.0]:
		for x: float in [42.0, 70.0, 108.0, 136.0]:
			for sens: float in [-1.0, 1.0]:
				_fleche(m, Vector2(x + sens * 3.0, z + sens * 2.4), sens)
	await regions.tranche()


static func _marque(m: RouteMaillage, r: Rect2, c: Color = BLANC, y: float = 0.03) -> void:
	m._quad(Vector3(r.position.x, y, r.position.y), Vector3(r.end.x, y, r.position.y), Vector3(r.end.x, y, r.end.y), Vector3(r.position.x, y, r.end.y), c)


## Flèche au sol, le long de x.
static func _fleche(m: RouteMaillage, p: Vector2, sens: float) -> void:
	_marque(m, Rect2(p.x - 1.1, p.y - 0.08, 2.2, 0.16))
	var a := Vector3(p.x + sens * 1.9, 0.03, p.y)
	var b := Vector3(p.x + sens * 0.9, 0.03, p.y - 0.45)
	var c := Vector3(p.x + sens * 0.9, 0.03, p.y + 0.45)
	if sens > 0.0:
		m._quad(b, a, a, c, BLANC)
	else:
		m._quad(a, b, c, a, BLANC)


## Bande plantée entre deux rangs tête-bêche : bordure, écorces, haie basse interrompue par les arbres, un mât à deux têtes.
static func _ilot(m: RouteMaillage, dec: DecorRegion, rng: RandomNumberGenerator, z: float, x: Vector2) -> void:
	_cadre(m, Rect2(x.x, z - DEMI_ILOT, x.y - x.x, DEMI_ILOT * 2.0), ECORCE)
	var nb := roundi((x.y - x.x) / PLACE.x)
	for cote: float in [-1.0, 1.0]:
		var bord := z + cote * (DEMI_ILOT + 0.1)
		var milieu := bord + cote * PLACE.y * 0.5
		for i in nb + 1:
			_marque(m, Rect2(x.x + i * PLACE.x - 0.06, milieu - PLACE.y * 0.5, 0.12, PLACE.y))
		for i in nb:
			# on se gare d'abord près des portes
			var px := x.x + (i + 0.5) * PLACE.x
			var loin := Vector2(px - PORTE_X, milieu - 1338.0).length()
			if _abri_ici(z, x, i, cote):
				continue
			if rng.randf() < lerpf(0.42, 0.03, clampf(loin / 75.0, 0.0, 1.0)):
				dec.voiture_garee(px, milieu, (0.0 if rng.randf() < 0.6 else PI) + rng.randf_range(-0.03, 0.03))
	var mat := (x.x + x.y) * 0.5
	for cote: float in [-1.0, 1.0]:
		dec.lampadaire(Vector2(mat + cote * 0.01, z), Vector2(0, cote), 9.0)
	var arbres: Array[float] = []
	for i in 4:
		arbres.append(x.x + 3.5 + i * (x.y - x.x - 7.0) / 3.0)
		dec.arbre(arbres[i], z, rng.randf_range(0.62, 0.8), false, true, Arbres.Essence.TILLEUL)
	for i in 3:
		var a := arbres[i] + 1.5
		var b := arbres[i + 1] - 1.5
		for bout: Vector2 in ([Vector2(a, mat - 1.0), Vector2(mat + 1.0, b)] if a < mat and b > mat else [Vector2(a, b)]):
			dec.haie(Vector2(bout.x, z), Vector2(bout.y, z), 0.75, 0.9, 0.1)
	if _a_un_abri(z, x):
		_abri(dec, x.x + PLACE.x * 8.5, z + (DEMI_ILOT + 0.1 + PLACE.y * 0.5))


static func _a_un_abri(z: float, x: Vector2) -> bool:
	return z < ILOTS_Z[2] and (x.x > 88.0) == (z < ILOTS_Z[1])


static func _abri_ici(z: float, x: Vector2, place: int, cote: float) -> bool:
	return _a_un_abri(z, x) and cote > 0.0 and place == 8


## Bordure de béton autour d'un rectangle, rempli d'une teinte.
static func _cadre(m: RouteMaillage, r: Rect2, c: Color) -> void:
	_marque(m, r, c, 0.1)
	for cote: Array in [[r.position, Vector2(r.end.x, r.position.y)], [Vector2(r.position.x, r.end.y), r.end], [r.position, Vector2(r.position.x, r.end.y)], [Vector2(r.end.x, r.position.y), r.end]]:
		m.poutre(cote[0], cote[1], 0.0, 0.14, 0.18, BORDURE)


## Abri à chariots, sur une place : arceaux, toit, et une file de chariots emboîtés.
static func _abri(dec: DecorRegion, x: float, z: float) -> void:
	var metal := Outils3D.materiau(Color(0.3, 0.33, 0.36), 0.5, 0.5)
	for px: float in [-1.15, 1.15]:
		for pz: float in [-2.0, 2.0]:
			Outils3D.boite(dec.fixe, Vector3(0.08, 2.1, 0.08), Vector3(x + px, 1.05, z + pz), metal)
		for y: float in [0.45, 0.95]:
			Outils3D.boite(dec.fixe, Vector3(0.05, 0.06, 4.0), Vector3(x + px, y, z), metal)
	Outils3D.boite(dec.fixe, Vector3(2.6, 0.08, 4.4), Vector3(x, 2.14, z), Outils3D.materiau(Color("c02a2a"), 0.5))
	Outils3D.boite(dec.fixe, Vector3(2.3, 0.05, 0.05), Vector3(x, 0.95, z - 2.0), metal)
	var panier := Outils3D.materiau(Color(0.55, 0.58, 0.61), 0.35, 0.6)
	for file: Array in [[-0.55, 7], [0.55, 4]]:
		for i in int(file[1]):
			var cz := z - 1.5 + i * 0.3
			Outils3D.boite(dec.fixe, Vector3(0.52, 0.4, 0.035), Vector3(x + file[0], 0.78, cz), panier)
			Outils3D.boite(dec.fixe, Vector3(0.44, 0.05, 0.28), Vector3(x + file[0], 0.2, cz), panier)
			Outils3D.boite(dec.fixe, Vector3(0.56, 0.05, 0.05), Vector3(x + file[0], 1.02, cz + 0.05), Outils3D.materiau(Color("c02a2a"), 0.5))
		var l := 0.3 * (int(file[1]) - 1)
		for cote: float in [-0.26, 0.26]:
			Outils3D.boite(dec.fixe, Vector3(0.025, 0.36, l), Vector3(x + file[0] + cote, 0.78, z - 1.5 + l * 0.5), panier)
	dec.collision(Vector3(x, 1.0, z), Vector3(2.5, 2.0, 4.2))


## Du parking aux portes : un passage entre les voitures, puis une allée de dalles bordée d'arbustes et de bancs.
static func _pietons(m: RouteMaillage, dec: DecorRegion) -> void:
	var haut := RegionPins.PARKING.position.y
	var porte := 1312.0
	m.dalle(Rect2(PORTE_X - ALLEE_PIETONS * 0.5, porte, ALLEE_PIETONS, haut - porte), 0.03, RouteMaillage.TROTTOIR)
	m.dalle(Rect2(PORTE_X - 12.0, porte, 24.0, 5.0), 0.028, RouteMaillage.TROTTOIR)
	for i in 5:
		_marque(m, Rect2(PORTE_X - 2.25 + i, haut + 5.6, 0.5, 11.0))
	for cote: float in [-1.0, 1.0]:
		dec.haie(Vector2(PORTE_X + cote * 3.3, porte + 7.0), Vector2(PORTE_X + cote * 3.3, haut - 1.5), 0.7, 0.7)
		for z: float in [porte + 9.0, porte + 20.0]:
			dec.arbre(PORTE_X + cote * 8.5, z, 0.8, false, true, Arbres.Essence.TILLEUL)
		# places réservées, de part et d'autre du passage
		for i in 2:
			var x := PORTE_X + cote * (4.5 + i * PLACE.x)
			_marque(m, Rect2(x - 1.3, haut + 0.8, 2.6, 4.4), BLEU, 0.026)
			_marque(m, Rect2(x - 0.16, haut + 2.0, 0.32, 1.5), BLANC)
			_marque(m, Rect2(x - 0.5, haut + 2.5, 1.0, 0.3), BLANC)


## Une entrée par rue, là où il n'y a ni arbre ni lampadaire ; une haie basse ferme le reste du bord.
static func _entrees(m: RouteMaillage, dec: DecorRegion) -> void:
	var pk := RegionPins.PARKING
	var pieds := dec.pieds()
	var z := place_libre(pieds, Rect2(6.0, 1371.75 - ENTREE * 0.5, 10.0, ENTREE), Vector2(0, 1))
	m.dalle(Rect2(6.3, z.y, pk.position.x - 6.3, ENTREE), 0.02, ENROBE)
	var x := place_libre(pieds, Rect2(88.0 - ENTREE * 0.5, pk.end.y + 1.5, ENTREE, 4.5), Vector2(1, 0))
	m.dalle(Rect2(x.x, pk.end.y, ENTREE, 1433.7 - pk.end.y), 0.02, ENROBE)
	_marque(m, Rect2(pk.position.x - 1.0, z.y + 0.3, 0.4, ENTREE * 0.5 - 0.6))
	_marque(m, Rect2(x.x + ENTREE * 0.5 + 0.3, pk.end.y + 0.6, ENTREE * 0.5 - 0.6, 0.4))
	var bx := pk.position.x - 0.5
	var bz := pk.end.y + 0.5
	for bord: Array in [[Vector2(bx, pk.position.y), Vector2(bx, z.y - 1.0)], [Vector2(bx, z.y + ENTREE + 1.0), Vector2(bx, bz)], [Vector2(bx, bz), Vector2(x.x - 1.0, bz)], [Vector2(x.x + ENTREE + 1.0, bz), Vector2(pk.end.x, bz)]]:
		dec.haie(bord[0], bord[1], 0.8, 0.7)


## Décale `r` le long de `sens`, d'un côté puis de l'autre, jusqu'à ce qu'aucun pied n'y soit ; rend son coin.
static func place_libre(pieds: Array[Vector2], r: Rect2, sens: Vector2) -> Vector2:
	for i in 24:
		var q := Rect2(r.position + sens * (ceilf(i * 0.5) * (1.0 if i % 2 else -1.0)), r.size)
		if not pieds.any(func(p: Vector2) -> bool: return q.grow(0.7).has_point(p)):
			return q.position
	return r.position


## Entrée du centre commercial : portail plus haut que le toit, portes vitrées sous un auvent, bandeau de couleur sur toute la façade.
static func portail(dec: DecorRegion, q: Dictionary) -> void:
	var z := float(q.z) + float(q.d) * 0.5
	var x := float(q.x)
	var h := float(q.H)
	var rouge := Monde.couleur(q.enseigne)
	var clair := Color(0.9, 0.89, 0.86)
	var alu := Color(0.62, 0.64, 0.66)
	dec.uni(Vector3(x, 4.35, z + 0.1), Vector3(float(q.w) + 0.3, 0.5, 0.24), rouge)
	for s: float in [-1.0, 1.0]:
		dec.uni(Vector3(x + s * 5.6, (h + 1.4) * 0.5, z + 0.4), Vector3(1.2, h + 1.4, 1.0), clair)
	dec.uni(Vector3(x, (h + 5.3) * 0.5 + 0.3, z + 0.05), Vector3(10.0, h - 3.6, 0.3), clair)
	dec.uni(Vector3(x, h + 1.5, z + 0.35), Vector3(12.6, 0.2, 1.2), rouge)
	# portes coulissantes
	dec.uni(Vector3(x, 1.8, z + 0.16), Vector3(10.0, 3.6, 0.3), Color(0.07, 0.1, 0.12))
	for i in 7:
		dec.uni(Vector3(x - 4.95 + i * 1.65, 1.8, z + 0.34), Vector3(0.09, 3.6, 0.08), alu)
	for y: float in [0.06, 2.45, 3.55]:
		dec.uni(Vector3(x, y, z + 0.34), Vector3(10.0, 0.12, 0.08), alu)
	dec.uni(Vector3(x, 3.75, z + 1.0), Vector3(11.0, 0.16, 2.0), alu)
