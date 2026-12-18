class_name VisageVoiture
extends RefCounted
## Face avant (js/44b §10) : optiques (débord sur l'aile, projecteurs, feux de jour), calandre, prises d'air, jupe, et
## les signatures de marque SANS LOGO (forme de la calandre et dessin des feux de jour seulement).

const A := preload("res://scripts/voitures/appliques.gd")

## Visages : lampe {xi, xo (fractions de la demi-largeur), h, mont, tour, rond}, calandre {w, h, bas, cadre, barres},
## prise {w, h}, drl (feux de jour) : "ligne" | "c" | "trois". js/44b, VISAGES.
const VISAGES := {
	"std": {"lampe": {"xi": 0.34, "xo": 0.97, "h": 0.115, "mont": 0.035, "tour": 0.16}, "calandre": {"w": 0.46, "h": 0.08, "bas": 0.07, "cadre": false, "barres": 3}, "prise": {"w": 0.80, "h": 0.14}, "drl": "ligne"},
	"pointu": {"lampe": {"xi": 0.38, "xo": 0.98, "h": 0.095, "mont": 0.05, "tour": 0.22}, "calandre": {"w": 0.42, "h": 0.07, "bas": 0.06, "cadre": false, "barres": 2}, "prise": {"w": 0.78, "h": 0.14}, "drl": "c"},
	"rond": {"lampe": {"xi": 0.44, "xo": 0.82, "h": 0.11, "mont": 0.0, "rond": 0.075}, "calandre": {"w": 0.36, "h": 0.065, "bas": 0.08, "cadre": false, "barres": 0}, "prise": {"w": 0.62, "h": 0.11}, "drl": "ligne"},
	"sport": {"lampe": {"xi": 0.40, "xo": 0.98, "h": 0.085, "mont": 0.045, "tour": 0.2}, "calandre": {"w": 0.60, "h": 0.07, "bas": 0.06, "cadre": false, "barres": 3}, "prise": {"w": 0.96, "h": 0.17}, "drl": "trois"},
	"suv": {"lampe": {"xi": 0.44, "xo": 0.96, "h": 0.10, "mont": 0.035, "tour": 0.18}, "calandre": {"w": 0.62, "h": 0.13, "bas": 0.04, "cadre": true, "barres": 3}, "prise": {"w": 0.74, "h": 0.13}, "drl": "c"},
	"utilitaire": {"lampe": {"xi": 0.40, "xo": 0.97, "h": 0.15, "mont": 0.0, "tour": 0.1}, "calandre": {"w": 0.50, "h": 0.09, "bas": 0.09, "cadre": false, "barres": 2}, "prise": {"w": 0.78, "h": 0.10}, "drl": "ligne"},
	"prestige": {"lampe": {"xi": 0.42, "xo": 0.98, "h": 0.10, "mont": 0.04, "tour": 0.2}, "calandre": {"w": 0.52, "h": 0.12, "bas": 0.02, "cadre": true, "barres": 5}, "prise": {"w": 0.90, "h": 0.15}, "drl": "ligne"},
	"ferme": {"lampe": {"xi": 0.40, "xo": 0.98, "h": 0.09, "mont": 0.045, "tour": 0.2}, "calandre": {"w": 0.30, "h": 0.05, "bas": 0.07, "cadre": false, "barres": 0}, "prise": {"w": 0.64, "h": 0.12}, "drl": "ligne"},
}

## Signatures de marque (formes seulement, aucun logo). js/44b, MARQUES.
const MARQUES := {"BMW": "haricot", "Mercedes-Benz": "etoile", "Audi": "hexa", "Peugeot": "griffe", "Renault": "renault",
	"Dacia": "dacia", "Volkswagen": "horiz", "Škoda": "horiz", "Opel": "horiz", "Citroën": "chevrons", "Nissan": "v", "Ford": "ford"}


static func _q(a: float, b: float) -> Vector2:
	return Vector2(a, b)


