class_name FlancsVoiture
extends RefCounted
## Flancs et dessus (js/44b §12) : joints de portes, poignées, rétroviseurs, bas de caisse, ourlets d'aile, baguettes,
## bourrelets (Galet), écopes (moteur central), trappe à carburant, joncs chromés, barres de toit, essuie-glaces.

const A := preload("res://scripts/voitures/appliques.gd")


## Jeu entre le bord d'une porte (ou le bas de caisse) et le passage de roue.
const JEU_ARCHE := 0.07


## Deux portes de chaque côté (4 ou 5 portes) : il faut un pied milieu ; sans lui, la voiture n'a qu'une porte par côté.
static func a_portes_arriere(S: FormeCaisse) -> bool:
	return int(S.car.get("doors", 5)) > 3 and not S.pilier_z.is_empty()


## Porte arrière coulissante (utilitaires et ludospaces) : elle s'ouvre par l'avant, sa poignée est donc à l'avant.
static func porte_coulissante(S: FormeCaisse) -> bool:
	return str(S.car.get("body", "")) == "van"


## Bord arrière de la porte arrière à la hauteur y : droit sous le montant, il contourne le passage de roue s'il le rencontre.
static func bord_porte_arriere(S: FormeCaisse, y: float) -> float:
	var R := S.arch_r(S.tR.rt) + JEU_ARCHE
	var montant: float = S.pilier_z[1] if S.pilier_z.size() > 1 else S.zE - 0.06
	var z := clampf(montant, S.arz + 0.15, S.arz + R)
	var dy := maxf(0.0, y - float(S.tR.rt)) / 0.97
	return maxf(z, S.arz + sqrt(maxf(0.0, R * R - dy * dy)))


## Repères des portes (bas, haut, coupes, poignées) : s'appuient sur la zone vitrée.
## Écarts voulus avec js/44b, où la porte arrière n'était pas fermée et sa poignée était côté charnières.
static func reperes_de_portes(S: FormeCaisse) -> void:
	var r := S.reperes
	r.sill = S.gc + 0.26
	r.door_top = S.hb - 0.02
	# la porte avant commence au pied du pare-brise, jamais dans le passage de roue (longs capots)
	r.dz0 = minf(S.afz - S.arch_r(S.tF.rt) - 0.1, S.zS + 0.3)
	var y_poignee := S.hb - 0.09
	if a_portes_arriere(S):
		r.d_rear = S.pilier_z[0]
		r.coupes = [r.dz0, r.d_rear, bord_porte_arriere(S, r.sill)]
		var arriere := float(r.d_rear) - 0.13 if porte_coulissante(S) else bord_porte_arriere(S, y_poignee) + 0.13
		r.poignees = [float(r.d_rear) + 0.13, arriere]
	else:
		r.d_rear = maxf(S.arz + S.arch_r(S.tR.rt) + JEU_ARCHE, float(r.dz0) - 1.2)
		r.coupes = [r.dz0, r.d_rear]
		r.poignees = [float(r.d_rear) + 0.13]


static func joints_de_portes(S: FormeCaisse, o: Dictionary) -> void:
	var r := S.reperes
	var sill: float = r.sill
	var haut: float = r.door_top
	var fin: float = r.coupes[-1]
	for sg: float in [-1.0, 1.0]:
		for z: float in [r.dz0, r.d_rear]:
			var pts := PackedVector3Array()
			for k in 7:
				pts.append(A.surface_flanc(S, sg, z, lerpf(sill, haut, k / 6.0), 0.0065))
			o.dark.append(GeoVoiture.tube(pts, 0.0028, 3))
		if a_portes_arriere(S):
			var bord := PackedVector3Array()
			for k in 25:
				var y := lerpf(sill, haut, k / 24.0)
				bord.append(A.surface_flanc(S, sg, bord_porte_arriere(S, y), y, 0.0065))
			o.dark.append(GeoVoiture.tube(bord, 0.0028, 3))
		var bas := PackedVector3Array()
		for k in 17:
			bas.append(A.surface_flanc(S, sg, lerpf(r.dz0, fin, k / 16.0), sill, 0.0065))
		o.dark.append(GeoVoiture.tube(bas, 0.0028, 3))


