class_name CorpsBus
extends RefCounted
## Autobus de ville, 12 m, plancher bas : dessin inventé, sans marque. Trois finesses : près, on voit l'intérieur par les fenêtres (sièges, barres,
## voyageurs, éclairé la nuit) ; au-delà, des vitres qui luisent. Mêmes rôles que CarrosseriesVille, plus INTERIEUR et VITRE_ALLUMEE
## (voiture_ville.gdshader). Avant vers +z, côté des portes (droit) vers −x. Roues à part (CorpsLourds.roue).

const L := 12.0
const W := 2.55
const H := 3.05
const AV := 3.3                  ## essieu avant, essieu arrière (z)
const AR := -2.7
const INTERIEUR := 0.64
const VITRE_ALLUMEE := 0.69
const BAS := 0.3
const APPUI := 1.12              ## bas et haut des fenêtres
const LINTEAU := 2.38
const COIN := 0.24
## Portes sur le flanc droit : [z du milieu, largeur].
const PORTES := [[4.75, 1.1], [0.15, 1.3], [-4.35, 1.2]]
## Celles qui s'ouvrent aux arrêts : l'avant et le milieu. Leurs vantaux pivotent vers l'intérieur, chacun sur son montant ; le mouvement est fait par
## voiture_ville.gdshader (`VANTAIL`, `VANTAIL_VITRE` : mêmes places et largeurs qu'ici), sans objet ni appel de rendu de plus.
const OUVRANTES := 2
const VANTAIL := 0.8
const VANTAIL_VITRE := 0.86
const JEU := 0.01                ## entre les deux vantaux
const PEINTURE := Color(1, 1, 1, 1)
const CREME := Color(0.72, 0.7, 0.62, 0.0)
const NOIR := Color(0.012, 0.013, 0.015, 0.0)
const GRIS := Color(0.05, 0.052, 0.056, 0.0)
const ALU := Color(0.4, 0.41, 0.43, 0.0)
const LAMPE := Color(0.9, 0.85, 0.65, 0.19)
const FEU := Color(0.45, 0.01, 0.01, 0.44)
const ORANGE := Color(0.6, 0.2, 0.01, 0.0)


static func essieux() -> Array:
	return [[AV, 1.06, 0.48], [AR, 1.07, 0.48], [AR, 0.77, 0.48]]


static func halos() -> Array:
	return [Vector3(0.95, 0.72, L * 0.5), Vector3(1.08, 1.0, -L * 0.5)]


static func boites_ombre() -> Array:
	return [AABB(Vector3(-1.2, 0.35, -5.9), Vector3(2.4, 2.6, 11.8))]


static func construire(finesse: String) -> Array:
	var g := GeoVoiture.new()
	var fin := finesse == "pres"
	var leger := finesse == "leger"
	_flanc(g, 1.0, fin, leger)
	_flanc(g, -1.0, fin, leger)
	_toit(g, fin, leger)
	_avant(g, fin, leger)
	_arriere(g, fin, leger)
	if fin:
		_dedans(g)
	return g.vers_tableaux()


static func _inte(c: Color) -> Color:
	return Color(c.r, c.g, c.b, INTERIEUR)


## Rectangle d'un flanc (sg : côté), de z0 à z1 et de y0 à y1, à `d` de la tôle ; `dos` : aussi vu de l'intérieur.
static func _plan(g: GeoVoiture, sg: float, z0: float, z1: float, y0: float, y1: float, d: float, c: Color, dos := false) -> void:
	if z1 - z0 < 0.01 or y1 - y0 < 0.01:
		return
	var pose := func(u: float, v: float) -> Vector3: return Vector3(sg * (W * 0.5 + d), lerpf(y0, y1, v), lerpf(z0, z1, u))
	g.ajouter(GeoVoiture.nappe(1, 1, pose, Vector3(sg, 0, 0)).colorer(c))
	if dos:
		g.ajouter(GeoVoiture.nappe(1, 1, func(u: float, v: float) -> Vector3: return pose.call(u, v) - Vector3(sg * 0.05, 0, 0), Vector3(-sg, 0, 0)).colorer(_inte(Color(0.35, 0.36, 0.37))))


