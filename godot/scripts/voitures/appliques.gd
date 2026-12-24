class_name AppliqueVoiture
extends RefCounted
## Pièces posées sur la tôle (js/44b §9 et §12) : plaques en relief qui épousent la face avant ou arrière (optiques,
## calandres, feux, prises d'air) ou le flanc (débord des optiques, écopes). Formes 2D : quadrilatères, disques, traits.

## Niveaux de relief au-dessus de la tôle (m) : deux pièces de matières différentes sont toujours séparées d'au moins
## 8 mm (sinon leurs faces seraient quasi confondues : scintillement). js/44b, NIV.
const FOND := 0.008
const BORD := 0.018
const INTERNE := 0.024   ## feux de jour, sous la glace bombée des optiques (OptiquesVoiture.GLACE)
const VERRE := 0.028
const SAILLIE := 0.038


## Plaque posée sur la face avant (front) ou arrière : fn(s, t) → Vector2(x, y) ; `relief` mesuré selon la normale de la tôle.
static func applique(S: FormeCaisse, front: bool, fn: Callable, nu: int, nv: int, relief: float) -> GeoVoiture:
	var dir := 1.0 if front else -1.0
	var a: Vector2 = fn.call(0.0, 0.0)
	var b: Vector2 = fn.call(1.0, 0.0)
	var c: Vector2 = fn.call(0.0, 1.0)
	# une maille tous les 3 cm au plus, pour épouser la courbure de la tôle sans la traverser
	nu = mini(40, maxi(nu, ceili(a.distance_to(b) / 0.03)))
	nv = mini(40, maxi(nv, ceili(a.distance_to(c) / 0.03)))
	return GeoVoiture.nappe(nu, nv, func(s: float, t: float) -> Vector3: return point(S, front, fn.call(s, t), relief), Vector3(0, 0, dir))


## Point à `relief` m au-dessus de la tôle de la face avant ou arrière, en q = (x, y).
static func point(S: FormeCaisse, front: bool, q: Vector2, relief: float) -> Vector3:
	var sg := -1.0 if q.x < 0.0 else 1.0
	var d := S.dans_la_tole(front, absf(q.x), q.y)
	return Vector3(sg * d.x, d.y, S.z_bout(front, d.x, d.y)) + normale(S, front, sg, d) * relief


## Normale de la tôle en d = (|x|, y), du côté sg.
static func normale(S: FormeCaisse, front: bool, sg: float, d: Vector2) -> Vector3:
	var e := 0.02
	var xl := maxf(0.0, d.x - e)
	var zx := sg * (S.z_bout(front, d.x + e, d.y) - S.z_bout(front, xl, d.y)) / (d.x + e - xl)
	var zy := (S.z_bout(front, d.x, d.y + e) - S.z_bout(front, d.x, d.y - e)) / (2.0 * e)
	return Vector3(-zx if front else zx, -zy if front else zy, 1.0 if front else -1.0).normalized()


## Pièce posée sur le flanc (côté sg) : fn(s, t) → Vector2(z, y) ; relief vers l'extérieur.
static func applique_flanc(S: FormeCaisse, sg: float, fn: Callable, nu: int, nv: int, relief: float) -> GeoVoiture:
	var pose := func(s: float, t: float) -> Vector3:
		var q: Vector2 = fn.call(s, t)
		return Vector3(sg * (S.x_flanc(q.x, q.y) + relief), q.y, q.x)
	return GeoVoiture.nappe(nu, nv, pose, Vector3(sg, 0, 0))


## Quadrilatère de coins [haut-intérieur, haut-extérieur, bas-extérieur, bas-intérieur] (interpolation bilinéaire).
static func quad(c: Array) -> Callable:
	var c0: Vector2 = c[0]
	var c1: Vector2 = c[1]
	var c2: Vector2 = c[2]
	var c3: Vector2 = c[3]
	return func(s: float, t: float) -> Vector2:
		return c0.lerp(c1, s).lerp(c3.lerp(c2, s), t)


static func disque(cx: float, cy: float, r: float) -> Callable:
	return func(s: float, t: float) -> Vector2:
		return Vector2(cx + r * s * cos(t * TAU), cy + r * s * sin(t * TAU))


## Même quadrilatère agrandi de m tout autour (cerclages sombres).
static func elargi(c: Array, m: float) -> Array:
	var centre := (Vector2(c[0]) + Vector2(c[1]) + Vector2(c[2]) + Vector2(c[3])) / 4.0
	var out := []
	for q: Vector2 in c:
		out.append(Vector2(q.x + signf(q.x - centre.x) * m, q.y + signf(q.y - centre.y) * m))
	return out


## Trait posé sur la face, de p à q, épaisseur e (m).
static func trait_sur_face(S: FormeCaisse, liste: Array, front: bool, p: Vector2, q: Vector2, e: float, niv: float) -> void:
	var d := q - p
	var l := d.length()
	if l == 0.0:
		l = 1.0
	var nrm := Vector2(-d.y, d.x) / l * e / 2.0
	liste.append(applique(S, front, quad([p + nrm, q + nrm, q - nrm, p - nrm]), maxi(2, roundi(l / 0.03)), 1, niv))


## Y couché dans un bloc optique (Dacia) : la tige part du bord intérieur, deux bras vers les coins extérieurs.
static func y_lumineux(S: FormeCaisse, liste: Array, front: bool, c: Array, niv: float) -> void:
	var c0: Vector2 = c[0]
	var c1: Vector2 = c[1]
	var c2: Vector2 = c[2]
	var c3: Vector2 = c[3]
	var m := Vector2(lerpf(c0.x, c1.x, 0.45), lerpf((c0.y + c3.y) / 2.0, (c1.y + c2.y) / 2.0, 0.45))
	trait_sur_face(S, liste, front, Vector2(lerpf(c0.x, c1.x, 0.1), (c0.y + c3.y) / 2.0), m, 0.014, niv)
	trait_sur_face(S, liste, front, m, Vector2(lerpf(c0.x, c1.x, 0.92), lerpf(c1.y, c2.y, 0.18)), 0.014, niv)
	trait_sur_face(S, liste, front, m, Vector2(lerpf(c0.x, c1.x, 0.92), lerpf(c1.y, c2.y, 0.82)), 0.014, niv)


## Point de la tôle du côté sg à (z, y), décalé de dx vers l'extérieur.
static func surface_flanc(S: FormeCaisse, sg: float, z: float, y: float, dx: float = 0.0) -> Vector3:
	return Vector3(sg * (S.x_flanc(z, y) + dx), y, z)
