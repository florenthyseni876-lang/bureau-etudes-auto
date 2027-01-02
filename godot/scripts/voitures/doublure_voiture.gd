class_name DoublureVoiture
extends RefCounted
## Doublure de l'habitacle détaillé : la tôle elle-même (flancs, montants, toit, passages de roue), reprise à l'envers et 4 mm en dedans.
## Vue seulement de l'intérieur, elle ne peut ni dépasser dehors ni laisser de jour : les vitres sont ses seules ouvertures.

const JEU := 0.004
const PLANCHER := 0.285
const PLANCHER_MAX := 0.44
const PLASTIQUE := Color(0.15, 0.15, 0.16)
const CIEL := Color(0.62, 0.6, 0.56)
const JOINT := Color(0.035, 0.036, 0.04)
const MOQUETTE := Color(0.09, 0.09, 0.1)


static func materiau() -> StandardMaterial3D:
	return MateriauxVoiture.garniture()      # une seule face, couleur par sommet


static func construire(S: FormeCaisse, coque: GeoVoiture, habitacle: GeoVoiture, chassis: GeoVoiture) -> GeoVoiture:
	var g := GeoVoiture.new()
	# cloison du moteur arrière, ou fond du coffre (en deçà du bouclier, dont les plis serrés ne se laissent pas doubler)
	var arriere := S.lid_hi + 0.03 if S.rear_lid else maxf(S.zr + 0.08, minf(S.zr + 0.25, S.zrb - 0.03))
	var jeu := 0.014 if S.sh.get("tole_arriere", false) else JEU   # les nervures d'un fourgon tôlé ressortent de 1 cm dedans
	var avant := S.zc + 0.18                                     # tablier, devant le pédalier
	var flancs := _envers(coque, arriere, avant, func(_v: Vector3) -> Color: return PLASTIQUE, jeu)
	for k in flancs.p.size():      # au bord de l'épaule la normale penche : le décalage ferait ressortir le point
		if flancs.p[k].y > S.hb - 0.1:
			flancs.p[k] = S.dans_l_habitacle(flancs.p[k], 0.002)
	g.ajouter(flancs)
	g.ajouter(_envers(_hors_des_vitres(S, habitacle), arriere, avant, func(v: Vector3) -> Color:
		var t := S.gz(v.z)
		return CIEL if v.y > t.yW - 0.002 and v.y > S.hb + 0.2 else PLASTIQUE, jeu))
	# jupe au pied des vitres : recouvre le raccord entre l'épaule du flanc et l'habitacle
	for sg: float in [-1.0, 1.0]:
		g.ajouter(GeoVoiture.nappe(40, 1, func(s: float, t: float) -> Vector3:
			var z := lerpf(maxf(arriere, S.zrb), S.zc + 0.02, s)
			var h := S.gz(z)
			return Vector3(sg * (h.wg - 0.008), lerpf(h.y0 - 0.06, h.y0 + 0.012, t), z), Vector3(-sg, 0, 0)).colorer(PLASTIQUE))
	# la baie des vitres latérales s'ouvre jusqu'à la tranche de tôle suivante, un peu au-delà du verre : on ferme ce reste aux deux bouts
	for bout: Array in [[S.zE - 0.12, S.zE], [S.zS, S.zS + 0.08]]:
		for sg: float in [-1.0, 1.0]:
			g.ajouter(GeoVoiture.nappe(4, 6, func(s: float, t: float) -> Vector3:
				var z := lerpf(bout[0], bout[1], s)
				var h := S.gz(z)
				var y := lerpf(h.y0 - 0.02, h.yW, t)
				return Vector3(sg * (S.x_habitacle(h, y) - 0.006), y, z), Vector3(-sg, 0, 0)).colorer(PLASTIQUE))
	# même reste en haut du pare-brise
	g.ajouter(GeoVoiture.nappe(3, 12, func(s: float, t: float) -> Vector3:
		var z := lerpf(S.zRf - 0.1, S.zRf + 0.008, s)
		return S.point_dessus((2.0 * t - 1.0) * (S.gz(z).wt - 0.004), z, -0.006), Vector3.DOWN).colorer(CIEL))
	# pare-soleil couchés sous le toit dont ils suivent le bombé, coins ronds, leur charnière et l'agrafe du milieu ; plafonnier
	var arriere_ps := S.zRf - 0.175
	for sg: float in [1.0, -1.0]:
		var x0 := sg * minf(0.37 * S.W / 1.799, S.gz(S.zRf - 0.1).wt - 0.2)
		g.ajouter(GeoVoiture.nappe(16, 10, func(s: float, t: float) -> Vector3:
			var u := 2.0 * s - 1.0
			var v := 2.0 * t - 1.0
			var rond := pow(pow(absf(u), 7.0) + pow(absf(v), 5.0), 0.5)
			var k := 1.0 - 0.07 * rond * 0.5
			var q := S.dans_l_habitacle(Vector3(x0 + 0.17 * u * k, S.H, lerpf(arriere_ps, S.zRf - 0.022, 0.5 + 0.5 * v * k)), 0.006)
			q.y -= 0.02 * sqrt(maxf(0.0, 1.0 - pow(maxf(absf(u), absf(v)), 8.0)))
			return q, Vector3.DOWN).colorer(CIEL * 0.93))
		for bout: Array in [[0.172, 0.014], [-0.172, 0.011]]:
			var q := S.dans_l_habitacle(Vector3(x0 + float(bout[0]), S.H, S.zRf - 0.04), 0.012)
			g.ajouter(GeoVoiture.bxg(0.022, 0.012, bout[1] * 1.6, q).colorer(PLASTIQUE))
	var plafonnier := GeoVoiture.bxg(0.13, 0.02, 0.085, Vector3(0, S.H - 0.07, S.zRf - 0.15))
	for k in plafonnier.p.size():
		var q := plafonnier.p[k]
		plafonnier.p[k] = S.dans_l_habitacle(Vector3(q.x, S.H, q.z), 0.004 if q.y > S.H - 0.07 else 0.02)
	g.ajouter(plafonnier.colorer(CIEL))
	# coins hauts du pare-brise : un congé au lieu d'un angle vif
	for sg: float in [1.0, -1.0]:
		g.ajouter(GeoVoiture.nappe(10, 2, func(s: float, t: float) -> Vector3:
			var a := PI * 0.5 * s
			var dz := lerpf(0.0, 0.1 * (1.0 - sin(a)), t)
			var dx := lerpf(0.0, 0.11 * (1.0 - cos(a)), t)
			var z := S.zRf + 0.03 + dz
			return S.point_dessus(sg * (S.demi_vitre(S.gz(z)) + 0.004 - dx), z, -0.009), Vector3.DOWN).colorer(JOINT))
	# joints noirs et montants vitrés, dessinés dehors d'un seul côté : leur envers ferme le bord des vitres ; les mêmes, plus larges,
	# recouvrent les coins : ceux-là sont ramenés point par point juste sous la tôle, pour ne jamais dépasser de la silhouette vue de dehors.
	var joints := {"dark": [], "glass": []}
	CaisseVoiture.vitres(S, joints)
	# sauf la bande émaillée collée sous le verre : vue de dedans, elle mangerait 4 cm de vue tout autour
	var email := range(2, 4) if joints.glass.size() > 1 and not S.sh.get("tole_arriere", false) else range(1, 2)
	for k in joints.dark.size():
		if not email.has(k):
			g.ajouter(_envers(joints.dark[k], arriere, avant, func(_v: Vector3) -> Color: return JOINT, 0.0))
	joints.dark.clear()
	joints.dark.append(CaisseVoiture.cadre_axial(S, S.zc - 0.012, S.zRf + 0.04, 0.0, 0.06))
	if not S.sh.get("tole_arriere", false):
		joints.dark.append(CaisseVoiture.cadre_axial(S, S.z_lun_haut - 0.002, S.z_lun_bas, 0.0, 0.03))
	for sg: float in [-1.0, 1.0]:
		joints.dark.append(CaisseVoiture.cadre_lateral(S, S.zS + 0.004, S.zE - 0.004, sg, 0.0, 0.05))
	for c: GeoVoiture in joints.dark:
		var envers := _envers(c, arriere, avant, func(_v: Vector3) -> Color: return JOINT, 0.0)
		for k in envers.p.size():
			var q := envers.p[k]
			q.z = clampf(q.z, S.zrb + 0.005, S.zc - 0.005)
			envers.p[k] = S.dans_l_habitacle(q, maxf(0.008, jeu + 0.004))      # devant la doublure, d'un trait net : à fleur, il la percerait par endroits
		g.ajouter(envers)
	var roues := {"dark": []}
	FlancsVoiture.coquilles_de_roue(S, roues)
	for c: GeoVoiture in roues.dark:
		g.ajouter(_envers(c, arriere, avant, func(_v: Vector3) -> Color: return MOQUETTE, 0.0))
	g.ajouter(_plancher(S, arriere, avant, _dessus_du_chassis(S, chassis)))
	g.ajouter(_cloison(S, avant, Vector3.FORWARD))
	# même raccord derrière la lunette, sous le couvercle du coffre
	g.ajouter(GeoVoiture.nappe(4, 10, func(s: float, t: float) -> Vector3:
		var z := lerpf(maxf(arriere, S.zrb - 0.1), S.zrb + 0.03, s)
		return S.dans_l_habitacle(Vector3((2.0 * t - 1.0) * S.half_w(z) * 0.97, S.top(z), z), 0.003), Vector3.DOWN).colorer(PLASTIQUE))
	if not S.rear_lid:      # sous le bord du capot, du pied du pare-brise à la cloison
		g.ajouter(GeoVoiture.nappe(4, 12, func(s: float, t: float) -> Vector3:
			var z := lerpf(S.zc - 0.03, avant, s)
			return S.dans_l_habitacle(Vector3((2.0 * t - 1.0) * S.half_w(z) * 0.97, S.top(z), z), 0.004), Vector3.DOWN).colorer(JOINT))
	g.ajouter(_cloison(S, arriere, Vector3.BACK))
	for k in g.p.size():
		if g.p[k].y < S.hb - 0.1:
			g.p[k] = CaisseVoiture.sous_l_ourlet(S, g.p[k], 0.006)
	return g


