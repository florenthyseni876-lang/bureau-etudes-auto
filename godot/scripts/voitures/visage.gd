class_name VisageVoiture
extends RefCounted
## Face avant (js/44b §10) : optiques (débord sur l'aile, projecteurs, feux de jour), calandre, prises d'air, jupe, et
## les signatures de marque SANS LOGO (forme de la calandre et dessin des feux de jour seulement).

const A := preload("res://scripts/voitures/appliques.gd")
const O := preload("res://scripts/voitures/optiques.gd")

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

## Style de face par marque : calandre et signature lumineuse SEULEMENT. Écart volontaire avec js/44b (MARQUES) : aucune
## forme d'emblème ni de calandre déposée (losange, double chevron, « V », double haricot…) n'est dessinée — règle
## « aucun logo » de la version commerciale. Toutes les marques ont le même support d'emblème neutre (plaque lisse).
const MARQUES := {"BMW": "verticale", "Mercedes-Benz": "lames", "Audi": "cadre", "Peugeot": "griffe", "Renault": "c",
	"Dacia": "y", "Volkswagen": "horiz", "Škoda": "horiz", "Opel": "horiz", "Citroën": "double_trait", "Nissan": "cadre", "Ford": "cadre"}

## Formes d'emblème de marque : aucune ne doit être construite (vérifié par tests/domaines/voitures.gd).
const EMBLEMES_INTERDITS := ["losange", "chevron", "haricot", "etoile", "hexa", "ford", "renault"]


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
		o.dark.append(A.applique(S, true, A.disque(cx, cy, r * 1.2), 2, 28, 0.004))
		o.chrome.append(O.cuvette(S, true, cx, cy, r * 1.13, 0.010, -0.9, 28))
		O.parabole(S, o, cx, cy, r)
		o.lens.append(O.cuvette(S, true, cx, cy, r * 1.03, 0.022, -0.7, 28, 0.016))
		return c
	var tour := float(L.get("tour", 0.0))
	o.dark.append(O.peau(S, true, c, 0.007, 0.003, 0.0045, tour))
	var clair := bool(L.get("clair", false))
	(o.chrome if clair else o.dark).append(O.peau(S, true, c, 0.0, 0.004, 0.0125, tour))
	if clair:
		phare_classique(S, o, c, L)
	else:
		phare_moderne(S, o, c, L)
	o.lens.append(O.peau(S, true, c, 0.0, 0.006, O.GLACE, tour))
	if tour > 0.0 and not clair:
		# feu de jour : le fil lumineux continue sur l'aile, le long du haut de l'optique
		var z0 := S.z_bout(true, absf(c[1].x) * 0.92, (c[1].y + c[2].y) / 2.0) - 0.03
		o.head.append(A.applique_flanc(S, sg, func(s: float, t: float) -> Vector2:
			return _q(z0 - s * tour * 0.6, lerpf(c[1].y, lerpf(c[1].y, c[2].y, 0.55), pow(s * 0.65 + 0.08, 1.4)) - 0.014 - t * 0.008), 8, 1, 0.018))
	return c


## Optique à fond noir : deux projecteurs lenticulaires (un seul si la place manque) et cloisons.
static func phare_moderne(S: FormeCaisse, o: Dictionary, c: Array, L: Dictionary) -> void:
	var large := absf(c[1].x - c[0].x)
	var r := minf(0.04, float(L.h) * 0.37)
	var ts := [0.3, 0.68] if large > r * 5.2 else [0.58]
	for t: float in ts:
		var m: Vector2 = ((c[0] as Vector2).lerp(c[1], t) + (c[3] as Vector2).lerp(c[2], t)) / 2.0
		O.projecteur(S, o, m.x, m.y - 0.002, r)
	# cloisons claires entre les projecteurs : le fond ne reste pas vide
	var t0: float = 0.49 if ts.size() == 2 else 0.24
	for k in 3:
		var t := t0 + (k - 1) * 0.028
		var a: Vector2 = (c[0] as Vector2).lerp(c[1], t)
		var b: Vector2 = (c[3] as Vector2).lerp(c[2], t)
		o.trim.append(O.lame(S, true, a.lerp(b, 0.25), a.lerp(b, 0.75), 0.004, 0.016, 0.016))


