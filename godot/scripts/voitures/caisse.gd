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
	for j in g.p.size():
		g.p[j] = sous_l_ourlet(S, g.p[j], -0.0005)
	g.normales_de_grille((anneaux[0].pts as PackedVector2Array).size(), true, 0.012, 0.007)
	if S.sh.has("pare_chocs"):
		# face avant et arrière au-dessus du pare-chocs : normale mesurée sur la tôle (les triangles y partent en éventail)
		for j in g.p.size():
			var v := g.p[j]
			var front := v.z > 0.0
			var d := S.zf - v.z if front else v.z - S.zr
			var av := float(S.sh.pare_chocs[0 if front else 2])
			if d >= av - 0.001 and d < av + 0.05 and v.y > S.haut_pare_chocs(front) + 0.03 and v.y < S.top(v.z) - 0.05:
				g.n[j] = AppliqueVoiture.normale(S, front, -1.0 if v.x < 0.0 else 1.0, S.dans_la_tole(front, absf(v.x), v.y))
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


## Aux montants d'un passage de roue, la dernière tranche de tôle, mesurée déjà dans l'arche, sort plus large que ses voisines : elle perçait l'ourlet de
## l'aile, et sa doublure aussi. Le point est tenu à `marge` m derrière la tôle d'à côté.
static func sous_l_ourlet(S: FormeCaisse, p: Vector3, marge: float) -> Vector3:
	for r: Array in S.roues:
		var R := S.arch_r(r[1])
		var d := p.z - float(r[0])
		if absf(absf(d) - R) < 0.03 and (absf(d) < R + 0.0005 or marge > 0.0) and p.y < float(r[1]) + R * 0.35:
			p.x = signf(p.x) * minf(absf(p.x), S.x_flanc(float(r[0]) + signf(d) * (R + 0.014), maxf(p.y, S.gc + 0.06)) - marge)
	return p


## Habitacle : flanc, arrondi d'arête et toit bombé, du pied de lunette au pied du pare-brise (60 tranches).
static func habitacle(S: FormeCaisse) -> GeoVoiture:
	var anneaux := []
	# lunette : tranches régulières le long du verre, avec une tranche exactement à chaque bord de la baie
	for z: float in [S.zrb, (S.zrb + S.z_lun_bas) * 0.5]:
		anneaux.append(S.anneau_habitacle(z))
	for k in 13:
		anneaux.append(S.anneau_habitacle(S.z_le_long(S.z_lun_haut, S.z_lun_bas, 1.0 - k / 12.0)))
	for k in range(1, 46):
		anneaux.append(S.anneau_habitacle(S.z_lun_haut + (S.zc - S.z_lun_haut) * sin(PI * 0.5 * k / 45.0)))
	return GeoVoiture.loft(anneaux, true)


## Hauteur du dessus du capot en (x, z), bombé et nervures compris : pour poser une pièce dessus.
static func hauteur_capot(S: FormeCaisse, x: float, z: float) -> float:
	var k := clampf(absf(x) / maxf(0.01, 0.62 * S.hw * S.end_f(z).x), 0.0, 1.0)
	return S.top(z) + 0.005 + _relief_capot(S, k, (z - S.lid_lo) / maxf(0.1, S.lid_hi - S.lid_lo))


## Bombé et nervure du capot : k = distance à l'axe (0 au milieu, 1 au bord), t = position dans la longueur (0 à la charnière).
static func _relief_capot(S: FormeCaisse, k: float, t: float) -> float:
	var fond := FormeCaisse.sstep(0.05, 0.3, t) * (1.0 - FormeCaisse.sstep(0.8, 1.0, t))
	var nervure := float(S.sh.get("nervure", 0.011)) * fond * exp(-pow((absf(k) - 0.4) / 0.09, 2))
	return float(S.sh.bombe) * (1.0 - k * k) - 0.012 * pow(absf(k), 4) + nervure


## Capot (ou capot arrière) : panneau bombé à deux nervures, en coordonnées de sa charnière (z − lid_lo, y − piv_y).
## Renvoie [dessus, dessous, longueur, hauteur de la charnière].
static func capot(S: FormeCaisse) -> Array:
	var h_len := S.lid_hi - S.lid_lo
	var piv_y := S.top(S.lid_lo)
	var ks := [-1.0, -0.78, -0.55, -0.4, -0.25, 0.0, 0.25, 0.4, 0.55, 0.78, 1.0]
	var forme_k := func(z: float, dy: float, largeur: float) -> Dictionary:
		var w := 0.62 * S.hw * S.end_f(z).x * largeur
		var y0 := S.top(z) + dy - piv_y
		var t := (z - S.lid_lo) / maxf(0.1, h_len)
		var pts := PackedVector2Array()
		for k: float in ks:
			pts.append(Vector2(k * w, y0 + 0.005 + _relief_capot(S, k, t)))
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
	if S.rear_lid:   # moteur arrière : ce bord-là donne sur la tôle, un second rabat ferme le jour sous le bombé
		var premier: Dictionary = forme_k.call(S.lid_lo, 0.0, 1.0)
		var bord := PackedVector2Array()
		for q: Vector2 in premier.pts:
			bord.append(Vector2(q.x * 0.985, q.y - 0.05))
		dessus.push_front({"z": -0.002, "pts": bord, "ferme": false})
	# dessus : faces vers le haut ; dessous (doublure) : vers le bas
	return [GeoVoiture.loft(dessus, false), GeoVoiture.loft(dessous, true), h_len, piv_y]


# ═══════════ Vitres : pare-brise, lunette, vitres latérales, joints noirs (§8) ═══════════