static func poignees(S: FormeCaisse, o: Dictionary) -> void:
	var y := S.hb - 0.09
	var cat := str(S.car.get("cat", ""))
	var chic := cat == "prem" or cat == "sport"
	var liste: Array = S.reperes.poignees
	if S.sh.get("poigneesAr", true) == false:
		liste = liste.slice(0, 1)
	for z: float in liste:
		for sg: float in [-1.0, 1.0]:
			var x := 0.0      # devant le pli et l'aile, sur toute la longueur de la poignée
			for dz: float in [-0.068, 0.0, 0.068]:
				for dy: float in [-0.012, 0.0, 0.012]:
					x = maxf(x, S.x_flanc(z + dz, y + dy))
			o.dark.append(GeoVoiture.ellipsoide(0.006, 0.03, 0.1, Vector3(sg * (x + 0.0005), y, z), 0.0, 10))
			(o.chrome if chic else o.trim).append(GeoVoiture.cyz(0.0085, 0.13, 8, Vector3(sg * (x + 0.0065), y, z)))
	S.reperes.poignee_z = S.reperes.poignees[0]


## Rétroviseurs : coque peinte fermée par un cadre noir, glace plate tournée vers le conducteur, répétiteur orange sur l'avant, pied effilé sur la porte.
static func retroviseurs(S: FormeCaisse, o: Dictionary) -> void:
	var mz := S.zS - 0.045
	while S.sh.has("vitre_ar") and S.win_top(mz) < S.ybw_z(mz) + 0.13:
		mz -= 0.01      # pas dans la pointe avant de la vitre
	var my := S.ybw + 0.078
	var z0 := mz - 0.036                       # plan du cadre
	for sg: float in [-1.0, 1.0]:
		var xb := S.side_x(mz, S.ybw + 0.02) - 0.008
		var xc := xb + 0.127
		var coeur := Vector3(sg * xc, my, mz)
		# contour : rectangle aux coins très ronds, un peu plus haut du côté de la porte
		var bord := func(a: float, k: float, z: float) -> Vector3:
			var u := signf(cos(a)) * pow(absf(cos(a)), 0.62)
			var v := signf(sin(a)) * pow(absf(sin(a)), 0.62)
			return Vector3(sg * (xc + 0.097 * u * k), my + (0.059 - 0.007 * u) * v * k, z)
		var coque := func(a: float, s: float) -> Vector3:
			return bord.call(a, pow(maxf(0.0, 1.0 - pow(s, 2.3)), 0.5), z0 + 0.088 * s)
		o.paint.append(_vers_dehors(GeoVoiture.nappe(22, 7, func(u: float, t: float) -> Vector3: return coque.call(TAU * u, t)), coeur))
		var cadre := [[1.0, 0.0], [0.985, -0.005], [0.91, -0.005], [0.885, 0.012]]
		o.dark.append(GeoVoiture.nappe(22, 3, func(u: float, t: float) -> Vector3:
			var q: Array = cadre[roundi(t * 3.0)]
			return bord.call(TAU * u, q[0], z0 + float(q[1])), Vector3.FORWARD))
		o.mirror.append(GeoVoiture.nappe(22, 2, func(u: float, t: float) -> Vector3:
			var q: Vector3 = bord.call(TAU * u, 0.893 * t, 0.0)
			return Vector3(q.x, q.y, z0 + 0.005 - (absf(q.x) - xc) * 0.07), Vector3.FORWARD))      # 4° vers le conducteur
		o.amber.append(_vers_dehors(GeoVoiture.nappe(12, 4, func(u: float, t: float) -> Vector3:
			var q: Vector3 = coque.call(lerpf(-0.3, -0.06, t), lerpf(0.28, 0.82, u))
			return q + (q - coeur).normalized() * 0.0015), coeur))
		# platine noire dans l'angle de la vitre, vue de dehors et de dedans : le pied s'y appuie
		for cote: float in [1.0, -1.0]:
			o.dark.append(GeoVoiture.nappe(6, 3, func(u: float, t: float) -> Vector3:
				var z := lerpf(S.zS + 0.03, mz - 0.062, u)
				var haut := minf(S.ybw + lerpf(0.1, 0.012, u * u), S.win_top(z) + 0.004)
				var y := lerpf(S.ybw - 0.006, maxf(haut, S.ybw + 0.004), t)
				return Vector3(sg * (S.side_x(z, y) + (0.0045 if cote > 0.0 else -0.0035)), y, z), Vector3(sg * cote, 0, 0)))
		var pied := PackedVector3Array([Vector3(sg * (xb - 0.014), S.ybw + 0.022, mz + 0.004), Vector3(sg * (xb + 0.018), S.ybw + 0.03, mz + 0.004), Vector3(sg * (xb + 0.062), my - 0.032, mz + 0.006)])
		o.paint.append(_vers_dehors(GeoVoiture.nappe(10, 2, func(u: float, t: float) -> Vector3:
			var k := roundi(t * 2.0)
			var a := TAU * u
			return pied[k] + Vector3(0, sin(a) * [0.021, 0.015, 0.015][k], cos(a) * [0.046, 0.034, 0.028][k])), (pied[0] + pied[2]) * 0.5))


