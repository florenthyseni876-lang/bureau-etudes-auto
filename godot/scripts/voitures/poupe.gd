class_name PoupeVoiture
extends RefCounted
## Arrière de la voiture (js/44b §11) : feux (barre, enveloppe, verticaux, C, Y, ronds, trois colonnes, griffes) et leur
## retour sur l'aile, feux de recul, bouclier, sortie d'échappement, emplacements des plaques.

const A := preload("res://scripts/voitures/appliques.gd")
const O := preload("res://scripts/voitures/optiques.gd")


static func _q(a: float, b: float) -> Vector2:
	return Vector2(a, b)


## Griffes ou colonnes de feu en relief, au-dessus du fond sombre du bloc.
static func colonnes_de_feu(S: FormeCaisse, o: Dictionary, sg: float, n: int, xi: float, xo: float, yt: float, h: float, pente: float, ecart: float) -> void:
	for k in n:
		var a := lerpf(xi, xo, float(k) / n + (ecart if k > 0 else 0.0))
		var b := lerpf(xi, xo, float(k + 1) / n - (ecart if k < n - 1 else 0.0))
		var dy := pente * (k + 1) / n
		o.tail.append(A.applique(S, false, A.quad([_q(sg * a, yt), _q(sg * b, yt - dy), _q(sg * b, yt - h - dy), _q(sg * a, yt - h)]), 3, 3, A.INTERNE))


## Bloc de feu : fond noir arrondi (ou feu rouge plein), et glace bombée qui continue sur l'aile sur `tour` m.
static func bloc_de_feu(S: FormeCaisse, o: Dictionary, c: Array, tour: float, plein: bool) -> void:
	var effile := [0.35, 0.75]
	o.dark.append(O.peau(S, false, c, 0.008, 0.003, 0.006, tour, effile))
	if plein:
		o.tail.append(O.peau(S, false, c, 0.0, 0.005, 0.014, tour, effile))
	o.lens.append(O.peau(S, false, c, 0.0, 0.007, O.GLACE, tour, effile))


## Dedans d'un feu plein : guides de lumière en relief et case claire du feu de recul, côté hayon.
static func guides_de_feu(S: FormeCaisse, o: Dictionary, c: Array) -> void:
	for t: float in [0.3, 0.7]:
		var g: Vector2 = (c[0] as Vector2).lerp(c[3], t)
		var d: Vector2 = (c[1] as Vector2).lerp(c[2], t)
		o.dark.append(O.lame(S, false, g.lerp(d, 0.3), g.lerp(d, 0.97), 0.005, 0.0165, 0.0165))
		o.tail.append(O.lame(S, false, g.lerp(d, 0.3), g.lerp(d, 0.97), 0.016, 0.0225, 0.0185))
	var case := func(t: float, v: float) -> Vector2: return ((c[0] as Vector2).lerp(c[1], t)).lerp((c[3] as Vector2).lerp(c[2], t), v)
	o.chrome.append(A.applique(S, false, A.quad([case.call(0.07, 0.24), case.call(0.24, 0.24), case.call(0.24, 0.76), case.call(0.07, 0.76)]), 3, 3, 0.019))


