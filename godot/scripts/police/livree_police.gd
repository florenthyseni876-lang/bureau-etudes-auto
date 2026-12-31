class_name LivreePolice
extends RefCounted
## Livrée des voitures de police sur les vraies carrosseries (FabriqueVoitures) : bande et filet qui suivent les flancs, mot
## POLICE en toutes lettres (portes, capot, hayon), rampe lumineuse posée sur le toit, plaques. Sans blason ni insigne. Tout est
## une seule géométrie à couleurs par sommet : un appel de rendu. Calculée hors du fil principal (PreparationPolice).

const A := preload("res://scripts/voitures/appliques.gd")
const BLEU := Color("1c4795")
const FILET := Color("c9d62c")
const BLANC := Color(0.93, 0.94, 0.95)
const NOIR := Color(0.06, 0.063, 0.07)
const RELIEF := 0.0045
const RELIEF_LOIN := 0.026      ## au-dessus de la tôle simplifiée (FabriqueVoitures.ECART_LOINTAIN)

## Lettres : [largeur, rectangles [x0, y0, x1, y1]], hautes de 1. Barres épaisses : fines, le O et le C semblaient ouverts à 3 m.
const LETTRES := {
	"P": [0.68, [[0.0, 0.0, 0.22, 1.0], [0.22, 0.77, 0.68, 1.0], [0.22, 0.32, 0.68, 0.55], [0.46, 0.55, 0.68, 0.77]]],
	"O": [0.72, [[0.0, 0.0, 0.22, 1.0], [0.5, 0.0, 0.72, 1.0], [0.22, 0.77, 0.5, 1.0], [0.22, 0.0, 0.5, 0.23]]],
	"L": [0.6, [[0.0, 0.0, 0.22, 1.0], [0.22, 0.0, 0.6, 0.23]]],
	"I": [0.22, [[0.0, 0.0, 0.22, 1.0]]],
	"C": [0.68, [[0.0, 0.0, 0.22, 1.0], [0.22, 0.77, 0.68, 1.0], [0.22, 0.0, 0.68, 0.23], [0.46, 0.64, 0.68, 0.77], [0.46, 0.23, 0.68, 0.36]]],
	"E": [0.62, [[0.0, 0.0, 0.22, 1.0], [0.22, 0.77, 0.62, 1.0], [0.22, 0.0, 0.62, 0.23], [0.22, 0.39, 0.56, 0.61]]],
}
const MOT := "POLICE"
const JEU := 0.2                 ## entre deux lettres, en hauteurs de lettre
const LARGEUR := 4.52            ## du mot entier, en hauteurs de lettre


## Livrée du modèle : {pres, loin} (tableaux de surface), rampe (hauteur des cabochons). `modele` : {car, S, centre_essieux, pieces, coque}, seulement lu.
static func construire(modele: Dictionary) -> Dictionary:
	var S := FormeCaisse.creer(modele.car)      # une forme à elle : ses mesures sont gardées en mémoire, et ceci tourne dans un fil
	var r: Dictionary = (modele.S as FormeCaisse).reperes
	# les bandes s'arrêtent avant les optiques qui tournent sur l'aile
	var bouts := Vector2(S.zf - 0.42, S.zr + 0.34)
	for g: GeoVoiture in modele.pieces.head + modele.pieces.tail + modele.pieces.lens:
		var b := g.boite_englobante()
		if b.end.x > S.hw * 0.8 and b.get_center().z > 0.0:
			bouts.x = minf(bouts.x, b.position.z - 0.04)
		elif b.end.x > S.hw * 0.8:
			bouts.y = maxf(bouts.y, b.end.z + 0.04)
	var y_rampe := S.dessus_en(float(modele.centre_essieux), 0.0) + 0.1
	var fixe := _rampe(S, float(modele.centre_essieux), y_rampe)
	for av: bool in [true, false]:
		fixe.append(_plaque(r.plaque_av if av else r.plaque_ar, av))
	return {
		"pres": GeoVoiture.fusionner(fixe + _marquage(S, modele.coque, r, bouts, RELIEF)).vers_tableaux(),
		"loin": GeoVoiture.fusionner(fixe + _marquage(S, modele.coque, r, bouts, RELIEF_LOIN)).vers_tableaux(),
		"rampe": y_rampe,
	}


# ═══════════ Bandes et lettres ═══════════

