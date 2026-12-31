class_name PiecesTuning
extends RefCounted
## Géométrie des pièces de personnalisation (js/58 §3 : buildKit). La version web pose des boîtes à des points trouvés par
## lancer de rayons ; ici chaque pièce est modelée sur la forme exacte de la caisse (FormeCaisse) : becquets qui sortent de
## la tôle, ailerons profilés, élargisseurs qui fondent dans l'aile. Repère du modèle (origine au milieu, z vers l'avant).
##
## Chaque fonction ajoute ses GeoVoiture à un dictionnaire de listes par matière : `o.corps` (couleur de la caisse),
## `o.carbone`, `o.noir` (plastique), `o.metal` (embouts), `o.blanc` et `o.rouge` (diodes).

const A := preload("res://scripts/voitures/appliques.gd")


static func sorties() -> Dictionary:
	return {"corps": [], "carbone": [], "noir": [], "metal": [], "blanc": [], "rouge": []}


## Le coffre dépasse-t-il assez de la lunette pour porter un aileron (berlines, coupés) ? Sinon il va au bout du toit.
static func a_un_coffre(S: FormeCaisse) -> bool:
	return S.zrb - S.zr > 0.28


## Hauteur de la tôle (capot, coffre) en (x, z).
static func dessus(S: FormeCaisse, x: float, z: float) -> float:
	var r := S.demi_section(z)
	var xa := absf(x)
	var y := r[r.size() - 1].y
	for k in range(r.size() - 1, 0, -1):
		if r[k - 1].x >= xa and r[k].x <= xa:
			var dx := r[k - 1].x - r[k].x
			return lerpf(r[k].y, r[k - 1].y, (xa - r[k].x) / dx if dx > 0.0 else 0.0)
	return y


## Appui d'un aileron : {z, demi (demi-envergure), y: hauteur de la tôle en (x, z)}.
static func appui(S: FormeCaisse) -> Dictionary:
	if a_un_coffre(S):
		var z := S.zr + 0.13
		var bord := 0.0
		for q in S.demi_section(z):
			if q.y > dessus(S, 0.0, z) - 0.1:
				bord = maxf(bord, q.x)
		return {"z": z, "demi": minf(S.hw * 0.86, bord), "y": func(x: float, zz: float) -> float: return dessus(S, x, zz)}
	var zt := S.zRr + 0.09   # sur la tôle du toit, en avant de la découpe de la lunette
	var g := S.gz(zt)
	return {"z": zt, "demi": g.wt * 0.94, "y": func(x: float, zz: float) -> float:
		var gg := S.gz(maxf(zz, S.zRr + 0.01))
		return S.toit_y(gg, minf(absf(x), gg.wt))}


## Becquet posé sur la tôle : section fermée qui en sort à l'avant et s'arrête net à l'arrière ; il s'efface aux deux bouts.
static func becquet(S: FormeCaisse, recul: float, levee: float) -> GeoVoiture:
	var ap := appui(S)
	var demi: float = ap.demi
	var y0: Callable = ap.y
	# profil (recul depuis l'appui, hauteur au-dessus de la tôle de l'appui) : dessous, bord de fuite, dessus
	var prof := [Vector2(0.06, -0.02), Vector2(-recul * 0.5, -0.03), Vector2(-recul * 0.92, levee * 0.55 - 0.012), Vector2(-recul, levee),
		Vector2(-recul * 0.96, levee + 0.006), Vector2(-recul * 0.6, levee * 0.55 + 0.008), Vector2(-recul * 0.2, 0.012), Vector2(0.04, 0.003), Vector2(0.06, -0.02)]
	return _section_fermee(prof.size() - 1, 28, func(s: float, j: int) -> Vector3:
		var x := lerpf(-demi, demi, s)
		var bout := FormeCaisse.sstep(0.0, 0.14, minf(s, 1.0 - s))
		var q: Vector2 = prof[j]
		return Vector3(x, float(y0.call(x, ap.z)) + (q.y * bout if q.y > 0.0 else q.y) - 0.004 * (1.0 - bout), float(ap.z) + q.x * lerpf(0.5, 1.0, bout)))


