class_name DessinVoitureBE
extends Control
## Profil de la voiture en conception (portage de js/05-dessin-voiture.js : outline, kitSVG, carSVG) : silhouette selon la carrosserie et le
## style d'époque, vitrage, portes, roues, freins, pare-chocs, phares, rétroviseurs, ailerons. `moteur_visible` montre où il se loge.
##
##   var d := DessinVoitureBE.new()     d.montrer(conception, moteur, vehicule)     d.montrer(conception)  (vignette)

const VITRE := Color(0.13, 0.19, 0.26)
const NOIR := Color(0.07, 0.075, 0.09)
const CHROME := Color(0.78, 0.8, 0.83)
const LAMPE := Color(1.0, 0.95, 0.78)

var S := {}
var E: MoteurBE
var C: VehiculeBE
var moteur_visible := false
var _ech := 0.1
var _org := Vector2.ZERO


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true


func montrer(conception: Dictionary, moteur: MoteurBE = null, vehicule: VehiculeBE = null) -> void:
	S = conception
	E = moteur
	C = vehicule
	queue_redraw()


# ═══════════ Géométrie (mm, sol à 0, y vers le haut) ═══════════

## Polygone aux angles arrondis : chaque point = [x, y, rayon].
static func arrondir(pts: Array) -> PackedVector2Array:
	var r := PackedVector2Array()
	var n := pts.size()
	for i in n:
		var a := Vector2(pts[(i - 1 + n) % n][0], pts[(i - 1 + n) % n][1])
		var p := Vector2(pts[i][0], pts[i][1])
		var b := Vector2(pts[(i + 1) % n][0], pts[(i + 1) % n][1])
		var ra := minf(float(pts[i][2]), minf(p.distance_to(a), p.distance_to(b)) * 0.5)
		if ra < 1.0:
			r.append(p)
			continue
		var d := p + (a - p).normalized() * ra
		var f := p + (b - p).normalized() * ra
		for k in 9:
			var t := k / 8.0
			r.append(d.lerp(p, t).lerp(p.lerp(f, t), t))
	return r