static func feux_arriere(S: FormeCaisse, o: Dictionary) -> void:
	var hw := S.hw
	var q := str(S.sh.get("queue", "barre"))
	var ty := minf(S.top(S.zr + 0.01) - 0.07, S.hd - 0.07)
	S.reperes["y_feu"] = ty
	# bord intérieur des feux (la barre à diodes de la personnalisation s'y raccorde)
	S.reperes["feu_xi"] = hw * float({"verticale": 0.84, "c": 0.52, "y": 0.55, "rond": 0.64, "trois": 0.5, "griffes": 0.48}.get(q, S.sh.get("feuXi", 0.5)))
	for sg: float in [-1.0, 1.0]:
		if q == "verticale":
			var c := [_q(sg * hw * 0.84, ty + 0.06), _q(sg * hw * 0.97, ty + 0.06), _q(sg * hw * 0.97, ty - 0.38), _q(sg * hw * 0.84, ty - 0.38)]
			bloc_de_feu(S, o, c, 0.0, true)
			o.chrome.append(A.applique(S, false, A.quad([_q(c[0].x + sg * 0.014, ty - 0.2), _q(c[1].x - sg * 0.014, ty - 0.2), _q(c[1].x - sg * 0.014, ty - 0.26), _q(c[0].x + sg * 0.014, ty - 0.26)]), 3, 3, 0.02))
			for y: float in [ty - 0.06, ty - 0.13]:
				o.dark.append(O.lame(S, false, _q(c[0].x + sg * 0.012, y), _q(c[1].x - sg * 0.012, y), 0.006, 0.017, 0.017))
		elif q == "c":
			# feu en C ouvert vers l'intérieur (Clio V) : barre haute, branche extérieure, barre basse
			var xi := sg * hw * 0.52
			var xo := sg * hw * 0.95
			var yt := ty + 0.05
			var yb := ty - 0.09
			var e := 0.026
			bloc_de_feu(S, o, [_q(xi, yt), _q(xo, yt), _q(xo, yb), _q(xi, yb)], 0.15, false)
			o.tail.append(A.applique(S, false, A.quad([_q(xi, yt), _q(xo, yt), _q(xo, yt - e), _q(xi, yt - e)]), 6, 1, A.BORD))
			o.tail.append(A.applique(S, false, A.quad([_q(xo - sg * e * 1.3, yt), _q(xo, yt), _q(xo, yb), _q(xo - sg * e * 1.3, yb)]), 1, 4, A.BORD))
			var x3 := lerpf(xi, xo, 0.3)
			o.tail.append(A.applique(S, false, A.quad([_q(x3, yb + e), _q(xo, yb + e), _q(xo, yb), _q(x3, yb)]), 5, 1, A.BORD))
		elif q == "y":
			var c := [_q(sg * hw * 0.55, ty + 0.05), _q(sg * hw * 0.95, ty + 0.05), _q(sg * hw * 0.95, ty - 0.09), _q(sg * hw * 0.55, ty - 0.09)]
			bloc_de_feu(S, o, c, 0.15, false)
			A.y_lumineux(S, o.tail, false, c, A.BORD)
		elif q == "rond":
			var cx := sg * hw * 0.72
			var cy := ty - 0.02
			o.chrome.append(O.cuvette(S, false, cx, cy, 0.08, 0.008, -0.9, 28))
			o.tail.append(O.cuvette(S, false, cx, cy, 0.07, 0.013, 0.9, 24))
			o.tail.append(O.cuvette(S, false, cx, cy, 0.03, 0.017, -0.9, 20, 0.006))
			o.lens.append(O.cuvette(S, false, cx, cy, 0.072, 0.018, -0.8, 28, 0.014))
			o.amber.append(A.applique(S, false, A.disque(cx, cy - 0.09, 0.03), 2, 12, A.BORD))
		elif q == "trois":
			var c := [_q(sg * hw * 0.5, ty + 0.05), _q(sg * hw * 0.92, ty + 0.05), _q(sg * hw * 0.92, ty - 0.1), _q(sg * hw * 0.5, ty - 0.1)]
			bloc_de_feu(S, o, c, 0.15, false)
			colonnes_de_feu(S, o, sg, 3, hw * 0.5, hw * 0.92, ty + 0.05, 0.15, 0.0, 0.06)
		elif q == "griffes":
			var c := [_q(sg * hw * 0.48, ty + 0.04), _q(sg * hw * 0.95, ty + 0.05), _q(sg * hw * 0.95, ty - 0.1), _q(sg * hw * 0.48, ty - 0.08)]
			bloc_de_feu(S, o, c, 0.15, false)
			colonnes_de_feu(S, o, sg, 3, hw * 0.5, hw * 0.94, ty + 0.04, 0.11, -0.015, 0.07)
		else:
			# barre ou enveloppe ; feuXi : bord intérieur du feu (Golf : bande qui file vers la plaque)
			var xi := hw * float(S.sh.get("feuXi", 0.5))
			var haut := 0.06 if q == "enveloppe" else 0.04
			var c := [_q(sg * xi, ty + 0.04), _q(sg * hw * 0.95, ty + haut), _q(sg * hw * 0.95, ty - 0.07), _q(sg * xi, ty - 0.07)]
			bloc_de_feu(S, o, c, 0.2 if q == "enveloppe" else 0.15, true)
			guides_de_feu(S, o, c)
		# feu de recul (éteint : réflecteur clair, surtout pas la matière des phares, qui s'allume la nuit) et clignotant
		# (orange) dans le bouclier
		var yr := S.gc + 0.3
		o.chrome.append(A.applique(S, false, A.quad([_q(sg * hw * 0.55, yr + 0.03), _q(sg * hw * 0.7, yr + 0.03), _q(sg * hw * 0.7, yr), _q(sg * hw * 0.55, yr)]), 3, 2, A.BORD))
		o.amber.append(A.applique(S, false, A.quad([_q(sg * hw * 0.85, yr + 0.04), _q(sg * hw * 0.95, yr + 0.04), _q(sg * hw * 0.95, yr + 0.005), _q(sg * hw * 0.85, yr + 0.005)]), 3, 2, A.BORD))
	# pas de garniture sur un hayon d'utilitaire : le bas du feu est dans le chambranle
	if str(S.car.get("cat", "")) != "pop" and str(S.car.get("body", "")) != "van":
		o.chrome.append(A.applique(S, false, A.quad([_q(-hw * 0.46, ty + 0.012), _q(hw * 0.46, ty + 0.012), _q(hw * 0.46, ty - 0.008), _q(-hw * 0.46, ty - 0.008)]), 14, 1, A.BORD))
	S.reperes["feu_arriere"] = Vector3(hw * 0.68, ty, S.z_bout(false, hw * 0.68, ty) - 0.02)
	var base := S.gc + 0.22
	VisageVoiture.jupe(S, o, false, S.gc + 0.1, 0.1)
	o.dark.append(A.applique(S, false, A.quad([_q(-hw * 0.9, base + 0.03), _q(hw * 0.9, base + 0.03), _q(hw * 0.84, base - 0.06), _q(-hw * 0.84, base - 0.06)]), 14, 2, 0.013))
	o.trim.append(A.applique(S, false, A.quad([_q(-hw * 0.88, base - 0.07), _q(hw * 0.88, base - 0.07), _q(hw * 0.88, base - 0.1), _q(-hw * 0.88, base - 0.1)]), 14, 1, A.BORD))