## Tube de section quelconque (arêtes vives : chaque face a ses propres normales) : fn(s 0..1, sommet j) → Vector3.
static func _section_fermee(cotes: int, nu: int, fn: Callable) -> GeoVoiture:
	var g := GeoVoiture.new()
	var centre := Vector3.ZERO
	for j in cotes:
		centre += fn.call(0.5, j) / cotes
	for j in cotes:
		var face := GeoVoiture.nappe(nu, 1, func(s: float, t: float) -> Vector3:
			return (fn.call(s, j) as Vector3).lerp(fn.call(s, j + 1), t))
		var milieu: Vector3 = ((fn.call(0.5, j) as Vector3) + (fn.call(0.5, j + 1) as Vector3)) * 0.5
		var a: Vector3 = fn.call(0.5, j)
		var b: Vector3 = fn.call(0.5, j + 1)
		var axe: Vector3 = (fn.call(0.6, j) as Vector3) - (fn.call(0.4, j) as Vector3)
		var normale := axe.cross(b - a)
		if normale.dot(milieu - centre) < 0.0:
			normale = -normale
		face.orienter(normale.normalized())
		g.ajouter(face)
	return g


## Plan d'aileron : profil d'aile (dessus creusé, dessous bombé : il pousse vers le bas), envergure 2 × demi, centré en pos.
static func plan(demi: float, corde: float, ep: float, incidence: float, pos: Vector3) -> GeoVoiture:
	var pts := []
	var n := 12
	for k in n + 1:   # dessus, du bord d'attaque au bord de fuite
		var t := float(k) / n
		pts.append(Vector2(t, 0.35 * ep / corde * sin(PI * pow(t, 0.7)) - 0.06 * sin(PI * t)))
	for k in range(n - 1, -1, -1):   # dessous
		var t := float(k) / n
		pts.append(Vector2(t, -0.65 * ep / corde * sin(PI * pow(t, 0.6)) - 0.06 * sin(PI * t)))
	var ca := cos(incidence)
	var sa := sin(incidence)
	var anneaux := []
	for x: float in [-demi, demi]:
		var a := PackedVector2Array()
		for q: Vector2 in pts:
			var u := (q.x - 0.5) * corde
			var v := q.y * corde
			a.append(Vector2(u * ca - v * sa, u * sa + v * ca))
		anneaux.append({"z": x, "pts": a, "ferme": true})
	var g := GeoVoiture.loft(anneaux, true)
	# (u vers l'arrière, v vers le haut, envergure) → repère de la voiture
	g.transformer(Transform3D(Basis(Vector3(0, 0, -1), Vector3.UP, Vector3.RIGHT), pos))
	return g


## Plaque verticale (dérive, support, ailette) de profil quelconque dans le plan (z, y), épaisseur e.
static func plaque(profil: PackedVector2Array, x: float, e: float) -> GeoVoiture:
	var g := GeoVoiture.new()
	var tri := Geometry2D.triangulate_polygon(profil)
	for sg: float in [-1.0, 1.0]:
		var f := GeoVoiture.new()
		for q in profil:
			f.p.append(Vector3(x + sg * e * 0.5, q.y, q.x))
		f.i.append_array(tri)
		f.calculer_normales()
		f.orienter(Vector3(sg, 0, 0))
		g.ajouter(f)
	var centre := Vector2.ZERO
	for q in profil:
		centre += q / profil.size()
	for k in profil.size():
		var a := profil[k]
		var b := profil[(k + 1) % profil.size()]
		var d := (a + b) * 0.5 - centre
		g.ajouter(GeoVoiture.nappe(1, 1, func(s: float, t: float) -> Vector3:
			var q := a.lerp(b, s)
			return Vector3(x + (t - 0.5) * e, q.y, q.x), _normale_bord(a, b, d)))
	return g


static func _normale_bord(a: Vector2, b: Vector2, dehors: Vector2) -> Vector3:
	var t := b - a
	var n := Vector2(-t.y, t.x)
	if n.dot(dehors) < 0.0:
		n = -n
	return Vector3(0, n.y, n.x).normalized()


# ═══════════ Ailerons et becquets ═══════════