## Optique à fond clair des années 1990 et 2000 : grande parabole de croisement, plus petite de route, clignotant orange.
static func phare_classique(S: FormeCaisse, o: Dictionary, c: Array, L: Dictionary) -> void:
	var r := minf(0.062, float(L.h) * 0.43)
	var deux := int(L.get("ronds", 0)) == 2
	for q: Array in ([[0.3, 0.92], [0.7, 1.0]] if deux else [[0.24, 0.72], [0.62, 1.0]]):
		var m: Vector2 = ((c[0] as Vector2).lerp(c[1], q[0]) + (c[3] as Vector2).lerp(c[2], q[0])) / 2.0
		O.parabole(S, o, m.x, m.y, r * float(q[1]))
	if not deux:
		var m: Vector2 = ((c[0] as Vector2).lerp(c[1], 0.92) + (c[3] as Vector2).lerp(c[2], 0.92)) / 2.0
		o.amber.append(O.cuvette(S, true, m.x, m.y, r * 0.5, 0.017, 1.2, 16))


static func feux_de_jour(S: FormeCaisse, o: Dictionary, v: Dictionary, c: Array, sg: float) -> void:
	var a: Vector2 = c[0]
	var b: Vector2 = c[1]
	var d: Vector2 = c[3]
	var e: Vector2 = c[2]
	if bool((v.lampe as Dictionary).get("clair", false)) or float((v.lampe as Dictionary).get("rond", 0.0)) > 0.0:
		return   # avant les feux de jour à diodes ; les ronds ont le leur
	var i0 := 0.06
	if v.drl == "ligne":
		var p := d.lerp(e, i0)
		o.head.append(A.applique(S, true, A.quad([_q(p.x, p.y + 0.015), _q(e.x, e.y + 0.015), _q(e.x, e.y + 0.007), _q(p.x, p.y + 0.007)]), 8, 1, A.INTERNE - 0.004))
	elif v.drl == "c":
		var p := a.lerp(b, i0)
		o.head.append(A.applique(S, true, A.quad([_q(p.x, p.y - 0.007), _q(b.x, b.y - 0.007), _q(b.x, b.y - 0.015), _q(p.x, p.y - 0.015)]), 8, 1, A.INTERNE - 0.004))
	else:
		for k in 3:
			var x0 := lerpf(a.x, b.x, 0.15 + k * 0.28)
			var x1 := lerpf(a.x, b.x, 0.15 + k * 0.28 + 0.2)
			var y := lerpf(a.y, b.y, 0.25 + k * 0.28) - 0.009
			o.head.append(A.applique(S, true, A.quad([_q(x0, y), _q(x1, y), _q(x1, y - 0.01), _q(x0, y - 0.01)]), 3, 1, A.INTERNE))


