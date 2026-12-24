class_name Meubles
extends RefCounted
## Meubles des intérieurs (portage de js/52a, IT) : boîtes et cylindres assemblés en un seul maillage par logement, la couleur
## et le genre de matière (bois, tissu, métal, lumière) sont dans les sommets. `t` : confort du logement, 0 studio … 4 villa.
## Le dos d'un meuble est du côté −z de son repère ; q : quart de tour (0 face vers +z, 1 vers +x, 2 vers −z, 3 vers −x).

const PEINT := 0
const BOIS := 1
const METAL_ := 2
const TISSU := 3
const LUMIERE := 4
const ENDUIT := 5
const MURS := [0xe6dcc6, 0xe8d9bc, 0xeceae4, 0xf0e6d0, 0xf2eee6]
const PLINTHES := [0x8a7a64, 0x7a6a52, 0x9a9a98, 0x6a4a30, 0x3a3a3e]
const PLAFONDS := [0xf2eee4, 0xf4f0e6, 0xf8f8f6, 0xf6f0e2, 0xfaf6ee]
const CANAPE := [0x8a7a68, 0x5a7a96, 0x4a5a6a, 0x8a4a3a, 0x2e3036]
const CUISINE := [0xd8d0c0, 0xe4dcc8, 0xf2f2ee, 0xb88a5a, 0x26282c]
const PLAN := [0xa89a8a, 0xb8a890, 0x2a2c30, 0xd8d4cc, 0xe8e4dc]
const BOISERIE := [0x9a7048, 0x8a5a34, 0xc89a62, 0x6a3e22, 0x3a2418]
const LIT := [0x7a8ab0, 0x9ab08a, 0xe0e0e0, 0xa8403a, 0x1e2a4a]
const ACCENT := [0xc86a3a, 0x3a7aa8, 0xd8b030, 0x2e7a5a, 0xb8902a]
const RIDEAUX := [0x5f7d90, 0xc2ab7e, 0x6d8a7c, 0xa4674c, 0xb8a58c]
const OR := 0xd8b030
const ARGENT := 0xc4c8d0
const BRONZE := 0xa86a38
const BLANC := 0xf4f4f0
const SOMBRE := 0x2a2c30
const METAL := 0xb4b8c0

var v := PackedVector3Array()
var n := PackedVector3Array()
var c := PackedColorArray()
var idx := PackedInt32Array()
## Repère du meuble en cours.
var ox := 0.0
var oz := 0.0
var q := 0
## Inclinaison dans le plan de la façade du meuble (livres penchés), autour de `pivot`.
var penche := 0.0
var pivot := Vector3.ZERO

const COS := [1.0, 0.0, -1.0, 0.0]
const SIN := [0.0, 1.0, 0.0, -1.0]


static func fonce(x: int) -> int:
	return (int((x >> 16 & 255) * 0.7) << 16) | (int((x >> 8 & 255) * 0.7) << 8) | int((x & 255) * 0.7)


static func clair(x: int) -> int:
	return (mini(255, int((x >> 16 & 255) * 1.25 + 10)) << 16) | (mini(255, int((x >> 8 & 255) * 1.25 + 10)) << 8) | mini(255, int((x & 255) * 1.25 + 10))


## Genre de matière d'une couleur des palettes : bois, métal ou tissu reconnus à leur teinte.
static func genre_de(x: int) -> int:
	if BOISERIE.has(x) or [0xa07a4a, 0x8a6a44, 0x4a2a1c, 0xcaa878, 0x7a4a2a, 0x7a5230, 0x6a4a2a].has(x):
		return BOIS
	if [OR, ARGENT, BRONZE, METAL, 0x6a6e74, 0xb8bcc4].has(x):
		return METAL_
	return PEINT


func repere(x: float, z: float, quart: int) -> void:
	ox = x
	oz = z
	q = quart


func _p(p: Vector3) -> Vector3:
	if penche != 0.0:
		p = pivot + (p - pivot).rotated(Vector3.BACK, penche)
	return Vector3(ox + p.x * COS[q] + p.z * SIN[q], p.y, oz - p.x * SIN[q] + p.z * COS[q])


func _d(p: Vector3) -> Vector3:
	if penche != 0.0:
		p = p.rotated(Vector3.BACK, penche)
	return Vector3(p.x * COS[q] + p.z * SIN[q], p.y, -p.x * SIN[q] + p.z * COS[q])


## Boîte de taille (l, h, p) posée à la hauteur y, centrée en (x, z) du repère courant.
func b(l: float, h: float, p: float, x: float, y: float, z: float, couleur: int, genre := -1) -> void:
	var g := genre if genre >= 0 else genre_de(couleur)
	var col := Color(float(couleur >> 16 & 255) / 255.0, float(couleur >> 8 & 255) / 255.0, float(couleur & 255) / 255.0, g * 0.1)
	var m := Vector3(x, y + h * 0.5, z)
	var t := Vector3(l, h, p) * 0.5
	for f: Array in [[Vector3.RIGHT, Vector3.BACK, Vector3.UP], [Vector3.LEFT, Vector3.FORWARD, Vector3.UP], [Vector3.UP, Vector3.RIGHT, Vector3.BACK],
			[Vector3.DOWN, Vector3.RIGHT, Vector3.FORWARD], [Vector3.BACK, Vector3.LEFT, Vector3.UP], [Vector3.FORWARD, Vector3.RIGHT, Vector3.UP]]:
		var no: Vector3 = f[0]
		var u: Vector3 = f[1]
		var w: Vector3 = f[2]
		var k := v.size()
		for s: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
			v.append(_p(m + (no + u * s.x + w * s.y) * t))
			n.append(_d(no))
			c.append(col)
		# sens horaire vu de l'extérieur (Godot)
		if u.cross(w).dot(no) > 0.0:
			idx.append_array([k, k + 2, k + 1, k, k + 3, k + 2])
		else:
			idx.append_array([k, k + 1, k + 2, k, k + 2, k + 3])


