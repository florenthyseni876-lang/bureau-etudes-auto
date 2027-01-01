class_name CorpsLourds
extends RefCounted
## Vraie forme des camions de l'autoroute (PoidsLourds) : cabine avancée aux coins arrondis, porteur bâché, semi-remorques bâchée, frigorifique
## ou citerne. Dessin inventé, sans marque. Deux finesses : fine (≤ 6 000 triangles) et légère (≤ 1 100). Couleurs et rôles de
## CarrosseriesVille ; construits dans un fil par CorpsVille, dessinés par LotsVrais. Les roues sont à part (roue()).

const IDS := ["porteur", "tracteur", "remorque_bache", "remorque_frigo", "remorque_citerne", "remorque_plateau"]      ## plateau : porte-conteneur, garé au port
const REMORQUES := ["remorque_bache", "remorque_frigo", "remorque_citerne"]
const R_ROUE := 0.5
const PEINTURE := Color(1, 1, 1, 1)
const NOIR := Color(0.012, 0.013, 0.014, 0.0)
const CHASSIS := Color(0.035, 0.037, 0.04, 0.0)
const PLASTIQUE := Color(0.022, 0.023, 0.025, 0.0)
const ALU := Color(0.42, 0.43, 0.45, 0.0)
const BLANC := Color(0.72, 0.73, 0.72, 0.0)
const ROUGE := Color(0.5, 0.015, 0.012, 0.0)
const LAMPE := Color(0.9, 0.85, 0.65, 0.19)
const FEU := Color(0.45, 0.01, 0.01, 0.44)

## Cabine : demi-largeur, rayon des coins, et recul du pare-brise par mètre au-dessus de YP.
const LARGE := 1.24
const COIN := 0.3
const YP := 1.85
const FUITE := 0.15

const BASSE := 2.52              ## m : toit de la cabine du porteur, qui a aussi sa propre face

static var _legers := {}
static var _roue: ArrayMesh
static var _roue_legere: ArrayMesh


## Essieux [z, demi-voie, rayon] : les roues jumelées sont deux entrées à la même abscisse.
static func essieux(id: String) -> Array:
	match id:
		"porteur":
			return [[2.6, 1.04, R_ROUE], [-2.6, 1.08, R_ROUE], [-2.6, 0.77, R_ROUE]]
		"tracteur":
			return [[1.9, 1.04, R_ROUE], [-1.9, 1.08, R_ROUE], [-1.9, 0.77, R_ROUE]]
	var z := _essieu_remorque()
	return [[z + 1.25, 1.06, R_ROUE], [z, 1.06, R_ROUE], [z - 1.25, 1.06, R_ROUE]]


static func _essieu_remorque() -> float:
	return PoidsLourds.L_REMORQUE * 0.5 - PoidsLourds.AVANCEE - PoidsLourds.EMPATTEMENT


## Places des halos de feux [avant, arrière], côté droit ; INF : pas de feu à ce bout.
static func halos(id: String) -> Array:
	match id:
		"porteur":
			return [Vector3(0.98, 0.84, 4.3), Vector3(0.98, 0.88, -4.32)]
		"tracteur":
			return [Vector3(0.98, 0.84, 3.0), Vector3.INF]
	return [Vector3.INF, Vector3(0.98, 0.88, -PoidsLourds.L_REMORQUE * 0.5 - 0.02)]


## Boîtes qui portent l'ombre du soleil (OmbresVille), rentrées sous la tôle.
static func boites_ombre(id: String) -> Array:
	match id:
		"bus":
			return CorpsBus.boites_ombre()
		"porteur":
			return [AABB(Vector3(-1.15, 0.5, 2.35), Vector3(2.3, 1.95, 1.85)), AABB(Vector3(-1.2, 0.75, -4.2), Vector3(2.4, 2.75, 6.3))]
		"tracteur":
			return [AABB(Vector3(-1.15, 0.5, 0.95), Vector3(2.3, 2.9, 1.95)), AABB(Vector3(-1.0, 0.35, -2.9), Vector3(2.0, 0.65, 3.8))]
	var a := PoidsLourds.L_REMORQUE * 0.5
	return [AABB(Vector3(-1.2, 0.95, -a + 0.06), Vector3(2.4, 2.9, a * 2.0 - 0.12))]


## Corps léger d'un camion garé (GareesRegions), fait une fois : 1 à 3 ms, pendant la construction du lieu.
static func maillage_leger(id: String) -> ArrayMesh:
	if not _legers.has(id):
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, construire(id, false))
		_legers[id] = m
	return _legers[id]


static func construire(id: String, fin: bool) -> Array:
	var g := GeoVoiture.new()
	match id:
		"porteur":
			_cabine(g, 4.3, 2.0, BASSE, fin)
			_deflecteur(g, 4.3, 2.0, BASSE, 3.42, fin)
			_chassis(g, -4.2, 2.6, fin)
			_flancs_chassis(g, -1.7, 1.7, fin)
			_garde_boue(g, -2.6, fin)
			_caisse_bachee(g, -4.28, 2.12, 0.98, 3.6, BLANC, fin)
			_arriere(g, -4.3, fin)
		"tracteur":
			_cabine(g, 3.0, 2.15, 3.12, fin)
			_deflecteur(g, 3.0, 2.15, 3.12, 3.78, fin)
			_chassis(g, -2.95, 1.0, fin)
			_flancs_chassis(g, -1.05, 1.05, fin)
			_garde_boue(g, -1.9, fin)
			# sellette
			g.ajouter(GeoVoiture.cyg(0.48, 0.48, 0.07, 16 if fin else 8, Vector3(0, 1.08, -1.2)).colorer(CHASSIS))
			g.ajouter(GeoVoiture.bxg(0.95, 0.14, 0.7, Vector3(0, 1.0, -1.25)).colorer(NOIR))
			if fin:      # flexibles entre la cabine et la remorque
				for k in 3:
					var x := -0.24 + 0.24 * k
					g.ajouter(GeoVoiture.tube(PackedVector3Array([Vector3(x, 1.75, 0.83), Vector3(x, 1.25, 0.6), Vector3(x * 0.8, 1.2, 0.4), Vector3(x * 0.6, 1.5, 0.1)]), 0.018, 5).colorer([ROUGE, PLASTIQUE, Color(0.02, 0.06, 0.2, 0.0)][k]))
		_:
			_remorque(g, id, fin)
	return g.vers_tableaux()