## Ouvertures d'un flanc, de l'avant vers l'arrière : [z haut, z bas, porte ?].
static func _baies(sg: float) -> Array:
	if sg > 0.0:
		return [[5.45, 4.2, false], [4.08, 2.55, false], [2.43, 0.9, false], [0.78, -0.75, false], [-0.87, -2.4, false], [-2.52, -4.05, false], [-4.17, -5.5, false]]
	var l := []
	for p: Array in PORTES:
		l.append([p[0] + p[1] * 0.5, p[0] - p[1] * 0.5, true])
	l.append_array([[4.08, 2.55, false], [2.43, 0.92, false], [-0.62, -2.1, false], [-2.22, -3.63, false], [-5.07, -5.6, false]])
	l.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	return l


static func _flanc(g: GeoVoiture, sg: float, fin: bool, leger: bool) -> void:
	var zb := L * 0.5 - COIN
	var baies := _baies(sg)
	# bas de caisse, interrompu aux portes et aux passages de roue
	var coupes: Array = []           # [z bas, z haut, hauteur libre]
	for z: float in [AV, AR]:
		coupes.append([z - 0.62, z + 0.62, 1.02])
	for b: Array in baies:
		if b[2]:
			coupes.append([b[1], b[0], 9.0])
	coupes.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var z := -zb
	for c: Array in coupes + [[zb, zb, 9.0]]:
		_plan(g, sg, z, c[0], BAS, 0.62, 0.0, PEINTURE, fin)
		_plan(g, sg, z, c[0], 0.62, APPUI, 0.0, CREME, fin)
		if c[2] < 2.0:
			_plan(g, sg, c[0], c[1], c[2], APPUI, 0.0, CREME, fin)
			_passage(g, sg, (c[0] + c[1]) * 0.5, fin, leger)
		z = c[1]
	# bandeau haut, montants
	_plan(g, sg, -zb, zb, LINTEAU, H - 0.22, 0.0, PEINTURE, fin)
	z = zb
	for b: Array in baies:
		_plan(g, sg, b[0], z, APPUI, LINTEAU, 0.0, NOIR, fin)
		if not fin and b[2] and _ouvrante(b):
			_vestibule(g, sg, b)
			for v: Array in _vantaux(b):
				_plan(g, sg, v[0], v[1], 0.34, LINTEAU, -0.008, Color(0.03, 0.05, 0.07, VANTAIL_VITRE), true)
		elif not fin:
			_plan(g, sg, b[1] - 0.03, b[0] + 0.03, 0.34 if b[2] else APPUI - 0.03, LINTEAU + 0.03, -0.008, Color(0.03, 0.05, 0.07, VITRE_ALLUMEE))
		z = b[1]
	_plan(g, sg, -zb, z, APPUI, LINTEAU, 0.0, NOIR, fin)
	if leger:
		return
	# filet de couleur sous les fenêtres, joint de caisse, trappes
	z = zb
	for b: Array in baies + [[-zb, -zb, true]]:
		if b[2]:      # le filet s'arrête aux portes
			_plan(g, sg, b[0], z, APPUI - 0.07, APPUI - 0.02, 0.006, PEINTURE)
			z = b[1]
	for b: Array in baies:
		if b[2]:
			_porte(g, sg, b, fin)
		elif fin:      # vantail haut de la fenêtre
			_plan(g, sg, b[1], b[0], LINTEAU - 0.42, LINTEAU - 0.39, -0.005, NOIR)
	if not fin:
		return
	for zt: float in [1.9, -0.9 if sg > 0.0 else -1.3, -5.2]:
		for q: Array in [[zt - 0.4, zt - 0.39, 0.34, 0.6], [zt + 0.39, zt + 0.4, 0.34, 0.6], [zt - 0.4, zt + 0.4, 0.595, 0.605]]:
			_plan(g, sg, q[0], q[1], q[2], q[3], 0.004, NOIR)
	for zt: float in [4.0, 0.9, -1.5, -5.4]:      # feux de gabarit
		if not (sg < 0.0 and PORTES.any(func(p: Array) -> bool: return absf(zt - p[0]) < p[1] * 0.5 + 0.1)):
			g.ajouter(GeoVoiture.bxg(0.02, 0.04, 0.09, Vector3(sg * (W * 0.5 + 0.008), 0.66, zt)).colorer(ORANGE))