static func aileron(S: FormeCaisse, id: String, o: Dictionary) -> void:
	var coffre := a_un_coffre(S)
	match id:
		"sp1":
			o.carbone.append(becquet(S, 0.11, 0.022))
		"sp4":
			o.corps.append(becquet(S, 0.17, 0.075 if coffre else 0.055))
		"sp2":
			_aile_sur_pieds(S, o, 0.17 if coffre else 0.13, 0.25, false)
		"sp3":
			_aile_sur_pieds(S, o, 0.3 if coffre else 0.26, 0.33, true)


static func _aile_sur_pieds(S: FormeCaisse, o: Dictionary, h: float, corde: float, course: bool) -> void:
	var ap := appui(S)
	var z: float = ap.z
	var y0: float = (ap.y as Callable).call(0.0, z)
	var demi := minf(S.hw * 0.88, float(ap.demi) + (0.1 if course else 0.05))
	var zw := z - 0.07   # le plan est un peu en arrière de ses pieds
	o.carbone.append(plan(demi, corde, corde * 0.13, -0.16 if course else -0.1, Vector3(0, y0 + h, zw)))
	if course:   # second volet, plus relevé
		o.carbone.append(plan(demi, 0.12, 0.014, -0.5, Vector3(0, y0 + h + 0.075, zw - corde * 0.5 - 0.02)))
	for sg: float in [-1.0, 1.0]:
		var x := sg * float(ap.demi) * 0.55
		var yb: float = (ap.y as Callable).call(x, z)
		var ybr: float = minf(yb, (ap.y as Callable).call(x, z - 0.05))
		var bas := ybr - 0.015
		o.noir.append(plaque(PackedVector2Array([Vector2(z + 0.06, yb - 0.01), Vector2(z - 0.05, bas), Vector2(zw - 0.055, y0 + h - 0.012), Vector2(zw + 0.05, y0 + h - 0.012)]), x, 0.014))
		o.noir.append(GeoVoiture.bxg(0.05, 0.012, 0.14, Vector3(x, (yb + ybr) * 0.5 + 0.004, z + 0.005), Vector3(-atan((yb - ybr) / 0.05), 0, 0)))
		# dérives aux deux bouts
		var hd := 0.19 if course else 0.12
		var av := zw + corde * 0.55
		var ar := zw - corde * (0.95 if course else 0.62)
		var y1 := y0 + h
		o.corps.append(plaque(PackedVector2Array([Vector2(av, y1 - hd * 0.3), Vector2(av - 0.05, y1 + hd * 0.38), Vector2(ar, y1 + hd * 0.62), Vector2(ar, y1 - hd * 0.15), Vector2(ar + corde * 0.4, y1 - hd * 0.45)]), sg * (demi + 0.004), 0.009))


# ═══════════ Boucliers, bas de caisse, diffuseur ═══════════

## z de la face avant (ou arrière) à la hauteur y, |x| ramené dans la tôle.
static func _face(S: FormeCaisse, avant: bool, x: float, y: float) -> float:
	var q := S.dans_la_tole(avant, absf(x), y)
	return S.z_bout(avant, q.x, q.y)