# ═══════════ Cabine ═══════════

## Point du tour de la cabine : `s`, distance signée depuis le milieu de la face avant ; `d`, écart vers l'extérieur.
static func _tour(zf: float, s: float, y: float, d: float) -> Vector3:
	var a := absf(s)
	var plat := LARGE - COIN
	var arc := COIN * PI * 0.5
	var p := Vector2(a, 0.0)
	var n := Vector2(0, 1)
	if a > plat + arc:
		p = Vector2(LARGE, -COIN - (a - plat - arc))
		n = Vector2(1, 0)
	elif a > plat:
		var t := (a - plat) / COIN
		n = Vector2(sin(t), cos(t))
		p = Vector2(plat, -COIN) + n * COIN
	p += n * d
	# face légèrement bombée, pare-brise fuyant, haut un peu resserré
	var devant := smoothstep(-1.1, -0.1, p.y)
	p.y -= 0.05 * minf(1.0, pow(p.x / LARGE, 2.0)) * devant + maxf(0.0, y - YP) * FUITE * devant
	p.x *= 1.0 - 0.035 * maxf(0.0, y - YP)
	return Vector3(p.x * signf(s), y, zf - 0.02 + p.y)


## Morceau de la peau de la cabine, de s0 à s1 et de y0 à y1, à `d` de la tôle.
static func _peau(zf: float, s0: float, s1: float, y0: float, y1: float, d: float, couleur: Color, nu: int, nv: int = 1) -> GeoVoiture:
	var m := _tour(zf, (s0 + s1) * 0.5, 1.5, 1.0) - _tour(zf, (s0 + s1) * 0.5, 1.5, 0.0)
	return GeoVoiture.nappe(nu, nv, func(u: float, v: float) -> Vector3:
		return _tour(zf, lerpf(s0, s1, u), lerpf(y0, y1, v), d), Vector3(0, 0, 1) if absf(s0 + s1) < 0.01 else m).colorer(couleur)


## Peau de cuve : tournée vers l'extérieur de l'axe (0, cy).
static func _dehors(x: GeoVoiture, cy: float) -> GeoVoiture:
	var s := 0.0
	for k in x.p.size():
		s += x.n[k].dot(Vector3(x.p[k].x, x.p[k].y - cy, 0.0))
	if s < 0.0:
		x.retourner()
	return x


## Pièce et son reflet.
static func _paire(g: GeoVoiture, x: GeoVoiture) -> void:
	g.ajouter(x)
	g.ajouter(x.reflet())