## Le pavillon sans la tôle qui continue sous le verre, au pied du pare-brise et de la lunette : de dedans, elle boucherait la vue.
static func _hors_des_vitres(S: FormeCaisse, g: GeoVoiture) -> GeoVoiture:
	var o := GeoVoiture.new()
	o.p = g.p
	o.n = g.n
	var arriere_vitre: bool = not S.sh.get("tole_arriere", false)
	for k in range(0, g.i.size(), 3):
		var a := g.p[g.i[k]]
		var b := g.p[g.i[k + 1]]
		var c := g.p[g.i[k + 2]]
		var q := (a + b + c) / 3.0
		# d'après les bords du carreau, pour que ses deux triangles partent ensemble : la découpe est droite, sans dents de scie
		var z0 := minf(a.z, minf(b.z, c.z))
		var z1 := maxf(a.z, maxf(b.z, c.z))
		if (z0 > S.zRf + 0.01 and z1 < S.zc - 0.05) or (arriere_vitre and z0 > S.z_lun_bas - 0.002 and z1 < S.z_lun_haut + 0.002):
			var bord := maxf(S.demi_vitre(S.gz(z0)), S.demi_vitre(S.gz(z1)))
			if maxf(absf(a.x), maxf(absf(b.x), absf(c.x))) < bord - 0.004 and q.y > S.dessus_y(S.gz(q.z), q.x) - 0.02:
				continue
		o.i.append_array([g.i[k], g.i[k + 1], g.i[k + 2]])
	return o