static func bouclier_avant(S: FormeCaisse, id: String, o: Dictionary) -> void:
	var course := id == "fr2"
	var y := S.gc + 0.075
	var demi := minf(S.hw * (0.93 if course else 0.88), _demi_bouclier(S, y + 0.03) - 0.012)
	var sortie := 0.085 if course else 0.05
	# lame : suit le contour du bouclier, bord d'attaque aminci, bouts relevés
	var ys := y + 0.06
	var prof := [Vector2(-0.16, -0.012), Vector2(0.0, -0.014), Vector2(1.0, -0.006), Vector2(1.0, 0.002), Vector2(0.0, 0.012), Vector2(-0.16, 0.012), Vector2(-0.16, -0.012)]
	o.carbone.append(_section_fermee(prof.size() - 1, 36, func(s: float, j: int) -> Vector3:
		var x := lerpf(-demi, demi, s)
		var q: Vector2 = prof[j]
		var bout := FormeCaisse.sstep(0.0, 0.1, minf(s, 1.0 - s))
		return Vector3(x, y + q.y + 0.03 * (1.0 - bout), _face(S, true, x, ys) + (q.x * sortie * lerpf(0.45, 1.0, bout) if q.x > 0.0 else q.x))))
	# jupe sombre entre la lame et le bouclier
	o.noir.append(GeoVoiture.nappe(28, 1, func(s: float, t: float) -> Vector3:
		var x := lerpf(-demi * 0.97, demi * 0.97, s)
		return Vector3(x, lerpf(y, ys + 0.03, t), _face(S, true, x, ys) + 0.006), Vector3(0, 0, 1)))
	if not course:
		return
	for sg: float in [-1.0, 1.0]:
		# prises d'air latérales cerclées de carbone
		var yp := S.gc + 0.2
		var c := [Vector2(sg * S.hw * 0.5, yp + 0.055), Vector2(sg * S.hw * 0.82, yp + 0.075), Vector2(sg * S.hw * 0.84, yp - 0.05), Vector2(sg * S.hw * 0.56, yp - 0.055)]
		var cadre := A.elargi(c, 0.014)
		o.carbone.append(A.applique(S, true, A.quad(cadre), 8, 4, A.SAILLIE))
		o.carbone.append(A.chant(S, true, cadre, A.SAILLIE))
		o.noir.append(A.applique(S, true, A.quad(c), 8, 4, A.SAILLIE + 0.01))
		for k in 2:   # ailettes horizontales dans la prise d'air
			var ya := yp + 0.02 - k * 0.04
			o.carbone.append(A.applique(S, true, A.quad([Vector2(sg * S.hw * 0.52, ya + 0.004), Vector2(sg * S.hw * 0.82, ya + 0.009), Vector2(sg * S.hw * 0.82, ya + 0.001), Vector2(sg * S.hw * 0.52, ya - 0.004)]), 6, 1, A.SAILLIE + 0.016))
		# « canards » : petits volets relevés sur l'angle du bouclier
		for k in 2:
			var yc := S.gc + 0.3 + k * 0.085
			# entre l'angle du bouclier et le passage de roue : plus courts quand le porte-à-faux l'est
			var fin := S.afz + S.arch_r(S.tF.rt) + 0.035
			var z0 := maxf(S.zf - 0.22 - k * 0.03, minf(S.zf - 0.1, fin + 0.15))
			o.carbone.append(_volet(S, sg, z0, yc, minf(0.24, z0 - fin), 0.055, 0.05))


## Demi-largeur du bouclier avant à la hauteur y, entre le passage de roue et le nez : la lame ne dépasse pas de la tôle.
static func _demi_bouclier(S: FormeCaisse, y: float) -> float:
	var x := 0.0
	var fin := S.afz + S.arch_r(S.tF.rt) + 0.03
	for k in 7:
		var z := lerpf(fin, S.zf - 0.05, k / 6.0)
		x = maxf(x, S.x_flanc(z, maxf(y, S.yfl(z) + 0.02)))
	return x


## Volet fin accroché au flanc : longueur le long de z, saillie, relevé vers l'arrière.
static func _volet(S: FormeCaisse, sg: float, z0: float, y: float, longueur: float, saillie: float, relevee: float) -> GeoVoiture:
	var g := GeoVoiture.new()
	for face: float in [-1.0, 1.0]:
		g.ajouter(GeoVoiture.nappe(8, 2, func(s: float, t: float) -> Vector3:
			var z := z0 - s * longueur
			var yy := y + relevee * s * s + face * 0.003
			return Vector3(sg * (S.x_flanc(z, yy) - 0.004 + t * saillie * sqrt(maxf(0.0, sin(PI * minf(1.0, 0.15 + s * 0.85))))), yy, z), Vector3(0, face, 0)))
	return g