static func _cabine(g: GeoVoiture, zf: float, l: float, h: float, fin: bool) -> void:
	var coin := LARGE - COIN + COIN * PI * 0.5      # là où commence le flanc
	var bout := coin + l - COIN - 0.02
	var seuil := 1.06
	# peau : la face, puis chaque coin, puis chaque flanc, pour garder peu de triangles là où c'est droit
	var plat := LARGE - COIN
	var hauteurs := 5 if fin else 2
	g.ajouter(_peau(zf, -plat, plat, seuil, h - 0.1, 0.0, PEINTURE, 6 if fin else 2, hauteurs))
	_paire(g, _peau(zf, plat, coin, seuil, h - 0.1, 0.0, PEINTURE, 6 if fin else 2, hauteurs))
	_paire(g, _peau(zf, coin, bout, seuil, h - 0.1, 0.0, PEINTURE, 5 if fin else 2, hauteurs))
	# toit : bord arrondi, puis dessus bombé
	var tour := func(u: float, y: float, d: float) -> Vector3: return _tour(zf, lerpf(-bout, bout, u), y, d)
	var nt := 26 if fin else 10
	var nb := 3 if fin else 1
	g.ajouter(GeoVoiture.nappe(nt, nb, func(u: float, v: float) -> Vector3:
		var a := v * PI * 0.5
		return tour.call(u, h - 0.1 + 0.1 * sin(a), -0.1 * (1.0 - cos(a))), Vector3.UP).colorer(PEINTURE))
	var milieu := Vector3(0, h + 0.05, zf - l * 0.5)
	g.ajouter(GeoVoiture.nappe(nt, 1, func(u: float, v: float) -> Vector3:
		var p: Vector3 = tour.call(u, h, -0.1)
		return p.lerp(Vector3(p.x * 0.1, milieu.y, lerpf(p.z, milieu.z, 0.9)), v), Vector3.UP).colorer(PEINTURE))
	# dos et dessous
	var zd := zf - l
	g.ajouter(GeoVoiture.bxg(LARGE * 1.93, h - seuil - 0.05, 0.06, Vector3(0, (h + seuil) * 0.5, zd + 0.02)).colorer(PEINTURE))
	g.ajouter(GeoVoiture.bxg(LARGE * 1.9, 0.12, l - 0.2, Vector3(0, seuil - 0.02, zf - l * 0.5 - 0.05)).colorer(NOIR))
	# pare-brise, son encadrement, casquette
	var bas := 1.72 if h > BASSE else 1.58
	var haut := minf(2.6, h - 0.2)
	var vue := plat + COIN * 0.95
	for q: Array in [[0.05, 0.02, NOIR], [0.0, 0.03, CarrosseriesVille.VITRE]]:
		if fin:
			g.ajouter(_peau(zf, -vue - q[0], vue + q[0], bas - q[0], haut + q[0], q[1], q[2], 14, 3))
		else:      # mêmes cassures que la tôle, pour qu'elle ne perce pas
			g.ajouter(_peau(zf, -plat, plat, bas - q[0], haut + q[0], q[1] + 0.01, q[2], 2))
			_paire(g, _peau(zf, plat, vue + q[0], bas - q[0], haut + q[0], q[1] + 0.01, q[2], 2))
	g.ajouter(GeoVoiture.nappe(14 if fin else 6, 2 if fin else 1, func(u: float, v: float) -> Vector3:
		return _tour(zf, lerpf(-vue, vue, u), haut + 0.13 - 0.12 * v, 0.02 + (0.2 if h > BASSE else 0.16) * v), Vector3(0, 0.6, 1)).colorer(PLASTIQUE))
	# vitres des portes : bas plongeant vers l'avant
	var v0 := coin + 0.12
	var v1 := coin + 0.98
	for q: Array in [[0.05, 0.008, NOIR], [0.0, 0.016, CarrosseriesVille.VITRE]]:
		_paire(g, GeoVoiture.nappe(4 if fin else 1, 1, func(u: float, v: float) -> Vector3:
			var y0 := lerpf(1.7, 1.88, smoothstep(0.2, 0.75, u)) - 1.72 + bas - float(q[0])
			return _tour(zf, lerpf(v0 - float(q[0]), v1 + float(q[0]), u), lerpf(y0, haut - 0.02 + float(q[0]), v), q[1]), Vector3.RIGHT).colorer(q[2]))
	_face(g, zf, plat, coin, h <= BASSE, fin)
	_bas_de_cabine(g, zf, l, plat, coin, bout, fin)
	_retroviseurs(g, zf, haut - 2.6, fin)
	if not fin:
		return
	# portes : joints et poignées
	for s: float in [coin + 0.02, coin + 1.08]:
		_paire(g, _peau(zf, s, s + 0.014, 1.1, haut + 0.12, 0.004, NOIR, 1, 5))
	_paire(g, _peau(zf, coin + 0.02, coin + 1.09, haut + 0.11, haut + 0.124, 0.004, NOIR, 3))
	_paire(g, _peau(zf, coin + 0.86, coin + 1.02, 1.5, 1.545, 0.03, NOIR, 1))
	# pli de carrosserie : une ligne qui monte vers l'arrière
	_paire(g, GeoVoiture.nappe(6, 1, func(u: float, v: float) -> Vector3:
		return _tour(zf, lerpf(coin + 0.1, bout - 0.05, u), 1.32 + 0.12 * u + 0.05 * v, 0.004 + 0.014 * v), Vector3(1, 0, 0)).colorer(PEINTURE))
	# essuie-glaces
	for x: float in [-0.55, 0.35]:
		var p := PackedVector3Array()
		for k in 5:
			p.append(_tour(zf, x + 0.14 * k, bas + 0.02 + 0.012 * k, 0.05))
		g.ajouter(GeoVoiture.tube(p, 0.012, 4).colorer(NOIR))


## Calandre en lames, optiques dans les coins du bouclier.
static func _face(g: GeoVoiture, zf: float, plat: float, coin: float, basse: bool, fin: bool) -> void:
	if basse:      # porteur : trois fentes de plus en plus courtes, un bandeau de la couleur de la cabine entre elles
		for k in 3:
			var demi_f := 0.82 - 0.14 * k
			var y := 1.38 - 0.115 * k
			g.ajouter(_peau(zf, -demi_f, demi_f, y, y + 0.06, 0.014, NOIR, 6 if fin else 2))
			if fin:
				g.ajouter(_peau(zf, -demi_f, demi_f, y - 0.012, y, 0.026, ALU, 6))
	else:
		# calandre : bouche large, resserrée en haut et en bas, trois filets fins ; au-dessus, une fente sous le pare-brise
		var demi := func(y: float) -> float: return 0.6 + 0.24 * sin(PI * clampf((y - 1.12) / 0.38, 0.0, 1.0))
		g.ajouter(GeoVoiture.nappe(6 if fin else 2, 6 if fin else 2, func(u: float, v: float) -> Vector3:
			var y := lerpf(1.12, 1.5, v)
			return _tour(zf, lerpf(-1.0, 1.0, u) * demi.call(y), y, 0.014), Vector3(0, 0, 1)).colorer(NOIR))
		g.ajouter(_peau(zf, -0.8, 0.8, 1.575, 1.615, 0.012, NOIR, 6 if fin else 2))
		for k in (3 if fin else 1):
			var y := 1.21 + 0.1 * k if fin else 1.31
			var e := 0.011 if fin else 0.02
			var dl: float = demi.call(y) - 0.04
			g.ajouter(_peau(zf, -dl, dl, y - e, y + e, 0.03, ALU, 6 if fin else 2))
	# bouclier : plus avancé que la cabine, prise d'air, marchepied
	var lb := 6 if fin else 2
	g.ajouter(_peau(zf, -plat, plat, 0.36, 1.04, 0.03, PEINTURE, lb, 3 if fin else 1))
	g.ajouter(_peau(zf, -0.62, 0.62, 0.42, 0.62, 0.042, NOIR, lb))
	g.ajouter(_peau(zf, -plat, plat, 1.035, 1.075, 0.034, PLASTIQUE, lb))
	_paire(g, _peau(zf, plat, coin + 0.42, 0.36, 1.04, 0.03, PEINTURE, 8 if fin else 3, 3 if fin else 1))
	_paire(g, _peau(zf, plat, coin + 0.42, 1.035, 1.075, 0.034, PLASTIQUE, 8 if fin else 3))
	# optiques : bloc sombre qui tourne sur le coin, deux lampes, filet de jour
	_paire(g, GeoVoiture.nappe(8 if fin else 3, 2 if fin else 1, func(u: float, v: float) -> Vector3:
		return _tour(zf, lerpf(0.9 if basse else 0.7, coin - 0.02, u), lerpf(0.58 if basse else 0.72, 0.94 + 0.04 * u, v), 0.045 if fin else 0.075), Vector3(0.4, 0, 1)).colorer(Color(NOIR, CarrosseriesVille.BLOC_AVANT)))
	if fin:
		for q: Vector2 in ([Vector2(1.04, 0.85), Vector2(1.04, 0.67)] if basse else [Vector2(0.82, 0.83), Vector2(1.02, 0.83)]):
			var c := _tour(zf, q.x, q.y, 0.052)
			_paire(g, GeoVoiture.cyz(0.07, 0.02, 14, c).colorer(ALU))
			_paire(g, GeoVoiture.cyz(0.048, 0.03, 12, c).colorer(LAMPE))
		_paire(g, _peau(zf, 0.92 if basse else 0.72, coin - 0.05, 0.925, 0.943, 0.055, LAMPE, 8))
		_paire(g, _peau(zf, 0.74, 0.9, 0.46, 0.58, 0.044, NOIR, 2))
	else:
		_paire(g, _peau(zf, 0.96 if basse else 0.78, 1.12 if basse else 1.08, 0.64 if basse else 0.78, 0.89, 0.095, LAMPE, 2))
	# plaque
	g.ajouter(_peau(zf, -0.26, 0.26, 0.67, 0.78, 0.05, Color(0.8, 0.8, 0.76, 0.0), 2))


