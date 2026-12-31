class_name PoupeVoiture
extends RefCounted
## Arrière de la voiture (js/44b §11) : feux (barre, enveloppe, verticaux, C, Y, ronds, trois colonnes, griffes) et leur
## retour sur l'aile, feux de recul, bouclier, sortie d'échappement, emplacements des plaques.

const A := preload("res://scripts/voitures/appliques.gd")
const O := preload("res://scripts/voitures/optiques.gd")


static func _q(a: float, b: float) -> Vector2:
	return Vector2(a, b)


## Bloc de feu : fond noir arrondi (ou feu rouge plein), et glace bombée qui continue sur l'aile sur `tour` m.
static func bloc_de_feu(S: FormeCaisse, o: Dictionary, c: Array, tour: float, plein: bool) -> void:
	var effile := [0.35, 0.75]
	o.dark.append(O.peau(S, false, c, 0.008, 0.003, 0.006, tour, effile))
	if plein:
		o.tail.append(O.peau(S, false, c, 0.0, 0.005, 0.014, tour, effile))
	o.lens.append(O.peau(S, false, c, 0.0, 0.007, 0.026, tour, effile))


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
	var sig := SignaturesVoiture.de(str(S.car.get("id", "")))
	var clair := bool((S.sh.get("lampe", {}) as Dictionary).get("clair", false))
	# bord intérieur des feux (la barre à diodes de la personnalisation s'y raccorde)
	var xi := hw * float({"verticale": 0.84, "rond": 0.64}.get(q, clampf(float(S.sh.get("feuXi", 0.5)), 0.4, 0.62)))
	S.reperes["feu_xi"] = xi
	# place des feux de recul selon la marque
	var variante := maxi(0, SignaturesVoiture.MARQUES.keys().find(SignaturesVoiture.marque(str(S.car.get("id", ""))))) % 3
	for sg: float in [-1.0, 1.0]:
		if sig.get("anneau", false):
			var cx := sg * hw * 0.72
			var cy := ty - 0.02
			o.chrome.append(O.cuvette(S, false, cx, cy, 0.08, 0.008, -0.9, 28))
			o.tail.append(O.cuvette(S, false, cx, cy, 0.07, 0.013, 0.9, 24))
			o.tail.append(O.cuvette(S, false, cx, cy, 0.03, 0.017, -0.9, 20, 0.006))
			o.lens.append(O.cuvette(S, false, cx, cy, 0.072, 0.018, -0.8, 28, 0.014))
			o.amber.append(A.applique(S, false, A.disque(cx, cy - 0.09, 0.03), 2, 12, A.BORD))
		elif S.sh.has("feux_ronds"):
			var deux := int(S.sh.feux_ronds) == 2
			for x: float in ([0.6, 0.83] if deux else [0.74]):
				var r := 0.056 if deux else 0.075
				var cx := sg * hw * x
				var cy := ty - 0.03
				o.dark.append(O.cuvette(S, false, cx, cy, r * 1.16, 0.008, -0.6, 28))
				o.tail.append(O.cuvette(S, false, cx, cy, r, 0.013, 0.9, 24))
				o.dark.append(O.cuvette(S, false, cx, cy, r * 0.62, 0.0155, 0.5, 20))
				o.tail.append(O.cuvette(S, false, cx, cy, r * 0.42, 0.018, -0.9, 18, 0.005))
				o.lens.append(O.cuvette(S, false, cx, cy, r * 1.04, 0.019, -0.8, 28, 0.013))
		elif q == "verticale":
			var c := [_q(sg * xi, ty + 0.06), _q(sg * hw * 0.97, ty + 0.06), _q(sg * hw * 0.97, ty - 0.38), _q(sg * xi, ty - 0.38)]
			bloc_de_feu(S, o, c, 0.0, clair)
			if clair:
				o.chrome.append(A.applique(S, false, A.quad([_q(c[0].x + sg * 0.014, ty - 0.2), _q(c[1].x - sg * 0.014, ty - 0.2), _q(c[1].x - sg * 0.014, ty - 0.26), _q(c[0].x + sg * 0.014, ty - 0.26)]), 3, 3, 0.02))
				for y: float in [ty - 0.06, ty - 0.13]:
					o.dark.append(O.lame(S, false, _q(c[0].x + sg * 0.012, y), _q(c[1].x - sg * 0.012, y), 0.006, 0.017, 0.017))
			else:
				O.traits(S, false, o.tail, c, sig.queue, 0.03, 0.016, 0.0, [], true)
		else:
			var tour := 0.2 if q == "enveloppe" else 0.15
			var c := [_q(sg * xi, ty + 0.04), _q(sg * hw * 0.95, ty + 0.05), _q(sg * hw * 0.95, ty - 0.08), _q(sg * xi, ty - 0.08)]
			if S.sh.has("feux_ar"):      # [bord intérieur, haut côté hayon, haut côté aile, bas côté aile, bas côté hayon] ; hauteurs depuis ty
				var f: Array = S.sh.feux_ar
				c = [_q(sg * hw * float(f[0]), ty + float(f[1])), _q(sg * hw * 0.95, ty + float(f[2])), _q(sg * hw * 0.95, ty + float(f[3])), _q(sg * hw * float(f[0]), ty + float(f[4]))]
			bloc_de_feu(S, o, c, tour, clair)
			if clair:
				guides_de_feu(S, o, c)
			else:
				var debout: bool = c[0].y - c[3].y > absf(c[1].x - c[0].x) * 1.3
				O.traits(S, false, o.tail, c, sig.queue, 0.03, 0.016, tour, [0.35, 0.75], debout)
		# feu de recul (éteint : réflecteur clair, surtout pas la matière des phares, qui s'allume la nuit) et clignotant
		# (orange) dans le bouclier
		var yr := S.gc + 0.3 if not S.sh.has("pare_chocs") else S.haut_pare_chocs(false) - (0.075 if S.sh.get("bas_face", "") != "simple" else 0.165)
		if clair or variante == 0:
			o.chrome.append(A.applique(S, false, A.quad([_q(sg * hw * 0.55, yr + 0.03), _q(sg * hw * 0.7, yr + 0.03), _q(sg * hw * 0.7, yr), _q(sg * hw * 0.55, yr)]), 3, 2, A.BORD))
		elif variante == 1:
			o.chrome.append(A.applique(S, false, A.quad([_q(sg * hw * 0.85, yr + 0.045), _q(sg * hw * 0.88, yr + 0.045), _q(sg * hw * 0.88, yr - 0.045), _q(sg * hw * 0.85, yr - 0.045)]), 1, 3, A.BORD))
		if clair:
			o.amber.append(A.applique(S, false, A.quad([_q(sg * hw * 0.85, yr + 0.04), _q(sg * hw * 0.95, yr + 0.04), _q(sg * hw * 0.95, yr + 0.005), _q(sg * hw * 0.85, yr + 0.005)]), 3, 2, A.BORD))
	if variante == 2 and not clair:   # un seul feu de recul, bas et central
		o.chrome.append(A.applique(S, false, A.quad([_q(-0.13, S.gc + 0.2), _q(0.13, S.gc + 0.2), _q(0.13, S.gc + 0.175), _q(-0.13, S.gc + 0.175)]), 6, 1, A.VERRE))
	if S.sh.get("barre", sig.get("barre", false)):
		var y := lerpf(ty + 0.04, ty - 0.08, float(sig.queue[0][1]))
		if S.sh.has("feux_ar"):
			xi = hw * float(S.sh.feux_ar[0])
			y = ty + (float(S.sh.feux_ar[1]) + float(S.sh.feux_ar[4])) / 2.0
		o.dark.append(A.applique(S, false, A.quad([_q(-xi - 0.01, y + 0.018), _q(xi + 0.01, y + 0.018), _q(xi + 0.01, y - 0.018), _q(-xi - 0.01, y - 0.018)]), 14, 1, A.FOND))
		A.trait_sur_face(S, o.tail, false, _q(-xi - 0.02, y), _q(xi + 0.02, y), 0.018, 0.016)
	# baguette chromée de malle : berlines et breaks des marques à calandre chromée
	if sig.cadre == "chrome" and str(S.car.get("body", "")) in ["sedan", "wagon"] and str(S.car.get("cat", "")) == "prem":
		o.chrome.append(A.applique(S, false, A.quad([_q(-hw * 0.46, ty + 0.012), _q(hw * 0.46, ty + 0.012), _q(hw * 0.46, ty - 0.008), _q(-hw * 0.46, ty - 0.008)]), 14, 1, A.BORD))
	S.reperes["feu_arriere"] = Vector3(hw * 0.68, ty, S.z_bout(false, hw * 0.68, ty) - 0.02)
	var base := S.gc + 0.22
	var bas := str(S.sh.get("bas_face", "large"))
	if bas == "sport":
		# diffuseur : fond sombre entre les sorties, quatre ailettes
		var w := hw * 0.62
		o.dark.append(O.peau(S, false, [_q(-w, base - 0.02), _q(w, base - 0.02), _q(w * 0.86, S.gc + 0.075), _q(-w * 0.86, S.gc + 0.075)], 0.0, 0.004, 0.01, 0.0, [], 0.02))
		for k in 5:
			var x := lerpf(-w * 0.66, w * 0.66, k / 4.0)
			o.trim.append(A.applique(S, false, A.quad([_q(x - 0.006, base - 0.04), _q(x + 0.006, base - 0.04), _q(x + 0.006, S.gc + 0.08), _q(x - 0.006, S.gc + 0.08)]), 1, 3, 0.045))
		return
	if bas == "fine" or bas == "basse":
		o.trim.append(A.applique(S, false, A.quad([_q(-hw * 0.6, base - 0.04), _q(hw * 0.6, base - 0.04), _q(hw * 0.54, base - 0.11), _q(-hw * 0.54, base - 0.11)]), 14, 2, 0.012))
		return
	if bas == "simple":
		var y := S.haut_pare_chocs(false) - 0.045 if S.sh.has("pare_chocs") else base + 0.1
		o.trim.append(A.applique(S, false, A.quad([_q(-hw * 0.97, y), _q(hw * 0.97, y), _q(hw * 0.97, y - 0.055), _q(-hw * 0.97, y - 0.055)]), 24, 2, 0.013))
		return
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