## Silhouette d'une carrosserie dans un style (js/05 outline).
static func silhouette(b: Dictionary, dz: float, gc: float, sty: String) -> Dictionary:
	var formes: Dictionary = OutilsBE.table("STY_SHAPE")
	var sh: Dictionary = formes.get(sty, formes.moderne)
	var p0: Dictionary = b.p
	var p := {}
	for k: String in p0:
		p[k] = float(p0[k])
	var genre := str(b.kind)
	var L := float(b.L)
	var H := float(b.H) + dz + (minf(float(sh.H), 0.0) if genre == "roadster" else float(sh.H))
	var bas0 := gc + 25.0
	var bas := bas0 + float(sh.get("sill", 0.0))
	if formes.has(sty):
		p.cowlH = float(p0.cowlH) * float(sh.ch)
		p.noseH = minf(p.cowlH - 20.0, float(p0.noseH) * float(sh.nose))
		if genre != "roadster" and genre != "super":
			p.cowlX = OutilsBE.borne(float(p0.cowlX) + float(sh.cowl), float(p0.cowlX) - 200.0, float(p0.roofX1) - 120.0)
			p.roofX1 = maxf(p.cowlX + 70.0, p.cowlX + (float(p0.roofX1) - float(p0.cowlX)) * float(sh.ws))
			if genre != "pickup":
				var rk := float(sh.rk)
				p.roofX2 = OutilsBE.borne(lerpf(p0.roofX2, float(p0.deckX) - 60.0, rk) if rk >= 0.0 else lerpf(p0.roofX2, p.roofX1 + 350.0, -rk), p.roofX1 + 300.0, float(p0.deckX) - 50.0)
				p.deckH = minf(float(p0.deckH) * float(sh.dk), H - dz - float(p.drop) - 140.0)
				p.tailH = minf(float(p0.tailH) * float(sh.tk), p.deckH + 10.0)
		elif genre == "super":
			p.tailH = float(p0.tailH) * minf(1.06, float(sh.tk))
	var pt := [[30.0, bas, 45.0], [0.0, bas + 0.45 * (p.noseH + dz - bas), 80.0], [45.0, p.noseH + dz, 120.0], [p.cowlX * 0.5, p.noseH + (p.cowlH - p.noseH) * 0.7 + dz, 500.0], [p.cowlX, p.cowlH + dz, 170.0]]
	var vitre := []
	var pare_brise := []
	if genre == "roadster":
		pt.append_array([[2700.0, p.cowlH - 25.0 + dz, 260.0], [3060.0, p.deckH + 50.0 + dz, 260.0], [p.deckX, p.deckH + dz, 150.0]])
		pare_brise = [[p.cowlX + 40.0, p.cowlH + dz + 5.0, 0.0], [p.roofX1 - 30.0, H - 10.0, 20.0], [p.roofX1 + 25.0, H - 10.0, 20.0], [p.cowlX + 170.0, p.cowlH + dz + 5.0, 0.0]]
	else:
		var pk := genre == "pickup"
		pt.append_array([[p.roofX1, H, 270.0], [p.roofX2, H - p.drop, 90.0 if pk else 300.0], [p.deckX, p.deckH + dz, 40.0 if pk else 130.0]])
		vitre = [[p.cowlX + 75.0, p.cowlH + dz + 28.0, 30.0], [p.roofX1 + 55.0, H - 62.0, 110.0]]
		if pk:
			vitre.append_array([[p.roofX2 - 70.0, H - p.drop - 62.0, 80.0], [p.roofX2 - 40.0, p.deckH + dz + 28.0, 30.0]])
		else:
			var f := float(b.get("gl", 0.8))
			vitre.append_array([[p.roofX2 - 45.0, H - p.drop - 66.0, 130.0], [lerpf(p.roofX2, p.deckX, f) - 55.0, maxf(p.deckH + dz + 28.0, lerpf(H - p.drop, p.deckH + dz, f) - 48.0), 40.0]])
	pt.append_array([[L - 20.0, p.tailH + dz, 70.0], [L, bas + 0.5 * (p.tailH + dz - bas), 70.0], [L - 35.0, bas, 45.0]])
	for q: Array in pt:
		q[2] = float(q[2]) * float(sh.r)
	return {"caisse": pt, "vitre": vitre, "pare_brise": pare_brise, "H": H, "bas": bas, "bas0": bas0, "nez": p.noseH + dz, "arriere": p.tailH + dz, "cowlX": p.cowlX, "cowlY": p.cowlH + dz, "p": p}


func _v(x: float, y: float) -> Vector2:
	return _org + Vector2(x, -y) * _ech


func _poly(pts: Array, c: Color) -> void:
	_plein(arrondir(pts.map(func(q: Array) -> Array: return q if q.size() > 2 else [q[0], q[1], 0.0])), c)


func _plein(p: PackedVector2Array, c: Color) -> void:
	var q := PackedVector2Array()
	for x in p:
		var e := _v(x.x, x.y)
		if q.is_empty() or q[-1].distance_squared_to(e) > 0.01:
			q.append(e)
	if q.size() > 3 and q[0].distance_squared_to(q[-1]) < 0.01:
		q.remove_at(q.size() - 1)
	if q.size() < 3 or Geometry2D.triangulate_polygon(q).is_empty():
		return
	draw_colored_polygon(q, c)
	q.append(q[0])
	draw_polyline(q, c, 1.0, true)


func _rond(x: float, y: float, r: float, c: Color) -> void:
	draw_circle(_v(x, y), r * _ech, c, true, -1.0, true)


func _trait(pts: Array, c: Color, ep: float) -> void:
	var q := PackedVector2Array()
	for p: Array in pts:
		q.append(_v(p[0], p[1]))
	draw_polyline(q, c, maxf(1.0, ep * _ech), true)


func _rect(x: float, y: float, l: float, h: float, r: float, c: Color) -> void:   # y = bas du rectangle
	_poly([[x, y, r], [x + l, y, r], [x + l, y + h, r], [x, y + h, r]], c)


# ═══════════ Dessin ═══════════