## Retourne la pièce si ses faces regardent vers son milieu `c`.
static func _vers_dehors(g: GeoVoiture, c: Vector3) -> GeoVoiture:
	var s := 0.0
	for k in g.p.size():
		s += g.n[k].dot(g.p[k] - c)
	if s < 0.0:
		g.retourner()
	return g


## Galet II : bourrelets sur le bas des portes, panneau souple sombre à bulles carrées.
static func airbumps(S: FormeCaisse, o: Dictionary) -> void:
	if not S.sh.get("airbump", false):
		return
	var r := S.reperes
	var y0: float = float(r.sill) + 0.07
	var y1: float = float(r.sill) + 0.22
	var coupes: Array = r.coupes
	for sg: float in [-1.0, 1.0]:
		for zz: Array in [[float(r.dz0) - 0.06, float(r.d_rear) + 0.06], [float(r.d_rear) - 0.06, float(coupes[coupes.size() - 1]) + 0.08]]:
			var za: float = zz[0]
			var zb: float = zz[1]
			if za - zb < 0.3:
				continue
			var panneau := func(s2: float, t: float) -> Vector2:
				return Vector2(lerpf(za, zb, s2), lerpf(y0, y1, t))
			o.trim.append(A.applique_flanc(S, sg, panneau, 10, 3, 0.006))
			var nb := floori((za - zb - 0.1) / 0.12)
			for k in nb:
				var zc := za - 0.08 - k * 0.12
				var bulle := func(s2: float, t: float) -> Vector2:
					return Vector2(zc - s2 * 0.07, lerpf(y0 + 0.04, y1 - 0.04, t))
				o.dark.append(A.applique_flanc(S, sg, bulle, 1, 1, 0.014))


## Moteur central (Lacet, Alligator, Ciclone) : écope d'air sombre devant la roue arrière.
static func ecopes(S: FormeCaisse, o: Dictionary) -> void:
	if str(S.car.get("body", "")) != "mid":
		return
	# grande prise d'air entre la porte et la roue, garnie de lames, avec un jonc peint ; hors du bourrelet de l'aile
	var z1 := S.arz + S.arch_r(S.tR.rt) + 0.062
	var z0 := z1 + 0.25
	var yl := S.gc + 0.2
	# sous le pli d'épaule : à cheval dessus, la pièce se déchirait contre la tôle
	var yh := S.hb - 0.05
	for k in 4:
		var z := lerpf(z1, z0, k / 3.0)
		var large := 0.0
		var pli := yh
		for m in 41:
			var y := lerpf(yl + 0.1, S.hb - 0.05, m / 40.0)
			if S.x_flanc(z, y) > large + 0.0005:
				large = S.x_flanc(z, y)
				pli = y
		yh = minf(yh, pli - 0.022)
	yh = maxf(yh, yl + 0.2)
	for sg: float in [-1.0, 1.0]:
		var bord := func(s2: float, t: float) -> Vector2:
			var y := lerpf(lerpf(yh - 0.07, yh, s2), lerpf(yl + 0.14, yl + 0.03, s2), t)
			return Vector2(lerpf(z0 - 0.06 * t, z1, s2), y)
		o.dark.append(A.applique_flanc(S, sg, bord, 14, 18, 0.006))
		for k in range(1, 6):
			var t0 := k / 6.0
			o.trim.append(A.applique_flanc(S, sg, func(s2: float, t: float) -> Vector2:
				return bord.call(0.06 + 0.88 * s2, t0 + (t - 0.5) * 0.045), 6, 1, 0.014))
		o.paint.append(A.applique_flanc(S, sg, func(s2: float, t: float) -> Vector2:
			var q: Vector2 = bord.call(0.0, lerpf(-0.07, 1.07, s2))
			return Vector2(q.x + 0.018 - 0.03 * t, q.y), 12, 1, 0.02))


