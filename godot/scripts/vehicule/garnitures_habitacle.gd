class_name GarnituresHabitacle
extends RefCounted
## Ce qu'on voit depuis le siège : sièges cousus, garnitures de porte, volant, levier et console, en trois niveaux (`ANCIENNE`, `COURANTE`, `HAUTE`) tirés
## de la fiche de la voiture. Tout est bâti avec les matériaux de l'habitacle (`Habitacle._tissu`…) : fondu avec le reste, sans appel de rendu de plus.

enum { ANCIENNE, COURANTE, HAUTE }

static var _coussins := {}            ## maillages d'un coussin de 1 m, par forme : chaque pièce est le même, mis à sa taille


## Le niveau d'une voiture : modèle sorti avant 2011, voiture de prestige ou sportive de plus de 250 ch, toutes les autres.
static func niveau(fiche: Dictionary) -> int:
	var prestige: bool = fiche.get("cat", "") == "prem" or (fiche.get("cat", "") == "sport" and float(fiche.get("eng", {}).get("ch", 0)) >= 250.0)
	if prestige and int(fiche.get("y0", 2015)) >= 2011:
		return HAUTE
	return ANCIENNE if int(fiche.get("y0", 2015)) < 2011 else COURANTE


# ═══════════ Formes ═══════════

static func _puissance(v: float, e: float) -> float:
	return signf(v) * pow(absf(v), e)


## Coussin : bloc aux arêtes rondes (superellipsoïde) de dimensions `t`, posé sur `parent`.
static func coussin(h: Habitacle, parent: Node3D, t: Vector3, p: Vector3, mat: Material, e := 0.45, nu := 16, nv := 8) -> MeshInstance3D:
	var cle := "%.2f|%d|%d" % [e, nu, nv]
	if not _coussins.has(cle):
		var rangs := []
		for j in nv + 1:
			var b := lerpf(-PI * 0.5, PI * 0.5, float(j) / nv)
			var rang := PackedVector3Array()
			for i in nu + 1:
				var a := TAU * (i % nu) / nu
				rang.append(Vector3(_puissance(cos(b), e) * _puissance(cos(a), e), _puissance(sin(b), e), _puissance(cos(b), e) * _puissance(sin(a), e)) * 0.5)
			rangs.append(rang)
		var modele := h._loft(rangs, mat, "Coussin")
		_coussins[cle] = modele.mesh
		modele.free()
	var m := Carrosserie.maille()
	m.mesh = _coussins[cle]
	m.material_override = mat
	m.name = "Coussin"
	m.scale = t
	m.position = p
	parent.add_child(m)
	return m


## Tube le long d'une ligne ; `r` : rayon, ou un rayon par point.
static func tube(h: Habitacle, parent: Node3D, pts: PackedVector3Array, r: Variant, mat: Material, n := 8) -> MeshInstance3D:
	var rangs := []
	var haut := Vector3.UP
	for k in pts.size():
		var d := (pts[mini(k + 1, pts.size() - 1)] - pts[maxi(k - 1, 0)]).normalized()
		if absf(d.dot(haut)) > 0.95:
			haut = Vector3.RIGHT
		var u := d.cross(haut).normalized()
		var w := u.cross(d)
		haut = w
		var rayon: float = r[k] if r is PackedFloat32Array else float(r)
		var rang := PackedVector3Array()
		for i in n + 1:
			var a := TAU * (i % n) / n
			rang.append(pts[k] + (u * cos(a) + w * sin(a)) * rayon)
		rangs.append(rang)
	var m := h._loft(rangs, mat, "Tube")
	m.reparent(parent, false)
	return m


## Surpiqûre : points de 7 mm le long de `pts`, décollés de `n`.
static func piqure(h: Habitacle, parent: Node3D, pts: PackedVector3Array, n: Vector3, mat: Material) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var reste := 0.0
	for k in pts.size() - 1:
		var a := pts[k]
		var l := a.distance_to(pts[k + 1])
		if l < 0.0005:
			continue
		var d := (pts[k + 1] - a) / l
		var c := d.cross(n).normalized() * 0.0011
		var s := reste
		while s < l:
			var p := a + d * s + n * 0.0016
			var q := a + d * minf(s + 0.007, l) + n * 0.0016
			st.set_normal(n)
			for v: Vector3 in [p - c, q - c, q + c, p - c, q + c, p + c]:
				st.add_vertex(v)
			s += 0.0115
		reste = s - l
	var mi := Carrosserie.maille()
	mi.mesh = st.commit()
	if mi.mesh.get_surface_count() == 0:
		mi.free()
		return
	mi.material_override = mat
	mi.name = "Piqure"
	parent.add_child(mi)