func _draw() -> void:
	if S.is_empty() or size.x < 20.0:
		return
	var b := OutilsBE.t("BODY", S.body)
	var gc := float(S.gc) if S.has("gc") else float(b.gc0)
	var dz := gc - float(b.gc0)
	var ol := silhouette(b, dz, gc, str(S.get("style", "")))
	var L := float(b.L)
	var H := float(ol.H)
	var large := maxf(L, 5000.0) + 500.0
	_ech = minf(size.x / large, size.y / (maxf(H, 1700.0) + 420.0))
	_org = Vector2(size.x * 0.5 - L * 0.5 * _ech, size.y - 130.0 * _ech)
	var peinture := Color(str(S.get("paint", "#1f5fa8")))
	var monte := S.has("rim")
	var od := C.od if C else (float(S.rim) * 25.4 + 2.0 * float(S.tireW) * float(S.profile) / 100.0 if monte else float(b.tireMax) * 0.93)
	var R := minf(od, float(b.tireMax)) * 0.5
	var aR := R + OutilsBE.borne(48.0 + dz * 0.5, 30.0, 130.0) + ({"hippo": 110.0, "classique": 80.0}.get(S.get("style"), 0.0) as float)
	var fx := float(b.FO)
	var rx := fx + float(b.WB)
	var genre := str(b.kind)
	var toit: bool = ["hatch", "wagon", "suv"].has(genre)
	var bas := float(ol.bas)
	var ar := float(ol.arriere)
	# ombre
	draw_set_transform(_v(L * 0.5, -6.0), 0.0, Vector2(1.0, 0.06))
	draw_circle(Vector2.ZERO, L * 0.52 * _ech, Color(0, 0, 0, 0.45), true, -1.0, true)
	draw_set_transform(Vector2.ZERO)
	if S.get("wing") == "wing" and not toit:
		_poly([[L - 330, ar - 10], [L - 290, ar - 10], [L - 250, ar + 200], [L - 300, ar + 200]], NOIR)
		_poly([[L - 480, ar + 215, 14], [L - 50, ar + 262, 14], [L - 42, ar + 232, 14], [L - 470, ar + 186, 14]], NOIR)
	if S.get("splitter"):
		_poly([[-80, bas - 10], [300, bas - 10], [300, bas + 16], [-80, bas + 6]], NOIR)
	var caisse := arrondir(ol.caisse)
	_plein(caisse, peinture)
	# reflet du haut et ombre du bas, découpés dans la caisse
	for x: Array in [[H * 0.62, H + 50.0, Color(1, 1, 1, 0.10)], [H * 0.78, H + 50.0, Color(1, 1, 1, 0.08)], [0.0, bas + (H - bas) * 0.22, Color(0, 0, 0, 0.18)], [0.0, bas + (H - bas) * 0.1, Color(0, 0, 0, 0.18)]]:
		for q in Geometry2D.intersect_polygons(caisse, PackedVector2Array([Vector2(-50, x[0]), Vector2(L + 50, x[0]), Vector2(L + 50, x[1]), Vector2(-50, x[1])])):
			_plein(q, x[2])
	for cx: float in [fx, rx]:
		for q in Geometry2D.intersect_polygons(caisse, _disque(cx, R, aR)):
			_plein(q, Color(0.02, 0.02, 0.03))
	_vitrage(b, ol, peinture, fx, rx, aR)
	if S.has("wing") and S.wing != "none" and toit:
		var ext := 150.0 if S.wing == "lip" else 310.0
		var ry := H - float(ol.p.drop)
		var x2 := float(ol.p.roofX2)
		_poly([[x2 - 90, ry + 4], [x2 + ext, ry - 14], [x2 + ext - 12, ry - 44], [x2 - 40, ry - 34]], NOIR)
	if S.get("wing") == "lip" and not toit:
		_poly([[L - 250, ar + 2], [L - 18, ar + 64], [L - 6, ar + 44], [L - 40, ar - 6]], NOIR)
	if monte:
		_roue(fx, R, str(S.brakeF), float(S.brakeFd))
		_roue(rx, R, str(S.brakeR), float(S.brakeRd))
	else:
		for cx: float in [fx, rx]:
			_rond(cx, R, R, Color(0.1, 0.1, 0.11))
			_rond(cx, R, R * 0.62, Color(0.62, 0.64, 0.68))
	_equipement(b, ol, peinture, fx, rx, R, aR)
	if moteur_visible and E:
		_moteur(ol, gc, fx, rx)