static func jupes(S: FormeCaisse, id: String, o: Dictionary) -> void:
	var course := id == "sk2"
	var b: Vector2 = S.reperes.bas_de_caisse
	var y := S.gc
	var sortie := 0.062 if course else 0.042
	# section (saillie depuis la tôle, hauteur au-dessus du bas de caisse)
	var prof := [Vector2(0.003, 0.17), Vector2(sortie * 0.72, 0.1), Vector2(sortie, 0.055), Vector2(sortie, 0.03), Vector2(-0.05, 0.02), Vector2(0.003, 0.17)]
	for sg: float in [-1.0, 1.0]:
		var fn := func(s: float, j: int) -> Vector3:
			var z := lerpf(b.x - 0.02, b.y + 0.02, s)
			var q: Vector2 = prof[j]
			var bout := FormeCaisse.sstep(-0.02, 0.12, minf(s, 1.0 - s))
			var yy := y + q.y * lerpf(0.75, 1.0, bout)
			return Vector3(sg * (S.x_flanc(z, maxf(yy, S.yb(z) + 0.03)) + (q.x * lerpf(0.3, 1.0, bout) if q.x > 0.0 else q.x)), yy, z)
		(o.carbone if course else o.corps).append(_section_fermee(prof.size() - 1, 24, fn))
		if course:   # lame inférieure et ailette devant la roue arrière
			var lame := [Vector2(-0.04, 0.026), Vector2(sortie + 0.035, 0.022), Vector2(sortie + 0.035, 0.014), Vector2(-0.04, 0.012), Vector2(-0.04, 0.026)]
			o.noir.append(_section_fermee(4, 16, func(s: float, j: int) -> Vector3:
				var z := lerpf(b.x - 0.1, b.y + 0.05, s)
				var q: Vector2 = lame[j]
				return Vector3(sg * (S.x_flanc(z, y + 0.09) + q.x), y + q.y, z)))
			var xe := sg * (S.x_flanc(b.y + 0.15, y + 0.09) + sortie + 0.03)
			o.noir.append(plaque(PackedVector2Array([Vector2(b.y + 0.3, y + 0.02), Vector2(b.y + 0.06, y + 0.02), Vector2(b.y + 0.06, y + 0.12), Vector2(b.y + 0.12, y + 0.12)]), xe, 0.008))


## `insert` : haut de l'insert sombre d'origine du bouclier (haut_d_insert) ; le cadre le recouvre s'il dépasse un peu.
static func diffuseur(S: FormeCaisse, id: String, o: Dictionary, insert := 0.0) -> void:
	var course := id == "rr2"
	var demi := S.hw * (0.62 if course else 0.5)
	var haut := 0.15 if course else 0.115
	var y := S.gc - 0.005
	# ni sur la plaque, quand elle est dans le bouclier
	haut = clampf(minf(insert - y - 0.035, float(S.reperes.plaque_ar[0].y) - 0.078 - 0.042 - y), haut, haut + 0.09)
	var bord := func(x: float) -> float: return _face(S, false, x, S.gc + haut + 0.02)
	# fond sombre : habille le dessous puis la face du bouclier, à 1,2 cm de la tôle
	var y_bout := S.yfl(S.zr + 0.04) + 0.02
	o.noir.append(GeoVoiture.nappe(16, 5, func(s: float, t: float) -> Vector3:
		var x := lerpf(-demi, demi, s)
		var z := lerpf(S.zr + 0.36, S.zr + 0.04, t)
		return Vector3(x, S.yfl(z) - 0.014, z), Vector3(0, -1, 0)))
	o.noir.append(GeoVoiture.nappe(16, 5, func(s: float, t: float) -> Vector3:
		var x := lerpf(-demi, demi, s)
		var yy := lerpf(y_bout - 0.034, y + haut + 0.03, t)
		return Vector3(x, yy, minf(S.zr + 0.04, _face(S, false, x, maxf(yy, y_bout)) - 0.012)), Vector3(0, 0, -1)))
	# cadre qui ferme le haut et les côtés contre le bouclier
	o.carbone.append(_section_fermee(4, 20, func(s: float, j: int) -> Vector3:
		var x := lerpf(-demi - 0.02, demi + 0.02, s)
		var q: Vector2 = [Vector2(0.05, 0.022), Vector2(-0.034, 0.022), Vector2(-0.04, 0.002), Vector2(0.05, 0.0), Vector2(0.05, 0.022)][j]
		return Vector3(x, y + haut + 0.02 + q.y, float(bord.call(x)) + q.x)))
	var n := 7 if course else 5
	for k in n:
		var x := lerpf(-demi, demi, float(k) / (n - 1))
		var zb: float = float(bord.call(x)) - 0.03
		o.carbone.append(plaque(PackedVector2Array([Vector2(S.zr + 0.34, y + 0.022), Vector2(S.zr + 0.3, y - 0.01), Vector2(zb - 0.01, y + (0.0 if course else 0.02)), Vector2(zb - 0.012, y + haut + 0.02), Vector2(S.zr + 0.16, y + 0.02 + haut * 0.3)]), x, 0.009))


