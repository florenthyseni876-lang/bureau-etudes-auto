class_name CaisseVoiture
extends RefCounted
## Coque, habitacle, capot et vitres (js/44b-meca-carrosserie.js §5 à §8) : chaque caisse est un « loft », une suite de
## tranches arrondies balayées de l'arrière vers l'avant, avec des normales lissées. Les baies vitrées sont de vrais trous
## dans la tôle : on voit l'habitacle à travers le verre.


## Coque : tranches de la caisse ; au-dessus du capot l'anneau est ouvert (on y voit le moteur, capot levé).
static func coque(S: FormeCaisse) -> GeoVoiture:
	S.zs = S.tranches()
	S.n_tranches = S.zs.size()
	var anneaux := []
	for z in S.zs:
		# ouvert sous le capot (on y voit le moteur) et sous l'habitacle (on voit la planche de bord depuis la place du
		# conducteur ; écart volontaire : la version web ferme la caisse à hauteur de ceinture)
		var capot := z >= S.lid_lo - 0.0005 and z <= S.lid_hi + 0.0005
		var cabine := z > S.zrb + 0.01 and z < S.zc - 0.01
		anneaux.append(S.anneau(z, capot or cabine, cabine))
	var g := GeoVoiture.loft(anneaux, true)
	# aux deux bouts la section se réduit à un point : sa normale est mise à l'horizontale (vers l'avant ou l'arrière)
	var K: int = (anneaux[0].pts as PackedVector2Array).size()
	for j in K:
		g.n[j] = Vector3(0, 0, -1)
		g.n[(anneaux.size() - 1) * K + j] = Vector3(0, 0, 1)
	# bouchon : la dernière section n'est pas toujours un point (fente de 2 cm sur 17 à l'arrière de plusieurs modèles) ;
	# les deux sens de parcours, pour que la face visible soit la bonne quel que soit le bout
	for debut: int in [0, (anneaux.size() - 1) * K]:
		for j in range(1, K - 1):
			g.i.append_array([debut, debut + j, debut + j + 1, debut, debut + j + 1, debut + j])
	return g


## Habitacle : flanc, arrondi d'arête et toit bombé, du pied de lunette au pied du pare-brise (60 tranches).
static func habitacle(S: FormeCaisse) -> GeoVoiture:
	var anneaux := []
	var N := 60
	for k in N + 1:
		anneaux.append(S.anneau_habitacle(S.zrb + (S.zc - S.zrb) * (0.5 - 0.5 * cos(PI * k / N))))
	return GeoVoiture.loft(anneaux, true)


## Capot (ou capot arrière) : panneau bombé à deux nervures, en coordonnées de sa charnière (z − lid_lo, y − piv_y).
## Renvoie [dessus, dessous, longueur, hauteur de la charnière].
static func capot(S: FormeCaisse) -> Array:
	var h_len := S.lid_hi - S.lid_lo
	var piv_y := S.top(S.lid_lo)
	var ks := [-1.0, -0.78, -0.55, -0.4, -0.25, 0.0, 0.25, 0.4, 0.55, 0.78, 1.0]
	var bombe := float(S.sh.bombe)
	var forme_k := func(z: float, dy: float, largeur: float) -> Dictionary:
		var w := 0.62 * S.hw * S.end_f(z).x * largeur
		var y0 := S.top(z) + dy - piv_y
		var t := (z - S.lid_lo) / maxf(0.1, h_len)
		var fond := FormeCaisse.sstep(0.05, 0.3, t) * (1.0 - FormeCaisse.sstep(0.8, 1.0, t))
		var pts := PackedVector2Array()
		for k: float in ks:
			var nervure := 0.011 * fond * exp(-pow((absf(k) - 0.4) / 0.09, 2))
			pts.append(Vector2(k * w, y0 + 0.005 + bombe * (1.0 - k * k) - 0.012 * pow(absf(k), 4) + nervure))
		return {"z": z - S.lid_lo, "pts": pts, "ferme": false}
	var dessus := []
	var dessous := []
	for k in 17:
		var z := S.lid_lo + h_len * (k / 16.0)
		dessus.append(forme_k.call(z, 0.0, 1.0))
		dessous.append(forme_k.call(z, -0.035, 0.9))
	var dernier: Dictionary = forme_k.call(S.lid_hi, 0.0, 1.0)
	var rabat := PackedVector2Array()
	for q: Vector2 in dernier.pts:
		rabat.append(Vector2(q.x * 0.985, q.y - 0.05))
	dessus.append({"z": float(dernier.z) + 0.002, "pts": rabat, "ferme": false})
	# dessus : faces vers le haut ; dessous (doublure) : vers le bas
	return [GeoVoiture.loft(dessus, false), GeoVoiture.loft(dessous, true), h_len, piv_y]