static func _disque(x: float, y: float, r: float) -> PackedVector2Array:
	var p := PackedVector2Array()
	for i in 32:
		p.append(Vector2(x + cos(i * TAU / 32.0) * r, y + sin(i * TAU / 32.0) * r))
	return p


func _vitrage(b: Dictionary, ol: Dictionary, peinture: Color, fx: float, rx: float, aR: float) -> void:
	var fente := Color(0, 0, 0, 0.45)
	var bas := float(ol.bas)
	if (ol.vitre as Array).is_empty():
		_poly(ol.pare_brise, VITRE.lightened(0.15))
		var y := float(ol.cowlY) - 25.0
		_poly([[2560, y - 10, 20], [2575, y + 175, 40], [2700, y + 175, 40], [2740, y - 10, 20]], NOIR)
		_trait([[2620, y - 12], [2620, bas + 60]], fente, 10.0)
		_rect(2370, y - 104, 130, 24, 10, NOIR)
		return
	var g: Array = ol.vitre
	var vitre := arrondir(g)
	_plein(vitre, VITRE)
	for q in Geometry2D.intersect_polygons(vitre, PackedVector2Array([Vector2(g[0][0], g[0][1]), Vector2(g[1][0], g[1][1]), Vector2(g[1][0] + 260.0, g[1][1]), Vector2(g[0][0] + 420.0, g[0][1])])):
		_plein(q, Color(1, 1, 1, 0.07))
	var montants: Array = (b.pill as Array).map(func(t: float) -> float: return lerpf(g[0][0], g[3][0], t))
	for x: float in montants:
		for q in Geometry2D.intersect_polygons(vitre, PackedVector2Array([Vector2(x - 30, 0), Vector2(x + 30, 0), Vector2(x + 30, 3000), Vector2(x - 30, 3000)])):
			_plein(q, peinture)
	var ceinture := func(x: float) -> float: return lerpf(g[0][1], g[3][1], OutilsBE.borne((x - g[0][0]) / (g[3][0] - g[0][0]), 0.0, 1.0))
	var xf := maxf(fx + aR + 35.0, g[0][0] - 70.0)
	_trait([[xf, ceinture.call(xf) - 8.0], [xf, bas + 60.0]], fente, 10.0)
	var portes: Array = [g[2][0] + 30.0] if b.kind == "super" else ([montants[0], g[3][0] + 10.0] if b.kind == "pickup" else montants.slice(0, 2))
	for x: float in portes:
		x = minf(x, rx - aR - 28.0)
		_trait([[x, ceinture.call(x) - 8.0], [x, bas + 60.0]], fente, 10.0)
		_rect(x - 250.0, ceinture.call(x) - 94.0, 130, 24, 10, NOIR)


func _roue(cx: float, R: float, frein: String, dia: float) -> void:
	var rr := minf(float(S.rim) * 12.7, R - 28.0)
	_rond(cx, R, R, Color(0.075, 0.075, 0.085))
	_rond(cx, R, rr, Color(0.2, 0.21, 0.23))
	_rond(cx, R, maxf(60.0, minf(dia * 0.5, rr - (30.0 if frein == "drum" else 22.0))), Color(0.35, 0.36, 0.38) if frein == "drum" else (Color(0.42, 0.4, 0.42) if frein == "ccm" else Color(0.62, 0.63, 0.66)))
	if frein != "drum" and S.rimType != "steel":
		draw_arc(_v(cx, R), (minf(dia * 0.5, rr - 22.0) - 22.0) * _ech, -2.5, -1.75, 10, Color(0.8, 0.16, 0.12), maxf(1.5, 42.0 * _ech), true)
	var alu := Color(0.8, 0.82, 0.85)
	if S.rimType == "steel":
		_rond(cx, R, rr - 14.0, Color(0.5, 0.52, 0.56))
		for i in 8:
			_rond(cx + cos(i * PI / 4.0) * rr * 0.62, R + sin(i * PI / 4.0) * rr * 0.62, rr * 0.1, NOIR)
	else:
		var n := 10 if S.rimType == "forged" else 5
		for i in n:
			var a := i * TAU / n + PI / 2.0
			_trait([[cx, R], [cx + cos(a) * (rr - 10.0), R + sin(a) * (rr - 10.0)]], alu, rr * (0.1 if n == 10 else 0.24))
		draw_arc(_v(cx, R), (rr - 8.0) * _ech, 0.0, TAU, 40, alu, maxf(1.0, 16.0 * _ech), true)
	_rond(cx, R, rr * 0.2, Color(0.55, 0.57, 0.6))


