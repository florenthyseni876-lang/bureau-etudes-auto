class_name OptiquesVoiture
extends RefCounted
## Optiques et calandres en relief, posées sur la tôle : glace bombée d'un seul tenant de la face jusqu'à l'aile, cuvettes de
## projecteur, lames inclinées, cerclages. La tôle n'est pas percée : la profondeur des cuvettes vient de leurs normales.

const A := preload("res://scripts/voitures/appliques.gd")
const GLACE := 0.034      ## relief de la glace au milieu de l'optique (au-dessus de A.INTERNE, sous A.SAILLIE)


static func _q(a: float, b: float) -> Vector2:
	return Vector2(a, b)


## Peau d'une optique ou d'un panneau : quadrilatère c (coins de A.quad) aux coins arrondis, agrandi de m, dont le bord est à r0 de
## la tôle et le milieu à r1. `tour` > 0 : elle continue sur l'aile sur `tour` m ; `effile` = [haut, bas], parts de la hauteur où
## finissent ses deux bords.
static func peau(S: FormeCaisse, front: bool, c: Array, m: float, r0: float, r1: float, tour: float = 0.0, effile: Array = [0.55, 0.8], rayon: float = 0.03) -> GeoVoiture:
	var sg := signf(c[1].x)
	var q: Array = A.elargi(c, m) if m != 0.0 else c
	if tour > 0.0:
		q[1].x = c[1].x
		q[2].x = c[2].x
	var large := absf(q[1].x - q[0].x)
	var nu := clampi(ceili(large / 0.03), 8, 32)
	var na := 8 if tour > 0.0 else 0
	var nv := 8
	var devant := func(s: float, t: float) -> Vector3:
		var haut: Vector2 = (q[0] as Vector2).lerp(q[1], s)
		var bas: Vector2 = (q[3] as Vector2).lerp(q[2], s)
		var h := haut.y - bas.y
		var rc := minf(rayon, h * 0.42)
		var d := s * large if tour > 0.0 else minf(s, 1.0 - s) * large
		var creux := 0.0
		if d < rc:
			creux = (rc - sqrt(maxf(0.0, rc * rc - (rc - d) * (rc - d)))) / h
		var k := sqrt(clampf(minf(d, minf(t, 1.0 - t) * h) / 0.014, 0.0, 1.0))
		return A.point(S, front, haut.lerp(bas, lerpf(creux, 1.0 - creux, t)), lerpf(r0, r1, k))
	var yT: float = q[1].y
	var yB: float = q[2].y
	var dir := -1.0 if front else 1.0
	var z_fin := S.z_bout(front, absf(c[1].x) * 0.92, (yT + yB) / 2.0) + dir * (tour + m)
	var pose := func(a: float, t0: float) -> Vector3:
		var t := 0.5 - 0.5 * cos(PI * t0)
		var i := a * (nu + na)
		if i <= nu + 0.001:
			var s := minf(1.0, i / nu)
			return devant.call(1.0 - cos(s * PI / 2.0) if tour > 0.0 else 0.5 - 0.5 * cos(PI * s), t)
		var s := (i - nu) / na
		var coin: Vector3 = devant.call(1.0, t)
		var z := lerpf(coin.z, z_fin, s)
		var haut := lerpf(yT, lerpf(yT, yB, effile[0]), pow(s, 1.4))
		var bas := lerpf(yB, lerpf(yT, yB, effile[1]), pow(s, 1.6))
		var bord := minf((1.0 - s) * tour, minf(t, 1.0 - t) * (haut - bas))
		var y := lerpf(haut, bas, t)
		var x := S.x_flanc(z, y) + lerpf(r0, r1, sqrt(clampf(bord / 0.014, 0.0, 1.0)))
		# raccord : l'épaisseur passe de la normale du coin à celle du flanc
		return Vector3(sg * maxf(lerpf(absf(coin.x), x, smoothstep(0.0, 0.35, s)), S.x_flanc(z, y) + r0), y, z)
	return GeoVoiture.nappe(nu + na, nv, pose, Vector3(0, 0, -dir))


## Disque dont l'éclairage est celui d'une cuvette (courbe > 0) ou d'une lentille bombée (courbe < 0) ; `bombe` :
## relief de plus au centre (m).
static func cuvette(S: FormeCaisse, front: bool, cx: float, cy: float, r: float, relief: float, courbe: float, seg: int = 20, bombe: float = 0.0) -> GeoVoiture:
	var sg := signf(cx)
	var n0: Vector3 = A.normale(S, front, sg, S.dans_la_tole(front, absf(cx), cy))
	var centre: Vector3 = A.point(S, front, _q(cx, cy), relief)
	var u := Vector3.UP.cross(n0).normalized()
	var v := n0.cross(u)
	var rayons := 4
	var g := GeoVoiture.nappe(rayons, seg, func(s: float, t: float) -> Vector3:
		return centre + (u * cos(t * TAU) + v * sin(t * TAU)) * r * s + n0 * bombe * (1.0 - s * s), n0)
	for a in rayons + 1:
		for b in seg + 1:
			var t := float(b) / seg * TAU
			g.n[a * (seg + 1) + b] = (n0 - (u * cos(t) + v * sin(t)) * courbe * a / rayons).normalized()
	return g