static func bas_de_caisse(S: FormeCaisse, o: Dictionary) -> void:
	var za: float = S.afz - S.arch_r(S.tF.rt) - 0.03
	var zb: float = S.arz + S.arch_r(S.tR.rt) + 0.03
	S.reperes.bas_de_caisse = Vector2(za, zb)
	var y0 := S.gc + 0.05
	var y1 := S.gc + (0.115 if not S.sh.has("protege") else float(S.sh.protege))   # SUV : bas de caisse protégé
	for sg: float in [-1.0, 1.0]:
		var fn := func(s: float, t: float) -> Vector3:
			var z := lerpf(za, zb, s)
			var y := lerpf(y0, y1, t)
			return Vector3(sg * (S.x_flanc(z, y) + 0.004), y, z)
		o.trim.append(GeoVoiture.nappe(24, 3, fn, Vector3(sg, 0, 0)))


## Ourlet d'aile autour de chaque passage de roue : peint, ou noir (sh.ailes_noires).
static func ourlets_de_roue(S: FormeCaisse, o: Dictionary) -> void:
	var noir := bool(S.sh.get("ailes_noires", false))
	var cible: Array = o.trim if noir else o.paint
	for r: Array in S.roues:
		var z0: float = r[0]
		var rt: float = r[1]
		var R := S.arch_r(rt)
		for sg: float in [-1.0, 1.0]:
			if S.sh.has("aile"):
				cible.append(aile_marquee(S, sg, z0, rt, R, S.sh.aile[0], S.sh.aile[1]))
				continue
			var pts := PackedVector3Array()
			for k in 2 * FormeCaisse.ARCHE + 1:
				pts.append(bord_d_arche(S, sg, z0, rt, R, k * PI * 0.5 / FormeCaisse.ARCHE, 0.0, 0.0015))
			cible.append(GeoVoiture.tube(pts, 0.014 if noir else 0.008, 6))


## Point du tour de roue à l'angle a, `dr` m au-delà du bord ; la tôle est mesurée un peu plus loin, où sa section est entière.
static func bord_d_arche(S: FormeCaisse, sg: float, z0: float, rt: float, R: float, a: float, dr: float, relief: float) -> Vector3:
	var loin := R + maxf(dr, 0.014)
	var c := cos(a) if sin(a) >= 0.0 else signf(cos(a))      # sous l'axe de la roue, le bord descend tout droit
	var x := S.x_flanc(z0 + loin * c, maxf(rt + loin * sin(a) * 0.97, S.gc + 0.06))
	return Vector3(sg * (x + relief), rt + (R + dr) * sin(a) * 0.97, z0 + (R + dr) * c)