static func lampe_avant(S: FormeCaisse, o: Dictionary, v: Dictionary, yh: float, sg: float) -> Array:
	var hw := S.hw
	var L: Dictionary = v.lampe
	var xi := sg * hw * float(L.xi)
	var xo := sg * hw * float(L.xo)
	var h := float(L.h)
	var mont := float(L.mont)
	var etage := float(L.get("etage", 0.0))
	if etage > 0.0:
		# optiques sur deux étages (ajout Godot, C3) : feu de jour fin à la hauteur du capot, phare plus bas
		var dj := [_q(xi, yh), _q(xo, yh + mont), _q(xo, yh + mont - 0.02), _q(xi, yh - 0.02)]
		o.dark.append(A.applique(S, true, A.quad(A.elargi(dj, 0.006)), 8, 2, A.FOND))
		o.head.append(A.applique(S, true, A.quad(dj), 10, 2, A.SAILLIE))
		yh -= etage
	var c := [_q(xi, yh), _q(xo, yh + mont), _q(xo, yh - h + mont * 0.5), _q(xi, yh - h)]   # l'optique monte sur l'aile
	if float(L.get("rond", 0.0)) > 0.0:
		var r := float(L.rond)
		var cx := sg * hw * (float(L.xi) + float(L.xo)) / 2.0
		var cy := yh - h * 0.5
		o.dark.append(A.applique(S, true, A.disque(cx, cy, r * 1.22), 2, 20, A.FOND))
		o.chrome.append(A.applique(S, true, A.disque(cx, cy, r * 1.08), 2, 20, A.BORD))
		o.lens.append(A.applique(S, true, A.disque(cx, cy, r), 3, 20, A.VERRE))
		o.head.append(A.applique(S, true, A.disque(cx, cy, r * 0.42), 2, 14, A.SAILLIE))
		return c
	o.dark.append(A.applique(S, true, A.quad(A.elargi(c, 0.012)), 5, 5, A.FOND))
	o.chrome.append(A.applique(S, true, A.quad(c), 6, 3, A.BORD))
	o.lens.append(A.applique(S, true, A.quad(c), 8, 4, A.VERRE))
	if int(L.get("ronds", 0)) == 2:
		deux_ronds(S, o, c, L)
	else:
		projecteurs(S, o, c, L)
	if float(L.get("tour", 0.0)) > 0.0:
		phare_sur_aile(S, o, c, L, sg)
	return c


## L'optique déborde sur l'aile : son coin extérieur se prolonge vers l'arrière sur `tour` m, en s'effilant.
static func phare_sur_aile(S: FormeCaisse, o: Dictionary, c: Array, L: Dictionary, sg: float) -> void:
	var yT: float = c[1].y
	var yB: float = c[2].y
	var z0 := S.z_bout(true, absf(c[1].x) * 0.92, (yT + yB) / 2.0) - 0.002
	var lg := float(L.tour)
	var forme := func(m: float, rel: float) -> GeoVoiture:
		var fn := func(s: float, t: float) -> Vector2:
			var z := z0 - s * lg
			var haut := lerpf(yT + m, lerpf(yT, yB, 0.55) + m * 0.5, pow(s, 1.3))
			var bas := lerpf(yB - m, lerpf(yT, yB, 0.8) - m * 0.5, s * s)
			return Vector2(z, lerpf(haut, bas, t))
		return A.applique_flanc(S, sg, fn, 8, 3, rel)
	o.dark.append(forme.call(0.01, A.FOND))
	o.chrome.append(forme.call(0.0, A.BORD))
	o.lens.append(forme.call(0.0, A.VERRE))
	# fil lumineux (feu de jour) le long du haut de l'optique
	var fil := func(s: float, t: float) -> Vector2:
		return Vector2(z0 - s * lg * 0.75, lerpf(yT, lerpf(yT, yB, 0.55), pow(s, 1.3)) - 0.012 - t * 0.011)
	o.head.append(A.applique_flanc(S, sg, fil, 8, 1, A.SAILLIE))