static func calandre(S: FormeCaisse, o: Dictionary, v: Dictionary, yh: float) -> void:
	var g: Dictionary = v.calandre
	var hw := S.hw
	if float(g.w) <= 0.0:
		return
	var yt := yh - 0.01
	var yb := yt - float(g.h)
	var w := minf(hw * float(g.w), hw * float(v.lampe.xi) - 0.035)
	S.reperes.bas_calandre = yb
	var wb := w * float(g.get("evase", 0.94))   # evase > 1 : calandre trapézoïdale, plus large en bas (308)
	var c := [_q(-w, yt), _q(w, yt), _q(wb, yb), _q(-wb, yb)]
	O.ouverture(S, o, true, c, 0.016 if int(g.barres) != 1 else 0.024, str(S.car.get("cat", "")) == "sport", minf(0.03, float(g.h) * 0.4))
	(o.chrome if g.cadre else o.trim).append(O.cerclage(S, true, c, 0.009 if g.cadre else 0.007, minf(0.03, float(g.h) * 0.4)))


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
	O.ouverture(S, o, true, [_q(-w, y1), _q(w, y1), _q(w * 0.92, y0), _q(-w * 0.92, y0)], 0.026, false, 0.035, 0.0115)
	for sg: float in [-1.0, 1.0]:
		var xi := sg * (w + 0.05)
		var xo := sg * hw * 0.95
		var cy := y0 + float(p.h) * 0.55
		o.dark.append(O.peau(S, true, [_q(xi, y1 + 0.03), _q(xo, y1 + 0.06), _q(xo, y0 + 0.01), _q(xi + sg * 0.03, y0)], 0.0, 0.003, 0.007))
		o.trim.append(A.applique(S, true, A.quad([_q(xi, y1 + 0.038), _q(xo, y1 + 0.068), _q(xo, y1 + 0.052), _q(xi, y1 + 0.022)]), 6, 1, A.BORD))
		# antibrouillard : cuvette et glace bombée (éteint, donc pas la matière des phares)
		var xb := lerpf(xi, xo, 0.55)
		o.trim.append(O.cuvette(S, true, xb, cy, 0.042, 0.011, -0.8))
		o.mirror.append(O.cuvette(S, true, xb, cy, 0.031, 0.02, 1.5))
		o.lens.append(O.cuvette(S, true, xb, cy, 0.032, 0.022, -0.6, 20, 0.008))
	o.trim.append(A.applique(S, true, A.quad([_q(-hw * 0.9, y0 - 0.02), _q(hw * 0.9, y0 - 0.02), _q(hw * 0.9, y0 - 0.055), _q(-hw * 0.9, y0 - 0.055)]), 16, 1, A.BORD))


## Bas de pare-chocs en plastique noir sur toute la largeur (deux tons).
static func jupe(S: FormeCaisse, o: Dictionary, front: bool, y0: float, h: float) -> void:
	var hw := S.hw * 0.97
	o.trim.append(A.applique(S, front, A.quad([_q(-hw, y0 + h), _q(hw, y0 + h), _q(hw, y0), _q(-hw, y0)]), 24, 2, A.FOND))


## Cadre chromé bombé autour d'un quadrilatère.
static func cadre_chrome(S: FormeCaisse, o: Dictionary, c: Array, e: float) -> void:
	o.chrome.append(O.cerclage(S, true, c, e * 1.5, 0.02))


## Calandre large à barres verticales et cadre chromé (une seule ouverture : pas de double haricot).
static func calandre_verticale(S: FormeCaisse, o: Dictionary, yt: float) -> void:
	var w := S.hw * 0.4
	var yb := yt - 0.11
	S.reperes.bas_calandre = yb
	var c := [_q(-w, yt), _q(w, yt), _q(w * 0.94, yb), _q(-w * 0.94, yb)]
	o.dark.append(A.applique(S, true, A.quad(c), 14, 4, A.FOND))
	cadre_chrome(S, o, c, 0.006)
	for k in range(1, 12):
		var x := lerpf(-w * 0.95, w * 0.95, k / 12.0)
		o.trim.append(A.applique(S, true, A.quad([_q(x + 0.004, yt - 0.01), _q(x - 0.004, yt - 0.01), _q(x - 0.004, yb + 0.01), _q(x + 0.004, yb + 0.01)]), 1, 4, A.BORD))


## Grande calandre large et basse à lames horizontales chromées.
static func calandre_lames(S: FormeCaisse, o: Dictionary, yt: float) -> void:
	var w := S.hw * 0.5
	var yb := yt - 0.115
	S.reperes.bas_calandre = yb
	var c := [_q(-w, yt), _q(w, yt), _q(w * 0.93, yb), _q(-w * 0.93, yb)]
	o.dark.append(A.applique(S, true, A.quad(c), 16, 4, A.FOND))
	cadre_chrome(S, o, c, 0.008)
	for k in range(1, 5):
		var y := lerpf(yt, yb, k / 5.0)
		o.chrome.append(A.applique(S, true, A.quad([_q(-w * 0.95, y + 0.004), _q(w * 0.95, y + 0.004), _q(w * 0.95, y - 0.004), _q(-w * 0.95, y - 0.004)]), 16, 1, A.BORD))


