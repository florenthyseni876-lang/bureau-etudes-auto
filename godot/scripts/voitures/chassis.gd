class_name ChassisVoiture
extends RefCounted
## Le dessous de la voiture levée (portage de js/44c-meca-chassis.js) : plancher, tunnel, berceau, triangles, fusées,
## crémaillère, barre antiroulis, cardans, amortisseurs et ressorts, échappement (descente, catalyseur, FAP, silencieux),
## train arrière (essieu de torsion ou multibras), pont et arbre de transmission, réservoir et pompe. Un seul maillage
## coloré par sommet. Les pièces amovibles (amortisseur, rotule, roulement, cardan, catalyseur, FAP, sonde lambda,
## pompe à carburant) sont aussi décrites à part : `piece(id, i, usee)` rend leur géométrie centrée sur leur pivot.
## Les morceaux fixes que l'atelier dépose (silencieux, suspension arrière) portent une étiquette (`etiquettes` : nom → indices).
## `fin` : la voiture levée. Mêmes cotes et mêmes repères, avec arêtes adoucies, matières (alpha des couleurs, comme
## CompartimentMoteur) et tout ce qu'on voit en levant la tête : nervures, écrans, boulons, colliers, câbles, cache, bac à roue.

const K := {
	"floor": 0x37332f, "tunnel": 0x2c2a27, "sub": 0x394048, "arm": 0x6b727a, "armAlu": 0xbcc2c9, "cast": 0x7d766c,
	"rubber": 0x151618, "chrome": 0xd2d6da, "steel": 0x8e949b, "zinc": 0xa9a894, "rust": 0x8a5634, "alu": 0xb0b6bd,
	"copper": 0xc27a3a, "grease": 0x6b4a1c, "oil": 0x3c2d1d, "inox": 0xa5aaae, "inoxO": 0x948c80, "shell": 0xc0c3c5,
	"heat": 0xd2b667, "fap": 0x8c9195, "muff": 0x9b9a92, "tail": 0xdfe2e5,
}
## Matière de chaque teinte dans la version fine (0xrrggbb → alpha de CompartimentMoteur).
const MATIERES := {
	0x394048: 0.4, 0x6b727a: 0.4, 0xbcc2c9: 0.8, 0x7d766c: 0.8, 0x151618: 0.2, 0xd2d6da: 0.6, 0x8e949b: 0.6, 0xa9a894: 0.6, 0xb0b6bd: 0.8, 0xc27a3a: 0.6,
	0xa5aaae: 0.6, 0x948c80: 0.6, 0xc0c3c5: 0.6, 0xd2b667: 0.6, 0x8c9195: 0.6, 0x9b9a92: 0.6, 0xdfe2e5: 0.6, 0xd02a20: 0.4, 0xb4bcc6: 0.4, 0x838b95: 0.4, 0x4a5664: 0.4,
	0x5a5a5a: 0.6, 0x34373b: 1.0, 0x2b2f35: 1.0, 0x44484e: 0.4, 0x7e8185: 0.6,
}
const IDS := ["amort", "rotule", "roulement", "cardan", "catalyseur", "fap", "sonde_lambda", "pompe_carburant"]


static func coul(hex: int) -> Color:
	return Color.hex((hex << 8) | 0xff)


## Constructeur coloré par sommet (VB de js/44c).
class Bloc:
	var g := GeoVoiture.new()
	var fin := false
	var etiquettes := {}
	var _nom := ""
	var _debut := 0

	func _mettre(geo: GeoVoiture, col: int) -> void:
		var c := ChassisVoiture.coul(col)
		if fin:
			c.a = MATIERES.get(col, 1.0)
		geo.colorer(c)
		g.ajouter(geo)

	## Ce qui est dessiné ensuite porte ce nom ("" : plus rien).
	func etiqueter(nom: String) -> void:
		if _nom != "":
			etiquettes[_nom] = [_debut, g.i.size()]
		_nom = nom
		_debut = g.i.size()

	func boulon(x: float, y: float, z: float, ax := "y", r := 0.0095) -> void:
		cyl(K.steel, r * 1.7, r * 1.7, 0.003, x, y, z, ax, 10)
		cyl(K.zinc, r, r, 0.014, x, y, z, ax, 6)

	## Tuyau souple qui passe par ces points.
	func souple(col: int, r: float, pts: Array, cotes := 7) -> void:
		var l := PackedVector3Array()
		var n := pts.size()
		for k in n - 1:
			for j in 5:
				l.append((pts[k] as Vector3).cubic_interpolate(pts[k + 1], pts[maxi(0, k - 1)], pts[mini(n - 1, k + 2)], j / 5.0))
		l.append(pts[n - 1])
		_mettre(GeoVoiture.tube(l, r, cotes), col)

	func box(col: int, w: float, h: float, d: float, x: float, y: float, z: float, rx := 0.0, ry := 0.0, rz := 0.0) -> void:
		if fin:
			_mettre(CompartimentMoteur.adoucie(w, h, d, clampf(minf(w, minf(h, d)) * 0.24, 0.0008, 0.016)).tf(Vector3(x, y, z), Vector3(rx, ry, rz)), col)
		else:
			_mettre(GeoVoiture.bxg(w, h, d, Vector3(x, y, z), Vector3(rx, ry, rz)), col)

	## Cylindre (rayon haut, rayon bas, hauteur), axe y par défaut, "x" ou "z".
	func cyl(col: int, r1: float, r2: float, h: float, x: float, y: float, z: float, ax := "y", seg := 12) -> void:
		var rot := Vector3(PI / 2.0 if ax == "z" else 0.0, 0, PI / 2.0 if ax == "x" else 0.0)
		_mettre(GeoVoiture.cylindre(r1, r2, h, _seg(seg)).tf(Vector3(x, y, z), rot), col)

	func _seg(n: int) -> int:
		return n if not fin or n <= 6 else mini(28, int(n * 1.7))

	func sph(col: int, r: float, x: float, y: float, z: float, sx := 1.0, sy := 1.0, sz := 1.0) -> void:
		_mettre(GeoVoiture.ellipsoide(r * sx, r * sy, r * sz, Vector3(x, y, z), 0.0, 10), col)

	func tor(col: int, R: float, r: float, x: float, y: float, z: float, ax := "y", seg := 16) -> void:
		var rot := Vector3(0.0 if ax == "x" else (0.0 if ax == "z" else PI / 2.0), PI / 2.0 if ax == "x" else 0.0, 0)
		_mettre(GeoVoiture.tore(R, r, 6, seg).tf(Vector3(x, y, z), rot), col)

	## Cylindre d'un point à un autre (rayon r1 en a, r2 en b).
	func tube(col: int, a: Array, b: Array, r1: float, r2: float = -1.0, seg := 8) -> void:
		var pa := Vector3(a[0], a[1], a[2])
		var pb := Vector3(b[0], b[1], b[2])
		var lg := maxf(pa.distance_to(pb), 1e-4)
		_mettre(GeoVoiture.cylindre(r1 if r2 < 0.0 else r2, r1, lg, _seg(seg)).aligner((pa + pb) * 0.5, pb - pa), col)

	## Barre (boîte) d'un point à un autre.
	func bar(col: int, a: Array, b: Array, w: float, h: float) -> void:
		var pa := Vector3(a[0], a[1], a[2])
		var pb := Vector3(b[0], b[1], b[2])
		var lg := maxf(pa.distance_to(pb), 1e-4)
		var geo := (CompartimentMoteur.adoucie(w, lg, h, minf(w, h) * 0.3) if fin else GeoVoiture.boite(w, lg, h)).aligner((pa + pb) * 0.5, pb - pa)
		_mettre(geo, col)

	## Solide de révolution : profil [[rayon, position le long de l'axe]…] de a vers dir.
	func lathe(col: int, prof: Array, a: Array, dir: Array, seg := 12) -> void:
		var pv := PackedVector2Array()
		for q: Array in prof:
			pv.append(Vector2(q[0], q[1]))
		_mettre(GeoVoiture.tour(pv, _seg(seg)).aligner(Vector3(a[0], a[1], a[2]), Vector3(dir[0], dir[1], dir[2])), col)

	func helix(col: int, a: Array, dir: Array, R: float, r: float, tours: float, lg: float) -> void:
		_mettre(GeoVoiture.helice(R, r, tours, lg).aligner(Vector3(a[0], a[1], a[2]), Vector3(dir[0], dir[1], dir[2])), col)