## Les triangles de `g` entre za et zb, retournés vers l'intérieur.
static func _envers(g: GeoVoiture, za: float, zb: float, couleur: Callable, jeu := JEU) -> GeoVoiture:
	var o := GeoVoiture.new()
	var place := {}
	for k in range(0, g.i.size(), 3):
		var a := g.p[g.i[k]].z
		var b := g.p[g.i[k + 1]].z
		var d := g.p[g.i[k + 2]].z
		if maxf(a, maxf(b, d)) < za or minf(a, minf(b, d)) > zb:      # un triangle à cheval est gardé : il recouvre la cloison
			continue
		for v: int in [g.i[k], g.i[k + 2], g.i[k + 1]]:
			if not place.has(v):
				place[v] = o.p.size()
				o.p.append(g.p[v] - g.n[v] * jeu)
				o.n.append(-g.n[v])
				o.c.append(couleur.call(g.p[v]))
			o.i.append(place[v])
	return o


## Demi-largeur libre au ras du plancher : la tôle, ou le fond du passage de roue.
static func _demi(S: FormeCaisse, z: float, y: float) -> float:
	for r: Array in S.roues:
		var R := S.arch_r(r[1])
		var d := absf(z - float(r[0]))
		if d < R and y < float(r[1]) + sqrt(R * R - d * d):
			return S.hw * 0.52 + 0.01
	return S.x_flanc(z, y) - 0.002