static func _passage(g: GeoVoiture, sg: float, z: float, fin: bool, leger: bool) -> void:
	var n := 14 if fin else 8
	# de bas en haut puis de haut en bas : montant droit, arc, montant droit ; `dehors` : le bord du rectangle découpé, en regard
	var tour := func(u: float, r: float) -> Vector2:
		var k := lerpf(-0.125, 1.125, u)
		if k <= 0.0 or k >= 1.0:
			return Vector2(r if k <= 0.0 else -r, 0.48 - 0.18 * (-k if k <= 0.0 else k - 1.0) / 0.125)
		return Vector2(r * cos(PI * k), minf(1.02, 0.48 + r * sin(PI * k)))
	var dehors := func(q: Vector2) -> Vector2:
		var c := absf(q.x) / 0.58
		if absf(c - 0.7) < 0.13:      # un sommet exactement dans le coin
			return Vector2(signf(q.x) * 0.62, 1.02)
		if c < 0.7:
			return Vector2(signf(q.x) * 0.62 * c / 0.7, 1.02)
		return Vector2(signf(q.x) * 0.62, lerpf(1.02, 0.48, (c - 0.7) / 0.3) if q.y > 0.48 else q.y)
	g.ajouter(GeoVoiture.nappe(n, 1, func(u: float, v: float) -> Vector3:
		var q: Vector2 = tour.call(u, 0.6)
		return Vector3(sg * lerpf(0.6, W * 0.5, v), q.y, z + q.x), Vector3.DOWN).colorer(NOIR))
	# tôle entre l'arc et le rectangle découpé
	g.ajouter(GeoVoiture.nappe(n, 1, func(u: float, v: float) -> Vector3:
		var a: Vector2 = tour.call(u, 0.58)
		var q := a.lerp(dehors.call(a), v)
		return Vector3(sg * W * 0.5, q.y, z + q.x), Vector3(sg, 0, 0)).colorer(CREME))
	if not leger:
		g.ajouter(GeoVoiture.nappe(n, 1, func(u: float, v: float) -> Vector3:
			var q: Vector2 = tour.call(u, 0.57 + 0.05 * v)
			return Vector3(sg * (W * 0.5 + 0.012), q.y, z + q.x), Vector3(sg, 0, 0)).colorer(GRIS))


static func _ouvrante(b: Array) -> bool:
	return PORTES.find_custom(func(p: Array) -> bool: return absf(p[0] - (b[0] + b[1]) * 0.5) < 0.1) < OUVRANTES


## Étendue (z bas, z haut) des deux vantaux d'une porte.
static func _vantaux(b: Array) -> Array:
	var m: float = (b[0] + b[1]) * 0.5
	return [[m + JEU, b[0]], [b[1], m - JEU]]