static func _marquage(S: FormeCaisse, coque: GeoVoiture, r: Dictionary, bouts: Vector2, relief: float) -> Array:
	var l := []
	var pas := 0.02 if relief < 0.01 else 0.08      # finesse des lettres
	var b := bande(S)
	# aile basse : la livrée commence là où elle a la place de passer au-dessus de la roue
	while bouts.x > S.zc and S.top(bouts.x) - 0.08 < b.x:
		bouts.x -= 0.02
	for sg: float in [-1.0, 1.0]:
		l.append(_flanc(S, coque, sg, bouts, b.x, b.y, Vector2(0.105, 0.075), relief + 0.001, 0.16).colorer(BLEU))
		l.append(_flanc(S, coque, sg, bouts + Vector2(-0.04, 0.02), b.x - 0.05, b.x - 0.022, Vector2(0.155, 0.127), relief + 0.001, 0.03).colorer(FILET))
		# le mot sur la porte avant, sous le filet
		var h := clampf((float(r.dz0) - float(r.d_rear) - 0.14) / LARGEUR, 0.12, 0.18)
		var milieu := (float(r.dz0) + float(r.d_rear)) * 0.5
		var y := maxf(float(r.sill) + 0.06, b.x - 0.1 - h)
		l.append(_mot(h, pas, func(u: float, v: float) -> Vector3:
			var z := milieu - sg * u
			return Vector3(sg * (S.x_flanc(z, y + v) + relief + 0.003), y + v, z), Vector3(sg, 0, 0)).colorer(BLEU))
	# capot : lu de face, à l'endroit ; lettres étirées, car on les voit en biais
	var hc := 0.19
	var zc := lerpf(S.zc, S.zf, 0.62)
	if not S.rear_lid:
		l.append(_mot(hc, pas, func(u: float, v: float) -> Vector3:
			var z := zc + 0.12 - v * 1.8
			return Vector3(u, _sur_capot(S, u, z) + relief, z), Vector3.UP).colorer(BLEU))
	# hayon : au-dessus de la plaque
	var yp := float(r.plaque_ar[0].y) + 0.1
	l.append(_mot(0.08, pas, func(u: float, v: float) -> Vector3:
		return A.point(S, false, Vector2(-u, yp + v), relief + 0.005), Vector3(0, 0, -1)).colorer(BLEU))
	return l


## Dessus du capot sans le creux de ses nervures : un film tendu d'une nervure à l'autre, pour que le mot reste droit.
static func _sur_capot(S: FormeCaisse, x: float, z: float) -> float:
	var demi := 0.62 * S.hw * S.end_f(z).x
	var k := absf(x) / demi
	var bombe := CaisseVoiture.hauteur_capot(S, 0.0, z) - (float(S.sh.bombe) * k * k + 0.012 * pow(k, 4))
	return bombe + float(S.sh.get("nervure", 0.011))


## Bas et haut de la bande bleue : au-dessus des passages de roue, sous le bord des vitres.
static func bande(S: FormeCaisse) -> Vector2:
	var bas := 0.0
	for roue: Array in S.roues:
		bas = maxf(bas, float(roue[1]) + S.arch_r(roue[1]) * 0.97 + 0.068)
	var haut := S.hb - 0.035
	return Vector2(clampf(haut - 0.2, minf(bas, haut - 0.085), haut - 0.085), haut)


## Bande du côté sg, de y0 à y1 : découpée dans les triangles mêmes de la tôle, puis écartée de `relief`. Elle en a tous les plis et
## s'interrompt aux passages de roue. Vers l'avant, elle s'affine sous le bord de l'aile, qui descend ; ses bouts sont en biais.
static func _flanc(S: FormeCaisse, coque: GeoVoiture, sg: float, bouts: Vector2, y0: float, y1: float, sous_aile: Vector2, relief: float, biais: float) -> GeoVoiture:
	var bas := func(z: float) -> float: return minf(y0, S.top(z) - sous_aile.x)
	var haut := func(z: float) -> float: return minf(y1, S.top(z) - sous_aile.y)
	var bords: Array[Callable] = [      # ≥ 0 dedans
		func(p: Vector3) -> float: return p.y - float(bas.call(p.z)),
		func(p: Vector3) -> float: return float(haut.call(p.z)) - p.y,
		func(p: Vector3) -> float: return bouts.x - biais * (y1 - p.y) / (y1 - y0) - p.z,
		func(p: Vector3) -> float: return p.z - bouts.y + biais * (y1 - p.y) / (y1 - y0)]
	var g := GeoVoiture.new()
	var place := {}
	for k in range(0, coque.i.size(), 3):
		var pts := [coque.p[coque.i[k]], coque.p[coque.i[k + 1]], coque.p[coque.i[k + 2]]]
		if pts[0].x * sg < 0.3 or maxf(pts[0].y, maxf(pts[1].y, pts[2].y)) < y0 - 0.3 or minf(pts[0].y, minf(pts[1].y, pts[2].y)) > y1 \
				or absf(((pts[1] - pts[0]) as Vector3).cross(pts[2] - pts[0]).normalized().x) < 0.25:
			continue
		var normales := [coque.n[coque.i[k]], coque.n[coque.i[k + 1]], coque.n[coque.i[k + 2]]]
		for bord in bords:
			var q := []
			var m := []
			for a in pts.size():
				var b := (a + 1) % pts.size()
				var da: float = bord.call(pts[a])
				var db: float = bord.call(pts[b])
				if da >= 0.0:
					q.append(pts[a])
					m.append(normales[a])
				if (da >= 0.0) != (db >= 0.0):
					q.append((pts[a] as Vector3).lerp(pts[b], da / (da - db)))
					m.append((normales[a] as Vector3).lerp(normales[b], da / (da - db)).normalized())
			pts = q
			normales = m
			if pts.size() < 3:
				break
		if pts.size() < 3:
			continue
		var rang := []
		for a in pts.size():
			var cle: Vector3 = (pts[a] as Vector3).snappedf(0.0001)      # sommets partagés entre triangles voisins
			if not place.has(cle):
				place[cle] = g.p.size()
				g.p.append((pts[a] as Vector3) + Vector3(sg * relief, 0, 0))
				g.n.append(normales[a])
			rang.append(place[cle])
		for a in range(1, pts.size() - 1):
			g.i.append_array([rang[0], rang[a], rang[a + 1]])
	return g


