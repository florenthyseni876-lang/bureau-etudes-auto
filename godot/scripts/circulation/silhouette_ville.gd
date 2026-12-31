class_name SilhouetteVille
extends RefCounted
## Corps très léger d'un modèle (≈ 900 triangles) pour la ville : quelques sections de sa vraie forme (FormeCaisse), ses vitres et ses
## feux en rectangles. De loin, la voiture a la silhouette de son modèle. Couleurs et rôles de CarrosseriesVille. Calculé dans un fil.

const PEINTURE := Color(1, 1, 1, 1)
## Points gardés de la demi-section (FormeCaisse.demi_section : 14 repères lissés en 27 points), du bas au dessus.
const POINTS := [0, 2, 6, 12, 18, 22, 26]


static func construire(car: Dictionary, feux: Array, plaques: Array) -> Array:
	var S := FormeCaisse.creer(car)
	var g := GeoVoiture.new()
	_caisse(S, g)
	_habitacle(S, g)
	for q: Array in feux:
		_feu(S, g, q[0], q[1], 1.5 if q[1].r < 0.02 else 2.4)      # le bloc sombre derrière ses feux
	_details(S, g, plaques)
	return g.vers_tableaux()


static func _caisse(S: FormeCaisse, g: GeoVoiture) -> void:
	var zs: Array[float] = []
	for d: float in [0.0, 0.015, 0.06, 0.16, 0.34]:
		zs.append_array([S.zf - d, S.zr + d])
	for r: Array in S.roues:
		var R := S.arch_r(r[1])
		for k in 7:
			zs.append(float(r[0]) + R * cos(PI * k / 6.0))
		zs.append_array([float(r[0]) - R - 0.03, float(r[0]) + R + 0.03])
	zs.append_array([S.zc, S.zrb, (S.afz + S.arz) * 0.5])
	zs.sort()
	var gardes: Array[float] = []
	for z in zs:
		if gardes.is_empty() or z - gardes[-1] > 0.012:
			gardes.append(z)
	var n := gardes.size() - 1
	for sg: float in [-1.0, 1.0]:
		var pose := func(s: float, t: float) -> Vector3:
			var pts := S.demi_section(gardes[roundi(s * n)])
			var q := pts[POINTS[roundi(t * 6.0)]] if t < 0.999 else Vector2(0.0, pts[pts.size() - 1].y)
			return Vector3(sg * q.x, q.y, gardes[roundi(s * n)])
		g.ajouter(GeoVoiture.nappe(n, 6, pose, Vector3(sg, 0.4, 0)).colorer(PEINTURE))
	# le bas du nez et de la poupe, entre les deux flancs : sans lui, un triangle clair s'ouvre sous la plaque
	for q: Array in [[gardes[n], gardes[n - 1], 1.0], [gardes[0], gardes[1], -1.0]]:
		g.ajouter(GeoVoiture.nappe(1, 1, func(s: float, t: float) -> Vector3:
			var z: float = q[0] if s < 0.5 else q[1]
			var pt := S.demi_section(z)[0]
			return Vector3((2.0 * t - 1.0) * pt.x, pt.y, z), Vector3(0, -0.3, q[2])).colorer(PEINTURE))
	# les deux bouts, fermés à plat
	for bout: float in [S.zf, S.zr]:
		var pts := S.demi_section(bout)
		var bas := pts[0].y
		var haut := pts[pts.size() - 1].y
		g.ajouter(GeoVoiture.nappe(1, 1, func(s: float, t: float) -> Vector3:
			return Vector3(lerpf(-1.0, 1.0, s) * pts[12].x, lerpf(bas, haut, t), bout), Vector3(0, 0, signf(bout))).colorer(PEINTURE))