# ═══════════ Ailes élargies ═══════════

## Élargisseurs : la tôle s'évase autour de chaque roue de `large` m, puis se retourne vers l'intérieur.
## `feux` : boîtes des optiques (boites_de_feux) ; l'évasement s'arrête avant elles.
static func ailes(S: FormeCaisse, id: String, large: float, o: Dictionary, feux: Array[AABB] = []) -> void:
	var kit := id == "ar2"
	var etendue := 0.13 if kit else 0.07
	for r: Array in S.roues:
		var z0: float = r[0]
		var rt: float = r[1]
		var R := S.arch_r(rt) - 0.002
		var plafond := minf(S.hb, S.top(z0)) - 0.05   # l'évasement s'arrête sous le bord du capot
		for sg: float in [-1.0, 1.0]:
			var libre := _place_autour(S, z0, rt, R, etendue, plafond, feux.filter(func(b: AABB) -> bool: return b.get_center().x * sg > 0.0))
			var pt := func(s: float, e: float, relief: float) -> Vector3:   # e : distance au bord du passage de roue
				var a := lerpf(-0.1, PI + 0.1, s)
				var rad := R + e * libre[roundi(s * 40.0)]
				var z := z0 + rad * cos(a)
				var y := maxf(maxf(S.gc + 0.05, S.yfl(z) + 0.025), rt + rad * sin(a) * 0.97)
				return Vector3(sg * (S.x_flanc(clampf(z, S.zr + 0.06, S.zf - 0.06), minf(y, S.hb - 0.03)) + relief), y, z)
			var saillie := large + 0.012
			o.corps.append(GeoVoiture.nappe(40, 6, func(s: float, t: float) -> Vector3:
				var profil := pow(t, 1.6) if not kit else (0.012 / saillie if t < 0.01 else lerpf(0.35, 1.0, pow(t, 0.8)))
				return pt.call(s, etendue * (1.0 - t), 0.002 + saillie * profil), Vector3(sg, 0.0, 0.0)))
			if kit:   # le kit large est une pièce rapportée : tranche nette et vis
				o.corps.append(GeoVoiture.nappe(40, 1, func(s: float, t: float) -> Vector3:
					return pt.call(s, etendue, lerpf(-0.004, 0.002 + saillie * 0.36, t)), Vector3.UP))
				for k in 7:
					var p: Vector3 = pt.call((k + 0.5) / 7.0, etendue * 0.78, 0.002 + saillie * 0.55)
					o.noir.append(GeoVoiture.cyx(0.011, 0.012, 8, p))
			o.noir.append(GeoVoiture.nappe(40, 1, func(s: float, t: float) -> Vector3:   # retour intérieur
				return pt.call(s, -0.001, lerpf(0.002 + saillie, -0.05, t)), Vector3(0, -1, 0)))


## Part de l'évasement qui tient à chaque angle de l'arche (41 valeurs, 0,2 à 1) : sous le bord du capot, à côté des feux.
static func _place_autour(S: FormeCaisse, z0: float, rt: float, R: float, etendue: float, plafond: float, feux: Array) -> PackedFloat32Array:
	var brut := PackedFloat32Array()
	for k in 41:
		var a := lerpf(-0.1, PI + 0.1, k / 40.0)
		var f := clampf(((plafond - rt) / (0.97 * maxf(0.05, sin(a))) - R) / etendue, 0.2, 1.0)
		while f > 0.2 and feux.any(func(b: AABB) -> bool:
				var q := Vector2(z0 + (R + etendue * f) * cos(a), maxf(S.gc + 0.05, rt + (R + etendue * f) * sin(a) * 0.97))
				return q.x > b.position.z - 0.012 and q.x < b.end.z + 0.012 and q.y > b.position.y - 0.012 and q.y < b.end.y + 0.012):
			f -= 0.1
		brut.append(maxf(f, 0.2))
	# contour sans cran : chaque point suit ses voisins les plus serrés, puis moyenne
	var serre := PackedFloat32Array()
	for k in 41:
		var f := 1.0
		for j in range(maxi(0, k - 3), mini(40, k + 3) + 1):
			f = minf(f, brut[j])
		serre.append(f)
	var lisse := PackedFloat32Array()
	for k in 41:
		var f := 0.0
		for j in range(-3, 4):
			f += serre[clampi(k + j, 0, 40)] / 7.0
		lisse.append(f)
	return lisse


