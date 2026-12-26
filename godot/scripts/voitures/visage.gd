class_name VisageVoiture
extends RefCounted
## Face avant (js/44b §10) : optiques (débord sur l'aile, projecteurs, feux de jour), calandre, prises d'air, jupe. Le
## dessin propre à chaque marque inventée vient de SignaturesVoiture.

const A := preload("res://scripts/voitures/appliques.gd")
const O := preload("res://scripts/voitures/optiques.gd")

## Visages : lampe {xi, xo (fractions de la demi-largeur), h, mont, tour, rond}, calandre {w, h, bas, cadre, barres},
## prise {w, h}. js/44b, VISAGES ; le dessin des calandres et des feux de jour est celui de la marque (SignaturesVoiture).
const VISAGES := {
	"std": {"lampe": {"xi": 0.34, "xo": 0.97, "h": 0.115, "mont": 0.035, "tour": 0.16}, "calandre": {"w": 0.46, "h": 0.08, "bas": 0.07, "cadre": false, "barres": 3}, "prise": {"w": 0.80, "h": 0.14}},
	"pointu": {"lampe": {"xi": 0.38, "xo": 0.98, "h": 0.095, "mont": 0.05, "tour": 0.22}, "calandre": {"w": 0.42, "h": 0.07, "bas": 0.06, "cadre": false, "barres": 2}, "prise": {"w": 0.78, "h": 0.14}},
	"rond": {"lampe": {"xi": 0.44, "xo": 0.82, "h": 0.11, "mont": 0.0, "rond": 0.075}, "calandre": {"w": 0.36, "h": 0.065, "bas": 0.08, "cadre": false, "barres": 0}, "prise": {"w": 0.62, "h": 0.11}},
	"sport": {"lampe": {"xi": 0.40, "xo": 0.98, "h": 0.085, "mont": 0.045, "tour": 0.2}, "calandre": {"w": 0.60, "h": 0.07, "bas": 0.06, "cadre": false, "barres": 3}, "prise": {"w": 0.96, "h": 0.17}},
	"suv": {"lampe": {"xi": 0.44, "xo": 0.96, "h": 0.10, "mont": 0.035, "tour": 0.18}, "calandre": {"w": 0.62, "h": 0.13, "bas": 0.04, "cadre": true, "barres": 3}, "prise": {"w": 0.74, "h": 0.13}},
	"utilitaire": {"lampe": {"xi": 0.40, "xo": 0.97, "h": 0.15, "mont": 0.0, "tour": 0.1}, "calandre": {"w": 0.50, "h": 0.09, "bas": 0.09, "cadre": false, "barres": 2}, "prise": {"w": 0.78, "h": 0.10}},
	"prestige": {"lampe": {"xi": 0.42, "xo": 0.98, "h": 0.10, "mont": 0.04, "tour": 0.2}, "calandre": {"w": 0.52, "h": 0.12, "bas": 0.02, "cadre": true, "barres": 5}, "prise": {"w": 0.90, "h": 0.15}},
	"ferme": {"lampe": {"xi": 0.40, "xo": 0.98, "h": 0.09, "mont": 0.045, "tour": 0.2}, "calandre": {"w": 0.30, "h": 0.05, "bas": 0.07, "cadre": false, "barres": 0}, "prise": {"w": 0.64, "h": 0.12}},
}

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
	var c := [_q(xi, yh), _q(xo, yh + mont), _q(xo, yh - h + mont * 0.5), _q(xi, yh - h)]   # l'optique monte sur l'aile
	if L.get("double", false):
		var un := L.duplicate()
		un.erase("double")
		var m := (float(L.xi) + float(L.xo)) / 2.0
		for bornes: Array in [[L.xi, m], [m, L.xo]]:
			un.merge({"xi": bornes[0], "xo": bornes[1]}, true)
			lampe_avant(S, o, {"lampe": un}, yh, sg)
		return c
	if float(L.get("rond", 0.0)) > 0.0:
		var r := float(L.rond)
		var cx := sg * hw * (float(L.xi) + float(L.xo)) / 2.0
		var cy := yh - h * 0.5
		o.dark.append(A.applique(S, true, A.disque(cx, cy, r * 1.2), 2, 28, 0.004))
		o.chrome.append(O.cuvette(S, true, cx, cy, r * 1.13, 0.010, -0.9, 28))
		O.parabole(S, o, cx, cy, r)
		var sig := SignaturesVoiture.de(str(S.car.get("id", "")))
		if sig.get("anneau", false):
			o.head.append(O.anneau(S, true, cx, cy, r * 0.86, r * 0.98, 0.0225))
		elif not L.get("clair", false):
			var m := r * 0.7
			O.traits(S, true, o.head, [_q(cx - sg * m, cy + m), _q(cx + sg * m, cy + m), _q(cx + sg * m, cy - m), _q(cx - sg * m, cy - m)], sig.jour, 0.008, 0.0225)
		o.lens.append(O.cuvette(S, true, cx, cy, r * 1.03, 0.022, -0.7, 28, 0.016))
		return c
	var tour := float(L.get("tour", 0.0))
	var coin := maxf(0.02, float(SignaturesVoiture.de(str(S.car.get("id", ""))).rayon))   # les coins de l'optique suivent ceux de la calandre
	o.dark.append(O.peau(S, true, c, 0.007, 0.003, 0.0045, tour, [0.55, 0.8], coin))
	var clair := bool(L.get("clair", false))
	(o.chrome if clair else o.dark).append(O.peau(S, true, c, 0.0, 0.004, 0.0125, tour, [0.55, 0.8], coin))
	if L.get("etage", false):
		var bas := {"xi": 0.58, "xo": 0.88, "h": 0.1, "mont": 0.0, "tour": 0.0, "clair": clair}
		lampe_avant(S, o, {"lampe": bas}, yh - h - 0.045, sg)
	elif clair:
		phare_classique(S, o, c, L)
	else:
		phare_moderne(S, o, c, L)
	o.lens.append(O.peau(S, true, c, 0.0, 0.006, O.GLACE, tour, [0.55, 0.8], coin))
	return c