## De loin, l'intérieur n'existe pas : derrière une porte qui s'ouvre, un renfoncement éclairé la nuit (plus haut que la porte : d'en bas, on n'en voit pas le bord).
static func _vestibule(g: GeoVoiture, sg: float, b: Array) -> void:
	var xo := sg * (W * 0.5 - 0.02)
	var xi := sg * (W * 0.5 - 0.72)
	var c := _inte(Color(0.16, 0.165, 0.17))
	g.ajouter(GeoVoiture.nappe(1, 1, func(u: float, v: float) -> Vector3: return Vector3(xi, lerpf(0.36, LINTEAU + 0.35, v), lerpf(b[1], b[0], u)), Vector3(sg, 0, 0)).colorer(c))
	for q: Array in [[b[0], -1.0], [b[1], 1.0]]:
		g.ajouter(GeoVoiture.nappe(1, 1, func(u: float, v: float) -> Vector3: return Vector3(lerpf(xi, xo, u), lerpf(0.36, LINTEAU + 0.35, v), q[0]), Vector3(0, 0, q[1])).colorer(c))
	g.ajouter(GeoVoiture.nappe(1, 1, func(u: float, v: float) -> Vector3: return Vector3(lerpf(xi, xo, u), 0.36, lerpf(b[1], b[0], v)), Vector3.UP).colorer(c))


## Porte à deux vantaux : cadre noir, grandes vitres, bas plein.
static func _porte(g: GeoVoiture, sg: float, b: Array, fin: bool) -> void:
	if _ouvrante(b):
		var noir := Color(NOIR, VANTAIL)
		for v: Array in _vantaux(b):
			for z: float in [v[0], v[1] - 0.05]:
				_plan(g, sg, z, z + 0.05, 0.4, LINTEAU, 0.0, noir, fin)
			for y: Vector2 in [Vector2(0.4, 0.72), Vector2(LINTEAU - 0.08, LINTEAU)]:
				_plan(g, sg, v[0] + 0.05, v[1] - 0.05, y.x, y.y, 0.0, noir, fin)
			if fin:      # barre d'appui, du côté du passage
				var z: float = v[0] + 0.09 if v[0] > (b[0] + b[1]) * 0.5 else v[1] - 0.09
				g.ajouter(GeoVoiture.cyg(0.014, 0.014, 0.9, 5, Vector3(sg * (W * 0.5 - 0.09), 1.25, z)).colorer(Color(0.65, 0.42, 0.03, VANTAIL)))
		return
	var m: float = (b[0] + b[1]) * 0.5
	for z: float in [b[0] - 0.03, m, b[1] + 0.03]:
		_plan(g, sg, z - 0.03, z + 0.03, 0.34, LINTEAU, -0.004, NOIR, fin)
	for y: float in [0.34, LINTEAU - 0.07]:
		_plan(g, sg, b[1], b[0], y, y + 0.09, -0.004, NOIR, fin)


static func _toit(g: GeoVoiture, fin: bool, leger: bool) -> void:
	var zb := L * 0.5 - COIN * 0.5
	var nb := 4 if fin else (2 if not leger else 1)
	for sg: float in [-1.0, 1.0]:
		g.ajouter(GeoVoiture.nappe(1, nb, func(u: float, v: float) -> Vector3:
			var a := v * PI * 0.5
			return Vector3(sg * (W * 0.5 - 0.22 + 0.22 * cos(a)), H - 0.22 + 0.2 * sin(a), lerpf(-zb, zb, u)), Vector3(sg, 1, 0)).colorer(PEINTURE))
	g.ajouter(GeoVoiture.nappe(1, 2, func(u: float, v: float) -> Vector3:
		var x := 2.0 * v - 1.0
		return Vector3(x * (W * 0.5 - 0.22), H - 0.02 + 0.02 * (1.0 - x * x), lerpf(-zb, zb, u)), Vector3.UP).colorer(CREME))
	# climatisation et trappes
	g.ajouter(GeoVoiture.bxg(1.7, 0.2, 2.3, Vector3(0, H + 0.08, 1.2)).colorer(CREME))
	if not leger:
		g.ajouter(GeoVoiture.bxg(1.5, 0.16, 1.5, Vector3(0, H + 0.06, -3.6)).colorer(CREME))
		for z: float in [3.6, -1.6]:
			g.ajouter(GeoVoiture.bxg(0.7, 0.05, 0.7, Vector3(0, H + 0.02, z)).colorer(GRIS))
	g.ajouter(GeoVoiture.bxg(1.1, 0.06, L - 0.5, Vector3(0, BAS + 0.02, 0)).colorer(NOIR))