## Boîtes des optiques du modèle, un côté à la fois.
static func boites_de_feux(modele: Dictionary) -> Array[AABB]:
	var l: Array[AABB] = []
	var p: Dictionary = modele.pieces_caisse
	for g: GeoVoiture in p.head + p.tail + p.lens:
		var b := g.boite_englobante()
		if absf(b.get_center().x) > b.size.x * 0.5:      # pas les bandeaux qui traversent
			l.append(b)
	return l


## Haut de l'insert sombre au milieu du bouclier arrière (0 s'il n'y en a pas, ou s'il va plus haut que le bouclier).
static func haut_d_insert(modele: Dictionary) -> float:
	var S: FormeCaisse = modele.S
	var haut := 0.0
	for g: GeoVoiture in modele.pieces_caisse.dark + modele.pieces_caisse.trim:
		var b := g.boite_englobante()
		if b.get_center().z > S.zr + 0.4 or b.size.x < 0.1 or b.position.y > S.gc + 0.2 or b.position.x > 0.0 or b.end.x < 0.0:
			continue
		for p in g.p:
			if absf(p.x) < S.hw * 0.6 and p.y < S.gc + 0.28:
				haut = maxf(haut, p.y)
	return haut


## Boîte du phare droit (x > 0) : les optiques avant à la hauteur de `phare`.
static func boite_du_phare(modele: Dictionary) -> AABB:
	var phare: Vector3 = modele.phare
	var r := AABB()
	for g: GeoVoiture in modele.pieces_caisse.head + modele.pieces_caisse.lens:
		var b := g.boite_englobante()
		if b.position.x > 0.0 and b.position.z > 0.0 and phare.y > b.position.y and phare.y < b.end.y:
			r = b if r.size == Vector3.ZERO else r.merge(b)
	return r


# ═══════════ Capot, échappement, diodes ═══════════

## Ouïes du capot : trois lames relevées de chaque côté (repère du modèle ; le capot les porte).
static func ouies(S: FormeCaisse, o: Dictionary) -> void:
	var zc := lerpf(S.lid_lo, S.lid_hi, 0.45)
	for sg: float in [-1.0, 1.0]:
		var xm := sg * S.hw * 0.36
		for k in 4:
			var z0 := zc + 0.11 - k * 0.07
			var surf := func(x: float, z: float) -> float: return CaisseVoiture.hauteur_capot(S, x, z)
			o.noir.append(GeoVoiture.nappe(6, 1, func(s: float, t: float) -> Vector3:
				var x := xm + (s - 0.5) * 0.26
				var z := z0 - t * 0.052
				return Vector3(x, float(surf.call(x, z)) + 0.004, z), Vector3.UP))
			o.carbone.append(GeoVoiture.nappe(6, 3, func(s: float, t: float) -> Vector3:
				var x := xm + (s - 0.5) * 0.28
				var z := z0 + 0.012 - t * 0.045
				return Vector3(x, float(surf.call(x, z)) + 0.003 + 0.019 * sin(t * PI * 0.5), z), Vector3.UP))