# ═══════════ Sièges ═══════════

## Coupe en travers d'un siège, du bord au milieu : [x / demi-largeur, part de la joue, creux de couture].
const COUPE := [[1.0, -1.0], [0.985, 0.35], [0.93, 0.86], [0.83, 1.0], [0.72, 0.78], [0.63, 0.3], [0.585, 0.04]]


## Une face de siège (assise ou dossier) : milieu matelassé et joues, en deux matières, avec leurs coutures. `pose(x, t, e)` place un point : x en travers,
## t le long (0…1), e vers l'occupant.
static func _face_siege(h: Habitacle, parent: Node3D, demi: Callable, joue: Callable, pose: Callable, canaux: Array, long: float) -> void:
	var ts: Array[float] = []
	var creux: Array[float] = []
	# rangs : serrés autour de chaque couture en travers, un coussin bombé entre deux
	var bornes: Array = [0.0] + canaux + [1.0]
	var s := 0.006 / long
	for k in bornes.size() - 1:
		var a: float = bornes[k]
		var b: float = bornes[k + 1]
		for q: Array in [[a + (s if k > 0 else 0.0), 0.0], [lerpf(a, b, 0.25), 0.006], [lerpf(a, b, 0.5), 0.008], [lerpf(a, b, 0.75), 0.006], [b - s, 0.0]] + ([[b, -0.005]] if k < bornes.size() - 2 else []):
			ts.append(q[0])
			creux.append(q[1])
	var milieu := []
	for k in ts.size():
		var l: float = demi.call(ts[k])
		var rang := PackedVector3Array()
		for i in 9:
			var u := lerpf(-1.0, 1.0, i / 8.0)
			rang.append(pose.call(u * l * 0.585, ts[k], creux[k] * sqrt(maxf(0.0, 1.0 - pow(absf(u), 6.0))) - 0.012 * (1.0 - u * u) - (0.004 if absf(u) > 0.99 else 0.0)))
		milieu.append(rang)
	h._loft(milieu, h._tissu, "Milieu").reparent(parent, false)
	for cote: float in [1.0, -1.0]:
		var bord := []
		var couture := PackedVector3Array()
		for k in 15:
			var t := k / 14.0
			var l: float = demi.call(t)
			var j: float = joue.call(t)
			var rang := PackedVector3Array()
			for q: Array in COUPE:
				rang.append(pose.call(cote * l * float(q[0]), t, (j * float(q[1])) if q[1] > 0.0 else -0.07))
			bord.append(rang)
			couture.append(pose.call(cote * l * 0.66, t, j * 0.46 + 0.0005))
		h._loft(bord, h._tissu_joues, "Joue").reparent(parent, false)
		var n: Vector3 = ((pose.call(0.0, 0.5, 1.0) as Vector3) - (pose.call(0.0, 0.5, 0.0) as Vector3)).normalized()
		piqure(h, parent, couture, n, h._accent)