## Point d'un bout (sz : +1 avant, −1 arrière) ; s : écart au milieu le long du tour ; d : écart vers l'extérieur.
static func _bout(sz: float, s: float, y: float, d: float) -> Vector3:
	var a := absf(s)
	var plat := W * 0.5 - COIN
	var p := Vector2(a, 0.0)
	var n := Vector2(0, 1)
	if a > plat:
		var t := minf(PI * 0.5, (a - plat) / COIN)
		n = Vector2(sin(t), cos(t))
		p = Vector2(plat, -COIN) + n * COIN
	p += n * d
	var fuite := maxf(0.0, y - APPUI) * (0.07 if sz > 0.0 else 0.03)
	var bombe := 0.06 * minf(1.0, pow(p.x / (W * 0.5), 2.0))
	return Vector3(p.x * signf(s), y, sz * (L * 0.5 + p.y - (bombe + fuite) * smoothstep(-COIN, 0.0, p.y)))


static func _piece(g: GeoVoiture, sz: float, s0: float, s1: float, y0: float, y1: float, d: float, c: Color, n: int) -> void:
	g.ajouter(GeoVoiture.nappe(n, 1, func(u: float, v: float) -> Vector3: return _bout(sz, lerpf(s0, s1, u), lerpf(y0, y1, v), d),
		Vector3(signf(s0 + s1) * 0.4 if absf(s0 + s1) > 0.01 else 0.0, 0, sz)).colorer(c))


static func _face(g: GeoVoiture, sz: float, y0: float, y1: float, d: float, c: Color, fin: bool, leger: bool) -> void:
	var plat := W * 0.5 - COIN
	var bord := plat + COIN * PI * 0.5
	_piece(g, sz, -plat, plat, y0, y1, d, c, 4 if fin else 2)
	for sg: float in [-1.0, 1.0]:
		_piece(g, sz, sg * plat, sg * bord, y0, y1, d, c, 5 if fin else (3 if not leger else 2))