## Bande de verre bombée suivant le toit, de za (bas) à zb (haut), décalée de `ecart` au-dessus de la tôle.
static func verre_axial(S: FormeCaisse, za: float, zb: float, ecart: float, marge: float) -> GeoVoiture:
	var zz := PackedFloat32Array()
	for k in 15:
		zz.append(S.z_le_long(za, zb, k / 14.0))
	var fn := func(s: float, t: float) -> Vector3:
		var z := zz[roundi(s * 14.0)]
		var g := S.gz(z)
		var a := maxf(0.08, S.demi_vitre(g) + marge)
		return S.point_dessus(a * (2.0 * t - 1.0), z, ecart + 0.0045)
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
		y_t = maxf(y_t, y_b)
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
	var zmin := minf(za, zb)
	var zmax := maxf(za, zb)
	var ar := func(z: float) -> float:
		return S.demi_vitre(S.gz(z))
	var pt := func(x: float, z: float) -> Vector3: return S.point_dessus(x, z, ecart + 0.0045)
	# marge comptée le long du verre : sur une lunette presque droite, 3 cm de z feraient 15 cm de haut
	var bord_a := S.z_le_long(za, zb, 0.0, -marge)
	var bord_b := S.z_le_long(za, zb, 1.0, marge)
	var cote := func(k: int, u: float, t: float) -> Vector3:
		var m := marge * t
		var a := lerpf(za, bord_a, t)
		var b := lerpf(zb, bord_b, t)
		if k == 0:
			return pt.call((float(ar.call(za)) + m) * (2.0 * u - 1.0), a)
		if k == 1:
			var z := S.z_le_long(a, b, u)
			return pt.call(float(ar.call(clampf(z, zmin, zmax))) + m, z)
		if k == 2:
			return pt.call((float(ar.call(zb)) + m) * (1.0 - 2.0 * u), b)
		var z := S.z_le_long(a, b, 1.0 - u)
		return pt.call(-(float(ar.call(clampf(z, zmin, zmax))) + m), z)
	return anneau_de_cadre(cote, Vector3.UP, 8)


## Cadre sombre qui suit le contour exact de la vitre latérale (bas, bord arrière, haut), large de `marge` vers l'extérieur.
static func cadre_lateral(S: FormeCaisse, za: float, zb: float, sg: float, ecart: float, marge: float) -> GeoVoiture:
	var haut := func(z: float) -> float:
		return maxf(S.ybw_z(z), minf(minf(S.win_top(z), S.roof_y(z) - 0.03), S.gz(z).yW - 0.006))
	var n := maxi(8, roundi((za - zb) / 0.07))
	var pts := PackedVector2Array()
	for k in n + 1:
		var z := lerpf(za, zb, 0.5 - 0.5 * cos(PI * k / n))
		pts.append(Vector2(z, S.ybw_z(z)))
	for k in range(n, -1, -1):
		var z := lerpf(za, zb, 0.5 - 0.5 * cos(PI * k / n))
		pts.append(Vector2(z, float(haut.call(z))))
	var m := pts.size()
	return GeoVoiture.nappe(m, 1, func(s: float, t: float) -> Vector3:
		var k := roundi(s * m) % m
		var a := (pts[k] - pts[(k + m - 1) % m]).normalized()
		var b := (pts[(k + 1) % m] - pts[k]).normalized()
		# parcours : bas vers l'arrière, puis haut vers l'avant ; l'extérieur est du côté (−y, z) retourné
		var nrm := Vector2(-(a.y + b.y), a.x + b.x)
		nrm = nrm.normalized() if nrm.length() > 0.05 else Vector2(a.x, a.y)
		var q := pts[k] + nrm * marge * t
		return Vector3(sg * (S.x_habitacle(S.gz(q.x), q.y) + ecart), q.y, q.x), Vector3(sg, 0, 0))


static func vitres(S: FormeCaisse, o: Dictionary) -> void:
	o.glass.append(verre_axial(S, S.zc - 0.03, S.zRf + 0.025, 0.0105, 0.0))
	var lunette: bool = not S.sh.get("tole_arriere", false)
	if lunette:
		o.glass.append(verre_axial(S, S.z_lun_haut + 0.004, S.z_lun_bas - 0.002, 0.0105, 0.0))
	o.dark.append(cadre_axial(S, S.zc - 0.012, S.zRf + 0.04, 0.0035, 0.025))
	if lunette:
		o.dark.append(cadre_axial(S, S.z_lun_haut - 0.002, S.z_lun_bas, 0.0035, 0.025))
	# bord émaillé noir sous le verre (pare-brise et lunette)
	o.dark.append(cadre_axial(S, S.zc - 0.03, S.zRf + 0.025, 0.0065, -0.04))
	if lunette:
		o.dark.append(cadre_axial(S, S.z_lun_haut + 0.004, S.z_lun_bas - 0.002, 0.0065, -0.035))
	var pw := 0.11
	var segs := []
	var cur := S.zS
	for b in S.pilier_z:
		if b - pw / 2.0 <= S.zE:
			break
		segs.append([cur, b + pw / 2.0])
		cur = b - pw / 2.0
	segs.append([cur, S.zE])
	for sg: float in [-1.0, 1.0]:
		o.dark.append(cadre_lateral(S, S.zS + 0.004, S.zE - 0.004, sg, 0.0085, 0.02 if S.sh.has("vitre_ar") else 0.03))
		# montants noirs entre les vitres
		for k in segs.size() - 1:
			o.dark.append(verre_lateral(S, segs[k][1], segs[k + 1][0], sg, 0.0085, 0.0))
		for s: Array in segs:
			if float(s[0]) - float(s[1]) > 0.02:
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