static func _habitacle(S: FormeCaisse, g: GeoVoiture) -> void:
	var tole: bool = S.sh.get("tole_arriere", false)
	var fin_vitres := S.zE
	if S.sh.get("vitres_avant_seules", false):
		fin_vitres = S.zc - 1.35
	# dessus : lunette, toit, pare-brise
	for q: Array in [[S.zrb, S.zRr, 4, PEINTURE if tole else CarrosseriesVille.VITRE], [S.zRr, S.zRf, 3, PEINTURE], [S.zRf, S.zc, 4, CarrosseriesVille.VITRE]]:
		g.ajouter(GeoVoiture.nappe(q[2], 4, func(s: float, t: float) -> Vector3:
			var z := lerpf(q[0], q[1], s)
			var toit := S.gz(z)
			var x := (2.0 * t - 1.0) * toit.wt
			return Vector3(x, S.dessus_y(toit, x), z), Vector3.UP).colorer(q[3]))
	# côtés : vitres entre les deux montants, tôle ailleurs
	for sg: float in [-1.0, 1.0]:
		for q: Array in [[S.zrb, fin_vitres, 3, PEINTURE], [fin_vitres, S.zS, 4, CarrosseriesVille.VITRE], [S.zS, S.zc, 2, PEINTURE]]:
			g.ajouter(GeoVoiture.nappe(q[2], 2, func(s: float, t: float) -> Vector3:
				var toit := S.gz(lerpf(q[0], q[1], s))
				var y := lerpf(toit.y0 - 0.02, toit.yW, [0.0, 0.5, 1.0][roundi(t * 2.0)])
				return Vector3(sg * S.x_habitacle(toit, y), y, toit.z), Vector3(sg, 0, 0)).colorer(q[3]))


## Ce qui se remarque encore à 25 m : plaques, bas de bouclier sombre, dessous, rétroviseurs. `plaques` : hauteurs [avant, arrière].
static func _details(S: FormeCaisse, g: GeoVoiture, plaques: Array) -> void:
	for avant: bool in [true, false]:
		var yp: float = plaques[0 if avant else 1]
		_feu(S, g, AABB(Vector3(-0.26, yp - 0.055, 1.0 if avant else -1.0), Vector3(0.52, 0.11, 0)), Color(0.7, 0.7, 0.66, 0.0), 3.4)
		var y0 := S.gc + (0.09 if avant else 0.12)
		_feu(S, g, AABB(Vector3(-S.hw * 0.72, y0, 1.0 if avant else -1.0), Vector3(S.hw * 1.44, 0.1, 0)), CarrosseriesVille.SOMBRE, 2.4)
	# dessous, qui remonte aux deux bouts comme la caisse
	g.ajouter(GeoVoiture.nappe(10, 1, func(s: float, t: float) -> Vector3:
		var z := lerpf(S.zr + 0.012, S.zf - 0.012, 0.5 - 0.5 * cos(PI * s))
		return Vector3((2.0 * t - 1.0) * S.half_w(z) * 0.62, S.yfl(z) + 0.015, z), Vector3.DOWN).colorer(CarrosseriesVille.SOMBRE))
	var mz := S.zS - 0.045
	for sg: float in [-1.0, 1.0]:
		g.ajouter(GeoVoiture.bxg(0.17, 0.1, 0.08, Vector3(sg * (S.side_x(mz, S.ybw + 0.02) + 0.1), S.ybw + 0.075, mz)).colorer(PEINTURE))


## Rectangle posé sur la face (avant ou arrière) à la place d'une pièce de boîte `b`, 1 à 4 cm devant la tôle, retourné sur l'aile s'il y va.
static func _feu(S: FormeCaisse, g: GeoVoiture, b: AABB, couleur: Color, relief := 1.3) -> void:
	var avant := b.get_center().z > 0.0
	g.ajouter(GeoVoiture.nappe(clampi(ceili(b.size.x / 0.17), 2, 8), 2 if b.size.y > 0.11 else 1, func(s: float, t: float) -> Vector3:
		var x := lerpf(b.position.x, b.end.x, s)
		var y := lerpf(b.position.y, b.end.y, t)
		var q := S.dans_la_tole(avant, maxf(0.02, absf(x)), y)
		return Vector3(signf(x) * (q.x + 0.006) if absf(x) > 0.02 else x, y, S.z_bout(avant, q.x, q.y) + (0.012 if avant else -0.012) * relief), Vector3(0, 0, 1 if avant else -1)).colorer(couleur))