static func siege(h: Habitacle, base: Vector3, niv: int, sport: bool) -> void:
	var s := Node3D.new()
	s.name = "Siege"
	s.position = base
	h.add_child(s)
	var renfort: float = 0.085 if sport else ([0.04, 0.058, 0.066] as Array)[niv]
	# assise : le nez arrondi devant, un peu plus haute que le fond
	var coutures: Array = [[0.36, 0.68], [0.2, 0.4, 0.6, 0.8], [0.14, 0.28, 0.42, 0.56, 0.7, 0.84]][niv]
	_face_siege(h, s, func(t: float) -> float: return 0.262 - 0.012 * t, func(t: float) -> float: return renfort * 0.85 * (1.0 - 0.3 * smoothstep(0.25, 0.0, t)),
		func(x: float, t: float, e: float) -> Vector3:
			var nez := smoothstep(0.14, 0.0, t)
			return Vector3(x, 0.553 + 0.022 * smoothstep(0.7, 0.1, t) - 0.055 * nez * nez + e, 0.245 - 0.55 * t + 0.004 * nez),
		coutures, 0.55)
	coussin(h, s, Vector3(0.5, 0.15, 0.52), Vector3(0, 0.462, -0.035), h._tissu_joues, 0.25, 16, 6)
	await h._souffler()
	# dossier incliné, épaules rondes, creux des reins
	var dos := Node3D.new()
	dos.position = Vector3(0, 0.56, -0.3)
	dos.rotation.x = -0.22
	s.add_child(dos)
	_face_siege(h, dos, func(t: float) -> float: return lerpf(0.258, 0.225, t) * (1.0 - 0.3 * pow(smoothstep(0.8, 1.02, t), 2.0)),
		func(t: float) -> float: return renfort * (1.0 - 0.72 * smoothstep(0.55, 0.95, t)) * (0.75 + 0.25 * smoothstep(0.0, 0.2, t)),
		func(x: float, t: float, e: float) -> Vector3:
			return Vector3(x, lerpf(0.01, 0.645, t), 0.045 + 0.022 * exp(-pow((t - 0.28) / 0.16, 2.0)) - 0.05 * pow(smoothstep(0.88, 1.0, t), 2.0) + e),
		coutures, 0.63)
	coussin(h, dos, Vector3(0.5, 0.655, 0.1), Vector3(0, 0.318, -0.015), h._tissu_joues, 0.25, 16, 6)
	await h._souffler()
	# appui-tête sur deux tiges, sa couture en travers
	var tete := Vector3(0.26, 0.17, 0.095) if niv > ANCIENNE else Vector3(0.24, 0.14, 0.085)
	coussin(h, dos, tete, Vector3(0, 0.765, 0.0), h._tissu_joues, 0.5, 24, 12)
	coussin(h, dos, Vector3(tete.x * 0.68, tete.y * 0.66, 0.02), Vector3(0, 0.765, tete.z * 0.5 - 0.004), h._tissu, 0.5, 12, 6)
	for x: float in [0.06, -0.06]:
		Outils3D.cylindre(dos, 0.006, 0.08, Vector3(x, 0.675, 0.0), h._alu, 6)
	# boucle de ceinture, du côté du milieu de la voiture ; réglage sur le flanc, côté porte
	var vers := -signf(base.x)
	tube(h, s, PackedVector3Array([Vector3(vers * 0.285, 0.44, -0.24), Vector3(vers * 0.285, 0.56, -0.21)]), 0.011, h._plastique, 6)
	coussin(h, s, Vector3(0.03, 0.062, 0.05), Vector3(vers * 0.285, 0.59, -0.203), h._plastique, 0.3, 8, 4)


# ═══════════ Volant ═══════════