## Sous la cabine : marches, passage de roue, garde-boue.
static func _bas_de_cabine(g: GeoVoiture, zf: float, l: float, plat: float, coin: float, _bout: float, fin: bool) -> void:
	var ze := zf - 1.7 if l < 2.1 else zf - 1.1      # essieu avant
	var r := 0.64
	var nr := 12 if fin else 6
	# passage de roue sombre et sa lèvre
	_paire(g, GeoVoiture.nappe(nr, 1, func(u: float, v: float) -> Vector3:
		var a := lerpf(0.05, PI - 0.05, u)
		return Vector3(lerpf(0.72, LARGE - 0.01, v), minf(1.06, R_ROUE + r * sin(a)), ze + r * cos(a)), Vector3.DOWN).colorer(NOIR))
	_paire(g, GeoVoiture.nappe(nr, 1, func(u: float, v: float) -> Vector3:
		var a := lerpf(0.05, PI - 0.05, u)
		var k := r + 0.07 * v
		return Vector3(LARGE + 0.012, minf(1.08, R_ROUE + k * sin(a)), ze + k * cos(a)), Vector3.RIGHT).colorer(PLASTIQUE))
	if zf - 0.6 - (ze + r) > 0.25:      # marches entre le bouclier et la roue
		var z0 := ze + r + 0.05
		var z1 := zf - 0.62
		_paire(g, GeoVoiture.bxg(0.06, 0.66, z1 - z0, Vector3(LARGE - 0.02, 0.72, (z0 + z1) * 0.5)).colorer(PEINTURE))
		for y: float in [0.5, 0.82]:
			_paire(g, GeoVoiture.bxg(0.02, 0.13, (z1 - z0) * 0.8, Vector3(LARGE + 0.012, y, (z0 + z1) * 0.5)).colorer(NOIR))
	if ze - r - 0.05 > zf - l:
		_paire(g, GeoVoiture.bxg(0.05, 0.5, ze - r - zf + l - 0.03, Vector3(LARGE - 0.02, 0.8, (ze - r + zf - l) * 0.5)).colorer(PEINTURE))
	# plancher et traverse avant
	g.ajouter(GeoVoiture.bxg(1.5, 0.3, 0.5, Vector3(0, 0.6, zf - 0.5)).colorer(NOIR))
	g.ajouter(GeoVoiture.bxg(plat * 2.0, 0.05, coin * 0.4, Vector3(0, 0.37, zf - 0.32)).colorer(NOIR))


static func _retroviseurs(g: GeoVoiture, zf: float, dy: float, fin: bool) -> void:
	var z := zf - 0.28
	if fin:
		_paire(g, GeoVoiture.tube(PackedVector3Array([Vector3(LARGE - 0.05, 2.58 + dy, z - 0.12), Vector3(LARGE + 0.2, 2.6 + dy, z), Vector3(LARGE + 0.24, 2.5 + dy, z)]), 0.022, 5).colorer(NOIR))
		_paire(g, GeoVoiture.tube(PackedVector3Array([Vector3(LARGE - 0.03, 1.8 + dy, z - 0.12), Vector3(LARGE + 0.2, 1.78 + dy, z), Vector3(LARGE + 0.24, 1.86 + dy, z)]), 0.022, 5).colorer(NOIR))
		_paire(g, GeoVoiture.ellipsoide(0.12, 0.31, 0.075, Vector3(LARGE + 0.24, 2.26 + dy, z), 0.0, 10).colorer(PLASTIQUE))
		_paire(g, GeoVoiture.ellipsoide(0.115, 0.12, 0.07, Vector3(LARGE + 0.24, 1.9 + dy, z), 0.0, 8).colorer(PLASTIQUE))
		_paire(g, GeoVoiture.bxg(0.17, 0.44, 0.01, Vector3(LARGE + 0.24, 2.26 + dy, z - 0.072)).colorer(Color(0.3, 0.36, 0.42, 0.75)))
	else:
		_paire(g, GeoVoiture.bxg(0.2, 0.78, 0.1, Vector3(LARGE + 0.22, 2.17 + dy, z)).colorer(PLASTIQUE))