## Optique à fond noir : deux projecteurs lenticulaires (un seul si la place manque) et cloisons.
static func phare_moderne(S: FormeCaisse, o: Dictionary, c: Array, L: Dictionary) -> void:
	var large := absf(c[1].x - c[0].x)
	var r := minf(0.04, float(L.h) * 0.37)
	if float(L.h) > large * 1.15:          # optique debout : les projecteurs l'un sous l'autre
		r = minf(0.04, large * 0.36)
		for t: float in [0.27, 0.72]:
			var m: Vector2 = ((c[0] as Vector2).lerp(c[3], t) + (c[1] as Vector2).lerp(c[2], t)) / 2.0
			O.projecteur(S, o, m.x, m.y, r)
		return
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


## Calandre : l'ampleur vient du modèle, le dessin de la signature de sa marque.
static func calandre(S: FormeCaisse, o: Dictionary, v: Dictionary, yh: float, sig: Dictionary) -> void:
	var g: Dictionary = v.calandre
	if (sig.calandre as Array).is_empty() or float(g.w) <= 0.0:
		return
	var yt := yh - 0.008
	# la calandre laisse la place de la plaque : elle se tasse sur les nez bas
	var H := maxf(0.045, minf(clampf(float(g.h) * 1.25, 0.05, 0.24), yt - S.gc - 0.33))
	if S.sh.has("pare_chocs"):
		H = maxf(0.05, minf(H, yt - S.haut_pare_chocs(true) - 0.012))      # elle s'arrête au-dessus de la tablette du pare-chocs
	var W := minf(S.hw * 0.5, S.hw * float(v.lampe.xi) - 0.035)
	S.reperes.bas_calandre = yt - H
	for d: Array in sig.calandre:
		var y0 := yt - float(d[0]) * H
		var y1 := y0 - float(d[1]) * H
		var quads := [[_q(-W * d[2], y0), _q(W * d[2], y0), _q(W * d[3], y1), _q(-W * d[3], y1)]]
		if d.size() > 5:
			quads = []
			for sg: float in [-1.0, 1.0]:
				quads.append([_q(sg * W * d[5], y0), _q(sg * W * d[2], y0), _q(sg * W * d[3], y1), _q(sg * W * d[5], y1)])
		for c: Array in quads:
			var r := minf(float(sig.rayon), (y0 - y1) * 0.48)
			O.ouverture(S, o, true, c, 0.016, d[4], r)
			if sig.cadre != "":
				(o.chrome if sig.cadre == "chrome" else o.trim).append(O.cerclage(S, true, c, 0.008, r))
		if sig.get("ailettes", false):
			for sg: float in [-1.0, 1.0]:
				var ym := (y0 + y1) / 2.0
				o.chrome.append(O.lame(S, true, _q(sg * W * (d[2] + 0.04), ym), _q(sg * W * 1.04, ym + 0.012), 0.012, 0.012, 0.016))