## Jonc gainé (pouces marqués à 10 h et 2 h, méplat en bas d'une sportive), branches, coussin central, commandes ; axe local +Y vers le conducteur, +Z vers
## le haut de la couronne. Le rayon hors tout reste 0,19 m : les cadrans se lisent à travers.
static func volant(h: Habitacle, v: Node3D, niv: int, sport: bool) -> void:
	var r: float = [0.0125, 0.0145, 0.0155][niv]
	var R := 0.19 - r
	var axe := func(a: float) -> Vector3:
		var p := Vector3(sin(a) * R, 0, cos(a) * R)
		if sport:
			p.z = maxf(p.z, -R * 0.84 - 0.01 * cos(a * 3.0) * 0.0)
		return p
	var rangs := []
	var piqure_ := PackedVector3Array()
	for k in 61:
		var a := TAU * (k % 60) / 60.0
		var c: Vector3 = axe.call(a)
		var d := c.normalized()
		var pouce := 0.0 if niv == ANCIENNE else 0.2 * (exp(-pow((absf(wrapf(a, -PI, PI)) - 1.02) / 0.16, 2.0)))
		var rang := PackedVector3Array()
		for i in 13:
			var b := TAU * (i % 12) / 12.0
			rang.append(c + (d * cos(b) * (1.0 if cos(b) > 0.0 else 1.0 + pouce) + Vector3.UP * sin(b) * (1.0 + pouce)) * r)
		rangs.append(rang)
		piqure_.append(c - d * (r * (1.0 + pouce) * 0.94) + Vector3.UP * r * 0.34)
	var couronne := h._loft(rangs, h._cuir, "Couronne")
	couronne.reparent(v, false)
	if niv > ANCIENNE:
		piqure(h, v, piqure_, Vector3.UP, h._accent)
	# branches : deux à l'horizontale, une ou deux vers le bas
	var angles: Array = [[PI * 0.5, -PI * 0.5, PI], [PI * 0.5, -PI * 0.5, PI], [PI * 0.5, -PI * 0.5, PI - 0.42, PI + 0.42]][niv]
	for a: float in angles:
		var d := Vector3(sin(a), 0, cos(a))
		var t := Vector3(cos(a), 0, -sin(a))
		var bas: bool = absf(cos(a)) > 0.5
		var bout: float = (axe.call(a) as Vector3).length() - r * 0.5
		var large: float = 0.024 if not bas else ([0.022, 0.026, 0.011] as Array)[niv]
		var br := []
		for k in 7:
			var u := k / 6.0
			var l: float = large * lerpf(1.25, 0.72, smoothstep(0.0, 0.8, u))
			var c := d * lerpf(0.045, bout, u) + Vector3.UP * (0.012 - 0.014 * sin(u * PI * 0.5))
			var rang := PackedVector3Array()
			for q: Vector2 in [Vector2(-1, 0), Vector2(-0.86, 1), Vector2(0.86, 1), Vector2(1, 0), Vector2(0.86, -1), Vector2(-0.86, -1), Vector2(-1, 0)]:
				rang.append(c + t * q.x * l + Vector3.UP * q.y * 0.0075)
			br.append(rang)
		h._loft(br, h._plastique, "Branche").reparent(v, false)
		if niv == HAUTE or (sport and not bas):      # filet métallique le long de la branche
			for cote: float in ([1.0, -1.0] if not bas else [0.0]):
				var l := PackedVector3Array()
				for k in 5:
					var u := lerpf(0.3, 0.93, k / 4.0)
					l.append(d * lerpf(0.045, bout, u) + Vector3.UP * (0.0205 - 0.014 * sin(u * PI * 0.5)) + t * cote * large * lerpf(1.25, 0.72, smoothstep(0.0, 0.8, u)) * 0.84)
				tube(h, v, l, 0.0016, h._alu, 5)
	# coussin : bloc rond, liseré, anneau nu au milieu (aucune marque)
	coussin(h, v, [Vector3(0.15, 0.05, 0.12), Vector3(0.138, 0.046, 0.112), Vector3(0.128, 0.046, 0.108)][niv], Vector3(0, 0.016, -0.004), h._plastique_doux, 0.62)
	var anneau := Carrosserie.maille()
	var tore := TorusMesh.new()
	tore.inner_radius = 0.0125
	tore.outer_radius = 0.0155
	tore.rings = 20
	tore.ring_segments = 6
	anneau.mesh = tore
	anneau.material_override = h._alu
	anneau.position = Vector3(0, 0.0385, -0.002)
	v.add_child(anneau)
	# commandes au pouce sur les deux branches
	if niv > ANCIENNE:
		for cote: float in [1.0, -1.0]:
			coussin(h, v, Vector3(0.044, 0.012, 0.034), Vector3(cote * 0.098, 0.0135, 0.0), h._plastique_doux, 0.35, 12, 4)
			for z: float in [0.0088, -0.0088]:
				coussin(h, v, Vector3(0.034, 0.004, 0.011), Vector3(cote * 0.098, 0.0205, z), h._insert, 0.3, 8, 4)