# ═══════════ Vitres : pare-brise, lunette, vitres latérales, joints noirs (§8) ═══════════

## Bande de verre bombée suivant le toit, de za (bas) à zb (haut), décalée de `ecart` au-dessus de la tôle.
static func verre_axial(S: FormeCaisse, za: float, zb: float, ecart: float, marge: float) -> GeoVoiture:
	var fn := func(s: float, t: float) -> Vector3:
		var z := za + (zb - za) * s
		var g := S.gz(z)
		var reduc := FormeCaisse.sstep(0.0, 0.25, g.h)
		var a := maxf(0.08, lerpf(g.wg - 0.07, g.wt - 0.055, reduc) + marge)
		var x := a * (2.0 * t - 1.0)
		var pente := (S.roof_y(z + 0.01) - S.roof_y(z - 0.01)) / 0.02
		var k := sqrt(1.0 + pente * pente)
		return Vector3(x, S.dessus_y(g, x) + (ecart + 0.0045) * k, z)
	return GeoVoiture.nappe(14, 8, fn, Vector3.UP)


## Vitre latérale (grille suivant la courbure de l'habitacle).
static func verre_lateral(S: FormeCaisse, za: float, zb: float, sg: float, ecart: float, marge: float) -> GeoVoiture:
	var nz := maxi(4, roundi((za - zb) / 0.05))
	var fn := func(s: float, t: float) -> Vector3:
		var z := za + (zb - za) * s
		var g := S.gz(z)
		var y_b := S.ybw_z(z) - marge
		# le verre ne monte jamais au-dessus de l'arête du toit sur le côté (près des montants le toit redescend)
		var y_t := minf(minf(S.win_top(z) + marge, S.roof_y(z) - 0.02 + marge * 0.3), g.yW - 0.004)
		var y := y_b + (y_t - y_b) * t
		return Vector3(sg * (S.x_habitacle(g, y) + ecart), y, z)
	return GeoVoiture.nappe(nz, 5, fn, Vector3(sg, 0, 0))


## Cadre sombre autour d'une vitre (anneau sans panneau au milieu) ; cote(k, u, t) donne le point d'un côté.
static func anneau_de_cadre(cote: Callable, vers: Vector3, pas_par_cote: int) -> GeoVoiture:
	var N := pas_par_cote
	var total := 4 * (N + 1)
	var fn := func(s: float, t: float) -> Vector3:
		var i := mini(total - 1, roundi(s * total))
		var k := i / (N + 1)
		var u := float(i % (N + 1)) / N
		return cote.call(k, u, t)
	return GeoVoiture.nappe(total, 1, fn, vers)


static func cadre_axial(S: FormeCaisse, za: float, zb: float, ecart: float, marge: float) -> GeoVoiture:
	var dir := signf(za - zb)
	if dir == 0.0:
		dir = 1.0
	var zmin := minf(za, zb)
	var zmax := maxf(za, zb)
	var ar := func(z: float) -> float:
		var g := S.gz(z)
		return maxf(0.08, lerpf(g.wg - 0.07, g.wt - 0.055, FormeCaisse.sstep(0.0, 0.25, g.h)))
	var pt := func(x: float, z: float) -> Vector3:
		var g := S.gz(z)
		var pente := (S.roof_y(z + 0.01) - S.roof_y(z - 0.01)) / 0.02
		var k := sqrt(1.0 + pente * pente)
		return Vector3(x, S.dessus_y(g, x) + (ecart + 0.0045) * k, z)
	# marge vers l'intérieur mesurée le long du verre : sur une lunette presque droite, 3 cm de z feraient 15 cm de haut
	var raide := func(z: float) -> float:
		if marge > 0.0:
			return 1.0
		var pente := (S.roof_y(z + 0.01) - S.roof_y(z - 0.01)) / 0.02
		return 1.0 / sqrt(1.0 + pente * pente)
	var ka: float = raide.call(za)
	var kb: float = raide.call(zb)
	var cote := func(k: int, u: float, t: float) -> Vector3:
		var m := marge * t
		if k == 0:
			var z := za + dir * m * ka
			return pt.call((float(ar.call(za)) + m) * (2.0 * u - 1.0), z)
		if k == 1:
			var z := lerpf(za + dir * m * ka, zb - dir * m * kb, u)
			return pt.call(float(ar.call(clampf(z, zmin, zmax))) + m, z)
		if k == 2:
			var z := zb - dir * m * kb
			return pt.call((float(ar.call(zb)) + m) * (1.0 - 2.0 * u), z)
		var z := lerpf(zb - dir * m * kb, za + dir * m * ka, u)
		return pt.call(-(float(ar.call(clampf(z, zmin, zmax))) + m), z)
	return anneau_de_cadre(cote, Vector3.UP, 8)