## Ailes séparées, pare-chocs, phares, feux, rétroviseurs (js/05 kitSVG).
func _equipement(b: Dictionary, ol: Dictionary, peinture: Color, fx: float, rx: float, R: float, aR: float) -> void:
	var L := float(b.L)
	var bas := float(ol.bas)
	var s0 := float(ol.bas0)
	var nez := float(ol.nez)
	var ar := float(ol.arriere)
	var sty := str(S.get("style", ""))
	if sty == "hippo" or sty == "classique":
		for cx: float in [fx, rx]:
			var aile := PackedVector2Array()
			var yb := minf(R, s0 + 40.0)
			for i in 19:
				var a := PI - i * PI / 18.0
				aile.append(Vector2(cx + cos(a) * (aR + 38.0), yb + sin(a) * (aR + 38.0)))
			for i in 19:
				var a := i * PI / 18.0
				aile.append(Vector2(cx + cos(a) * (aR - 12.0), yb + sin(a) * (aR - 12.0)))
			_plein(aile, NOIR if sty == "hippo" else peinture.darkened(0.12))
		_rect(fx + R + 60.0, s0 - 12.0, rx - fx - 2.0 * R - 120.0, 34, 10, NOIR)
		_rect(-20.0, nez + 30.0 - maxf(80.0, nez + 50.0 - bas), 70, maxf(80.0, nez + 50.0 - bas), 18, CHROME)
	match sty:
		"profile":
			_plein(_demi_disque(rx, R, aR + 10.0), peinture.darkened(0.06))
		"ponton", "ailerons":
			var y := bas + 0.55 * (nez - bas)
			_trait([[fx + aR + 40.0, y], [L - 260.0, y + 30.0]], CHROME, 16.0)
		"tendu", "moderne":
			var y := bas + 0.72 * (nez - bas)
			_trait([[180.0, y + 10.0], [L - 180.0, y + 60.0]], Color(0, 0, 0, 0.22), 10.0)
	if sty == "ailerons":
		_poly([[L - 760, ar], [L - 330, ar + 25], [L - 30, ar + 190], [L - 10, ar]], peinture.lightened(0.05))
	for x: Array in [[-45.0, 240.0, bas + 0.32 * (nez - bas)], [L - 240.0, L + 45.0, bas + 0.32 * (ar - bas)]]:
		var l := float(x[1]) - float(x[0])
		match str(S.get("bumper", "")):
			"chrome":
				_rect(x[0], x[2] - 23.0, l, 46, 23, CHROME)
			"massif":
				_rect(x[0] - 20.0, x[2] - 37.0, l + 40.0, 74, 28, CHROME)
			"caout":
				_rect(x[0] - 30.0, x[2] - 35.0, l + 60.0, 69, 14, NOIR)
			"carbone":
				_rect(x[0], x[2] - 16.0, l, 32, 8, Color(0.14, 0.14, 0.16))
			"bouclier":
				_trait([[x[0] + 40.0, x[2] + 27.0], [x[1] - 20.0, x[2] + 27.0]], Color(0, 0, 0, 0.35), 8.0)
	var hx := 150.0 if sty == "hippo" or sty == "classique" else 120.0
	match str(S.get("lights", "")):
		"acet", "elec":
			var r := 62.0 if S.lights == "acet" else 80.0
			var cy := nez + (r + 20.0 if hx == 150.0 else -r - 10.0)
			_trait([[hx, cy - r], [hx, nez - 10.0]], NOIR, 18.0)
			_rond(hx, cy, r, CHROME)
			_rond(hx - r * 0.55, cy, r * 0.62, LAMPE)
		"rond":
			_rond(95, nez - 75.0, 70, CHROME)
			_rond(95, nez - 75.0, 56, LAMPE)
		"escam":
			_poly([[60, nez + 4.0], [300, nez + 14.0], [300, nez - 6.0], [70, nez - 14.0]], NOIR)
		"halo":
			_rect(14, nez - 108.0, 196, 78, 6, LAMPE)
		"xenon":
			_poly([[14, nez - 120.0], [40, nez - 30.0], [260, nez - 8.0], [240, nez - 70.0]], Color(0.86, 0.93, 1.0))
		"led", "laser":
			_poly([[14, nez - 60.0], [40, nez - 22.0], [300, nez - 4.0], [285, nez - 34.0]], NOIR)
			_trait([[44, nez - 32.0], [288, nez - 16.0]], Color(0.75, 0.9, 1.0) if S.lights == "led" else Color(0.45, 0.75, 1.0), 12.0)
	_poly([[L - 14, ar - 110.0], [L - 32, ar - 28.0], [L - 200, ar - 22.0], [L - 190, ar - 84.0]], Color(0.78, 0.1, 0.09))
	var g: Array = ol.vitre
	var mx: float = (float(g[0][0]) if not g.is_empty() else float(ol.cowlX) + 60.0) - 20.0
	var my: float = (float(g[0][1]) if not g.is_empty() else float(ol.cowlY)) + 10.0
	match str(S.get("mirrors", "")):
		"aile":
			_trait([[fx + 40.0, nez + 10.0], [fx + 40.0, nez + 90.0]], NOIR, 12.0)
			_rect(fx + 6.0, nez + 82.0, 68, 48, 22, CHROME)
		"porte", "elec":
			_rect(mx - 14.0, my, 120, 80, 32, CHROME if S.mirrors == "porte" else peinture.lightened(0.08))
		"camera":
			_poly([[mx, my], [mx + 60, my + 10], [mx + 60, my + 36], [mx, my + 30]], NOIR)