## Bas du bouclier : grande entrée d'air à lames, écopes d'angle et antibrouillards (ou le « sourire » de la Rumba II).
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
	match str(S.sh.get("bas_face", "large")):
		"basse":
			# bouche basse, prises d'angle verticales ; bas couleur carrosserie
			O.ouverture(S, o, true, [_q(-hw * 0.56, y0 + 0.075), _q(hw * 0.56, y0 + 0.075), _q(hw * 0.5, y0 - 0.015), _q(-hw * 0.5, y0 - 0.015)], 0.024, "lames", 0.03, 0.006)
			for sg: float in [-1.0, 1.0]:
				var xa := sg * hw * 0.78
				var c := [_q(xa, y1 + 0.03), _q(sg * hw * 0.9, y1 + 0.05), _q(sg * hw * 0.93, y0 + 0.01), _q(sg * hw * 0.82, y0 + 0.01)]
				O.ouverture(S, o, true, c, 0.03, "lisse", 0.02, 0.004)
				antibrouillard(S, o, sg * hw * 0.865, y0 + 0.045, 0.024)
		"fine":
			# lame fine soulignée d'un trait, tout le bas couleur carrosserie
			O.ouverture(S, o, true, [_q(-hw * 0.7, y0 + 0.06), _q(hw * 0.7, y0 + 0.06), _q(hw * 0.66, y0 + 0.012), _q(-hw * 0.66, y0 + 0.012)], 0.02, "lisse", 0.02, 0.005)
			o.chrome.append(O.lame(S, true, _q(-hw * 0.72, y0 + 0.004), _q(hw * 0.72, y0 + 0.004), 0.01, 0.01, 0.016))
			for sg: float in [-1.0, 1.0]:
				antibrouillard(S, o, sg * hw * 0.8, y0 + 0.036, 0.026)
		"simple":
			# années 1990 et 2000 : bande de protection sur toute la largeur, petite grille centrale, antibrouillards ronds
			var yb := S.haut_pare_chocs(true) - 0.03 if S.sh.has("pare_chocs") else y1 + 0.05
			for sg: float in [-1.0, 1.0]:
				o.trim.append(A.applique(S, true, A.quad([_q(sg * 0.3, yb - 0.02), _q(sg * hw * 0.97, yb - 0.02), _q(sg * hw * 0.97, yb - 0.075), _q(sg * 0.3, yb - 0.075)]), 8, 2, 0.014))
				antibrouillard(S, o, sg * hw * 0.72, y0 + 0.035, 0.036)
			O.ouverture(S, o, true, [_q(-hw * 0.42, y0 + 0.07), _q(hw * 0.42, y0 + 0.07), _q(hw * 0.42, y0), _q(-hw * 0.42, y0)], 0.022, "lames", 0.012, 0.005)
		"sport":
			# trois prises séparées par des montants peints : pas de bande noire
			O.ouverture(S, o, true, [_q(-hw * 0.3, y0 + 0.05), _q(hw * 0.3, y0 + 0.05), _q(hw * 0.24, y0 - 0.02), _q(-hw * 0.24, y0 - 0.02)], 0.02, "nid", 0.02, 0.005)
			for sg: float in [-1.0, 1.0]:
				O.ouverture(S, o, true, [_q(sg * hw * 0.42, y0 + 0.11), _q(sg * hw * 0.92, y0 + 0.15), _q(sg * hw * 0.9, y0 + 0.01), _q(sg * hw * 0.5, y0 - 0.015)], 0.026, "nid", 0.03, 0.005)
		_:
			jupe(S, o, true, S.gc + 0.1, 0.1)
			O.ouverture(S, o, true, [_q(-w, y1), _q(w, y1), _q(w * 0.92, y0), _q(-w * 0.92, y0)], 0.026, "lames", 0.035, 0.0115)
			for sg: float in [-1.0, 1.0]:
				var xi := sg * (w + 0.05)
				var xo := sg * hw * 0.97
				o.dark.append(O.peau(S, true, [_q(xi, y1 + 0.03), _q(xo, y1 + 0.06), _q(xo, y0 + 0.01), _q(xi + sg * 0.03, y0)], 0.0, 0.0105, 0.0135))
				o.trim.append(A.applique(S, true, A.quad([_q(xi, y1 + 0.038), _q(xo, y1 + 0.068), _q(xo, y1 + 0.052), _q(xi, y1 + 0.022)]), 6, 1, A.BORD))
				antibrouillard(S, o, lerpf(xi, xo, 0.55), y0 + float(p.h) * 0.55, 0.031)
			o.trim.append(A.applique(S, true, A.quad([_q(-hw * 0.9, y0 - 0.02), _q(hw * 0.9, y0 - 0.02), _q(hw * 0.9, y0 - 0.055), _q(-hw * 0.9, y0 - 0.055)]), 16, 1, A.BORD))