## Déflecteur : du haut du pare-brise au toit de la remorque.
static func _deflecteur(g: GeoVoiture, zf: float, l: float, h: float, haut: float, fin: bool) -> void:
	var z0 := zf - 0.62
	var z1 := zf - l + 0.02
	var n := 7 if fin else 2
	var profil := func(u: float) -> float: return h + (haut - h) * sin(u * PI * 0.5)
	g.ajouter(GeoVoiture.nappe(n, 8 if fin else 2, func(u: float, v: float) -> Vector3:
		var x := (2.0 * v - 1.0)
		return Vector3(x * lerpf(0.86, 1.04, u), profil.call(u) - 0.05 * x * x * (1.0 if u > 0.01 else 0.0), lerpf(z0, z1, u)), Vector3.UP).colorer(PEINTURE))
	_paire(g, GeoVoiture.nappe(n, 1, func(u: float, v: float) -> Vector3:
		var x := lerpf(0.86, 1.04, u)
		return Vector3(x + 0.06 * (1.0 - v), lerpf(h - 0.04, profil.call(u) - (0.05 if u > 0.01 else 0.0), v), lerpf(z0, z1, u)), Vector3.RIGHT).colorer(PEINTURE))
	# volets qui ferment l'espace avant la remorque
	_paire(g, GeoVoiture.bxg(0.03, h - 1.25, 0.34, Vector3(LARGE - 0.04, (h + 1.2) * 0.5, z1 - 0.16)).colorer(PEINTURE))


# ═══════════ Châssis ═══════════

static func _chassis(g: GeoVoiture, z0: float, z1: float, fin: bool) -> void:
	_paire(g, GeoVoiture.bxg(0.09, 0.27, z1 - z0, Vector3(0.42, 0.82, (z0 + z1) * 0.5)).colorer(CHASSIS))
	var n := 5 if fin else 2
	for k in n:
		g.ajouter(GeoVoiture.bxg(0.84, 0.16, 0.1, Vector3(0, 0.82, lerpf(z0 + 0.1, z1 - 0.1, k / float(n - 1)))).colorer(CHASSIS))
	for e: float in [-1.0, 1.0]:      # ponts
		var ze := (z0 + 1.6 if z0 < -4.0 else z0 + 1.05) if e < 0.0 else (2.6 if z0 < -4.0 else 1.9)
		g.ajouter(GeoVoiture.cyx(0.1, 1.7, 8 if fin else 5, Vector3(0, R_ROUE, ze)).colorer(NOIR))
	if fin:
		g.ajouter(GeoVoiture.ellipsoide(0.24, 0.24, 0.26, Vector3(0, R_ROUE, z0 + 1.6 if z0 < -4.0 else z0 + 1.05), 0.0, 10).colorer(NOIR))


## Entre les essieux : réservoir d'un côté, coffre à batteries et bouteilles d'air de l'autre.
static func _flancs_chassis(g: GeoVoiture, z0: float, z1: float, fin: bool) -> void:
	var a := z0 + 0.05
	var b := z1 - 0.12
	var lg := minf(1.5, b - a)
	g.ajouter(GeoVoiture.cyz(0.31, lg, 16 if fin else 8, Vector3(0.88, 0.66, b - lg * 0.5)).colorer(ALU))
	g.ajouter(GeoVoiture.bxg(0.55, 0.52, lg * 0.5, Vector3(-0.92, 0.66, b - lg * 0.25)).colorer(PLASTIQUE))
	if fin:
		for k in 2:
			g.ajouter(GeoVoiture.cyz(0.325, 0.05, 16, Vector3(0.88, 0.66, b - lg * (0.25 + 0.5 * k))).colorer(NOIR))
			g.ajouter(GeoVoiture.cyz(0.13, lg * 0.42, 10, Vector3(-0.78 - 0.28 * k, 0.72, b - lg * 0.76)).colorer(CHASSIS))
		g.ajouter(GeoVoiture.cyx(0.05, 0.05, 8, Vector3(1.2, 0.72, b - 0.2)).colorer(NOIR))


## Ailes au-dessus des roues arrière, bavettes.
static func _garde_boue(g: GeoVoiture, z: float, fin: bool) -> void:
	_paire(g, GeoVoiture.nappe(8 if fin else 4, 1, func(u: float, v: float) -> Vector3:
		var a := lerpf(0.35, PI - 0.2, u)
		return Vector3(lerpf(0.6, 1.22, v), minf(1.0, R_ROUE + 0.58 * sin(a)), z + 0.58 * cos(a)), Vector3.UP).colorer(PLASTIQUE))
	_paire(g, GeoVoiture.bxg(0.6, 0.42, 0.02, Vector3(0.92, 0.42, z - 0.62)).colorer(NOIR))


## Traverse, barre anti-encastrement, feux, plaque, bandes réfléchissantes.
static func _arriere(g: GeoVoiture, z: float, fin: bool) -> void:
	g.ajouter(GeoVoiture.bxg(2.36, 0.12, 0.08, Vector3(0, 0.52, z + 0.08)).colorer(CHASSIS))
	g.ajouter(GeoVoiture.bxg(2.4, 0.24, 0.06, Vector3(0, 0.88, z + 0.03)).colorer(NOIR))
	_paire(g, GeoVoiture.bxg(0.08, 0.4, 0.08, Vector3(0.6, 0.68, z + 0.1)).colorer(CHASSIS))
	_paire(g, GeoVoiture.bxg(0.46, 0.17, 0.04, Vector3(0.94, 0.88, z - 0.01)).colorer(Color(NOIR, CarrosseriesVille.BLOC_ARRIERE)))
	g.ajouter(GeoVoiture.bxg(0.52, 0.11, 0.02, Vector3(0, 0.88, z - 0.01)).colorer(Color(0.8, 0.8, 0.76, 0.0)))
	if fin:
		for x: float in [0.8, 0.94, 1.08]:
			_paire(g, GeoVoiture.cyz(0.055, 0.02, 12, Vector3(x, 0.88, z - 0.035)).colorer(FEU))
		for x: float in [0.25, 0.75]:
			_paire(g, GeoVoiture.bxg(0.24, 0.05, 0.01, Vector3(x, 0.52, z + 0.035)).colorer(ROUGE if x > 0.5 else BLANC))
	else:
		_paire(g, GeoVoiture.bxg(0.38, 0.1, 0.02, Vector3(0.94, 0.88, z - 0.035)).colorer(FEU))