## Projecteur rond (couronne chromée, cœur sombre, point lumineux) et réflecteur à lamelles côté intérieur.
static func projecteurs(S: FormeCaisse, o: Dictionary, c: Array, L: Dictionary) -> void:
	var cy: float = (c[0].y + c[3].y) / 2.0 - 0.004
	var r := minf(0.042, float(L.h) * 0.36)
	var cx := lerpf(c[0].x, c[1].x, 0.66)
	o.chrome.append(A.applique(S, true, A.disque(cx, cy, r), 2, 16, A.VERRE + 0.006))
	o.dark.append(A.applique(S, true, A.disque(cx, cy, r * 0.74), 2, 14, A.SAILLIE + 0.004))
	o.head.append(A.applique(S, true, A.disque(cx + signf(cx) * r * 0.12, cy, r * 0.3), 2, 10, A.SAILLIE + 0.014))
	var x0 := lerpf(c[0].x, c[1].x, 0.12)
	var x1 := lerpf(c[0].x, c[1].x, 0.4)
	for k in 3:
		var y := cy + (k - 1) * float(L.h) * 0.22
		o.dark.append(A.applique(S, true, A.quad([_q(x0, y + 0.005), _q(x1, y + 0.005), _q(x1, y - 0.005), _q(x0, y - 0.005)]), 6, 1, A.SAILLIE + 0.004))


## Deux optiques rondes sous la même glace (Golf IV).
static func deux_ronds(S: FormeCaisse, o: Dictionary, c: Array, L: Dictionary) -> void:
	var cy: float = (c[0].y + c[3].y) / 2.0 - 0.003
	var r := minf(0.045, float(L.h) * 0.4)
	for t: float in [0.3, 0.7]:
		var cx := lerpf(c[0].x, c[1].x, t)
		o.chrome.append(A.applique(S, true, A.disque(cx, cy, r), 2, 16, A.VERRE + 0.006))
		o.dark.append(A.applique(S, true, A.disque(cx, cy, r * 0.72), 2, 14, A.SAILLIE + 0.004))
		o.head.append(A.applique(S, true, A.disque(cx, cy, r * 0.32), 2, 10, A.SAILLIE + 0.014))


static func feux_de_jour(S: FormeCaisse, o: Dictionary, v: Dictionary, c: Array, sg: float) -> void:
	var a: Vector2 = c[0]
	var b: Vector2 = c[1]
	var d: Vector2 = c[3]
	var e: Vector2 = c[2]
	if v.drl == "ligne":
		o.head.append(A.applique(S, true, A.quad([_q(d.x, d.y - 0.012), _q(e.x, e.y - 0.012), _q(e.x, e.y - 0.026), _q(d.x, d.y - 0.026)]), 8, 2, A.VERRE))
	elif v.drl == "c":
		o.head.append(A.applique(S, true, A.quad([_q(a.x, a.y + 0.004), _q(b.x, b.y + 0.004), _q(b.x, b.y - 0.012), _q(a.x, a.y - 0.012)]), 8, 2, A.SAILLIE))
	else:
		for k in 3:
			var x0 := lerpf(a.x, b.x, 0.15 + k * 0.28)
			var x1 := lerpf(a.x, b.x, 0.15 + k * 0.28 + 0.2)
			var y := a.y - 0.02 - k * 0.002
			o.head.append(A.applique(S, true, A.quad([_q(x0, y), _q(x1, y), _q(x1, y - 0.03), _q(x0, y - 0.03)]), 3, 2, A.SAILLIE))
	var hw := S.hw
	var ia := [_q(sg * hw * 0.88, e.y + 0.05), _q(sg * hw * 0.97, e.y + 0.055), _q(sg * hw * 0.97, e.y + 0.012), _q(sg * hw * 0.88, e.y + 0.012)]
	o.amber.append(A.applique(S, true, A.quad(ia), 4, 2, A.BORD))