## Antibrouillard : cuvette et glace bombée (éteint, donc pas la matière des phares).
static func antibrouillard(S: FormeCaisse, o: Dictionary, x: float, y: float, r: float) -> void:
	o.trim.append(O.cuvette(S, true, x, y, r * 1.35, 0.011, -0.8))
	o.mirror.append(O.cuvette(S, true, x, y, r, 0.02, 1.5))
	o.lens.append(O.cuvette(S, true, x, y, r * 1.03, 0.022, -0.6, 20, 0.008))


## Bas de pare-chocs en plastique noir sur toute la largeur (deux tons).
static func jupe(S: FormeCaisse, o: Dictionary, front: bool, y0: float, h: float) -> void:
	var hw := S.hw * 0.97
	o.trim.append(A.applique(S, front, A.quad([_q(-hw, y0 + h), _q(hw, y0 + h), _q(hw, y0), _q(-hw, y0)]), 24, 2, A.FOND))


## Support d'emblème NEUTRE, identique pour toutes les marques : petite plaque rectangulaire lisse, sans aucun motif.
static func support_neutre(S: FormeCaisse, o: Dictionary, y: float) -> void:
	var c := [_q(-0.055, y + 0.022), _q(0.055, y + 0.022), _q(0.055, y - 0.022), _q(-0.055, y - 0.022)]
	o.dark.append(A.applique(S, true, A.quad(A.elargi(c, 0.006)), 4, 2, A.VERRE))
	o.chrome.append(A.applique(S, true, A.quad(c), 4, 2, A.SAILLIE + 0.006))
	S.reperes["embleme"] = "neutre"


## Face avant complète ; renvoie la position d'un phare (pour les projecteurs de nuit).
static func visage(S: FormeCaisse, o: Dictionary) -> Vector3:
	var base: Dictionary = VISAGES.get(str(S.sh.get("visage", "std")), VISAGES.std)
	var lampe: Dictionary = (base.lampe as Dictionary).duplicate()
	lampe.merge(S.sh.get("lampe", {}), true)
	var cal: Dictionary = (base.calandre as Dictionary).duplicate()
	cal.merge(S.sh.get("calandre", {}), true)
	var prise: Dictionary = (base.prise as Dictionary).duplicate()
	prise.merge(S.sh.get("prise", {}), true)
	var v := {"lampe": lampe, "calandre": cal, "prise": prise}
	var yh := minf(maxf(S.gc + 0.46, S.hn - 0.07), S.hn - 0.04)
	var cotes := [lampe_avant(S, o, v, yh, 1.0), lampe_avant(S, o, v, yh, -1.0)]
	var sig := SignaturesVoiture.de(str(S.car.get("id", "")))
	if not lampe.get("clair", false) and float(lampe.get("rond", 0.0)) <= 0.0:
		for c: Array in cotes:
			var debout: bool = float(lampe.h) > absf(c[1].x - c[0].x) * 1.15
			var dessin: Array = [[0.03, 0.5, 0.97, 0.5]] if lampe.get("etage", false) else sig.jour
			O.traits(S, true, o.head, c, dessin, 0.009, A.INTERNE - 0.003, float(lampe.get("tour", 0.0)), [0.55, 0.8], debout)
	calandre(S, o, v, yh, sig)
	support_neutre(S, o, clampf(yh - 0.035, minf(PoupeVoiture.hauteur_plaque(S) + 0.1, S.hn - 0.045), 9.0))
	prise_d_air(S, o, v)
	var c: Array = cotes[0]
	var yp := yh - float(lampe.h) * 0.5
	return Vector3((c[0].x + c[1].x) / 2.0 * 0.8, yp, S.z_bout(true, absf(c[0].x), yp) + A.VERRE)