static func _avant(g: GeoVoiture, fin: bool, leger: bool) -> void:
	_face(g, 1.0, BAS, 0.62, 0.0, PEINTURE, fin, leger)
	_face(g, 1.0, 0.62, 0.98, 0.0, CREME, fin, leger)
	_face(g, 1.0, LINTEAU + 0.02, H - 0.03, 0.0, PEINTURE, fin, leger)
	var plat := W * 0.5 - COIN
	# pare-brise qui tourne sur les coins ; près, il est ouvert sur l'intérieur
	if fin:
		for sg: float in [-1.0, 1.0]:
			_piece(g, 1.0, sg * (plat + COIN * 1.1), sg * (plat + COIN * PI * 0.5), 0.98, LINTEAU + 0.02, 0.0, NOIR, 2)
		_piece(g, 1.0, -plat - 0.2, plat + 0.2, 0.96, 1.04, 0.01, NOIR, 8)
		_piece(g, 1.0, -plat - 0.2, plat + 0.2, LINTEAU - 0.05, LINTEAU + 0.04, 0.01, NOIR, 8)
	else:
		_face(g, 1.0, 0.98, LINTEAU + 0.02, -0.002, Color(0.025, 0.045, 0.065, 0.75), fin, leger)
	# girouette : bandeau noir, le texte est posé par BusVille
	_piece(g, 1.0, -0.95, 0.95, 2.47, 2.79, 0.014, NOIR, 4 if fin else 2)
	# optiques : bloc incliné qui remonte vers le flanc
	for sg: float in [-1.0, 1.0]:
		g.ajouter(GeoVoiture.nappe(5 if fin else 2, 1, func(u: float, v: float) -> Vector3:
			return _bout(1.0, sg * lerpf(0.68, 1.27, u), lerpf(0.64, 0.8 + 0.1 * u, v), 0.014 if fin else 0.03), Vector3(sg * 0.4, 0, 1)).colorer(Color(NOIR, CarrosseriesVille.BLOC_AVANT)))
		if fin:
			for s: float in [0.8, 0.98]:
				var c := _bout(1.0, sg * s, 0.72, 0.02)
				g.ajouter(GeoVoiture.cyz(0.058, 0.02, 12, c).colorer(ALU))
				g.ajouter(GeoVoiture.cyz(0.042, 0.03, 10, c).colorer(LAMPE))
			g.ajouter(GeoVoiture.cyz(0.035, 0.03, 8, _bout(1.0, sg * 1.13, 0.75, 0.02)).colorer(ORANGE))
		else:
			_piece(g, 1.0, sg * 0.76, sg * 1.02, 0.67, 0.77, 0.045, LAMPE, 1)
	_piece(g, 1.0, -0.26, 0.26, 0.42, 0.53, 0.02, Color(0.8, 0.8, 0.76, 0.0), 1)
	if leger:
		for sg: float in [-1.0, 1.0]:
			g.ajouter(GeoVoiture.bxg(0.16, 0.42, 0.1, Vector3(sg * (W * 0.5 + 0.16), 2.05, L * 0.5 + 0.05)).colorer(GRIS))
		return
	_piece(g, 1.0, -0.6, 0.6, 0.34, 0.4, 0.012, NOIR, 3)
	_piece(g, 1.0, -plat - 0.3, plat + 0.3, 0.6, 0.63, 0.008, NOIR, 8 if fin else 4)
	for sg: float in [-1.0, 1.0]:      # rétroviseurs tombants
		g.ajouter(GeoVoiture.tube(PackedVector3Array([Vector3(sg * 1.05, 2.62, L * 0.5 - 0.1), Vector3(sg * 1.3, 2.6, L * 0.5 + 0.16), Vector3(sg * 1.42, 2.3, L * 0.5 + 0.18)]), 0.025, 5 if fin else 3).colorer(GRIS))
		g.ajouter(GeoVoiture.ellipsoide(0.11, 0.24, 0.07, Vector3(sg * 1.42, 2.1, L * 0.5 + 0.16), 0.0, 8 if fin else 5).colorer(GRIS))
	if fin:
		for x: float in [-0.7, 0.25]:
			var p := PackedVector3Array()
			for k in 4:
				p.append(_bout(1.0, x + 0.17 * k, 1.06 + 0.03 * k, 0.03))
			g.ajouter(GeoVoiture.tube(p, 0.012, 4).colorer(NOIR))