static func _demi_disque(x: float, y: float, r: float) -> PackedVector2Array:
	var p := PackedVector2Array()
	for i in 19:
		p.append(Vector2(x + cos(i * PI / 18.0) * r, y + sin(i * PI / 18.0) * r))
	return p


## Encombrement du moteur et de la transmission, en transparence (js/05, vue écorchée).
func _moteur(ol: Dictionary, gc: float, fx: float, rx: float) -> void:
	var pos := str(S.enginePos)
	var l := E.wid if pos == "FT" else E.len_
	var x0 := rx - 40.0
	match pos:
		"FL":
			x0 = maxf(140.0, fx - 0.3 * l)
		"FT":
			x0 = maxf(140.0, fx - 0.6 * l)
		"MR":
			x0 = rx - 170.0 - l
	var y0 := gc + 95.0
	var h := OutilsBE.borne(minf(E.hgt, float(ol.nez if pos.begins_with("F") else ol.arriere) - y0 - 30.0), 160.0, 900.0)
	var ok := bool(C.fit.ok) if C else true
	var c := Color(0.35, 0.85, 1.0, 0.55) if ok else Color(1.0, 0.35, 0.25, 0.65)
	if S.drive == "awd" or (S.drive == "rwd" and pos.begins_with("F")):
		_trait([[x0 + l * 0.5, gc + 165.0], [rx if pos.begins_with("F") else fx, gc + 165.0]], Color(1, 1, 1, 0.4), 40.0)
	_rect(x0, y0, l, h, 34, c)
	var police := get_theme_default_font()
	draw_string(police, _v(x0, y0 + h * 0.5) + Vector2(0, 6), str(E.c.lab), HORIZONTAL_ALIGNMENT_CENTER, l * _ech, 15, Color.WHITE)