## Cylindre (ou cône si r2 = 0) vertical de rayon r, posé à la hauteur y.
func cyl(r: float, h: float, x: float, y: float, z: float, couleur: int, genre := -1, r2 := -1.0) -> void:
	var g := genre if genre >= 0 else genre_de(couleur)
	var col := Color(float(couleur >> 16 & 255) / 255.0, float(couleur >> 8 & 255) / 255.0, float(couleur & 255) / 255.0, g * 0.1)
	var haut := r if r2 < 0.0 else r2
	const N := 14
	var k := v.size()
	for i in N + 1:
		var a := TAU * i / N
		var d := Vector3(cos(a), 0, sin(a))
		v.append(_p(Vector3(x, y, z) + d * r))
		v.append(_p(Vector3(x, y + h, z) + d * haut))
		var no := _d(Vector3(d.x, (r - haut) / maxf(h, 0.001), d.z).normalized())
		n.append(no)
		n.append(no)
		c.append(col)
		c.append(col)
	for i in N:
		var a := k + i * 2
		idx.append_array([a, a + 3, a + 1, a, a + 2, a + 3])
	if haut > 0.0:
		var m := v.size()
		v.append(_p(Vector3(x, y + h, z)))
		n.append(Vector3.UP)
		c.append(col)
		for i in N + 1:
			var a := TAU * i / N
			v.append(_p(Vector3(x + cos(a) * haut, y + h, z + sin(a) * haut)))
			n.append(Vector3.UP)
			c.append(col)
		for i in N:
			idx.append_array([m, m + 1 + i, m + 2 + i])


func lum(l: float, h: float, p: float, x: float, y: float, z: float, couleur: int) -> void:
	b(l, h, p, x, y, z, couleur, LUMIERE)


## Feuille courbée : part de `a` vers `dir`, retombe de `chute` au bout, repliée le long de sa nervure ; visible des deux côtés.
func feuille(a: Vector3, dir: Vector3, long: float, large: float, chute: float, couleur: int) -> void:
	var cote := dir.cross(Vector3.UP)
	cote = Vector3.RIGHT if cote.length() < 0.05 else cote.normalized()
	const SEG := 5
	const PROFIL := [0.12, 0.72, 1.0, 0.86, 0.5, 0.02]
	var axe: Array[Vector3] = []
	for i in SEG + 1:
		var t := float(i) / SEG
		axe.append(a + dir * long * t + Vector3.DOWN * chute * long * t * t)
	for face: float in [1.0, -1.0]:
		for s: float in [-1.0, 1.0]:
			var k := v.size()
			for i in SEG + 1:
				var tg := (axe[mini(i + 1, SEG)] - axe[maxi(i - 1, 0)]).normalized()
				var haut := cote.cross(tg).normalized()
				var bord := axe[i] + (cote * s + haut * 0.28) * large * 0.5 * float(PROFIL[i])
				var no := (haut - cote * s * 0.28).normalized() * face
				var f := 0.82 + 0.26 * float(i) / SEG
				for p: Array in [[axe[i], 1.12], [bord, 0.94]]:
					v.append(_p(p[0]))
					n.append(_d(no))
					var e: float = f * float(p[1]) * (1.0 if face > 0.0 else 0.8)
					c.append(Color(minf(1.0, (couleur >> 16 & 255) / 255.0 * e), minf(1.0, (couleur >> 8 & 255) / 255.0 * e), minf(1.0, (couleur & 255) / 255.0 * e), TISSU * 0.1))
			for i in SEG:
				var o := k + i * 2
				if s * face > 0.0:
					idx.append_array([o, o + 2, o + 1, o + 1, o + 2, o + 3])
				else:
					idx.append_array([o, o + 1, o + 2, o + 1, o + 3, o + 2])


## Tige droite de a à b (prisme à quatre faces, de côté `e`).
func tige(a: Vector3, b2: Vector3, e: float, couleur: int) -> void:
	var d := (b2 - a).normalized()
	var x := d.cross(Vector3.FORWARD if absf(d.y) > 0.9 else Vector3.UP).normalized() * e * 0.5
	var z := d.cross(x)
	var col := Color((couleur >> 16 & 255) / 255.0, (couleur >> 8 & 255) / 255.0, (couleur & 255) / 255.0, PEINT)
	var coins := [x + z, x - z, -x - z, -x + z]
	for i in 4:
		var k := v.size()
		var no: Vector3 = ((coins[i] as Vector3) + coins[(i + 1) % 4]).normalized()
		for p: Vector3 in [a + coins[i], a + coins[(i + 1) % 4], b2 + coins[(i + 1) % 4], b2 + coins[i]]:
			v.append(_p(p))
			n.append(_d(no))
			c.append(col)
		if ((coins[(i + 1) % 4] as Vector3) - coins[i]).cross(d).dot(no) > 0.0:
			idx.append_array([k, k + 2, k + 1, k, k + 3, k + 2])
		else:
			idx.append_array([k, k + 1, k + 2, k, k + 2, k + 3])


