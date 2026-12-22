class_name ChassisVoiture
extends RefCounted
## Le dessous de la voiture levée (portage de js/44c-meca-chassis.js) : plancher, tunnel, berceau, triangles, fusées,
## crémaillère, barre antiroulis, cardans, amortisseurs et ressorts, échappement (descente, catalyseur, FAP, silencieux),
## train arrière (essieu de torsion ou multibras), pont et arbre de transmission, réservoir et pompe. Un seul maillage
## coloré par sommet. Les pièces amovibles (amortisseur, rotule, roulement, cardan, catalyseur, FAP, sonde lambda,
## pompe à carburant) sont aussi décrites à part : `piece(id, i, usee)` rend leur géométrie centrée sur leur pivot.

const K := {
	"floor": 0x37332f, "tunnel": 0x2c2a27, "sub": 0x394048, "arm": 0x6b727a, "armAlu": 0xbcc2c9, "cast": 0x7d766c,
	"rubber": 0x151618, "chrome": 0xd2d6da, "steel": 0x8e949b, "zinc": 0xa9a894, "rust": 0x8a5634, "alu": 0xb0b6bd,
	"copper": 0xc27a3a, "grease": 0x6b4a1c, "oil": 0x3c2d1d, "inox": 0xa5aaae, "inoxO": 0x948c80, "shell": 0xc0c3c5,
	"heat": 0xd2b667, "fap": 0x8c9195, "muff": 0x9b9a92, "tail": 0xdfe2e5,
}
const IDS := ["amort", "rotule", "roulement", "cardan", "catalyseur", "fap", "sonde_lambda", "pompe_carburant"]


static func coul(hex: int) -> Color:
	return Color.hex((hex << 8) | 0xff)


## Constructeur coloré par sommet (VB de js/44c).
class Bloc:
	var g := GeoVoiture.new()

	func _mettre(geo: GeoVoiture, col: int) -> void:
		geo.colorer(ChassisVoiture.coul(col))
		g.ajouter(geo)

	func box(col: int, w: float, h: float, d: float, x: float, y: float, z: float, rx := 0.0, ry := 0.0, rz := 0.0) -> void:
		_mettre(GeoVoiture.bxg(w, h, d, Vector3(x, y, z), Vector3(rx, ry, rz)), col)

	## Cylindre (rayon haut, rayon bas, hauteur), axe y par défaut, "x" ou "z".
	func cyl(col: int, r1: float, r2: float, h: float, x: float, y: float, z: float, ax := "y", seg := 12) -> void:
		var rot := Vector3(PI / 2.0 if ax == "z" else 0.0, 0, PI / 2.0 if ax == "x" else 0.0)
		_mettre(GeoVoiture.cylindre(r1, r2, h, seg).tf(Vector3(x, y, z), rot), col)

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
		_mettre(GeoVoiture.cylindre(r1 if r2 < 0.0 else r2, r1, lg, seg).aligner((pa + pb) * 0.5, pb - pa), col)

	## Barre (boîte) d'un point à un autre.
	func bar(col: int, a: Array, b: Array, w: float, h: float) -> void:
		var pa := Vector3(a[0], a[1], a[2])
		var pb := Vector3(b[0], b[1], b[2])
		var lg := maxf(pa.distance_to(pb), 1e-4)
		var geo := GeoVoiture.boite(w, lg, h).aligner((pa + pb) * 0.5, pb - pa)
		_mettre(geo, col)

	## Solide de révolution : profil [[rayon, position le long de l'axe]…] de a vers dir.
	func lathe(col: int, prof: Array, a: Array, dir: Array, seg := 12) -> void:
		var pv := PackedVector2Array()
		for q: Array in prof:
			pv.append(Vector2(q[0], q[1]))
		_mettre(GeoVoiture.tour(pv, seg).aligner(Vector3(a[0], a[1], a[2]), Vector3(dir[0], dir[1], dir[2])), col)

	func helix(col: int, a: Array, dir: Array, R: float, r: float, tours: float, lg: float) -> void:
		_mettre(GeoVoiture.helice(R, r, tours, lg).aligner(Vector3(a[0], a[1], a[2]), Vector3(dir[0], dir[1], dir[2])), col)


## X : {topF, gc, hw, W, L, tF, tR, afz, arz, zf, zr, wxF, wxR, eZ, exX, zc, fuelZ, ubel (GeoVoiture)}
## Renvoie {complet: GeoVoiture, base: GeoVoiture, pieces: [{id, i, piv, dessin}], ancres: {}}.
static func construire(car: Dictionary, X: Dictionary) -> Dictionary:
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
		base.tube(K.muff, [xs, gc + 0.09, sil0 + 0.3], [xs, gc + 0.09, zr + 0.5], 0.085, 0.085, 16)
		base.tube(K.inox, [xs, yP + 0.015, sil0 + 0.32], [xs, gc + 0.09, sil0 + 0.3], 0.026, 0.026, 8)
		base.tube(K.tail, [xs, gc + 0.09, zr + 0.5], [xs, gc + 0.095, zr + 0.01], 0.035, 0.035, 12)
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
			base.helix(spring_c, [sg * (wxR - 0.22), rtR - 0.03, arz + 0.15], [0, 1, 0], 0.06, 0.0066, 6.5, 0.25)
			base.tube(0x4a5664, [sg * (wxR - 0.12), rtR, arz - 0.08], [sg * (wxR - 0.15), rtR + 0.16, arz - 0.08], 0.026, 0.026, 10)
			base.tube(K.chrome, [sg * (wxR - 0.15), rtR + 0.16, arz - 0.08], [sg * (wxR - 0.17), rtR + 0.34, arz - 0.08], 0.0095, 0.0095, 8)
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
			base.helix(spring_c, [sg * (wxR - 0.24), rtR - 0.06, arz - 0.12], [0, 1, 0], 0.06, 0.0066, 6.5, 0.27)
			base.tube(0x4a5664, [sg * (wxR - 0.125), rtR - 0.05, arz + 0.12], [sg * (wxR - 0.16), rtR + 0.15, arz + 0.12], 0.026, 0.026, 10)
			base.tube(K.chrome, [sg * (wxR - 0.16), rtR + 0.15, arz + 0.12], [sg * (wxR - 0.19), rtR + 0.32, arz + 0.12], 0.0095, 0.0095, 8)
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

	var complet := Bloc.new()
	complet.g = base.g.copie()
	for pc: Dictionary in pieces:
		(pc.dessin as Callable).call(complet, false)
	# les pièces amovibles sont dessinées tout de suite (usée et neuve) : le modèle, gardé dans le cache statique de la
	# fabrique, ne garde aucun Callable (règle d'ARCHITECTURE.md)
	for pc: Dictionary in pieces:
		for usee: bool in [true, false]:
			var b := Bloc.new()
			(pc.dessin as Callable).call(b, usee)
			pc["geo_usee" if usee else "geo_neuve"] = b.g.tf(-Vector3(pc.piv))
		pc.erase("dessin")
	return {"complet": complet.g, "base": base.g, "pieces": pieces, "ancres": A}


## Géométrie d'une pièce amovible, centrée sur son pivot (usée ou neuve).
static func piece(ch: Dictionary, id: String, i: int, usee: bool) -> GeoVoiture:
	for pc: Dictionary in ch.pieces:
		if pc.id == id and int(pc.i) == i:
			return pc.geo_usee if usee else pc.geo_neuve
	return null