## Projecteur lenticulaire : cuvette chromée, bague sombre, lentille.
static func projecteur(S: FormeCaisse, o: Dictionary, cx: float, cy: float, r: float) -> void:
	o.chrome.append(cuvette(S, true, cx, cy, r, 0.016, 1.3))
	o.dark.append(cuvette(S, true, cx, cy, r * 0.72, 0.019, 0.6))
	o.mirror.append(cuvette(S, true, cx, cy, r * 0.6, 0.0205, -1.1, 20, 0.004))
	o.head.append(cuvette(S, true, cx, cy, r * 0.24, 0.0255, -0.8, 12, 0.003))


## Parabole d'un phare classique : grande cuvette chromée et ampoule sous son cache.
static func parabole(S: FormeCaisse, o: Dictionary, cx: float, cy: float, r: float) -> void:
	o.dark.append(cuvette(S, true, cx, cy, r * 1.07, 0.0145, 0.0))
	o.chrome.append(cuvette(S, true, cx, cy, r, 0.0175, 1.6, 24))
	o.head.append(cuvette(S, true, cx, cy, r * 0.22, 0.02, -0.9, 12, 0.008))


## Lame inclinée de p à q : son bord haut est à r0 de la tôle, son bord bas à r1 (elle accroche la lumière).
static func lame(S: FormeCaisse, front: bool, p: Vector2, q: Vector2, e: float, r0: float, r1: float) -> GeoVoiture:
	var nu := clampi(ceili(p.distance_to(q) / 0.05), 2, 30)
	return GeoVoiture.nappe(nu, 1, func(s: float, t: float) -> Vector3:
		return A.point(S, front, p.lerp(q, s) + Vector2(0.0, e * (0.5 - t)), lerpf(r0, r1, t)), Vector3(0, 0, 1.0 if front else -1.0))


## Contour arrondi d'un quadrilatère (points et normales sortantes).
static func contour(c: Array, rayon: float) -> Array:
	var pts := PackedVector2Array()
	for k in 4:
		var p: Vector2 = c[k]
		var av: Vector2 = c[(k + 3) % 4]
		var ap: Vector2 = c[(k + 1) % 4]
		var r := minf(rayon, minf(p.distance_to(av), p.distance_to(ap)) * 0.42)
		var a := p.move_toward(av, r)
		var b := p.move_toward(ap, r)
		for j in 5:
			var t := j / 4.0
			pts.append(a.lerp(p, t).lerp(p.lerp(b, t), t))
		var fin: Vector2 = ap.move_toward(p, r)
		var n := floori(b.distance_to(fin) / 0.05)
		for j in range(1, n):
			pts.append(b.lerp(fin, float(j) / n))
	var centre := (Vector2(c[0]) + Vector2(c[1]) + Vector2(c[2]) + Vector2(c[3])) / 4.0
	var nrm := PackedVector2Array()
	for k in pts.size():
		var d := (pts[(k + 1) % pts.size()] - pts[(k + pts.size() - 1) % pts.size()]).normalized()
		var n := Vector2(d.y, -d.x)
		nrm.append(n if n.dot(pts[k] - centre) > 0.0 else -n)
	return [pts, nrm]


## Jonc bombé de largeur e autour d'un quadrilatère aux coins arrondis.
static func cerclage(S: FormeCaisse, front: bool, c: Array, e: float, rayon: float = 0.03) -> GeoVoiture:
	var k := contour(c, rayon)
	var pts: PackedVector2Array = k[0]
	var nrm: PackedVector2Array = k[1]
	var n := pts.size()
	return GeoVoiture.nappe(n, 4, func(s: float, t: float) -> Vector3:
		var j := roundi(s * n) % n
		return A.point(S, front, pts[j] + nrm[j] * e * t, 0.004 + 0.016 * sin(PI * lerpf(0.12, 0.95, t))), Vector3(0, 0, 1.0 if front else -1.0))


## Ouverture noire garnie de lames : fond arrondi à `fond` m de la tôle, lames inclinées tous les `pas` m, et mailles verticales si `nid`.
static func ouverture(S: FormeCaisse, o: Dictionary, front: bool, c: Array, pas: float, nid: bool = false, rayon: float = 0.03, fond: float = 0.003) -> void:
	o.dark.append(peau(S, front, c, 0.0, fond, fond + 0.003, 0.0, [], rayon))
	var h: float = c[0].y - c[3].y
	var n := maxi(1, roundi(h / pas) - 1)
	for k in range(1, n + 1):
		var t := float(k) / (n + 1)
		var g: Vector2 = (c[0] as Vector2).lerp(c[3], t)
		var d: Vector2 = (c[1] as Vector2).lerp(c[2], t)
		var retrait := 0.008 + maxf(0.0, rayon - minf(t, 1.0 - t) * h) * 0.6
		var u := (d - g).normalized() * retrait
		o.trim.append(lame(S, front, g + u, d - u, pas * 0.5, fond + 0.005, fond + 0.014))
	if nid:
		var m := maxi(2, roundi((c[1] as Vector2).distance_to(c[0]) / 0.04))
		for k in range(1, m):
			var a: Vector2 = (c[0] as Vector2).lerp(c[1], float(k) / m)
			var b: Vector2 = (c[3] as Vector2).lerp(c[2], float(k) / m)
			o.trim.append(A.applique(S, front, A.quad([_q(a.x - 0.003, a.y - 0.006), _q(a.x + 0.003, a.y - 0.006), _q(b.x + 0.003, b.y + 0.006), _q(b.x - 0.003, b.y + 0.006)]), 1, 2, fond + 0.01))