## Aile marquée : bourrelet de `large` m et de `relief` m d'épaisseur autour de l'arche, rentré vers la roue.
static func aile_marquee(S: FormeCaisse, sg: float, z0: float, rt: float, R: float, large: float, relief: float) -> GeoVoiture:
	var profil := [Vector2(-0.006, -0.03), Vector2(-0.006, relief * 0.6), Vector2(0.004, relief), Vector2(large * 0.45, relief * 0.85), Vector2(large, 0.0005)]
	# chaque pied s'arrête au bas de la tôle, qui remonte vers les bouts
	var pied := func(cote: float) -> float:
		return -asin(clampf((rt - S.yfl(z0 + cote * (R + large)) - 0.035) / (R * 0.97), -0.4, 0.6))
	var a0: float = pied.call(1.0)
	var a1: float = PI - float(pied.call(-1.0))
	return GeoVoiture.nappe(32, 4, func(s: float, t: float) -> Vector3:
		# le bourrelet s'efface aux deux pieds
		var q: Vector2 = profil[roundi(t * 4.0)]
		var f := FormeCaisse.sstep(0.0, 0.16, minf(s, 1.0 - s))
		if q.y > 0.0:
			q.y *= lerpf(0.35, 1.0, f)
		if q.x > 0.0:
			q.x *= lerpf(0.4, 1.0, f)
		return bord_d_arche(S, sg, z0, rt, R, lerpf(a0, a1, s), q.x, q.y), Vector3(sg, 0, 0))


## Becquet dans le prolongement du toit (sh.becquet : longueur en m), au-dessus de la lunette.
static func becquet(S: FormeCaisse, o: Dictionary) -> void:
	var lg := float(S.sh.get("becquet", 0.0))
	if lg <= 0.0:
		return
	var z0 := S.zRr + 0.05
	var g := S.gz(z0)
	var pente := (S.roof_y(z0 + 0.03) - S.roof_y(z0 - 0.03)) / 0.06
	var profil := [Vector2(0.0, 0.002), Vector2(0.4, 0.012), Vector2(0.97, 0.012), Vector2(1.0, 0.0), Vector2(0.97, -0.012), Vector2(0.4, -0.03), Vector2(0.25, -0.05)]
	o.paint.append(GeoVoiture.nappe(16, 6, func(s: float, t: float) -> Vector3:
		var u := 2.0 * s - 1.0
		var q: Vector2 = profil[roundi(t * 6.0)]
		var x := u * g.wt * (0.97 - 0.05 * q.x)
		var recul := q.x * (lg + 0.05) * (1.0 - 0.25 * pow(absf(u), 3.0))
		return Vector3(x, S.dessus_y(g, x) - pente * recul + q.y, z0 - recul), Vector3.UP))


## Contour du hayon ou de la malle sur la face arrière, et joint au-dessus du pare-chocs.
static func ligne_de_hayon(S: FormeCaisse, o: Dictionary) -> void:
	if not S.sh.has("pare_chocs"):
		return
	var bas := S.haut_pare_chocs(false) + 0.05
	var haut := S.top(S.zr + 0.12) - 0.02
	var x := S.hw * (0.9 if str(S.car.get("body", "")) == "van" else 0.8)
	for sg: float in [-1.0, 1.0]:
		A.trait_sur_face(S, o.dark, false, Vector2(sg * x, bas), Vector2(sg * x, haut), 0.006, 0.006)
	A.trait_sur_face(S, o.dark, false, Vector2(-x, bas), Vector2(x, bas), 0.006, 0.006)
	if S.sh.get("tole_arriere", false):
		# portes battantes : joint au milieu du bas jusqu'au toit, poignée, charnières et nervures de tôle
		A.trait_sur_face(S, o.dark, false, Vector2(0.0, bas), Vector2(0.0, haut), 0.008, 0.006)
		o.trim.append(A.applique(S, false, A.quad([Vector2(-0.16, haut - 0.12), Vector2(-0.03, haut - 0.12), Vector2(-0.03, haut - 0.15), Vector2(-0.16, haut - 0.15)]), 3, 1, 0.022))
		var joint := PackedVector3Array()
		for k in 9:
			var z := S.z_le_long(S.zrb, S.zRr, k / 8.0)
			joint.append(S.point_dessus(0.0, z, 0.002))
		o.dark.append(GeoVoiture.tube(joint, 0.004, 4))
		for sg: float in [-1.0, 1.0]:
			for y: float in [bas + 0.12, haut - 0.1]:
				o.trim.append(A.applique(S, false, A.quad([Vector2(sg * (x - 0.06), y + 0.025), Vector2(sg * (x + 0.03), y + 0.025), Vector2(sg * (x + 0.03), y - 0.025), Vector2(sg * (x - 0.06), y - 0.025)]), 2, 1, 0.02))