# ═══════════ Caisses ═══════════

## Caisse bâchée de z0 à z1 : cadre en aluminium, toile tendue entre les ranchers, sangles, portes à l'arrière.
static func _caisse_bachee(g: GeoVoiture, z0: float, z1: float, bas: float, haut: float, toile: Color, fin: bool) -> void:
	var w := 1.25
	var l := z1 - z0
	g.ajouter(GeoVoiture.bxg(w * 2.0, 0.14, l, Vector3(0, bas + 0.07, (z0 + z1) * 0.5)).colorer(ALU))
	g.ajouter(GeoVoiture.bxg(w * 2.0, 0.1, l, Vector3(0, haut - 0.05, (z0 + z1) * 0.5)).colorer(ALU))
	g.ajouter(GeoVoiture.nappe(1, 4 if fin else 2, func(u: float, v: float) -> Vector3:
		var x := 2.0 * v - 1.0
		return Vector3(x * (w - 0.02), haut + 0.05 * (1.0 - x * x), lerpf(z0, z1, u)), Vector3.UP).colorer(BLANC))
	g.ajouter(GeoVoiture.bxg(w * 2.0 - 0.02, haut - bas - 0.1, 0.05, Vector3(0, (haut + bas) * 0.5, z1 - 0.03)).colorer(BLANC))
	# toile : elle se creuse un peu entre les montants
	var travees := maxi(2, roundi(l / 2.0))
	var n := travees * (6 if fin else 1)
	_paire(g, GeoVoiture.nappe(n, 3 if fin else 1, func(u: float, v: float) -> Vector3:
		var creux := 0.022 * absf(sin(u * travees * PI)) * sin(v * PI) if fin else 0.0
		return Vector3(w - 0.004 - creux, lerpf(bas + 0.12, haut - 0.09, v), lerpf(z0 + 0.05, z1 - 0.05, u)), Vector3.RIGHT).colorer(toile))
	if fin:
		var ns := roundi(l / 0.62)
		for k in range(1, ns):      # sangles et leurs boucles
			var z := lerpf(z0, z1, k / float(ns))
			_paire(g, GeoVoiture.nappe(1, 1, func(u: float, v: float) -> Vector3:
				return Vector3(w + 0.004, lerpf(bas - 0.02, bas + 0.5, v), z + (u - 0.5) * 0.045), Vector3.RIGHT).colorer(PLASTIQUE))
			_paire(g, GeoVoiture.bxg(0.02, 0.1, 0.06, Vector3(w + 0.012, bas + 0.2, z)).colorer(ALU))
		_paire(g, GeoVoiture.nappe(1, 1, func(u: float, v: float) -> Vector3:
			return Vector3(w + 0.003, lerpf(bas + 0.03, bas + 0.08, v), lerpf(z0 + 0.1, z1 - 0.1, u)), Vector3.RIGHT).colorer(Color(0.62, 0.5, 0.05, 0.0)))
	_portes(g, z0, bas, haut, w, fin)


## Deux portes à l'arrière : joint, crémones, charnières.
static func _portes(g: GeoVoiture, z: float, bas: float, haut: float, w: float, fin: bool) -> void:
	g.ajouter(GeoVoiture.bxg(w * 2.0 - 0.02, haut - bas - 0.02, 0.05, Vector3(0, (haut + bas) * 0.5, z + 0.03)).colorer(BLANC))
	g.ajouter(GeoVoiture.bxg(0.03, haut - bas - 0.1, 0.02, Vector3(0, (haut + bas) * 0.5, z)).colorer(NOIR))
	_paire(g, GeoVoiture.bxg(0.07, haut - bas, 0.03, Vector3(w - 0.035, (haut + bas) * 0.5, z)).colorer(ALU))
	g.ajouter(GeoVoiture.bxg(w * 2.0, 0.08, 0.03, Vector3(0, haut - 0.04, z)).colorer(ALU))
	if not fin:
		return
	for x: float in [0.3, 0.82]:
		_paire(g, GeoVoiture.cyg(0.017, 0.017, haut - bas - 0.12, 6, Vector3(x, (haut + bas) * 0.5, z - 0.025)).colorer(ALU))
		_paire(g, GeoVoiture.bxg(0.26, 0.04, 0.03, Vector3(x + 0.1, bas + 0.55, z - 0.04)).colorer(CHASSIS))
	for k in 4:
		_paire(g, GeoVoiture.bxg(0.14, 0.05, 0.02, Vector3(w - 0.09, lerpf(bas + 0.3, haut - 0.3, k / 3.0), z - 0.015)).colorer(CHASSIS))
	for k in 5:      # contour réfléchissant
		_paire(g, GeoVoiture.bxg(0.05, 0.22, 0.006, Vector3(w - 0.035, lerpf(bas + 0.25, haut - 0.3, k / 4.0), z - 0.02)).colorer(ROUGE))


# ═══════════ Semi-remorques ═══════════