static func calandre(S: FormeCaisse, o: Dictionary, v: Dictionary, yh: float) -> void:
	var g: Dictionary = v.calandre
	var hw := S.hw
	if float(g.w) <= 0.0:
		return
	var yt := yh - 0.01
	var yb := yt - float(g.h)
	var w := minf(hw * float(g.w), hw * float(v.lampe.xi) - 0.035)
	var wb := w * float(g.get("evase", 0.94))   # evase > 1 : calandre trapézoïdale, plus large en bas (308)
	o.dark.append(A.applique(S, true, A.quad([_q(-w, yt), _q(w, yt), _q(wb, yb), _q(-wb, yb)]), 12, 3, A.FOND))
	var barres := int(g.barres)
	for k in barres:
		var y := yt - (k + 0.5) * float(g.h) / barres
		o.trim.append(A.applique(S, true, A.quad([_q(-w * 0.96, y + 0.004), _q(w * 0.96, y + 0.004), _q(w * 0.96, y - 0.004), _q(-w * 0.96, y - 0.004)]), 12, 1, A.BORD))
	if g.cadre:
		o.chrome.append(A.applique(S, true, A.quad([_q(-w - 0.01, yt + 0.012), _q(w + 0.01, yt + 0.012), _q(w + 0.01, yt + 0.002), _q(-w - 0.01, yt + 0.002)]), 12, 1, A.VERRE))
		o.chrome.append(A.applique(S, true, A.quad([_q(-w * 0.95 - 0.01, yb - 0.002), _q(w * 0.95 + 0.01, yb - 0.002), _q(w * 0.95 + 0.01, yb - 0.012), _q(-w * 0.95 - 0.01, yb - 0.012)]), 12, 1, A.VERRE))
	else:
		o.chrome.append(A.applique(S, true, A.quad([_q(-w - 0.008, yb - 0.002), _q(w + 0.008, yb - 0.002), _q(w + 0.008, yb - 0.01), _q(-w - 0.008, yb - 0.01)]), 12, 1, A.VERRE))


## Bas du bouclier : grande entrée d'air à lames, écopes d'angle et antibrouillards (ou le « sourire » de la Twingo II).
static func prise_d_air(S: FormeCaisse, o: Dictionary, v: Dictionary) -> void:
	var p: Dictionary = v.prise
	var hw := S.hw
	var y0 := S.gc + 0.13
	var y1 := y0 + float(p.h)
	var w := minf(hw * float(p.w), hw * 0.66)
	if float(S.sh.get("sourire", 0.0)) > 0.0:
		var ws := hw * 0.78
		var yc := y0 + 0.05
		var k := float(S.sh.sourire)
		var arc := func(m: float, ep2: float) -> Callable:
			return func(s2: float, t: float) -> Vector2:
				var x := -ws + 2.0 * ws * s2
				var yb := yc + k * pow(x / ws, 2)
				return Vector2(x * (1.0 + m), yb - m * 0.5 + t * ep2)
		o.dark.append(A.applique(S, true, arc.call(0.0, 0.075), 24, 3, A.FOND))
		o.trim.append(A.applique(S, true, arc.call(0.0, 0.012), 24, 1, A.BORD))
		o.trim.append(A.applique(S, true, A.quad([_q(-hw * 0.9, y0 - 0.03), _q(hw * 0.9, y0 - 0.03), _q(hw * 0.9, y0 - 0.065), _q(-hw * 0.9, y0 - 0.065)]), 16, 1, A.BORD))
		return
	o.dark.append(A.applique(S, true, A.quad([_q(-w, y1), _q(w, y1), _q(w * 0.92, y0), _q(-w * 0.92, y0)]), 14, 3, A.FOND))
	for sg: float in [-1.0, 1.0]:
		var xi := sg * (w + 0.05)
		var xo := sg * hw * 0.95
		var cy := y0 + float(p.h) * 0.55
		o.dark.append(A.applique(S, true, A.quad([_q(xi, y1 + 0.03), _q(xo, y1 + 0.06), _q(xo, y0 + 0.01), _q(xi + sg * 0.03, y0)]), 6, 4, A.FOND))
		o.trim.append(A.applique(S, true, A.quad([_q(xi, y1 + 0.038), _q(xo, y1 + 0.068), _q(xo, y1 + 0.052), _q(xi, y1 + 0.022)]), 6, 1, A.BORD))
		o.head.append(A.applique(S, true, A.disque(lerpf(xi, xo, 0.55), cy, 0.03), 2, 12, A.BORD))
	o.trim.append(A.applique(S, true, A.quad([_q(-hw * 0.9, y0 - 0.02), _q(hw * 0.9, y0 - 0.02), _q(hw * 0.9, y0 - 0.055), _q(-hw * 0.9, y0 - 0.055)]), 16, 1, A.BORD))
	for k in range(1, 4):
		var y := lerpf(y0, y1, k / 4.0)
		var l := w * lerpf(0.9, 1.0, k / 4.0) * 0.8
		o.trim.append(A.applique(S, true, A.quad([_q(-l, y + 0.004), _q(l, y + 0.004), _q(l, y - 0.004), _q(-l, y - 0.004)]), 14, 1, A.BORD))