## Commodos de part et d'autre de la colonne : feux à gauche, essuie-glaces à droite ; `p` : centre du volant, `axe` : vers la planche.
static func commodos(h: Habitacle, p: Vector3, axe: Vector3) -> void:
	for cote: float in [1.0, -1.0]:
		var o := p + axe * 0.055
		var bout := o + Vector3(cote * 0.172, 0.022, 0.0) - axe * 0.012
		tube(h, h, PackedVector3Array([o + Vector3(cote * 0.03, 0, 0), o.lerp(bout, 0.55), bout]), PackedFloat32Array([0.007, 0.0065, 0.0085]), h._plastique, 8)
		tube(h, h, PackedVector3Array([bout, bout + Vector3(cote * 0.012, 0.0015, 0)]), 0.0092, h._insert, 8)


# ═══════════ Portes ═══════════

## Garniture d'une porte entre z0 (arrière) et z1 (avant) : médaillon de tissu cousu, accoudoir et tirette, commande d'ouverture, haut-parleur, vide-poches,
## interrupteurs de vitre (ou manivelle d'une voiture ancienne). `mur(y, z, e)` : point de la garniture, e mètres vers l'habitacle.
static func porte(h: Habitacle, cote: float, z0: float, z1: float, haut: float, bas: float, mur: Callable, niv: int, avant: bool) -> void:
	var L := z1 - z0
	if L < 0.35:
		return
	var vers := Vector3(-cote, 0, 0)
	var y_acc := haut - (haut - bas) * 0.42          # dessus de l'accoudoir
	# médaillon au-dessus de l'accoudoir : tissu, ou cuir des sièges, cerné d'une piqûre
	var rangs := []
	var tour := PackedVector3Array()
	var y1 := haut - 0.042
	var y0 := y_acc - 0.02
	for k in 19:
		var u := -cos(PI * k / 18.0)                      # rangs serrés aux deux bouts, où les coins s'arrondissent
		var demi := pow(maxf(0.0, 1.0 - pow(absf(u), 9.0)), 0.3)
		var z := lerpf(z0 + 0.03, z1 - 0.035, u * 0.5 + 0.5)
		var rang := PackedVector3Array()
		for i in 7:
			var t := lerpf(-1.0, 1.0, i / 6.0) * demi
			rang.append(mur.call(lerpf(y0, y1, t * 0.5 + 0.5), z, 0.001 + 0.011 * sqrt(maxf(0.0, 1.0 - pow(maxf(absf(t), absf(u)), 6.0)))))
		rangs.append(rang)
		if absf(u) < 0.94:
			tour.append(mur.call(y1 - 0.012, z, 0.0095))
	h._loft(rangs, h._tissu, "Medaillon")
	piqure(h, h, tour, vers, h._accent)
	# accoudoir : il s'affine aux deux bouts et rejoint la tirette
	var za0 := z0 + L * 0.12
	var za1 := z1 - L * 0.24
	var acc := []
	for k in 13:
		var u := k / 12.0
		var z := lerpf(za0, za1, u)
		var ep := 0.064 * pow(clampf(sin(clampf(u * 1.06 - 0.03, 0.0, 1.0) * PI), 0.0, 1.0), 0.35)
		var y := y_acc + 0.022 * smoothstep(0.6, 1.0, u)
		var rang := PackedVector3Array()
		for q: Vector2 in [Vector2(-0.002, -0.062), Vector2(0.45, -0.058), Vector2(0.86, -0.04), Vector2(1.0, -0.018), Vector2(0.95, -0.003), Vector2(0.75, 0.003), Vector2(-0.002, 0.002)]:
			rang.append(mur.call(y + q.y, z, ep * q.x))
		acc.append(rang)
	h._loft(acc, h._tissu_joues, "AccoudoirPorte")
	# commande d'ouverture dans sa cuvette
	var zp := z1 - L * 0.2
	var yp := haut - 0.075
	coussin(h, h, Vector3(0.012, 0.058, 0.135), mur.call(yp, zp, 0.002), h._plastique, 0.55, 14, 6)
	tube(h, h, PackedVector3Array([mur.call(yp, zp - 0.045, 0.008), mur.call(yp + 0.002, zp - 0.01, 0.019), mur.call(yp + 0.002, zp + 0.045, 0.021)]), PackedFloat32Array([0.0065, 0.0075, 0.005]),
		h._alu if niv > ANCIENNE else h._plastique_doux, 8)
	# vitre : manivelle d'une ancienne, interrupteurs des autres (quatre pour le conducteur)
	if niv == ANCIENNE:
		var c: Vector3 = mur.call(y_acc - 0.1, z1 - L * 0.34, 0.012)
		Outils3D.cylindre(h, 0.021, 0.018, c, h._plastique, 14).rotation.z = PI * 0.5
		tube(h, h, PackedVector3Array([c + vers * 0.01, c + vers * 0.016 + Vector3(0, -0.03, -0.045), c + vers * 0.018 + Vector3(0, -0.055, -0.078)]), 0.0065, h._plastique, 6)
		coussin(h, h, Vector3(0.034, 0.02, 0.02), c + vers * 0.032 + Vector3(0, -0.055, -0.078), h._insert, 0.7, 8, 6)
	else:
		var zi := lerpf(za0, za1, 0.74)
		var y := y_acc + 0.0125
		coussin(h, h, Vector3(0.046, 0.012, 0.15), mur.call(y - 0.002, zi, 0.033), h._plastique, 0.3, 12, 4)
		for k in (4 if avant and cote > 0.0 else 1):
			coussin(h, h, Vector3(0.015, 0.009, 0.024), (mur.call(y + 0.005, zi + (0.034 if k < 2 else -0.002), 0.033) as Vector3) + Vector3((0.01 if k % 2 == 0 else -0.01) if avant and cote > 0.0 else 0.0, 0, 0), h._insert, 0.3, 8, 4)
	# haut-parleur : grille cerclée, anneaux
	if avant or niv == HAUTE:
		var rh := 0.078 if avant else 0.062
		var c: Vector3 = mur.call(bas + rh + 0.03, z1 - rh - 0.055, 0.003)
		Outils3D.cylindre(h, rh, 0.008, c, h._plastique, 24).rotation.z = PI * 0.5
		for rr: float in [rh, rh * 0.72, rh * 0.46, rh * 0.2]:
			var a := Carrosserie.maille()
			var tore := TorusMesh.new()
			tore.outer_radius = rr
			tore.inner_radius = rr - (0.006 if rr == rh else 0.0035)
			tore.rings = 24
			tore.ring_segments = 5
			a.mesh = tore
			a.material_override = h._alu if niv == HAUTE and rr == rh else h._insert
			a.position = c + vers * 0.005
			a.rotation.z = PI * 0.5
			h.add_child(a)
	# vide-poches au bas de la porte
	var fin := z1 - 0.24 if avant or niv == HAUTE else z1 - 0.06
	if fin - z0 > 0.25:
		var poche := []
		for k in 9:
			var u := k / 8.0
			var z := lerpf(z0 + 0.05, fin, u)
			var ep := 0.045 * pow(clampf(sin(u * PI), 0.0, 1.0), 0.3)
			var rang := PackedVector3Array()
			for q: Vector2 in [Vector2(0.0, 0.0), Vector2(0.85, 0.012), Vector2(1.0, 0.1), Vector2(0.94, 0.105), Vector2(0.9, 0.1), Vector2(0.0, 0.04)]:
				rang.append(mur.call(bas + 0.01 + q.y, z, ep * q.x))
			poche.append(rang)
		h._loft(poche, h._plastique, "VidePoches")


