class_name GeoMoteurBE
extends RefCounted
## Outils de géométrie du moteur 3D (portage de js/07b-details-moteur.js) : boîtes, cylindres, têtes de vis, colliers, durites, poulies à
## gorges, courroie qui épouse les poulies, volutes, chiffres en relief. Coordonnées absolues du moteur en millimètres (x = le long du
## vilebrequin, avant à x = 0 ; y vers le haut), rangées par pièce, par groupe mobile et par matière : un maillage par pièce et par groupe.

var pieces: Array[Dictionary] = []      ## {name, desc, genre: "" | "shell" | "inner" | "keep", pin?, lots: {groupe: {matière: {v, n}}}}
var _unites := {}


func piece(nom: String, desc: String, genre := "") -> Dictionary:
	var p := {"name": nom, "desc": desc, "genre": genre, "pin": null, "lots": {}}
	pieces.append(p)
	return p


func _lot(p: Dictionary, m: Material, g: String, centre: Vector3) -> Dictionary:
	if p.pin == null and g == "":
		p.pin = centre
	var lg: Dictionary = (p.lots as Dictionary).get_or_add(g, {})
	if not lg.has(m):
		lg[m] = {"v": PackedVector3Array(), "n": PackedVector3Array()}
	return lg[m]


## Ajoute une forme unité (sommets, normales) mise à l'échelle, tournée et placée.
func _poser(p: Dictionary, m: Material, u: Array, base: Basis, taille: Vector3, pos: Vector3, g: String) -> void:
	var l := _lot(p, m, g, pos)
	var v: PackedVector3Array = l.v   # variables obligatoires : ajouter à travers « as » modifierait une copie
	var n: PackedVector3Array = l.n
	v.append_array(Transform3D(base * Basis.from_scale(taille), pos) * (u[0] as PackedVector3Array))
	n.append_array(Transform3D(base, Vector3.ZERO) * (u[1] as PackedVector3Array))


# ═══════════ Formes unité ═══════════

func _unite(cle: String, fabrique: Callable) -> Array:
	if not _unites.has(cle):
		_unites[cle] = fabrique.call()
	return _unites[cle]


static func _triangles(l: Array) -> Array:   # [[a, b, c, na, nb, nc]…], tournés dans le sens de Godot
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	for t: Array in l:
		if ((t[1] - t[0]) as Vector3).cross(t[2] - t[0]).dot(t[3] + t[4] + t[5]) > 0.0:
			v.append_array([t[0], t[2], t[1]])
			n.append_array([t[3], t[5], t[4]])
		else:
			v.append_array([t[0], t[1], t[2]])
			n.append_array([t[3], t[4], t[5]])
	return [v, n]


static func _cube() -> Array:
	var l := []
	for axe in 3:
		for s: float in [-0.5, 0.5]:
			var no := Vector3.ZERO
			no[axe] = signf(s)
			var q := []
			for c: Vector2 in [Vector2(-0.5, -0.5), Vector2(0.5, -0.5), Vector2(0.5, 0.5), Vector2(-0.5, 0.5)]:
				var x := Vector3.ZERO
				x[axe] = s
				x[(axe + 1) % 3] = c.x
				x[(axe + 2) % 3] = c.y
				q.append(x)
			l.append([q[0], q[1], q[2], no, no, no])
			l.append([q[0], q[2], q[3], no, no, no])
	return _triangles(l)


## Cylindre d'axe Y, hauteur 1, rayon 1 en bas et `k` en haut, à `n` côtés ; `plat` : facettes nettes (vis à six pans).
static func _fut(n: int, k: float, plat: bool) -> Array:
	var l := []
	for i in n:
		var a := i * TAU / n
		var b := (i + 1) * TAU / n
		var ea := Vector3(cos(a), 0, sin(a))
		var eb := Vector3(cos(b), 0, sin(b))
		var na := ((ea + eb) * 0.5).normalized() if plat else ea
		var nb := na if plat else eb
		var b0 := ea - Vector3(0, 0.5, 0)
		var b1 := eb - Vector3(0, 0.5, 0)
		var h0 := ea * k + Vector3(0, 0.5, 0)
		var h1 := eb * k + Vector3(0, 0.5, 0)
		l.append([b0, b1, h0, na, nb, na])
		l.append([b1, h1, h0, nb, nb, na])
		l.append([h0, h1, Vector3(0, 0.5, 0), Vector3.UP, Vector3.UP, Vector3.UP])
		l.append([b0, b1, Vector3(0, -0.5, 0), Vector3.DOWN, Vector3.DOWN, Vector3.DOWN])
	return _triangles(l)


