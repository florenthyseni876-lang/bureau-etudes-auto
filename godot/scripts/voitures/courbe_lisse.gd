class_name CourbeLisse
extends RefCounted
## Courbes lissées de Catmull-Rom centripètes (CatmullRomCurve3 de three.js, tel que js/44b s'en sert) :
##   CourbeLisse.lisser(cles, n)   points d'une courbe passant par les points clés, `n` par tronçon (sections de la caisse)
##   CourbeLisse.fonction(pts)     courbe y(z) échantillonnée finement (ligne de toit) ; .y(z) l'évalue

var _x := PackedFloat32Array()
var _y := PackedFloat32Array()


## Point de paramètre t ∈ [0, 1] de la courbe (non fermée) passant par `pts` (même calcul que getPoint de three.js).
static func point(pts: PackedVector2Array, t: float) -> Vector2:
	var l := pts.size()
	var pp := (l - 1) * t
	var ip := floori(pp)
	var poids := pp - ip
	if poids == 0.0 and ip == l - 1:
		ip = l - 2
		poids = 1.0
	var p0: Vector2
	if ip > 0:
		p0 = pts[ip - 1]
	else:
		p0 = pts[0] * 2.0 - pts[1]
	var p1 := pts[ip % l]
	var p2 := pts[(ip + 1) % l]
	var p3: Vector2
	if ip + 2 < l:
		p3 = pts[ip + 2]
	else:
		p3 = pts[l - 1] * 2.0 - pts[l - 2]
	# centripète : intervalles = distance^0,5 (distance au carré ^0,25)
	var dt0 := pow(p0.distance_squared_to(p1), 0.25)
	var dt1 := pow(p1.distance_squared_to(p2), 0.25)
	var dt2 := pow(p2.distance_squared_to(p3), 0.25)
	if dt1 < 1e-4:
		dt1 = 1.0
	if dt0 < 1e-4:
		dt0 = dt1
	if dt2 < 1e-4:
		dt2 = dt1
	return Vector2(_cr(p0.x, p1.x, p2.x, p3.x, dt0, dt1, dt2, poids), _cr(p0.y, p1.y, p2.y, p3.y, dt0, dt1, dt2, poids))


static func _cr(x0: float, x1: float, x2: float, x3: float, dt0: float, dt1: float, dt2: float, t: float) -> float:
	var t1 := ((x1 - x0) / dt0 - (x2 - x0) / (dt0 + dt1) + (x2 - x1) / dt1) * dt1
	var t2 := ((x2 - x1) / dt1 - (x3 - x1) / (dt1 + dt2) + (x3 - x2) / dt2) * dt1
	var c2 := -3.0 * x1 + 3.0 * x2 - 2.0 * t1 - t2
	var c3 := 2.0 * x1 - 2.0 * x2 + t1 + t2
	return x1 + t1 * t + c2 * t * t + c3 * t * t * t


## Courbe lisse passant par des points clés : `n` points par tronçon (lisser de js/44b).
static func lisser(cles: PackedVector2Array, n: int) -> PackedVector2Array:
	var out := PackedVector2Array()
	var segs := cles.size() - 1
	var total := segs * n
	for k in total + 1:
		out.append(point(cles, float(k) / total))
	return out


## Fonction y(z) lissée, à partir de points [z, y] (curveFn de js/44b : 240 échantillons triés par z).
static func fonction(pts: PackedVector2Array) -> CourbeLisse:
	var f := CourbeLisse.new()
	var ech: Array[Vector2] = []
	for k in 241:
		ech.append(point(pts, k / 240.0))
	ech.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.x < b.x)
	for e in ech:
		f._x.append(e.x)
		f._y.append(e.y)
	return f


func y(z: float) -> float:
	var nb := _x.size()
	if z <= _x[0]:
		return _y[0]
	if z >= _x[nb - 1]:
		return _y[nb - 1]
	var lo := 0
	var hi := nb - 1
	while hi - lo > 1:
		var m := (lo + hi) >> 1
		if _x[m] <= z:
			lo = m
		else:
			hi = m
	return _y[lo] + (_y[hi] - _y[lo]) * (z - _x[lo]) / maxf(1e-9, _x[hi] - _x[lo])