## X : {topF, gc, hw, W, L, tF, tR, afz, arz, zf, zr, wxF, wxR, eZ, exX, zc, fuelZ, ubel (GeoVoiture)}
## Renvoie {base: GeoVoiture, etiquettes: {}, pieces: [{id, i, piv, geo_usee, geo_neuve}], ancres: {}}.
static func construire(car: Dictionary, X: Dictionary, fin := false) -> Dictionary:
	var gc: float = X.gc
	var hw: float = X.hw
	var W: float = X.W
	var tF: Dictionary = X.tF
	var tR: Dictionary = X.tR
	var afz: float = X.afz
	var arz: float = X.arz
	var zr: float = X.zr
	var wxF: float = X.wxF
	var wxR: float = X.wxR
	var eZ: float = X.eZ
	var topF: float = X.get("topF", 9.0)
	var ev := bool(car.get("ev", false))
	var loc := str(car.get("loc", "front"))
	var front := loc == "front"
	var mid := loc == "mid"
	var cat := str(car.get("cat", ""))
	var drive := str(car.get("drive", "fwd"))
	var trans := str(car.get("ori", "T")) == "T"
	var dir_f := 1.0 if front else -1.0
	var diesel := not ev and str(car.get("eng", {}).get("fuel", "")) == "diesel"
	var rtF: float = tF.rt
	var rtR: float = tR.rt
	var ysub := gc + 0.055
	var bjY := maxf(0.085, rtF - 0.2)
	var shaftY := rtF - 0.055
	var pz := minf(eZ, afz - 0.2) if trans and not ev else eZ
	var spring_c: int = 0xd02a20 if cat == "sport" else (0xb4bcc6 if cat == "prem" else 0x838b95)
	var arm_c: int = K.armAlu if cat == "prem" or cat == "sport" else K.arm
	var torsion := drive == "fwd" and (cat == "pop" or cat == "gen") and str(car.get("kind", "")) != "suv"
	var base := Bloc.new()
	base.fin = fin
	var pieces := []
	var A := {}

	# ── plancher, tunnel, bas de caisse ──
	var plancher: GeoVoiture = X.ubel
	base._mettre(plancher.copie(), K.floor)
	var tz0 := (afz + arz) / 2.0 - absf(afz - arz) * 0.39
	var tz1 := minf((afz + arz) / 2.0 + absf(afz - arz) * 0.39, afz - 0.5)
	if not ev:
		var marge := 0.55 if trans else 1.0
		if front:
			tz1 = minf(tz1, pz - marge)
		else:
			tz0 = maxf(tz0, eZ + marge)
	base.box(K.tunnel, 0.3, 0.07, maxf(0.1, tz1 - tz0), 0, gc + 0.115, (tz0 + tz1) / 2.0)
	for sg: float in [-1.0, 1.0]:
		base.box(K.sub, 0.075, 0.085, absf(afz - arz) * 0.72, sg * (hw - 0.3), gc + 0.05, (afz + arz) / 2.0)
		base.box(K.floor, 0.02, 0.05, absf(afz - arz) * 0.7, sg * (hw - 0.36), gc + 0.095, (afz + arz) / 2.0)
	for k: float in [-0.28, 0.0, 0.3]:
		base.box(K.sub, W * 0.62, 0.03, 0.05, 0, gc + 0.115, (afz + arz) / 2.0 + k * absf(afz - arz))
	# durites de frein et canalisation de carburant
	for sg: float in [-1.0, 1.0]:
		base.tube(K.copper, [sg * 0.2, gc + 0.125, afz - 0.35], [sg * 0.2, gc + 0.125, arz + 0.35], 0.0045, 0.0045, 6)
		base.tube(K.copper, [sg * 0.2, gc + 0.125, arz + 0.35], [sg * (wxR - 0.2), gc + 0.15, arz + 0.1], 0.0045, 0.0045, 6)
	base.tube(K.rubber, [-0.08, gc + 0.125, arz + 0.9], [-0.08, gc + 0.125, afz - 0.4], 0.007, 0.007, 6)

	# ═══ TRAIN AVANT ═══
	for sg: float in [-1.0, 1.0]:
		base.box(K.sub, 0.075, 0.065, 0.86, sg * 0.3, ysub, afz)
	base.box(K.sub, 0.68, 0.06, 0.085, 0, ysub, afz + 0.4)
	base.box(K.sub, 0.68, 0.06, 0.085, 0, ysub, afz - 0.42)
	for sg: float in [-1.0, 1.0]:
		for dz: float in [-0.42, 0.4]:
			base.cyl(K.zinc, 0.015, 0.015, 0.022, sg * 0.3, ysub + 0.04, afz + dz, "y", 6)
			base.box(K.sub, 0.1, 0.02, 0.1, sg * 0.3, ysub + 0.02, afz + dz)
	# crémaillère de direction, soufflets, biellettes
	base.tube(K.steel, [-0.3, rtF - 0.05, afz - 0.17], [0.3, rtF - 0.05, afz - 0.17], 0.021, 0.021, 10)
	for sg: float in [-1.0, 1.0]:
		base.lathe(K.rubber, [[0.019, 0], [0.032, 0.012], [0.021, 0.026], [0.033, 0.04], [0.021, 0.054], [0.032, 0.068], [0.02, 0.08]], [sg * 0.28, rtF - 0.05, afz - 0.17], [sg, 0, 0], 10)
		base.tube(K.steel, [sg * 0.355, rtF - 0.05, afz - 0.17], [sg * (wxF - 0.12), rtF - 0.035, afz - 0.14], 0.008, 0.008, 6)
		base.sph(K.chrome, 0.013, sg * 0.355, rtF - 0.05, afz - 0.17)
		base.sph(K.chrome, 0.013, sg * (wxF - 0.12), rtF - 0.035, afz - 0.14)
	# barre antiroulis
	base.tube(K.sub, [-0.46, ysub + 0.03, afz + 0.15], [0.46, ysub + 0.03, afz + 0.15], 0.0125, 0.0125, 8)
	for sg: float in [-1.0, 1.0]:
		base.tube(K.sub, [sg * 0.46, ysub + 0.03, afz + 0.15], [sg * 0.56, ysub + 0.035, afz + 0.02], 0.0125, 0.0125, 8)
		base.box(K.rubber, 0.05, 0.04, 0.05, sg * 0.28, ysub + 0.03, afz + 0.15)
		base.tube(K.chrome, [sg * 0.56, ysub + 0.035, afz + 0.02], [sg * (wxF - 0.14), rtF + 0.1, afz + 0.05], 0.0065, 0.0065, 6)
	for sg: float in [-1.0, 1.0]:
		var hx := sg * (wxF - 0.11)
		# fusée, bras de direction, chape, tôle pare-poussière
		base.cyl(K.cast, 0.056, 0.056, 0.062, sg * (wxF - 0.108), rtF, afz, "x", 16)
		base.box(K.cast, 0.048, rtF + 0.17 - bjY, 0.08, hx, (bjY + rtF + 0.17) / 2.0, afz + 0.012)
		base.bar(K.cast, [hx, rtF - 0.03, afz - 0.01], [sg * (wxF - 0.12), rtF - 0.035, afz - 0.14], 0.022, 0.028)
		base.box(K.cast, 0.055, 0.1, 0.06, sg * (wxF - 0.125), rtF + 0.1, afz + 0.005)
		base.cyl(0x5a5a5a, 0.118, 0.118, 0.004, sg * (wxF - 0.086), rtF, afz, "x", 22)
		# triangle inférieur et silentblocs
		base.bar(arm_c, [hx, bjY, afz], [sg * 0.3, ysub, afz + 0.2], 0.04, 0.03)
		base.bar(arm_c, [hx, bjY, afz], [sg * 0.3, ysub, afz - 0.2], 0.04, 0.03)
		base.cyl(K.rubber, 0.022, 0.022, 0.05, sg * 0.3, ysub, afz + 0.2, "z", 10)
		base.cyl(K.rubber, 0.022, 0.022, 0.05, sg * 0.3, ysub, afz - 0.2, "z", 10)
	if drive != "rwd":
		if ev:
			base.box(K.alu, 0.34, 0.27, 0.31, 0.35, gc + 0.15, pz)
			base.cyl(K.alu, 0.15, 0.15, 0.12, 0.15, gc + 0.15, pz, "x", 18)
		elif not trans:
			base.box(K.alu, 0.22, 0.2, 0.24, 0, gc + 0.1, afz - 0.02)
		for sg: float in [-1.0, 1.0]:
			var ix := sg * ((0.5 if sg > 0.0 else 0.22) if trans else 0.2)
			var ox := sg * (wxF - 0.13)
			pieces.append({"id": "cardan", "i": 0 if sg > 0.0 else 1, "piv": Vector3((ix + ox) / 2.0, (shaftY + rtF) / 2.0, afz),
				"dessin": func(b: Bloc, usee: bool) -> void:
					var pa := [ix, shaftY, afz]
					var pb := [ox, rtF, afz]
					b.tube(K.steel, pa, pb, 0.0155, 0.0155, 8)
					var at := func(t: float) -> Array: return [lerpf(ix, ox, t), lerpf(shaftY, rtF, t), afz]
					b.tube(K.cast, at.call(0.0), at.call(0.1), 0.034, 0.034, 10)
					b.tube(K.cast, at.call(0.9), at.call(1.0), 0.038, 0.038, 10)
					var rub: int = 0x24201a if usee else K.rubber
					b.tube(rub, at.call(0.1), at.call(0.3), 0.042, 0.02, 10)
					b.tube(rub, at.call(0.66), at.call(0.9), 0.02, 0.052, 10)
					if usee:
						b.tube(K.grease, at.call(0.73), at.call(0.8), 0.056, 0.056, 8)})
	for sg: float in [-1.0, 1.0]:
		var i := 0 if sg > 0.0 else 1
		var hx := sg * (wxF - 0.11)
		pieces.append({"id": "rotule", "i": i, "piv": Vector3(hx, bjY, afz), "dessin": func(b: Bloc, usee: bool) -> void:
			b.cyl(K.steel, 0.03, 0.026, 0.038, hx, bjY, afz, "y", 10)
			b.cyl(K.chrome, 0.011, 0.011, 0.075, hx, bjY + 0.05, afz, "y", 8)
			b.lathe(0x26211c if usee else K.rubber, [[0.03, 0], [0.034, 0.01], [0.024, 0.022], [0.034, 0.034], [0.016, 0.048]], [hx, bjY + 0.015, afz], [0, 1, 0], 10)})
		pieces.append({"id": "roulement", "i": i, "piv": Vector3(sg * (wxF - 0.1), rtF, afz), "dessin": func(b: Bloc, usee: bool) -> void:
			b.cyl(0x6a6a66 if usee else K.steel, 0.044, 0.044, 0.058, sg * (wxF - 0.1), rtF, afz, "x", 16)
			b.cyl(K.zinc, 0.06, 0.06, 0.012, sg * (wxF - 0.072), rtF, afz, "x", 18)})
		var x0 := sg * (wxF - 0.12)
		var y0 := rtF + 0.07
		var x1 := sg * (wxF - 0.19)
		var y1 := minf(rtF + 0.5, topF - 0.09)
		var dp := func(t: float) -> Array: return [lerpf(x0, x1, t), lerpf(y0, y1, t), afz]
		pieces.append({"id": "amort", "i": i, "piv": Vector3(lerpf(x0, x1, 0.5), lerpf(y0, y1, 0.5), afz), "dessin": func(b: Bloc, usee: bool) -> void:
			b.tube(K.oil if usee else 0x4a5664, dp.call(0.0), dp.call(0.5), 0.03, 0.03, 12)
			b.tube(K.chrome, dp.call(0.5), dp.call(1.0), 0.0105, 0.0105, 8)
			b.tube(K.rubber, dp.call(0.9), dp.call(1.0), 0.045, 0.045, 12)
			b.tube(K.steel, dp.call(0.96), dp.call(1.0), 0.062, 0.062, 12)
			b.tube(K.steel, dp.call(0.07), dp.call(0.1), 0.072, 0.072, 12)
			b.helix(spring_c, dp.call(0.12), [x1 - x0, y1 - y0, 0], 0.058, 0.0066, 6.5, (y1 - y0) * 0.78)})

	# ═══ ÉCHAPPEMENT (repères du carter et du filtre : la baie dessine le moteur) ═══
	A.tunnelZ0 = Vector3(0, 0, tz0)
	A.tunnelZ1 = Vector3(0, 0, tz1)
	if not ev:
		var pw := 0.46 if trans else 0.3
		var pyT := gc + 0.19
		var sCx := -pw * 0.1 if trans else 0.0
		var sCz := pz + (0.0 if trans else -0.07 * dir_f)
		var sBot := pyT - 0.095 - 0.0225
		A.oilPlug = Vector3(sCx + 0.1, sBot, sCz)
		A.oilFilter = Vector3(0.18, gc + 0.2, pz + 0.22) if trans else Vector3(pw / 2.0 + 0.09, gc + 0.2, pz + 0.05)
		if not trans:
			A.traverseZ = Vector3(0, 0, pz - dir_f * 0.93)
			base.box(K.sub, 0.55, 0.045, 0.08, 0, gc + 0.02, pz - dir_f * 0.93)
		var zcat := pz - 0.42 if front else maxf(zr + 0.95, eZ - 0.1)
		var yP := gc + 0.04
		var yC := gc + 0.075
		var xs: float = X.exX
		A.cata = Vector3(xs, yC, zcat)
		var zfap := zcat - 0.42
		var z_out := zfap - 0.26 if diesel else zcat - 0.24
		var sil0 := arz - 0.12
		base.tube(K.inox, [xs * 0.6, gc + 0.3, zcat + 0.38], [xs * 0.9, yC + 0.02, zcat + 0.28], 0.033, 0.033, 10)
		base.tube(K.inox, [xs * 0.9, yC + 0.02, zcat + 0.28], [xs, yC, zcat + 0.19], 0.03, 0.03, 10)
		base.cyl(0x7e8185, 0.037, 0.037, 0.075, xs, yC, zcat + 0.235, "z", 12)
		for zz: float in [zcat + 0.166, zcat - 0.166]:
			base.cyl(K.steel, 0.054, 0.054, 0.012, xs, yC, zz, "z", 16)
		pieces.append({"id": "catalyseur", "i": 0, "piv": Vector3(xs, yC, zcat), "dessin": func(b: Bloc, usee: bool) -> void:
			var L2 := 0.19 if diesel else 0.3
			var r := 0.055 if diesel else 0.066
			var col: int = 0x8a7c6c if usee else K.shell
			b.tube(col, [xs, yC, zcat + L2 / 2.0], [xs, yC, zcat - L2 / 2.0], r, r, 16)
			b.tube(col, [xs, yC, zcat + L2 / 2.0 + 0.02], [xs, yC, zcat + L2 / 2.0], 0.04, r, 14)
			b.tube(col, [xs, yC, zcat - L2 / 2.0], [xs, yC, zcat - L2 / 2.0 - 0.02], r, 0.04, 14)
			b.box(0x8a7a50 if usee else K.heat, r * 1.5, 0.006, L2 * 0.9, xs, yC + r + 0.012, zcat)})
		if diesel:
			pieces.append({"id": "fap", "i": 0, "piv": Vector3(xs, yC, zfap), "dessin": func(b: Bloc, usee: bool) -> void:
				var col: int = 0x6a6258 if usee else K.fap
				b.tube(col, [xs, yC, zfap + 0.18], [xs, yC, zfap - 0.18], 0.082, 0.082, 18)
				b.tube(col, [xs, yC, zfap + 0.22], [xs, yC, zfap + 0.18], 0.044, 0.082, 14)
				b.tube(col, [xs, yC, zfap - 0.18], [xs, yC, zfap - 0.22], 0.082, 0.044, 14)})
		base.tube(K.inox, [xs, yP + 0.015, z_out], [xs, yP + 0.015, sil0 + 0.32], 0.03, 0.03, 10)
		base.tube(K.inox, [xs, yC, zcat - 0.176], [xs, yP + 0.015, z_out], 0.03, 0.03, 10)
		var zres := (z_out + sil0) / 2.0
		base.tube(K.inoxO, [xs, yP + 0.015, zres + 0.17], [xs, yP + 0.015, zres - 0.17], 0.052, 0.052, 14)
		base.etiqueter("silencieux")
		base.tube(K.muff, [xs, gc + 0.09, sil0 + 0.3], [xs, gc + 0.09, zr + 0.5], 0.085, 0.085, 16)
		base.tube(K.inox, [xs, yP + 0.015, sil0 + 0.32], [xs, gc + 0.09, sil0 + 0.3], 0.026, 0.026, 8)
		# le tube descend jusqu'à la sortie visible sous le bouclier (PoupeVoiture.echappement)
		base.tube(K.tail, [xs, gc + 0.09, zr + 0.5], [xs, float(X.get("y_sortie", gc + 0.095)), zr + 0.03], 0.035, 0.035, 12)
		if fin:
			for zz: float in [sil0 + 0.297, zr + 0.503]:          # fonds sertis
				base.tor(K.muff, 0.083, 0.005, xs, gc + 0.09, zz, "z", 24)
				base.cyl(K.muff, 0.082, 0.05, 0.02, xs, gc + 0.09, zz, "z", 20)
			base.box(K.steel, 0.045, 0.002, 0.07, xs, gc + 0.09 - 0.0855, (sil0 + zr + 0.8) / 2.0)
		base.etiqueter("")
		for zz: float in [z_out - 0.1, zres + 0.3, sil0 + 0.05, zr + 0.55]:
			base.box(K.rubber, 0.025, 0.07, 0.04, xs, gc + 0.09, zz)
		var lp := Vector3(xs * 0.9, yC + 0.04, zcat + 0.28)
		A.lambda = lp
		pieces.append({"id": "sonde_lambda", "i": 0, "piv": lp, "dessin": func(b: Bloc, usee: bool) -> void:
			var u := Vector3(0.8, 0.45, 0.1).normalized()
			var p := func(t: float) -> Array: var q := lp + u * t; return [q.x, q.y, q.z]
			b.tube(K.steel, p.call(-0.01), p.call(0.012), 0.017, 0.017, 6)
			b.tube(0x5a5a58 if usee else K.chrome, p.call(0.012), p.call(0.062), 0.0095, 0.0095, 8)})

	# ═══ TRAIN ARRIÈRE ═══
	for sg: float in [-1.0, 1.0]:
		base.cyl(K.cast, 0.04, 0.04, 0.06, sg * (wxR - 0.105), rtR, arz, "x", 14)
		base.box(K.cast, 0.045, 0.24, 0.08, sg * (wxR - 0.1), rtR + 0.015, arz)
	if torsion:
		for sg: float in [-1.0, 1.0]:
			var piv := [sg * (wxR - 0.2), gc + 0.2, arz + 0.58]
			base.bar(K.arm, piv, [sg * (wxR - 0.1), rtR - 0.015, arz + 0.01], 0.06, 0.085)
			base.cyl(K.rubber, 0.026, 0.026, 0.075, piv[0], piv[1], piv[2], "x", 12)
			base.etiqueter("suspension_ar:%d" % (2 if sg > 0.0 else 3))
			base.helix(spring_c, [sg * (wxR - 0.22), rtR - 0.03, arz + 0.15], [0, 1, 0], 0.06, 0.0066, 6.5, 0.25)
			base.tube(0x4a5664, [sg * (wxR - 0.12), rtR, arz - 0.08], [sg * (wxR - 0.15), rtR + 0.16, arz - 0.08], 0.026, 0.026, 10)
			base.tube(K.chrome, [sg * (wxR - 0.15), rtR + 0.16, arz - 0.08], [sg * (wxR - 0.17), rtR + 0.34, arz - 0.08], 0.0095, 0.0095, 8)
			base.etiqueter("")
		base.box(K.arm, 2.0 * (wxR - 0.2), 0.07, 0.1, 0, rtR - 0.02, arz + 0.2)
	else:
		for sg: float in [-1.0, 1.0]:
			base.box(K.sub, 0.075, 0.06, 0.62, sg * 0.38, gc + 0.06, arz + 0.02)
		base.box(K.sub, 0.82, 0.06, 0.09, 0, gc + 0.06, arz + 0.32)
		base.box(K.sub, 0.82, 0.06, 0.09, 0, gc + 0.06, arz - 0.3)
		for sg: float in [-1.0, 1.0]:
			var hubx := sg * (wxR - 0.1)
			base.bar(arm_c, [sg * 0.38, gc + 0.07, arz - 0.2], [hubx, rtR - 0.1, arz - 0.12], 0.045, 0.03)
			base.bar(arm_c, [sg * 0.38, gc + 0.06, arz + 0.28], [hubx, rtR - 0.1, arz + 0.1], 0.04, 0.03)
			base.bar(arm_c, [sg * 0.34, rtR + 0.14, arz - 0.15], [hubx, rtR + 0.1, arz - 0.07], 0.03, 0.025)
			base.etiqueter("suspension_ar:%d" % (2 if sg > 0.0 else 3))
			base.helix(spring_c, [sg * (wxR - 0.24), rtR - 0.06, arz - 0.12], [0, 1, 0], 0.06, 0.0066, 6.5, 0.27)
			base.tube(0x4a5664, [sg * (wxR - 0.125), rtR - 0.05, arz + 0.12], [sg * (wxR - 0.16), rtR + 0.15, arz + 0.12], 0.026, 0.026, 10)
			base.tube(K.chrome, [sg * (wxR - 0.16), rtR + 0.15, arz + 0.12], [sg * (wxR - 0.19), rtR + 0.32, arz + 0.12], 0.0095, 0.0095, 8)
			base.etiqueter("")
	if drive != "fwd" and not ev:
		base.box(K.alu, 0.3, 0.2, 0.28, 0, gc + 0.15, arz)
		for sg: float in [-1.0, 1.0]:
			base.tube(K.steel, [sg * 0.17, rtR - 0.05, arz], [sg * (wxR - 0.13), rtR, arz], 0.0155, 0.0155, 8)
		base.tube(0x44484e, [0, gc + 0.15, arz + 0.21], [0, gc + 0.14, pz - dir_f * 0.95 if front else eZ], 0.046, 0.046, 12)
		base.box(K.sub, 0.14, 0.05, 0.1, 0, gc + 0.1, arz + 0.6)

	# ═══ RÉSERVOIR, POMPE (ou batterie de traction des électriques) ═══
	var ztk := arz + 0.6 if front else ((afz + arz) / 2.0 - 0.1 if mid else afz - 0.55)
	var tkw := W * 0.22
	var tkb := gc + 0.025
	var tkt := gc + 0.16
	if ev:
		base.box(0x2b2f35, W * 0.7, 0.11, absf(afz - arz) * 0.6, 0, gc + 0.06, (afz + arz) / 2.0)
	else:
		for sg: float in [-1.0, 1.0]:
			var de := 0.07
			var a := tkw + 0.07
			var ex: float = absf(X.exX)
			if sg == signf(X.exX) and ex - 0.05 < a:       # une gorge laisse passer la ligne d'échappement
				base.box(0x34373b, ex - 0.06 - de, tkt - tkb, 0.78, sg * (de + ex - 0.06) / 2.0, (tkb + tkt) / 2.0, ztk)
				base.box(0x34373b, a - de, 0.03, 0.78, sg * (de + a) / 2.0, tkt - 0.015, ztk)
				if a - ex - 0.06 > 0.02:
					base.box(0x34373b, a - ex - 0.06, tkt - tkb, 0.78, sg * (a + ex + 0.06) / 2.0, (tkb + tkt) / 2.0, ztk)
			else:
				base.box(0x34373b, tkw, tkt - tkb, 0.78, sg * (tkw / 2.0 + 0.07), (tkb + tkt) / 2.0, ztk)
		base.box(0x34373b, 0.2, 0.06, 0.5, 0, tkb + 0.045, ztk)
		for dz: float in [-0.26, 0.26]:
			base.box(K.steel, W * 0.5 + 0.04, 0.016, 0.04, 0, tkb - 0.004, ztk + dz)
		base.tube(K.rubber, [-tkw, tkt - 0.01, ztk - 0.25], [-(hw - 0.12), gc + 0.4, float(X.fuelZ)], 0.02, 0.02, 8)
		var pp := Vector3(tkw * 0.55 + 0.07, tkb - 0.012, ztk)
		A.pump = pp
		base.cyl(K.steel, 0.085, 0.085, 0.014, pp.x, tkb, ztk, "y", 20)
		pieces.append({"id": "pompe_carburant", "i": 0, "piv": pp, "dessin": func(b: Bloc, usee: bool) -> void:
			b.cyl(0x2a2622 if usee else 0x35383c, 0.052, 0.052, 0.075, pp.x, tkb - 0.045, ztk, "y", 16)
			b.cyl(K.steel, 0.062, 0.062, 0.01, pp.x, tkb - 0.007, ztk, "y", 18)})

	if fin:
		_details(base, car, X, A)
	# les pièces amovibles sont dessinées tout de suite (usée et neuve) : le modèle, gardé dans le cache statique de la
	# fabrique, ne garde aucun Callable (règle d'ARCHITECTURE.md)
	for pc: Dictionary in pieces:
		for usee: bool in [true, false]:
			var b := Bloc.new()
			b.fin = fin
			(pc.dessin as Callable).call(b, usee)
			pc["geo_usee" if usee else "geo_neuve"] = b.g.tf(-Vector3(pc.piv))
		pc.erase("dessin")
	return {"base": base.g, "etiquettes": base.etiquettes, "pieces": pieces, "ancres": A}