static func _boule() -> Array:
	var l := []
	var pt := func(i: int, j: int) -> Vector3: return Vector3(sin(i * PI / 10.0) * cos(j * TAU / 16.0), cos(i * PI / 10.0), sin(i * PI / 10.0) * sin(j * TAU / 16.0))
	for i in 10:
		for j in 16:
			var a: Vector3 = pt.call(i, j)
			var b: Vector3 = pt.call(i, j + 1)
			var c: Vector3 = pt.call(i + 1, j)
			var d: Vector3 = pt.call(i + 1, j + 1)
			l.append([a, b, c, a, b, c])
			l.append([b, d, c, b, d, c])
	return _triangles(l)


# ═══════════ Pièces simples ═══════════

## Repère dont l'axe Y suit `d`.
static func base_y(d: Vector3) -> Basis:
	d = d.normalized()
	var x := d.cross(Vector3.RIGHT if absf(d.y) > 0.9 else Vector3.UP).normalized()
	return Basis(x, d, x.cross(d))


## Point d'une rangée de cylindres inclinée de `b` autour du vilebrequin.
static func rang(b: float, x: float, y: float, z: float) -> Vector3:
	return Vector3(x, y * cos(b) - z * sin(b), y * sin(b) + z * cos(b))


func boite(p: Dictionary, m: Material, c: Vector3, t: Vector3, base := Basis.IDENTITY, g := "") -> void:
	_poser(p, m, _unite("cube", _cube), base, t, c, g)


## Boîte dans le repère d'une rangée.
func boite_r(p: Dictionary, m: Material, b: float, cx: float, cy: float, cz: float, sx: float, sy: float, sz: float) -> void:
	boite(p, m, rang(b, cx, cy, cz), Vector3(sx, sy, sz), Basis(Vector3.RIGHT, b))


## Cylindre ou cône de `a` (rayon r) à `b` (rayon r1).
func fut(p: Dictionary, m: Material, a: Vector3, b: Vector3, r: float, r1 := -1.0, g := "", n := 0) -> void:
	var d := b - a
	var k := 1.0 if r1 < 0.0 else r1 / r
	if n == 0:
		n = clampi(int(r * 0.7) + 8, 8, 28)
	_poser(p, m, _unite("fut%d|%.3f" % [n, k], _fut.bind(n, k, false)), base_y(d), Vector3(r, d.length(), r), (a + b) * 0.5, g)


func fut_x(p: Dictionary, m: Material, x0: float, x1: float, y: float, z: float, r: float, g := "") -> void:
	fut(p, m, Vector3(x0, y, z), Vector3(x1, y, z), r, -1.0, g)


func hexa(p: Dictionary, m: Material, c: Vector3, d: Vector3, r: float, h: float, g := "") -> void:
	_poser(p, m, _unite("hexa", _fut.bind(6, 1.0, true)), base_y(d), Vector3(r, h, r), c, g)


## Vis à tête hexagonale posée sur une face de normale `d`.
func vis(p: Dictionary, m: Material, c: Vector3, d: Vector3, r := 5.0) -> void:
	hexa(p, m, c + d.normalized() * r * 0.4, d, r, r * 0.8)


func boule(p: Dictionary, m: Material, c: Vector3, r: float) -> void:
	_poser(p, m, _unite("boule", _boule), Basis.IDENTITY, Vector3.ONE * r, c, "")


# ═══════════ Nappes : tubes, révolutions, courroies, volutes ═══════════

## Nappe de nu × nv points ; le sens des faces suit les normales données.
func _nappe(p: Dictionary, m: Material, P: PackedVector3Array, N: PackedVector3Array, nu: int, nv: int, g := "") -> void:
	var l := _lot(p, m, g, P[P.size() / 2])
	var v: PackedVector3Array = l.v
	var n: PackedVector3Array = l.n
	# sens de la nappe, mesuré sur un carreau non dégénéré
	var sens := 0.0
	for i in nu - 1:
		var a := i * nv
		sens = (P[a + nv] - P[a]).cross(P[a + 1] - P[a]).dot(N[a] + N[a + nv + 1])
		if absf(sens) > 1e-4:
			break
	for i in nu - 1:
		for j in nv - 1:
			var a := i * nv + j
			var b := a + nv
			for k: int in ([a, a + 1, b, a + 1, b + 1, b] if sens > 0.0 else [a, b, a + 1, a + 1, b, b + 1]):
				v.append(P[k])
				n.append(N[k])