## Le mot, centré, haut de h : `pose(u, v)` place un point (u vers la droite du lecteur, v vers le haut).
static func _mot(h: float, pas: float, pose: Callable, vers: Vector3) -> GeoVoiture:
	var g := GeoVoiture.new()
	var u0 := -LARGEUR * 0.5
	for lettre in MOT:
		for q: Array in LETTRES[lettre][1]:
			g.ajouter(GeoVoiture.nappe(maxi(1, ceili((q[2] - q[0]) * h / pas)), maxi(1, ceili((q[3] - q[1]) * h / pas)), func(s: float, t: float) -> Vector3:
				return pose.call((u0 + lerpf(q[0], q[2], s)) * h, lerpf(q[1], q[3], t) * h), vers))
		u0 += float(LETTRES[lettre][0]) + JEU
	return g.colorer(BLANC)


# ═══════════ Rampe et plaques ═══════════

## Rampe : socle sur deux patins, cabochon rouge à droite du conducteur, bleu à gauche, comme les éclats d'EffetsPolice (x = ±0,3, 10 cm au-dessus du toit).
static func _rampe(S: FormeCaisse, z: float, y: float) -> Array:
	var l := []
	for sg: float in [-1.0, 1.0]:
		var toit := S.dessus_en(z, 0.38)
		l.append(GeoVoiture.bxg(0.08, y - 0.06 - toit + 0.012, 0.2, Vector3(sg * 0.38, (y - 0.06 + toit - 0.012) * 0.5, z)).colorer(NOIR))
		var teinte := Color(0.5, 0.03, 0.03) if sg < 0.0 else Color(0.03, 0.1, 0.55)
		l.append(GeoVoiture.bxg(0.37, 0.085, 0.23, Vector3(sg * 0.3, y, z)).colorer(teinte))
		l.append(GeoVoiture.bxg(0.03, 0.075, 0.2, Vector3(sg * 0.5, y - 0.004, z)).colorer(NOIR))
	l.append(GeoVoiture.bxg(1.02, 0.03, 0.26, Vector3(0, y - 0.052, z)).colorer(NOIR))
	l.append(GeoVoiture.bxg(0.22, 0.075, 0.21, Vector3(0, y - 0.004, z)).colorer(Color(0.72, 0.74, 0.77)))
	# antenne souple à l'arrière du toit
	var za := S.zRr + 0.14
	var ya := S.dessus_en(za, 0.0)
	l.append(GeoVoiture.cyg(0.018, 0.024, 0.03, 10, Vector3(0, ya + 0.012, za)).colorer(NOIR))
	l.append(GeoVoiture.tube(PackedVector3Array([Vector3(0, ya + 0.02, za), Vector3(0, ya + 0.36, za - 0.16)]), 0.003, 4).colorer(NOIR))
	return l


static func _plaque(pl: Array, av: bool) -> GeoVoiture:
	var q := GeoVoiture.nappe(1, 1, func(s: float, t: float) -> Vector3: return Vector3((s - 0.5) * 0.52, (t - 0.5) * 0.11, 0.004), Vector3(0, 0, 1))
	return q.transformer(Transform3D(base_plaque(pl, av), pl[0])).colorer(BLANC)


static func base_plaque(pl: Array, av: bool) -> Basis:
	return Basis.from_euler(Vector3(-float(pl[1]) if av else float(pl[1]), 0.0 if av else PI, 0))