static func _arriere(g: GeoVoiture, fin: bool, leger: bool) -> void:
	_face(g, -1.0, BAS, 0.62, 0.0, PEINTURE, fin, leger)
	_face(g, -1.0, 0.62, 1.55, 0.0, CREME, fin, leger)
	_face(g, -1.0, 1.55, H - 0.03, 0.0, PEINTURE, fin, leger)
	_piece(g, -1.0, -0.95, 0.95, 1.66, 2.34, 0.012 if fin else 0.03, Color(0.03, 0.05, 0.07, VITRE_ALLUMEE), 4 if fin else 2)
	_piece(g, -1.0, -0.4, 0.4, 2.47, 2.73, 0.014 if fin else 0.03, NOIR, 2)
	for sg: float in [-1.0, 1.0]:
		_piece(g, -1.0, sg * 0.98, sg * 1.2, 0.72, 1.3, 0.014 if fin else 0.03, Color(NOIR, CarrosseriesVille.BLOC_ARRIERE), 2)
		if fin:
			for y: float in [0.82, 1.0]:
				g.ajouter(GeoVoiture.cyz(0.06, 0.03, 12, _bout(-1.0, sg * 1.08, y, 0.02)).colorer(FEU))
			g.ajouter(GeoVoiture.cyz(0.06, 0.03, 12, _bout(-1.0, sg * 1.08, 1.19, 0.02)).colorer(ORANGE))
		else:
			_piece(g, -1.0, sg * 1.02, sg * 1.16, 0.78, 1.06, 0.045, FEU, 1)
	_piece(g, -1.0, -0.26, 0.26, 0.44, 0.55, 0.02, Color(0.8, 0.8, 0.76, 0.0), 1)
	if leger:
		return
	# grille du moteur
	_piece(g, -1.0, -0.8, 0.8, 0.72, 1.3, 0.008, GRIS, 3)
	for k in (6 if fin else 3):
		var y := lerpf(0.78, 1.24, k / (5.0 if fin else 2.0))
		_piece(g, -1.0, -0.76, 0.76, y - 0.015, y + 0.015, 0.02, NOIR, 3)