## Solide de révolution autour de X : prof = [[position axiale, rayon]…], facettes nettes le long du profil.
func tour(p: Dictionary, m: Material, prof: Array, c: Vector3, n: int, g := "") -> void:
	for i in prof.size() - 1:
		var a := Vector2(prof[i][0], maxf(0.01, prof[i][1]))
		var b := Vector2(prof[i + 1][0], maxf(0.01, prof[i + 1][1]))
		if a.distance_to(b) < 0.01:
			continue
		var no := Vector2(-(b.y - a.y), b.x - a.x).normalized()   # (axial, radial), vers l'extérieur
		var P := PackedVector3Array()
		var N := PackedVector3Array()
		for k in n + 1:
			var e := Vector3(0, cos(k * TAU / n), sin(k * TAU / n))
			for q: Vector2 in [a, b]:
				P.append(c + Vector3(q.x, 0, 0) + e * q.y)
				N.append(Vector3(no.x, 0, 0) + e * no.y)
		_nappe(p, m, P, N, n + 1, 2, g)


## Anneau (collier, joint) de rayon R et de section r autour de l'axe d.
func anneau(p: Dictionary, m: Material, c: Vector3, d: Vector3, R: float, r: float, g := "") -> void:
	var b := base_y(d)
	var n := clampi(int(R) + 8, 12, 24)
	var P := PackedVector3Array()
	var N := PackedVector3Array()
	for i in n + 1:
		var e := b.x * cos(i * TAU / n) + b.z * sin(i * TAU / n)
		for j in 7:
			var no := e * cos(j * TAU / 6.0) + b.y * sin(j * TAU / 6.0)
			P.append(c + e * R + no * r)
			N.append(no)
	_nappe(p, m, P, N, n + 1, 7, g)


static func _courbe(pts: Array, ferme: bool) -> PackedVector3Array:   # Catmull-Rom de tension 0,35 (three.js)
	var r := PackedVector3Array()
	var n := pts.size()
	for i in (n if ferme else n - 1):
		var p1: Vector3 = pts[i]
		var p2: Vector3 = pts[(i + 1) % n]
		var p0: Vector3 = pts[(i - 1 + n) % n] if ferme or i > 0 else p1 * 2.0 - p2
		var p3: Vector3 = pts[(i + 2) % n] if ferme or i + 2 < n else p2 * 2.0 - p1
		var t0 := (p2 - p0) * 0.35
		var t1 := (p3 - p1) * 0.35
		for k in 8:
			var t := k / 8.0
			var t2 := t * t
			var t3 := t2 * t
			r.append(p1 * (2.0 * t3 - 3.0 * t2 + 1.0) + t0 * (t3 - 2.0 * t2 + t) + p2 * (3.0 * t2 - 2.0 * t3) + t1 * (t3 - t2))
	r.append(pts[0] if ferme else pts[n - 1])
	return r


## Durite ou tuyau qui passe par les points ; `serre` : un collier d'acier à chaque bout.
func tuyau(p: Dictionary, m: Material, pts: Array, r: float, acier: Material = null, ferme := false, g := "") -> void:
	var c := _courbe(pts, ferme)
	var nv := 7 if r < 9.0 else 11
	var P := PackedVector3Array()
	var N := PackedVector3Array()
	var x := Vector3.ZERO
	for i in c.size():
		var t := (c[mini(i + 1, c.size() - 1)] - c[maxi(i - 1, 0)]).normalized()
		if x == Vector3.ZERO:
			x = base_y(t).x
		x = (x - t * x.dot(t)).normalized()
		var y := t.cross(x)
		for j in nv:
			var no := x * cos(j * TAU / (nv - 1)) + y * sin(j * TAU / (nv - 1))
			P.append(c[i] + no * r)
			N.append(no)
	_nappe(p, m, P, N, c.size(), nv, g)
	if acier:
		for q: Array in [[pts[0], pts[1]], [pts[-1], pts[-2]]]:
			var d: Vector3 = (q[1] - q[0]).normalized()
			collier(p, acier, q[0] + d * (r * 0.9 + 8.0), d, r)


