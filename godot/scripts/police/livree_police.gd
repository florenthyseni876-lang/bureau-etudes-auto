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

## Lettres en rectangles [x0, y0, x1, y1] dans une case large de 0,62 et haute de 1.
const LETTRES := {
	"P": [[0.0, 0.0, 0.17, 1.0], [0.17, 0.83, 0.62, 1.0], [0.17, 0.4, 0.62, 0.57], [0.45, 0.57, 0.62, 0.83]],
	"O": [[0.0, 0.0, 0.17, 1.0], [0.45, 0.0, 0.62, 1.0], [0.17, 0.83, 0.45, 1.0], [0.17, 0.0, 0.45, 0.17]],
	"L": [[0.0, 0.0, 0.17, 1.0], [0.17, 0.0, 0.62, 0.17]],
	"I": [[0.22, 0.0, 0.4, 1.0]],
	"C": [[0.0, 0.0, 0.17, 1.0], [0.17, 0.83, 0.62, 1.0], [0.17, 0.0, 0.62, 0.17]],
	"E": [[0.0, 0.0, 0.17, 1.0], [0.17, 0.83, 0.62, 1.0], [0.17, 0.0, 0.62, 0.17], [0.17, 0.42, 0.54, 0.58]],
}
const PAS_LETTRE := 0.8          ## d'une lettre à la suivante, en hauteurs de lettre


## Livrée du modèle : {pres, loin} (tableaux de surface), rampe (hauteur des cabochons). `modele` : {car, S, centre_essieux, pieces}, seulement lu.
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
		"pres": GeoVoiture.fusionner(fixe + _marquage(S, r, bouts, RELIEF, true)).vers_tableaux(),
		"loin": GeoVoiture.fusionner(fixe + _marquage(S, r, bouts, RELIEF_LOIN, false)).vers_tableaux(),
		"rampe": y_rampe,
	}


# ═══════════ Bandes et lettres ═══════════

static func _marquage(S: FormeCaisse, r: Dictionary, bouts: Vector2, relief: float, fin: bool) -> Array:
	var l := []
	var b := bande(S)
	# aile basse : la livrée commence là où elle a la place de passer au-dessus de la roue
	while bouts.x > S.zc and S.top(bouts.x) - 0.08 < b.x:
		bouts.x -= 0.02
	for sg: float in [-1.0, 1.0]:
		var za := bouts.x
		var zb := bouts.y
		# les deux bouts sont coupés en biais
		l.append(_flanc(S, sg, za, zb, b.x, b.y, relief + 0.001, 72 if fin else 24, 14 if fin else 3, 0.16).colorer(BLEU))
		l.append(_flanc(S, sg, za - 0.04, zb + 0.02, b.x - 0.05, b.x - 0.022, relief, 60 if fin else 24, 1, 0.03).colorer(FILET))
		# le mot sur la porte avant, sous le filet
		var h := clampf((float(r.dz0) - float(r.d_rear) - 0.12) / 4.62, 0.12, 0.17)
		var milieu := (float(r.dz0) + float(r.d_rear)) * 0.5
		var y := maxf(float(r.sill) + 0.06, b.x - 0.1 - h)
		l.append(_mot(h, func(u: float, v: float) -> Vector3:
			var z := milieu - sg * u
			return Vector3(sg * (S.x_flanc(z, y + v) + relief + 0.003), y + v, z), Vector3(sg, 0, 0)).colorer(BLEU))
	# capot : lu de face, à l'endroit ; lettres étirées, car on les voit en biais
	var hc := 0.19
	var zc := lerpf(S.zc, S.zf, 0.62)
	if not S.rear_lid:
		l.append(_mot(hc, func(u: float, v: float) -> Vector3:
			var z := zc + 0.12 - v * 1.8
			return Vector3(u, _sur_capot(S, u, z) + relief + 0.004, z), Vector3.UP).colorer(BLEU))
	# hayon : au-dessus de la plaque
	var yp := float(r.plaque_ar[0].y) + 0.1
	l.append(_mot(0.08, func(u: float, v: float) -> Vector3:
		return A.point(S, false, Vector2(-u, yp + v), relief + 0.005), Vector3(0, 0, -1)).colorer(BLEU))
	return l


## Dessus du capot tel qu'il est dessiné : à plat entre deux rangs de points (CaisseVoiture.capot), donc un peu sous ses nervures.
static func _sur_capot(S: FormeCaisse, x: float, z: float) -> float:
	var demi := 0.62 * S.hw * S.end_f(z).x
	var k := absf(x) / demi
	var rangs: Array[float] = [0.0, 0.25, 0.4, 0.55, 0.78, 1.0]
	for i in 5:
		if k <= rangs[i + 1] or i == 4:
			var t := (k - rangs[i]) / (rangs[i + 1] - rangs[i])
			return lerpf(CaisseVoiture.hauteur_capot(S, rangs[i] * demi, z), CaisseVoiture.hauteur_capot(S, rangs[i + 1] * demi, z), t)
	return 0.0


## Bas et haut de la bande bleue : au-dessus des passages de roue, sous le bord des vitres.
static func bande(S: FormeCaisse) -> Vector2:
	var bas := 0.0
	for roue: Array in S.roues:
		bas = maxf(bas, float(roue[1]) + S.arch_r(roue[1]) * 0.97 + 0.068)
	var haut := S.hb - 0.035
	return Vector2(clampf(haut - 0.2, minf(bas, haut - 0.085), haut - 0.085), haut)


static func _flanc(S: FormeCaisse, sg: float, za: float, zb: float, y0: float, y1: float, relief: float, nu: int, nv: int, biais: float) -> GeoVoiture:
	var b_haut := S.hb - 0.035
	return GeoVoiture.nappe(nu, nv, func(s: float, t: float) -> Vector3:
		var z := lerpf(za - biais * (1.0 - t), zb - biais * (1.0 - t), s)
		# vers l'avant, la bande s'affine sous le bord de l'aile, qui descend
		var haut := minf(b_haut, S.top(z) - 0.075)
		var y := lerpf(y0, y1, t)
		if y1 > y0 + 0.05:
			y = lerpf(minf(y0, haut - 0.03), minf(y1, haut), t)
		else:
			y = minf(y, haut - lerpf(0.08, 0.052, t))
		return Vector3(sg * (S.x_flanc(z, y) + relief), y, z), Vector3(sg, 0, 0))


## Le mot, centré, haut de h : `pose(u, v)` place un point (u vers la droite du lecteur, v vers le haut).
static func _mot(h: float, pose: Callable, vers: Vector3) -> GeoVoiture:
	var g := GeoVoiture.new()
	var mot := "POLICE"
	var u0 := -(mot.length() - 1) * PAS_LETTRE * 0.5 - 0.31
	for k in mot.length():
		for q: Array in LETTRES[mot[k]]:
			g.ajouter(GeoVoiture.nappe(maxi(1, ceili((q[2] - q[0]) * h / 0.02)), maxi(1, ceili((q[3] - q[1]) * h / 0.03)), func(s: float, t: float) -> Vector3:
				return pose.call((u0 + k * PAS_LETTRE + lerpf(q[0], q[2], s)) * h, lerpf(q[1], q[3], t) * h), vers))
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