## Intérieur : plancher, plafond, rangées de sièges, barres, conducteur et voyageurs.
static func _dedans(g: GeoVoiture) -> void:
	var z1 := L * 0.5 - 0.35
	var bois := _inte(Color(0.12, 0.125, 0.13))
	for q: Array in [[1.14, -5.75, 5.75], [W - 0.12, -5.75, AR - 0.63], [W - 0.12, AR + 0.63, AV - 0.63], [W - 0.12, AV + 0.63, 5.75]]:      # les roues passent à côté
		g.ajouter(GeoVoiture.bxg(q[0], 0.04, q[2] - q[1], Vector3(0, 0.37, (q[1] + q[2]) * 0.5)).colorer(bois))
	g.ajouter(GeoVoiture.nappe(1, 1, func(u: float, v: float) -> Vector3:
		return Vector3(lerpf(-1.2, 1.2, v), LINTEAU + 0.14, lerpf(-z1, z1, u)), Vector3.DOWN).colorer(_inte(Color(0.5, 0.49, 0.46))))
	for x: float in [-0.35, 0.35]:      # rampes lumineuses
		g.ajouter(GeoVoiture.bxg(0.1, 0.02, L - 1.6, Vector3(x, LINTEAU + 0.12, -0.1)).colorer(_inte(Color(1.0, 0.97, 0.88))))
	for sg: float in [-1.0, 1.0]:       # coffres de roue : une joue et un dessus
		for z: float in [AV, AR]:
			g.ajouter(GeoVoiture.bxg(0.03, 0.7, 1.26, Vector3(sg * 0.56, 0.73, z)).colorer(bois))
			g.ajouter(GeoVoiture.bxg(0.68, 0.03, 1.26, Vector3(sg * 0.9, 1.07, z)).colorer(bois))
	var tissu := [_inte(Color(0.05, 0.12, 0.3)), _inte(Color(0.35, 0.05, 0.05))]
	var hauts := [Color(0.5, 0.08, 0.07), Color(0.06, 0.15, 0.4), Color(0.5, 0.45, 0.35), Color(0.05, 0.3, 0.16), Color(0.5, 0.35, 0.05), Color(0.1, 0.1, 0.12)]
	var peaux := [Color(0.75, 0.5, 0.35), Color(0.42, 0.22, 0.13), Color(0.6, 0.36, 0.22), Color(0.16, 0.08, 0.05)]
	var k := 0
	for sg: float in [1.0, -1.0]:
		for z: float in ([2.1, 1.25, 0.4, -0.45, -1.3, -3.9, -4.75] if sg > 0.0 else [2.1, 1.3, -1.2, -3.4]):
			var y := 0.62 if absf(z - AR) > 1.3 else 0.9
			for x: float in [0.98, 0.55]:
				var s := Vector3(sg * x, y, z)
				g.ajouter(GeoVoiture.bxg(0.4, 0.08, 0.42, s + Vector3(0, 0.18, 0)).colorer(tissu[0]))
				g.ajouter(GeoVoiture.bxg(0.4, 0.62, 0.07, s + Vector3(0, 0.52, -0.22), Vector3(-0.14, 0, 0)).colorer(tissu[0]))
				k += 1
				if k % 3 == 1:
					_voyageur(g, s + Vector3(0, 0.22, 0), hauts[k % hauts.size()], peaux[(k / 3) % peaux.size()], false)
	# debout près des portes, conducteur à gauche
	_voyageur(g, Vector3(-0.2, 0.39, 0.6), hauts[1], peaux[2], true)
	_voyageur(g, Vector3(0.1, 0.39, -3.6), hauts[3], peaux[1], true)
	g.ajouter(GeoVoiture.bxg(0.5, 0.6, 0.1, Vector3(0.7, 1.2, 4.35)).colorer(tissu[0]))
	_voyageur(g, Vector3(0.7, 0.8, 4.65), Color(0.08, 0.12, 0.25), peaux[0], false)
	g.ajouter(GeoVoiture.bxg(0.9, 0.35, 0.3, Vector3(0.7, 0.95, 5.45)).colorer(_inte(Color(0.04, 0.04, 0.045))))
	g.ajouter(GeoVoiture.cyg(0.22, 0.22, 0.03, 12, Vector3(0.7, 1.2, 5.2), Vector3(0.5, 0, 0)).colorer(_inte(Color(0.02, 0.02, 0.02))))
	g.ajouter(GeoVoiture.bxg(0.05, 1.5, 0.9, Vector3(0.15, 1.15, 4.6)).colorer(_inte(Color(0.16, 0.17, 0.18))))
	var barre := _inte(Color(0.65, 0.42, 0.03))
	for q: Vector2 in [Vector2(-0.4, 4.0), Vector2(0.35, 2.9), Vector2(-0.35, 0.95), Vector2(-0.35, -0.7), Vector2(0.3, 0.1), Vector2(-0.35, -3.4)]:
		g.ajouter(GeoVoiture.cyg(0.018, 0.018, LINTEAU - 0.26, 6, Vector3(q.x, 1.44, q.y)).colorer(barre))
	for x: float in [-0.35, 0.35]:
		g.ajouter(GeoVoiture.cyz(0.016, 7.4, 5, Vector3(x, 2.2, 0.2)).colorer(barre))


static func _voyageur(g: GeoVoiture, p: Vector3, haut: Color, peau: Color, debout: bool) -> void:
	var y := 0.86 if debout else 0.06
	if debout:
		for x: float in [-0.08, 0.08]:
			g.ajouter(GeoVoiture.cyg(0.07, 0.06, 0.82, 5, p + Vector3(x, 0.41, 0)).colorer(_inte(Color(0.05, 0.06, 0.1))))
	else:
		g.ajouter(GeoVoiture.bxg(0.32, 0.13, 0.42, p + Vector3(0, 0.08, 0.14)).colorer(_inte(Color(0.05, 0.06, 0.1))))
	g.ajouter(GeoVoiture.ellipsoide(0.2, 0.32, 0.13, p + Vector3(0, y + 0.26, 0), 0.0, 7).colorer(_inte(haut)))
	g.ajouter(GeoVoiture.ellipsoide(0.095, 0.125, 0.11, p + Vector3(0, y + 0.69, 0.01), 0.0, 8).colorer(_inte(peau)))
	g.ajouter(GeoVoiture.ellipsoide(0.105, 0.085, 0.115, p + Vector3(0, y + 0.76, -0.02), 0.0, 7).colorer(_inte(Color(0.05, 0.03, 0.02))))