## Griffes : trois traits lumineux obliques DANS l'optique, côté aile (js/44b les laisse pendre dessous : on dirait des coulures).
static func griffes(S: FormeCaisse, o: Dictionary, c: Array, sg: float) -> void:
	for k in 3:
		var t := 0.5 + k * 0.13
		var yh := lerpf(c[0].y, c[1].y, t) - 0.012
		var yb := lerpf(c[3].y, c[2].y, t) + 0.012
		var x := lerpf(c[3].x, c[2].x, t)
		o.head.append(A.applique(S, true, A.quad([_q(x, yh), _q(x + sg * 0.013, yh), _q(x + sg * 0.021, yb), _q(x + sg * 0.008, yb)]), 1, 4, A.INTERNE))


## C lumineux le long du bord intérieur de l'optique (et branche qui descend dans le bouclier : Clio V).
static func c_lumineux(S: FormeCaisse, o: Dictionary, c: Array, sg: float) -> void:
	var a: Vector2 = c[0]
	var d: Vector2 = c[3]
	var e: Vector2 = c[2]
	var w := 0.014
	var x := a.x
	o.head.append(A.applique(S, true, A.quad([_q(x, a.y - 0.004), _q(x + sg * w, a.y - 0.004), _q(x + sg * w, d.y + 0.004), _q(x, d.y + 0.004)]), 1, 6, A.INTERNE))
	var lx := lerpf(a.x, e.x, 0.45)
	o.head.append(A.applique(S, true, A.quad([_q(x, a.y - 0.004), _q(lx, a.y - 0.004), _q(lx, a.y - 0.018), _q(x, a.y - 0.018)]), 4, 1, A.INTERNE))
	o.head.append(A.applique(S, true, A.quad([_q(x, d.y + 0.018), _q(lx, d.y + 0.018), _q(lx, d.y + 0.004), _q(x, d.y + 0.004)]), 4, 1, A.INTERNE))
	var c_bas := float(S.sh.get("cBas", 0.0))
	if c_bas > 0.0:
		var xo := e.x - sg * 0.03
		o.head.append(A.applique(S, true, A.quad([_q(xo - sg * 0.016, e.y - 0.004), _q(xo, e.y - 0.004), _q(xo - sg * 0.01, e.y - c_bas), _q(xo - sg * 0.026, e.y - c_bas)]), 1, 6, A.INTERNE))


## 308 et 3008 : « croc » de feu de jour, une barre verticale sous l'angle de l'optique, dans son logement noir.
static func crocs(S: FormeCaisse, o: Dictionary, c: Array, sg: float) -> void:
	var yb: float = lerpf(c[3].y, c[2].y, 0.8)
	var h := float(S.sh.crocs)
	var x := lerpf(c[3].x, c[2].x, 0.8)
	var forme := func(m: float) -> Callable:
		return A.quad([_q(x - sg * m, yb + 0.004), _q(x + sg * (0.022 + m), yb + 0.004), _q(x + sg * (0.008 + m), yb - h - m), _q(x - sg * (0.004 + m), yb - h - m)])
	o.dark.append(A.applique(S, true, forme.call(0.011), 2, 6, A.BORD))
	o.head.append(A.applique(S, true, forme.call(0.0), 1, 6, A.SAILLIE))


## Support d'emblème NEUTRE, identique pour toutes les marques : petite plaque rectangulaire lisse, sans aucun motif.
static func support_neutre(S: FormeCaisse, o: Dictionary, y: float) -> void:
	var c := [_q(-0.055, y + 0.022), _q(0.055, y + 0.022), _q(0.055, y - 0.022), _q(-0.055, y - 0.022)]
	o.dark.append(A.applique(S, true, A.quad(A.elargi(c, 0.006)), 4, 2, A.VERRE))
	o.chrome.append(A.applique(S, true, A.quad(c), 4, 2, A.SAILLIE + 0.006))
	S.reperes["embleme"] = "neutre"