## Bas de pare-chocs en plastique noir sur toute la largeur (deux tons).
static func jupe(S: FormeCaisse, o: Dictionary, front: bool, y0: float, h: float) -> void:
	var hw := S.hw * 0.97
	o.trim.append(A.applique(S, front, A.quad([_q(-hw, y0 + h), _q(hw, y0 + h), _q(hw, y0), _q(-hw, y0)]), 24, 2, A.FOND))


## Cadre chromé fin autour d'un quadrilatère.
static func cadre_chrome(S: FormeCaisse, o: Dictionary, c: Array, e: float) -> void:
	var a: Vector2 = c[0]
	var b: Vector2 = c[1]
	var d: Vector2 = c[2]
	var f: Vector2 = c[3]
	var seg := func(p: Vector2, q: Vector2) -> Array:
		return [_q(p.x, p.y + e), _q(q.x, q.y + e), _q(q.x, q.y - e), _q(p.x, p.y - e)]
	var vert := func(p: Vector2, q: Vector2) -> Array:
		return [_q(p.x - e, p.y), _q(p.x + e, p.y), _q(q.x + e, q.y), _q(q.x - e, q.y)]
	o.chrome.append(A.applique(S, true, A.quad(seg.call(a, b)), 8, 1, A.VERRE))
	o.chrome.append(A.applique(S, true, A.quad(seg.call(f, d)), 8, 1, A.VERRE))
	o.chrome.append(A.applique(S, true, A.quad(vert.call(a, f)), 1, 6, A.VERRE))
	o.chrome.append(A.applique(S, true, A.quad(vert.call(b, d)), 1, 6, A.VERRE))


## Double haricot : deux grandes ouvertures contiguës, cadre chromé, barres verticales.
static func haricot(S: FormeCaisse, o: Dictionary, yt: float) -> void:
	var hw := S.hw
	var yb := yt - 0.125
	for sg: float in [-1.0, 1.0]:
		var c := [_q(sg * 0.014, yt), _q(sg * hw * 0.21, yt), _q(sg * hw * 0.185, yb), _q(sg * 0.014, yb)]
		o.dark.append(A.applique(S, true, A.quad(c), 10, 4, A.FOND))
		cadre_chrome(S, o, c, 0.006)
		for k in range(1, 5):
			var x := lerpf(sg * 0.014, sg * hw * 0.2, k / 5.0)
			o.trim.append(A.applique(S, true, A.quad([_q(x + 0.004, yt - 0.01), _q(x - 0.004, yt - 0.01), _q(x - 0.004, yb + 0.01), _q(x + 0.004, yb + 0.01)]), 1, 4, A.BORD))