static func cadre_lateral(S: FormeCaisse, za: float, zb: float, sg: float, ecart: float, marge: float) -> GeoVoiture:
	var dir := signf(za - zb)
	if dir == 0.0:
		dir = 1.0
	var pt := func(z: float, y: float) -> Vector3:
		return Vector3(sg * (S.x_habitacle(S.gz(z), y) + ecart), y, z)
	var haut := func(z: float) -> float:
		return minf(minf(S.win_top(z), S.roof_y(z) - 0.03), S.gz(z).yW - 0.006)
	var cote := func(k: int, u: float, t: float) -> Vector3:
		var m := marge * t
		if k == 0:
			var z0 := lerpf(za, zb, u)
			return pt.call(z0, S.ybw_z(z0) - m)
		if k == 1:
			return pt.call(zb - dir * m, lerpf(S.ybw_z(zb), float(haut.call(zb)), u))
		if k == 2:
			var z := lerpf(zb, za, u)
			return pt.call(z, float(haut.call(z)) + m * 0.5)
		return pt.call(za + dir * m, lerpf(float(haut.call(za)), S.ybw_z(za), u))
	return anneau_de_cadre(cote, Vector3(sg, 0, 0), maxi(6, roundi((za - zb) / 0.06)))


static func vitres(S: FormeCaisse, o: Dictionary) -> void:
	o.glass.append(verre_axial(S, S.zc - 0.03, S.zRf + 0.025, 0.0105, 0.0))
	o.glass.append(verre_axial(S, S.zRr - 0.025, S.zrb + 0.014, 0.0105, 0.0))
	o.dark.append(cadre_axial(S, S.zc - 0.012, S.zRf + 0.04, 0.0035, 0.025))
	o.dark.append(cadre_axial(S, S.zRr - 0.04, S.zrb + 0.012, 0.0035, 0.025))
	# bord émaillé noir sous le verre (pare-brise et lunette)
	o.dark.append(cadre_axial(S, S.zc - 0.03, S.zRf + 0.025, 0.0065, -0.04))
	o.dark.append(cadre_axial(S, S.zRr - 0.025, S.zrb + 0.014, 0.0065, -0.035))
	var pw := 0.11
	var segs := []
	var cur := S.zS
	for b in S.pilier_z:
		segs.append([cur, b + pw / 2.0])
		cur = b - pw / 2.0
	segs.append([cur, S.zE])
	for sg: float in [-1.0, 1.0]:
		o.dark.append(cadre_lateral(S, S.zS + 0.02, S.zE - 0.015, sg, 0.0085, 0.03))
		# montants noirs entre les vitres
		for k in segs.size() - 1:
			o.dark.append(verre_lateral(S, segs[k][1], segs[k + 1][0], sg, 0.0085, 0.0))
		for s: Array in segs:
			if float(s[0]) - float(s[1]) > 0.12:
				o.glass.append(verre_lateral(S, s[0], s[1], sg, 0.0135, 0.0))


## Mesure du lissage (pour les tests, comme lissage() de js/44b) : angle moyen et pire angle (degrés) entre les normales
## de deux sommets reliés par une arête, sur la coque et l'habitacle.
static func lissage(geos: Array) -> Dictionary:
	var somme := 0.0
	var nb := 0
	var pire := 0.0
	for g: GeoVoiture in geos:
		var vu := {}
		var k := 0
		while k < g.i.size():
			for e in 3:
				var a := g.i[k + e]
				var b := g.i[k + (e + 1) % 3]
				var cle := mini(a, b) * 1000000 + maxi(a, b)
				if vu.has(cle):
					continue
				vu[cle] = true
				if g.p[a].distance_to(g.p[b]) < 1e-6:
					continue
				var ang := rad_to_deg(acos(clampf(g.n[a].dot(g.n[b]), -1.0, 1.0)))
				somme += ang
				nb += 1
				pire = maxf(pire, ang)
			k += 3
	return {"moyenne": somme / maxf(1.0, nb), "pire": pire}