## Baguette de protection le long de chaque porte (citadines et généralistes).
static func baguette_de_porte(S: FormeCaisse, o: Dictionary) -> void:
	var cat := str(S.car.get("cat", ""))
	# protections de porte : modèles anciens et utilitaires seulement
	if cat == "sport" or cat == "prem" or not (S.sh.get("lampe", {}).get("clair", false) or str(S.car.get("body", "")) == "van"):
		return
	var y: float = float(S.reperes.sill) + 0.2
	var portes := [[float(S.reperes.dz0), float(S.reperes.d_rear)]]
	if a_portes_arriere(S):
		portes.append([float(S.reperes.d_rear), bord_porte_arriere(S, y)])
	for sg: float in [-1.0, 1.0]:
		for p: Array in portes:
			var pts := PackedVector3Array()
			for k in 13:
				pts.append(A.surface_flanc(S, sg, lerpf(p[0] - 0.05, p[1] + 0.05, k / 12.0), y, 0.0035))
			o.trim.append(GeoVoiture.tube(pts, 0.011, 5))


## Utilitaire tôlé : rail de la porte latérale coulissante et grands panneaux emboutis à la place des vitres.
static func flancs_toles(S: FormeCaisse, o: Dictionary) -> void:
	if not S.sh.get("vitres_avant_seules", false):
		return
	var y := S.hb - 0.02
	var z0 := float(S.reperes.d_rear) - 0.04
	for sg: float in [-1.0, 1.0]:
		o.dark.append(A.applique_flanc(S, sg, func(s: float, t: float) -> Vector2: return Vector2(lerpf(S.arz + 0.35, S.zr + 0.32, s), y - 0.03 * t), 10, 1, 0.006))
		var fin := S.zRr + 0.12
		var milieu := lerpf(z0, fin, 0.5)
		for p: Array in [[z0 - 0.05, milieu + 0.05], [milieu - 0.05, fin]]:
			var cadre := PackedVector3Array()
			for k in 25:
				# contour arrondi du panneau
				var a := k / 24.0 * TAU
				var c := Vector2(signf(cos(a)) * pow(absf(cos(a)), 0.35), signf(sin(a)) * pow(absf(sin(a)), 0.35))
				var z := lerpf(p[1], p[0], c.x * 0.5 + 0.5)
				var yy := lerpf(S.ybw + 0.05, minf(S.gz(z).yW, S.roof_y(z)) - 0.12, c.y * 0.5 + 0.5)
				cadre.append(Vector3(sg * (S.x_habitacle(S.gz(z), yy) + 0.001), yy, z))
			o.paint.append(GeoVoiture.tube(cadre, 0.009, 5))


static func trappe_carburant(S: FormeCaisse, o: Dictionary) -> void:
	var z := maxf(S.zr + 0.4, S.arz - S.arch_r(S.tR.rt) - 0.2)
	var y := S.hb - 0.2
	var x := -S.x_flanc(z, y)
	S.reperes.carburant = Vector3(x, y, z)
	o.dark.append(GeoVoiture.cyx(0.074, 0.014, 20, Vector3(x + 0.001, y, z)))
	o.paint.append(GeoVoiture.cyx(0.066, 0.01, 20, Vector3(x - 0.017, y, z)))
	o.trim.append(GeoVoiture.bxg(0.012, 0.012, 0.03, Vector3(x - 0.034, y, z - 0.04)))


