class_name Chemin
extends RefCounted
## Ligne brisée paramétrée par l'abscisse curviligne (js/45rt : path, stations, fillet, bez) : position, tangente lissée,
## point décalé à gauche ou à droite (largeur constante dans les virages), projection d'un point, sous-chemin.
## Convention de la version web : un décalage positif est à DROITE du sens de parcours (x vers l'est, z vers le sud).

var pts: PackedVector2Array
var cum: PackedFloat32Array
var longueur := 0.0


func _init(p_pts: PackedVector2Array) -> void:
	pts = p_pts
	cum = PackedFloat32Array([0.0])
	for i in range(1, pts.size()):
		cum.append(cum[i - 1] + pts[i].distance_to(pts[i - 1]))
	longueur = cum[cum.size() - 1] if pts.size() > 1 else 0.0


func _segment(s: float) -> int:
	var a := 0
	var b := pts.size() - 2
	if b < 0:
		return 0
	while a < b:
		var m := (a + b + 1) >> 1
		if cum[m] <= s:
			a = m
		else:
			b = m - 1
	return a


## Point à l'abscisse s, et direction du segment.
func a(s: float) -> Dictionary:
	s = clampf(s, 0.0, longueur)
	var i := _segment(s)
	var A := pts[i]
	var B := pts[mini(i + 1, pts.size() - 1)]
	var l := maxf(cum[mini(i + 1, cum.size() - 1)] - cum[i], 1e-6)
	var u := (s - cum[i]) / l
	return {"p": A.lerp(B, u), "t": (B - A) / l}


## Position à l'abscisse s.
func point(s: float) -> Vector2:
	return a(s).p


## Tangente lissée (bissectrice aux sommets).
func tangente(s: float) -> Vector2:
	var e := 0.6
	var d := point(minf(longueur, s + e)) - point(maxf(0.0, s - e))
	return d.normalized() if d.length() > 1e-6 else Vector2(1, 0)


## Point décalé de o mètres à droite du sens de parcours (le décalage est agrandi dans les brisures : largeur constante).
func pos(s: float, o: float) -> Vector2:
	var q := a(s)
	var t := tangente(s)
	var c := maxf(0.55, t.dot(q.t))
	var k := o / c
	return Vector2(q.p.x - t.y * k, q.p.y + t.x * k)


## Projection : {s, d (distance), o (décalage signé, > 0 à droite), p}.
func projeter(p: Vector2) -> Dictionary:
	var meilleur := {"s": 0.0, "d": INF, "o": 0.0, "p": pts[0]}
	for i in pts.size() - 1:
		var A := pts[i]
		var B := pts[i + 1]
		var l := cum[i + 1] - cum[i]
		if l < 1e-6:
			continue
		var u := (B - A) / l
		var t := clampf((p - A).dot(u), 0.0, l)
		var q := A + u * t
		var d := p.distance_to(q)
		if d < float(meilleur.d):
			meilleur = {"s": cum[i] + t, "d": d, "o": -(p.x - q.x) * u.y + (p.y - q.y) * u.x, "p": q}
	return meilleur


## Abscisses d'échantillonnage : au plus `pas` mètres entre deux, un échantillon à chaque sommet.
func stations(pas: float, s0: float = 0.0, s1: float = -1.0) -> PackedFloat32Array:
	if s1 < 0.0:
		s1 = longueur
	var o := PackedFloat32Array([s0])
	var cur := s0
	var coupes: Array[float] = []
	for c in cum:
		if c > s0 + 0.01 and c < s1 - 0.01:
			coupes.append(c)
	coupes.append(s1)
	for c in coupes:
		var n := maxi(1, ceili((c - cur) / pas))
		for k in range(1, n + 1):
			o.append(cur + (c - cur) * k / n)
		cur = c
	return o


func sous_chemin(s0: float, s1: float) -> Chemin:
	s0 = maxf(0.0, s0)
	s1 = minf(longueur, s1)
	var o := PackedVector2Array([point(s0)])
	for i in range(1, pts.size() - 1):
		if cum[i] > s0 + 0.01 and cum[i] < s1 - 0.01:
			o.append(pts[i])
	o.append(point(s1))
	return Chemin.new(o)


## Courbe de Bézier cubique en n segments.
static func bezier(p0: Vector2, p1: Vector2, p2: Vector2, p3: Vector2, n: int) -> PackedVector2Array:
	var o := PackedVector2Array()
	for i in n + 1:
		var t := float(i) / n
		var u := 1.0 - t
		o.append(p0 * u * u * u + p1 * 3.0 * u * u * t + p2 * 3.0 * u * t * t + p3 * t * t * t)
	return o


## Arrondit les angles d'une ligne brisée (rayon r) : js/45rt fillet.
static func arrondir(p: PackedVector2Array, r: float) -> PackedVector2Array:
	if p.size() < 3:
		return p
	var o := PackedVector2Array([p[0]])
	for i in range(1, p.size() - 1):
		var A := p[i - 1]
		var B := p[i]
		var C := p[i + 1]
		var l1 := A.distance_to(B)
		var l2 := C.distance_to(B)
		var u1 := (A - B) / l1
		var u2 := (C - B) / l2
		var th := acos(clampf(u1.dot(u2), -1.0, 1.0))
		if th > PI - 0.02 or th < 0.02:
			o.append(B)
			continue
		var t := minf(r / tan(th / 2.0), minf(l1 * 0.48, l2 * 0.48))
		var P0 := B + u1 * t
		var P3 := B + u2 * t
		var k := t * 0.55
		o.append_array(bezier(P0, P0 - u1 * k, P3 - u2 * k, P3, 8))
	o.append(p[p.size() - 1])
	return o


## Arc de cercle (centre, rayon, angles a0 → a1) en n segments.
static func arc(c: Vector2, r: float, a0: float, a1: float, n: int) -> PackedVector2Array:
	var o := PackedVector2Array()
	for i in n + 1:
		var t := lerpf(a0, a1, float(i) / n)
		o.append(c + Vector2(cos(t), sin(t)) * r)
	return o