func collier(p: Dictionary, acier: Material, c: Vector3, d: Vector3, r: float) -> void:
	anneau(p, acier, c, d, r + 1.6, 1.7)
	boite(p, acier, c + base_y(d).x * (r + 3.5), Vector3.ONE * 5.0)


## Volute de turbo : spirale de section croissante autour de X, la plus grande à l'angle `ph1`.
func volute(p: Dictionary, m: Material, c: Vector3, R0: float, R1: float, r0: float, r1: float, ph1: float) -> void:
	var P := PackedVector3Array()
	var N := PackedVector3Array()
	for i in 37:
		var s := i / 36.0
		var ph := ph1 - (1.0 - s) * TAU * 0.96
		var e := Vector3(0, cos(ph), sin(ph))
		for j in 13:
			var no := e * cos(j * TAU / 12.0) + Vector3.RIGHT * sin(j * TAU / 12.0)
			P.append(c + e * (R0 + (R1 - R0) * s) + no * (r0 + (r1 - r0) * pow(s, 0.8)))
			N.append(no)
	_nappe(p, m, P, N, 37, 13)


## Couronne dentée d'axe X.
func couronne(p: Dictionary, m: Material, c: Vector3, R: float, h: float, dents: int, g := "") -> void:
	var prof := []
	for i in dents * 2 + 1:
		var e := Vector3(0, cos(i * PI / dents), sin(i * PI / dents)) * R * (1.0 if i % 2 else 0.955)
		prof.append(e)
	var l := []
	var X := Vector3(h * 0.5, 0, 0)
	for i in dents * 2:
		var a: Vector3 = prof[i]
		var b: Vector3 = prof[i + 1]
		var no := (b - a).cross(Vector3.RIGHT).normalized()
		if no.dot(a) < 0.0:
			no = -no
		l.append([a - X, b - X, a + X, no, no, no])
		l.append([b - X, b + X, a + X, no, no, no])
		for s: float in [-1.0, 1.0]:
			var ax := Vector3(s, 0, 0)
			l.append([a + X * s, b + X * s, X * s, ax, ax, ax])
	_poser(p, m, _triangles(l), Basis.IDENTITY, Vector3.ONE, c, g)


# ═══════════ Courroie ═══════════

static func _tangentes(L: Array) -> Array:
	var r := []
	for i in L.size():
		var a: Vector3 = L[i]
		var b: Vector3 = L[(i + 1) % L.size()]
		var d := maxf(0.001, Vector2(b.x - a.x, b.y - a.y).length())
		r.append(atan2(b.y - a.y, b.x - a.x) - acos(clampf((a.z - b.z) / d, -1.0, 1.0)))
	return r


## Poulies [Vector3(y, z, rayon)…] rangées autour de leur centre.
static func ranger(poulies: Array) -> Array:
	var c := Vector2.ZERO
	for q: Vector3 in poulies:
		c += Vector2(q.x, q.y) / poulies.size()
	var l := poulies.duplicate()
	l.sort_custom(func(a: Vector3, b: Vector3) -> bool: return atan2(a.y - c.y, a.x - c.x) < atan2(b.y - c.y, b.x - c.x))
	return l


## Tracé tendu autour des poulies (js/07b wrap) : points (y, z) ; les poulies qui ne touchent pas la courroie sont ignorées.
static func enrouler(poulies: Array) -> PackedVector2Array:
	var L := ranger(poulies)
	for essai in 6:
		if L.size() <= 2:
			break
		var psi := _tangentes(L)
		var pire := 0.0
		var i0 := -1
		for i in L.size():
			var d := wrapf(float(psi[i]) - float(psi[(i - 1 + L.size()) % L.size()]), -PI, PI)
			if d < pire - 1e-6:
				pire = d
				i0 = i
		if i0 < 0:
			break
		L.remove_at(i0)
	var psi := _tangentes(L)
	var pts := PackedVector2Array()
	for i in L.size():
		var s := float(psi[(i - 1 + L.size()) % L.size()])
		var e := float(psi[i])
		while e < s:
			e += TAU
		var k := maxi(2, ceili((e - s) / 0.2))
		for j in k + 1:
			var an := s + (e - s) * j / k
			pts.append(Vector2(L[i].x + L[i].z * cos(an), L[i].y + L[i].z * sin(an)))
	return pts