## Le châssis entier, sans les pièces séparées (« amort:0 »…) ni les morceaux déposés (étiquettes).
static func assembler(ch: Dictionary, separees: Array, retirees: Array) -> GeoVoiture:
	var g: GeoVoiture = (ch.base as GeoVoiture).copie()
	var bornes := retirees.filter(func(n: String) -> bool: return ch.etiquettes.has(n)).map(func(n: String) -> Array: return ch.etiquettes[n])
	bornes.sort_custom(func(x: Array, y: Array) -> bool: return int(x[0]) > int(y[0]))       # de la fin au début : les bornes restent justes
	for b: Array in bornes:
		g.i = g.i.slice(0, int(b[0])) + g.i.slice(int(b[1]))
	for pc: Dictionary in ch.pieces:
		if not separees.has("%s:%d" % [pc.id, int(pc.i)]):
			g.ajouter((pc.geo_neuve as GeoVoiture).copie().tf(Vector3(pc.piv)))
	return g


## Tout ce qui ne se voit que voiture levée.
static func _details(b: Bloc, car: Dictionary, X: Dictionary, A: Dictionary) -> void:
	var gc: float = X.gc
	var hw: float = X.hw
	var afz: float = X.afz
	var arz: float = X.arz
	var zr: float = X.zr
	var zf: float = X.zf
	var wxF: float = X.wxF
	var wxR: float = X.wxR
	var xs: float = X.exX
	var rtF: float = X.tF.rt
	var rtR: float = X.tR.rt
	var ev := bool(car.get("ev", false))
	var front := str(car.get("loc", "front")) == "front"
	var drive := str(car.get("drive", "fwd"))
	var cat := str(car.get("cat", ""))
	var zm := (afz + arz) / 2.0
	var lg := absf(afz - arz)
	var y0 := gc + 0.105                 # sous le plancher
	# ── plancher : nervures embouties, bouchons de caoutchouc, cordons de mastic ; carénages sur les voitures chères ──
	var carene := (cat == "prem" or cat == "sport") and not ev
	for sg: float in [-1.0, 1.0]:
		if carene:
			b.box(0x1d1f22, hw * 0.4, 0.008, lg * 0.5, sg * hw * 0.44, gc + 0.03, zm)
			for k in 5:
				b.box(0x26282c, hw * 0.34, 0.006, 0.014, sg * hw * 0.44, gc + 0.025, zm + (k - 2) * lg * 0.1)
			for k in 8:
				b.boulon(sg * hw * (0.27 if k % 2 == 0 else 0.61), gc + 0.024, zm + (k / 2 - 1.5) * lg * 0.145, "y", 0.007)
		elif not ev:
			for k in 3:
				b.box(0x423e39, 0.032, 0.014, lg * 0.24, sg * (0.23 + k * 0.085), y0, zm + lg * 0.15)
				b.box(0x423e39, 0.032, 0.014, lg * 0.2, sg * (0.23 + k * 0.085), y0, zm - lg * 0.14)
			for q: Vector2 in [Vector2(0.27, 0.3), Vector2(0.36, 0.02), Vector2(0.27, -0.27), Vector2(0.4, -0.05)]:
				b.cyl(K.rubber, 0.021, 0.021, 0.008, sg * q.x, y0 + 0.002, zm + q.y * lg, "y", 12)
		# bas de caisse : bride soudée et points de levage renforcés
		b.box(0x3f4348, 0.005, 0.034, lg * 0.66, sg * (hw - 0.185), gc + 0.0, zm)
		for dz: float in [-0.27, 0.27]:
			b.box(0x4a4f55, 0.03, 0.03, 0.11, sg * (hw - 0.185), gc + 0.004, zm + dz * lg)
			b.box(K.rubber, 0.05, 0.02, 0.07, sg * (hw - 0.24), gc + 0.02, zm + dz * lg)
		b.box(0x2a2826, hw * 0.2, 0.006, lg * 0.7, sg * hw * 0.735, gc - 0.001, zm)      # antigravillon
		b.box(0x34322f, hw * 0.03, 0.009, lg * 0.66, sg * hw * 0.7, gc - 0.002, zm)
		# longerons : trous de fabrication et boulons
		for k in 6:
			b.cyl(0x14161a, 0.016, 0.016, 0.004, sg * (hw - 0.3), gc + 0.0075, zm + (k - 2.5) * lg * 0.115, "y", 14)
	# canalisations de frein et de carburant agrafées sous le plancher (le long du tunnel, à l'opposé de l'échappement)
	var cx := -signf(xs)
	for q: Array in [[0.176, 0.0045, K.copper], [0.19, 0.0045, K.copper], [0.206, 0.0065, K.rubber]]:
		b.souple(q[2], q[1], [Vector3(cx * float(q[0]), gc + 0.12, afz - 0.42), Vector3(cx * float(q[0]), gc + 0.094, afz - 0.6), Vector3(cx * float(q[0]), gc + 0.094, arz + 1.05), Vector3(cx * (float(q[0]) + 0.02), gc + 0.12, arz + 0.95)], 6)
	for k in 6:
		b.box(0x1a1b1d, 0.056, 0.013, 0.016, cx * 0.19, gc + 0.096, lerpf(arz + 1.1, afz - 0.65, k / 5.0))
	# ── berceau avant : perçages, boulons, biellette anticouple, crochet ──
	var ysub := gc + 0.055
	for sg: float in [-1.0, 1.0]:
		for dz: float in [-0.28, 0.0, 0.26]:
			b.cyl(0x14161a, 0.02, 0.02, 0.004, sg * 0.3, ysub - 0.0325, afz + dz, "y", 16)
		for dz: float in [-0.42, 0.4]:
			b.boulon(sg * 0.3, ysub - 0.034, afz + dz, "y", 0.013)
		b.boulon(sg * 0.3, ysub - 0.026, afz + 0.2, "z", 0.009)
		b.boulon(sg * 0.3, ysub - 0.026, afz - 0.2, "z", 0.009)
		b.box(0x394048, 0.09, 0.012, 0.16, sg * 0.24, ysub - 0.028, afz - 0.36, 0.0, sg * 0.6)
		# flexible de frein, câble de capteur ABS, soufflet, tôle de protection
		var hx := sg * (wxF - 0.13)
		b.souple(K.rubber, 0.0065, [Vector3(hx, rtF + 0.05, afz + 0.07), Vector3(sg * (wxF - 0.24), rtF + 0.0, afz + 0.13), Vector3(sg * (wxF - 0.33), rtF + 0.12, afz + 0.16)])
		b.souple(K.rubber, 0.0038, [Vector3(hx, rtF + 0.03, afz - 0.05), Vector3(sg * (wxF - 0.25), rtF - 0.03, afz + 0.02), Vector3(sg * (wxF - 0.34), rtF + 0.12, afz + 0.12)], 5)
		b.boulon(sg * (wxF - 0.11), maxf(0.085, rtF - 0.2) - 0.014, afz + 0.02, "y", 0.011)
	for k in 7:
		b.cyl(0x14161a, 0.013, 0.013, 0.004, (k - 3) * 0.085, ysub - 0.03, afz + 0.4, "y", 12)
	if front and not ev:
		b.bar(K.alu, [0.02, ysub + 0.02, afz - 0.4], [0.04, gc + 0.12, afz - 0.2], 0.05, 0.03)
		for q: Vector3 in [Vector3(0.02, ysub + 0.02, afz - 0.4), Vector3(0.04, gc + 0.12, afz - 0.2)]:
			b.cyl(K.rubber, 0.032, 0.032, 0.045, q.x, q.y, q.z, "x", 18)
			b.boulon(q.x + 0.026, q.y, q.z, "x", 0.01)
	# cache en plastique sous le pare-chocs, avec ses ouïes et ses vis
	var z0 := afz + 0.47
	var z1a := zf - 0.2
	if z1a - z0 > 0.08:
		for k in 5:                       # il suit le bas du pare-chocs, qui remonte vers l'avant
			var z := lerpf(z0, z1a, (k + 0.5) / 5.0)
			var pas := (z1a - z0) / 5.0
			var y := gc + 0.03 + 0.2 * pow(1.0 - minf(zf - z, 0.85) / 0.85, 2.0)
			var pente := -0.4 / 0.85 * (1.0 - minf(zf - z, 0.85) / 0.85)
			b.box(0x1b1d20, hw * 1.1, 0.01, pas * 1.06, 0, y, z, pente)
			for q in 9:
				b.box(0x2a2c30, 0.05, 0.006, pas * 0.45, (q - 4) * hw * 0.11, y - 0.006, z, pente)
			if k == 0:
				for q in 6:
					b.boulon((q - 2.5) * hw * 0.2, y - 0.007, z, "y", 0.0075)
	# ── échappement : écran thermique gaufré, colliers, silentblocs et leurs crochets ──
	if not ev:
		var zc: float = (A.cata as Vector3).z
		var sil0 := arz - 0.12
		var z1 := sil0 + 0.36
		var n := maxi(3, int((zc - 0.3 - z1) / 0.075))
		for k in n:
			var z := lerpf(zc - 0.28, z1, (k + 0.5) / n)
			b.box(K.shell, 0.17, 0.005 if k % 2 == 0 else 0.011, (zc - 0.28 - z1) / n * 0.98, xs, gc + 0.103, z)
		for zz: float in [zc - 0.21, (zc + sil0) / 2.0 + 0.16, sil0 + 0.33]:
			b.cyl(K.steel, 0.037, 0.037, 0.045, xs, gc + 0.055, zz, "z", 16)
			b.box(K.steel, 0.018, 0.02, 0.03, xs + 0.04, gc + 0.055, zz)
			b.boulon(xs + 0.052, gc + 0.055, zz, "x", 0.007)
		for zz: float in [zc - 0.5, sil0 + 0.2, zr + 0.6]:
			b.souple(K.steel, 0.005, [Vector3(xs - 0.05, gc + 0.06, zz), Vector3(xs - 0.105, gc + 0.08, zz), Vector3(xs - 0.11, gc + 0.12, zz)], 6)
			b.tor(K.rubber, 0.017, 0.008, xs - 0.108, gc + 0.1, zz, "z", 14)
		# réservoir : nervures, sangles boulonnées, tuyaux, absorbeur de vapeurs
		var ztk := arz + 0.6 if front else (zm - 0.1 if str(car.get("loc", "")) == "mid" else afz - 0.55)
		var tkw: float = float(X.W) * 0.22
		for sg: float in [-1.0, 1.0]:
			for k in (4 if sg != signf(xs) else 0):
				b.box(0x3d4045, tkw * 0.8, 0.012, 0.03, sg * (tkw / 2.0 + 0.07), gc + 0.022, ztk + (k - 1.5) * 0.17 + 0.03)
			for dz: float in [-0.26, 0.26]:
				b.boulon(sg * (float(X.W) * 0.25 + 0.005), gc + 0.012, ztk + dz, "y", 0.009)
		b.souple(K.rubber, 0.006, [Vector3(tkw * 0.55 + 0.07, gc + 0.01, ztk + 0.05), Vector3(0.12, gc + 0.03, ztk + 0.3), Vector3(-0.08, gc + 0.12, ztk + 0.48)])
		b.cyl(0x1c1d20, 0.05, 0.05, 0.16, -tkw - 0.12, gc + 0.12, ztk - 0.42, "x", 18)
	else:
		# batterie de traction : cuve nervurée, vis de pourtour, tuyaux d'eau, câbles orange
		var wb: float = float(X.W) * 0.7
		for k in 7:
			b.box(0x363b42, wb * 0.94, 0.01, 0.03, 0, gc + 0.004, zm + (k - 3) * lg * 0.085)
		for sg: float in [-1.0, 1.0]:
			b.box(K.alu, 0.04, 0.05, lg * 0.6, sg * wb * 0.5, gc + 0.06, zm)
			for k in 9:
				b.boulon(sg * wb * 0.5, gc + 0.032, zm + (k - 4) * lg * 0.07, "y", 0.009)
			b.souple(K.rubber, 0.012, [Vector3(sg * 0.12, gc + 0.08, zm + lg * 0.3), Vector3(sg * 0.14, gc + 0.1, afz - 0.4), Vector3(sg * 0.1, gc + 0.2, afz - 0.2)], 9)
		for x: float in [-0.03, 0.03]:
			b.souple(0xf06a0c, 0.012, [Vector3(x, gc + 0.09, zm + lg * 0.3), Vector3(x + 0.02, gc + 0.1, afz - 0.45), Vector3(x + 0.12, gc + 0.22, afz - 0.2)], 10)
		b.box(0xe0b010, 0.1, 0.002, 0.07, wb * 0.3, gc + 0.0035, zm + lg * 0.25)
	# ── arrière : câbles de frein à main, flexibles, bac de roue de secours, crochet ──
	for sg: float in [-1.0, 1.0]:
		b.souple(K.rubber, 0.006, [Vector3(sg * 0.02, gc + 0.11, zm + 0.1), Vector3(sg * 0.1, gc + 0.1, arz + 0.75), Vector3(sg * 0.36, gc + 0.13, arz + 0.42), Vector3(sg * (wxR - 0.17), rtR - 0.02, arz + 0.12)])
		b.souple(K.rubber, 0.006, [Vector3(sg * (wxR - 0.2), gc + 0.15, arz + 0.1), Vector3(sg * (wxR - 0.19), rtR + 0.02, arz + 0.06), Vector3(sg * (wxR - 0.13), rtR + 0.03, arz - 0.03)])
		b.boulon(sg * (wxR - 0.08), rtR - 0.09, arz + 0.02, "x", 0.01)
	if front and not ev and str(car.get("body", "")) != "roadster":
		var rb := minf(0.29, (arz - zr) * 0.36)
		var xb := -signf(xs) * maxf(0.06, rb + 0.1 - absf(xs) + 0.02)
		var zb := zr + rb + 0.14
		b.cyl(0x2f2c29, rb, rb * 0.93, 0.07, xb, gc + 0.1, zb, "y", 24)
		b.tor(0x3a3632, rb * 0.72, 0.008, xb, gc + 0.066, zb, "y", 28)
		b.cyl(K.rubber, 0.03, 0.03, 0.006, xb, gc + 0.064, zb, "y", 14)
	elif ev:
		for k in 5:
			b.box(0x423e39, hw * 0.9, 0.012, 0.03, 0, gc + 0.1 + 0.0, arz - 0.12 - k * 0.075)
	b.tor(K.sub, 0.028, 0.008, -0.42 * hw, gc + 0.06, zr + 0.1, "x", 16)
	# ── propulsion et quatre roues motrices : flectors, palier, ailettes du pont ──
	if drive != "fwd" and not ev and front:
		for z: float in [arz + 0.23, lerpf(arz, afz, 0.62)]:
			b.cyl(K.rubber, 0.062, 0.062, 0.03, 0, gc + 0.148, z, "z", 18)
			for k in 6:
				var a := k * TAU / 6.0
				b.boulon(cos(a) * 0.045, gc + 0.148 + sin(a) * 0.045, z + 0.02, "z", 0.007)
		for k in 6:
			b.box(K.alu, 0.012, 0.016, 0.22, (k - 2.5) * 0.045, gc + 0.045, arz)
		b.boulon(0.08, gc + 0.1, arz - 0.142, "z", 0.013)
	# le dessous d'une voiture qui roule : la boue et la poussière ternissent par plaques
	for j in b.g.p.size():
		var p := b.g.p[j]
		var t := sin(p.x * 9.1 + p.z * 3.3) * sin(p.z * 6.7 - p.x * 4.1) * 0.5 + 0.5
		b.g.c[j] = Color(b.g.c[j].lerp(Color(0.36, 0.32, 0.27, b.g.c[j].a), 0.05 + 0.13 * t), b.g.c[j].a)


## Géométrie d'une pièce amovible, centrée sur son pivot (usée ou neuve).
static func piece(ch: Dictionary, id: String, i: int, usee: bool) -> GeoVoiture:
	for pc: Dictionary in ch.pieces:
		if pc.id == id and int(pc.i) == i:
			return pc.geo_usee if usee else pc.geo_neuve
	return null