## Jonc chromé sous les vitres (sauf populaires) ; tout autour des vitres sur le haut de gamme.
static func baguettes(S: FormeCaisse, o: Dictionary) -> void:
	var cat := str(S.car.get("cat", ""))
	var jonc := str(S.sh.get("jonc_vitrage", ""))   # retouche Godot (CaractereVoitures)
	if cat == "pop" and jonc == "":
		return
	for sg: float in [-1.0, 1.0]:
		var pts := PackedVector3Array()
		for k in 17:
			var z := lerpf(S.zS + 0.02, S.zE - 0.02, k / 16.0)
			var yj := S.ybw_z(z) - 0.01
			pts.append(Vector3(sg * (S.x_habitacle(S.gz(z), yj) + 0.011), yj, z))
		o.chrome.append(GeoVoiture.tube(pts, 0.004, 4))
		if cat != "prem" and jonc != "tour":
			continue
		var haut := PackedVector3Array()
		for k in 25:
			var z := lerpf(S.zS + 0.03, S.zE - 0.03, k / 24.0)
			var y := minf(S.win_top(z), S.roof_y(z) - 0.03) + 0.02
			haut.append(Vector3(sg * (S.x_habitacle(S.gz(z), y) + 0.011), y, z))
		o.chrome.append(GeoVoiture.tube(haut, 0.0045, 4))


## Barres de toit des breaks et des SUV.
static func barres_de_toit(S: FormeCaisse, o: Dictionary) -> void:
	var body := str(S.car.get("body", ""))
	if body != "wagon" and body != "suv":
		return
	for sg: float in [-1.0, 1.0]:
		var pts := PackedVector3Array()
		for k in 15:
			var z := lerpf(S.zRf + 0.04, S.zRr + 0.06, k / 14.0)
			var g := S.gz(z)
			var bout := 0.0 if mini(k, 14 - k) < 1 else 1.0   # les deux bouts plongent dans leur pied
			pts.append(Vector3(sg * g.wt * 0.8, S.dessus_y(g, g.wt * 0.8) + (0.024 if bout > 0.0 else 0.0), z))
		o.trim.append(GeoVoiture.tube(pts, 0.012, 6))


## Essuie-glaces : bras et balais sur le pare-brise (le balai côté conducteur est à part : amovible) ; essuie-glace arrière.
static func essuie_glaces(S: FormeCaisse, o: Dictionary) -> void:
	var wz := S.zc - 0.03 + (S.zRf + 0.025 - (S.zc - 0.03)) * 0.1
	var g := S.gz(wz)
	var th := -atan((S.roof_y(wz + 0.02) - S.roof_y(wz - 0.02)) / 0.04)
	var aw := g.wt * 0.9
	var lg := aw * 0.78
	# grille d'auvent au pied du pare-brise, posée sur la tôle (elle ne doit pas flotter vue de l'habitacle)
	o.dark.append(GeoVoiture.bxg(aw * 2.0, 0.01, 0.1, Vector3(0, S.top(S.zc + 0.05) + 0.003, S.zc + 0.05)))
	for sg: float in [-1.0, 1.0]:
		var cx := sg * aw * 0.5
		var milieu := S.point_dessus(cx, wz, 0.028)
		(o.blade_d if sg > 0.0 else o.wiper).append(_balai(S, cx, lg, wz))
		o.wiper.append(GeoVoiture.tube(PackedVector3Array([Vector3(cx - sg * lg * 0.32, S.top(S.zc + 0.04) + 0.012, S.zc + 0.04), milieu + Vector3(0, 0.014, 0)]), 0.008, 4))
		S.reperes.essuie_glace = Vector3(aw * 0.5, milieu.y + 0.008, wz)
	S.reperes.angle_essuie_glace = th
	var body := str(S.car.get("body", ""))
	if body != "sedan" and body != "coupe" and body != "mid" and body != "rear" and not S.sh.get("tole_arriere", false):
		var rz := S.z_le_long(S.z_lun_haut, S.z_lun_bas, 0.8)
		o.wiper.append(_balai(S, 0.0, 0.36, rz))
		# bras court jusqu'à l'axe, au bas de la lunette
		var axe := S.point_dessus(0.0, S.z_le_long(S.z_lun_haut, S.z_lun_bas, 0.98), 0.014)
		o.wiper.append(GeoVoiture.tube(PackedVector3Array([axe, S.point_dessus(0.0, rz, 0.036)]), 0.007, 4))
		o.wiper.append(GeoVoiture.ellipsoide(0.022, 0.022, 0.022, axe, 0.0, 8))