## Hauteur de la plaque avant : sous la calandre, au-dessus de l'arrondi du bas de bouclier.
static func hauteur_plaque(S: FormeCaisse) -> float:
	var y := maxf(S.gc + 0.25, minf(S.gc + 0.33, float(S.reperes.get("bas_calandre", 9.0)) - 0.08))
	return maxf(S.gc + 0.2, minf(y, S.haut_pare_chocs(true) - 0.08)) if S.sh.has("pare_chocs") else y


## Emplacements des plaques (sur la face, avec leur cadre sombre) : repères plaque_av / plaque_ar = [position, inclinaison].
static func plaques(S: FormeCaisse, o: Dictionary) -> void:
	# sous la calandre, qui la cacherait à moitié sur les nez bas (Appaloosa)
	var py_f := hauteur_plaque(S)
	var py_r := (S.top(S.zr + 0.12) + S.yb(S.zr + 0.12)) / 2.0 + 0.03
	if S.sh.get("plaque_basse", false):
		py_r = S.haut_pare_chocs(false) - 0.095      # plaque dans le pare-chocs
	for front: bool in [true, false]:
		var y := py_f if front else py_r
		var sens := 1.0 if front else -1.0
		var pente := clampf((S.z_bout(front, 0.1, y + 0.05) - S.z_bout(front, 0.1, y - 0.05)) / 0.1, -0.35, 0.35)
		# la plaque est plane : on la pose, inclinée comme la tôle, devant tout ce qui dépasse sous son emprise (tôle, calandre,
		# lames de prise d'air) ; `loin` et `pres` : le point le plus en avant et le plus en retrait, mesurés depuis son plan
		var loin := -INF
		var pres := INF
		for k in 7:
			for dy: float in [-0.075, -0.066, -0.033, 0.0, 0.033, 0.066, 0.075]:
				var e := sens * (S.z_bout(front, k * 0.049, y + dy) - dy * pente)
				loin = maxf(loin, e)
				pres = minf(pres, e)
		for g: GeoVoiture in o.chrome + o.dark + o.trim + o.get("paint", []).slice(2):
			var b := g.boite_englobante()
			if b.position.y > y + 0.07 or b.end.y < y - 0.07 or b.position.x > 0.29 or b.end.x < -0.29 or b.get_center().z * sens < 0.0:
				continue
			for p in g.p:
				if absf(p.x) < 0.29 and absf(p.y - y) < 0.07 and p.z * sens > absf(S.z_bout(front, absf(p.x), p.y)) - 0.02:
					loin = maxf(loin, sens * (p.z - (p.y - y) * pente))
		loin += 0.006
		S.reperes["plaque_av" if front else "plaque_ar"] = [Vector3(0, y, sens * loin), -atan(pente)]
		# support sombre : du dos de la plaque jusqu'à la tôle
		var ep := loin - pres + 0.004
		var support := GeoVoiture.boite(0.58, 0.14, ep)
		for k in support.p.size():
			var q := support.p[k]
			support.p[k] = Vector3(q.x, y + q.y, sens * (loin - ep * 0.5 + 0.002) + q.z + q.y * pente)
		support.calculer_normales()
		o.dark.append(support)