# ═══════════ Console ═══════════

## Levier et son soufflet, ou sélecteur ; frein à main ou sa palette, porte-gobelets ; `pos` : pied du levier sur la console.
static func console(h: Habitacle, pos: Vector3, gb: String, ev: bool, niv: int) -> void:
	# cadre du levier
	coussin(h, h, Vector3(0.118, 0.014, 0.19), pos + Vector3(0, 0.004, 0), h._plastique_doux if niv < HAUTE else h._insert, 0.3, 16, 4)
	tube(h, h, _tour(pos + Vector3(0, 0.011, 0), 0.056, 0.092, 0.25), 0.0022, h._accent if niv == HAUTE else h._alu, 5)
	if ev:
		Outils3D.cylindre(h, 0.032, 0.022, pos + Vector3(0, 0.02, 0), h._alu, 28).name = "Molette"
		Outils3D.cylindre(h, 0.026, 0.004, pos + Vector3(0, 0.033, 0), h._plastique, 24)
		Outils3D.cylindre(h, 0.036, 0.008, pos + Vector3(0, 0.012, 0), h._plastique, 28)
	elif gb == "man":
		# soufflet : plis qui se resserrent autour de la tige, piqûre en croix
		var rangs := []
		for k in 15:
			var t := k / 14.0
			var l := lerpf(0.041, 0.0095, pow(t, 0.72)) + 0.0042 * cos(t * PI * 7.0) * (1.0 - t * 0.6)
			var rang := PackedVector3Array()
			for i in 17:
				var a := TAU * (i % 16) / 16.0
				var e := lerpf(0.45, 1.0, t)
				rang.append(pos + Vector3(_puissance(cos(a), e) * l, 0.011 + 0.074 * t, _puissance(sin(a), e) * l * lerpf(1.45, 1.0, t) - 0.012 * t))
			rangs.append(rang)
		h._loft(rangs, h._cuir, "Soufflet")
		var haut := pos + Vector3(0, 0.145, -0.022)
		tube(h, h, PackedVector3Array([pos + Vector3(0, 0.08, -0.011), haut]), 0.0062, h._alu, 8)
		var k := 1.0 if niv < HAUTE else 0.94
		coussin(h, h, Vector3(0.05, 0.058, 0.054) * k, haut + Vector3(0, 0.014, 0), h._cuir, 0.78)
		# grille des vitesses gravée sur la pastille : un H à trois barres
		Outils3D.cylindre(h, 0.0155, 0.003, haut + Vector3(0, 0.0425, 0), h._plastique, 20)
		for x: float in [-0.0075, 0.0, 0.0075]:
			Outils3D.boite(h, Vector3(0.0012, 0.001, 0.016), haut + Vector3(x, 0.0445, 0), h._alu)
		Outils3D.boite(h, Vector3(0.0162, 0.001, 0.0012), haut + Vector3(0, 0.0445, 0), h._alu)
	else:
		# sélecteur : tige courte, poignée en fuseau et son bouton, fente et repères
		Outils3D.boite(h, Vector3(0.016, 0.002, 0.13), pos + Vector3(0, 0.0125, 0), h._plastique)
		for k in 4:
			Outils3D.boite(h, Vector3(0.011, 0.0012, 0.0035), pos + Vector3(0.034, 0.0125, 0.042 - 0.028 * k), h._alu)
		tube(h, h, PackedVector3Array([pos + Vector3(0, 0.01, 0.0), pos + Vector3(0, 0.05, -0.006)]), 0.0085, h._alu, 8)
		var p := coussin(h, h, Vector3(0.046, 0.075, 0.062), pos + Vector3(0, 0.082, -0.012), h._cuir, 0.6)
		p.rotation.x = -0.28
		coussin(h, h, Vector3(0.012, 0.018, 0.022), pos + Vector3(0.022, 0.094, -0.01), h._alu, 0.5, 8, 6)
	# derrière : porte-gobelets, puis frein à main (ou sa palette)
	for k in 2:
		var c := pos + Vector3(0.0 if niv == HAUTE else 0.03, -0.018, -0.165 - 0.082 * k)
		Outils3D.cylindre(h, 0.034, 0.008, c + Vector3(0, 0.008, 0), h._moquette, 20)
		tube(h, h, _tour(c + Vector3(0, 0.014, 0), 0.036, 0.036, 1.0), 0.003, h._alu if niv == HAUTE else h._plastique_doux, 5)
	if niv == HAUTE or ev:
		coussin(h, h, Vector3(0.024, 0.014, 0.034), pos + Vector3(0.036, 0.012, -0.112), h._insert, 0.35, 10, 4)
	else:
		var a := pos + Vector3(-0.045, -0.02, -0.33)
		var b := pos + Vector3(-0.045, 0.03, -0.115)
		tube(h, h, PackedVector3Array([a, a.lerp(b, 0.35), a.lerp(b, 0.42), b]), PackedFloat32Array([0.009, 0.0095, 0.0135, 0.0125]), h._cuir if niv > ANCIENNE else h._plastique, 10)
		tube(h, h, PackedVector3Array([b, b + Vector3(0, 0.002, 0.011)]), 0.007, h._alu, 8)