static func _remorque(g: GeoVoiture, id: String, fin: bool) -> void:
	var a := PoidsLourds.L_REMORQUE * 0.5
	var ze := _essieu_remorque()
	# longerons, essieux, béquilles, bavettes
	_paire(g, GeoVoiture.bxg(0.1, 0.24, a * 2.0 - 0.7, Vector3(0.5, 0.98, -0.2)).colorer(CHASSIS))
	for k in 3:
		g.ajouter(GeoVoiture.cyx(0.08, 1.8, 8 if fin else 5, Vector3(0, R_ROUE, ze + 1.25 * (k - 1))).colorer(NOIR))
	_paire(g, GeoVoiture.bxg(0.12, 0.62, 0.14, Vector3(0.78, 0.72, a - 2.9)).colorer(CHASSIS))
	_paire(g, GeoVoiture.bxg(0.24, 0.04, 0.24, Vector3(0.78, 0.4, a - 2.9)).colorer(CHASSIS))
	_paire(g, GeoVoiture.bxg(0.5, 0.42, 0.02, Vector3(0.98, 0.5, ze - 1.95)).colorer(NOIR))
	# protections latérales : deux lisses
	var p0 := ze + 1.95
	var p1 := a - 3.3
	for y: float in [0.55, 0.85]:
		_paire(g, GeoVoiture.bxg(0.03, 0.11, p1 - p0, Vector3(1.21, y, (p0 + p1) * 0.5)).colorer(ALU))
	if fin:
		for k in 4:
			_paire(g, GeoVoiture.bxg(0.04, 0.6, 0.05, Vector3(1.17, 0.76, lerpf(p0 + 0.1, p1 - 0.1, k / 3.0))).colorer(CHASSIS))
		_paire(g, GeoVoiture.nappe(14, 1, func(u: float, v: float) -> Vector3:      # ailes au-dessus des trois essieux
			var d := lerpf(-1.85, 1.85, u)
			return Vector3(lerpf(0.86, 1.22, v), 1.09 - 0.12 * smoothstep(1.5, 1.85, absf(d)), ze + d), Vector3.UP).colorer(PLASTIQUE))
	_arriere(g, -a, fin)
	match id:
		"remorque_citerne":
			_citerne(g, a, fin)
		"remorque_frigo":
			_frigo(g, a, fin)
		"remorque_plateau":
			_plateau(g, a, fin)
		_:
			_caisse_bachee(g, -a, a, 1.12, 4.0, PEINTURE, fin)


## Caisse isolée lisse, bords arrondis, groupe froid accroché à l'avant.
static func _frigo(g: GeoVoiture, a: float, fin: bool) -> void:
	var bas := 1.12
	var haut := 4.0
	var w := 1.25
	var r := 0.07
	var ligne: Array[Vector2] = [Vector2(w, bas), Vector2(w, haut - r)]
	for k in (3 if fin else 1):
		var t := (k + 1) / (3.0 if fin else 1.0) * PI * 0.5
		ligne.append(Vector2(w - r + r * cos(t), haut - r + r * sin(t)))
	ligne.append(Vector2(0, haut + 0.01))
	for k in ligne.size() - 1:
		_paire(g, GeoVoiture.nappe(1, 1, func(u: float, v: float) -> Vector3:
			var q := ligne[k].lerp(ligne[k + 1], v)
			return Vector3(q.x, q.y, lerpf(-a + 0.02, a - 0.02, u)), Vector3(1, 1, 0)).colorer(PEINTURE))
	g.ajouter(GeoVoiture.bxg(w * 2.0 - 0.02, haut - bas - 0.02, 0.05, Vector3(0, (haut + bas) * 0.5, a - 0.04)).colorer(PEINTURE))
	_paire(g, GeoVoiture.bxg(0.03, 0.16, a * 2.0, Vector3(w - 0.005, bas + 0.06, 0)).colorer(ALU))
	_portes(g, -a, bas, haut, w, fin)
	# groupe froid
	g.ajouter(GeoVoiture.bxg(1.9, 1.0, 0.34, Vector3(0, 3.2, a + 0.16)).colorer(BLANC))
	g.ajouter(GeoVoiture.bxg(1.6, 0.42, 0.02, Vector3(0, 3.38, a + 0.335)).colorer(NOIR))
	if fin:
		for k in 5:
			g.ajouter(GeoVoiture.bxg(1.56, 0.025, 0.02, Vector3(0, 3.21 + 0.085 * k, a + 0.35)).colorer(ALU))
		for k in 5:      # joints des panneaux
			var z := lerpf(-a + 1.6, a - 1.6, k / 4.0)
			_paire(g, GeoVoiture.nappe(1, 1, func(u: float, v: float) -> Vector3:
				return Vector3(w + 0.009, lerpf(bas + 0.16, haut - r, v), z + (u - 0.5) * 0.024), Vector3.RIGHT).colorer(Color(0.3, 0.31, 0.32, 0.0)))
		for k in 9:      # contour réfléchissant
			var z := lerpf(-a + 0.5, a - 0.5, k / 8.0)
			_paire(g, GeoVoiture.bxg(0.004, 0.05, 0.5, Vector3(w + 0.013, bas + 0.06, z)).colorer(Color(0.75, 0.7, 0.55, 0.0)))


## Porte-conteneur : deux longerons, traverses et verrous d'angle ; le conteneur est posé dessus par le lieu.
static func _plateau(g: GeoVoiture, a: float, fin: bool) -> void:
	for k in (7 if fin else 3):
		g.ajouter(GeoVoiture.bxg(2.4, 0.1, 0.14, Vector3(0, 1.08, lerpf(-a + 0.1, a - 0.1, k / (6.0 if fin else 2.0)))).colorer(CHASSIS))
	_paire(g, GeoVoiture.bxg(0.06, 0.12, a * 2.0, Vector3(1.2, 1.08, 0)).colorer(CHASSIS))
	if fin:
		for z: float in [-a + 0.12, a - 0.12]:
			_paire(g, GeoVoiture.bxg(0.2, 0.06, 0.2, Vector3(1.12, 1.15, z)).colorer(ALU))