## Grande calandre large et basse à lames horizontales chromées.
static func etoile(S: FormeCaisse, o: Dictionary, yt: float) -> void:
	var w := S.hw * 0.5
	var yb := yt - 0.115
	var c := [_q(-w, yt), _q(w, yt), _q(w * 0.93, yb), _q(-w * 0.93, yb)]
	o.dark.append(A.applique(S, true, A.quad(c), 16, 4, A.FOND))
	cadre_chrome(S, o, c, 0.008)
	for k in range(1, 5):
		var y := lerpf(yt, yb, k / 5.0)
		o.chrome.append(A.applique(S, true, A.quad([_q(-w * 0.95, y + 0.004), _q(w * 0.95, y + 0.004), _q(w * 0.95, y - 0.004), _q(-w * 0.95, y - 0.004)]), 16, 1, A.BORD))


## Calandre hexagonale unique, cadre chromé, lames verticales.
static func hexa(S: FormeCaisse, o: Dictionary, yt: float) -> void:
	var rx := S.hw * 0.3
	var ry := 0.058
	var cy := yt - ry - 0.005
	var fond := func(s: float, t: float) -> Vector2:
		return Vector2(rx * s * cos(t * TAU), cy + ry * s * sin(t * TAU))
	var cercle := func(s: float, t: float) -> Vector2:
		return Vector2(rx * (0.9 + 0.1 * s) * cos(t * TAU), cy + ry * (0.9 + 0.1 * s) * sin(t * TAU))
	o.dark.append(A.applique(S, true, fond, 2, 6, A.FOND))
	o.chrome.append(A.applique(S, true, cercle, 1, 6, A.VERRE))
	for k in range(-4, 5):
		var x := rx * k / 5.0
		o.trim.append(A.applique(S, true, A.quad([_q(x + 0.004, cy + ry * 0.8), _q(x - 0.004, cy + ry * 0.8), _q(x - 0.004, cy - ry * 0.8), _q(x + 0.004, cy - ry * 0.8)]), 1, 4, A.BORD))


## Griffes : trois traits lumineux obliques sous chaque optique.
static func griffes(S: FormeCaisse, o: Dictionary, c: Array, sg: float) -> void:
	var yb: float = c[3].y
	for k in 3:
		var x := lerpf(c[3].x, c[2].x, 0.5 + k * 0.15)
		o.head.append(A.applique(S, true, A.quad([_q(x, yb + 0.004), _q(x + sg * 0.014, yb + 0.004), _q(x + sg * 0.02, yb - 0.075), _q(x + sg * 0.006, yb - 0.075)]), 1, 4, A.SAILLIE))


## C lumineux le long du bord intérieur de l'optique (et branche qui descend dans le bouclier : Clio V).
static func c_lumineux(S: FormeCaisse, o: Dictionary, c: Array, sg: float) -> void:
	var a: Vector2 = c[0]
	var d: Vector2 = c[3]
	var e: Vector2 = c[2]
	var w := 0.014
	var x := a.x
	o.head.append(A.applique(S, true, A.quad([_q(x, a.y - 0.004), _q(x + sg * w, a.y - 0.004), _q(x + sg * w, d.y + 0.004), _q(x, d.y + 0.004)]), 1, 6, A.SAILLIE))
	var lx := lerpf(a.x, e.x, 0.45)
	o.head.append(A.applique(S, true, A.quad([_q(x, a.y - 0.004), _q(lx, a.y - 0.004), _q(lx, a.y - 0.018), _q(x, a.y - 0.018)]), 4, 1, A.SAILLIE))
	o.head.append(A.applique(S, true, A.quad([_q(x, d.y + 0.018), _q(lx, d.y + 0.018), _q(lx, d.y + 0.004), _q(x, d.y + 0.004)]), 4, 1, A.SAILLIE))
	var c_bas := float(S.sh.get("cBas", 0.0))
	if c_bas > 0.0:
		var xo := e.x - sg * 0.03
		o.head.append(A.applique(S, true, A.quad([_q(xo - sg * 0.016, e.y - 0.004), _q(xo, e.y - 0.004), _q(xo - sg * 0.01, e.y - c_bas), _q(xo - sg * 0.026, e.y - c_bas)]), 1, 6, A.SAILLIE))