static func _avec_calandre(v: Dictionary, g: Dictionary) -> Dictionary:
	var vv := v.duplicate()
	var cal: Dictionary = (v.calandre as Dictionary).duplicate()
	cal.merge(g, true)
	vv.calandre = cal
	return vv


## Faces de marque sans logo : forme de la calandre et signature lumineuse ; vrai si le style dessine sa calandre.
static func face_de_marque(S: FormeCaisse, o: Dictionary, v: Dictionary, yh: float, marque: String, cotes: Array) -> bool:
	var hw := S.hw
	if marque == "c":
		# calandre basse et horizontale (signature en C dans les optiques : c_lumineux)
		calandre(S, o, _avec_calandre(v, {"w": 0.44, "h": 0.055, "bas": 0.07, "cadre": false, "barres": 2, "evase": 0.96}), yh)
		return true
	if marque == "y":
		# barre chromée horizontale jusqu'aux optiques, Y lumineux dans chaque optique (signature lumineuse)
		calandre(S, o, _avec_calandre(v, {"w": 0.42, "h": 0.075, "bas": 0.06, "cadre": false, "barres": 0}), yh)
		var xo := absf(cotes[0][0].x)
		o.chrome.append(A.applique(S, true, A.quad([_q(-xo, yh - 0.034), _q(xo, yh - 0.034), _q(xo, yh - 0.05), _q(-xo, yh - 0.05)]), 30, 1, A.VERRE + 0.01))
		for c: Array in cotes:
			A.y_lumineux(S, o.head, true, c, A.INTERNE)
		return true
	if marque == "double_trait":
		# deux traits chromés horizontaux qui relient les feux de jour (droits : pas de chevrons)
		calandre(S, o, _avec_calandre(v, {"w": 0.40, "h": 0.06, "barres": 0}), yh)
		var xo := absf(cotes[0][1].x) * 0.98
		for k in 2:
			var y0 := yh - 0.012 - k * 0.03
			A.trait_sur_face(S, o.chrome, true, _q(-xo, y0), _q(xo, y0), 0.012, A.VERRE + 0.012)
		return true
	if marque == "cadre":
		# grande calandre trapézoïdale cerclée de chrome
		var w := minf(hw * 0.44, hw * float(v.lampe.xi) - 0.035)
		var yt := yh - 0.012
		var yb := yt - 0.12
		calandre(S, o, _avec_calandre(v, {"w": 0.44, "h": 0.12, "barres": 3, "evase": 1.1}), yh)
		cadre_chrome(S, o, [_q(-w, yt), _q(w, yt), _q(w * 1.1, yb), _q(-w * 1.1, yb)], 0.006)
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
	if marque == "verticale":
		calandre_verticale(S, o, yh - 0.01)
	elif marque == "lames":
		calandre_lames(S, o, yh - 0.01)
	elif not face_de_marque(S, o, v, yh, marque, cotes):
		calandre(S, o, v, yh)
	for k in 2:
		var sg := 1.0 if k == 0 else -1.0
		if float(S.sh.get("crocs", 0.0)) > 0.0:
			crocs(S, o, cotes[k], sg)
		elif bool(lampe.get("clair", false)):
			pass   # pas de signature à diodes sur une optique d'avant 2010
		elif marque == "griffe":
			griffes(S, o, cotes[k], sg)
		elif marque == "c":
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
	support_neutre(S, o, yh - 0.035)
	jupe(S, o, true, S.gc + 0.1, 0.1)
	prise_d_air(S, o, v)
	var c: Array = cotes[0]
	var yp := yh - float(lampe.h) * 0.5
	return Vector3((c[0].x + c[1].x) / 2.0 * 0.8, yp, S.z_bout(true, absf(c[0].x), yp) + A.VERRE)