## Contour fermé aux coins ronds, à plat : demi-largeur a, demi-longueur b.
static func _tour(c: Vector3, a: float, b: float, e: float) -> PackedVector3Array:
	var l := PackedVector3Array()
	for k in 29:
		var t := TAU * k / 28.0
		l.append(c + Vector3(_puissance(cos(t), e) * a, 0, _puissance(sin(t), e) * b))
	return l


## Bloc central entre la planche et la console : façade, réglages de la ventilation ; touches d'une voiture haut de gamme.
## `y1`, `y0` : haut et bas de la façade ; `z` : son plan.
static func bloc_central(h: Habitacle, y1: float, y0: float, z: float, niv: int) -> void:
	var rangs := []
	for k in 7:
		var t := k / 6.0
		var y := lerpf(y1, y0, t)
		var zf := z - 0.045 * pow(t, 2.0)
		rangs.append(PackedVector3Array([Vector3(-0.128, y, zf + 0.2), Vector3(-0.128, y, zf + 0.012), Vector3(-0.118, y, zf), Vector3(0.118, y, zf), Vector3(0.128, y, zf + 0.012), Vector3(0.128, y, zf + 0.2)]))
	h._loft(rangs, h._plastique, "BlocCentral")
	var haut := y1 - y0
	if haut < 0.06:
		return
	var face := func(y: float, x: float, e: float) -> Vector3: return Vector3(x, y, z - 0.045 * pow((y1 - y) / haut, 2.0) - e)
	var y := y1 - 0.035
	if niv == HAUTE and haut > 0.13:
		for k in 7:
			coussin(h, h, Vector3(0.024, 0.012, 0.006), face.call(y + 0.012, -0.087 + 0.029 * k, 0.002), h._insert if k != 3 else h._alu, 0.3, 8, 4)
		y -= 0.035
	if y - 0.03 < y0:
		return
	# trois molettes cerclées et leur repère
	for x: float in [0.072, 0.0, -0.072]:
		var c: Vector3 = face.call(y - 0.008, x, 0.0)
		Outils3D.cylindre(h, 0.0265, 0.008, c, h._insert, 22).rotation.x = PI * 0.5
		Outils3D.cylindre(h, 0.0205, 0.03, c, h._plastique_doux, 18).rotation.x = PI * 0.5
		var bague := Outils3D.cylindre(h, 0.0215, 0.005, c + Vector3(0, 0, -0.012), h._alu if niv > ANCIENNE else h._plastique, 18)
		bague.rotation.x = PI * 0.5
		Outils3D.boite(h, Vector3(0.0022, 0.013, 0.002), c + Vector3(0, 0.01, -0.0158), h._alu)
	y -= 0.055
	if y - 0.015 > y0 and niv > ANCIENNE:
		for k in 5:
			coussin(h, h, Vector3(0.03, 0.014, 0.008), face.call(y, -0.076 + 0.038 * k, 0.001), h._insert, 0.3, 8, 4)


## Autoradio d'une ancienne, dans la pente de la planche : façade, afficheur (l'heure, écrite par Habitacle), deux boutons, six touches.
static func autoradio(h: Habitacle, p: Vector3) -> void:
	var n := Node3D.new()
	n.position = p
	n.rotation.x = 0.54
	h.add_child(n)
	coussin(h, n, Vector3(0.2, 0.06, 0.022), Vector3.ZERO, h._plastique, 0.2, 12, 4)
	Outils3D.boite(n, Vector3(0.096, 0.024, 0.002), Vector3(0, 0.012, -0.0112), h._insert)
	Outils3D.boite(n, Vector3(0.09, 0.019, 0.002), Vector3(0, 0.012, -0.0122), h._cuir)
	for x: float in [0.076, -0.076]:
		Outils3D.cylindre(n, 0.0115, 0.016, Vector3(x, 0, -0.016), h._alu, 14).rotation.x = PI * 0.5
	for k in 6:
		Outils3D.boite(n, Vector3(0.0125, 0.008, 0.004), Vector3(-0.0375 + 0.015 * k, -0.014, -0.0115), h._insert)