## Embouts d'échappement : tubes creux à la place des sorties d'origine.
static func embouts(S: FormeCaisse, id: String, o: Dictionary) -> void:
	if bool(S.car.get("ev", false)):
		return
	var ex: float = S.reperes.get("ex_x", S.hw * 0.42)
	var cat := str(S.car.get("cat", ""))
	var origine: Array = [-ex, ex] if cat == "sport" or cat == "prem" else [ex]
	var r := {"tp1": 0.05, "tp2": 0.045, "tp3": 0.053, "tp4": 0.046}.get(id, 0.05) as float
	var xs: Array = origine
	if id == "tp2":
		xs = []
		for x: float in origine:
			xs.append_array([x - r - 0.003, x + r + 0.003])
	elif id == "tp4":
		xs = [-ex - r - 0.003, -ex + r + 0.003, ex - r - 0.003, ex + r + 0.003]
	# à demi dans le bouclier s'il le faut : caisse au plus bas (−6 cm), les embouts restent au-dessus de la route
	var y := maxf(S.yfl(S.zr + 0.04) - 0.05, r + 0.076)
	var long := 0.2
	for x: float in origine:      # manchon sombre par-dessus la sortie d'origine, qui brillerait entre deux embouts
		o.noir.append(GeoVoiture.cyz(0.044, 0.075, 14, Vector3(x, S.yfl(S.zr + 0.04) - 0.05, S.zr + 0.001)))
	for x: float in xs:
		# profil tourné autour de Y (extérieur, lèvre roulée, intérieur) puis couché vers l'arrière
		var prof := PackedVector2Array([Vector2(r * 0.86, 0.0), Vector2(r * 0.94, long * 0.7), Vector2(r, long * 0.94), Vector2(r, long), Vector2(r * 0.95, long + 0.004), Vector2(r * 0.88, long), Vector2(r * 0.84, long * 0.5)])
		var t := Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), Vector3(x, y, S.zr + 0.13))
		o.metal.append(GeoVoiture.tour(prof, 22).transformer(t))
		o.noir.append(GeoVoiture.cyz(r * 0.86, 0.01, 18, Vector3(x, y, S.zr - 0.042)))


## Signature à diodes : sous les phares (blanche) ou d'une aile à l'autre entre les feux (rouge).
static func diodes_avant(S: FormeCaisse, phare: Vector3, o: Dictionary, boite := AABB()) -> void:
	var xi := maxf(0.32, absf(phare.x) - 0.17)
	var xe := S.hw * 0.9
	var y := phare.y - 0.075
	var retour := true
	if boite.size != Vector3.ZERO:      # sous le phare, d'un bord à l'autre ; le retour monte à côté s'il reste de la tôle
		xi = maxf(0.2, boite.position.x)
		retour = boite.end.x + 0.026 < S.dans_la_tole(true, S.hw, phare.y).x
		xe = boite.end.x + (0.024 if retour else 0.0)
		y = boite.position.y - 0.034
		if y < S.gc + 0.3:      # phare bas : la ligne passe au-dessus de lui, loin des prises d'air
			y = boite.end.y + 0.012
			retour = false
			xe = boite.end.x
	for sg: float in [-1.0, 1.0]:
		o.blanc.append(A.applique(S, true, A.quad([Vector2(sg * xi, y + 0.007), Vector2(sg * xe, y + 0.028), Vector2(sg * xe, y + 0.014), Vector2(sg * xi, y - 0.007)]), 12, 1, A.SAILLIE))
		if not retour:
			continue
		o.blanc.append(A.applique(S, true, A.quad([Vector2(sg * (xe - 0.012), y + 0.09), Vector2(sg * xe, y + 0.09), Vector2(sg * xe, y + 0.014), Vector2(sg * (xe - 0.012), y + 0.014)]), 1, 6, A.SAILLIE))


static func diodes_arriere(S: FormeCaisse, o: Dictionary, feux: Array[AABB] = []) -> void:
	var y: float = float(S.reperes.y_feu) - 0.015
	var demi: float = float(S.reperes.feu_xi) - 0.012
	for b in feux:      # entre les blocs, jamais dessous
		if b.position.x > 0.0 and b.position.z < 0.0 and y + 0.02 > b.position.y and y - 0.02 < b.end.y:
			demi = minf(demi, b.position.x - 0.006)
	o.noir.append(A.applique(S, false, A.quad([Vector2(-demi, y + 0.02), Vector2(demi, y + 0.02), Vector2(demi, y - 0.02), Vector2(-demi, y - 0.02)]), 30, 2, A.FOND + 0.002))
	o.rouge.append(A.applique(S, false, A.quad([Vector2(-demi, y + 0.007), Vector2(demi, y + 0.007), Vector2(demi, y - 0.007), Vector2(-demi, y - 0.007)]), 30, 1, A.BORD + 0.002))