## Ruban fermé de largeur w et d'épaisseur t le long du tracé, dans le plan x.
func courroie(p: Dictionary, m: Material, poulies: Array, x: float, w := 20.0, t := 4.0) -> void:
	var c := enrouler(poulies)
	if c.size() < 4:
		return
	var n := c.size()
	var ex := []
	for i in n:
		var d := (c[(i + 1) % n] - c[(i - 1 + n) % n]).normalized()
		ex.append(Vector3(0, d.y, -d.x))
	p.pin = Vector3(x, c[0].x, c[0].y)
	for f: Array in [[-0.5, 0.0, 0.5, 0.0, "int"], [0.5, 1.0, -0.5, 1.0, "ext"], [0.5, 0.0, 0.5, 1.0, "+"], [-0.5, 1.0, -0.5, 0.0, "-"]]:
		var P := PackedVector3Array()
		var N := PackedVector3Array()
		for i in n + 1:
			var q := Vector3(x, c[i % n].x, c[i % n].y)
			var e: Vector3 = ex[i % n]
			var no: Vector3 = {"int": -e, "ext": e, "+": Vector3.RIGHT, "-": Vector3.LEFT}[f[4]]
			P.append(q + Vector3(w * float(f[0]), 0, 0) + e * t * float(f[1]))
			P.append(q + Vector3(w * float(f[2]), 0, 0) + e * t * float(f[3]))
			N.append(no)
			N.append(no)
		_nappe(p, m, P, N, n + 1, 2)


# ═══════════ Inscriptions ═══════════

const SEGMENTS := {"0": "abcdef", "1": "bc", "2": "abdeg", "3": "abcdg", "4": "bcfg", "5": "acdfg", "6": "acdefg", "7": "abc", "8": "abcdefg", "9": "abcdfg", "L": "def"}

## Chiffres en relief sur le dessus d'une rangée inclinée de `b` : centrés en (cx, y), hauteur h, au plus `large` mm.
func inscription(p: Dictionary, m: Material, txt: String, b: float, cx: float, y: float, h: float, large: float) -> void:
	var w := h * 0.55
	var s := h * 0.15
	var gap := h * 0.3
	var l := []   # [x, z, largeur, hauteur, angle]
	var x := 0.0
	for ch in txt:
		match ch:
			" ":
				x += w * 0.6
			".":
				l.append([x + s * 0.5, s * 0.5, s, s, 0.0])
				x += s + gap
			"V":
				var an := atan2(w * 0.5, h)
				l.append([x + w * 0.25, h * 0.5, s, Vector2(h, w * 0.5).length(), an])
				l.append([x + w * 0.75, h * 0.5, s, Vector2(h, w * 0.5).length(), -an])
				x += w + gap
			"T":
				l.append([x + w * 0.5, h - s * 0.5, w, s, 0.0])
				l.append([x + w * 0.5, h * 0.5, s, h, 0.0])
				x += w + gap
			_:
				for c: String in SEGMENTS.get(ch, ""):
					l.append({"a": [x + w * 0.5, h - s * 0.5, w, s, 0.0], "d": [x + w * 0.5, s * 0.5, w, s, 0.0], "g": [x + w * 0.5, h * 0.5, w, s, 0.0], "b": [x + w - s * 0.5, h * 0.75, s, h * 0.5, 0.0],
						"c": [x + w - s * 0.5, h * 0.25, s, h * 0.5, 0.0], "f": [x + s * 0.5, h * 0.75, s, h * 0.5, 0.0], "e": [x + s * 0.5, h * 0.25, s, h * 0.5, 0.0]}[c])
				x += w + gap
	var k := minf(1.0, large / maxf(1.0, x))
	for q: Array in l:
		boite(p, m, rang(b, cx - x * k * 0.5 + float(q[0]) * k, y + 1.0, h * k * 0.5 - float(q[1]) * k), Vector3(float(q[2]) * k, 2.0, float(q[3]) * k), Basis(Vector3.RIGHT, b) * Basis(Vector3.UP, q[4]))