## Sortie d'échappement : embout chromé sous le pare-chocs (deux sur les sportives et le haut de gamme).
static func echappement(S: FormeCaisse, o: Dictionary) -> void:
	var ex := S.hw * 0.42
	S.reperes["ex_x"] = ex
	var cat := str(S.car.get("cat", ""))
	var xs := [-ex, ex] if cat == "sport" or cat == "prem" else [ex]
	if bool(S.car.get("ev", false)):
		return   # électrique : pas de sortie d'échappement
	var sorties := []      # retrouvées par Carrosserie.montrer_sortie quand la ligne est déposée
	for x: float in xs:
		var y := S.yfl(S.zr + 0.04) - 0.05
		o.chrome.append(GeoVoiture.cyz(0.04, 0.07, 14, Vector3(x, y, S.zr + 0.005)))
		o.dark.append(GeoVoiture.cyz(0.03, 0.08, 12, Vector3(x, y, S.zr + 0.006)))
		sorties.append_array([o.chrome[-1], o.dark[-1]])
	S.reperes["sorties"] = sorties


## Emplacements des plaques (sur la face, avec leur cadre sombre) : repères plaque_av / plaque_ar = [position, inclinaison].
static func plaques(S: FormeCaisse, o: Dictionary) -> void:
	# sous la calandre, qui la cacherait à moitié sur les nez bas (Mustang)
	var py_f := maxf(S.gc + 0.2, minf(S.gc + 0.33, float(S.reperes.get("bas_calandre", 9.0)) - 0.085))
	var py_r := (S.top(S.zr + 0.12) + S.yb(S.zr + 0.12)) / 2.0 + 0.03
	var pente := func(front: bool, y: float) -> float:
		return atan((S.z_bout(front, 0.1, y + 0.05) - S.z_bout(front, 0.1, y - 0.05)) / 0.1)
	# la plaque est plane : on la pose devant le point le plus avancé de la tôle sous son emprise
	var devant := func(front: bool, y: float) -> float:
		var z := -9.0 if front else 9.0
		var x := 0.0
		while x <= 0.27:
			for dy: float in [-0.06, 0.0, 0.06]:
				z = maxf(z, S.z_bout(true, x, y + dy)) if front else minf(z, S.z_bout(false, x, y + dy))
			x += 0.045
		return z
	# plaque descendue devant la prise d'air : elle passe devant ses lames (relief BORD)
	var relief := A.BORD + 0.005 if py_f < S.gc + 0.329 else 0.0
	S.reperes["plaque_av"] = [Vector3(0, py_f, float(devant.call(true, py_f)) + A.FOND + relief), float(pente.call(true, py_f))]
	S.reperes["plaque_ar"] = [Vector3(0, py_r, float(devant.call(false, py_r)) - A.FOND), float(pente.call(false, py_r))]
	o.dark.append(A.applique(S, true, A.quad([_q(-0.29, py_f + 0.07), _q(0.29, py_f + 0.07), _q(0.29, py_f - 0.07), _q(-0.29, py_f - 0.07)]), 4, 2, A.FOND / 2.0 + relief))
	o.dark.append(A.applique(S, false, A.quad([_q(-0.29, py_r + 0.07), _q(0.29, py_r + 0.07), _q(0.29, py_r - 0.07), _q(-0.29, py_r - 0.07)]), 4, 2, A.FOND / 2.0))