## Plante verte en pot, trois espèces selon sa place : ficus, bananier d'intérieur, langue de belle-mère.
func _plante(t: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("plante%.1f|%.1f" % [ox, oz])
	var pot: int = [0x8a5a3a, 0xa8683a, 0xe0e0dc, 0x3a3a40, 0xd8d4cc][t]
	cyl(0.15, 0.33, 0, 0, 0, pot, PEINT, 0.2)
	cyl(0.215, 0.035, 0, 0.32, 0, clair(pot), PEINT)
	cyl(0.19, 0.004, 0, 0.354, 0, 0x2e2018)
	var espece := rng.randi() % 3
	if espece == 0:         # ficus : tronc fourchu, branches, petites feuilles retombantes
		tige(Vector3(0, 0.33, 0), Vector3(0.02, 0.78, 0.01), 0.04, 0x6b4f36)
		for i in 9:
			var a := TAU * i * 0.382 + 0.4
			var pied := Vector3(0.02, 0.66 + 0.03 * i, 0.01)
			var bout := pied + Vector3(cos(a) * (0.33 - 0.022 * i), 0.3 + 0.045 * i, sin(a) * (0.33 - 0.022 * i))
			tige(pied, bout, 0.014, 0x7a5c40)
			for k in 7:
				var b2 := a + rng.randf_range(-1.7, 1.7)
				var p := pied.lerp(bout, 0.42 + 0.58 * k / 6.0)
				feuille(p, Vector3(cos(b2), rng.randf_range(0.05, 0.6), sin(b2)).normalized(), rng.randf_range(0.13, 0.19), 0.062, 0.7, [0x3f7a34, 0x4d8a3c, 0x356b2e][rng.randi() % 3])
	elif espece == 1:       # bananier d'intérieur : grandes palmes arquées
		for i in 9:
			var a := TAU * i * 0.382 + rng.randf() * 0.4
			var h := 0.5 + 0.09 * i
			var pied := Vector3(cos(a) * 0.05, 0.34, sin(a) * 0.05)
			var col := pied + Vector3(cos(a) * (0.17 - 0.012 * i), h, sin(a) * (0.17 - 0.012 * i))
			tige(pied, col, 0.02, 0x6f9a48)
			feuille(col, Vector3(cos(a), 1.3 + 0.1 * i, sin(a)).normalized(), 0.48, 0.2, 0.55, [0x3d8038, 0x4f9444, 0x5aa04a][i % 3])
	else:                   # langue de belle-mère : lames dressées, liseré clair
		for i in 13:
			var a := TAU * i * 0.382
			var r := 0.13 * sqrt((i + 0.5) / 13.0)
			var h := rng.randf_range(0.5, 0.92) * (1.12 - r * 2.0)
			var d := Vector3(cos(a) * r * 1.3, 1.0, sin(a) * r * 1.3).normalized()
			feuille(Vector3(cos(a) * r, 0.33, sin(a) * r), d, h, 0.085, 0.0, 0xa9b45c)
			feuille(Vector3(cos(a) * r, 0.332, sin(a) * r) + d.cross(Vector3.UP).normalized() * 0.001, d, h * 0.985, 0.06, 0.0, [0x3e6b3c, 0x47794a, 0x355f38][i % 3])


## Bureau d'un ordinateur : barre, fenêtre avec sa liste, graphique. Centre (x, y), face vers +z en z.
func _bureau_ecran(l: float, h: float, x: float, y: float, z: float, seconde: bool) -> void:
	lum(l, h, 0.004, x, y - h * 0.5, z, 0x274a6e if not seconde else 0x2c3440)
	lum(l, h * 0.06, 0.004, x, y - h * 0.5, z + 0.001, 0x141c28)
	for i in 5:
		lum(h * 0.04, h * 0.04, 0.004, x - l * 0.46 + i * h * 0.07, y - h * 0.49, z + 0.002, [0x4aa0e0, 0xe8a030, 0x50b060, 0xd05040, 0xb0b8c0][i])
	var fx := x - l * 0.06
	lum(l * 0.72, h * 0.74, 0.004, fx, y - h * 0.34, z + 0.001, 0xdfe5ea)
	lum(l * 0.72, h * 0.08, 0.004, fx, y + h * 0.32, z + 0.002, 0xc8641e if not seconde else 0x2a7a5a)
	lum(l * 0.16, h * 0.64, 0.004, fx - l * 0.27, y - h * 0.33, z + 0.002, 0xb9c4cf)
	for i in 6:
		lum(l * 0.11, h * 0.025, 0.004, fx - l * 0.27, y + h * (0.23 - i * 0.09), z + 0.003, 0x5b6a7a)
	if seconde:
		for i in 7:
			var hh: float = h * [0.12, 0.2, 0.16, 0.28, 0.24, 0.36, 0.42][i]
			lum(l * 0.045, hh, 0.004, fx - l * 0.13 + i * l * 0.07, y - h * 0.28, z + 0.002, 0x3a86c8 if i < 6 else 0xe08a28)
	else:
		for i in 6:
			lum(l * [0.42, 0.34, 0.46, 0.3, 0.4, 0.26][i], h * 0.028, 0.004, fx + l * 0.07 - l * (0.23 - [0.21, 0.17, 0.23, 0.15, 0.2, 0.13][i]), y + h * (0.23 - i * 0.075), z + 0.002, 0x6a7682)
		lum(l * 0.2, h * 0.16, 0.004, fx + l * 0.2, y - h * 0.3, z + 0.002, 0x8fb4d2)


## Course automobile à la télévision : tribunes, piste en virage, deux voitures, bandeau du classement.
func _image_tele(l: float, h: float, y: float, z: float) -> void:
	var u := l / 100.0
	var w := h / 56.0
	var p := func(lx: float, hy: float, x: float, bas: float, plan: int, coul: int) -> void:
		lum(lx * u, hy * w, 0.002, (x - 50.0) * u, y + bas * w, z + plan * 0.0012, coul)
	for i in 5:
		p.call(100.0, 5.0, 50.0, 31.0 + i * 5.0, 0, [0xb8d4e4, 0xa4c8e0, 0x8ebcdc, 0x7ab0d6, 0x68a4d0][i])
	p.call(100.0, 34.0, 50.0, 0.0, 0, 0x4a8a3c)
	for i in 12:
		p.call(9.0, [6.0, 8.0, 7.0, 9.0][i % 4], 4.0 + i * 8.6, 33.0, 1, [0x2f6a34, 0x3a7a3c, 0x28602e][i % 3])
	p.call(34.0, 9.0, 74.0, 33.0, 2, 0x8a929a)
	p.call(36.0, 1.4, 74.0, 42.0, 3, 0xe4e8ea)
	for i in 30:
		p.call(1.6, 1.4, 59.0 + (i % 10) * 3.2, 34.5 + (i / 10) * 2.4, 3, [0xd04030, 0xe8c040, 0xe8e8e4, 0x3a70b8][(i * 7) % 4])
	for i in 9:       # la piste s'élargit vers nous
		p.call(46.0 + i * 7.0, 3.2, 46.0 + i * 1.6, 27.0 - i * 3.1, 2, 0x5a5e64 if i % 2 else 0x565a60)
		p.call(3.0, 1.6, 46.0 + i * 1.6 - (46.0 + i * 7.0) * 0.5, 27.8 - i * 3.1, 3, 0xd03a30 if i % 2 else 0xf0f0ec)
	for v2: Array in [[36.0, 9.0, 1.0, 0xd42a22], [66.0, 19.0, 0.62, 0xe8b020]]:
		var e: float = v2[2]
		p.call(25.0 * e, 5.0 * e, v2[0], v2[1], 4, v2[3])
		p.call(14.0 * e, 4.4 * e, v2[0], float(v2[1]) + 5.0 * e, 4, v2[3])
		p.call(11.5 * e, 3.2 * e, v2[0], float(v2[1]) + 5.2 * e, 5, 0x20303c)
		p.call(29.0 * e, 1.2 * e, v2[0], float(v2[1]) - 0.4 * e, 5, 0x1c1e22)
		for s: float in [-1.0, 1.0]:
			p.call(4.4 * e, 5.0 * e, float(v2[0]) + s * 10.6 * e, float(v2[1]) - 2.4 * e, 5, 0x15161a)
			p.call(4.0 * e, 1.3 * e, float(v2[0]) + s * 8.6 * e, float(v2[1]) + 2.4 * e, 5, 0xfff4d0)
	p.call(25.0, 24.0, 15.0, 27.0, 6, 0x18222e)
	p.call(25.0, 4.0, 15.0, 47.0, 7, 0xc02a22)
	for i in 5:
		p.call(2.4, 2.4, 5.5, 43.0 - i * 3.8, 7, 0xe8ecee)
		p.call([13.0, 10.0, 14.0, 9.0, 12.0][i], 1.5, 8.5 + [13.0, 10.0, 14.0, 9.0, 12.0][i] * 0.5, 43.4 - i * 3.8, 7, 0xa8b4c0)


func _rayon_de_livres(w: float, y: float, rng: RandomNumberGenerator) -> void:
	const TEINTES := [0x6e2f2a, 0x2f4258, 0x8a7348, 0x38513f, 0xcfc6b0, 0x4b3a4e, 0x7c5a3c, 0x2b2d33, 0x9a8f7c, 0x54686f, 0x86473a, 0xb9a98a]
	var x := -w / 2 + 0.05
	var fin := w / 2 - 0.05
	while x < fin - 0.05:
		var tirage := rng.randf()
		if tirage < 0.06 and x < fin - 0.3:          # pile couchée
			var hy := y
			for i in rng.randi_range(2, 4):
				var e := rng.randf_range(0.022, 0.04)
				var lg := rng.randf_range(0.19, 0.24)
				b(lg, e, 0.17, x + 0.13, hy, -0.02 + rng.randf_range(-0.01, 0.01), TEINTES[rng.randi() % 12])
				hy += e
			x += 0.28
		elif tirage < 0.10 and x < fin - 0.22:       # objet : vase, boîte ou cadre
			match rng.randi() % 3:
				0:
					cyl(0.045, 0.14, x + 0.09, y, 0, 0x6f8f96, PEINT, 0.06)
					cyl(0.028, 0.05, x + 0.09, y + 0.14, 0, 0x6f8f96, PEINT, 0.036)
				1:
					b(0.16, 0.11, 0.2, x + 0.1, y, 0, 0x9a7a52)
					b(0.05, 0.03, 0.004, x + 0.1, y + 0.05, 0.102, 0xe4dcc8)
				_:
					b(0.14, 0.18, 0.02, x + 0.09, y, 0.02, 0x3a2a1a)
					b(0.11, 0.15, 0.004, x + 0.09, y + 0.015, 0.031, 0xd8d0ba)
					b(0.07, 0.06, 0.004, x + 0.09, y + 0.05, 0.033, 0x6a8a94)
			x += 0.2
		elif tirage < 0.16:
			x += rng.randf_range(0.05, 0.14)
		else:                                        # une série : même éditeur, même hauteur, ou des livres dépareillés
			var serie := rng.randf() < 0.3
			var nb := rng.randi_range(3, 6) if serie else rng.randi_range(2, 7)
			var h0 := rng.randf_range(0.19, 0.29)
			var c0: int = TEINTES[rng.randi() % 12]
			var e0 := rng.randf_range(0.026, 0.042)
			for i in nb:
				var e := e0 if serie else rng.randf_range(0.016, 0.052)
				if x + e > fin:
					break
				var h := h0 if serie else rng.randf_range(0.17, 0.3)
				var coul: int = c0 if serie else TEINTES[rng.randi() % 12]
				var p := 0.19 if serie else rng.randf_range(0.14, 0.21)
				var zc := 0.075 - p * 0.5 + (0.0 if serie else rng.randf_range(-0.02, 0.012))
				if not serie and i == nb - 1 and rng.randf() < 0.55 and x + e + 0.07 < fin:      # le dernier s'appuie sur les autres
					penche = 0.2
					pivot = Vector3(x + e, y, 0)
					x += 0.07
				b(e, h, p, x + e * 0.5, y, zc, coul, TISSU if coul == 0x7c5a3c else PEINT)
				b(e - 0.004, h - 0.012, 0.002, x + e * 0.5, y + 0.006, zc - p * 0.5 - 0.001, 0xe8e0cc)
				if e > 0.024:        # filets et titre au dos
					var or_ := 0xc9b06a if (coul & 255) < 0x90 else 0x5a4a38
					b(e * 0.86, 0.006, 0.002, x + e * 0.5, y + h * 0.84, zc + p * 0.5 + 0.0008, or_)
					b(e * 0.86, 0.006, 0.002, x + e * 0.5, y + h * 0.14, zc + p * 0.5 + 0.0008, or_)
					b(e * 0.3, h * 0.36, 0.002, x + e * 0.5, y + h * 0.36, zc + p * 0.5 + 0.0008, or_)
				penche = 0.0
				x += e + 0.0015


func maillage() -> ArrayMesh:
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_NORMAL] = n
	a[Mesh.ARRAY_COLOR] = c
	a[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return m


# ═══════════ Catalogue ═══════════

## Emprise au sol (largeur, profondeur) d'un meuble (js/52a IT.x.s) ; Vector2.ZERO : on marche dessus.
static func taille(type: String, o: Dictionary, t: int) -> Vector2:
	var w := float(o.get("w", 0.0))
	match type:
		"bed": return Vector2((w if w > 0.0 else 1.4) + (1.1 if t >= 2 else 0.1), 2.05)
		"chest": return Vector2(0.95, 0.6)
		"desk": return Vector2(w if w > 0.0 else 1.2, 0.7)
		"kitchen": return Vector2(o.len, 0.64)
		"fridge": return Vector2(w if w > 0.0 else 0.65, 0.65)
		"island": return Vector2(o.len, 1.0)
		"table": return Vector2(w, float(o.d) + 0.9)
		"sofa": return Vector2(w, 0.95)
		"armchair": return Vector2(0.9, 0.9)
		"tvunit": return Vector2(w, 0.5)
		"ctable": return Vector2(w, o.d)
		"wardrobe": return Vector2(w, 0.6)
		"shelf": return Vector2(w, 0.4)
		"bain": return Vector2(w if w > 0.0 else 1.6, 0.75)
		"shower": return Vector2(0.95, 0.95)
		"wc": return Vector2(0.45, 0.7)
		"sink": return Vector2(0.7, 0.5)
		"plant": return Vector2(0.5, 0.5)
		"lamp": return Vector2(0.4, 0.4)
		"fire": return Vector2(w, 0.5)
		"piano": return Vector2(1.6, 1.9)
		"workbench": return Vector2(w, 0.8)
		"rack": return Vector2(w, 0.55)
		"column": return Vector2(0.7, 0.7)
		"console": return Vector2(w, 0.4)
	return Vector2.ZERO


func _chaise(x: float, z: float, sg: float, col: int, t: int) -> void:
	b(0.42, 0.05, 0.42, x, 0.45, z, col, TISSU)
	b(0.42, 0.46, 0.05, x, 0.5, z + sg * 0.19, col, TISSU)
	for a: float in [-1.0, 1.0]:
		for d: float in [-1.0, 1.0]:
			b(0.04, 0.45, 0.04, x + a * 0.18, 0, z + d * 0.18, BOISERIE[t])


func _pieds(l: float, h: float, p: float, dx: float, dz: float, col: int) -> void:
	for a: float in [-1.0, 1.0]:
		for d: float in [-1.0, 1.0]:
			b(l, h, p, a * dx, 0, d * dz, col)


## Dessine un meuble dans le repère courant.
func meuble(type: String, o: Dictionary, t: int) -> void:
	var w := float(o.get("w", 0.0))
	var bo: int = BOISERIE[t]
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("%s%s%d" % [type, w, t])
	match type:
		"bed":
			w = w if w > 0.0 else 1.4
			b(w + 0.1, 0.28, 2.0, 0, 0, 0.02, bo)
			b(w, 0.22, 1.9, 0, 0.28, 0.03, BLANC, TISSU)
			b(w + 0.04, 0.12, 1.2, 0, 0.46, 0.45, LIT[t], TISSU)
			b(w + 0.1, 0.95, 0.08, 0, 0, -1.0, bo)
			for s: float in ([-1.0, 1.0] if w > 1.5 else [0.0]):
				b(w * 0.4 if w > 1.5 else 0.55, 0.12, 0.34, s * w * 0.25, 0.5, -0.7, 0xfaf8f2, TISSU)
			if t >= 2:
				for s: float in [-1.0, 1.0]:
					b(0.42, 0.5, 0.4, s * (w / 2 + 0.38), 0, -0.78, bo)
					cyl(0.02, 0.12, s * (w / 2 + 0.38), 0.5, -0.78, SOMBRE)
					cyl(0.1, 0.16, s * (w / 2 + 0.38), 0.6, -0.78, 0xfff0c8, LUMIERE, 0.07)
			if t >= 3:
				b(w + 0.1, 0.04, 0.5, 0, 0.55, 0.85, ACCENT[t], TISSU)
		"chest":
			var col: int = [0x7a5230, 0x3a5a4a, 0x8a8e94, 0x1e1e22, 0x3a3a40][t]
			var ban: int = [0x3a3a3e, 0x2a3a30, 0x5a5e64, OR, OR][t]
			var h: float = [0.45, 0.5, 0.62, 0.6, 0.7][t]
			b(0.9, h, 0.55, 0, 0, 0, col)
			b(0.94, 0.08, 0.59, 0, h, 0, col)
			for s: float in [-0.3, 0.3]:
				b(0.06, h + 0.05, 0.6, s, 0, 0, ban)
			if t <= 1:
				b(0.12, 0.12, 0.04, 0, h * 0.55, 0.29, OR)
			else:
				b(0.18, 0.18, 0.04, 0, h * 0.45, 0.29, OR if t >= 3 else ARGENT)
				b(0.03, 0.14, 0.03, 0, h * 0.5 + 0.02, 0.33, SOMBRE)
			lum(0.06, 0.04, 0.03, 0.34, h * 0.8, 0.29, 0x40ff80)
		"desk":
			w = w if w > 0.0 else 1.2
			b(w, 0.05, 0.66, 0, 0.72, 0, 0x4a2a1c if t >= 3 else bo)
			if t >= 2:
				for s: float in [-1.0, 1.0]:
					b(0.05, 0.72, 0.62, s * (w / 2 - 0.03), 0, 0, bo)
				b(w * 0.36, 0.6, 0.5, w / 2 - w * 0.22, 0.1, 0.02, bo)
			else:
				_pieds(0.05, 0.72, 0.05, w / 2 - 0.05, 0.28, bo)
			b(0.5, 0.34, 0.04, -w * 0.18, 0.98, -0.1, 0x1a1c20)
			_bureau_ecran(0.46, 0.3, -w * 0.18, 1.15, -0.078, false)
			b(0.08, 0.26, 0.08, -w * 0.18, 0.77, -0.12, SOMBRE)
			b(0.4, 0.02, 0.14, -w * 0.18, 0.77, 0.14, 0x3a3c40)
			b(0.3, 0.015, 0.22, w * 0.2, 0.77, 0.05, 0xf6f4ea)
			b(0.04, 0.38, 0.04, w / 2 - 0.15, 0.77, -0.2, SOMBRE)
			cyl(0.13, 0.12, w / 2 - 0.15, 1.12, -0.2, 0x2e7a5a, PEINT, 0.08)
			if o.get("big", 0):
				b(0.34, 0.22, 0.04, w * 0.18, 0.98, -0.16, 0x1a1c20)
				_bureau_ecran(0.3, 0.18, w * 0.18, 1.09, -0.138, true)
			b(0.46, 0.08, 0.46, 0, 0.45, 0.9, [0x3a3a40, 0x3a5a7a, 0x2a2a2e, 0x6a3a2a, 0x1a1a1e][t], TISSU)
			b(0.44, 0.52, 0.07, 0, 0.55, 1.1, [0x3a3a40, 0x3a5a7a, 0x2a2a2e, 0x6a3a2a, 0x1a1a1e][t], TISSU)
			cyl(0.03, 0.4, 0, 0.05, 0.9, METAL)
			cyl(0.26, 0.04, 0, 0.03, 0.9, SOMBRE)
		"kitchen":
			var l := float(o.len)
			var cab: int = CUISINE[t]
			b(l, 0.86, 0.62, 0, 0, 0, cab)
			b(l + 0.02, 0.04, 0.66, 0, 0.86, 0.01, PLAN[t])
			b(l, 0.5, 0.02, 0, 0.9, -0.31, 0xe8eef0 if t >= 2 else 0xd8e0e4)
			b(0.55, 0.02, 0.42, -l / 2 + 0.65, 0.9, 0.02, METAL)
			b(0.03, 0.18, 0.03, -l / 2 + 0.65, 0.9, -0.12, METAL)
			b(0.03, 0.03, 0.14, -l / 2 + 0.65, 1.07, -0.06, METAL)
			b(0.52, 0.008, 0.46, l / 2 - 0.7, 0.9, 0.02, 0x101214)
			for i in 4:
				cyl(0.08, 0.004, l / 2 - 0.82 + (i % 2) * 0.24, 0.908, -0.09 + (i >> 1) * 0.22, 0x3a3c40)
			for k in range(1, roundi(l / 0.6)):
				b(0.012, 0.7, 0.01, -l / 2 + k * 0.6, 0.1, 0.31, 0x8a8478)
			for k in roundi(l / 0.6):
				b(0.18, 0.015, 0.02, -l / 2 + k * 0.6 + 0.3, 0.74, 0.325, METAL)
			if not o.get("noup", 0):
				var lu := minf(l * 0.5, 1.8)
				b(lu, 0.7, 0.34, l / 2 - lu / 2 - 0.05, 1.45, -0.14, cab)
				for k in range(1, roundi(lu / 0.6)):
					b(0.012, 0.66, 0.01, l / 2 - lu + k * 0.6 - 0.05, 1.47, 0.03, 0x8a8478)
				lum(lu - 0.2, 0.015, 0.04, l / 2 - lu / 2 - 0.05, 1.434, -0.1, 0xfff0d0)
			if t >= 2:
				b(0.8, 0.12, 0.5, l / 2 - 0.7, 1.75, -0.08, 0xb8bcc4)
				b(0.24, 0.7, 0.24, l / 2 - 0.7, 1.87, -0.18, 0xb8bcc4)
		"fridge":
			w = w if w > 0.0 else 0.62
			var h := 1.85 if t >= 2 else 1.7
			b(w, h, 0.62, 0, 0, 0, 0xb8bcc4 if t >= 3 else 0xe8eaec)
			b(w - 0.02, 0.012, 0.01, 0, h * 0.62, 0.31, 0x7a7e84)
			b(0.03, 0.45, 0.03, w / 2 - 0.08, h * 0.68, 0.33, METAL)
			b(0.03, 0.35, 0.03, w / 2 - 0.08, h * 0.35, 0.33, METAL)
		"island":
			var l := float(o.len)
			b(l, 0.88, 0.7, 0, 0, -0.1, CUISINE[t])
			b(l + 0.1, 0.05, 0.9, 0, 0.88, -0.05, PLAN[t])
			for i in maxi(2, roundi(l / 0.7)):
				var x := -l / 2 + 0.4 + i * 0.7
				if x < l / 2 - 0.1:
					cyl(0.17, 0.05, x, 0.6, 0.62, 0x3a2a24, TISSU)
					cyl(0.025, 0.58, x, 0.02, 0.62, METAL)
					cyl(0.16, 0.02, x, 0, 0.62, METAL)
			cyl(0.16, 0.07, 0.2, 0.93, -0.05, 0xf0ece4, PEINT, 0.2)
			for i in 3:
				cyl(0.045, 0.08, 0.13 + i * 0.07, 0.97, -0.05 + (i % 2) * 0.05, [0xd84a2a, 0xe8b030, 0x6aa83a][i])
		"table":
			var d := float(o.d)
			b(w, 0.05, d, 0, 0.74, 0, bo)
			_pieds(0.06, 0.74, 0.06, w / 2 - 0.08, d / 2 - 0.08, bo)
			cyl(0.15, 0.02, 0, 0.79, 0, 0xf0ece0)
			cyl(0.05, 0.16, 0, 0.8, 0, ACCENT[t], PEINT, 0.07)
			var per := ceili(int(o.get("n", 4)) / 2.0)
			for i in per:
				var x := 0.0 if per == 1 else -w / 2 + 0.35 + i * (w - 0.7) / maxi(1, per - 1)
				_chaise(x, -d / 2 - 0.26, -1, CANAPE[t], t)
				_chaise(x, d / 2 + 0.26, 1, CANAPE[t], t)
		"sofa":
			var col: int = CANAPE[t]
			b(w - 0.03, 0.32, 0.87, 0, 0.08, 0, col, TISSU)
			_pieds(0.06, 0.08, 0.06, w / 2 - 0.08, 0.38, SOMBRE)
			b(w - 0.03, 0.5, 0.22, 0, 0.4, -0.32, col, TISSU)
			for s: float in [-1.0, 1.0]:
				b(0.2, 0.54, 0.9, s * (w / 2 - 0.1), 0.08, 0, fonce(col), TISSU)
			var nb := maxi(2, roundi(w / 0.8))
			for i in nb:
				var x := -(w - 0.4) / 2 + (i + 0.5) * (w - 0.4) / nb
				b((w - 0.4) / nb - 0.02, 0.14, 0.62, x, 0.4, 0.1, clair(col), TISSU)
				b((w - 0.4) / nb - 0.04, 0.4, 0.12, x, 0.545, -0.145, clair(col), TISSU)      # posé devant le dossier, un peu plus haut
			b(0.36, 0.3, 0.1, -w / 2 + 0.42, 0.545, -0.03, ACCENT[t], TISSU)
			b(0.36, 0.3, 0.1, w / 2 - 0.42, 0.545, -0.03, ACCENT[(t + 2) % 5], TISSU)
		"armchair":
			var col: int = CANAPE[(t + 1) % 5]
			b(0.8, 0.3, 0.82, 0, 0.08, 0, col, TISSU)
			_pieds(0.05, 0.08, 0.05, 0.36, 0.36, SOMBRE)
			b(0.8, 0.5, 0.2, 0, 0.38, -0.31, col, TISSU)
			for s: float in [-1.0, 1.0]:
				b(0.18, 0.5, 0.85, s * 0.34, 0.08, 0, fonce(col), TISSU)
			b(0.5, 0.12, 0.55, 0, 0.38, 0.05, clair(col), TISSU)
		"tvunit":
			var tw := minf(w * 0.8, 1.6 if t >= 2 else 1.0)
			b(w, 0.44, 0.45, 0, 0.06, 0, bo)
			for k in range(1, roundi(w / 0.6)):
				b(0.012, 0.36, 0.01, -w / 2 + k * 0.6, 0.1, 0.225, 0x2a1a10)
			b(tw, tw * 0.56, 0.05, 0, 0.62, 0, 0x101216)
			_image_tele(tw - 0.04, tw * 0.56 - 0.04, 0.64, 0.026)
			b(0.3, 0.12, 0.18, 0, 0.5, 0, SOMBRE)
			if t >= 3:
				for s: float in [-1.0, 1.0]:
					b(0.2, 0.9, 0.2, s * (w / 2 + 0.1), 0, 0, 0x2a2a2e)
		"ctable":
			b(w, 0.04, o.d, 0, 0.4, 0, bo)
			_pieds(0.04, 0.4, 0.04, w / 2 - 0.05, float(o.d) / 2 - 0.05, SOMBRE)
			b(0.28, 0.02, 0.2, 0.18, 0.44, 0.05, 0x3a6aa8)
			if t >= 1:
				cyl(0.05, 0.14, -0.15, 0.44, 0, ACCENT[t], PEINT, 0.08)
		"wardrobe":
			var col: int = [0xcaa878, 0xc89a62, 0xe8e4dc, 0x7a4a2a, 0x2a2a2e][t]
			var nb := maxi(2, roundi(w / 0.55))
			b(w, 2.05, 0.58, 0, 0, 0, col)
			for k in range(1, nb):
				b(0.012, 1.9, 0.01, -w / 2 + k * w / nb, 0.08, 0.29, 0x3a2a1a)
			for k in range(0, nb - 1, 2):
				for s: float in [-0.05, 0.05]:
					b(0.02, 0.2, 0.03, -w / 2 + (k + 1) * w / nb + s, 1.0, 0.305, METAL)
		"shelf":
			b(w, 2.1, 0.04, 0, 0, -0.17, bo)
			for s: float in [-1.0, 1.0]:
				b(0.04, 2.1, 0.34, s * (w / 2 - 0.02), 0, 0, bo)
			for l in 6:
				b(w, 0.03, 0.34, 0, 0.05 + l * 0.4, 0, bo)
				if l < 5:
					_rayon_de_livres(w - 0.08, 0.08 + l * 0.4, rng)
		"bain":
			w = w if w > 0.0 else 1.6
			b(w, 0.55, 0.72, 0, 0, 0, BLANC)
			if t >= 3:
				b(w + 0.02, 0.06, 0.76, 0, 0.5, 0, 0xe0d8c8 if t >= 4 else BLANC)
			b(w - 0.16, 0.012, 0.54, 0, 0.555, 0, 0x9ccbe0)
			b(0.05, 0.2, 0.05, -w / 2 + 0.12, 0.55, -0.3, METAL)
			b(0.04, 0.04, 0.2, -w / 2 + 0.12, 0.73, -0.22, METAL)
		"shower":
			b(0.9, 0.08, 0.9, 0, 0, 0, 0xd8dce0 if t >= 2 else 0xc8d0d4)
			_pieds(0.03, 2.05, 0.03, 0.44, 0.44, METAL)
			for s: float in [-1.0, 1.0]:
				b(0.88, 0.03, 0.03, 0, 2.03, s * 0.44, METAL)
				b(0.03, 0.03, 0.88, s * 0.44, 2.03, 0, METAL)
			cyl(0.1, 0.02, -0.25, 1.95, -0.25, METAL)
			b(0.02, 1.5, 0.02, -0.4, 0.45, -0.42, METAL)
		"wc":
			b(0.3, 0.38, 0.42, 0, 0, 0.06, BLANC)
			b(0.38, 0.05, 0.46, 0, 0.38, 0.08, 0xe4e6e8)
			b(0.4, 0.42, 0.18, 0, 0.4, -0.22, BLANC)
			b(0.08, 0.02, 0.06, 0, 0.82, -0.22, METAL)
		"sink":
			b(0.65, 0.8, 0.45, 0, 0, 0, CUISINE[t])
			b(0.7, 0.05, 0.5, 0, 0.8, 0, BLANC)
			b(0.46, 0.006, 0.3, 0, 0.848, 0.03, 0xc0ccd2)
			b(0.03, 0.14, 0.03, 0, 0.85, -0.17, METAL)
			b(0.03, 0.03, 0.12, 0, 0.97, -0.11, METAL)
			b(0.6, 0.85, 0.02, 0, 1.12, -0.235, METAL)
			lum(0.5, 0.04, 0.05, 0, 2.02, -0.2, 0xfff4e0)
		"rug":
			b(w, 0.012, o.d, 0, 0.012, 0, fonce(int(o.c)), TISSU)
			b(w - 0.2, 0.015, float(o.d) - 0.2, 0, 0.012, 0, int(o.c), TISSU)
			b(w - 0.5, 0.018, float(o.d) - 0.5, 0, 0.012, 0, clair(int(o.c)), TISSU)
			b(w - 0.62, 0.02, float(o.d) - 0.62, 0, 0.012, 0, int(o.c), TISSU)
		"plant":
			_plante(t)
		"lamp":
			cyl(0.14, 0.03, 0, 0, 0, SOMBRE)
			cyl(0.015, 1.5, 0, 0.03, 0, SOMBRE)
			cyl(0.2, 0.28, 0, 1.5, 0, 0xffe8b8, LUMIERE, 0.13)
		"fire":
			var st := 0xf0ece4 if t >= 4 else 0xb8a898
			b(w, 1.3, 0.45, 0, 0, 0, st, ENDUIT)
			b(w + 0.3, 0.1, 0.55, 0, 1.3, 0, fonce(st))
			b(w * 0.55, 0.8, 0.02, 0, 0.12, 0.225, 0x120c0a)
			for i in 5:
				cyl(0.06, 0.18 + 0.1 * float((i * 3) % 4), (i - 2) * w * 0.07, 0.2, 0.24, [0xff7a20, 0xffa030, 0xff5a10][i % 3], LUMIERE, 0.0)
			b(w * 0.4, 0.08, 0.08, 0, 0.13, 0.26, 0x4a2a14, BOIS)
			b(w * 0.75, 1.55, 0.32, 0, 1.4, -0.06, st, ENDUIT)
			for s: float in [-1.0, 1.0]:
				cyl(0.05, 0.22, s * (w / 2 - 0.2), 1.4, 0.12, OR, METAL_, 0.03)
		"piano":
			b(1.5, 0.22, 1.7, 0, 0.62, 0.05, 0x0c0c10)
			b(1.45, 0.03, 1.1, 0, 0.84, -0.25, 0x14141a)
			b(1.3, 0.03, 0.2, 0, 0.78, 0.98, 0x0c0c10)
			b(1.24, 0.03, 0.15, 0, 0.81, 0.97, BLANC)
			for i in 20:
				if i % 7 != 2 and i % 7 != 6:
					b(0.022, 0.02, 0.09, -0.57 + i * 0.06, 0.84, 0.94, 0x101014)
			for p: Vector2 in [Vector2(-0.65, 0.7), Vector2(0.65, 0.7), Vector2(0, -0.6)]:
				b(0.1, 0.62, 0.1, p.x, 0, p.y, 0x0c0c10)
			b(0.6, 0.08, 0.34, 0, 0.44, 1.5, 0x2a2a2e, TISSU)
			for s: float in [-1.0, 1.0]:
				b(0.05, 0.44, 0.3, s * 0.25, 0, 1.5, 0x0c0c10)
		"workbench":
			b(w, 0.08, 0.7, 0, 0.86, 0, 0xa07a4a)
			for s: float in [-1.0, 1.0]:
				b(0.08, 0.86, 0.62, s * (w / 2 - 0.06), 0, 0, 0x6a6e74)
			b(w - 0.2, 0.05, 0.6, 0, 0.25, 0, 0x6a6e74)
			b(0.2, 0.16, 0.2, w / 2 - 0.5, 0.94, -0.1, 0x2a4a7a)
			b(w, 1.1, 0.03, 0, 1.0, -0.34, 0x8a6a44)
			for i in 9:
				var x := -w / 2 + 0.4 + i * (w - 0.8) / 8.0
				b(0.03, 0.22 + ((i * 7) % 3) * 0.08, 0.02, x, 1.5, -0.32, METAL)
				if i % 2 == 0:
					b(0.04, 0.12, 0.03, x, 1.4, -0.315, [0xc83030, 0xe8c020, 0x3a6aa8][i % 3])
			b(0.5, 0.82, 0.5, -w / 2 + 0.5, 0, 0, 0xc02020)
			for i in 4:
				b(0.4, 0.015, 0.03, -w / 2 + 0.5, 0.16 + i * 0.19, 0.26, METAL)
		"rack":
			for s: float in [-1.0, 1.0]:
				b(0.05, 2.2, 0.5, s * (w / 2 - 0.03), 0, 0, 0x3a5a8a)
			for l in 4:
				b(w, 0.04, 0.5, 0, 0.2 + l * 0.6, 0, 0x6a7a8a)
				var x := -w / 2 + 0.28
				while x < w / 2 - 0.25 and l < 3:
					b(0.38, rng.randf_range(0.26, 0.38), 0.38, x, 0.24 + l * 0.6, 0, [0xa88a5a, 0xc8a860, 0x4a6a8a, 0x8a4a3a][rng.randi() % 4])
					x += 0.5
		"column":
			var h := float(o.h)
			cyl(0.26, h - 0.4, 0, 0.2, 0, 0xf0ece4, ENDUIT, 0.23)
			b(0.7, 0.2, 0.7, 0, 0, 0, 0xd8d2c0, ENDUIT)
			b(0.7, 0.2, 0.7, 0, h - 0.2, 0, 0xd8d2c0, ENDUIT)
		"console":
			b(w, 0.06, 0.36, 0, 0.78, 0, bo)
			for s: float in [-1.0, 1.0]:
				b(0.05, 0.78, 0.3, s * (w / 2 - 0.04), 0, 0, bo)
			cyl(0.06, 0.28, -0.3, 0.84, 0, 0x8ab0c8, PEINT, 0.1)
			b(0.9, 0.6, 0.02, 0, 1.2, -0.17, METAL)