## 308 : « crocs » de feux de jour, deux traits verticaux qui tombent de l'optique dans le bouclier.
static func crocs(S: FormeCaisse, o: Dictionary, c: Array, sg: float) -> void:
	var yb: float = c[3].y
	var h := float(S.sh.crocs)
	for k in 2:
		var x := lerpf(c[3].x, c[2].x, 0.22 + k * 0.16)
		o.head.append(A.applique(S, true, A.quad([_q(x, yb - 0.006), _q(x + sg * 0.016, yb - 0.006), _q(x + sg * 0.012, yb - h), _q(x - sg * 0.004, yb - h)]), 1, 5, A.SAILLIE))


## Support d'emblème en losange, en relief (la forme seule, sans logo).
static func losange(S: FormeCaisse, o: Dictionary, y: float) -> void:
	var r := 0.065
	var f := func(m: float, rel: float) -> GeoVoiture:
		var fn := func(s2: float, t: float) -> Vector2:
			var a := s2 * TAU
			var k := 1.0 / (absf(cos(a)) + absf(sin(a)))
			return Vector2(cos(a) * k * (r + m) * t * 0.82, y + sin(a) * k * (r + m) * t)
		return A.applique(S, true, fn, 16, 2, rel)
	o.dark.append(f.call(0.012, A.VERRE))
	o.chrome.append(f.call(0.0, A.SAILLIE + 0.006))


static func _avec_calandre(v: Dictionary, g: Dictionary) -> Dictionary:
	var vv := v.duplicate()
	var cal: Dictionary = (v.calandre as Dictionary).duplicate()
	cal.merge(g, true)
	vv.calandre = cal
	return vv


## Faces de marque sans logo : forme de la calandre et signature lumineuse ; vrai si la marque dessine sa calandre.
static func face_de_marque(S: FormeCaisse, o: Dictionary, v: Dictionary, yh: float, marque: String, cotes: Array) -> bool:
	var hw := S.hw
	if marque == "renault":
		calandre(S, o, _avec_calandre(v, {"w": 0.44, "h": 0.055, "bas": 0.07, "cadre": false, "barres": 2, "evase": 0.96}), yh)
		losange(S, o, yh - 0.04)
		return true
	if marque == "dacia":
		calandre(S, o, _avec_calandre(v, {"w": 0.42, "h": 0.075, "bas": 0.06, "cadre": false, "barres": 0}), yh)
		var xo := absf(cotes[0][0].x)
		o.chrome.append(A.applique(S, true, A.quad([_q(-xo, yh - 0.034), _q(xo, yh - 0.034), _q(xo, yh - 0.05), _q(-xo, yh - 0.05)]), 30, 1, A.VERRE + 0.01))
		for c: Array in cotes:
			A.y_lumineux(S, o.head, true, c, A.SAILLIE)
		return true
	if marque == "chevrons":
		calandre(S, o, _avec_calandre(v, {"w": 0.40, "h": 0.06, "barres": 0}), yh)
		var xo := absf(cotes[0][1].x) * 0.98
		for k in 2:
			var y0 := yh - 0.012 - k * 0.03
			A.trait_sur_face(S, o.chrome, true, _q(-xo, y0), _q(0, y0 + 0.03), 0.016, A.VERRE + 0.012)
			A.trait_sur_face(S, o.chrome, true, _q(0, y0 + 0.03), _q(xo, y0), 0.016, A.VERRE + 0.012)
		return true
	if marque == "v":
		calandre(S, o, _avec_calandre(v, {"w": 0.42, "h": 0.12, "barres": 4, "evase": 0.6}), yh)
		var w := minf(hw * 0.42, hw * float(v.lampe.xi) - 0.035)
		A.trait_sur_face(S, o.chrome, true, _q(-w - 0.01, yh - 0.005), _q(0, yh - 0.15), 0.02, A.VERRE + 0.01)
		A.trait_sur_face(S, o.chrome, true, _q(0, yh - 0.15), _q(w + 0.01, yh - 0.005), 0.02, A.VERRE + 0.01)
		return true
	if marque == "ford":
		var w := minf(hw * 0.44, hw * float(v.lampe.xi) - 0.035)
		var yt := yh - 0.012
		var yb := yt - 0.12
		calandre(S, o, _avec_calandre(v, {"w": 0.44, "h": 0.12, "barres": 3, "evase": 1.18}), yh)
		cadre_chrome(S, o, [_q(-w, yt), _q(w, yt), _q(w * 1.18, yb), _q(-w * 1.18, yb)], 0.006)
		return true
	return false