## Cuve à section ovale, fonds bombés, cerclages, passerelle et trous d'homme.
static func _citerne(g: GeoVoiture, a: float, fin: bool) -> void:
	var cy := 2.3
	var rx := 1.2
	var ry := 1.0
	var n := 24 if fin else 12
	var profil: Array[Vector2] = [Vector2(-a + 0.12, 0.0), Vector2(-a + 0.17, 0.5), Vector2(-a + 0.3, 0.86), Vector2(-a + 0.5, 1.0), Vector2(a - 0.4, 1.0), Vector2(a - 0.2, 0.86), Vector2(a - 0.07, 0.5), Vector2(a - 0.02, 0.0)]
	if not fin:
		profil = [Vector2(-a + 0.12, 0.0), Vector2(-a + 0.25, 0.8), Vector2(-a + 0.5, 1.0), Vector2(a - 0.4, 1.0), Vector2(a - 0.15, 0.8), Vector2(a - 0.02, 0.0)]
	var point := func(t: float, k: float, z: float) -> Vector3:
		var c := cos(t)
		var s := sin(t)
		return Vector3(rx * k * signf(c) * pow(absf(c), 0.85), cy + ry * k * signf(s) * pow(absf(s), 0.9), z)
	var der := profil.size() - 1
	g.ajouter(_dehors(GeoVoiture.nappe(n, der, func(u: float, v: float) -> Vector3:
		var q := profil[roundi(v * der)]
		return point.call(TAU * u, q.y, q.x)), cy).colorer(PEINTURE))
	var nc := 5 if fin else 3
	for k in nc:      # cerclages
		var z := lerpf(-a + 0.7, a - 0.6, k / float(nc - 1))
		g.ajouter(_dehors(GeoVoiture.nappe(n, 1, func(u: float, v: float) -> Vector3:
			return point.call(TAU * u, 1.012, z + (v - 0.5) * 0.09)), cy).colorer(ALU))
	# berceaux, coffre des vannes, passerelle
	for z: float in [-a + 1.0, _essieu_remorque(), 0.6, a - 1.2]:
		g.ajouter(GeoVoiture.bxg(1.5, 0.4, 0.14, Vector3(0, 1.22, z)).colorer(CHASSIS))
	_paire(g, GeoVoiture.bxg(0.42, 0.5, 1.5, Vector3(0.98, 0.98, 1.4)).colorer(ALU))
	g.ajouter(GeoVoiture.bxg(0.5, 0.03, a * 2.0 - 1.6, Vector3(0.3, cy + ry + 0.04, 0)).colorer(CHASSIS))
	for k in (4 if fin else 2):
		g.ajouter(GeoVoiture.cyg(0.24, 0.26, 0.14, 12 if fin else 6, Vector3(-0.15, cy + ry + 0.04, lerpf(-a + 1.8, a - 1.8, k / (3.0 if fin else 1.0)))).colorer(ALU))
	if not fin:
		return
	# garde-corps et échelle
	g.ajouter(GeoVoiture.tube(PackedVector3Array([Vector3(0.55, cy + ry - 0.1, -a + 0.9), Vector3(0.55, 3.95, -a + 0.9), Vector3(0.55, 3.95, a - 0.9), Vector3(0.55, cy + ry - 0.1, a - 0.9)]), 0.018, 5).colorer(ALU))
	for x: float in [0.34, 0.66]:
		g.ajouter(GeoVoiture.tube(PackedVector3Array([Vector3(x, 1.1, -a - 0.0), Vector3(x, 3.0, -a + 0.0), Vector3(x, 3.4, -a + 0.5)]), 0.018, 5).colorer(ALU))
	for k in 7:
		g.ajouter(GeoVoiture.bxg(0.32, 0.025, 0.03, Vector3(0.5, 1.25 + 0.27 * k, -a)).colorer(ALU))
	_paire(g, GeoVoiture.bxg(0.03, 0.42, 0.62, Vector3(1.195, 0.98, 1.05)).colorer(BLANC))


# ═══════════ Roue ═══════════

## Roue de camion, rayon 1, axe X : pneu large, voile d'acier percé, moyeu saillant et écrous.
static func roue() -> ArrayMesh:
	if _roue == null:
		_roue = _faire_roue(true)
	return _roue


static func roue_legere() -> ArrayMesh:
	if _roue_legere == null:
		_roue_legere = _faire_roue(false)
	return _roue_legere


static func _faire_roue(fin: bool) -> ArrayMesh:
	var x := Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3.ZERO)
	var gomme := Color(0.012, 0.012, 0.013)
	var acier := Color(0.2, 0.205, 0.215)
	var g := GeoVoiture.tour(PackedVector2Array([Vector2(0.6, -0.27), Vector2(0.94, -0.28), Vector2(1.0, -0.21), Vector2(1.0, 0.21), Vector2(0.94, 0.28), Vector2(0.6, 0.27)]), 20 if fin else 10).colorer(gomme)
	for s: float in [-1.0, 1.0]:
		g.ajouter(GeoVoiture.tour(PackedVector2Array([Vector2(0.0, s * 0.3), Vector2(0.2, s * 0.3), Vector2(0.22, s * 0.16), Vector2(0.48, s * 0.1), Vector2(0.56, s * 0.25), Vector2(0.62, s * 0.27)]) if fin
			else PackedVector2Array([Vector2(0.0, s * 0.24), Vector2(0.25, s * 0.22), Vector2(0.62, s * 0.26)]), 16 if fin else 8).colorer(acier))
		if fin:
			for k in 8:
				var a := TAU * k / 8.0
				g.ajouter(GeoVoiture.cyg(0.055, 0.055, 0.012, 8, Vector3(cos(a) * 0.38, s * 0.128, sin(a) * 0.38)).colorer(Color(0.01, 0.01, 0.011)))
				g.ajouter(GeoVoiture.cyg(0.02, 0.02, 0.05, 5, Vector3(cos(a + 0.39) * 0.27, s * 0.16, sin(a + 0.39) * 0.27)).colorer(Color(0.35, 0.35, 0.37)))
	g.transformer(x)
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, g.vers_tableaux())
	return m