## Balai d'essuie-glace : il épouse le bombé de la vitre (centré en cx, long de lg) ; lame, puis monture au-dessus.
static func _balai(S: FormeCaisse, cx: float, lg: float, z: float) -> GeoVoiture:
	var g := GeoVoiture.new()
	for couche: Array in [[0.0215, 0.008, 1.0], [0.0315, 0.0045, 0.94]]:
		var pts := PackedVector3Array()
		for k in 7:
			pts.append(S.point_dessus(cx + (k / 6.0 - 0.5) * lg * float(couche[2]), z, couche[0]))
		g.ajouter(GeoVoiture.tube(pts, couche[1], 5))
	return g


const PROFOND := 0.034       ## m : de quoi passer derrière le rebord d'une aile marquée (3 cm)
const PIED := 5              ## points de chaque pied droit d'un passage de roue, sous l'axe de la roue


## Coquilles de passage de roue (pare-boue en plastique noir) : l'intérieur de l'aile est sombre, comme sur une vraie voiture.
## Près du bord, la coquille suit la tôle par derrière, et ne se resserre qu'une fois le rebord de l'aile fini : si elle le croisait en pente douce, leurs
## facettes différentes dessineraient des dents de scie.
static func coquilles_de_roue(S: FormeCaisse, o: Dictionary) -> void:
	for r: Array in S.roues:
		var z0: float = r[0]
		var rt: float = r[1]
		var R := S.arch_r(rt)
		# contour : un pied droit, l'arrondi (points de la tôle, 1,4 cm en dedans), l'autre pied
		var contour: Array[Vector2] = []
		var bord: Array[Vector2] = []           # le même, au ras de la tôle
		var larg := PackedFloat32Array()        # demi-largeur de la tôle en face
		for bout: float in [1.0, -1.0]:
			var bas := minf(rt - 0.02, S.yfl(z0 + bout * (R + 0.026)) + 0.012)
			for k in PIED:
				var y := lerpf(bas, rt, float(k if bout > 0.0 else PIED - k - 1) / PIED)
				contour.append(Vector2(z0 + bout * (R - 0.014), y))
				bord.append(Vector2(z0 + bout * (R - 0.0015), y))
				# au ras du bas de caisse, la tôle s'arrondit vers le dedans : la coquille rentre avec elle
				larg.append(S.x_flanc(z0 + bout * (R + 0.014), maxf(y, S.gc + 0.06)) - S.hw * 0.07 * pow(clampf(1.0 - (y - bas) / 0.09, 0.0, 1.0), 2.0))
			if bout > 0.0:
				for k in FormeCaisse.ARCHE + 1:
					var a := PI * k / FormeCaisse.ARCHE
					var d := Vector2(cos(a), sin(a) * 0.97)
					contour.append(Vector2(z0, rt) + d * (R - 0.014))
					bord.append(Vector2(z0, rt) + d * (R - 0.0015))
					larg.append(absf(bord_d_arche(S, 1.0, z0, rt, R, a, 0.0, 0.0).x))
		var n := contour.size() - 1
		for sg: float in [-1.0, 1.0]:
			var x_in := sg * S.hw * 0.52
			var fn := func(s: float, t: float) -> Vector3:
				var k := roundi(s * n)
				var rang := roundi(t * 3.0)
				var q := bord[k] if rang >= 2 else contour[k]
				return Vector3(x_in if rang == 0 else sg * (larg[k] - [0.0, PROFOND + 0.002, PROFOND, 0.005][rang]), q.y, q.x)
			o.dark.append(GeoVoiture.nappe(n, 3, fn, Vector3(0, -1, 0)))
			# paroi intérieure (pare-boue) : ferme le vide de la caisse derrière la roue ; moyeu, freins et bras restent devant
			var y_bas := maxf(S.gc + 0.04, rt - R * 0.45)
			o.dark.append(GeoVoiture.nappe(n, 2, func(s: float, t: float) -> Vector3:
				var q := contour[roundi(s * n)]
				return Vector3(x_in, lerpf(minf(y_bas, q.y), q.y, t), q.x), Vector3(sg, 0, 0)))