## Hauteur du châssis (conduites, réservoir, tôles…) tous les 5 cm, à ±15 cm : dans une voiture haute, il dépasse le plancher ordinaire.
## Au-dessus de PLANCHER_MAX, ce sont les suspensions et le moteur, déjà derrière les passages de roue et la cloison.
static func _dessus_du_chassis(S: FormeCaisse, chassis: GeoVoiture) -> Dictionary:
	var h := {}
	for v in chassis.p:
		if v.y > PLANCHER - 0.012 and v.y < PLANCHER_MAX and absf(v.x) < S.hw * 0.85:
			for d in range(-3, 4):
				var k := roundi(v.z * 20.0) + d
				h[k] = maxf(h.get(k, 0.0), v.y + 0.012)
	return h


static func _plancher(S: FormeCaisse, za: float, zb: float, dessus: Dictionary) -> GeoVoiture:
	var g := GeoVoiture.new()
	# un tronçon entre deux bords de passage de roue : la largeur y change d'un coup
	var bornes: Array[float] = [za, zb]
	for r: Array in S.roues:
		for s: float in [-1.0, 1.0]:
			var b := float(r[0]) + s * S.arch_r(r[1])
			if b > za + 0.02 and b < zb - 0.02:
				bornes.append(b)
	bornes.sort()
	for k in bornes.size() - 1:
		var a := bornes[k]
		var b := bornes[k + 1]
		g.ajouter(GeoVoiture.nappe(maxi(2, ceili((b - a) / 0.08)), 2, func(s: float, t: float) -> Vector3:
			var z := lerpf(a, b, s)
			var y := maxf(PLANCHER, maxf(S.yb(z) + 0.02, dessus.get(roundi(z * 20.0), 0.0)))
			return Vector3((2.0 * t - 1.0) * _demi(S, clampf(z, a + 0.001, b - 0.001), y), y, z), Vector3.UP).colorer(MOQUETTE))
	return g


## Cloison en travers de la caisse à l'abscisse z, vue du côté `vers`.
static func _cloison(S: FormeCaisse, z: float, vers: Vector3) -> GeoVoiture:
	var haut := S.top(z)
	return GeoVoiture.nappe(24, 2, func(s: float, t: float) -> Vector3:
		var y := lerpf(PLANCHER - 0.01, haut, 1.0 - (1.0 - s) * (1.0 - s))   # rangs serrés en haut, où l'épaule est ronde
		return Vector3((2.0 * t - 1.0) * _demi(S, z, y), y, z), vers).colorer(MOQUETTE)