## Face avant complète ; renvoie la position d'un phare (pour les projecteurs de nuit).
static func visage(S: FormeCaisse, o: Dictionary) -> Vector3:
	var base: Dictionary = VISAGES.get(str(S.sh.get("visage", "std")), VISAGES.std)
	var lampe: Dictionary = (base.lampe as Dictionary).duplicate()
	lampe.merge(S.sh.get("lampe", {}), true)
	var cal: Dictionary = (base.calandre as Dictionary).duplicate()
	cal.merge(S.sh.get("calandre", {}), true)
	var prise: Dictionary = (base.prise as Dictionary).duplicate()
	prise.merge(S.sh.get("prise", {}), true)
	var v := {"lampe": lampe, "calandre": cal, "prise": prise, "drl": S.sh.get("drl", base.drl)}
	var yh := minf(maxf(S.gc + 0.46, S.hn - 0.07), S.hn - 0.04)
	var cotes := [lampe_avant(S, o, v, yh, 1.0), lampe_avant(S, o, v, yh, -1.0)]
	feux_de_jour(S, o, v, cotes[0], 1.0)
	feux_de_jour(S, o, v, cotes[1], -1.0)
	var marque := str(S.sh.get("marque", MARQUES.get(str(S.car.get("mk", "")), "")))
	if marque == "haricot":
		haricot(S, o, yh - 0.01)
	elif marque == "etoile":
		etoile(S, o, yh - 0.01)
	elif marque == "hexa":
		hexa(S, o, yh - 0.01)
	elif not face_de_marque(S, o, v, yh, marque, cotes):
		calandre(S, o, v, yh)
	for k in 2:
		var sg := 1.0 if k == 0 else -1.0
		if float(S.sh.get("crocs", 0.0)) > 0.0:
			crocs(S, o, cotes[k], sg)
		elif marque == "griffe":
			griffes(S, o, cotes[k], sg)
		elif marque == "c" or marque == "renault":
			c_lumineux(S, o, cotes[k], sg)
	var xo := S.hw * float(lampe.xo)
	if S.sh.get("joncNoir", false):
		# Golf : jonc noir brillant qui traverse la calandre fine et les deux optiques
		var y := yh - 0.03
		var l := xo * 0.97
		o.dark.append(A.applique(S, true, A.quad([_q(-l, y + 0.011), _q(l, y + 0.011), _q(l, y - 0.011), _q(-l, y - 0.011)]), 30, 1, A.VERRE + 0.012))
	elif marque == "horiz":
		# trait chromé horizontal qui traverse la calandre et les optiques
		var y := yh - 0.01 - 0.035
		var l := xo * 0.92
		o.chrome.append(A.applique(S, true, A.quad([_q(-l, y + 0.005), _q(l, y + 0.005), _q(l, y - 0.005), _q(-l, y - 0.005)]), 30, 1, A.VERRE + 0.01))
	if str(S.sh.get("embleme", "")) == "losange" and marque != "renault":
		losange(S, o, yh - 0.01 - float(cal.h) * 0.5)
	jupe(S, o, true, S.gc + 0.1, 0.1)
	prise_d_air(S, o, v)
	var c: Array = cotes[0]
	var yp := yh - float(lampe.h) * 0.5
	return Vector3((c[0].x + c[1].x) / 2.0 * 0.8, yp, S.z_bout(true, absf(c[0].x), yp) + A.VERRE)
